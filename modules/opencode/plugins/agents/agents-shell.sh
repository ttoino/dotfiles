#!/bin/sh

# Run shell-tool commands in a transient scope under agents.slice so the
# slice's memory limits and systemd-oomd target the job, not the service.
exec /run/current-system/sw/bin/systemd-run \
    --user --quiet --scope --slice=agents.slice -- \
    "${OPENCODE_ORIGINAL_SHELL:-/bin/sh}" "$@"
