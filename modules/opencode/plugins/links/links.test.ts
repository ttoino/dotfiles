import assert from "node:assert/strict";
import { test } from "node:test";
import { changes as changeList, settle, summary } from "./changes.ts";
import { fromKey, key, label, parse, remote, type Forge } from "./items.ts";
import { row } from "./rows.ts";
import {
    fromGithub,
    fromGitlab,
    fromJira,
    githubPath,
    githubQuery,
    gitlabQuery,
    type Snapshot,
} from "./snapshot.ts";
import { fired, invalid, start, waiting } from "./watch.ts";

const changes = (before: Snapshot, after: Snapshot) =>
    changeList(before, after).map((change) => change.text);

const forges: Forge[] = [
    { domain: "github.com", forge: "github" },
    { domain: "gitlab.example.org", forge: "gitlab" },
];

const gitlabMr = (overrides: Record<string, unknown> = {}) => ({
    iid: "12",
    title: "Fix the thing",
    state: "opened",
    webUrl: "https://gitlab.example.org/group/project/-/merge_requests/12",
    draft: false,
    detailedMergeStatus: "NOT_APPROVED",
    headPipeline: { iid: "100", status: "RUNNING" },
    approvedBy: { nodes: [] },
    assignees: { nodes: [{ username: "me" }] },
    labels: { nodes: [] },
    notes: {
        nodes: [
            note("1", "me", "My own comment", "2026-01-01T10:00:00Z"),
            {
                ...note("2", "bot", "added 1 commit", "2026-01-01T10:01:00Z"),
                system: true,
            },
        ],
    },
    ...overrides,
});

function note(id: string, author: string, body: string, createdAt: string) {
    return {
        id: `gid://gitlab/Note/${id}`,
        system: false,
        body,
        createdAt,
        url: `https://gitlab.example.org/group/project/-/merge_requests/12#note_${id}`,
        author: { username: author },
    };
}

test("parses URLs and short references", () => {
    const here = { host: "gitlab.example.org", project: "group/project" };
    assert.deepEqual(
        parse(
            "https://gitlab.example.org/group/sub/project/-/merge_requests/7",
            forges,
        ),
        {
            forge: "gitlab",
            host: "gitlab.example.org",
            project: "group/sub/project",
            kind: "mr",
            number: 7,
        },
    );
    assert.equal(
        key(parse("https://github.com/owner/repo/pull/3", forges) as never),
        "github:github.com/owner/repo#3",
    );
    assert.equal(
        key(parse("!12", forges, here) as never),
        "gitlab:gitlab.example.org/group/project!12",
    );
    assert.equal(
        key(parse("other/thing#4", forges, here) as never),
        "gitlab:gitlab.example.org/other/thing#4",
    );
    assert.match(
        parse("https://elsewhere.org/a/b/-/issues/1", forges) as string,
        /isn't one of the forges/,
    );
    assert.match(parse("#1", forges) as string, /no project here/);
    assert.match(
        parse("!1", forges, { host: "github.com", project: "o/r" }) as string,
        /GitHub has no merge/,
    );
});

test("keys round-trip", () => {
    for (const value of [
        "gitlab:gitlab.example.org/a/b!1",
        "gitlab:gitlab.example.org/a/b#2",
        "github:github.com/o/r#3",
    ]) {
        assert.equal(key(fromKey(value)!), value);
    }
    assert.equal(label(fromKey("github:github.com/o/r#3")!), "o/r#3");
});

test("reads git remotes", () => {
    assert.deepEqual(remote("git@gitlab.example.org:group/project.git"), {
        host: "gitlab.example.org",
        project: "group/project",
    });
    assert.deepEqual(
        remote("ssh://git@gitlab.example.org:2222/group/project.git"),
        {
            host: "gitlab.example.org",
            project: "group/project",
        },
    );
    assert.deepEqual(remote("https://github.com/owner/repo"), {
        host: "github.com",
        project: "owner/repo",
    });
});

test("builds one query per kind and host", () => {
    const mr = gitlabQuery("group/project", "mr", [1, 2]);
    assert.match(mr, /mergeRequests\(iids: \["1","2"\], first: 2\)/);
    assert.match(mr, /notes\(filter: ONLY_COMMENTS, last: 50\)/);
    assert.doesNotMatch(mr, /issues\(/);
    const items = [
        fromKey("github:github.com/o/a#1")!,
        fromKey("github:github.com/o/b#2")!,
    ];
    assert.match(
        githubQuery(items),
        /r1: repository\(owner: "o", name: "b"\) \{\n {4}n2:/,
    );
    assert.deepEqual(githubPath(items, items[1]), ["r1", "n2"]);
});

test("reports what changed on a merge request, without your own comments", () => {
    const before = fromGitlab(gitlabMr(), "mr", "me");
    assert.equal(before.comments.length, 0);
    const after = fromGitlab(
        gitlabMr({
            detailedMergeStatus: "MERGEABLE",
            headPipeline: { status: "FAILED" },
            approvedBy: { nodes: [{ username: "reviewer" }] },
            notes: {
                nodes: [
                    note("1", "me", "My own comment", "2026-01-01T10:00:00Z"),
                    note(
                        "3",
                        "reviewer",
                        "Looks good,\n  one nit",
                        "2026-01-01T11:00:00Z",
                    ),
                    note("4", "me", "Thanks", "2026-01-01T12:00:00Z"),
                ],
            },
        }),
        "mr",
        "me",
    );
    assert.deepEqual(changes(before, after), [
        "pipeline failed",
        "merge status: mergeable",
        "approved by reviewer",
        "reviewer commented: Looks good, one nit (https://gitlab.example.org/group/project/-/merge_requests/12#note_3)",
    ]);
    assert.deepEqual(changes(after, after), []);
});

test("a transient merge status isn't a change", () => {
    const before = fromGitlab(gitlabMr(), "mr", "me");
    const checking = settle(
        before,
        fromGitlab(gitlabMr({ detailedMergeStatus: "CHECKING" }), "mr", "me"),
    );
    assert.deepEqual(changes(before, checking), []);
    assert.equal(checking.review, "not approved");
    const back = settle(checking, fromGitlab(gitlabMr(), "mr", "me"));
    assert.deepEqual(changes(checking, back), []);
});

test("a comment older than those fetched before isn't new", () => {
    const before = fromGitlab(
        gitlabMr({
            notes: {
                nodes: [note("5", "other", "Later", "2026-01-02T00:00:00Z")],
            },
        }),
        "mr",
        "me",
    );
    const after = fromGitlab(
        gitlabMr({
            notes: {
                nodes: [note("4", "other", "Earlier", "2026-01-01T00:00:00Z")],
            },
        }),
        "mr",
        "me",
    );
    assert.deepEqual(changes(before, after), []);
});

test("reports edited comments and wakes a review watch", () => {
    const before = fromGitlab(
        gitlabMr({
            notes: {
                nodes: [
                    note(
                        "3",
                        "reviewer",
                        "Initial review",
                        "2026-01-01T10:00:00Z",
                    ),
                ],
            },
        }),
        "mr",
        "me",
    );
    const same = fromGitlab(
        gitlabMr({
            notes: {
                nodes: [
                    note(
                        "3",
                        "reviewer",
                        "Initial review",
                        "2026-01-01T10:00:00Z",
                    ),
                ],
            },
        }),
        "mr",
        "me",
    );
    assert.deepEqual(changes(before, same), []);

    const edited = fromGitlab(
        gitlabMr({
            notes: {
                nodes: [
                    note(
                        "3",
                        "reviewer",
                        "Updated review",
                        "2026-01-01T10:00:00Z",
                    ),
                ],
            },
        }),
        "mr",
        "me",
    );
    const expected =
        "reviewer edited a comment: Updated review (https://gitlab.example.org/group/project/-/merge_requests/12#note_3)";
    assert.deepEqual(changes(before, edited), [expected]);

    const watch = start("review", before, Date.now() + 1000);
    assert.equal(fired(watch, before, same), undefined);
    assert.equal(fired(watch, before, edited), expected);
});

test("reads GitHub issues and pull requests", () => {
    const issue = (state: string, stateReason: string | null) => ({
        __typename: "Issue",
        number: 3,
        title: "Broken",
        state,
        stateReason,
        url: "https://github.com/o/r/issues/3",
        assignees: { nodes: [] },
        labels: { nodes: [{ name: "bug" }] },
        comments: { nodes: [] },
        closedByPullRequestsReferences: {
            nodes: [{ url: "https://github.com/o/r/pull/4" }],
        },
    });
    const open = fromGithub(issue("OPEN", null), "me");
    const closed = fromGithub(issue("CLOSED", "NOT_PLANNED"), "me");
    assert.deepEqual(changes(open, closed), ["closed (not planned)"]);
    assert.match(
        summary("o/r#3", closed),
        /^- o\/r#3 "Broken" \(https:\/\/github.com\/o\/r\/issues\/3\): closed \(not planned\); labels bug; closed by/,
    );

    const pr = (reviews: object[]) => ({
        __typename: "PullRequest",
        number: 4,
        title: "Fix",
        state: "OPEN",
        url: "https://github.com/o/r/pull/4",
        isDraft: false,
        reviewDecision: "CHANGES_REQUESTED",
        commits: {
            nodes: [{ commit: { statusCheckRollup: { state: "SUCCESS" } } }],
        },
        assignees: { nodes: [] },
        labels: { nodes: [] },
        comments: { nodes: [] },
        reviews: { nodes: reviews },
    });
    const review = (
        id: string,
        state: string,
        submittedAt: string,
        body = "",
    ) => ({
        id,
        state,
        body,
        submittedAt,
        url: `https://github.com/o/r/pull/4#pullrequestreview-${id}`,
        author: { login: "reviewer" },
    });
    const snapshot = fromGithub(
        pr([
            review("1", "APPROVED", "2026-01-01T00:00:00Z"),
            review(
                "2",
                "CHANGES_REQUESTED",
                "2026-01-02T00:00:00Z",
                "Please rename it",
            ),
        ]),
        "me",
    );
    // The later change request replaces the approval
    assert.deepEqual(snapshot.approvals, []);
    assert.equal(snapshot.review, "changes requested");
    assert.deepEqual(
        snapshot.comments.map((c) => c.body),
        ["[approved] ", "[changes requested] Please rename it"],
    );
});

test("builds sidebar rows", () => {
    const k = "gitlab:gitlab.example.org/group/project!12";
    assert.deepEqual(row(k, "group/project!12", undefined, "not found"), {
        key: k,
        label: "group/project!12",
        tone: "error",
        detail: "can't fetch it: not found",
    });

    const running = fromGitlab(gitlabMr(), "mr", "me");
    assert.equal(row(k, "x", running).tone, "warning");
    assert.equal(
        row(k, "x", running).detail,
        "pipeline running · not approved",
    );

    const failed = fromGitlab(
        gitlabMr({
            headPipeline: { status: "FAILED" },
            notes: {
                nodes: [note("3", "reviewer", "Hm", "2026-01-01T11:00:00Z")],
            },
        }),
        "mr",
        "me",
    );
    assert.equal(row(k, "x", failed).tone, "error");
    assert.match(row(k, "x", failed).detail, /last comment from reviewer$/);

    const passing = fromGitlab(
        gitlabMr({ headPipeline: { status: "SUCCESS" } }),
        "mr",
        "me",
    );
    assert.equal(row(k, "x", passing).tone, "success");
    assert.equal(row(k, "x", passing, "timeout").tone, "error");

    const merged = fromGitlab(
        gitlabMr({ state: "merged", headPipeline: { status: "FAILED" } }),
        "mr",
        "me",
    );
    assert.equal(row(k, "x", merged).tone, "muted");
    assert.match(row(k, "x", merged).detail, /^merged · /);
});

const pipeline = (status: string, iid = "100") =>
    fromGitlab(gitlabMr({ headPipeline: { iid, status } }), "mr", "me");

test("a new pipeline with the same result is a change", () => {
    assert.deepEqual(changes(pipeline("SUCCESS"), pipeline("SUCCESS")), []);
    assert.deepEqual(changes(pipeline("SUCCESS"), pipeline("SUCCESS", "101")), [
        "pipeline success",
    ]);
});

test("a pipeline watch waits for a pipeline that finishes after it starts", () => {
    const expires = Date.now() + 1000;
    const running = start("pipeline", pipeline("RUNNING"), expires);
    assert.equal(
        fired(running, pipeline("RUNNING"), pipeline("RUNNING")),
        undefined,
    );
    assert.equal(
        fired(running, pipeline("RUNNING"), pipeline("FAILED")),
        "pipeline failed",
    );

    const finished = start("pipeline", pipeline("SUCCESS"), expires);
    assert.match(waiting(finished, pipeline("SUCCESS")), /a new pipeline/);
    assert.equal(
        fired(finished, pipeline("SUCCESS"), pipeline("SUCCESS")),
        undefined,
    );
    assert.equal(
        fired(finished, pipeline("SUCCESS"), pipeline("RUNNING", "101")),
        undefined,
    );
    assert.equal(
        fired(finished, pipeline("RUNNING", "101"), pipeline("SUCCESS", "101")),
        "pipeline success",
    );

    const merged = fromGitlab(
        gitlabMr({
            state: "merged",
            headPipeline: { iid: "100", status: "SUCCESS" },
        }),
        "mr",
        "me",
    );
    assert.equal(
        fired(finished, pipeline("SUCCESS"), merged),
        "merged before a pipeline finished",
    );
});

test("review, merge and closed watches", () => {
    const expires = Date.now() + 1000;
    const before = fromGitlab(gitlabMr(), "mr", "me");
    const review = start("review", before, expires);
    assert.equal(fired(review, before, pipeline("FAILED")), undefined);
    const mergeable = fromGitlab(
        gitlabMr({ detailedMergeStatus: "MERGEABLE" }),
        "mr",
        "me",
    );
    assert.equal(fired(review, before, mergeable), undefined);
    const approved = fromGitlab(
        gitlabMr({ approvedBy: { nodes: [{ username: "reviewer" }] } }),
        "mr",
        "me",
    );
    assert.equal(fired(review, before, approved), "approved by reviewer");

    const merge = start("merge", before, expires);
    assert.equal(fired(merge, before, approved), undefined);
    assert.equal(
        fired(
            merge,
            before,
            fromGitlab(gitlabMr({ state: "merged" }), "mr", "me"),
        ),
        "merged",
    );

    const ticket = fromJira(
        jiraIssue("In Progress", "indeterminate"),
        "me",
        "https://jira.example.org",
    );
    assert.match(invalid("pipeline", ticket)!, /only merge requests/);
    assert.equal(invalid("closed", ticket), undefined);
    assert.match(
        invalid(
            "merge",
            fromGitlab(gitlabMr({ state: "merged" }), "mr", "me"),
        )!,
        /only merge|already merged/,
    );
});

function jiraIssue(status: string, category: string, comments: object[] = []) {
    return {
        key: "PROJ-7",
        fields: {
            summary: "Do the thing",
            status: { name: status, statusCategory: { key: category } },
            resolution: category === "done" ? { name: "Done" } : null,
            assignee: { name: "me", displayName: "Me" },
            labels: ["backend"],
            comment: { comments },
        },
    };
}

test("reads Jira tickets", () => {
    const jira = "jira.example.org";
    assert.equal(
        key(parse("PROJ-7", forges, undefined, jira) as never),
        "jira:jira.example.org/PROJ-7",
    );
    assert.equal(
        key(
            parse(
                "https://jira.example.org/browse/PROJ-7",
                forges,
                undefined,
                jira,
            ) as never,
        ),
        "jira:jira.example.org/PROJ-7",
    );
    assert.match(parse("PROJ-7", forges) as string, /Jira isn't set up/);
    assert.match(
        parse(
            "https://other.org/browse/PROJ-7",
            forges,
            undefined,
            jira,
        ) as string,
        /isn't the Jira/,
    );
    assert.equal(label(fromKey("jira:jira.example.org/PROJ-7")!), "PROJ-7");

    const base = "https://jira.example.org";
    const open = fromJira(
        jiraIssue("In Progress", "indeterminate"),
        "me",
        base,
    );
    assert.equal(open.url, "https://jira.example.org/browse/PROJ-7");
    const comment = {
        id: "55",
        author: { name: "boss" },
        body: "Any news?",
        created: "2026-01-01T10:00:00.000+0000",
    };
    const review = fromJira(
        jiraIssue("In Review", "indeterminate", [comment]),
        "me",
        base,
    );
    assert.deepEqual(changes(open, review), [
        "status: in review",
        "boss commented: Any news? (https://jira.example.org/browse/PROJ-7?focusedCommentId=55)",
    ]);
    const closed = fromJira(jiraIssue("Closed", "done", [comment]), "me", base);
    assert.deepEqual(changes(review, closed), [
        "closed (done)",
        "status: closed",
    ]);
});
