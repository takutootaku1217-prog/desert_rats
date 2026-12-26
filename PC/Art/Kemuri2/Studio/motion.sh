#!/usr/bin/env bash
# Render an exact number of simulation steps through a real Godot viewport.
# Output video is full colour, 1:1 viewport. No invented in-between images.
set -euo pipefail
if (($# < 2));then echo 'bash motion.sh LAB_DIRECTORY NEW_FOLDER [Match Three Rose Banks Field Pieces Twin First]' >&2;exit 2;fi
game="$(realpath -- "$1")"
out="$(realpath -m -- "$2")"
if [[ -e "$out" ]];then echo "Choose a new destination." >&2;exit 4;fi
shift 2
mkdir -p "$out"
if (($#==0));then set -- Match Three Rose Banks Field Pieces Twin;fi
fps="${RATE:-30}"
for shot in "$@";do
  case "$shot" in Match|Three|Rose|Banks|Field|Pieces|Twin|First) ;; *) exit 5;; esac
  # Temporary raw stream. Budget at least five GiB for the longest shot.
  pipe="$out/$shot.frames"
  if ! "${GODOT:-godot}" --path "$game" --audio-driver Dummy --rendering-method gl_compatibility --fixed-fps "$fps" \
        -- --film2 "$shot" --hz "$fps" --dest "$out" --buffer "$pipe" > "$out/$shot.log" 2>&1;then
    tail -25 "$out/$shot.log";exit 8
  fi
  if ! grep -q "31 END $shot .*atlas faults 0" "$out/$shot.log";then
    tail -25 "$out/$shot.log";exit 9
  fi
  ffmpeg -hide_banner -loglevel error -nostdin -f rawvideo -pixel_format rgba -video_size 1280x720 -framerate "$fps" -i "$pipe" \
     -c:v libx264 -profile:v high -level 4.0 -preset "${PRESET:-fast}" -pix_fmt yuv420p -crf "${CRF:-16}" \
     -vf 'scale=in_range=full:out_range=tv:out_color_matrix=bt709' -colorspace bt709 -color_primaries bt709 -color_trc bt709 \
     -threads 2 -movflags +faststart -an "$out/$shot.mp4" >"$out/$shot-encode.log" 2>&1
  grep '31 END' "$out/$shot.log"
  if grep -qE 'SCRIPT ERROR|^ERROR|SHADER ERROR' "$out/$shot.log"; then echo "Errors in $shot" >&2;exit 10;fi
  got="$(ffprobe -v error -count_frames -select_streams v:0 -show_entries stream=nb_read_frames -of csv=p=0 "$out/$shot.mp4")"
  frames=$(( $(wc -l < "$out/$shot.tsv") - 1 ))
  [[ $got == "$frames" ]] || { echo "Mismatch $got / $frames" >&2;exit 11; }
  echo "$shot  $got frames verified"
  unlink "$pipe"
done
