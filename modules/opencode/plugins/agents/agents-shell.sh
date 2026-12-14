#!/bin/sh

shell=${OPENCODE_ORIGINAL_SHELL:-/bin/sh}

# direnv exec refuses to run anything when the .envrc is blocked, so those run
# without it
if command -v direnv >/dev/null 2>&1 &&
    ! direnv status --json 2>/dev/null | grep -q '"allowed": [12]'; then
    export DIRENV_LOG_FORMAT=
    set -- direnv exec . "$shell" "$@"
else
    set -- "$shell" "$@"
fi

# A scope of its own, so the slice's memory limits and systemd-oomd target the
# job, not the service
exec systemd-run --user --quiet --scope --slice=agents.slice -- "$@"
