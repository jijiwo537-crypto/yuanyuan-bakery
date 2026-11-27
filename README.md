# 圓圓的甜點店

Godot 4.7.2 / GDScript / Metal Mobile。橫式、離線的 3D 甜點店經營遊戲開發專案。

## 開啟遊戲

直接開啟 `builds/macos/YuanYuan.app`。專案可在 Godot 中開啟 `project.godot` 後按 F6/F5。

- 輕點地板，圓圓會繞過家具走到目的地；拖曳畫面可轉動鏡頭，滑鼠滾輪縮放。
- 客人從入口開門進店，走到座位。輕點客人上方的甜點氣泡，圓圓會走到烤箱取餐、端盤並親自出餐。
- 輕點烤箱，選擇食譜。製作時抓準金色區域攪拌，可得到額外小費。連續服務可累積最高五次加成。
- 右側「商店」：用金幣購買新甜點（41 道，含格子鬆餅、舒芙蕾、千層、厚片、昭和喫茶店飲品），小店等級越高解鎖越多；已在菜單上的料理可用金幣升星（每顆星售價 +10%，最高 ★5）。「店鋪」分頁可雇用小幫手、增加佈置與座位。工作區工具不再升級。
- 店內扭蛋機（收藏扭蛋）：用甜星轉出收藏品，擺進店裡的展示台；重複的收藏返還 1 顆甜星。
- 成就頁左上角的「預覽成就演出」可隨時觀看成就達成動畫（不發放獎勵）。
- 每三份訂單獲得一顆甜星；開店心願完成六份訂單另贈 50 金幣和 3 顆甜星。
- 設定入口在右上角；每日禮物在甜星下方。音樂、震動與裝飾動畫可分別關閉。

## 美術資產

`assets/models/yuanyuan.glb` 是依使用者參考圖製作的可動絨毛小象，並非平面貼圖。前後各一隻腳，耳朵、四節鼻子、頭部與身體綁定骨架；包含 idle、walk、bake、happy 動畫。絨毛使用實際幾何纖維。

`art_source/` 保存可編輯的 Blender 原始檔；`tools/build_art.py`、`tools/build_guests.py` 保存資產製作程式。餐廳有八組座位、窗邊長椅、入口活動門、烘焙區、備料島、清洗區與咖啡區。長尾山雀飯糰與青蛙萊得依正面原圖建立獨立 3D 模型。側面與背面是依正面推定。

主角外觀仍應以使用者的最終美術驗收為準。目前模型是依單張側面參考重建，其他角度包含推定設計。

## 資料與存檔

- `data/catalog.json`：食譜、成本、製作時間、稀有度權重、收藏及角色台詞。
- `scripts/game_state.gd`：經營、庫存、端盤、連續服務、耐心、抽獎、保底與存檔。
- `scripts/bakery_world.gd`：模型、骨架動畫、導航、客人進出、門、鏡頭及照明。`CrowdSolver` 在所有角色移動後做軟碰撞分離（只推到可走地面），角色之間不會互相重疊；客人入座時依自身模型與桌緣的距離決定椅子拉出多少，不會與桌子穿模。
- 圓圓的托盤只放仍有客人在等的餐點；客人離開、改點或被小幫手服務後，多出的餐點自動回到展示櫃。
- `scripts/main.gd`：遊戲互動、操作提示與功能畫面。
- `scripts/feedback.gd`：音效播放（24 聲道池、音高微變化、各按鈕材質專屬音色）與 Core Haptics 震動節奏。
- `assets/sfx/`：70 個原創合成音效，由 `python3 tools/build_sfx.py`（僅需 numpy）重新產生：鐘琴、木琴、撥弦、FM、濾波噪音、合成殘響，全部在 C 大調／五聲音階上，重疊時也和諧。
- `scripts/ceremony.gd`：開店（草莓徽章旋轉落下、衝擊波、光芒、彩帶，「開店囉！」）與打烊（夜色、月亮徽章、星星，「打烊囉」）演出，只有一個徽章和一句大字。
- `scripts/pop_text.gd`、`shaders/candy_text.gdshader`：獎勵字與製作評分字。只有一種外觀，也就是遊戲原本的樣子：純色字面＋粗的可可色描邊，和 HUD 同一個粗體、和店內繪本線條同一種墨色；沒有漸層、光暈或底塊。整個字放大落下再回到原尺寸，數字滾動定格。字級固定為幾個級距，`PopText.prewarm` 在載入時先把會用到的字形算好，演出時不再即時產生字形。
- `scripts/minigame.gd`、`assets/bake/*.svg`：製作餐點的小遊戲。碗、打蛋器、烤箱儀表、蛋糕、擠花袋、杯子與量杯是向量插圖（以三倍大小匯入）；MISS／OK／GOOD／GREAT／PERFECT 沿用原本的純色描邊字，各有自己的顏色與大小，並置中顯示。
- `tools/fix_work_area.gd`：修正工作區懸空的櫃門（已套用在 `bakery_shell.scn`）。
- `scripts/achievement_show.gd`：成就獎牌落下、衝擊波、緞帶與獎勵飛入、收進獎盃按鈕。
- `scripts/visual_fx.gd`：金幣噴泉與吸入、數字跳動、衝擊波與光暈、出餐評分、經驗條與 LEVEL UP。
- `scripts/gacha_show.gd`：菜單扭蛋機 3D 模型與演出；背景 `shaders/gacha_backdrop.gdshader` 為全螢幕延伸，光暈不會被裁切。
- `scripts/ui_kit.gd`：介面共用風格（奶油紙面、可可色描邊、色票、粗體字）與繪製工具。
- `scripts/candy_button.gd`：有厚度、按下會下沉回彈的糖果按鈕；文字中的 `{coin}`、`{star}`、`{heart}` 會顯示成 3D 圖示。
- `scripts/icon_studio.gd`：在同一個小 3D 舞台即時渲染金幣、甜星、禮物、愛心與三種甜點圖示（`shaders/icon_toon.gdshader`）。
- `scripts/hud_widgets.gd`：等級徽章、滾動數字的貨幣條、心願標籤、連續款待橫幅、提示、緞帶標題、開關等 HUD 元件。
- `scripts/order_bubble.gd`、`hud_meter.gd`、`bake_meter.gd`、`visual_fx.gd`：客人訂單泡泡（耐心環）、糖果進度條、攪拌儀表與彩紙／金幣飛入特效。

存檔在 Godot 的 `user://bakery_v1.json`；Mac 位於 `~/Library/Application Support/Godot/app_userdata/圓圓的甜點店/`。每十秒、重要操作、失去焦點及退出時自動儲存；使用暫存檔替換和上一份備份。抽獎在演出前提交獎勵，避免退出重抽。沒有掛機收入：小店只在營業時賺錢。

五級抽獎（白、藍、紫、金、星夜）基礎機率為 62%、25%、9%、3.9%、0.1%，每道料理的稀有度寫在 `data/catalog.json` 的 `rarity`。第 30 / 80 / 200 抽分別保證夢幻以上 / 傳說以上 / 星夜；各計數在抽到對應或更高稀有度後重置。保底使用條件權重重新分配。無付費購買、無廣告、無伺服器。

## iOS 與 Xcode

`builds/ios/YuanYuan.xcodeproj` 為 Godot 匯出的原生 iOS 專案。已設定橫式，觸控會轉為遊戲輸入。Godot 的 iOS 實作會將 `Input.vibrate_handheld` 交由支援裝置的 Core Haptics 處理，並提供系統降級。

可重現的未簽章建置：

```sh
xcodebuild -project builds/ios/YuanYuan.xcodeproj -scheme YuanYuan \
  -configuration Debug -sdk iphoneos -destination 'generic/platform=iOS' \
  -derivedDataPath builds/DerivedData CODE_SIGNING_ALLOWED=NO build
```

在裝有 Godot 4.7.2、對應 iOS 匯出模板與 Xcode 的 Mac 上，可直接指定已配對、啟用開發者模式的手機。腳本從專案產生 Xcode 專案、簽署、安裝並啟動。

```sh
xcrun devicectl list devices
python3 tools/ios_device.py '<裝置名稱或識別碼>'
```

Godot 在 PATH 以外時可設定 `GODOT_BIN`。換開發團隊可傳入 `--team`。另一個團隊也需在匯出設定中使用自己可簽署的 Bundle ID。

## 造型室

[開啟私人圓圓造型室](https://yuanyuan-plush-atelier.abai.chatgpt.site)。在側面、正面與餐廳視角調整身體、頭、雙耳、象鼻、前後腳、刺繡眼睛、蝴蝶結與絨毛，並預覽走路與烘焙。點「複製造型碼」，在遊戲右上角的小店設定點「貼上造型碼」。也可匯出 JSON 再由遊戲讀取。舊版設定可沿用。

`studio/dist` 可用靜態 HTTP server 直接開啟。瀏覽器與遊戲使用相同骨架、動畫、絨毛形變和參數規格。修改規格時同步 `data/appearance.json` 與 `studio/dist/appearance.json`。編輯 `studio/src` 後在 `studio` 執行 `npm ci && npm run build:viewer`。

## 協作與美術重建

餐廳使用深度描邊、階調材質、依窗洞裁切的動態光束，以及對最終色彩邊緣的抗鋸齒處理。3D 畫面以螢幕實際像素渲染（不再以 900 線渲染後放大），介面使用 4× MSAA；若裝置連續兩秒達不到目標幀率，3D 解析度會自動降一級（`scripts/main.gd` 的 `watch_frame_rate`）。舞台、窗框、庭院及外圍植栽都是 3D 幾何。

- Godot 直接使用已提交的 GLB。使用 Blender 4.5 重建整間店後，執行 `tools/refine_windows.py` 切出實際窗洞。庭園則由 `python3 tools/build_conservatory.py` 生成。
- `tools/build_named_guests.py` 建立飯糰與萊得。原圖與角色資料分別在 `assets/references`、`data/catalog.json`。
- 用 Blender 執行 `tools/build_art.py`，設定 `YUAN_ART_PART=hero` 生成完整圓圓，再設 `YUAN_ART_PART=hero_mobile` 生成保留同骨架與表面、較少獨立纖維的手機模型。將完整 GLB 以 gzip 壓縮至 `studio/dist/assets/yuanyuan.glb.gz`。
- 星夜蛋糕（最高稀有度）的深藍金點糖衣、四角星與揭曉鏡頭可在扭蛋機點「預覽星夜演出」查看。預覽不扣甜星。

## 檢查

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script res://tests/test_state.gd
godot --path . --script res://tests/gameplay_smoke.gd
godot --path . --script res://tests/visual_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/fx_profile.gd
SHOTS=styles,mini,xp,kitchen godot --path . --fixed-fps 60 --script res://tests/fx_shots.gd
```

`fx_profile.gd` 量測每種獎勵演出的單幀 CPU 時間（找出卡頓的那一幀）；`fx_shots.gd` 在固定幀擷取獎勵字、製作小遊戲、經驗條與工作區近照。

測試使用獨立存檔，檢查經濟、庫存、解鎖、抽獎分布與保底、重複物品、不給掛機收入、防重複領取、損毀存檔恢復，以及實際角色走路、開門、取餐、出餐、製作與客人離場。截圖在 `docs/`。

## 授權

3D 場景、角色建模與程式為本專案製作；主角設計源自使用者提供的參考圖，其原始權利不因本專案而變更。Noto Sans CJK TC 使用 SIL Open Font License，全文在 `assets/fonts/OFL.txt`。Godot、Blender 為開發工具，不包含在遊戲原始資產的授權聲明中。

### iPhone 幀時間量測

在開發簽署版的 App 資料容器 `Documents/measure_next_launch` 放入空檔，再啟動遊戲，會進入獨立測試存檔。遊戲先預熱六秒、安排兩次出餐，連續取樣約 36 秒。切到背景會重新開始計時。結果寫在同一容器的 `Documents/frame_sample.json`，記錄平均幀率、幀時間百分位、解析度與實際出餐數。測量結束後回到玩家存檔。

飯糰與萊得的側面可以在[客人造型室](https://yuanyuan-guest-sculpt.abai.chatgpt.site)使用推移、膨脹、縮小與平滑筆刷修改，下載 GLTF 後用 tools/import_model.gd 匯入。

## 目標、簽到與故事

- 每日簽到：每天第一次開遊戲會跳出七天簽到表，點發光的那一格領取；連續七天有大禮包，每一輪的獎勵不同，連續完成一輪下一輪金幣 +10%（最多 +50%），中斷就從第 1 天重來。定義在 `data/quests.json` 的 `checkin`。
- 任務（右側卷軸按鈕）：主線 12 章、支線（每位客人的故事與好感度目標）、每日任務 3 個、每週任務 10 個。左上方的主線追蹤條隨時顯示下一個目標。邏輯在 `scripts/progress.gd`。
- 故事：每位客人都有特殊劇情（`data/story.json`）。好感度與天數達標後，客人頭上會出現「！」，點下去播放電影感對話（上下黑邊、鏡頭靠近、可選擇回答），接著客人會提出特別請求；送達後播放結尾並發獎勵。播放器在 `scripts/story_player.gd`。
- 台詞編輯室：`studio/story.html`（由 `tools/build_story_studio.py` 從 `studio/story_template.html` 產生）。所有角色的台詞與劇情都可以在這裡改，按「複製台詞碼」後在遊戲「設定 → 貼上台詞碼」套用（存在 `user://story.json`）。
- 每日變化：本日推薦料理（售價 +50%、更常被點）、VIP 貴賓（皇冠標記，雙倍金幣與 1 顆甜星）、營業中段的 20 秒「午間尖峰」（每份 +50%）。

## 文字配色

獎勵字（+金幣、+EXP、完美出爐、PERFECT…）每一種的顏色寫在 `data/lettering.json`：`start` 是第一個字的色相、`span` 是到最後一個字轉了幾度，`sat`／`val` 是鮮豔度與亮度（PERFECT 為 0.82／1.0），`ink`／`lip` 是描邊與字的側面。
[圓圓文字配色室](https://claude.ai/artifact/BqL4qEFnDeLs5aCHNNt8Ug)（原始檔 `studio/lettering.html`）可以逐字調整並預覽，按「複製配色碼」後在遊戲設定按「貼上文字配色碼」即可套用（存在 `user://lettering.json`）；「還原文字配色」回到預設。

飯糰的身體由 `tools/round_riceball.gd` 改得更圓、頭頂更圓潤；它直接修改 `assets/models/guest_riceball.glb`，重跑 `tools/build_named_guests.py` 之後要再執行一次。
