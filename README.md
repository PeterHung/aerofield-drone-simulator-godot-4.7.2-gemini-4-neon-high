# AEROFIELD · Godot 4.7.2 無人多旋翼機基本級術科模擬器

以 **Godot 4.7.2 / GDScript** 重新實作的繁體中文無人機術科飛行訓練工作站，依循交通部民用航空局 **AC 107-005D《遙控無人機術科測驗規範》（發行 2025.2.15，勘誤 2026.1.21）附錄 4 無人多旋翼機基本級** 流程設計。

## 符合之基本級規範重點

- **七大測驗科目（A–G）**：
  - **A. 飛行前檢查**：官方九類系統知識（載具類型／型式、最大起飛總重、酬載重量、重心位置、螺旋槳或旋翼規格、動力規格、電池或燃料規格、遙控設備與頻率、滯空時間）、八方向搖桿實測（馬達停止）、開關檢查與逆時針 360° 繞機檢查。
  - **B. 定點起降及四面停懸**：H 點約 1–2 m 朝外→朝右→朝內→朝左→朝外五段各 5 秒（含）以上停懸、四次順時針 90° 轉向、朝外定點降落 H（起落架不得超線）。
  - **C. 8 字水平圓**：H 點朝外 1–2 m 停懸 5 秒以上 → 左圓逆時針（P4→P1→P2→P3→P4）→ 右圓順時針（P4→P5→P6→P7→P4）→ 機頭朝外後退返航 H 懸停口誦結束。
  - **D. 側面懸停及前進、後退**：機頭朝左與朝右之八段 5 秒以上定點停懸與前進／後退（後退距離：I 級 12 m、II 級 18 m、III 級 24 m）。
  - **E. 高度保持五邊飛行**：H 點朝外約 1–2 m 停懸 5 秒以上 → 旋轉機頭朝頂風方向 → 沿 P3–P7 延伸線迎風爬升至約 20 m → 維持等高等速繞飛五邊（最小空域 I 級 80×20 m、II 級 120×30 m、III 級 160×40 m）→ 第五邊通過 P3–P7 延伸線下降回 H 約 1–2 m 懸停口誦結束並待命 F。
  - **F. 緊急處置程序（2025/2026 修訂版）**：自 H 轉向頂風執行五邊待命，接獲緊急返航口令後口誦「3、2、1、Go」並立即原處懸停，合理下滑角穩定進場至較近一側八字內圈上方約 1–2 m（不限機頭方向、免 5 秒懸停），調整下降率精準降落於內圈（不得壓線或撞角錐）後口誦結束。
  - **G. 飛行後檢查**：停機斷電、逆時針 360° 繞機檢查與飛行後紀錄。
- **測驗時限（第（二十二）點）**：30 分鐘飛行測驗倒數 **不含 A 飛行前檢查與 G 飛行後檢查**，僅累計 B–F 科目。
- **操作模式與測驗註記**：支援 **定位模式（註記）** 與 **姿態模式（一般測驗）**，自動記錄於訓練報告與匯出 JSON；亦提供 **導引練習** 與 **獨立練習（鎖定目視視角與輔助）**。
- **重大違失檢核**：飛越飛手安全線後方、撞擊角錐、撞擊性落地、超出模擬空域、起落架超線壓線、四面停懸逆轉、緊急口令未於 30 秒確認或原處漂移超限。

## 執行方式

1. 確認已安裝 **Godot 4.7.2**（macOS：`brew install --cask godot`）。
2. 雙擊專案內的 `啟動 AEROFIELD.command`，或在終端機執行：
   ```sh
   godot --path /Users/peterhung/Documents/Gemini/Project/aerofield-drone-simulator-godot
   ```
3. 或以 Godot 4.7.2 Project Manager 匯入 `project.godot` 並按 `F5`。

## 快捷鍵

| 按鍵 | 功能 |
| --- | --- |
| `Enter` | 開始科目／口誦確認／檢查確認／下一科 |
| `Space` | 啟動馬達（需先完成口誦確認） |
| `W` / `S` | 上升 / 下降 |
| `Q` / `E`（或 `A` / `D`） | 機頭左轉 / 右轉 |
| `↑` / `↓` / `←` / `→` | 依機頭方向前後／左右平移 |
| `Shift`（按住） | 35% 慢速微調 |
| `R` | F 科緊急返航口令／口誦確認 |
| `P` | 暫停 / 繼續 |
| `F11` / `Esc` | 考場全螢幕 / 返回 |

## 專案架構

- `scripts/core/training_spec.gd`：AC 107-005D 基本級科目、場地幾何、檢查表與航線產生器
- `scripts/core/flight_engine.gd`：固定 120 Hz 飛行物理、偏差統計、重大違失判定與 JSON 匯出
- `scripts/input/flight_input.gd`：鍵盤／遊戲手把／雙觸控搖桿與置中保護閘門
- `scripts/scene/airfield_scene.gd`：Godot 4.7 原生 3D 考場、動態天空、導航燈四旋翼機、風袋與四視角相機
- `scripts/ui/minimap_panel.gd`：2D 戰術俯視雷達（含風向與即時飛行軌跡）
- `scripts/ui/virtual_stick_pad.gd`：滑鼠／多點觸控雙搖桿
- `scripts/ui/hud_theme.gd`：工作站介面主題與樣式元件
- `scripts/audio/flight_audio.gd`：本地程式合成音效、馬達聲與系統中文 TTS
- `scripts/main.gd`：工作站主控制器

## 自動化測試（Godot 4.7.2 Headless）

```sh
godot --headless --path . --editor --import --quit
godot --headless --path . --script tests/test_flight_engine.gd
godot --headless --path . --script tests/test_workstation_ui.gd
godot --headless --path . --script tests/test_display_layout.gd
```
