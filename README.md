# 最強冒險團決定賽（戰棋遊戲）

方格地圖戰棋 RPG：王國建國千年慶典的「最強冒險團決定賽」，
有限自由轉職、技能／道具格組合、城鎮養成、隨機賽程。

## 下載與版本檢查

到 [Releases](https://github.com/krad1985/tactical-rpg/releases/latest)
下載 `tactical-rpg.exe`（Windows 單檔，免安裝）。
之後每次啟動遊戲會檢查新版；有新版時右上出現「新版 vX 點此下載」，點擊開瀏覽器到 Release 頁自行下載替換（不自動下載更新）。

## 開發

- 引擎：Godot 4.3（`prototype/` 為專案目錄）
- 推送到 `main` 後 GitHub Actions 自動匯出 Windows 版並發佈 Release，
  版本號 `0.1.<run number>` 自動遞增並寫入遊戲。
- 設計文件：DESIGN.md（總規格）、SKILLS.md、ITEMS.md、
  OPPONENTS.md、TOWN.md、TOWN_PROTOTYPE.md、ACHIEVEMENTS.md
- 規則層測試：`godot --headless --path prototype --script tests/run_tests.gd`

推送到 main 後 GitHub Actions 會自動建置 Windows 版並發佈 Release，遊戲啟動時檢查新版並提示下載連結。
