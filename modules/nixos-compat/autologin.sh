# shellcheck shell=bash
# nixos-compat-autologin - log a user in on tty1, once per boot
tty=$1
user=$2
autologged=/run/agetty.autologged

if [[ $tty == tty1 && ! -f $autologged ]]; then
    touch "$autologged"
    exec /sbin/agetty --autologin "$user" --noclear - "$TERM"
fi
exec /sbin/agetty -o '-p -- \u' --noclear - "$TERM"
