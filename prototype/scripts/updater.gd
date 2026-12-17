extends Node
## 自動更新：啟動時檢查 GitHub Releases 最新版，有新版就下載、
## 用批次檔在遊戲關閉後替換 exe 並重啟。編輯器內執行時跳過。
## 防迴圈：記錄已嘗試更新的版本（user://update_attempt.cfg）；
## 同一版本只自動嘗試一次，替換失敗重開舊版時不再下載，改顯示手動下載提示。
## 批次檔會重試 move 直到成功或逾時，成功才啟動新版，失敗則啟動舊版並留下標記。

const REPO := "krad1985/tactical-rpg"
const ASSET_NAME := "tactical-rpg.exe"
const ATTEMPT_PATH := "user://update_attempt.cfg"

var label: Label
var http: HTTPRequest
var download_url := ""
var new_version := ""

func _ready() -> void:
	# 版本號：右上方純文字（無框），最高圖層，清楚但不礙眼
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	label = Label.new()
	label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	label.position = Vector2(-320, 8)
	label.size = Vector2(312, 28)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(1, 1, 1, 0.85))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.text = "v" + _current_version()
	layer.add_child(label)
	if OS.has_feature("editor"):
		return
	http = HTTPRequest.new()
	add_child(http)
	http.request_completed.connect(_on_check_completed)
	var err := http.request(
		"https://api.github.com/repos/%s/releases/latest" % REPO,
		["User-Agent: tactical-rpg-updater", "Accept: application/vnd.github+json"])
	if err != OK:
		label.text += "（更新檢查失敗）"

func _current_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))

## 版本比較：a > b 回傳 true（"0.1.12" 形式，忽略開頭 v）
static func version_greater(a: String, b: String) -> bool:
	var pa := a.trim_prefix("v").split(".")
	var pb := b.trim_prefix("v").split(".")
	for i in range(maxi(pa.size(), pb.size())):
		var va := int(pa[i]) if i < pa.size() else 0
		var vb := int(pb[i]) if i < pb.size() else 0
		if va != vb:
			return va > vb
	return false

## 是否應自動更新：最新版較新、且該版本尚未嘗試過（防替換失敗無限迴圈）
static func should_update(current: String, latest: String, attempted: String) -> bool:
	return version_greater(latest, current) and latest.trim_prefix("v") != attempted.trim_prefix("v")

func _attempted_version() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(ATTEMPT_PATH) == OK:
		return str(cfg.get_value("update", "attempted_version", ""))
	return ""

func _record_attempt(version: String) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("update", "attempted_version", version)
	cfg.save(ATTEMPT_PATH)

func _on_check_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		label.text += "（更新檢查失敗）"
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		return
	new_version = str(data.get("tag_name", "")).trim_prefix("v")
	if not version_greater(new_version, _current_version()):
		label.text += "（最新）"
		return
	if not should_update(_current_version(), new_version, _attempted_version()):
		# 上次更新此版本失敗（替換未成功），不再自動重試，避免無限下載重開
		label.text = "v%s（新版 v%s 自動更新失敗，請至 GitHub Releases 手動下載）" % [_current_version(), new_version]
		return
	for asset in data.get("assets", []):
		if str(asset.get("name", "")) == ASSET_NAME:
			download_url = str(asset.get("browser_download_url", ""))
	if download_url == "":
		return
	label.text = "發現新版 v%s，下載中…" % new_version
	var dl := HTTPRequest.new()
	add_child(dl)
	dl.download_file = _exe_dir().path_join("tactical-rpg-new.exe")
	dl.request_completed.connect(_on_download_completed)
	dl.request(download_url, ["User-Agent: tactical-rpg-updater"])

func _exe_dir() -> String:
	return OS.get_executable_path().get_base_dir()

## 下載檔完整性粗檢：大小 > 1MB 且開頭為 MZ（Windows exe）
static func is_valid_exe(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	if f.get_length() < 1024 * 1024:
		return false
	var head := f.get_buffer(2)
	return head.size() == 2 and head[0] == 0x4D and head[1] == 0x5A

func _on_download_completed(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var new_path := _exe_dir().path_join("tactical-rpg-new.exe")
	if result != HTTPRequest.RESULT_SUCCESS or code != 200 or not is_valid_exe(new_path):
		label.text = "v%s（新版下載失敗，繼續使用目前版本）" % _current_version()
		return
	# 先記錄嘗試版本：即使替換失敗重開舊版，也不會再自動下載同一版
	_record_attempt(new_version)
	label.text = "下載完成，重新啟動更新中…"
	var dir := _exe_dir()
	var bat_path := dir.path_join("update.bat")
	var exe_name := OS.get_executable_path().get_file()
	# 批次檔：等舊程序結束、重試 move（檔案鎖定/防毒掃描時舊版 move 會靜默失敗，
	# 之後又啟動舊版偵測新版形成迴圈）；move 成功才啟動，逾時也啟動舊版進遊戲。
	var bat := "@echo off\r\n"
	bat += "set tries=0\r\n"
	bat += ":retry\r\n"
	bat += "timeout /t 1 /nobreak >nul\r\n"
	bat += "move /y \"%s\" \"%s\" >nul 2>&1\r\n" % [new_path, dir.path_join(exe_name)]
	bat += "if not exist \"%s\" goto done\r\n" % new_path
	bat += "set /a tries+=1\r\n"
	bat += "if %tries% lss 30 goto retry\r\n"
	bat += ":done\r\n"
	bat += "start \"\" \"%s\"\r\n" % dir.path_join(exe_name)
	bat += "del \"%~f0\"\r\n"
	var f := FileAccess.open(bat_path, FileAccess.WRITE)
	if f == null:
		label.text = "v%s（更新失敗：無法寫入更新腳本，請手動下載新版）" % _current_version()
		return
	f.store_string(bat)
	f.close()
	OS.create_process("cmd", ["/c", bat_path])
	get_tree().quit()
