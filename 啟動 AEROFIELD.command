#!/bin/zsh
set -e
cd "$(dirname "$0")"
if [[ -n "${GODOT:-}" ]]; then
  exec "$GODOT" --path "$PWD"
fi
if command -v godot >/dev/null 2>&1; then
  exec godot --path "$PWD"
fi
if [[ -x "/Applications/Godot.app/Contents/MacOS/Godot" ]]; then
  exec "/Applications/Godot.app/Contents/MacOS/Godot" --path "$PWD"
fi
print "請先安裝 Godot 4.7.2（例如：brew install --cask godot）。"
read -k 1 "?按任意鍵關閉…"
