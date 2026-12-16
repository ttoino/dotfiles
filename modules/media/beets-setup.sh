# shellcheck shell=bash
# beets-setup - install the beets config for the beets user
mkdir -p /var/lib/beets/.config/beets
cat "$1" >/var/lib/beets/.config/beets/config.yaml

chown -R beets:media /var/lib/beets
chmod -R 0755 /var/lib/beets
