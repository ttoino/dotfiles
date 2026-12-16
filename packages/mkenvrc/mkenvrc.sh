# shellcheck shell=bash
usage() {
    echo "Usage: mkenvrc <shell>..."
    echo "Writes an .envrc that loads devShells from the ooo flake, e.g. mkenvrc node24 rust"
}

case ${1:-} in
"")
    usage >&2
    exit 1
    ;;
-h | --help)
    usage
    exit 0
    ;;
esac

if [[ -e .envrc ]]; then
    echo "mkenvrc: .envrc already exists" >&2
    exit 1
fi
echo "use ooo $*" >.envrc
direnv allow
