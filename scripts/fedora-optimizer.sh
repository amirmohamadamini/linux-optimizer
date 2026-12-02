#!/bin/bash
# Compatibility entry point for the shared DNF optimizer.
script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -f "$script_dir/dnf-optimizer.sh" ]; then
    exec bash "$script_dir/dnf-optimizer.sh" "$@"
fi

tmp_script=$(mktemp) || exit 1
trap 'rm -f "$tmp_script"' EXIT
if ! wget -q "https://raw.githubusercontent.com/amirmohamadamini/linux-optimizer/refs/heads/main/scripts/dnf-optimizer.sh" -O "$tmp_script" || [ ! -s "$tmp_script" ]; then
    echo "Could not download dnf-optimizer.sh" >&2
    exit 1
fi
bash "$tmp_script" "$@"
