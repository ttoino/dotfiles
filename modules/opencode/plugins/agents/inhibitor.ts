import { spawn, type ChildProcess } from "node:child_process";
import { Clock, Effect, Option, SynchronizedRef, type Scope } from "effect";

const GRACE_MS = 30_000;

const ARGS = [
    "--what=sleep",
    "--who=OpenCode",
    "--why=OpenCode is active",
    "sh",
    "-c",
    'while kill -0 "$1" 2>/dev/null; do sleep 1; done',
    "sh",
    String(process.pid),
];

type Session = {
    executing: boolean;
    lastActivity: number;
};

type State = {
    sessions: ReadonlyMap<string, Session>;
    child: Option.Option<ChildProcess>;
    unavailable: boolean;
};

export interface Inhibitor {
    readonly activate: (sessionID: string) => Effect.Effect<void>;
    readonly touch: (sessionID: string) => Effect.Effect<void>;
    readonly deactivate: (sessionID: string) => Effect.Effect<void>;
    readonly sync: () => Effect.Effect<void>;
}

const spawnInhibitor = Effect.callback<ChildProcess, Error>((resume) => {
    const proc = spawn("systemd-inhibit", ARGS, { stdio: "ignore" });
    const onSpawn = () => resume(Effect.succeed(proc));
    const onError = (error: Error) => resume(Effect.fail(error));

    proc.once("spawn", onSpawn);
    proc.once("error", onError);

    return Effect.sync(() => {
        proc.off("spawn", onSpawn);
        proc.off("error", onError);
        proc.kill("SIGTERM");
    });
});

export const makeInhibitor: Effect.Effect<Inhibitor, never, Scope.Scope> =
    Effect.gen(function* () {
        const scope = yield* Effect.scope;

        const state = yield* SynchronizedRef.make<State>({
            sessions: new Map(),
            child: Option.none(),
            unavailable: false,
        });

        const watchExit = (proc: ChildProcess) =>
            Effect.callback<void>((resume) => {
                const onExit = () => resume(Effect.void);
                proc.once("exit", onExit);
                return Effect.sync(() => proc.off("exit", onExit));
            }).pipe(
                Effect.andThen(
                    SynchronizedRef.update(state, (current) => {
                        const child = current.child;
                        return Option.isSome(child) && child.value === proc
                            ? { ...current, child: Option.none() }
                            : current;
                    }),
                ),
                Effect.forkIn(scope),
            );

        const reconcile = SynchronizedRef.modifyEffect(state, (current) => {
            if (current.sessions.size === 0) {
                const child = current.child;
                if (Option.isNone(child)) {
                    return Effect.succeed([undefined, current] as const);
                }

                return Effect.sync(() => child.value.kill("SIGTERM")).pipe(
                    Effect.map(
                        () =>
                            [
                                undefined,
                                { ...current, child: Option.none() },
                            ] as const,
                    ),
                );
            }

            if (Option.isSome(current.child) || current.unavailable) {
                return Effect.succeed([undefined, current] as const);
            }

            return spawnInhibitor.pipe(
                Effect.map(
                    (proc) =>
                        [
                            undefined,
                            { ...current, child: Option.some(proc) },
                        ] as const,
                ),
                Effect.catchCause((cause) =>
                    Effect.gen(function* () {
                        yield* Effect.logWarning(
                            `[agents] failed to start sleep inhibitor: ${String(cause)}`,
                        );
                        return [
                            undefined,
                            { ...current, unavailable: true },
                        ] as const;
                    }),
                ),
                Effect.tap(([, next]) => {
                    const child = next.child;
                    return Option.isSome(child)
                        ? watchExit(child.value)
                        : Effect.void;
                }),
            );
        });

        yield* Effect.addFinalizer(() =>
            SynchronizedRef.get(state).pipe(
                Effect.flatMap((current) => {
                    const child = current.child;
                    return Option.isSome(child)
                        ? Effect.sync(() => child.value.kill("SIGTERM"))
                        : Effect.void;
                }),
            ),
        );

        const activate = (sessionID: string) =>
            Effect.gen(function* () {
                const now = yield* Clock.currentTimeMillis;
                yield* SynchronizedRef.update(state, (current) => {
                    const sessions = new Map(current.sessions);
                    sessions.set(sessionID, {
                        executing: true,
                        lastActivity: now,
                    });
                    return { ...current, sessions };
                });
                yield* reconcile;
            });

        const touch = (sessionID: string) =>
            Effect.gen(function* () {
                const now = yield* Clock.currentTimeMillis;
                yield* SynchronizedRef.update(state, (current) => {
                    const sessions = new Map(current.sessions);
                    const session = sessions.get(sessionID);
                    sessions.set(sessionID, {
                        executing: session?.executing ?? false,
                        lastActivity: now,
                    });
                    return { ...current, sessions };
                });
                yield* reconcile;
            });

        const deactivate = (sessionID: string) =>
            Effect.gen(function* () {
                yield* SynchronizedRef.update(state, (current) => {
                    if (!current.sessions.has(sessionID)) return current;
                    const sessions = new Map(current.sessions);
                    sessions.delete(sessionID);
                    return { ...current, sessions };
                });
                yield* reconcile;
            });

        const sync = () =>
            Effect.gen(function* () {
                const now = yield* Clock.currentTimeMillis;
                yield* SynchronizedRef.update(state, (current) => {
                    let changed = false;
                    const sessions = new Map(current.sessions);

                    for (const [sessionID, session] of sessions) {
                        if (
                            !session.executing &&
                            now - session.lastActivity > GRACE_MS
                        ) {
                            sessions.delete(sessionID);
                            changed = true;
                        }
                    }

                    return changed ? { ...current, sessions } : current;
                });
                yield* reconcile;
            });

        return { activate, touch, deactivate, sync };
    });
