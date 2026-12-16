# shellcheck shell=bash
# `use ooo node24 rust` loads devShells from this flake, which the nix registry
# pins to the deployed revision
use_ooo() {
    local shell
    for shell in "$@"; do
        use flake "ooo#$shell"
    done
}
