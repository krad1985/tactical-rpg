extends SceneTree
## 戰鬥演出橫幅截圖驗證：xvfb-run godot --path . --script tests/screenshot_presentation.gd
## 產出 presentation-banner.png，確認招式／傷害文字不與人物重疊。

var frames := 0
var scene: Node

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 10:
		scene._start_new_game()
		scene._toggle_candidate(scene.candidates[0]["name"])
		scene._toggle_candidate(scene.candidates[1]["name"])
		scene._confirm_recruit()
		scene._start_battle("tutorial")
		scene.state = "presentation"
		scene.pres = {
			"attacker": scene.units[0],
			"target": scene.units[6],
			"amount": 128,
			"heal": false,
			"skill": "thrust",
			"label": "突刺",
			"t": 1.2,
			"cast_target": scene.units[6],
		}
		scene._set_battle_ui_visible(false)
		scene.queue_redraw()
	if frames == 20:
		_save("presentation-banner.png")
		print("PRESENTATION SCREENSHOT SAVED")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
