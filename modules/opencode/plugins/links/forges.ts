import { execFile } from "node:child_process";
import { Effect } from "effect";
import { key, type Item } from "./items.ts";
import {
    fromGithub,
    fromGitlab,
    githubPath,
    githubQuery,
    gitlabQuery,
    fromJira,
    JIRA_FIELDS,
    type Snapshot,
} from "./snapshot.ts";

export interface Jira {
    readonly url: string;
    // The request header that carries the output of tokenCommand
    readonly header: string;
    readonly tokenCommand: readonly string[];
}

export interface Fetched {
    readonly snapshot?: Snapshot;
    readonly error?: string;
}

interface Output {
    readonly stdout: string;
    readonly error?: string;
}

const run = (command: string, args: string[], cwd?: string) =>
    Effect.callback<Output>((resume) => {
        const child = execFile(
            command,
            args,
            { cwd, maxBuffer: 16 * 1024 * 1024, timeout: 60_000 },
            (error, stdout, stderr) => {
                const message =
                    error && (stderr || error.message).trim().split("\n")[0];
                resume(
                    Effect.succeed(
                        message ? { stdout, error: message } : { stdout },
                    ),
                );
            },
        );
        return Effect.sync(() => child.kill());
    });

interface Result {
    readonly data?: any;
    readonly errors?: readonly { readonly message: string }[];
}

// gh and glab exit with an error for GraphQL errors, but still print the data
// for the items that resolved
const graphql = (command: "gh" | "glab", host: string, query: string) =>
    run(command, [
        "api",
        "graphql",
        "--hostname",
        host,
        "-f",
        `query=${query}`,
    ]).pipe(
        Effect.map((out): Result => {
            try {
                return JSON.parse(out.stdout);
            } catch {
                return {
                    errors: [
                        {
                            message:
                                out.error ??
                                (out.stdout.trim().slice(0, 200) ||
                                    "no output"),
                        },
                    ],
                };
            }
        }),
    );

// The error about one aliased field, or else the first one
const errorFor = (result: Result, path: readonly string[] = []) => {
    const errors = (result.errors ?? []) as readonly {
        message: string;
        path?: string[];
    }[];
    const match = errors.find(
        (e) => path.length && path.every((p, i) => e.path?.[i] === p),
    );
    return (match ?? errors[0])?.message ?? "not found";
};

function group(
    items: readonly Item[],
    by: (item: Item) => string,
): Map<string, Item[]> {
    const groups = new Map<string, Item[]>();
    for (const item of items)
        groups.set(by(item), [...(groups.get(by(item)) ?? []), item]);
    return groups;
}

// Jira's REST API, with a token from the configured command for each check
const jiraApi = (jira: Jira) =>
    Effect.gen(function* () {
        const [command, ...args] = jira.tokenCommand;
        const token = command
            ? yield* run(command, args)
            : { stdout: "", error: "no token command" };
        const value = token.stdout.trim();
        if (!value) {
            return yield* Effect.fail(
                `no Jira token from ${jira.tokenCommand.join(" ")}${token.error ? `: ${token.error}` : ""}`,
            );
        }
        const base = jira.url.replace(/\/$/, "");
        return (path: string, query: Record<string, string> = {}) =>
            Effect.tryPromise({
                try: async (signal) => {
                    const url = new URL(`${base}/rest/api/2/${path}`);
                    for (const [k, v] of Object.entries(query))
                        url.searchParams.set(k, v);
                    const response = await fetch(url, {
                        headers: {
                            [jira.header]: value,
                            accept: "application/json",
                        },
                        signal,
                    });
                    if (!response.ok)
                        throw new Error(
                            `Jira answered HTTP ${response.status}`,
                        );
                    return (await response.json()) as any;
                },
                catch: (error) =>
                    error instanceof Error ? error.message : String(error),
            });
    });

const fetchJira = (items: readonly Item[], jira: Jira) =>
    Effect.gen(function* () {
        const api = yield* jiraApi(jira);
        const myself = yield* api("myself");
        const me: string = myself.name ?? myself.accountId ?? "";
        const keys = items.map((i) => `${i.project}-${i.number}`);
        const result = yield* api("search", {
            jql: `key in (${keys.join(",")})`,
            fields: JIRA_FIELDS,
            validateQuery: "warn",
            maxResults: String(keys.length),
        });
        const base = jira.url.replace(/\/$/, "");
        const issues = new Map<string, any>(
            (result.issues ?? []).map((issue: any) => [issue.key, issue]),
        );
        return new Map<string, Fetched>(
            items.map((item, i) => {
                const issue = issues.get(keys[i]);
                return [
                    key(item),
                    issue
                        ? { snapshot: fromJira(issue, me, base) }
                        : { error: "not found" },
                ];
            }),
        );
    });

export const fetchAll = (items: readonly Item[], jira?: Jira) =>
    Effect.gen(function* () {
        const results = new Map<string, Fetched>();

        const gitlab = group(
            items.filter((i) => i.forge === "gitlab"),
            (i) =>
                `${i.host}\n${i.project}\n${i.kind === "mr" ? "mr" : "issue"}`,
        );
        yield* Effect.forEach(
            gitlab,
            ([, group]) =>
                Effect.gen(function* () {
                    const { host, project } = group[0];
                    const kind = group[0].kind === "mr" ? "mr" : "issue";
                    const query = gitlabQuery(
                        project,
                        kind,
                        group.map((i) => i.number),
                    );
                    const result = yield* graphql("glab", host, query);
                    const me = result.data?.currentUser?.username ?? "";
                    const field = kind === "mr" ? "mergeRequests" : "issues";
                    const nodes: any[] =
                        result.data?.project?.[field]?.nodes ?? [];
                    for (const item of group) {
                        const node = nodes.find(
                            (n) => Number(n.iid) === item.number,
                        );
                        results.set(
                            key(item),
                            node
                                ? { snapshot: fromGitlab(node, kind, me) }
                                : { error: errorFor(result) },
                        );
                    }
                }),
            { concurrency: 4, discard: true },
        );

        const github = group(
            items.filter((i) => i.forge === "github"),
            (i) => i.host,
        );
        yield* Effect.forEach(
            github,
            ([host, group]) =>
                Effect.gen(function* () {
                    const result = yield* graphql(
                        "gh",
                        host,
                        githubQuery(group),
                    );
                    const me = result.data?.viewer?.login ?? "";
                    for (const item of group) {
                        const [repo, number] = githubPath(group, item);
                        const node = result.data?.[repo]?.[number];
                        results.set(
                            key(item),
                            node
                                ? { snapshot: fromGithub(node, me) }
                                : { error: errorFor(result, [repo, number]) },
                        );
                    }
                }),
            { concurrency: 4, discard: true },
        );

        const tickets = items.filter((i) => i.forge === "jira");
        if (tickets.length) {
            const fetched = jira
                ? yield* fetchJira(tickets, jira).pipe(
                      Effect.catch((error) =>
                          Effect.succeed(
                              new Map<string, Fetched>(
                                  tickets.map((i) => [key(i), { error }]),
                              ),
                          ),
                      ),
                  )
                : new Map<string, Fetched>(
                      tickets.map((i) => [
                          key(i),
                          { error: "Jira isn't set up for the links plugin" },
                      ]),
                  );
            for (const [k, v] of fetched) results.set(k, v);
        }

        return results;
    });

// The origin remote of a directory
export const origin = (directory: string) =>
    run("git", ["remote", "get-url", "origin"], directory).pipe(
        Effect.map((out) =>
            out.error ? undefined : out.stdout.trim() || undefined,
        ),
    );
