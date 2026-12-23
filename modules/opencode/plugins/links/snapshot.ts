import type { Item } from "./items.ts";

export interface Comment {
    readonly id: string;
    readonly author: string;
    readonly body: string;
    readonly url: string;
    readonly created: string;
}

export interface Snapshot {
    readonly kind: "mr" | "pr" | "issue" | "ticket";
    readonly title: string;
    readonly url: string;
    readonly state: "open" | "merged" | "closed";
    readonly reason?: string;
    readonly draft?: boolean;
    readonly pipeline?: string;
    // Tells a new pipeline from an earlier one with the same result
    readonly pipelineID?: string;
    readonly review?: string;
    readonly approvals: readonly string[];
    readonly assignees: readonly string[];
    readonly labels: readonly string[];
    // Only from other people, oldest first
    readonly comments: readonly Comment[];
    readonly closedBy: readonly string[];
}

const COMMENTS = 20;
// Skip system notes so they don't push out comments that get edited in place
const NOTES = `notes(filter: ONLY_COMMENTS, last: 50) { nodes { id body createdAt url author { username } } }`;
const GITLAB_COMMON = `iid title state webUrl
    assignees { nodes { username } }
    labels { nodes { title } }
    ${NOTES}`;

// One query per GitLab project for all its linked merge requests, and another
// for its issues: both in one query go over GitLab's complexity limit
export function gitlabQuery(
    project: string,
    kind: "mr" | "issue",
    numbers: number[],
): string {
    const iids = JSON.stringify(numbers.map(String));
    // Passing first stops GitLab from billing the connection at its default page size
    const args = `iids: ${iids}, first: ${numbers.length}`;
    const field =
        kind === "mr"
            ? `mergeRequests(${args}) { nodes {
      ${GITLAB_COMMON}
      draft detailedMergeStatus
      headPipeline { iid status }
      approvedBy { nodes { username } }
    } }`
            : `issues(${args}) { nodes {
      ${GITLAB_COMMON}
    } }`;
    return `query {
  currentUser { username }
  project(fullPath: ${JSON.stringify(project)}) {
    ${field}
  }
}`;
}

const GITHUB_COMMON = `number title state url
    assignees(first: 10) { nodes { login } }
    labels(first: 20) { nodes { name } }
    comments(last: ${COMMENTS}) { nodes { id body createdAt url author { login } } }`;

// One query per GitHub host for every linked issue and pull request
export function githubQuery(items: readonly Item[]): string {
    const repos = new Map<string, number[]>();
    for (const item of items)
        repos.set(item.project, [
            ...(repos.get(item.project) ?? []),
            item.number,
        ]);
    const parts = [...repos].map(([project, numbers], r) => {
        const [owner, name] = project.split("/");
        const fields = numbers.map(
            (n) => `n${n}: issueOrPullRequest(number: ${n}) {
      __typename
      ... on PullRequest {
        ${GITHUB_COMMON}
        isDraft reviewDecision
        commits(last: 1) { nodes { commit { oid statusCheckRollup { state } } } }
        reviews(last: ${COMMENTS}) { nodes { id state body submittedAt url author { login } } }
      }
      ... on Issue {
        ${GITHUB_COMMON}
        stateReason
        closedByPullRequestsReferences(first: 10) { nodes { url } }
      }
    }`,
        );
        return `r${r}: repository(owner: ${JSON.stringify(owner)}, name: ${JSON.stringify(name)}) {
    ${fields.join("\n    ")}
  }`;
    });
    return `query {
  viewer { login }
  ${parts.join("\n  ")}
}`;
}

// The alias githubQuery gives an item's repository and number
export function githubPath(
    items: readonly Item[],
    item: Item,
): [string, string] {
    const projects = [...new Set(items.map((i) => i.project))];
    return [`r${projects.indexOf(item.project)}`, `n${item.number}`];
}

type Json = any;

const names = (nodes: Json, field: string): string[] =>
    (nodes?.nodes ?? []).map((n: Json) => n?.[field]).filter(Boolean);

// GraphQL enums, such as CHANGES_REQUESTED, as words
const words = (value: unknown) =>
    typeof value === "string"
        ? value.toLowerCase().replaceAll("_", " ")
        : undefined;

export function fromGitlab(
    node: Json,
    kind: "mr" | "issue",
    me: string,
): Snapshot {
    const state =
        node.state === "merged"
            ? "merged"
            : node.state === "opened"
              ? "open"
              : "closed";
    const comments: Comment[] = (node.notes?.nodes ?? [])
        .filter(
            (n: Json) =>
                !n.system && n.author?.username && n.author.username !== me,
        )
        .map((n: Json) => ({
            id: String(n.id),
            author: n.author.username,
            body: n.body ?? "",
            url: n.url ?? node.webUrl,
            created: n.createdAt,
        }));
    return {
        kind,
        title: node.title,
        url: node.webUrl,
        state,
        draft: kind === "mr" ? Boolean(node.draft) : undefined,
        pipeline: words(node.headPipeline?.status),
        pipelineID: node.headPipeline?.iid ?? undefined,
        review: kind === "mr" ? words(node.detailedMergeStatus) : undefined,
        approvals: names(node.approvedBy, "username"),
        assignees: names(node.assignees, "username"),
        labels: names(node.labels, "title"),
        comments: sortComments(comments),
        closedBy: [],
    };
}

export function fromGithub(node: Json, me: string): Snapshot {
    const pr = node.__typename === "PullRequest";
    const state =
        node.state === "MERGED"
            ? "merged"
            : node.state === "OPEN"
              ? "open"
              : "closed";
    const comments: Comment[] = (node.comments?.nodes ?? [])
        .filter((c: Json) => c.author?.login && c.author.login !== me)
        .map((c: Json) => ({
            id: String(c.id),
            author: c.author.login,
            body: c.body ?? "",
            url: c.url,
            created: c.createdAt,
        }));
    const reviews: Json[] = (node.reviews?.nodes ?? []).filter(
        (r: Json) => r.author?.login && r.author.login !== me,
    );
    for (const r of reviews) {
        if (r.state === "PENDING") continue;
        const verdict = r.state === "COMMENTED" ? "" : `[${words(r.state)}] `;
        if (!verdict && !r.body) continue;
        comments.push({
            id: String(r.id),
            author: r.author.login,
            body: verdict + (r.body ?? ""),
            url: r.url,
            created: r.submittedAt,
        });
    }
    // A reviewer's latest verdict counts, so a later change request cancels an approval
    const latest = new Map<string, string>();
    for (const r of reviews)
        if (r.state !== "COMMENTED" && r.state !== "PENDING")
            latest.set(r.author.login, r.state);
    return {
        kind: pr ? "pr" : "issue",
        title: node.title,
        url: node.url,
        state,
        reason: pr ? undefined : words(node.stateReason),
        draft: pr ? Boolean(node.isDraft) : undefined,
        pipelineID: pr ? node.commits?.nodes?.[0]?.commit?.oid : undefined,
        pipeline: pr
            ? words(node.commits?.nodes?.[0]?.commit?.statusCheckRollup?.state)
            : undefined,
        review: pr ? words(node.reviewDecision) : undefined,
        approvals: [...latest]
            .filter(([, s]) => s === "APPROVED")
            .map(([login]) => login),
        assignees: names(node.assignees, "login"),
        labels: names(node.labels, "name"),
        comments: sortComments(comments),
        closedBy: names(node.closedByPullRequestsReferences, "url"),
    };
}

const sortComments = (comments: Comment[]) =>
    comments.sort((a, b) => a.created.localeCompare(b.created));

export const JIRA_FIELDS = "summary,status,assignee,labels,comment,resolution";

const jiraUser = (user: Json): string | undefined =>
    user?.name ?? user?.accountId ?? undefined;

// An issue from Jira's REST API (version 2), with its status as the review
export function fromJira(issue: Json, me: string, base: string): Snapshot {
    const fields = issue.fields ?? {};
    const url = `${base}/browse/${issue.key}`;
    const done = fields.status?.statusCategory?.key === "done";
    const comments: Comment[] = (fields.comment?.comments ?? [])
        .slice(-COMMENTS)
        .filter((c: Json) => jiraUser(c.author) && jiraUser(c.author) !== me)
        .map((c: Json) => ({
            id: String(c.id),
            author: jiraUser(c.author)!,
            body: c.body ?? "",
            url: `${url}?focusedCommentId=${c.id}`,
            created: new Date(c.created).toISOString(),
        }));
    const assignee = jiraUser(fields.assignee);
    return {
        kind: "ticket",
        title: fields.summary ?? "",
        url,
        state: done ? "closed" : "open",
        reason: done ? words(fields.resolution?.name) : undefined,
        review: words(fields.status?.name),
        approvals: [],
        assignees: assignee ? [assignee] : [],
        labels: fields.labels ?? [],
        comments: sortComments(comments),
        closedBy: [],
    };
}
