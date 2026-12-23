import type { Snapshot } from "./snapshot.ts";

const TERMINAL = new Set([
    "success",
    "failed",
    "failure",
    "error",
    "canceled",
    "cancelled",
    "skipped",
]);
// GitLab merge statuses that only mean it's still working something out
const TRANSIENT = new Set([
    "checking",
    "unchecked",
    "preparing",
    "ci still running",
]);
const EXCERPT = 300;

const excerpt = (body: string) => {
    const text = body.replace(/\s+/g, " ").trim();
    return text.length > EXCERPT ? `${text.slice(0, EXCERPT)}…` : text;
};

const added = (before: readonly string[], after: readonly string[]) =>
    after.filter((x) => !before.includes(x));

export type ChangeKind =
    | "state"
    | "draft"
    | "pipeline"
    | "review"
    // A GitLab merge status, which follows pipelines and approvals
    | "status"
    | "approval"
    | "assignee"
    | "label"
    | "closedBy"
    | "comment";

export interface Change {
    readonly kind: ChangeKind;
    readonly text: string;
}

export const terminal = (pipeline: string | undefined) =>
    pipeline !== undefined && TERMINAL.has(pipeline);

// What happened between two snapshots
export function changes(before: Snapshot, after: Snapshot): Change[] {
    const found: Change[] = [];
    const push = (kind: ChangeKind, text: string) => found.push({ kind, text });

    if (before.state !== after.state) {
        if (after.state === "open") push("state", "reopened");
        else
            push(
                "state",
                after.reason ? `${after.state} (${after.reason})` : after.state,
            );
    }
    if (
        before.draft !== undefined &&
        after.draft !== undefined &&
        before.draft !== after.draft
    ) {
        push("draft", after.draft ? "marked as draft" : "marked as ready");
    }
    if (
        terminal(after.pipeline) &&
        (after.pipeline !== before.pipeline ||
            after.pipelineID !== before.pipelineID)
    ) {
        push("pipeline", `pipeline ${after.pipeline}`);
    }
    if (after.review && after.review !== before.review) {
        push(
            after.kind === "mr" ? "status" : "review",
            `${reviewLabel(after)}: ${after.review}`,
        );
    }

    for (const name of added(before.approvals, after.approvals))
        push("approval", `approved by ${name}`);
    for (const name of added(after.approvals, before.approvals))
        push("approval", `approval withdrawn by ${name}`);
    for (const name of added(before.assignees, after.assignees))
        push("assignee", `assigned to ${name}`);
    for (const name of added(after.assignees, before.assignees))
        push("assignee", `unassigned from ${name}`);
    for (const name of added(before.labels, after.labels))
        push("label", `labelled ${name}`);
    for (const name of added(after.labels, before.labels))
        push("label", `label ${name} removed`);
    for (const url of added(before.closedBy, after.closedBy))
        push("closedBy", `will be closed by ${url}`);

    // Only the latest comments are fetched, so one missing from before is new
    // only when it's newer than the oldest one fetched then
    const seen = new Map(before.comments.map((c) => [c.id, c]));
    const oldest = before.comments[0]?.created ?? "";
    for (const comment of after.comments) {
        const previous = seen.get(comment.id);
        if (previous) {
            if (previous.body !== comment.body)
                push(
                    "comment",
                    `${comment.author} edited a comment: ${excerpt(comment.body)} (${comment.url})`,
                );
            continue;
        }
        if (comment.created < oldest) continue;
        push(
            "comment",
            `${comment.author} commented: ${excerpt(comment.body)} (${comment.url})`,
        );
    }

    return found;
}

// The snapshot to keep: a transient merge status keeps the last settled one,
// so going back to it isn't reported as a change
export function settle(
    before: Snapshot | undefined,
    after: Snapshot,
): Snapshot {
    if (!before || !after.review || !TRANSIENT.has(after.review)) return after;
    return { ...after, review: before.review };
}

const reviewLabel = (snapshot: Snapshot) =>
    snapshot.kind === "mr"
        ? "merge status"
        : snapshot.kind === "ticket"
          ? "status"
          : "review";

export function done(snapshot: Snapshot): boolean {
    return snapshot.state !== "open";
}

// One line of the status block
export function summary(
    name: string,
    snapshot: Snapshot | undefined,
    error?: string,
    watching?: string,
): string {
    if (!snapshot)
        return `- ${name}: ${error ? `can't fetch it (${error})` : "not fetched yet"}`;
    const parts = [
        snapshot.reason
            ? `${snapshot.state} (${snapshot.reason})`
            : snapshot.state,
    ];
    if (snapshot.draft) parts.push("draft");
    if (snapshot.pipeline) parts.push(`pipeline ${snapshot.pipeline}`);
    if (snapshot.review)
        parts.push(`${reviewLabel(snapshot)}: ${snapshot.review}`);
    if (snapshot.approvals.length)
        parts.push(`approved by ${snapshot.approvals.join(", ")}`);
    if (snapshot.assignees.length)
        parts.push(`assigned to ${snapshot.assignees.join(", ")}`);
    if (snapshot.labels.length)
        parts.push(`labels ${snapshot.labels.join(", ")}`);
    if (snapshot.closedBy.length)
        parts.push(`closed by ${snapshot.closedBy.join(", ")}`);
    const last = snapshot.comments.at(-1);
    if (last) parts.push(`last comment by ${last.author} at ${last.created}`);
    if (error) parts.push(`last check failed: ${error}`);
    if (watching) parts.push(`watching: ${watching}`);
    return `- ${name} "${snapshot.title}" (${snapshot.url}): ${parts.join("; ")}`;
}
