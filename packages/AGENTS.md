# Commands and scripts

Every shell script is built with `pkgs.writeCommand` (`overlays/write-command`),
whether it's a command in `packages/` or a script that sits next to its module:

```nix
writeCommand {
  name = "pclone";
  script = ./pclone.sh;
  runtimeInputs = [ git jq ];
  # Only when the script handles errors itself, with a comment saying so
  bashOptions = [ "nounset" "pipefail" ];
  # Commands only
  completions = ./completions;
}
```

It wraps `writeShellApplication`, adds util-linux for `getopt`, and puts a line
setting `$program` and `cli.sh` in front of the script. The script can use:

- `warn` and `die`: `<program>: warning: ...` and `<program>: error: ...` on
  stderr, coloured on a terminal unless `NO_COLOR` is set; `die` exits 1
- `usage_error`: the same error plus a hint to run `--help`, and exits 2
- `cli_getopt <short> <long> "$@"`: GNU `getopt`, which accepts `-nb`,
  `--long value`, `--long=value`, abbreviated long options, `--`, and options
  after arguments
- `cli_color [fd]`: whether to colour output on a file descriptor (stderr by
  default)

## Every script

- Starts with `# shellcheck shell=bash` and `# <name> - <summary>`, plus
  `, see --help` for commands.
- Uses `[[ ]]`, `warn` and `die`.
- Keeps `writeShellApplication`'s strict mode, unless it handles errors itself.

## Commands

Commands are what people and agents run. Scripts run by systemd, git, acpid,
desktop entries or other programs aren't commands: they take positional
arguments and have no `--help` or completions.

- Parse options with `cli_getopt`:

    ```bash
    args=$(cli_getopt hn help,dry-run "$@") || exit 2
    eval set -- "$args"
    while true; do
        case $1 in
        -h | --help)
            usage
            exit 0
            ;;
        -n | --dry-run)
            dry_run=true
            shift
            ;;
        --)
            shift
            break
            ;;
        esac
    done
    ```

- `--help` prints to stdout and exits 0. Missing or extra arguments call
  `usage_error`.
- Exit 0 on success, 1 on failure, 2 on misuse. Other codes only when a caller
  needs to tell a case apart, documented in the help.
- The help names the command itself rather than using `$program`, so scripts
  can be checked on their own. It fits in 80 columns, and has these parts, in order:
  `Usage:` lines, a description in the imperative, `Options:` (long-only
  options indented to line up after `-x, `, `-h, --help` last),
  `Environment:`, then anything else, such as examples.
- `completions/` holds `_<name>` (zsh, `_arguments -s`), `<name>.bash` and
  `<name>.fish`, with the same options and descriptions as the help.
