# shellcheck shell=bash
password_file=$1
config_dir=$2
password=$(cat "$password_file")
mkdir -p "$config_dir"
jq -n --arg password "$password" '{password: $password}' >"$config_dir/service.json"
chmod 600 "$config_dir/service.json"
