---
name: repo-layout
description: Locate, clone, and resolve paths of repositories under ~/Projects. Use when checking whether a repository or its documentation is already cloned before fetching it from the network, when cloning, when deciding where a repository belongs, or when a clone may be out of date. Covers the <host>/<owner>/<repo> layout, forks, pclone, and safe fetching.
---

# Repository layout

Every repository has one place, derived from where it lives upstream:

    ~/Projects/<host>/<owner>/<repo>

The hosts and the directory come from `~/.config/projects/config.json`, which
the dotfiles generate. Read it rather than assuming:

    jq . ~/.config/projects/config.json    # nix shell nixpkgs#jq if jq is missing

- `<host>` is the name of the host whose `domain` the URL uses, such as
  `github` for `github.com`.
- `<owner>` is only the repository's immediate parent namespace upstream: a
  GitLab project `group/subgroup/repo` goes in `<host>/subgroup/repo`. When the
  host has a `stripPrefix`, that top-level group is removed first, since the
  host name stands in for it. A project directly in that group (`group/repo`)
  then has no owner, and pclone rejects it.
- A fork goes under the **upstream** owner, not the fork's. The upstream is
  `origin` and the fork is a remote named `mine`. Older clones may differ, so
  check `git remote -v` rather than trusting `origin`.
- A repository without a remote goes where it would be published.
- Never nest a repository inside another one.

## Prefer a local clone

Look before fetching anything over the network:

    ls -d ~/Projects/*/*/<repo> ~/Projects/*/*/*/<repo> 2>/dev/null

Grepping a clone returns the actual source rather than rendered prose. Go to
the network only when the material isn't cloned, or when the answer depends on
changes newer than the clone.

## Fetching and reading upstream

`git fetch` is always safe; it never touches a working tree. Clones drift,
sometimes by hundreds of commits, so measure before trusting one:

    git -C <clone> fetch origin
    git -C <clone> rev-list --count HEAD..origin/HEAD

Reading current upstream content needs no pull, and leaves uncommitted work
alone:

    git -C <clone> show origin/HEAD:<path>
    git -C <clone> grep <pattern> origin/HEAD -- <directory>

In a blobless clone (below), `git grep origin/HEAD` downloads every file it
reads that the checkout doesn't have, one at a time. When the clone is on its
default branch and current, grep the working tree instead.

A main clone may be pulled with `--ff-only` once it is on its default branch and
clean. Check both first, because some hold uncommitted work:

    git -C <clone> status --porcelain      # must be empty
    git -C <clone> branch --show-current   # must match origin/HEAD

Worktrees follow different rules; see the `git-worktrees` skill.

## Cloning

Use `pclone`. It applies the rules above, refuses to nest inside another
repository, and prints only the final path on stdout:

    pclone git@github.com:NixOS/nixpkgs.git
    # -> ~/Projects/github/NixOS/nixpkgs
    cd "$(pclone https://gitlab.gnome.org/GNOME/gtk)"

- It accepts SSH, `ssh://` and HTTPS URLs from the configured hosts, and lists
  them when given another one.
- `pclone -n <url>` is a dry run that prints the path and commands.
- Arguments after `--` go to `git clone`: `pclone <url> -- --depth 1`.
- If the target exists, it prints the path and exits 0.

For a fork, pclone asks `gh` or `glab` whether the URL is one and, if so,
clones the upstream as `origin` and adds the fork as `mine`. Pass the upstream
yourself when you know it, since the lookup can fail (an expired login, for
example) and then pclone clones the URL as-is:

    pclone git@github.com:me/nixpkgs.git --upstream git@github.com:NixOS/nixpkgs.git
    # -> ~/Projects/github/NixOS/nixpkgs  (origin = NixOS, mine = me)

`--no-detect` skips the lookup.

### Large repositories

`pclone -b <url>` (`--blobless`) clones with `--filter=blob:none`: complete
history (log, merge-base, `git cherry`, tags), but a file's contents are only
downloaded when something reads them. Use it for monorepos and large
reference repositories. Old contents then need the network: `log -p` or
`blame` on old revisions are slow the first time, and `git backfill` downloads
contents in batches when a lot of history is needed.

Avoid `--depth 1` for anything you work in. Shallow history breaks merge-base,
`git cherry`, `tag --contains` and rebasing, and fetches add history back
anyway.

`update-projects --compact <clone>...` turns an existing full clone blobless
in place. It refuses while any checkout has uncommitted changes, an operation
is in progress, or a commit exists on no remote. Ask before running it.

Before compacting, check whether the space is history at all: after an
upstream history rewrite, most of a clone can be unreachable objects, which
maintenance deletes without compacting.

### Maintenance

pclone and update-projects register every clone with `git maintenance`, whose
timers prefetch from the remotes hourly and repack in the background
(geometric strategy, which also deletes unreachable objects). The registered
clones are listed in `~/.local/state/git/maintenance.gitconfig`; check one
with `git config --file ~/.local/state/git/maintenance.gitconfig --get-all
maintenance.repo`.

## Keeping everything current

`update-projects` fetches and fast-forwards every clean main clone, installs
dependencies where they changed, registers clones for maintenance, and reports
merged worktrees and clones that don't match the layout. A timer may run it
daily; it installs packages, so ask before running it yourself.
