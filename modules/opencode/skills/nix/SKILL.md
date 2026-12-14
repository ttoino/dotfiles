---
name: nix
description: Use Nix on this machine. Use when a command or tool is missing, when finding a package or a NixOS or Home Manager option, when a project needs a toolchain or an `.envrc`, or when evaluating, building or checking a flake. Covers `nix shell`, `nix run`, dev shells from the `ooo` flake, and common flake pitfalls.
---

# Nix

## Running a tool that isn't installed

    nix run nixpkgs#cowsay -- hello                  # one program, once
    nix shell nixpkgs#jq nixpkgs#sqlite -c jq ...    # several, for one command

Unfree packages need `NIXPKGS_ALLOW_UNFREE=1` and `--impure`. Never install
packages into a profile (`nix profile install`, `nix-env -i`) as a workaround.

To find the package that provides something, ask the `nix` MCP server (it
searches nixpkgs, NixOS options and Home Manager options), or run
`nix search nixpkgs <term>`. Check option names there instead of guessing them.

## Project toolchains

Toolchains come from dev shells in the `ooo` flake, the deployed dotfiles. List
them with:

    nix eval ooo#devShells.x86_64-linux --apply builtins.attrNames

A repository's `.envrc` loads them: `use ooo node24 rust` stacks the `node24`
and `rust` shells. Shell commands load the `.envrc` of their working directory
automatically. To add one, run `mkenvrc <shell>...` in the repository (it
refuses to overwrite an existing `.envrc`). `.envrc` files are ignored globally,
so they never show up in `git status`.

The shells follow a repository's own pins where they can: `rustup` reads
`rust-toolchain.toml`, Go downloads the toolchain in `go.mod`, `uv` reads
`.python-version`, and bazelisk reads `.bazelversion`. Node shells are per major
version (`node22`, `node24`, ...), and corepack provides the pnpm or yarn in
`package.json`'s `packageManager`.

Without an `.envrc`, run a command in a shell directly:

    nix develop ooo#node24 --command pnpm install

If a repository has its own `flake.nix`, its `.envrc` should be `use flake`.

When the environment looks stale after the `.envrc` or the shell changed, run
`direnv reload` in the repository.

## Working on a flake

- Flakes only see files that Git tracks. A new file must be `git add`ed (it
  doesn't need to be committed) before `nix build`, `nix eval` or
  `nix flake check` can see it, or evaluation fails with "path does not exist".
- The "Git tree is dirty" warning is harmless.
- Evaluate before building. It is much faster and catches most mistakes:

      nix eval .#nixosConfigurations.<host>.config.<option>
      nix eval --raw .#nixosConfigurations.<host>.config.system.build.toplevel.drvPath

- Run the flake's checks and formatter before committing: `nix flake check`,
  `nix fmt`.
- Compare two configurations by their derivations, not by building them:
  `nix run nixpkgs#nix-diff -- <old.drv> <new.drv>`.
- Never apply a configuration (`nixos-rebuild switch`, `system-manager switch`,
  `home-manager switch`) without asking first: it changes the running system.
