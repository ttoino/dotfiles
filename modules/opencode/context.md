# Global agent guide

## Environment

@system@
Software comes from Nix, so never install anything globally (`npm -g`,
`pip install --user`, `curl | sh`, a package manager).

- Files under `~/.config` and `/etc` that link into `/nix/store` are generated.
  Change the dotfiles that produce them, never the file itself.
- For a tool that isn't installed, use `nix shell nixpkgs#<package>` or
  `nix run nixpkgs#<package>`.
- Project toolchains (Node, Rust, Go, Python, ...) come from the repository's
  `.envrc`, which loads shells from the `ooo` flake: `use ooo node24 rust`. Shell
  commands load it automatically. When a repository has none, suggest
  `mkenvrc <shell>...` rather than installing the toolchain.

Load the `nix` skill for anything beyond that: finding packages, NixOS or Home
Manager options, flakes and dev shells.

## Shell commands

Commands run in a scope with memory limits, and the first one in a repository
can take a minute while its toolchain is cached.

- Run servers, watchers and long builds in the background, not in the
  foreground with a timeout.
- Never wait with `sleep` or by checking repeatedly. Background commands report
  when they finish; for CI, load the `waiting-for-ci` skill.

## Git

**Ask for explicit permission before `git commit`, `git push`, or any other
command that changes a repository's history, branches, or remotes.** Never
assume that an earlier approval covers a later change.

- Never rewrite history on shared or default branches, and never discard
  uncommitted work you didn't make (`reset --hard`, `checkout -- .`, `clean`,
  `stash drop`).
- PRs/MRs should be a single commit (amend and push with `--force-with-lease`
  for follow-up fixes), or multiple semantic commits with fixes folded into
  their respective commit; prefer splitting multiple commits into stacked
  PRs/MRs.
- Before committing, load the `git-commits` skill.

## Skills and tools

Use a skill or an MCP server whenever one covers the task; they are more
accurate than general knowledge. In particular, check NixOS and Home Manager
options and packages with the `nix` MCP server instead of guessing their names.
