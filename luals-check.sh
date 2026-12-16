# shellcheck shell=bash
config=$1
shift

logdir=$(mktemp -d)
trap 'rm -rf "$logdir"' EXIT

lua-language-server --check=. \
    --checklevel=Warning \
    --configpath="$config" \
    --logpath="$logdir"
