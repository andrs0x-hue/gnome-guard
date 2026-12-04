#!/usr/bin/env bash
# Assemble gnome-guard-demo.mp4 from slides + narration.
# Slide i shows for the duration of seg i audio + 0.7s breathing room.
# Title slide gets +2s, closing slide +3s hold.
set -euo pipefail
cd "$(dirname "$0")"

rm -f clip*.mp4 concat.txt gnome-guard-demo.mp4
for i in 01 02 03 04 05 06 07 08 09; do
  dur=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "seg${i}.mp3")
  extra=0.7
  [ "$i" = "01" ] && extra=2.7
  [ "$i" = "09" ] && extra=3.7
  total=$(python3 -c "print(f'{$dur + $extra:.2f}')")
  ffmpeg -y -v error -loop 1 -i "slide${i}.png" -i "seg${i}.mp3" \
    -t "$total" -vf "scale=1280:720,format=yuv420p" \
    -af "apad,atrim=0:${total}" -c:v libx264 -pix_fmt yuv420p -r 30 \
    -c:a aac -shortest "clip${i}.mp4"
  echo "file 'clip${i}.mp4'" >> concat.txt
done
ffmpeg -y -v error -f concat -safe 0 -i concat.txt -c copy gnome-guard-demo.mp4
rm -f clip*.mp4 concat.txt
ffprobe -v error -show_entries format=duration,size -of default=noprint_wrappers=1 gnome-guard-demo.mp4
ls -la gnome-guard-demo.mp4
