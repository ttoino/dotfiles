## Local repositories

Every Git repository lives at `@directory@/<host>/<owner>/<repo>`, where
`<host>` is one of:

@hosts@

Worktrees go one level down in @worktrees@, as `<name>/<repo>`, and never
inside a main clone.

- Before fetching source or documentation from the network, look for a clone:
  `ls -d @directory@/*/*/<repo>`. Grepping a clone gives the actual source and
  answers questions about the whole corpus.
- `git fetch` is always safe. To read upstream content, use
  `git -C <clone> show origin/HEAD:<path>` rather than pulling.
- Main clones are mostly read-only. Pull one only with `--ff-only`, on its
  default branch, and with a clean tree; do work in a worktree.
- Never pull a worktree in plan mode, and outside it only one you're working in.

Load `repo-layout` to find, place or clone a repository, and `git-worktrees` to
create, move or remove a worktree.
