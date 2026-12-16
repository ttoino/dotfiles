# shellcheck shell=bash
# qbittorrent-set-webui-credentials - set qBittorrent's web UI login
username=$(cat "$1")
hash=$(cat "$2")
conf=/var/lib/qBittorrent/qBittorrent/config/qBittorrent.conf
sed -i '/^WebUI\\Username=/d' "$conf"
sed -i '/^WebUI\\Password_PBKDF2=/d' "$conf"
printf 'WebUI\\Username=%s\n' "$username" >>"$conf"
printf 'WebUI\\Password_PBKDF2=%s\n' "$hash" >>"$conf"
