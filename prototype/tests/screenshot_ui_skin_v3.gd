extends SceneTree
const Flow = preload("res://scripts/flow.gd")
## 介面皮膚 v3 細線框無菱形截圖：xvfb-run godot --path . --script tests/screenshot_ui_skin_v3.gd
## 整裝（分頁／回城鎮）、標題、城鎮、對話

var frames := 0
var step := 0
var scene: Node
var failures := 0

func check(cond: bool, label: String) -> void:
	if cond:
		print("PASS: ", label)
	else:
		failures += 1
		printerr("FAIL: ", label)

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	match step:
		1:
			for path in [scene.UI_PANEL_PATH, scene.UI_CREST_PATH]:
				check(ResourceLoader.exists(path), path + " 載入")
				check(String(path).contains("-v3"), path + " 為 v3")
			for state in scene.UI_BUTTON_PATHS:
				check(ResourceLoader.exists(String(scene.UI_BUTTON_PATHS[state])), "按鈕 " + state + " 載入")
			scene._show_title()
		2:
			_save("ui-skin-title-v6.png")
			scene._start_new_game()
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._toggle_candidate(scene.candidates[1]["name"])
			scene._confirm_recruit()
			scene.schedule = Flow.make_schedule(scene.rng)
			scene.actions_left = 4
			scene._show_town()
		3:
			_save("ui-skin-town-v6.png")
			scene.dialogue_current_id = "13_register"
			scene.dialogue_line_idx = 1
			scene._render_dialogue_line()
		4:
			_save("ui-skin-dialogue-v6.png")
			scene.party[0]["level"] = 16
			scene.party[0]["skills"] = ["劍士_1", "劍士_2", "劍士_3", "劍士_4", "劍士_5"]
			scene.loadout_idx = 0
			scene.loadout_tab = "skills"
			scene._show_loadout()
		5:
			_save("ui-skin-loadout-v3.png")
			print("UI SKIN V3 SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
