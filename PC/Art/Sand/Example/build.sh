#!/usr/bin/env bash
# Generate in a new directory outside the game. No changes to a source .blend or a live game.
set -euo pipefail
if [[ $# -lt 1 || $# -gt 2 || -e "$1" ]]; then
  echo "Usage: bash build.sh NEW_DIRECTORY [--verify|--sculpt]" >&2; exit 2
fi
action=""
if [[ $# -eq 2 ]]; then action=$2; fi
case "$action" in ''|--verify|--sculpt) ;; *) echo "Unknown option" >&2;exit 2;; esac
mkdir -- "$1"
dest="$(cd "$1" && pwd)"
cd -- "$(dirname "$0")"
src=$PWD
export OPENBLAS_NUM_THREADS=1 NUMEXPR_NUM_THREADS=1 PYTHONDONTWRITEBYTECODE=1
if [[ -z "$(printenv OMP_NUM_THREADS || true)" ]]; then export OMP_NUM_THREADS=4; fi
export OUT="$dest/readback" GAME="$dest/game"
if [[ -n "$action" ]]; then
  blender -t 3 -b --factory-startup --disable-autoexec --python-exit-code 1 --python model/export.py -- aogami "$dest/author"
fi
file="$src/aogami.blend"
if [[ "$action" == --sculpt ]]; then file="$dest/author/aogami.blend"; fi
blender -t 3 -b "$file" --disable-autoexec --python-exit-code 1 --python model/export.py -- aogami "$OUT" --from
if [[ -n "$action" ]]; then
  for f in aogami.ink3 aogami.json; do cmp "$dest/author/$f" "$OUT/$f"; done
  echo "Authored geometry and motion identical to reopened .blend"
fi
OUT="$OUT" python3 qa/inspect_geometry.py aogami
blender -t 2 -b --factory-startup --disable-autoexec --python-exit-code 1 --python qa/joins.py -- "$OUT"
(cd "$dest"; python3 "$src/qa/mapping.py")
python3 rebuild/parts.py "$OUT" "$dest/maps"
python3 rebuild/shots.py "$dest/maps"
bash rebuild/build.sh "$dest/draw"
render(){
  local shot="$1" samples="$2" directory="$dest/render" list="$dest/maps/aogami/$1.txt"
  if [[ "$1" == portrait ]]; then directory="$dest/book"; fi
  "$dest/draw" aogami "$OUT" "$dest/maps" "$list" "$directory" "$samples" one >"$dest/$shot.log"
  test "$(wc -l <"$list")" = "$(grep -c '^aogami ' "$dest/$shot.log")"
  tail -1 "$dest/$shot.log"
}
pack(){
  WEBQ="$2" godot --headless --audio-driver Dummy -s "$src/rebuild/pack.gd" -- "$dest/render/B" "$dest/sheets" Shadows "$1" aogami
}
render preview 44
render master 56
render portrait 56
pack masters .96
render idle 44
render move 44
render act 44
pack native .96
godot --headless --audio-driver Dummy -s "$src/rebuild/stream.gd" -- "$dest/render/B/Plates" "$GAME/Native.dunes"
godot --headless --audio-driver Dummy -s "$src/rebuild/grid.gd" -- "$dest/render/B" "$GAME/Grid.dunes"
pack motion .93
render turn 36
pack turn .89
python3 rebuild/view.py "$dest"
python3 qa/readback.py "$dest"
echo "Finished. Standalone data in $GAME"
