function __mkenvrc_shells
    set -l system (nix eval --impure --raw --expr builtins.currentSystem 2>/dev/null)
    test -n "$system"; or return
    nix eval --raw "ooo#devShells.$system" \
        --apply 'names: builtins.concatStringsSep "\n" (builtins.attrNames names)' 2>/dev/null
end

complete -c mkenvrc -s h -l help -d 'Show this help'
complete -c mkenvrc -f -a '(__mkenvrc_shells)'
