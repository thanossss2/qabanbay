#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export XDG_CACHE_HOME=/workspace/.runtime/cache
export XDG_CONFIG_HOME=/workspace/.runtime/config
export XDG_DATA_HOME=/workspace/.runtime/data
mkdir -p "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" build/web
if [ ! -f "$XDG_DATA_HOME/godot/export_templates/4.6.3.stable/web_nothreads_release.zip" ]; then
  python3 tools/fetch_web_templates.py
fi
godot --headless --path . --editor --import --quit
XDG_DATA_HOME=/tmp/qabanbay-level-one-tests godot --headless --path . --script res://tests/smoke.gd
godot --headless --path . --export-release Web build/web/index.html
python3 tools/package_web.py
