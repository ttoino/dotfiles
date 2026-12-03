import { Plugin } from "@opencode/plugin/effect";
import { Effect, Schedule, Stream } from "effect";
import { makeInhibitor } from "./inhibitor";
import { scopeShell } from "./shell";

const ACTIVITY_EVENTS = [
    "session.step.started",
    "session.reasoning.started",
    "session.text.started",
    "session.tool.called",
    "session.retry.scheduled",
    "session.compaction.started",
] as const;

const END_EVENTS = [
    "session.execution.succeeded",
    "session.execution.failed",
    "session.execution.interrupted",
] as const;

const ACTIVITY = new Set<string>(ACTIVITY_EVENTS);
const END = new Set<string>(END_EVENTS);

const EVENT_TYPES = [
    "session.execution.started",
    ...ACTIVITY_EVENTS,
    ...END_EVENTS,
    "session.deleted",
] as const;

export default Plugin.define({
    id: "agents",
    effect: (ctx) =>
        Effect.gen(function* () {
            yield* ctx.shell.hook("create.before", (event) =>
                Effect.sync(() => scopeShell(event)),
            );

            const inhibitor = yield* makeInhibitor;

            yield* ctx.event.subscribe({ types: EVENT_TYPES }).pipe(
                Stream.runForEach((event) =>
                    Effect.gen(function* () {
                        if (!event.data || !("sessionID" in event.data)) return;

                        const sessionID = event.data.sessionID;

                        if (event.type === "session.execution.started") {
                            yield* inhibitor.activate(sessionID);
                        } else if (ACTIVITY.has(event.type)) {
                            yield* inhibitor.touch(sessionID);
                        } else if (
                            END.has(event.type) ||
                            event.type === "session.deleted"
                        ) {
                            yield* inhibitor.deactivate(sessionID);
                        }
                    }),
                ),
                Effect.catchCause((cause) =>
                    Effect.logWarning(
                        `[agents] event stream closed unexpectedly: ${String(cause)}`,
                    ),
                ),
                Effect.forkScoped,
            );

            yield* Effect.repeat(
                inhibitor.sync(),
                Schedule.spaced("10 seconds"),
            ).pipe(Effect.forkScoped);
        }),
});
