# shellcheck shell=bash
# prune-direnv-layouts - remove direnv caches whose source directory is gone
layouts=${XDG_CACHE_HOME:-$HOME/.cache}/direnv/layouts
[[ -d $layouts ]] || exit 0

shopt -s nullglob
for dir in "$layouts"/*/; do
    # Only prune layouts with a broken source link so unrelated entries survive
    if [[ -L ${dir}source && ! -d ${dir}source ]]; then
        rm -rf -- "$dir"
    fi
done
