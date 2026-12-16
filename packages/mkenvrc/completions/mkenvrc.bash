_mkenvrc() {
    local cur system shells
    COMPREPLY=()
    cur="${COMP_WORDS[COMP_CWORD]}"

    if [[ $cur == -* ]]; then
        mapfile -t COMPREPLY < <(compgen -W "-h --help" -- "$cur")
        return 0
    fi

    system=$(nix eval --impure --raw --expr builtins.currentSystem 2>/dev/null) || return 0
    shells=$(nix eval --raw "ooo#devShells.$system" \
        --apply 'names: builtins.concatStringsSep " " (builtins.attrNames names)' 2>/dev/null) ||
        return 0
    mapfile -t COMPREPLY < <(compgen -W "$shells" -- "$cur")
}
complete -F _mkenvrc mkenvrc
