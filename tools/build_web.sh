#!/bin/sh
# 匯出網頁版並加上版本號,避免瀏覽器快取舊檔。用法:GODOT=/path/to/godot sh tools/build_web.sh
set -e
"$GODOT" --headless --path . --export-release Web docs/index.html
V=$(md5sum docs/index.pck | cut -c1-10)
sed -i "s/const GODOT_CONFIG = {/const GODOT_CONFIG = {\"mainPack\":\"index.pck?v=$V\",/; s/src=\"index.js\"/src=\"index.js?v=$V\"/" docs/index.html
