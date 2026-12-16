# shellcheck shell=bash
# mkenvrc - write an .envrc that loads the ooo dev shells, see --help

usage() {
    cat <<EOF
Usage: mkenvrc [options] <shell>...

Write an .envrc in the current directory that loads the given devShells of
the ooo flake, and allow it.

Options:
  -h, --help  Show this help.

Example:
  mkenvrc node24 rust
EOF
}

args=$(cli_getopt h help "$@") || exit 2
eval set -- "$args"
while true; do
    case $1 in
    -h | --help)
        usage
        exit 0
        ;;
    --)
        shift
        break
        ;;
    esac
done

(($# > 0)) || usage_error "missing <shell>"
[[ ! -e .envrc ]] || die ".envrc already exists"
echo "use ooo $*" >.envrc
direnv allow
