# shellcheck shell=bash
# pclone - clone a repo into <directory>/<host>/<owner>/<repo>, see --help

readonly fork_remote="mine"
readonly api_timeout=${PCLONE_API_TIMEOUT:-10}

reset=''
bold=''
yellow=''
red=''
dim=''
if [[ -t 2 && ${TERM:-dumb} != dumb && -z ${NO_COLOR:-} ]]; then
    reset=$'\033[0m'
    bold=$'\033[1m'
    yellow=$'\033[33m'
    red=$'\033[31m'
    dim=$'\033[2m'
fi

info() { printf '%s\n' "$*" >&2; }
warn() { printf '%swarning:%s %s\n' "$yellow" "$reset" "$*" >&2; }
die() {
    printf '%serror:%s %s\n' "$red" "$reset" "$*" >&2
    exit 1
}

readonly config_file=${PROJECTS_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/projects/config.json}
[[ -r $config_file ]] || die "no projects config at $config_file"
projects_dir=$(jq -er '.directory' "$config_file") || die "no directory in $config_file"
readonly projects_dir
maintenance_config=$(jq -r '.maintenanceConfig // empty' "$config_file")
readonly maintenance_config

host_for() {
    local entry
    entry=$(jq -r --arg domain "$1" '
    first(.hosts | to_entries[] | select(.value.domain == $domain))
    | [.key, .value.forge, (.value.stripPrefix // "")] | @tsv
  ' "$config_file")
    [[ -n $entry ]] || return 1
    IFS=$'\t' read -r host_name host_forge host_strip <<<"$entry"
}

known_domains() {
    jq -r '[.hosts[].domain] | sort | join(", ")' "$config_file"
}

usage() {
    cat <<EOF
Usage: pclone <url> [options] [-- <git clone args>...]

Clone a repository into ${projects_dir}/<host>/<owner>/<repo>.

  <host>   the name of the host in ${config_file} whose domain the URL uses
  <owner>  the repo's immediate parent namespace upstream, after the host's
           stripPrefix group is dropped

Options:
  -u, --upstream <url>  Treat <url> as a fork of this upstream. The path is
                        derived from the upstream, which is cloned as
                        "origin"; the fork is added as "${fork_remote}".
      --no-detect       Do not query gh/glab to auto-detect forks.
  -b, --blobless        Download file contents only when they are needed
                        (--filter=blob:none). For large repositories: history
                        stays complete, old contents need the network.
  -n, --dry-run         Print the target path and commands without running.
  -h, --help            Show this help.

Accepted URL forms:
  git@github.com:owner/repo.git
  https://github.com/owner/repo
  ssh://git@gitlab.example.com/group/subgroup/repo.git

Known domains: $(known_domains)

On success the target path is printed to stdout, so this works:
  cd "\$(pclone git@github.com:owner/repo.git)"

If the target already exists as a git repo its path is printed and pclone
exits 0 (adding the "${fork_remote}" remote first if a fork is given).
EOF
}

parse_url() {
    local url=$1 rest

    case $url in
    *://*)
        rest=${url#*://}
        rest=${rest#*@}
        url_host=${rest%%/*}
        url_host=${url_host%%:*}
        url_path=${rest#*/}
        [[ $rest == */* ]] || url_path=''
        ;;
    *@*:*)
        rest=${url#*@}
        url_host=${rest%%:*}
        url_path=${rest#*:}
        ;;
    *)
        die "unrecognised URL: $url"
        ;;
    esac

    url_path=${url_path%/}
    url_path=${url_path%.git}
    url_path=${url_path#/}

    [[ -n $url_host && $url_path == */* ]] ||
        die "cannot extract host and namespace/repo from: $url"
}

target_for() {
    local url_host url_path host_name host_forge host_strip path
    parse_url "$1"

    host_for "$url_host" ||
        die "unsupported host '$url_host' (known: $(known_domains))"

    path=$url_path
    if [[ -n $host_strip ]]; then
        path=${path#"$host_strip/"}
    fi

    local repo=${path##*/}
    local ns=${path%/*}
    [[ $ns != "$path" && -n $ns ]] || die "no owner namespace in: $1"
    local owner=${ns##*/}

    printf '%s/%s/%s/%s\n' "$projects_dir" "$host_name" "$owner" "$repo"
}

detect_upstream() {
    local url_host url_path host_name host_forge host_strip out
    parse_url "$1"
    host_for "$url_host" || return 0

    case $host_forge in
    github)
        if ! out=$(timeout "$api_timeout" gh api --hostname "$url_host" "repos/${url_path}" \
            --jq '.parent.ssh_url // empty' 2>/dev/null); then
            warn "could not query $url_host for fork info (not found, or try 'gh auth login'); cloning as-is"
            return 0
        fi
        ;;
    gitlab)
        local json
        if ! json=$(timeout "$api_timeout" glab api --hostname "$url_host" \
            "projects/${url_path//\//%2F}" 2>/dev/null) ||
            ! jq -e '.id' <<<"$json" >/dev/null 2>&1; then
            # glab exits 0 on HTTP errors, so also require a project object
            warn "could not query $url_host for fork info (not found, or try 'glab auth login'); cloning as-is"
            return 0
        fi
        out=$(jq -r '.forked_from_project.ssh_url_to_repo // empty' <<<"$json")
        ;;
    *) return 0 ;;
    esac

    printf '%s' "$out"
}

check_not_nested() {
    local dir
    dir=$(dirname "$1")
    while [[ $dir == "$projects_dir"/* ]]; do
        if [[ -e $dir/.git ]]; then
            die "refusing to nest inside existing repo: $dir"
        fi
        dir=$(dirname "$dir")
    done
}

run() {
    printf '%s+ %s%s\n' "$dim" "$*" "$reset" >&2
    [[ $dry_run == true ]] && return 0
    "$@"
}

# Registering twice would list the repo twice. A strategy on the command line
# keeps register from pinning "incremental" in the clone's own config
register_maintenance() {
    [[ -n $maintenance_config ]] || return 0
    if git config --file "$maintenance_config" --fixed-value --get-all \
        maintenance.repo "$1" >/dev/null 2>&1; then
        return 0
    fi
    if ! run mkdir -p "$(dirname "$maintenance_config")" ||
        ! run git -C "$1" -c maintenance.strategy=geometric \
            maintenance register --config-file "$maintenance_config"; then
        warn "failed to register $1 for git maintenance"
    fi
}

# The same key for SSH and HTTPS forms, so they compare equal
repo_key() {
    local url_host url_path
    parse_url "$1"
    printf '%s/%s\n' "$url_host" "$url_path"
}

ensure_fork_remote() {
    local target=$1 fork_url=$2 current name fork_key
    fork_key=$(repo_key "$fork_url")
    while IFS= read -r name; do
        current=$(git -C "$target" remote get-url "$name" 2>/dev/null) || continue
        if [[ $(repo_key "$current" 2>/dev/null) == "$fork_key" ]]; then
            info "Fork already present as remote '$name'"
            return 0
        fi
    done < <(git -C "$target" remote 2>/dev/null)

    if current=$(git -C "$target" remote get-url "$fork_remote" 2>/dev/null); then
        if [[ $current != "$fork_url" ]]; then
            warn "remote '$fork_remote' already points to $current (not $fork_url)"
        fi
        return 0
    fi
    run git -C "$target" remote add "$fork_remote" "$fork_url" ||
        die "failed to add remote '$fork_remote'"
    run git -C "$target" fetch "$fork_remote" ||
        warn "failed to fetch '$fork_remote'"
}

url=''
upstream=''
detect=true
dry_run=false
blobless=false
clone_args=()

while (($#)); do
    case $1 in
    -h | --help)
        usage
        exit 0
        ;;
    -u | --upstream)
        (($# >= 2)) || die "$1 needs a URL"
        upstream=$2
        shift 2
        ;;
    --upstream=*)
        upstream=${1#*=}
        shift
        ;;
    --no-detect)
        detect=false
        shift
        ;;
    -n | --dry-run)
        dry_run=true
        shift
        ;;
    -b | --blobless)
        blobless=true
        shift
        ;;
    --)
        shift
        clone_args=("$@")
        break
        ;;
    -*)
        die "unknown option: $1 (see --help)"
        ;;
    *)
        [[ -z $url ]] || die "unexpected argument: $1 (pass git clone args after --)"
        url=$1
        shift
        ;;
    esac
done

if [[ -z $url ]]; then
    usage >&2
    exit 2
fi

if [[ -z $upstream && $detect == true ]]; then
    upstream=$(detect_upstream "$url")
    if [[ -n $upstream ]]; then
        info "Detected fork of ${bold}${upstream}${reset}"
    fi
fi

fork_url=''
origin_url=$url
if [[ -n $upstream && $upstream != "$url" ]]; then
    fork_url=$url
    origin_url=$upstream
fi

target=$(target_for "$origin_url") || exit 1
# Validate the fork URL too, so typos surface before cloning
if [[ -n $fork_url ]]; then
    target_for "$fork_url" >/dev/null || exit 1
fi

if [[ -e $target ]]; then
    if [[ ! -e $target/.git ]]; then
        die "$target exists but is not a git repository"
    fi
    info "Already cloned: ${bold}${target}${reset}"
    existing_origin=$(git -C "$target" remote get-url origin 2>/dev/null || true)
    if [[ -n $existing_origin ]] &&
        [[ $(target_for "$existing_origin" 2>/dev/null) != "$target" ]]; then
        warn "existing origin is $existing_origin"
    fi
    if [[ -n $fork_url ]]; then
        ensure_fork_remote "$target" "$fork_url"
    fi
    register_maintenance "$target"
    printf '%s\n' "$target"
    exit 0
fi

check_not_nested "$target"

info "Cloning ${bold}${origin_url}${reset} into ${bold}${target}${reset}"
run mkdir -p "$(dirname "$target")" || die "cannot create $(dirname "$target")"
if [[ $blobless == true ]]; then
    clone_args=(--filter=blob:none "${clone_args[@]}")
fi
run git clone "${clone_args[@]}" -- "$origin_url" "$target" ||
    die "git clone failed"

if [[ -n $fork_url ]]; then
    ensure_fork_remote "$target" "$fork_url"
fi
register_maintenance "$target"

printf '%s\n' "$target"
