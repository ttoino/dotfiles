import { changes, terminal, type ChangeKind } from "./changes.ts";
import type { Snapshot } from "./snapshot.ts";

export const UNTIL = ["pipeline", "review", "merge", "closed"] as const;
export type Until = (typeof UNTIL)[number];

export interface Watch {
    readonly until: Until;
    // A pipeline that had already finished when the watch started, so only a
    // later one counts
    readonly finished?: string;
    readonly expires: number;
}

const REVIEW = new Set<ChangeKind>(["review", "approval", "comment", "state"]);

// Why a watch can't apply to an item, if it can't
export function invalid(until: Until, snapshot: Snapshot): string | undefined {
    const change = snapshot.kind === "mr" || snapshot.kind === "pr";
    if ((until === "pipeline" || until === "merge") && !change)
        return `only merge requests and pull requests have a ${until === "merge" ? "merge" : "pipeline"}; use closed or review`;
    if (snapshot.state !== "open") return `it's already ${snapshot.state}`;
    return undefined;
}

export function start(
    until: Until,
    snapshot: Snapshot,
    expires: number,
): Watch {
    if (until === "pipeline" && terminal(snapshot.pipeline))
        return { until, finished: snapshot.pipelineID ?? "", expires };
    return { until, expires };
}

// What the agent is told the watch waits for
export function waiting(watch: Watch, snapshot?: Snapshot): string {
    if (watch.until === "pipeline") {
        return watch.finished !== undefined
            ? `a new pipeline (the current one already finished: ${snapshot?.pipeline ?? "unknown"})`
            : "the pipeline to finish";
    }
    if (watch.until === "review")
        return "a review, approval, comment or status change";
    if (watch.until === "merge") return "a merge, or a close";
    return "a close";
}

// The reason to wake the session, once the watch's condition is met
export function fired(
    watch: Watch,
    before: Snapshot | undefined,
    after: Snapshot,
): string | undefined {
    const ended =
        after.state !== "open"
            ? `${after.state}${after.reason ? ` (${after.reason})` : ""}`
            : undefined;
    if (watch.until === "merge" || watch.until === "closed") return ended;
    if (watch.until === "pipeline") {
        if (
            terminal(after.pipeline) &&
            (after.pipelineID ?? "") !== watch.finished
        )
            return `pipeline ${after.pipeline}`;
        return ended && `${ended} before a pipeline finished`;
    }
    if (!before) return undefined;
    const found = changes(before, after).filter((change) =>
        REVIEW.has(change.kind),
    );
    return found.length
        ? found.map((change) => change.text).join("; ")
        : undefined;
}
