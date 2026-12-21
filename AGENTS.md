# AGENTS.md — Coding Agent Guide for this Repository

## Overview

This is a **Nix Flake-based dotfiles repository** managing system configurations for
two NixOS machines (`finn` — laptop, `prismo` — server) and a Nintendo Switch (`bmo`,
Ubuntu with system-manager) using a modular architecture built on **Nix Flakes + Home
Manager**. The primary language is **Nix**; there is no traditional build system, test
suite, or linter — everything is declarative.

## Build / Deploy Commands

```bash
# Build a specific host (CI uses this)
nix build .#nixosConfigurations.finn.config.system.build.toplevel
nix build .#nixosConfigurations.prismo.config.system.build.toplevel

# Deploy to the current machine
sudo nixos-rebuild switch --flake .#<host>    # host = finn | prismo
sudo nixos-rebuild test --flake .#<host>      # test without switching boot entry

# Build and deploy a system-manager host (other distributions)
nix build .#systemConfigs.bmo
system-manager switch --sudo --flake .#bmo

# Validate the flake (evaluates all outputs, catches syntax/eval errors)
nix flake check

# Build an individual custom package
nix build .#<package>   # e.g. mopidy-marceline, mopidy-dynamic, beets-fetchartist

# Format all Nix files (uses nixfmt via the flake)
nix fmt

# Update all flake inputs (also done weekly by CI via update-flake-lock)
nix flake update

# Enter the dev shell (provides agenix-rekey, nix-update, wireguard-tools)
nix develop          # or just `direnv allow` — .envrc runs `use flake`
```

**There is no test suite.** CI (`.github/workflows/ci.yml`) only builds every host
configuration. Validate changes by running `nix flake check` or building the relevant
host locally.

## Secrets

Secrets are encrypted with **agenix + agenix-rekey** (age encryption, ed25519 SSH keys).
Secrets are personal, so they live in `personal/`: each source `.age` file sits next to
the `.nix` file that declares it, and secrets shared by several hosts go in
`personal/secrets/`. `personal/hosts/<name>/secrets/{home,nixos}` only holds the
rekeyed output that `agenix rekey` generates.
The agenix CLI uses the master identities of every host in the flake, so each flake has
one, set by its last layer (`personal/modules/secrets`). Its `.age` files are
encrypted to that key.
Use the `agenix-rekey` CLI (available in the dev shell). Never commit plaintext secrets.

## Repository Architecture

```
flake.nix              # Entry point — declares inputs and outputs
flake.lock             # Pinned dependency versions
lib/default.nix        # nixpkgs' lib, plus makeFlake and icons
lib/make-flake.nix     # makeFlake, which builds the flake from these directories
traits/<name>/         # Composable feature groups (default.nix selects modules)
modules/<name>/        # Individual config units (nixos.nix / home.nix / common.nix)
modules/nixos-compat/  # Lets NixOS modules evaluate on system-manager hosts
modules/ooo/           # Options shared by every layer, part of the base trait
packages/<name>/       # Custom Nix package derivations
shells/<name>/         # devShells; shells/default is `nix develop`
overlays/default.nix   # Nixpkgs overlays and package overrides
personal/              # The personal layer, see Layers
  hosts/<name>/        # Per-host config (default.nix selects traits + extra modules)
  modules/<name>/      # Personal settings added to the generic module of that name
  traits/<name>/       # Personal additions to the generic trait of that name
  secrets/             # Encrypted secrets shared by several hosts
```

### Wiring: Host → Traits → Modules

- **Hosts** (`personal/hosts/<name>/default.nix`): declare the `username`,
  `traits` and extra `modules` lists, and optionally `kind`.
- **Traits** (`traits/<name>/default.nix`): declare a `modules` list grouping modules.
- **Modules** (`modules/<name>/`): contain `nixos.nix` (system-level), `home.nix`
  (Home Manager), and optionally `default.nix` for extra attrs. Settings shared by
  both go in `common.nix`, which `nixos.nix` and `home.nix` import explicitly
  (`imports = [ ./common.nix ];`) where it applies.
- `lib.makeFlake` wires everything: it reads these directories and builds the hosts.
- Modules get the host's name as `host`, along with `kind`, `username`, `inputs`,
  `modules`, `traits`, `overlays` and `packages`.
- The `base` module connects the `home.nix` files to Home Manager, so every host
  needs the `base` trait.
- **Hosts**: `finn` (Framework 16 laptop — traits: accounts, base, dev, fionna, gaming,
  graphical), `prismo` (Intel+Nvidia server — traits: base, server), and `bmo`
  (Nintendo Switch — kind: system-manager, traits: base, modules: network-manager,
  ssh).

### Layers

`lib.makeFlake` builds a flake out of **layers**, base first. A layer is a directory
with this repository's layout, and the base is always this repository. This flake has
two:

- the repository root: generic modules, traits, packages and shells, with nothing
  specific to me in them (no accounts, secrets, keys or domains)
- `personal/`: my hosts, and my settings for the generic modules (accounts, secrets,
  SSH keys, `ooo.domain`, ...)

```nix
lib.makeFlake self [ ./personal ]
```

Another flake builds its own hosts on the generic modules by taking this one as an
input and replacing the personal layer with its own:

```nix
outputs = { self, public, ... }: public.lib.makeFlake self [ ./. ];
```

- A module or trait defined in more than one layer is **extended** by the later
  layers: their files (and a trait's `modules`) are added to the earlier ones. Generic
  modules hold the enables and settings anyone would use; a later layer adds the
  values specific to someone, under the same name.
- `packages/` and `shells/` of every layer are merged; a name defined in two layers is
  an error. `overlays/default.nix` of every layer is applied in layer order.
- `hosts/` only comes from the last layer.
- The formatter comes from the base layer's `treefmt.nix`.
- Layers are paths, not strings like `"${self}/personal"`, so a file used in a
  derivation (a patch, for instance) is copied on its own instead of pulling in the
  whole repository.
- Modules get this flake's inputs and those of the flake passed as `self`, which is
  also `inputs.self`.
- `makeFlake` returns `lib`, `nixosConfigurations`, `systemConfigs`, `agenix-rekey`,
  `packages`, `devShells` and `formatter`.
- Nothing in an earlier layer may refer to a later one. When a later layer needs to
  plug in, add a generic option or module to the earlier one instead.
- Generic modules evaluate without `personal/`, except for options a service cannot
  run without (credentials, for instance), which the later layer sets.
- Options shared by every layer live under `ooo` (`modules/ooo`, part of the `base`
  trait):
    - `ooo.domain`: the domain services are reached at (`null` by default)
    - `ooo.proxy.virtualHosts.<name>`: proxies `<name>.${ooo.domain}` to `upstream`
      with Caddy and resolves it to this host; nothing is created without a domain
    - `ooo.proxy.privateRanges`: the addresses allowed by private virtual hosts
    - `ooo.opencode.passwordFile`: the file with the password of the OpenCode service
      (generated by OpenCode when `null`)
    - `ooo.projects`: the layout of `~/Projects`, see `modules/projects/AGENTS.md`
- Add an `ooo` option only when several modules or layers need the value; a value
  used once is set directly by the personal override of that module.

### Guides

Some directories have an `AGENTS.md` of their own, for details that only matter
when editing them:

- `modules/nixos-compat`: how NixOS options are translated or stubbed on system-manager
  hosts
- `modules/opencode`: how OpenCode's guide is assembled from several modules
- `modules/projects`: the `~/Projects` layout, `pclone` and `update-projects`
- `packages`: how commands and other scripts are written, with `writeCommand`

### Shells

`shells/<name>/default.nix` are `callPackage` files. `shells/default` is
`nix develop`; the others are project toolchains, loaded from an `.envrc` with
`use ooo <name>...` (`mkenvrc <name>...` writes one). Toolchains come from these
shells, never from `home.packages`. Prefer `mkShellNoCC` unless the toolchain needs a
C compiler. A git hook copies the main worktree's `.envrc` into each new worktree.

### Host kinds

A host's `kind` decides how it is built:

- `"nixos"` (the default): a NixOS system in `nixosConfigurations`, from the
  modules' `nixos.nix`
- `"system-manager"`: a [system-manager](https://github.com/numtide/system-manager)
  config in `systemConfigs`, for another distribution (Ubuntu, for instance). It uses
  a module's `system-manager.nix`, or its `nixos.nix` when there is none. Home
  Manager works as on NixOS.

`modules/nixos-compat` fills in the NixOS options that system-manager lacks. The
`base` trait includes it, and it only has a `system-manager.nix`, so NixOS hosts get
nothing from it.

Make a module's `nixos.nix` work on system-manager hosts by translating its options
in `modules/nixos-compat`, even when no host uses it yet. Write a
`system-manager.nix` only when that can't work (the bootloader, for instance); a
comment says why. `{ }` opts the module out of system-manager hosts. A host that
doesn't want something a trait brings turns it off in its own configuration, with
`lib.mkForce`.

## Nix Code Style

### Formatter

**`nixfmt`** (the official Nix formatter). Run `nix fmt` before committing. Soft line
length limit of **80 characters**.

### Module Function Signatures

Omit the function header and write a plain attribute set when a NixOS or Home Manager
module does not use any module arguments (avoid useless `{ ... }:` headers). When
arguments are needed, use destructured attrsets with ellipsis: `{ pkgs, lib, ... }:`,
only destructuring parameters the module actually uses. The `args` attrset includes
`inputs`, `lib`, `modules`, `overlays`, `packages`, `traits`.

### Attribute Sets and Lists

- Opening brace/bracket on the **same line** as the key or assignment.
- One item per line for multi-item lists.
- Closing brace/bracket on its own line, aligned with the parent.
- Use `with` for concise package/module lists: `with pkgs; [ ... ]`, `with modules; [ ... ]`.
- When a prefix is defined more than once in the same attribute set, nest those
  definitions in one attribute set instead of repeating the path. A path used once
  stays dotted. Files written by `nixos-generate-config` (`hardware.nix`) keep its
  style.

```nix
home.packages = with pkgs; [
  brightnessctl
  grimblast
  wl-clipboard
];

programs = {
  git = {
    enable = true;
    lfs.enable = true;
  };
  zsh.shellAliases.g = "git";
};
```

### Inherit, Imports, and File Splitting

Use `inherit` to pass multiple attributes: `inherit inputs lib modules overlays packages traits;`

Larger modules split config into sub-files imported via `import ./file.nix`:

```nix
settings = (import ./options.nix) // (import ./keybinds.nix) // (import ./rules.nix);
```

### Strings

- Use `"double quotes"` for single-line strings. String interpolation: `${expression}`.
- Scripts, documents and configuration in another language (shell, Python, Lua,
  Markdown, ...) live in their own files, so formatters and linters see them:
    - commands go in `packages/<name>/`, as `default.nix` and `<name>.sh`;
    - scripts and files only one module uses sit next to it, read with
      `builtins.readFile` or passed as a path.
- Scripts are built with `pkgs.writeCommand`, see `packages/AGENTS.md`: tools come
  from `runtimeInputs`, not store paths in the script, and values from Nix are
  passed as arguments.
- Other files get values from Nix as a generated line or table in front of the file
  (`lib.generators.toLua`), or as `@placeholder@` filled in with
  `builtins.replaceStrings` when nothing else fits, as in `modules/opencode/context.md`.
- Two things stay in Nix: configuration that is mostly generated from Nix values,
  and the build steps of a derivation.

### Naming Conventions

- **Module directories**: `kebab-case` (e.g. `cli-apps`, `gui-apps`, `dynamic-dns`)
- **Nix variables/functions**: `camelCase` (e.g. `getModules`, `mergeLayers`, `makeFlake`)
- **Nix attribute paths**: follow nixpkgs/Home Manager conventions (e.g. `programs.git.enable`)

### Priority and Merging

- `lib.mkDefault value` — set a default that can be overridden
- `lib.mkMerge [ ... ]` — merge multiple config fragments
- `lib.mkBefore content` / `lib.mkAfter content` — ordering within merged values
- `lib.mkForce value` — override unconditionally (use sparingly)

### Comments and TODOs

Comments explain non-obvious reasons: why something is done this way, or why the
obvious alternative doesn't work. Use `# TODO` for planned improvements.

- Don't restate the code. What a function sets, prints or returns, what a list
  holds, or the steps that follow are already in the code.
- Leave out anything that can drift or stop mattering: versions of other software,
  durations, counts, which programs use something, references to other files, and
  operational steps such as restart commands. These belong in the commit message,
  `--help` or documentation.
- Labels on package and program list entries (`blender # 3D modeling`) and short
  group headers (`# Fonts`) are fine as they are.
- Sentence case, no trailing period.
- The same applies to Lua (`--`) and shell scripts.

### Package Overrides

Done in `overlays/default.nix` using `overrideAttrs` or `overridePythonAttrs`.

## Lua Code Style

Applies to Hyprland config under `modules/<name>/lua/` and `personal/hosts/<name>/monitors.lua`.

### Type Annotations

Annotate functions with **lua-language-server** annotations — Hyprland ships `hl.meta`
stubs and Home Manager wires them via `.luarc.json`.

- `---@param name Type` — annotate parameters, especially compositor types (`HL.Monitor`,
  `HL.Window`, `HL.Workspace`, `HL.LayerSurface`)
- `---@return Type` / `---@return Type name` — only when the return type is **not**
  inferable from the function body
- `---@cast var Type` — narrow inside loops
- Optional types via union with `|nil` (e.g. `HL.Window|nil`)

```lua
---@param monitor HL.Monitor
local function isPanel(monitor)
    return monitor.name:sub(1, #PANEL_PREFIX) == PANEL_PREFIX
end
```

### Conventions

- `local M = {}` ... `return M` for modules required via `require("name")`
- 4-space indentation, opening brace on the same line as the call/table
- `--` comments, following the rules in Comments and TODOs
- Compositor state goes through `hl.*` APIs (`config`, `dispatch`, `get_*`, `on`,
  `timer`, `monitor`); prefer an event source (e.g. acpid) over polling `/proc`

## Git Conventions

- **Main branch**: `nixos` (not `main` or `master`)
- **Author**: toino <me@toino.pt>
- **CI triggers**: push/PR to `nixos` branch

## CI / CD

- **Build** (`.github/workflows/build.yml`): builds both hosts on push/PR to `nixos`
- **Upgrade** (`.github/workflows/upgrade.yml`): weekly `flake.lock` update via
  `DeterminateSystems/update-flake-lock`
- **Dependabot** (`.github/dependabot.yml`): weekly GitHub Actions version updates
- **Cachix**: binary cache `toino`, extra pull caches: `ags`, `hyprland`, `nix-community`
