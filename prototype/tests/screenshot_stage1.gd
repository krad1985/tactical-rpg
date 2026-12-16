extends SceneTree
## 小階段一截圖驗證：xvfb-run godot --path . --script tests/screenshot_stage1.gd
## 產出 stage1-recruit.png / stage1-schedule.png / stage1-town.png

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
	if frames == 20:
		_save("stage1-recruit.png")
		scene._toggle_candidate(scene.candidates[1]["name"])
		scene._confirm_recruit()
		scene._start_battle()
		# 強制勝利進賽程公告
		for u in scene.units:
			if u["team"] == "enemy":
				u["hp"] = 0
		scene._check_end()
	if frames == 30:
		scene._show_schedule()
	if frames == 40:
		_save("stage1-schedule.png")
		scene._show_town()
	if frames == 50:
		_save("stage1-town.png")
		print("STAGE1 SCREENSHOTS SAVED party=", scene.party.size(), " schedule=", scene.schedule.size())
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
