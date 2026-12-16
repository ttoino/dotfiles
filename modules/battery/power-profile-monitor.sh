# shellcheck shell=bash
# power-profile-monitor - pass power profile changes to Hyprland
notify() {
    local profile="$1"
    for sock in "$XDG_RUNTIME_DIR"/hypr/*/.socket.sock; do
        [[ -S $sock ]] || continue
        hyprctl eval "require(\"05-monitors\").handleProfileChange(\"$profile\")" >/dev/null 2>&1 || true
    done
}

dbus-monitor --system "type='signal',path='/org/freedesktop/UPower/PowerProfiles',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged'" 2>/dev/null |
    awk '
    /string "org.freedesktop.UPower.PowerProfiles"/ { in_profile = 1 }
    in_profile && /string "ActiveProfile"/ { active = 1 }
    in_profile && active && /variant/ && /string "/ {
      match($0, /string "([^"]+)"/, arr)
      if (arr[1] != "") {
        print arr[1]
        fflush()
      }
      in_profile = 0
      active = 0
    }
  ' | while read -r profile; do
        notify "$profile"
    done
