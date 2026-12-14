---
name: git-worktrees
description: Create, move, and remove Git worktrees under ~/Projects. Use when starting work on a branch, ticket or change, adding a branch in a new worktree, initialising submodules or dependencies in a worktree, pulling inside a worktree, or cleaning up merged worktrees and branches.
---

# Worktrees

Changes are made in worktrees, not in main clones, which stay on their default
branch. Worktrees live in the directories listed under `worktrees` in
`~/.config/projects/config.json` (relative to its `directory`), one level down:

    ~/Projects/<worktree-dir>/<name>/<repo>

`<name>` is what the work is about: a ticket when there is one, otherwise a
short slug. It is named for the work, not the branch, so it stays accurate when
the branch is renamed. One name may hold worktrees of several repositories
(`scratch/login-flow/api` next to `scratch/login-flow/web`). Never put a
worktree inside a main clone or a `<repo>/.worktrees/` directory.

A second worktree of the same repository under one name gets a `-<specifier>`
suffix: `scratch/login-flow/api` next to `scratch/login-flow/api-review`. Each
needs its own branch, because Git won't check out a branch in two places.

Branch names follow the conventions in AGENTS.md or the repository. Without
any, use the worktree's `<name>`, plus its specifier.

Main clone paths and cloning are covered by the `repo-layout` skill.

## Creating a worktree

Branch off the remote default branch, read from `origin/HEAD` rather than
assumed, because it is not always `main`:

    R=~/Projects/github/<owner>/<repo>
    git -C $R fetch origin
    base=$(git -C $R symbolic-ref --short refs/remotes/origin/HEAD)
    git -C $R worktree add ~/Projects/scratch/<name>/<repo> -b <branch> "$base"

If `origin/HEAD` is missing, set it with `git -C $R remote set-head origin --auto`.

To move an existing branch out of a main clone into a worktree, switch the clone
back to its default branch first:

    git -C $R switch "$(git -C $R symbolic-ref --short refs/remotes/origin/HEAD | sed 's|^origin/||')"
    git -C $R worktree add ~/Projects/scratch/<name>/<repo> <branch>

## Setting it up

- **Toolchain:** a Git hook copies the main clone's `.envrc` into the new
  worktree, and the worktree directories are trusted, so the toolchain loads
  without `direnv allow`. Don't use `--no-checkout`, which skips the hook.
- **Submodules** aren't populated by `worktree add`:

      git -C <worktree> submodule update --init --recursive

- **Dependencies** aren't shared. A new worktree has no `node_modules`,
  `.venv` or `target`, and needs its own install before it builds.
- **Blobless clones** download the contents a new worktree checks out, so
  creating one needs the network when its base differs from the main clone.

## Pulling inside a worktree

Never pull a worktree in plan mode. Outside plan mode, pull one only while
working on it: worktrees hold work in progress that a pull can conflict with.
To read upstream content without touching the tree, use
`git show origin/HEAD:<path>`.

## Deciding whether a branch is merged

This needs positive evidence. Being zero commits ahead is **not** evidence,
since a branch that was never committed to is also zero ahead. Accept either:

    git cherry origin/<default> <branch>     # every line starts with '-': patch-merged
    git log origin/<default> --grep="Merge branch '<branch>'"

## Removing a worktree

Always go through Git, so the main clone's records stay consistent. Never
`rm -rf` a worktree.

    git -C $R worktree remove ~/Projects/scratch/<name>/<repo>
    git -C $R branch -d <branch>

`git branch -d` checks the branch against the main clone's current HEAD, not
`origin/<default>`, so fast-forward the default branch first or a merged branch
is refused as "not fully merged". Use `-D` only when the branch was squash- or
rebase-merged (`git cherry` shows `-` but the tip isn't an ancestor), and note
the SHA before deleting. Remove a worktree only after its work is merged or the
user says so; it may hold uncommitted changes.

## Moving a worktree or a main clone

After moving either, run `git worktree repair` from the main clone (with the
worktree paths as arguments when both moved). `repair` doesn't fix submodules:
a submodule's `.git` file and the `core.worktree` in
`<main>/.git/worktrees/<name>/modules/<sub>/config` hold absolute paths that
must be corrected by hand.
