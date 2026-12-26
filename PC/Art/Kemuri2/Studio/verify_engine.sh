#!/usr/bin/env bash
# Re-run renderer proofs. Requires a visible display and the real engine.
# No desktop recording. The action and bank captures are actual RGBA data.
set -euo pipefail
if (( $#<2 ));then
  echo 'bash verify_engine.sh Lab NEW_FOLDER [ui project identity rooms field crowd idle tiny actions turns banks effects_ab effects_old]' >&2
  exit 2
fi
here="$(cd -- "$(dirname "$0")" && pwd)"
lab="$(realpath -- "$1")"
test -f "$lab/Current.tscn" && test -d "$lab/.godot/imported" || { echo 'Import the independent lab before testing.' >&2;exit 2; }
out="$(realpath -m -- "$2")"
if [[ -e "$out" ]];then echo "Use a new output folder." >&2;exit 4;fi
mkdir -p "$out"
export OMP_NUM_THREADS="${OMP_NUM_THREADS:-4}" OPENBLAS_NUM_THREADS=1 PYTHONDONTWRITEBYTECODE=1
shift 2
if (($#==0));then set -- ui identity rooms field crowd idle tiny actions turns banks effects_ab effects_old;fi
runview(){
  if ! "${GODOT:-godot}" --path "$lab" --audio-driver Dummy --rendering-method gl_compatibility --disable-vsync --quit-after 1800 -- "$@" >"$out/$tag.log" 2>&1;then
    tail -25 "$out/$tag.log";exit 6
  fi
  if grep -E 'SCRIPT ERROR|SHADER ERROR|^ERROR' "$out/$tag.log";then exit 7;fi
  tail -1 "$out/$tag.log"
}
for tag in "$@";do
  echo "$tag $(date -u +%FT%TZ)"
  folder="$out/$tag"
  case "$tag" in
    ui|project) runview --audit --dest "$folder";test -s "$folder/Inspection.json";;
    identity) runview --stock --dest "$folder";test -s "$folder/Control.json";;
    rooms) runview --catalogue "$folder" --screens;test -s "$folder/7.png";;
    field) runview --ground "$folder";grep -q '^31 CHECK FIELD 0' "$out/$tag.log";;
    crowd) runview --crowd "$folder" --samples 6 --all;test -s "$folder/move-1-1.png";;
    idle|tiny|actions|effects_ab|effects_old)
       runview --motion "$tag" --dest "$folder"
       python3 "$here/contours.py" "$folder" "$tag" "$out/$tag.csv" | tee "$out/$tag-summary.txt"
       test -s "$out/$tag.csv" && test -s "$folder/$tag.json"
       if [[ "${KEEP_RGBA:-no}" != yes ]];then unlink "$folder/test.rgba";fi;;
    turns|banks)
       runview --trace "$tag" --dest "$folder"
       python3 "$here/read_trace.py" "$folder" "$tag" >"$out/$tag-summary.txt"
       if [[ "$tag" == banks ]];then python3 "$here/circulation.py" "$folder" | tee "$out/circulation.txt";fi
       test -s "$folder/$tag.json"
       if [[ "${KEEP_RGBA:-no}" != yes ]];then unlink "$folder/$tag.rgba";fi;;
    *) echo "Unknown case: $tag" >&2;exit 5;;
  esac
done
echo "All requested checks returned success $(date -u +%FT%TZ)"
