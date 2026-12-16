# shellcheck shell=bash
# copy-envrc - copy the main worktree's .envrc into a new worktree
# Only when a checkout starts from nothing: a new worktree or a clone
[[ $1 =~ ^0+$ ]] || exit 0
top=$(git rev-parse --show-toplevel)
main=$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")
# A clone is its own main worktree, so there's nothing to copy
[[ $top != "$main" && -f $main/.envrc && ! -e $top/.envrc ]] || exit 0
cp "$main/.envrc" "$top/.envrc"
