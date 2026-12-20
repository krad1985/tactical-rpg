extends Node
## 版本檢查：啟動時查 GitHub Releases 最新版，只提示不自動下載。
## 有新版時右上顯示「新版 vX 點此下載」按鈕，點擊開瀏覽器到 Release 頁，
## 由玩家自己下載替換（自動下載替換在 Windows 上反覆失敗，2026-12-19 改此方式）。
## 編輯器內執行時跳過檢查（仍顯示版本號）。

const REPO := "krad1985/tactical-rpg"
const RELEASES_URL := "https://github.com/krad1985/tactical-rpg/releases/latest"

var label: Label
var update_btn: Button
var http: HTTPRequest
var release_url := RELEASES_URL

func _ready() -> void:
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
	update_btn = Button.new()
	update_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	update_btn.position = Vector2(-320, 36)
	update_btn.size = Vector2(312, 34)
	update_btn.add_theme_font_size_override("font_size", 16)
	update_btn.visible = false
	update_btn.pressed.connect(func() -> void: OS.shell_open(release_url))
	layer.add_child(update_btn)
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

## 是否有新版可提示下載
static func has_new_version(current: String, latest: String) -> bool:
	return version_greater(latest, current)

func _on_check_completed(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		label.text += "（更新檢查失敗）"
		return
	var data: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(data) != TYPE_DICTIONARY:
		return
	var new_version := str(data.get("tag_name", "")).trim_prefix("v")
	if not has_new_version(_current_version(), new_version):
		label.text += "（最新）"
		return
	release_url = str(data.get("html_url", RELEASES_URL))
	if release_url == "":
		release_url = RELEASES_URL
	update_btn.text = "新版 v%s 點此下載" % new_version
	update_btn.visible = true
