# shellcheck shell=bash
# Keep direnv caches out of repositories so tools like Bazel don't walk
# nix-direnv's store symlinks
direnv_layout_dir() {
    local cache=${XDG_CACHE_HOME:-$HOME/.cache}
    local hash name dir
    hash=$(sha1sum <<<"$PWD")
    name=${PWD##*/}
    name=${name//[^a-zA-Z0-9._-]/-}
    name=${name:0:80}
    dir="$cache/direnv/layouts/${hash%% *}${name:+-$name}"
    if [[ ! -L $dir/source ]]; then
        mkdir -p "$dir"
        ln -sfn "$PWD" "$dir/source"
    fi
    printf '%s\n' "$dir"
}
