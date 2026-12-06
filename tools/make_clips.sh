#!/bin/sh
# GrokBot 生成的角色動作影片(洋紅背景 mp4)轉成遊戲用的 Theora(.ogv)。
# 用法:FFMPEG=/path/to/ffmpeg sh tools/make_clips.sh 來源資料夾
# 檔名規則:<角色>_<front|side>_<動作>.mp4 → docs/video/<同名>.ogv(寬 640、24fps、無聲)
set -e
SRC=${1:-/d/grokup/out}
FFMPEG=${FFMPEG:-/d/AI/ffmpeg/bin/ffmpeg.exe}
mkdir -p docs/video
for f in "$SRC"/*_*_*.mp4; do
	n=$(basename "$f" .mp4)
	out="docs/video/$n.ogv"
	[ -f "$out" ] && [ "$out" -nt "$f" ] && continue
	"$FFMPEG" -hide_banner -loglevel error -y -i "$f" -map 0:v:0 -an -vf "scale=${WIDTH:-640}:-2:flags=lanczos,fps=24" -c:v libtheora -q:v 5 "$out"
	echo "$out $(du -k "$out" | cut -f1)KB"
done
