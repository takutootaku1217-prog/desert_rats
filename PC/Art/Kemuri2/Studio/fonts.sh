#!/bin/bash
set -eu
# Noto CJK licensed under the OFL. Preserve the license in Lab/Art.
here="$(cd -- "$(dirname "$0")" && pwd)"
dest="${1:-"$here/../Lab"}"
fonts="${NOTO:-/usr/share/fonts/opentype/noto}"
list="$(mktemp)"
trap 'rm -f "$list"' EXIT
cat "$dest"/Code/*.gd "$dest"/Code/Flow/*.gd "$dest"/Current/Stream.json "$dest"/Art/Materials.json >"$list"
printf '%s\n' ' -+&=/\↙↖↘↗↑↓→←．××〜＞：・｜‰′％！？◆°※●　︎0123456789abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ' >>"$list"
for name in Serif Sans;do
  pyftsubset "$fonts/Noto${name}CJK-Bold.ttc" --font-number=0 --text-file="$list" --no-hinting --output-file="$dest/Art/$name.otf"
done
