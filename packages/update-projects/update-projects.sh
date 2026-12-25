# shellcheck shell=bash
# update-projects - fetch, fast-forward and install every clone, see --help

readonly config_file=${PROJECTS_CONFIG:-${XDG_CONFIG_HOME:-$HOME/.config}/projects/config.json}
[[ -r $config_file ]] || die "no projects config at $config_file"
projects_dir=$(jq -er '.directory' "$config_file") || die "no directory in $config_file"
readonly projects_dir
roots=()
while IFS= read -r name; do
    [[ -d "$projects_dir/$name" ]] && roots+=("$projects_dir/$name")
done < <(jq -r '.hosts | keys[]' "$config_file")
readonly roots
mapfile -t worktree_dirs < <(jq -r '.worktrees[]' "$config_file")
readonly worktree_dirs
npm_token_command=$(jq -r '.npmTokenCommand // empty' "$config_file")
readonly npm_token_command
maintenance_config=$(jq -r '.maintenanceConfig // empty' "$config_file")
readonly maintenance_config
readonly rfc_dir="${projects_dir}/rfc"
sync_rfc=false
[[ -d $rfc_dir ]] && sync_rfc=true
readonly sync_rfc

usage() {
    cat <<EOF
Usage: update-projects [options]
       update-projects [options] --compact <repo>...

Fetch every repository under the hosts in $config_file,
fast-forward clean main clones, install dependencies where they changed,
register the clones for git maintenance, and report worktrees that are
merged and clones that don't match the layout. Archived clones (*.archive)
are reported as ARCHIVED and skipped. Also sync the RFC mirror in $rfc_dir
when it exists.

Options:
      --compact <repo>...  Turn full clones into blobless ones in place:
                           file contents that no checkout uses are deleted,
                           and downloaded from the remotes again when
                           needed. Every checkout must be clean, and every
                           commit on a remote. Nothing else runs.
  -h, --help               Show this help.

Environment:
  PROJECTS_CONFIG                  Path to the projects config
  UPDATE_PROJECTS_JOBS             Parallel fetches (default: 8)
  UPDATE_PROJECTS_LOG_LINES        Install log lines shown on failure
                                   (default: 15)
  UPDATE_PROJECTS_INSTALL_TIMEOUT  Kill an install after this many seconds
                                   (default: 600)
  UPDATE_PROJECTS_INSTALL_MISSING  Set to 1 to install missing dependencies
                                   in unchanged clones
  UPDATE_PROJECTS_RETRY            Set to 1 to retry failed installs at the
                                   same commit
EOF
}

compact=()
compact_mode=false
args=$(cli_getopt h help,compact "$@") || exit 2
eval set -- "$args"
while true; do
    case $1 in
    -h | --help)
        usage
        exit 0
        ;;
    --compact)
        compact_mode=true
        shift
        ;;
    --)
        shift
        break
        ;;
    esac
done
if [[ $compact_mode == true ]]; then
    (($# > 0)) || usage_error "--compact needs at least one <repo>"
    compact=("$@")
elif (($# > 0)); then
    usage_error "unexpected argument: $1"
fi
readonly compact

interactive=false
if [[ -t 1 && ${TERM:-dumb} != dumb ]]; then
    interactive=true
fi

reset=''
bold=''
blue=''
green=''
yellow=''
red=''
if [[ $interactive == true && -z ${NO_COLOR:-} ]]; then
    reset=$'\033[0m'
    bold=$'\033[1m'
    blue=$'\033[34m'
    green=$'\033[32m'
    yellow=$'\033[33m'
    red=$'\033[31m'
fi

repos=()
while IFS= read -r -d '' git_dir; do
    repos+=("${git_dir%/.git}")
done < <(
    ((${#roots[@]} > 0)) || exit 0
    # Only main clones at <host>/<owner>/<repo>, not nested submodule repos
    find "${roots[@]}" -mindepth 3 -maxdepth 3 -type d -name .git -print0 |
        sort -z
)

total=${#repos[@]}
[[ $sync_rfc == true ]] && ((total += 1))
((total > 0)) || total=1
readonly total
completed=0
updated=0
unchanged=0
installed=0
skipped=0
repaired=0
reverted=0
warned=0
force_followed=0
install_held=0
failed=()

readonly fetch_jobs=${UPDATE_PROJECTS_JOBS:-8}
readonly install_timeout=${UPDATE_PROJECTS_INSTALL_TIMEOUT:-600}
readonly install_missing=${UPDATE_PROJECTS_INSTALL_MISSING:-0}

cleanup() {
    if [[ -n ${work_dir:-} && -d $work_dir ]]; then
        rm -rf -- "$work_dir"
    fi
}
work_dir=''
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

work_dir=$(mktemp -d "${TMPDIR:-/tmp}/update-projects.XXXXXX") ||
    die "unable to create a temporary directory"
readonly log_file="$work_dir/log"
readonly fetch_dir="$work_dir/fetch"
mkdir -p "$fetch_dir"

# Kept across runs, unlike the logs of a single run
readonly cache_dir="${XDG_CACHE_HOME:-${HOME}/.cache}/update-projects"
readonly saved_log_dir="$cache_dir/logs"
readonly install_fail_dir="$cache_dir/install-failures"
readonly log_tail_lines=${UPDATE_PROJECTS_LOG_LINES:-15}
mkdir -p "$saved_log_dir" "$install_fail_dir"

# A run started by hand and one from the timer would race on the same clones
exec 9>"$cache_dir/lock"
if ! flock --nonblock 9; then
    warn "already running"
    exit 0
fi

# The deleted contents can only be downloaded again from a remote, so this
# refuses while any commit exists only in this clone
compact_repo() {
    local repo git_dir wt head tag before after tmp lock
    local refs=() remote_tags=() remotes=() problems=() remote pack

    repo=$(realpath -e "$1" 2>/dev/null) || {
        report "$red" 'FAILED' "$1 (no such directory)"
        return 1
    }
    git_dir=$(git -C "$repo" rev-parse --absolute-git-dir 2>/dev/null)
    if [[ $git_dir != "$repo/.git" ]]; then
        report "$red" 'FAILED' "$repo (not a main clone)"
        return 1
    fi
    if ! git -C "$repo" remote get-url origin >/dev/null 2>&1; then
        report "$red" 'FAILED' "$repo (no origin)"
        return 1
    fi
    if [[ -n $(git -C "$repo" config --get-regexp '^remote\..*\.promisor$' true) ]]; then
        report "$blue" 'CURRENT' "$repo (already a partial clone)"
        return 0
    fi

    # Pruned, so remote branches that are gone don't vouch for their commits,
    # and without auto maintenance, whose background gc would race the repack
    if ! GIT_TERMINAL_PROMPT=0 git -C "$repo" fetch --all --prune --quiet \
        --no-auto-maintenance 2>"$log_file"; then
        report "$red" 'FAILED' "$repo (git fetch)" true
        return 1
    fi

    while IFS= read -r wt; do
        [[ -d $wt ]] || continue
        if [[ -n $(git -C "$wt" status --porcelain --untracked-files=no 2>/dev/null) ]]; then
            problems+=("uncommitted changes in $wt")
        fi
        for head in MERGE_HEAD REBASE_HEAD CHERRY_PICK_HEAD REVERT_HEAD BISECT_LOG \
            rebase-merge rebase-apply; do
            if [[ -e $(git -C "$wt" rev-parse --git-path "$head") ]]; then
                problems+=("an operation in progress in $wt ($head)")
                break
            fi
        done
    done < <(git -C "$repo" worktree list --porcelain | sed -n 's/^worktree //p')

    # Everything local that could hold commits: branches, the stash, detached
    # checkouts, and tags that origin doesn't have
    mapfile -t refs < <(git -C "$repo" for-each-ref --format='%(refname)' \
        refs/heads refs/stash)
    while IFS= read -r head; do
        refs+=("$head")
    done < <(git -C "$repo" worktree list --porcelain | sed -n 's/^HEAD //p')
    mapfile -t remote_tags < <(GIT_TERMINAL_PROMPT=0 git -C "$repo" ls-remote --tags --refs origin |
        awk '{ print $2 }')
    while IFS= read -r tag; do
        grep -Fxq -- "$tag" < <(printf '%s\n' "${remote_tags[@]}") || refs+=("$tag")
    done < <(git -C "$repo" for-each-ref --format='%(refname)' refs/tags)
    if ((${#refs[@]} > 0)); then
        local unpushed
        unpushed=$(git -C "$repo" rev-list --count "${refs[@]}" --not --remotes)
        if ((unpushed > 0)); then
            problems+=("$unpushed commits that no remote has:"
                "$(git -C "$repo" log --oneline "${refs[@]}" --not --remotes |
                    head -5 | sed 's/^/    /')")
        fi
    fi

    if ((${#problems[@]} > 0)); then
        report "$yellow" 'SKIPPED' "$repo"
        printf '  %s\n' "${problems[@]}"
        return 1
    fi

    # Keeps the git-maintenance timers from repacking at the same time
    lock="$git_dir/objects/maintenance.lock"
    if [[ -e $git_dir/gc.pid ]] || ! (set -o noclobber && : >"$lock") 2>/dev/null; then
        report "$yellow" 'SKIPPED' "$repo (git gc or maintenance is running)"
        return 1
    fi

    before=$(du -sm "$git_dir/objects" | cut -f1)
    tmp=$(mktemp -d "$git_dir/compact.XXXXXX")
    mapfile -t remotes < <(git -C "$repo" remote)
    for remote in "${remotes[@]}"; do
        git -C "$repo" config "remote.$remote.promisor" true
        git -C "$repo" config "remote.$remote.partialclonefilter" blob:none
    done
    printf '  Compacting %s (%s MB)...\n' "$repo" "$before"
    if ! git -C "$repo" -c repack.writeBitmaps=false repack -a -d -q \
        --filter=blob:none --filter-to="$tmp/pack" >"$log_file" 2>&1; then
        for remote in "${remotes[@]}"; do
            git -C "$repo" config --unset "remote.$remote.promisor"
            git -C "$repo" config --unset "remote.$remote.partialclonefilter"
        done
        rm -rf "$tmp" "$lock"
        report "$red" 'FAILED' "$repo (git repack)" true
        return 1
    fi
    # The packs only hold what the remotes have, so missing objects can be fetched
    for pack in "$git_dir"/objects/pack/*.pack; do
        : >"${pack%.pack}.promisor"
    done
    rm -rf "$tmp" "$lock"

    if ! git -C "$repo" fsck --connectivity-only --no-dangling >"$log_file" 2>&1; then
        report "$red" 'FAILED' "$repo (git fsck after compacting)" true
        return 1
    fi
    after=$(du -sm "$git_dir/objects" | cut -f1)
    report "$green" 'COMPACTED' "$repo (${before} MB → ${after} MB)"
}

# The strategy on the command line keeps register from pinning "incremental"
# in each clone's own config
sync_maintenance() {
    [[ -n $maintenance_config ]] || return 0
    mkdir -p "$(dirname "$maintenance_config")" || return 0
    local listed=() repo added=0 removed=0

    mapfile -t listed < <(git config --file "$maintenance_config" --get-all maintenance.repo 2>/dev/null)
    for repo in "${listed[@]}"; do
        [[ -d $repo ]] && continue
        git config --file "$maintenance_config" --fixed-value --unset-all \
            maintenance.repo "$repo" && ((removed += 1))
    done
    for repo in "${repos[@]}"; do
        [[ ${repo##*/} == *.archive ]] && continue
        grep -Fxq -- "$repo" < <(printf '%s\n' "${listed[@]}") && continue
        git -C "$repo" -c maintenance.strategy=geometric \
            maintenance register --config-file "$maintenance_config" \
            >/dev/null 2>&1 && ((added += 1))
    done

    if ((added + removed > 0)); then
        printf '  Git maintenance: %d registered, %d removed\n' "$added" "$removed"
    fi
}
log_key=''

clear_progress() {
    if [[ $interactive == true ]]; then
        printf '\r\033[2K'
    fi
}

render_progress() {
    local current=$1
    local activity=$2

    if [[ $interactive != true ]]; then
        printf '[%d/%d] %s\n' "$current" "$total" "$activity"
        return
    fi

    local width=32
    local filled=$((current * width / total))
    local empty=$((width - filled))
    local percent=$((current * 100 / total))
    local filled_bar empty_bar
    printf -v filled_bar '%*s' "$filled" ''
    printf -v empty_bar '%*s' "$empty" ''
    filled_bar=${filled_bar// /=}
    empty_bar=${empty_bar// /-}

    printf '\r\033[2K%s[%s%s]%s %3d%%  %2d/%-2d  %s' \
        "$blue" "$filled_bar" "$empty_bar" "$reset" \
        "$percent" "$current" "$total" "$activity"
}

# Noise that buries the actual error
filter_log() {
    awk '
    /^npm error (Clean install a project|Usage:)$/ { usage = 1 }
    usage { if (/^npm error Run "npm help/) usage = 0; next }
    /^hint: / { next }
    /^npm warn (registry|old lockfile|deprecated)/ { next }
    /^npm (warn|error)[[:space:]]*$/ { next }
    /^[[:space:]]*$/ { next }
    { print }
  ' "$1"
}

show_failure_output() {
    local filtered="$work_dir/filtered"
    local raw_count count saved line
    filter_log "$log_file" >"$filtered"
    raw_count=$(wc -l <"$log_file")
    count=$(wc -l <"$filtered")

    if ((count > log_tail_lines)); then
        printf '          ... %d earlier lines omitted\n' "$((count - log_tail_lines))"
    fi
    while IFS= read -r line || [[ -n $line ]]; do
        printf '          %s\n' "$line"
    done < <(tail -n "$log_tail_lines" "$filtered")

    if ((count > log_tail_lines || raw_count != count)); then
        saved="$saved_log_dir/${log_key:-unknown}.log"
        cp "$log_file" "$saved"
        printf '          %sfull log: %s%s\n' "$blue" "$saved" "$reset"
    fi
}

report() {
    local color=$1
    local label=$2
    local detail=$3
    local show_log=${4:-false}

    clear_progress
    printf '  %s%-9s%s %s\n' "$color" "$label" "$reset" "$detail"
    if [[ $show_log == true ]]; then
        show_failure_output
    fi
}

run_command() {
    local activity=$1
    shift
    : >"$log_file"

    if [[ $interactive != true ]]; then
        render_progress "$completed" "$activity"
        "$@" >"$log_file" 2>&1
        return $?
    fi

    "$@" >"$log_file" 2>&1 &
    local pid=$!
    # shellcheck disable=SC1003 # a literal backslash, not an escape
    local spinner='|/-\'
    local index=0
    local frame

    while kill -0 "$pid" 2>/dev/null; do
        frame=${spinner:$((index % 4)):1}
        render_progress "$completed" "$frame  $activity"
        ((index += 1))
        sleep 0.12
    done

    wait "$pid"
}

# The shells `use ooo` loads, so installs match what direnv gives the repo
node_shells=''
node_shells_loaded=false
load_node_shells() {
    [[ $node_shells_loaded == true ]] && return 0
    node_shells_loaded=true
    local system
    system=$(nix eval --impure --raw --expr builtins.currentSystem 2>/dev/null) || return 0
    node_shells=$(nix eval --json "ooo#devShells.$system" --apply builtins.attrNames 2>/dev/null |
        jq -r '.[] | select(test("^node[0-9]+$"))' | sort -V)
}

# In this shell rather than run_command's subshell, so later installs reuse
# the token
npm_token_tried=false
ensure_npm_token() {
    [[ -z ${NPM_TOKEN:-} && -n $npm_token_command && $npm_token_tried == false ]] || return 0
    npm_token_tried=true
    local token
    if token=$(bash -c "$npm_token_command" 2>/dev/null) && [[ -n $token ]]; then
        export NPM_TOKEN=$token
    fi
}

detect_package_manager() {
    local repo=$1
    local spec=''
    pm_name=''
    pm_version=''

    if [[ -f "$repo/package.json" ]] && command -v jq >/dev/null 2>&1; then
        spec=$(jq -r '.packageManager // empty | strings' "$repo/package.json" 2>/dev/null || true)
    fi

    if [[ $spec == *@* ]]; then
        pm_name=${spec%%@*}
        pm_version=${spec#*@}
        pm_version=${pm_version%%+*}
        case $pm_name in
        pnpm | yarn | npm) return 0 ;;
        esac
        pm_name=''
        pm_version=''
    fi

    if [[ -f "$repo/pnpm-lock.yaml" ]]; then
        pm_name=pnpm
    elif [[ -f "$repo/yarn.lock" ]]; then
        pm_name=yarn
    elif [[ -f "$repo/package-lock.json" || -f "$repo/npm-shrinkwrap.json" ]]; then
        pm_name=npm
    fi
}

resolve_node() {
    local repo=$1
    local spec='' file major
    node_shell=''
    node_label=''
    node_error=''

    for file in .nvmrc .node-version; do
        if [[ -f "$repo/$file" ]]; then
            read -r spec <"$repo/$file" || true
            spec=${spec//[[:space:]]/}
            [[ -n $spec ]] && break
        fi
    done

    load_node_shells
    if [[ -z $spec ]]; then
        node_shell=$(tail -n 1 <<<"$node_shells")
    else
        major=${spec#v}
        major=${major%%.*}
        if [[ $major =~ ^[0-9]+$ ]] && grep -qx "node$major" <<<"$node_shells"; then
            node_shell=node$major
        fi
    fi

    if [[ -z $node_shell ]]; then
        node_error="no ooo shell for Node ${spec:-(any)}"
        return 1
    fi
    node_label=${spec:-${node_shell#node}}
}

select_install_command() {
    local repo=$1
    local yarn_path=''

    case $pm_name in
    pnpm)
        install_cmd=(pnpm install --frozen-lockfile)
        ;;
    yarn)
        if [[ $pm_version == 1.* ]] || [[ -z $pm_version && ! -f "$repo/.yarnrc.yml" ]]; then
            install_cmd=(yarn install --frozen-lockfile)
        else
            # Without packageManager, Corepack falls back to Yarn 1, which ignores
            # .yarnrc.yml, so run the checked-in release directly
            if [[ -z $pm_version && -f "$repo/.yarnrc.yml" ]]; then
                yarn_path=$(sed -n "s/^yarnPath:[[:space:]]*['\"]\{0,1\}\([^'\"]*\)['\"]\{0,1\}[[:space:]]*$/\1/p" \
                    "$repo/.yarnrc.yml" | head -n 1)
            fi
            if [[ -n $yarn_path && -f "$repo/$yarn_path" ]]; then
                install_cmd=(node "$yarn_path" install --immutable)
            else
                install_cmd=(yarn install --immutable)
            fi
        fi
        ;;
    npm)
        if [[ -n $pm_version ]]; then
            install_cmd=(corepack npm ci)
        else
            install_cmd=(npm ci)
        fi
        ;;
    esac
}

# In the ooo shell, so its npm and Corepack shims are the ones that resolve
run_in_repo() {
    local repo=$1
    local shell=$2
    local timeout_seconds=$3
    shift 3
    (
        cd "$repo" || exit 1
        export COREPACK_ENABLE_DOWNLOAD_PROMPT=0
        timeout "$timeout_seconds" nix develop "ooo#$shell" --command "$@"
    )
}

needs_dependency_install() {
    local repo=$1
    local old=$2
    local new=$3
    local paths=(
        package.json ':(glob)**/package.json' .npmrc .nvmrc .node-version ':(glob)patches/**'
    )

    if [[ $old == "$new" ]]; then
        [[ $install_missing == 1 ]] || return 1
    fi
    if [[ ! -d "$repo/node_modules" && ! -f "$repo/.pnp.cjs" ]]; then
        return 0
    fi
    if [[ $old == "$new" ]]; then
        return 1
    fi

    case $pm_name in
    pnpm)
        paths+=(pnpm-lock.yaml pnpm-workspace.yaml .pnpmfile.cjs pnpmfile.cjs)
        ;;
    npm)
        paths+=(package-lock.json npm-shrinkwrap.json)
        ;;
    yarn)
        paths+=(yarn.lock .yarnrc .yarnrc.yml ':(glob).yarn/releases/**' ':(glob).yarn/patches/**')
        ;;
    esac

    ! git -C "$repo" diff --quiet "$old" "$new" -- "${paths[@]}"
}

# Other files the install changed are only reported, never reverted
restore_install_changes() {
    local repo=$1
    local file
    local lockfiles=() others=()
    restore_note=''

    while IFS= read -r -d '' file; do
        case ${file##*/} in
        pnpm-lock.yaml | yarn.lock | package-lock.json | npm-shrinkwrap.json)
            lockfiles+=("$file")
            ;;
        *) others+=("$file") ;;
        esac
    done < <(git -C "$repo" diff --name-only -z 2>/dev/null)

    while IFS= read -r -d '' file; do
        others+=("$file")
    done < <(git -C "$repo" ls-files --others --exclude-standard -z 2>/dev/null)

    if ((${#lockfiles[@]} > 0)); then
        if git -C "$repo" checkout --quiet -- "${lockfiles[@]}" 2>/dev/null; then
            ((reverted += 1))
            restore_note+=", reverted install changes to ${lockfiles[*]}"
        else
            others+=("${lockfiles[@]}")
        fi
    fi

    if ((${#others[@]} > 0)); then
        restore_note+=", install left changes in: ${others[*]}"
        return 1
    fi
}

was_upstream_tip() {
    local repo=$1 branch=$2 commit=$3 tips
    # Not a pipe into `grep -q`: its early exit SIGPIPEs git, and pipefail then
    # reports a match as a failure
    tips=$(git -C "$repo" reflog --format=%H "refs/remotes/origin/$branch" -- 2>/dev/null) ||
        return 1
    [[ $'\n'$tips$'\n' == *$'\n'"$commit"$'\n'* ]]
}

fetch_key() {
    local key=${1#"${projects_dir}/"}
    printf '%s' "${key//\//__}"
}

fetch_all() {
    local repo
    # shellcheck disable=SC2016 # expanded by the child bash, not here
    for repo in "${repos[@]}"; do
        [[ -n $(git -C "$repo" remote 2>/dev/null) ]] || continue
        [[ ${repo##*/} == *.archive ]] && continue
        printf '%s\0' "$repo"
    done | xargs -0 -r -P "$fetch_jobs" -n 1 bash -c '
    projects_dir=$1 fetch_dir=$2 repo=$3
    key=${repo#"$projects_dir/"}
    key=${key//\//__}
    # Submodules are fetched later by `submodule update`, only for the commit
    # actually checked out; recursing here also chases other branches
    if ! GIT_TERMINAL_PROMPT=0 git -C "$repo" fetch --quiet --prune --no-recurse-submodules origin \
      > "$fetch_dir/$key.log" 2>&1; then
      : > "$fetch_dir/$key.failed"
      exit 0
    fi
    # Clones made with `git init` + `remote add`, or whose symref was clobbered,
    # have no usable origin/HEAD
    head=$(git -C "$repo" symbolic-ref --quiet refs/remotes/origin/HEAD 2>/dev/null)
    if [[ $head != refs/remotes/origin/* ]] \
      || ! git -C "$repo" rev-parse --quiet --verify "$head" > /dev/null; then
      if GIT_TERMINAL_PROMPT=0 git -C "$repo" remote set-head origin --auto \
        >> "$fetch_dir/$key.log" 2>&1; then
        : > "$fetch_dir/$key.sethead"
      fi
    fi
  ' _ "$projects_dir" "$fetch_dir"
    return 0
}

behind_note() {
    local repo=$1
    local local_ref=$2
    local ref=$3
    local count
    [[ -n $ref ]] || return 0
    count=$(git -C "$repo" rev-list --count "$local_ref..origin/$ref" 2>/dev/null) || return 0
    if ((count > 0)); then
        printf ', %d behind origin/%s' "$count" "$ref"
    fi
}

# Merged means every commit is patch-equivalent to one on the default branch,
# so squashed and rebased merges count
report_worktrees() {
    local wt branch base cherry note dirty=0 detached=0 count=0
    local merged=() candidates=() dir

    for dir in "${worktree_dirs[@]}"; do
        candidates+=("$projects_dir/$dir"/*/*)
    done
    for wt in "${candidates[@]}"; do
        [[ -f "$wt/.git" ]] || continue
        ((count += 1))
        note=''
        if [[ -n $(git -C "$wt" status --porcelain 2>/dev/null) ]]; then
            ((dirty += 1))
            note=', has uncommitted changes'
        fi

        branch=$(git -C "$wt" branch --show-current 2>/dev/null)
        if [[ -z $branch ]]; then
            ((detached += 1))
            continue
        fi
        base=$(git -C "$wt" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null) || continue
        cherry=$(git -C "$wt" cherry "$base" "$branch" 2>/dev/null) || continue
        if [[ -n $cherry && $cherry != *'+ '* ]]; then
            merged+=("${wt#"${projects_dir}/"} ($branch$note)")
        fi
    done

    ((count > 0)) || return 0
    printf '\n%sWorktrees%s\n' "$bold" "$reset"
    printf '  Total: %-3d Uncommitted changes: %-3d Detached: %-3d Merged: %d\n' \
        "$count" "$dirty" "$detached" "${#merged[@]}"
    if ((${#merged[@]} > 0)); then
        printf '  Merged into the default branch (candidates for removal):\n'
        printf '    %s\n' "${merged[@]}"
    fi
}

# `pclone -n` owns the layout rules, so the paths aren't computed twice
report_layout() {
    command -v pclone >/dev/null 2>&1 || return 0
    local repo url expected
    local mismatched=()

    for repo in "${repos[@]}"; do
        [[ ${repo##*/} == *.archive ]] && continue
        url=$(git -C "$repo" remote get-url origin 2>/dev/null) || continue
        expected=$(pclone -n --no-detect "$url" 2>/dev/null | tail -n 1)
        if [[ -z $expected ]]; then
            mismatched+=("${repo#"${projects_dir}/"} (origin $url is not a recognised host)")
        elif [[ $expected != "$repo" ]]; then
            mismatched+=("${repo#"${projects_dir}/"} (origin $url belongs at ${expected#"${projects_dir}/"})")
        fi
    done

    ((${#mismatched[@]} > 0)) || return 0
    printf '\n%sLayout%s\n' "$bold" "$reset"
    printf '  Origin does not match the path (a fork cloned as origin, or misplaced):\n'
    printf '    %s\n' "${mismatched[@]}"
}

if ((${#compact[@]} > 0)); then
    status=0
    for repo in "${compact[@]}"; do
        compact_repo "$repo" || status=1
    done
    exit "$status"
fi

printf '\n%sProject update%s\n' "$bold" "$reset"
if [[ $sync_rfc == true ]]; then
    printf 'Found %d repositories and the RFC mirror.\n\n' "${#repos[@]}"
else
    printf 'Found %d repositories.\n\n' "${#repos[@]}"
fi

render_progress "$completed" 'Starting'

# Network first, in parallel; the per-repo loop below then only fast-forwards
# to refs that are already local
run_command "Fetching repositories ($fetch_jobs at a time)" fetch_all

for repo in "${repos[@]}"; do
    relative_repo=${repo#"${projects_dir}/"}
    log_key=$(fetch_key "$repo")
    render_progress "$completed" "Checking $relative_repo"

    if [[ ${relative_repo##*/} == *.archive ]]; then
        ((completed += 1))
        ((skipped += 1))
        report "$blue" 'ARCHIVED' "$relative_repo"
        continue
    fi

    if [[ -z $(git -C "$repo" remote 2>/dev/null) ]]; then
        ((completed += 1))
        ((skipped += 1))
        report "$blue" 'LOCAL' "$relative_repo (no remote)"
        continue
    fi

    fetch_log="$fetch_dir/$(fetch_key "$repo")"
    if [[ -e "$fetch_log.failed" ]]; then
        cp "$fetch_log.log" "$log_file"
        ((completed += 1))
        failed+=("$relative_repo: git fetch")
        report "$red" 'FAILED' "$relative_repo (git fetch)" true
        continue
    fi

    notes=''
    if [[ -e "$fetch_log.sethead" ]]; then
        ((repaired += 1))
        notes+=", origin/HEAD set"
    fi

    current_branch=$(git -C "$repo" branch --show-current 2>/dev/null || true)
    primary_ref=$(git -C "$repo" symbolic-ref --quiet refs/remotes/origin/HEAD 2>/dev/null || true)
    primary_branch=${primary_ref#refs/remotes/origin/}

    if ! worktree_status=$(git -C "$repo" status --porcelain 2>"$log_file"); then
        ((completed += 1))
        failed+=("$relative_repo: git status")
        report "$red" 'FAILED' "$relative_repo (could not read status)" true
        continue
    fi

    if [[ -n $worktree_status ]]; then
        ((completed += 1))
        ((skipped += 1))
        report "$yellow" 'SKIPPED' \
            "$relative_repo (working tree is not clean$(behind_note "$repo" HEAD "$current_branch")$notes)"
        continue
    fi

    if [[ -z $current_branch || -z $primary_ref || $current_branch != "$primary_branch" ]]; then
        ((completed += 1))
        ((skipped += 1))
        report "$yellow" 'SKIPPED' \
            "$relative_repo (on ${current_branch:-detached HEAD}, not origin primary branch$(behind_note "$repo" HEAD "$primary_branch")$notes)"
        continue
    fi

    old_head=$(git -C "$repo" rev-parse HEAD)
    if ! run_command "Fast-forwarding $relative_repo" \
        git -C "$repo" merge --ff-only --quiet "origin/$current_branch"; then
        # If HEAD is a commit origin/<branch> once pointed to, the branch holds no
        # local work: upstream was force-pushed. The old commit stays reachable
        # through the reflog
        if was_upstream_tip "$repo" "$current_branch" "$old_head" &&
            run_command "Following force-push in $relative_repo" \
                git -C "$repo" reset --quiet --keep "origin/$current_branch"; then
            ((force_followed += 1))
            notes+=", upstream was force-pushed; previous HEAD ${old_head:0:8}"
        else
            ((completed += 1))
            failed+=("$relative_repo: fast-forward")
            report "$red" 'FAILED' "$relative_repo (cannot fast-forward to origin/$current_branch)" true
            continue
        fi
    fi

    # `sync` first, so URL changes in .gitmodules are picked up
    # shellcheck disable=SC2016 # expanded by the child sh, not here
    if [[ -f "$repo/.gitmodules" ]] && ! run_command "Updating submodules in $relative_repo" \
        sh -c 'git -C "$1" submodule sync --quiet --recursive &&
      git -C "$1" submodule update --init --recursive' sh "$repo"; then
        ((completed += 1))
        failed+=("$relative_repo: submodule update")
        report "$red" 'FAILED' "$relative_repo (submodule update)" true
        continue
    fi

    new_head=$(git -C "$repo" rev-parse HEAD)
    if [[ $old_head == "$new_head" ]]; then
        ((unchanged += 1))
        result_label='CURRENT'
        result_detail="$relative_repo"
    else
        ((updated += 1))
        result_label='UPDATED'
        result_detail="$relative_repo"
    fi

    result_color=$green
    detect_package_manager "$repo"
    install_fail_file="$install_fail_dir/$log_key"
    # A lockfile or registry problem fails the same way every run, so after a
    # failed install wait for a new commit
    if [[ -n $pm_name && -z ${UPDATE_PROJECTS_RETRY:-} && -f $install_fail_file ]] &&
        [[ $(<"$install_fail_file") == "$new_head" ]]; then
        ((install_held += 1))
        result_color=$yellow
        notes+=", install not retried: it failed at ${new_head:0:8}"
    elif [[ -n $pm_name ]] && needs_dependency_install "$repo" "$old_head" "$new_head"; then
        if ! resolve_node "$repo"; then
            ((completed += 1))
            ((skipped += 1))
            report "$yellow" 'SKIPPED' "$result_detail (install: $node_error$notes)"
            continue
        fi

        ensure_npm_token
        select_install_command "$repo"
        pm_label=${pm_name}${pm_version:+@$pm_version}
        install_status=0
        run_command \
            "Installing $relative_repo: ${install_cmd[*]} (node $node_label, timeout ${install_timeout}s)" \
            run_in_repo "$repo" "$node_shell" "$install_timeout" "${install_cmd[@]}" ||
            install_status=$?
        if ((install_status == 0)); then
            ((installed += 1))
            rm -f "$install_fail_file"
            notes+=", dependencies installed: $pm_label, node $node_label"
        else
            if ((install_status == 124)); then
                printf 'Install timed out after %s seconds.\n' "$install_timeout" \
                    >>"$log_file"
            fi
            printf '%s\n' "$new_head" >"$install_fail_file"
            ((completed += 1))
            failed+=("$relative_repo: $pm_label install (node $node_label)")
            report "$red" 'FAILED' "$relative_repo ($pm_label install, node $node_label)" true
            continue
        fi

        # The tree was clean before the install, so anything dirty now came from
        # it, and lockfile rewrites would make every later run skip the repo
        if ! restore_install_changes "$repo"; then
            ((warned += 1))
            result_label='WARN'
            result_color=$yellow
        fi
        notes+=$restore_note
    fi

    [[ -n $notes ]] && result_detail+=" (${notes#, })"
    ((completed += 1))
    report "$result_color" "$result_label" "$result_detail"
done

if [[ $sync_rfc == true ]]; then
    log_key=rfc
    if run_command 'Syncing RFC mirror' \
        rsync -az --delete rsync.rfc-editor.org::rfcs-text-only "$rfc_dir/"; then
        ((completed += 1))
        report "$green" 'SYNCED' 'rfc-editor.org text mirror'
    else
        ((completed += 1))
        failed+=("rfc: rsync")
        report "$red" 'FAILED' 'RFC mirror (rsync)' true
    fi
fi

render_progress "$completed" 'Complete'
if [[ $interactive == true ]]; then
    printf '\n'
fi

printf '\n%sSummary%s\n' "$bold" "$reset"
printf '  Updated: %-3d Current: %-3d Installed: %-3d Skipped: %-3d Failed: %d\n' \
    "$updated" "$unchanged" "$installed" "$skipped" "${#failed[@]}"
if ((repaired + reverted + warned + force_followed + install_held > 0)); then
    printf '  origin/HEAD set: %-3d Lockfiles reverted: %-3d Warnings: %d\n' \
        "$repaired" "$reverted" "$warned"
    printf '  Force-pushes followed: %-3d Installs not retried: %d\n' \
        "$force_followed" "$install_held"
fi
if ((install_held > 0)); then
    printf '  Run with UPDATE_PROJECTS_RETRY=1 to retry failed installs at the same commit.\n'
fi

sync_maintenance

report_layout
report_worktrees

if ((${#failed[@]} > 0)); then
    printf '\n%sFailures%s\n' "$red" "$reset"
    printf '  %s\n' "${failed[@]}"
    exit 1
fi
