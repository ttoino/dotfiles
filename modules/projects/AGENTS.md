# Projects

The `projects` module (`dev` trait) lays out `~/Projects` from `ooo.projects`:

- `hosts.<name>`: repositories from `domain` go in `<name>/<owner>/<repo>`, without the
  `stripPrefix` group. The generic layer has github, freedesktop and gnome; later
  layers add their own.
- `worktrees`: directories with worktrees, as `<name>/<repo>`
- `trusted`: directories whose `.envrc` files direnv loads without `direnv allow`,
  along with the worktrees. List only owners whose code you trust, since a repository
  can ship its own `.envrc`.

It creates the directories and writes `~/.config/projects/config.json`, which
`pclone` (clones a URL into its place) and `update-projects` (fetches, fast-forwards
and installs every repository) read.

It also adds a "Local repositories" section to OpenCode's `AGENTS.md`, from
`modules/projects/context.md`, and the `repo-layout` and `git-worktrees` skills.
