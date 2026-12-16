# shellcheck shell=bash
# hyprland-lid - pass an acpid lid event to Hyprland's monitors module
sock=
for sock in /run/user/*/hypr/*/.socket.sock; do
    break
done
[[ -S $sock ]] || exit 0
uid=${sock#/run/user/}
uid=${uid%%/*}
his=${sock#/run/user/"$uid"/hypr/}
his=${his%%/*}
user=$(id -un "$uid")
state=${1##* }
runuser -u "$user" -- \
    env \
    XDG_RUNTIME_DIR=/run/user/"$uid" \
    HYPRLAND_INSTANCE_SIGNATURE="$his" \
    hyprctl eval "require(\"05-monitors\").handleLidEvent(\"$state\")" >/dev/null 2>&1
