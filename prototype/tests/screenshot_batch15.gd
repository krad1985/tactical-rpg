extends SceneTree
## 美術第15批截圖：xvfb-run godot --path . --script tests/screenshot_batch15.gd
## 背景4張（公會櫃台／城鎮／酒館／洞窟）：城鎮選單／轉職／公會對話／酒館對話／洞窟對話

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
			check(scene.BG_PATHS.size() == 4, "背景4張")
			for key in scene.BG_PATHS:
				check(scene._bg_texture(key) != null, key + " 背景載入")
			scene._start_new_game()
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._toggle_candidate(scene.candidates[1]["name"])
			scene._confirm_recruit()
			scene._show_town()
			check(scene._screen_bg_key() == "town", "城鎮選單用城鎮背景")
		2:
			_save("bg-town-v1.png")
			scene._show_class_change()
			check(scene._screen_bg_key() == "guild", "轉職用公會櫃台背景")
		3:
			_save("bg-guild-class-v1.png")
			scene.dialogue_current_id = "13_register"
			scene.dialogue_line_idx = 1
			scene._render_dialogue_line()
			check(scene._screen_bg_key() == "guild", "報名對話用公會櫃台背景")
		4:
			_save("bg-guild-dialogue-v1.png")
			scene.dialogue_current_id = "29_a"
			scene.dialogue_line_idx = 1
			scene._render_dialogue_line()
			check(scene._screen_bg_key() == "tavern", "小酒館對話用酒館背景")
		5:
			_save("bg-tavern-dialogue-v1.png")
			scene.dialogue_current_id = "30_a"
			scene.dialogue_line_idx = 1
			scene._render_dialogue_line()
			check(scene._screen_bg_key() == "cave", "洞窟對話用洞窟背景")
		6:
			_save("bg-cave-dialogue-v1.png")
			scene.dialogue_current_id = "22_b"
			scene.dialogue_line_idx = 0
			scene._render_dialogue_line()
			check(scene._screen_bg_key() == "", "城鎮房間對話不用街道圖")
			scene._show_title()
			check(scene._screen_bg_key() == "", "標題維持深藍底")
			print("BATCH15 SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
