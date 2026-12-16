# shellcheck shell=bash
# luals-check - check the Lua files with lua-language-server
config=$1
shift

logdir=$(mktemp -d)
trap 'rm -rf "$logdir"' EXIT

lua-language-server --check=. \
    --checklevel=Warning \
    --configpath="$config" \
    --logpath="$logdir"
