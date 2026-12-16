# shellcheck shell=bash
# notify-failure - show a notification for a failed user unit
unit=$1
log=$(journalctl --user --unit "$unit" --lines 8 --output cat --no-pager 2>/dev/null || true)

notify-send --urgency critical --app-name systemd \
    "${unit%.service} failed" \
    "${log:-See journalctl --user -u $unit}"$'\n\n'"journalctl --user -u $unit"
