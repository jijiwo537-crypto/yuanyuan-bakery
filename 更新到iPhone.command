#!/bin/bash
# 雙擊執行：下載最新修改 → 建置 → 安裝並開啟 iPhone 上的遊戲。
# 這台 Mac 上如果有改過的檔案（例如 Godot 或 Xcode 自動改的），會先自動備份
# 再更新，不會弄丟：未提交的修改存進 git stash，本機自己的提交存成一個備份分支。
cd "$(dirname "$0")"
finish() { echo; read -r -p "$1（按 Enter 關閉）"; exit "${2:-0}"; }
echo "① 下載最新修改…"
branch=$(git rev-parse --abbrev-ref HEAD)
git fetch origin "$branch" || finish "連不上 GitHub，請確認網路後再試一次。" 1
stamp=$(date +%Y%m%d-%H%M%S)
if [ -n "$(git status --porcelain)" ]; then
  git stash push -u -m "更新前自動備份 $stamp" >/dev/null && echo "   本機改過的檔案已備份（git stash：更新前自動備份 $stamp）"
fi
if git merge-base --is-ancestor HEAD "origin/$branch"; then
  git merge --ff-only "origin/$branch" -q || finish "更新失敗，請把畫面截圖給 Claude。" 1
else
  git branch "本機備份-$stamp" >/dev/null && echo "   本機自己的提交已備份成分支：本機備份-$stamp"
  git reset --hard "origin/$branch" -q || finish "更新失敗，請把畫面截圖給 Claude。" 1
fi
echo "   已是最新版本：$(git log -1 --format=%s | head -c 60)"
echo "② 建置並安裝到 iPhone（約數分鐘）…"
python3 tools/ios_device.py "$@" || finish "安裝失敗，請把畫面截圖給 Claude。" 1
finish "✅ 完成！iPhone 上已開啟最新版本。"
