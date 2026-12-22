#!/usr/bin/env bash
# Four seconds from the 96 full-resolution turntable frames. The wolf turns,
# while the camera and ground lights stay fixed. No generated in-betweens.
# Use after cd to Example/Sheets. $1 must be a new MP4 filename.
set -euo pipefail
if [[ $# != 1 || -e "$1" ]]; then echo 'Choose a new .mp4 filename.' >&2; exit 2; fi
ffmpeg -nostdin -v error -n -filter_complex_threads 2 \
  -threads 2 -framerate 1 -start_number 0 -i 'aogami_turn_%d.png' \
  -threads 2 -framerate 1 -start_number 0 -i 'aogami_turn_shadow_%d.png' \
  -filter_complex "
[0:v]untile=6x4,format=rgba[w];
[1:v]untile=6x4,format=rgba,scale=1052:1052:flags=bilinear,colorchannelmixer=aa=0.85[s];
color=c=0xFBECCE:size=720x720:rate=24:duration=4,format=rgba[b];
[b][s]overlay=x=-176:y=-286:shortest=1:format=rgb[layer];
[layer][w]overlay=x=30:y=3:shortest=1:format=rgb,format=yuv420p,split=2[f][r];
[r]trim=start_frame=68,setpts=PTS-STARTPTS[first];
[f]trim=end_frame=68,setpts=PTS-STARTPTS[last];
[first][last]concat=n=2:v=1:a=0,setsar=1[out]" \
  -map '[out]' -an -r 24 -c:v libx264 -threads 3 -preset medium -crf 14 \
  -pix_fmt yuv420p -movflags +faststart -metadata title='ハコ舟｜23 アオガミオオカミ　全周96コマ' "$1"
