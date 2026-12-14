---
name: git-commits
description: Write and make Git commits. Use before running `git commit`, when staging changes, splitting work into commits, or writing a commit message. Covers message style, what goes in one commit, and checks before committing.
---

# Commits

Only commit after the user has explicitly asked for it. An approval covers the
commit it was given for, not later ones.

## The repository's conventions come first

Before writing a message, look for the repository's own rules and follow them
over the defaults below:

- an `AGENTS.md`, `CONTRIBUTING.md` or a skill that describes commits;
- a commit template (`git config commit.template`) or a commit-msg hook;
- the style of recent history: `git log --oneline -20`. Match its prefixes
  (`feat:`, `fix(scope):`, `[component]`), ticket references and length.

Use the configured identity. Don't pass `--author`, `-c user.name` or
`-c user.email` unless the user asks for a different author.

## Default message style

When the repository has no convention:

- Imperative mood, sentence case, no trailing period: `Add retry to the
  uploader`, not `Added retries.` or `adds retry`.
- A subject of about 50 characters, at most 72, saying what the commit does.
- Common verbs: `Add`, `Remove`, `Fix`, `Use`, `Update`, `Move`, `Show`, `Make`,
  `Set`, `Switch`, `Restructure`, `Migrate`, `Format`, `Get`, `List`,
  `Regenerate`, `Upgrade`, `Bump`, `Apply`.
- A body only when the subject can't carry the why: a blank line after the
  subject, wrapped at 72 columns, explaining the reason and any non-obvious
  consequence. Don't restate the diff.

## What goes in a commit

- One logical change per commit. Formatting, renames and behaviour changes go
  in separate commits.
- Every commit should build and pass the checks the repository runs.
- Stage deliberately: `git add <paths>` or `git add -p`, then review
  `git diff --cached`. Don't commit secrets, generated files the repository
  ignores elsewhere, or unrelated changes that happened to be in the tree.
- Run the repository's formatter and checks before committing.

## Afterwards

- Never amend, rebase or squash commits that have been pushed unless the user
  asks for it.
- Don't push as part of committing; pushing needs its own approval.
