---
name: naming
description: Pick Adventure Time-themed names for personal projects, repositories, packages, services, dotfiles hosts, traits, or other abstract concepts. Use when naming something new or brainstorming names for a personal repo, host, trait, or tool.
---

# Naming

Personal projects, hosts, traits, namespaces, and other abstract things take
names from _Adventure Time_ (including _Distant Lands_ and _Fionna and Cake_)
that connect to their purpose, personality, or relationship to sibling projects.

## Conventions

- **Match the role, not a random character.** Draw from characters, places,
  artifacts, organizations, or in-show concepts whose lore genuinely fits what
  the thing does.
- **Pair related things.** When something belongs alongside an existing named
  project or trait, look for natural companions or related lore (e.g. a
  character's partner, tool, or home).
- **Keep it practical.** Prefer short, lowercase, memorable names that are easy
  to type as a repo, hostname, CLI command, or Nix identifier. Use `kebab-case`
  for compound or scoped names (`mopidy-marceline`, `prism-gram`).
- **Avoid collisions.** Don't reuse a name already taken by another personal
  project or host unless intentionally extending or replacing it (like
  `mopidy-marceline` → `marceline`). Also flag collisions with common CLI
  commands or nixpkgs packages.

## Representative examples

This is a sample to calibrate taste, not an exhaustive registry:

| Name                             | What it is                           | Why it fits                                                |
| -------------------------------- | ------------------------------------ | ---------------------------------------------------------- |
| `ooo`                            | Dotfiles namespace & dev-shell flake | The Land of Ooo, the world everything lives in             |
| `finn`                           | Main personal laptop host            | The main adventurer and daily driver                       |
| `prismo`                         | Home server host                     | The Wish Master in the Time Room, staying put to serve     |
| `bmo`                            | Nintendo Switch host                 | The handheld game-console robot                            |
| `fionna` / `cake`                | Hyprland desktop trait / status bar  | Paired companions (`ttoino/cake` lives in `traits/fionna`) |
| `marceline` / `mopidy-marceline` | Music player / Mopidy frontend       | The bass-playing musician (`ttoino/marceline`)             |
| `moe`                            | Agent coordinator for GitHub PRs     | Creator and manager of the MOs                             |
| `enchiridion`                    | Custom Iosevka font build            | The hero's handbook (text and typography)                  |
| `prism-gram`                     | Email-processing Cloudflare Worker   | Prismo's cosmic message dispatch (`ttoino/prism-gram`)     |

## Process

1. **Clarify the role.** Identify what the thing does, its kind (standalone
   repo, plugin/companion, host, trait, service), and any existing project or
   host it pairs with.
2. **Check taken names.** Look at `~/Projects/github/ttoino`,
   `~/Projects/github/ttoino/dotfiles` (`traits/`, `personal/hosts/`,
   `packages/`), and GitHub if relevant so candidates don't clash with existing
   names.
3. **Propose 3–5 candidates** spanning different angles (a character, a place,
   an artifact, or an in-show concept/wordplay). For each, give:
    - the candidate name;
    - one sentence explaining the _Adventure Time_ connection;
    - any ergonomic note (length, pronunciation, CLI/package clash) if relevant.
