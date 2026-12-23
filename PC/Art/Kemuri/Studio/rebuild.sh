#!/usr/bin/env bash
# Blender geometry -> 2D pigment -> RG motion -> atlases; original files read-only.
set -euo pipefail
STUDIO="$(cd -- "$(dirname -- "$0")" && pwd)"
if (($#<1)); then
  echo 'bash rebuild.sh NEW_OUTPUT [--from-curves] [--plates-only] [--spin] [--compare]' >&2; exit 2
fi
D="$(realpath -m -- "$1")"; shift; cd -- "$STUDIO"
if [[ -e "$D" ]]; then echo 'Choose a new, unused directory.' >&2;exit 2;fi
mode=read; plates=0; spin=0; compare=0
for flag in "$@";do
  case "$flag" in
    --from-curves) mode=build ;;
    --plates-only) plates=1 ;;
    --spin) spin=1 ;;
    --compare) compare=1 ;;
    *) echo "Unknown flag $flag" >&2;exit 2 ;;
  esac
done
export PYTHONDONTWRITEBYTECODE=1 OPENBLAS_NUM_THREADS=1
export OMP_NUM_THREADS="${OMP_NUM_THREADS:-4}"
mkdir -p "$D"/{bin,Art,mesh,print,Plates}
start=$SECONDS
stamp() { printf '%6d\t%s\n' "$((SECONDS-start))" "$1" | tee -a "$D/seconds.tsv"; }
for app in bake extras paths blocks;do
  "${CXX:-c++}" -std=c++17 -O3 -fopenmp -I "${EMBREE_INCLUDE:-/usr/include}" -o "$D/bin/$app" \
    "$app.cpp" -l:libembree4.so.4 -lz -l:libwebp.so.7
done
stamp compile
if [[ "$mode" == read ]]; then
  blender -t 3 -b "${BLEND:-$PWD/Kemuriuro.blend}" --disable-autoexec --python-exit-code 1 \
     --python studio.py -- "$D/mesh" --read >"$D/blender.log"
else
  blender -t 3 -b --factory-startup --disable-autoexec --python-exit-code 1 \
     --python studio.py -- "$D/mesh" >"$D/blender.log"
fi
grep 'KE31' "$D/blender.log";stamp geometry
python3 stream.py "$D/mesh" 1 | "$D/bin/bake" "$D/mesh" "$D/print" 896 18 plates >"$D/plates.log"
i=0
for dir in N NE E SE S SW W NW;do
  cp "$D/print/001-0$i-plate.png" "$D/Plates/$dir.png"
  if ((compare));then cmp "$D/Plates/$dir.png" "../Plates/$dir.png";fi
  i=$((i+1))
done
stamp plates
if ((spin)); then
  python3 stream.py "$D/mesh" --spin | "$D/bin/bake" "$D/mesh" "$D/spin" 720 12 spin >"$D/spin.log"
  # The still sculpture turns through 96 views, starting at SW, as in Orbit.mp4.
  ffmpeg -loglevel error -framerate 24 -i "$D/spin/spin-%03d.png" \
   -filter_complex '[0:v]split=2[a][b];[a]trim=start_frame=60,setpts=PTS-STARTPTS[l];[b]trim=end_frame=60,setpts=PTS-STARTPTS[r];[l][r]concat=n=2:v=1:a=0[v]' \
   -map '[v]' -threads 2 -pix_fmt yuv420p -crf 16 -movflags +faststart "$D/Orbit.mp4"
  stamp spin
fi
if ((plates));then exit 0;fi
mkdir -p "$D/raw"
python3 stream.py "$D/mesh" | "$D/bin/bake" "$D/mesh" "$D/raw" 896 12 frames >"$D/frames.log"
stamp bodies
python3 intervals.py "$D/mesh" | "$D/bin/paths" "$D/mesh" "$D/raw" >"$D/paths.log"
stamp paths
"$D/bin/extras" "$D/Art"
OMP_NUM_THREADS=2 python3 pack.py "$D/mesh" "$D/frames.log" "$D/bin/blocks" "$D/raw" "$D/sheets" "$D/Art"
stamp package
python3 yaw.py "$D/mesh" "$D/Art/Yaw.bin"
stamp turn
if ((compare)); then
  cmp "$D/sheets/Frames.tsv" "../Checks/Frames.tsv"
  for a in "$D/Art"/*;do cmp "$a" "../Lab/Art/$(basename "$a")";done
  echo 'Same plates, sampled frames, atlases, frame book, lens, flow, wisp textures and rotation guides.'
fi
echo "Rebuilt inside $D only. Test with a COPY of Lab."
