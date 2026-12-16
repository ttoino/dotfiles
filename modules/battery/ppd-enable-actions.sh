# shellcheck shell=bash
# ppd-enable-actions - enable power-profiles-daemon's AMD GPU actions
for action in amdgpu_dpm amdgpu_panel_power; do
    for _ in $(seq 1 10); do
        if powerprofilesctl configure-action "$action" --enable; then
            break
        fi
        sleep 1
    done
done
