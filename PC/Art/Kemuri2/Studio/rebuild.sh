#!/usr/bin/env bash
# Recreate Stage II pages in an empty folder. Never overwrite an approved Lab.
# Requires the two Studio folders and an imported copy of the lab for
# the optional crowd page. Playing the result requires no compilers.
set -euo pipefail
if (( $#!=1 ));then echo "bash rebuild.sh PATH_TO_NEW_DIRECTORY" >&2;exit 2;fi
here="$(cd -- "$(dirname "$0")" && pwd)"
work="$(realpath -m -- "$1")"
if [[ -e "$work" ]];then echo "Use a new output directory" >&2;exit 3;fi
ref="${K31_STUDIO:-$here/../../Kemuri/Studio}"
if [[ ! -f "$ref/Kemuriuro.blend" || ! -f "$ref/press.h" ]];then
  echo 'K31_STUDIO must point to the original 39efde5 Kemuri/Studio folder' >&2
  exit 4
fi
export K31_STUDIO="$(realpath -- "$ref")"
export OMP_NUM_THREADS="${OMP_NUM_THREADS:-4}" OPENBLAS_NUM_THREADS=1 PYTHONDONTWRITEBYTECODE=1
include="${EMBREE_INCLUDE:-/usr/include}"
generator="${BLENDER:-blender}"
editor="${EDITED:-$here/Ink.blend}"
if [[ -e "$editor" ]];then editor="$(realpath -- "$editor")";fi
mkdir -p "$work"/{stock,solid,plates,maps,Current}
cd "$here"
for tool in Kiln Wind Transfer; do
 "${CXX:-c++}" -O3 -std=c++17 -fopenmp -I "$include" -I "$K31_STUDIO" "$tool.cpp" -o "$work/$tool" -l:libembree4.so.4 -lz -l:libwebp.so.7
done
# No startup scripts. The original blend is evaluated into a transient cache.
"$generator" -t 3 -b "$K31_STUDIO/Kemuriuro.blend" --disable-autoexec --python-exit-code 1 --python "$K31_STUDIO/studio.py" -- "$work/stock" --read
if [[ "${MODE:-keys}" == curves ]];then
  python3 volumes.py "$work/solid"
  "$generator" -t 3 -b --factory-startup --disable-autoexec --python-exit-code 1 --python "$here/volumes.py" -- "$work/Ink.blend" --blend
else
  test -f "$editor"
  "$generator" -t 3 -b "$editor" --disable-autoexec --python-exit-code 1 --python "$here/volumes.py" -- "$work/solid" --read
fi
"$work/Kiln" "$work/solid" "$work/plates" 0 7 448 9
"$work/Wind" "$work/solid" "$work/stock" "$work/maps"
python3 rows.py "$work/plates" > "$work/extents.txt"
"$work/Transfer" "$work/solid" "$work/extents.txt" "$work/maps/Between.png"
python3 assemble.py "$work/plates" "$work/maps" "$work/Current"
if [[ -f ../Lab/Current/Stream.json ]];then cp ../Lab/Current/Stream.json "$work/Current/";fi
if [[ "${LOD:-yes}" == yes ]];then
  lab="${LAB:-$here/../Lab}"
  if [[ ! -f "$lab/project.godot" || ! -d "$lab/.godot/imported" ]];then
    echo 'Import the independent Godot lab first, or use LOD=no to skip the crowd atlas.' >&2;exit 10
  fi
  "${GODOT:-godot}" --headless --audio-driver Dummy --path "$lab" --quit-after 20 -- --loom "$work/Current"
  test -s "$work/Current/Weave.json"
  test -s "$work/Current/Loom.ink"
fi
echo "New plates: $work/Current"
