import { Plugin, Tool } from "@opencode/plugin/effect";
import { Clock, Effect, Schedule, Schema, Semaphore } from "effect";
import { changes, done, settle, summary } from "./changes.ts";
import { fetchAll, origin, type Jira } from "./forges.ts";
import {
    fromKey,
    key,
    label,
    parse,
    remote,
    type Forge,
    type Item,
} from "./items.ts";
import { row, type Row } from "./rows.ts";
import { Links as LinksRpc } from "./rpc.ts";
import type { Snapshot } from "./snapshot.ts";
import { fired, invalid, start, UNTIL, waiting, type Watch } from "./watch.ts";

const PREFIX = "session:";
const INTERVAL = 2 * 60_000;
// Watched items are checked more often, so the session wakes soon after
const WATCHED_INTERVAL = 30_000;
const WATCH_HOURS = 24;
// Long enough for the forge to have started a pipeline for the push
const AFTER_PUSH = "15 seconds";
const PUSH =
    /\b(git\s+push|glab\s+mr\s+(create|merge)|gh\s+pr\s+(create|merge))\b/;

interface Link {
    snapshot?: Snapshot;
    error?: string;
    watch?: Watch;
}

interface Links {
    directory: string;
    links: Record<string, Link>;
}

const HEADER =
    "Issues, merge requests, pull requests and tickets linked to this session. " +
    "Their state is refreshed every few minutes, and changes arrive as messages; " +
    "a watched item wakes the session when its condition is met.";

const name = (k: string) => {
    const item = fromKey(k);
    return item ? label(item) : k;
};

const watching = (link: Link) =>
    link.watch && waiting(link.watch, link.snapshot);

function status(links: Links): string {
    const lines = Object.entries(links.links).map(([k, link]) =>
        summary(name(k), link.snapshot, link.error, watching(link)),
    );
    return [HEADER, ...lines].join("\n");
}

const rows = (links: Links | undefined): Row[] =>
    Object.entries(links?.links ?? {}).map(([k, link]) =>
        row(k, name(k), link.snapshot, link.error, link.watch?.until),
    );

const LinkInput = Schema.Struct({
    ref: Schema.String.annotate({ description: "The URL or reference" }),
    watch: Schema.optionalKey(
        Schema.Literals([...UNTIL, "none"]).annotate({
            description:
                "Wake this session once: pipeline when a pipeline finishes (a new one, if the current one " +
                "already has), review on a review, approval, comment or status change, merge when a merge " +
                "request or pull request is merged or closed, closed when an issue or ticket is closed. " +
                "none stops watching.",
        }),
    ),
});

const UnlinkInput = Schema.Struct({
    ref: Schema.String.annotate({
        description: "The URL or reference, as given to link or shown by links",
    }),
});

// Failures of linking and unlinking, as messages for the agent or the UI
const message = <A, R>(effect: Effect.Effect<A, unknown, R>) =>
    effect.pipe(
        Effect.catchDefect((defect) => Effect.fail(String(defect))),
        Effect.mapError((error) =>
            typeof error === "string" ? error : String(error),
        ),
    );

function jiraOption(value: unknown): Jira | undefined {
    const jira = value as Partial<Jira> | undefined;
    if (!jira?.url || !jira.header || !Array.isArray(jira.tokenCommand))
        return undefined;
    return {
        url: jira.url,
        header: jira.header,
        tokenCommand: jira.tokenCommand,
    };
}

export default Plugin.define({
    id: "links",
    effect: (ctx) =>
        Effect.gen(function* () {
            const forges: Forge[] = Array.isArray(ctx.options.forges)
                ? ctx.options.forges
                : [];
            const jira = jiraOption(ctx.options.jira);
            const jiraHost = jira && new URL(jira.url).host;
            const directory = ctx.location.directory;
            const scope = yield* Effect.scope;
            // Storage has no compare-and-set, so every read-modify-write goes through this
            const lock = yield* Semaphore.make(1);
            // When each item was last fetched, to space out the ones nobody watches
            const checked = new Map<string, number>();

            const read = (sessionID: string) =>
                ctx.storage
                    .get(PREFIX + sessionID)
                    .pipe(
                        Effect.map(
                            (value) => value as unknown as Links | undefined,
                        ),
                    );

            // Set once the RPC is registered, which needs link and unlink
            let publish: (
                sessionID: string,
                links: Links,
            ) => Effect.Effect<void> = () => Effect.void;

            const write = (sessionID: string, links: Links) =>
                Effect.gen(function* () {
                    if (Object.keys(links.links).length === 0) {
                        yield* ctx.storage.remove(PREFIX + sessionID);
                        yield* ctx.session.instructions.entry.remove({
                            sessionID: sessionID as any,
                            key: "links",
                        });
                    } else {
                        yield* ctx.storage.set(
                            PREFIX + sessionID,
                            links as any,
                        );
                        yield* ctx.session.instructions.entry.put({
                            sessionID: sessionID as any,
                            key: "links",
                            value: status(links),
                        });
                    }
                    yield* publish(sessionID, links);
                });

            // Fetches the open items of the given sessions that are due,
            // records what changed and tells each session about it. A watch
            // whose condition is met wakes its session.
            const check = (
                sessions: ReadonlyMap<string, Links>,
                force = false,
            ) =>
                Effect.gen(function* () {
                    const now = yield* Clock.currentTimeMillis;
                    const due = (k: string, link: Link) =>
                        force ||
                        now - (checked.get(k) ?? 0) >=
                            (link.watch ? WATCHED_INTERVAL : INTERVAL) - 1_000;
                    const items = new Map<string, Item>();
                    for (const links of sessions.values()) {
                        for (const [k, link] of Object.entries(links.links)) {
                            const item = fromKey(k);
                            if (
                                item &&
                                !(link.snapshot && done(link.snapshot)) &&
                                due(k, link)
                            )
                                items.set(k, item);
                        }
                    }
                    if (items.size === 0) return;
                    const fetched = yield* fetchAll([...items.values()], jira);
                    for (const k of fetched.keys()) checked.set(k, now);

                    for (const [sessionID, links] of sessions) {
                        const lines: string[] = [];
                        const wakes: string[] = [];
                        let changed = false;
                        for (let [k, link] of Object.entries(links.links)) {
                            const result = fetched.get(k);
                            if (link.watch && link.watch.expires <= now) {
                                lines.push(
                                    `${name(k)}: stopped watching for ${waiting(link.watch)} after ${WATCH_HOURS} hours`,
                                );
                                link = { ...link, watch: undefined };
                                links.links[k] = link;
                                changed = true;
                            }
                            if (!result) continue;
                            if (!result.snapshot) {
                                if (result.error !== link.error) {
                                    links.links[k] = {
                                        ...link,
                                        error: result.error,
                                    };
                                    changed = true;
                                }
                                continue;
                            }
                            const snapshot = settle(
                                link.snapshot,
                                result.snapshot,
                            );
                            const found = link.snapshot
                                ? changes(link.snapshot, snapshot)
                                : [];
                            if (found.length) {
                                lines.push(
                                    `${name(k)} (${snapshot.url}):`,
                                    ...found.map(
                                        (change) => `- ${change.text}`,
                                    ),
                                );
                            }
                            let watch = link.watch;
                            const reason =
                                watch && fired(watch, link.snapshot, snapshot);
                            if (watch && reason) {
                                wakes.push(
                                    `${name(k)} (${snapshot.url}): ${reason}. You asked to be woken for ${watch.until}.`,
                                );
                                watch = undefined;
                            }
                            links.links[k] = { snapshot, watch };
                            changed = true;
                        }
                        if (changed) yield* write(sessionID, links);
                        if (lines.length || wakes.length) {
                            const text = [
                                ...(lines.length
                                    ? [
                                          "<links-update>",
                                          ...lines,
                                          "</links-update>",
                                      ]
                                    : []),
                                ...(wakes.length
                                    ? [
                                          "<links-watch>",
                                          ...wakes,
                                          "</links-watch>",
                                      ]
                                    : []),
                            ].join("\n");
                            yield* ctx.session.synthetic({
                                sessionID: sessionID as any,
                                text,
                                description: wakes.length
                                    ? "Watched item update"
                                    : "Linked item updates",
                                resume: wakes.length > 0,
                            });
                        }
                    }
                });

            // The sessions of this location with links; other locations run their own instance
            const sessions = Effect.gen(function* () {
                const found = new Map<string, Links>();
                let after: string | undefined;
                do {
                    const page = yield* ctx.storage.scan({
                        prefix: PREFIX,
                        after,
                        limit: 100,
                    });
                    for (const entry of page.entries) {
                        const links = entry.value as unknown as Links;
                        if (links?.directory === directory)
                            found.set(entry.key.slice(PREFIX.length), links);
                    }
                    after = page.next;
                } while (after);
                return found;
            });

            const checkAll = lock.withPermits(1)(
                Effect.flatMap(sessions, (found) => check(found)),
            );

            const checkSession = (sessionID: string) =>
                lock.withPermits(1)(
                    Effect.gen(function* () {
                        const links = yield* read(sessionID);
                        if (links)
                            yield* check(new Map([[sessionID, links]]), true);
                    }),
                );

            const here = (sessionID: string) =>
                Effect.gen(function* () {
                    const session = yield* ctx.session.get({
                        sessionID: sessionID as any,
                    });
                    const url = yield* origin(session.location.directory);
                    const project = url ? remote(url) : undefined;
                    return {
                        directory: session.location.directory as string,
                        project,
                    };
                });

            // The item of a reference, resolving short ones in the session's repository
            const resolve = (sessionID: string, ref: string) =>
                Effect.gen(function* () {
                    const location = yield* here(sessionID);
                    const item = parse(ref, forges, location.project, jiraHost);
                    if (typeof item === "string")
                        return yield* Effect.fail(item);
                    return { item, directory: location.directory };
                });

            // Links an item after fetching it, so one that can't be read
            // isn't kept, and starts or stops its watch
            function link(
                sessionID: string,
                ref: string,
                until?: (typeof UNTIL)[number] | "none",
            ) {
                return message(
                    lock.withPermits(1)(
                        Effect.gen(function* () {
                            const { item, directory } = yield* resolve(
                                sessionID,
                                ref,
                            );
                            const links = (yield* read(sessionID)) ?? {
                                directory,
                                links: {},
                            };
                            const k = key(item);
                            const fetched = (yield* fetchAll([item], jira)).get(
                                k,
                            );
                            if (!fetched?.snapshot)
                                return yield* Effect.fail(
                                    `can't fetch ${label(item)}: ${fetched?.error ?? "not found"}`,
                                );
                            const snapshot = settle(
                                links.links[k]?.snapshot,
                                fetched.snapshot,
                            );
                            let watch = links.links[k]?.watch;
                            if (until === "none") watch = undefined;
                            else if (until) {
                                const problem = invalid(until, snapshot);
                                if (problem)
                                    return yield* Effect.fail(
                                        `can't watch ${label(item)} for ${until}: ${problem}`,
                                    );
                                const now = yield* Clock.currentTimeMillis;
                                watch = start(
                                    until,
                                    snapshot,
                                    now + WATCH_HOURS * 3_600_000,
                                );
                            }
                            const added: Link = { snapshot, watch };
                            links.links[k] = added;
                            checked.set(k, yield* Clock.currentTimeMillis);
                            yield* write(sessionID, links);
                            return { links, item, link: added };
                        }),
                    ),
                );
            }

            function unlink(sessionID: string, k: string) {
                return message(
                    lock.withPermits(1)(
                        Effect.gen(function* () {
                            const links = yield* read(sessionID);
                            if (!links?.links[k])
                                return yield* Effect.fail(
                                    `${name(k)} isn't linked`,
                                );
                            delete links.links[k];
                            yield* write(sessionID, links);
                            return links;
                        }),
                    ),
                );
            }

            const rpc = yield* ctx.rpc
                .register(LinksRpc, {
                    get: (input) =>
                        read((input as { sessionID: string }).sessionID).pipe(
                            Effect.map((links) => ({ links: rows(links) })),
                        ),
                    link: (input, context) => {
                        const { sessionID, ref } = input as {
                            sessionID: string;
                            ref: string;
                        };
                        return link(sessionID, ref).pipe(
                            Effect.map(({ links }) => ({ links: rows(links) })),
                            Effect.mapError((error) =>
                                context.error("invalid", error, {}),
                            ),
                        );
                    },
                    unlink: (input, context) => {
                        const { sessionID, key } = input as {
                            sessionID: string;
                            key: string;
                        };
                        return unlink(sessionID, key).pipe(
                            Effect.map((links) => ({ links: rows(links) })),
                            Effect.mapError((error) =>
                                context.error("invalid", error, {}),
                            ),
                        );
                    },
                })
                .pipe(Effect.orDie);

            publish = (sessionID, links) =>
                rpc.events
                    .emit("changed", { sessionID, links: rows(links) })
                    .pipe(
                        Effect.catchCause((cause) =>
                            Effect.logWarning(
                                `[links] can't publish a change: ${cause}`,
                            ),
                        ),
                    );

            const failed = (error: string) =>
                new Tool.Error({ message: error });

            yield* ctx.tool.transform((editor) => {
                editor.add({
                    name: "link",
                    description:
                        "Link an issue, merge request, pull request or Jira ticket to this session. Its current " +
                        "state is kept in the session's context, and later changes (comments, reviews, pipelines, " +
                        "merges) arrive as messages without waking the session. Set watch to be woken once when " +
                        "something happens, for example a pipeline finishing; link it again to change or stop the " +
                        "watch. Accepts a URL, project!12 or project#12, !12 and #12 for the repository of the " +
                        "session's directory, or a Jira key.",
                    input: LinkInput,
                    execute: (input, context) =>
                        link(context.sessionID, input.ref, input.watch).pipe(
                            Effect.map((result) => ({
                                content: summary(
                                    label(result.item),
                                    result.link.snapshot,
                                    result.link.error,
                                    watching(result.link),
                                ),
                            })),
                            Effect.mapError(failed),
                        ),
                });

                editor.add({
                    name: "unlink",
                    description:
                        "Stop following an item linked to this session with the link tool.",
                    input: UnlinkInput,
                    execute: (input, context) =>
                        message(resolve(context.sessionID, input.ref)).pipe(
                            Effect.flatMap(({ item }) =>
                                unlink(context.sessionID, key(item)).pipe(
                                    Effect.as(item),
                                ),
                            ),
                            Effect.map((item) => ({
                                content: `Unlinked ${label(item)}`,
                            })),
                            Effect.mapError(failed),
                        ),
                });

                editor.add({
                    name: "links",
                    description:
                        "List the items linked to this session, with their last known state.",
                    input: Schema.Struct({}),
                    execute: (_input, context) =>
                        read(context.sessionID).pipe(
                            Effect.map((links) => ({
                                content: links
                                    ? status(links)
                                    : "Nothing is linked to this session.",
                            })),
                        ),
                });
            });

            yield* ctx.tool.hook("execute.after", (event) =>
                event.tool === "shell" &&
                event.status === "completed" &&
                PUSH.test(
                    String(
                        (event.input as { command?: unknown })?.command ?? "",
                    ),
                )
                    ? checkSession(event.sessionID).pipe(
                          Effect.delay(AFTER_PUSH),
                          Effect.catchCause((cause) =>
                              Effect.logWarning(
                                  `[links] check failed: ${cause}`,
                              ),
                          ),
                          Effect.forkIn(scope),
                          Effect.asVoid,
                      )
                    : Effect.void,
            );

            // The first run is right away, so resuming a session's location
            // catches up at once. Each run only fetches the items that are due.
            yield* checkAll.pipe(
                Effect.catchCause((cause) =>
                    Effect.logWarning(`[links] check failed: ${cause}`),
                ),
                Effect.repeat(Schedule.spaced(WATCHED_INTERVAL)),
                Effect.forkScoped,
            );
        }),
});
