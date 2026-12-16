extends Node
## 自動更新：啟動時檢查 GitHub Releases 最新版，有新版就下載、
## 用批次檔在遊戲關閉後替換 exe 並重啟。編輯器內執行時跳過。

const REPO := "krad1985/tactical-rpg"
const ASSET_NAME := "tactical-rpg.exe"

var label: Label
var http: HTTPRequest
var download_url := ""
var new_version := ""

func _ready() -> void:
	# 版本號常駐左上角：深色底白字、最高圖層，所有畫面都看得到（編輯器內也顯示，只跳過更新檢查）
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var panel := Panel.new()
	panel.position = Vector2(6, 6)
	panel.size = Vector2(150, 34)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0.65)
	sb.set_corner_radius_all(6)
	panel.add_theme_stylebox_override("panel", sb)
	layer.add_child(panel)
	label = Label.new()
	label.position = Vector2(14, 10)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.text = "版本 v" + _current_version()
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

func _on_download_completed(result: int, code: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		label.text = "新版下載失敗，繼續使用目前版本"
		return
	label.text = "下載完成，重新啟動更新中…"
	var dir := _exe_dir()
	var bat_path := dir.path_join("update.bat")
	var exe_name := OS.get_executable_path().get_file()
	var bat := "@echo off\r\n"
	bat += "timeout /t 2 /nobreak >nul\r\n"
	bat += "move /y \"%s\" \"%s\"\r\n" % [dir.path_join("tactical-rpg-new.exe"), dir.path_join(exe_name)]
	bat += "start \"\" \"%s\"\r\n" % dir.path_join(exe_name)
	bat += "del \"%~f0\"\r\n"
	var f := FileAccess.open(bat_path, FileAccess.WRITE)
	if f == null:
		label.text = "更新失敗（無法寫入更新腳本）"
		return
	f.store_string(bat)
	f.close()
	OS.create_process("cmd", ["/c", bat_path])
	get_tree().quit()
