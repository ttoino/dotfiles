# shellcheck shell=bash
# compact-opencode-db - compact the OpenCode database, see --help

db=${OPENCODE_DB:-$HOME/.local/share/opencode/opencode.db}
dir=$(dirname "$db")
new=$db.compact
bak=$db.bak

usage() {
    cat <<EOF
Usage: compact-opencode-db [options]

Compact the OpenCode database:
  $db

Write a compacted copy with VACUUM INTO, check it, then swap it in and keep
the original as .bak next to it. Quit every OpenCode session first.

Options:
  -h, --help  Show this help.

Environment:
  OPENCODE_DB  The database to compact
EOF
}

args=$(cli_getopt h help "$@") || exit 2
eval set -- "$args"
while true; do
    case $1 in
    -h | --help)
        usage
        exit 0
        ;;
    --)
        shift
        break
        ;;
    esac
done
(($# == 0)) || usage_error "unexpected argument: $1"

human() { numfmt --to=iec --suffix=B "$1"; }

[[ -f $db ]] || die "database not found: $db"
[[ ! -e $bak ]] || die "$bak already exists; delete it (or restore it) before running again"
[[ ! -e $new ]] || die "$new exists from an earlier interrupted run; delete it and retry"

if pgrep -x opencode >/dev/null; then
    pgrep -ax opencode >&2
    die "OpenCode is still running; quit every session and run this again"
fi
real_db=$(readlink -f "$db")
for fd in /proc/[0-9]*/fd/*; do
    if [[ $(readlink "$fd" 2>/dev/null) == "$real_db" ]]; then
        pid=${fd#/proc/}
        pid=${pid%%/*}
        die "process $pid ($(tr '\0' ' ' <"/proc/$pid/cmdline" 2>/dev/null)) has the database open"
    fi
done

read -r page_size page_count free_pages < <(
    sqlite3 -separator ' ' "$db" 'SELECT * FROM pragma_page_size, pragma_page_count, pragma_freelist_count;'
)
old_size=$((page_size * page_count))
needed=$((page_size * (page_count - free_pages) * 11 / 10))
avail=$(df --output=avail -B1 "$dir" | tail -1)
echo "Database:   $(human "$old_size") ($(human $((page_size * free_pages))) of it is free pages)"
echo "Needs:      ~$(human "$needed") free; available: $(human "$avail")"
((avail > needed)) || die "not enough free disk space"

echo "Checkpointing WAL..."
sqlite3 "$db" 'PRAGMA wal_checkpoint(TRUNCATE);' >/dev/null
[[ ! -s $db-wal ]] || die "WAL is not empty after checkpoint; is something still using the database?"

echo "Writing compacted copy (this can take several minutes)..."
export SQLITE_TMPDIR=$dir
sqlite3 "$db" "VACUUM INTO '$new';"

echo "Checking integrity..."
result=$(sqlite3 "$new" 'PRAGMA integrity_check;')
if [[ $result != ok ]]; then
    rm -f "$new"
    die "integrity check failed on the copy; original left untouched: $result"
fi
for t in session message part; do
    a=$(sqlite3 "$db" "SELECT count(*) FROM $t;")
    b=$(sqlite3 "$new" "SELECT count(*) FROM $t;")
    if [[ $a != "$b" ]]; then
        rm -f "$new"
        die "row count mismatch in $t ($a vs $b); original left untouched"
    fi
done

mv "$db" "$bak"
mv "$new" "$db"
rm -f "$db-wal" "$db-shm"

new_size=$(stat -c %s "$db")
echo
echo "Done: $(human "$old_size") -> $(human "$new_size")"
echo "Original kept at: $bak"
echo
echo "Start OpenCode and check your sessions are listed. Then free the space with:"
echo "  rm '$bak'"
echo "To undo instead:"
echo "  mv '$bak' '$db'"
