#!/bin/bash
# 雙擊執行：下載最新修改 → 建置 → 安裝並開啟 iPhone 上的遊戲。
cd "$(dirname "$0")"
finish() { echo; read -r -p "$1（按 Enter 關閉）"; exit "${2:-0}"; }
echo "① 下載最新修改…"
git pull --ff-only || finish "下載失敗：本機可能有未提交的修改，請把畫面截圖給 Claude。" 1
echo "② 建置並安裝到 iPhone（約數分鐘）…"
python3 tools/ios_device.py "$@" || finish "安裝失敗，請把畫面截圖給 Claude。" 1
finish "✅ 完成！iPhone 上已開啟最新版本。"
