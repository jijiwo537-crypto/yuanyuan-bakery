#!/usr/bin/env bash
# 匯出網頁版到 builds/web/。需要 Godot 4.7.2 與對應的 web 匯出模板。
# 用法：GODOT=/path/to/godot tools/build_web.sh
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
mkdir -p builds/web
"$GODOT" --headless --import
"$GODOT" --headless --export-release "Web" builds/web/index.html
mkdir -p builds/web/sculpt/models
cp studio/sculpt/index.html builds/web/sculpt/index.html
cp assets/models/guest_riceball.glb assets/models/guest_laide.glb builds/web/sculpt/models/
echo "完成：builds/web/ （本機測試：cd builds/web && python3 -m http.server 8060）"
