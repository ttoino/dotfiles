# shellcheck shell=bash
# Put in front of every script by writeCommand, after the line that sets
# $program
readonly program

# Colour only on a terminal that can show it, see https://no-color.org
cli_color() {
    [[ -t ${1:-2} && ${TERM:-dumb} != dumb && -z ${NO_COLOR:-} ]]
}

cli_message() {
    local color=$1 label=$2 reset=$'\033[0m'
    shift 2
    cli_color || color='' reset=''
    printf '%s: %s%s:%s %s\n' "$program" "$color" "$label" "$reset" "$*" >&2
}

warn() { cli_message $'\033[33m' warning "$@"; }

die() {
    cli_message $'\033[31m' error "$@"
    exit 1
}

usage_error() {
    cli_message $'\033[31m' error "$@"
    printf "Try '%s --help' for more information.\n" "$program" >&2
    exit 2
}

# Prints the arguments normalised by getopt, for `eval set --`. getopt
# explains what's wrong itself, so a failure only adds the hint. It runs in a
# command substitution, so the caller exits: args=$(cli_getopt ...) || exit 2
cli_getopt() {
    local short=$1 long=$2
    shift 2
    getopt --name "$program" --options "$short" --longoptions "$long" -- "$@" || {
        printf "Try '%s --help' for more information.\n" "$program" >&2
        return 2
    }
}
