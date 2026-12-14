import type { Snapshot } from "./snapshot.ts";

export type Tone = "error" | "warning" | "success" | "muted";

// What the sidebar shows for one link
export interface Row {
    readonly key: string;
    readonly label: string;
    readonly title?: string;
    readonly url?: string;
    readonly tone: Tone;
    readonly detail: string;
}

const FAILED = new Set(["failed", "failure", "error"]);
const RUNNING = new Set([
    "running",
    "pending",
    "created",
    "preparing",
    "waiting for resource",
    "expected",
]);

export function tone(snapshot: Snapshot | undefined, error?: string): Tone {
    if (!snapshot) return error ? "error" : "muted";
    if (snapshot.state !== "open") return "muted";
    if (error || (snapshot.pipeline && FAILED.has(snapshot.pipeline)))
        return "error";
    if (snapshot.review === "changes requested") return "warning";
    if (snapshot.pipeline && RUNNING.has(snapshot.pipeline)) return "warning";
    return "success";
}

export function row(
    key: string,
    label: string,
    snapshot: Snapshot | undefined,
    error?: string,
    watching?: string,
): Row {
    if (!snapshot) {
        return {
            key,
            label,
            tone: tone(snapshot, error),
            detail: error ? `can't fetch it: ${error}` : "not fetched yet",
        };
    }
    const parts: string[] = [];
    if (snapshot.state !== "open")
        parts.push(
            snapshot.reason
                ? `${snapshot.state} (${snapshot.reason})`
                : snapshot.state,
        );
    if (snapshot.draft) parts.push("draft");
    if (snapshot.pipeline) parts.push(`pipeline ${snapshot.pipeline}`);
    if (snapshot.review) parts.push(snapshot.review);
    if (snapshot.approvals.length)
        parts.push(`approved by ${snapshot.approvals.join(", ")}`);
    const last = snapshot.comments.at(-1);
    if (last && snapshot.state === "open")
        parts.push(`last comment from ${last.author}`);
    if (error) parts.push(`check failed: ${error}`);
    if (watching) parts.push(`watching ${watching}`);
    return {
        key,
        label,
        title: snapshot.title,
        url: snapshot.url,
        tone: tone(snapshot, error),
        detail: parts.join(" · ") || snapshot.state,
    };
}
