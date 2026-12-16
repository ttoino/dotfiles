_pclone() {
    local cur prev opts
    COMPREPLY=()
    cur="${COMP_WORDS[COMP_CWORD]}"
    prev="${COMP_WORDS[COMP_CWORD - 1]}"
    opts="-u --upstream --no-detect -b --blobless -n --dry-run -h --help"

    case $prev in
    -u | --upstream | --)
        return 0
        ;;
    esac

    if [[ $cur == --upstream=* ]]; then
        return 0
    fi
    if [[ $cur == -* ]]; then
        mapfile -t COMPREPLY < <(compgen -W "$opts" -- "$cur")
    fi
}
complete -F _pclone pclone
