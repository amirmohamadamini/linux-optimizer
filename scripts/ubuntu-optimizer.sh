#!/bin/bash
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" || exit 1
if [[ -f "$script_dir/apt-optimizer.sh" ]]; then
    exec bash "$script_dir/apt-optimizer.sh" "$@"
fi

download=$(mktemp) || exit 1
trap 'rm -f -- "$download"' EXIT
url="https://raw.githubusercontent.com/amirmohamadamini/linux-optimizer/refs/heads/main/scripts/apt-optimizer.sh"
wget -q "$url" -O "$download" && [[ -s $download ]] || { echo "Could not download $url" >&2; exit 1; }
bash "$download" "$@"
