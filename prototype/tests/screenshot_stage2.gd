extends SceneTree
## 小階段二截圖驗證：xvfb-run godot --path . --script tests/screenshot_stage2.gd
## 產出 stage2-battle6.png / stage2-town.png / stage2-loadout.png / stage2-temple.png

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
	if frames == 25:
		_save("stage2-battle6.png")
		var allies := 0
		for u in scene.units:
			if u["team"] == "ally":
				allies += 1
			else:
				u["hp"] = 0
		print("STAGE2 allies=", allies, " party=", scene.party.size())
		scene._check_end()
		scene._show_schedule()
		scene._show_town()
	if frames == 40:
		_save("stage2-town.png")
		scene._show_loadout()
	if frames == 55:
		_save("stage2-loadout.png")
		scene._show_temple()
	if frames == 70:
		_save("stage2-temple.png")
		print("STAGE2 SCREENSHOTS SAVED actions=", scene.actions_left)
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
