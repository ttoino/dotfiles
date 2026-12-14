---
name: waiting-for-ci
description: Wait for a CI pipeline, deployment or other slow external process without polling. Use after pushing, when a merge request or pull request has running checks, or whenever the next step depends on something finishing elsewhere.
---

# Waiting for CI

Never poll: no repeated status checks, no `sleep` loops, no extra turns spent
asking whether it's done. Pick the first option that fits and then keep working
or end the turn.

## 1. A blocking CLI in a background shell (preferred)

Run a command that only exits when the pipeline finishes, with the shell tool's
`background: true`. The session is notified when it exits.

    gh run watch <run-id> --exit-status                 # GitHub Actions
    glab ci status --live --compact --branch <branch>   # GitLab (add --repo or -R outside the clone)

Read the final output for the result rather than relying on the exit code:
both CLIs can exit non-zero on network errors. With `gh`, confirm with
`gh run view <run-id> --json conclusion,jobs`.

A push can take a few seconds to create its run. Find it by commit rather than
guessing: `gh run list --commit <sha>`.

## 2. A Code Mode automation

When no blocking CLI fits (the status is only available through an MCP tool,
for example), create an automation with a `code` action on an `every` trigger.
It checks without the model:

- keep progress in `state`, and return nothing until the pipeline reaches a
  final state;
- then return `{ done: true, send: { prompt } }` with the status and any
  failing jobs;
- always set `expires`, so a stuck pipeline can't keep it running.

## 3. An event trigger

If an MCP server sends an event for it (check with `opencode.list_mcp_events`),
use an `event` trigger instead of a timer.

## When it finishes

Report the conclusion and, for failures, the failing jobs and the relevant part
of their logs. Don't retry a failed job without understanding why it failed.
