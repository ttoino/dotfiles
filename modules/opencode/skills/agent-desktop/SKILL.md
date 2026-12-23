---
name: agent-desktop
description: Use the agent-desktop MCP tools to run a separate headless desktop. Covers launching host GUI apps and project commands with the project's direnv environment, and watching a session.
---

# Agent desktop

The `agent-desktop` MCP tools control a separate headless desktop with its own
private home. Host-installed apps such as kitty and Firefox are on its `PATH`,
but the desktop does not inherit the agent shell's environment.

## Project commands and apps

Pass the absolute project directory as `cwd`, and load the project environment
inside the session with `direnv exec`:

    desktop_launch(session, ["direnv", "exec", ".", "--", "pnpm", "dev"], cwd="/path/to/project")
    desktop_launch(session, ["direnv", "exec", ".", "--", "kitty"], cwd="/path/to/project")

Commands run detached. Redirect output to a file inside the project if you need
to read it.

The session home is not your home, so apps use default configuration unless the
session uses a named profile.

## Watching

The agent does not need a viewer. To watch a session, run
`agent-desktop view SESSION` in a terminal on the host; the viewer is read-only
and closing it leaves the desktop running.
