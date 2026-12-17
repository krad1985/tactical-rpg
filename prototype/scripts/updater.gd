extends Node
## 自動更新：啟動時檢查 GitHub Releases 最新版。發現新版後不自己下載，
## 而是啟動外部 PowerShell 更新助手、遊戲立即關閉；助手等原程序結束後
## 才下載新版、驗證、替換 exe 並啟動新版，失敗則啟動舊版並寫 update.log。
## 這樣下載與替換時原 exe 不被執行中程序鎖定（舊版批次 move 失敗的主因）。
## 防迴圈：記錄已嘗試更新的版本（user://update_attempt.cfg）；
## 同一版本只自動嘗試一次，失敗重開舊版時不再下載，改顯示手動下載提示。
## 編輯器內執行時跳過。

const REPO := "krad1985/tactical-rpg"
const ASSET_NAME := "tactical-rpg.exe"
const ATTEMPT_PATH := "user://update_attempt.cfg"
const HELPER_NAME := "update_helper.ps1"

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
		# 上次更新此版本失敗，不再自動重試，避免無限下載重開
		label.text = "v%s（新版 v%s 自動更新失敗，請至 GitHub Releases 手動下載）" % [_current_version(), new_version]
		return
	for asset in data.get("assets", []):
		if str(asset.get("name", "")) == ASSET_NAME:
			download_url = str(asset.get("browser_download_url", ""))
	if download_url == "":
		return
	if not OS.has_feature("windows"):
		label.text = "v%s（發現新版 v%s，請手動下載）" % [_current_version(), new_version]
		return
	_launch_helper()

func _exe_dir() -> String:
	return OS.get_executable_path().get_base_dir()

## 下載檔完整性粗檢：大小 > 1MB 且開頭為 MZ（Windows exe）。
## 實際下載驗證在更新助手內做，這裡保留給測試與未來用途。
static func is_valid_exe(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	if f.get_length() < 1024 * 1024:
		return false
	var head := f.get_buffer(2)
	return head.size() == 2 and head[0] == 0x4D and head[1] == 0x5A

## 寫出更新助手腳本並啟動，成功後記錄嘗試版本並關閉遊戲。
## 路徑與網址走命令列參數傳入（Godot 負責引號），腳本本體純 ASCII，
## 避免 PowerShell 5.1 把無 BOM 的 UTF-8 腳本當 ANSI 讀、中文路徑亂碼。
func _launch_helper() -> void:
	var helper_path := _exe_dir().path_join(HELPER_NAME)
	var f := FileAccess.open(helper_path, FileAccess.WRITE)
	if f == null:
		label.text = "v%s（更新失敗：無法寫入更新助手，請手動下載新版）" % _current_version()
		return
	f.store_string(build_helper_script())
	f.close()
	var pid := OS.create_process("powershell.exe", [
		"-NoProfile", "-ExecutionPolicy", "Bypass", "-WindowStyle", "Hidden",
		"-File", helper_path,
		"-GamePid", str(OS.get_process_id()),
		"-DownloadUrl", download_url,
		"-ExePath", OS.get_executable_path(),
	])
	if pid <= 0:
		label.text = "v%s（更新失敗：無法啟動更新助手，請手動下載新版）" % _current_version()
		return
	# 助手已啟動才記錄嘗試版本：即使更新失敗重開舊版，也不會再自動嘗試同一版
	_record_attempt(new_version)
	label.text = "發現新版 v%s，關閉後自動更新…" % new_version
	get_tree().quit()

## 更新助手 PowerShell 腳本（純 ASCII）。流程：
## 等原程序 PID 結束 → 下載新版 → 驗證大小與 MZ → 原 exe 改名備份 →
## 新版改名就位 → 啟動新版、刪備份。任一步失敗：還原備份、啟動舊版。
## 全程寫 update.log（exe 同目錄）供診斷。
static func build_helper_script() -> String:
	var lines := [
		"param([int]$GamePid, [string]$DownloadUrl, [string]$ExePath)",
		"$ErrorActionPreference = 'Stop'",
		"$dir = Split-Path -Parent $ExePath",
		"$log = Join-Path $dir 'update.log'",
		"$newExe = Join-Path $dir 'tactical-rpg-new.exe'",
		"$backup = Join-Path $dir 'tactical-rpg-backup.exe'",
		"function Log($msg) {",
		"  try { Add-Content -LiteralPath $log -Encoding UTF8 -Value ((Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + ' ' + $msg) } catch {}",
		"}",
		"function Move-WithRetry($src, $dst) {",
		"  for ($i = 0; $i -lt 20; $i++) {",
		"    try { Move-Item -LiteralPath $src -Destination $dst -Force; return }",
		"    catch { Start-Sleep -Milliseconds 500 }",
		"  }",
		"  Move-Item -LiteralPath $src -Destination $dst -Force",
		"}",
		"try {",
		"  Log \"update start: pid=$GamePid exe=$ExePath\"",
		"  # Wait for the game process to exit so the exe is not locked.",
		"  $deadline = (Get-Date).AddSeconds(60)",
		"  while ((Get-Date) -lt $deadline) {",
		"    $proc = Get-Process -Id $GamePid -ErrorAction SilentlyContinue",
		"    if (-not $proc) { break }",
		"    try { if ($proc.Path -and $proc.Path -ne $ExePath) { break } } catch {}",
		"    Start-Sleep -Milliseconds 500",
		"  }",
		"  Log 'game exited, downloading'",
		"  if (Get-Command curl.exe -ErrorAction SilentlyContinue) {",
		"    & curl.exe -L --fail --retry 3 -o $newExe $DownloadUrl",
		"    if ($LASTEXITCODE -ne 0) { throw \"curl failed: $LASTEXITCODE\" }",
		"  } else {",
		"    Invoke-WebRequest -Uri $DownloadUrl -OutFile $newExe -UseBasicParsing",
		"  }",
		"  $item = Get-Item -LiteralPath $newExe",
		"  if ($item.Length -lt 1MB) { throw \"download too small: $($item.Length)\" }",
		"  $fs = [System.IO.File]::OpenRead($newExe)",
		"  try { $b0 = $fs.ReadByte(); $b1 = $fs.ReadByte() } finally { $fs.Close() }",
		"  if ($b0 -ne 0x4D -or $b1 -ne 0x5A) { throw 'download is not a Windows exe (no MZ header)' }",
		"  Log \"download ok: $($item.Length) bytes\"",
		"  if (Test-Path -LiteralPath $backup) { Remove-Item -LiteralPath $backup -Force }",
		"  Move-WithRetry $ExePath $backup",
		"  try {",
		"    Move-WithRetry $newExe $ExePath",
		"  } catch {",
		"    Move-WithRetry $backup $ExePath",
		"    throw",
		"  }",
		"  Log 'replaced, launching new version'",
		"  Start-Process -FilePath $ExePath -WorkingDirectory $dir",
		"  Remove-Item -LiteralPath $backup -Force -ErrorAction SilentlyContinue",
		"  Log 'update success'",
		"} catch {",
		"  Log \"update failed: $($_.Exception.Message)\"",
		"  # Restore backup if the original exe is missing, then launch old version.",
		"  if (-not (Test-Path -LiteralPath $ExePath) -and (Test-Path -LiteralPath $backup)) {",
		"    try { Move-WithRetry $backup $ExePath } catch { Log \"restore failed: $($_.Exception.Message)\" }",
		"  }",
		"  if (Test-Path -LiteralPath $ExePath) {",
		"    Start-Process -FilePath $ExePath -WorkingDirectory $dir",
		"  }",
		"} finally {",
		"  Remove-Item -LiteralPath $PSCommandPath -Force -ErrorAction SilentlyContinue",
		"}",
	]
	return "\r\n".join(lines) + "\r\n"
