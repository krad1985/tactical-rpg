extends SceneTree
## 訓練勾選畫面截圖：xvfb-run godot --path . --script tests/screenshot_stage4.gd

var frames := 0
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
	if frames == 10:
		scene._start_new_game()
		scene._toggle_candidate(scene.candidates[0]["name"])
		scene._toggle_candidate(scene.candidates[1]["name"])
		scene._confirm_recruit()
		scene._start_battle("tutorial")
		scene._on_direct_victory()
		scene._show_schedule()
		scene._show_town()
		# 顯示訓練預覽開七階與追趕加成
		scene.round_idx = 3
		scene.party[0]["exp"] = 34000
		scene.party[0]["level"] = Data.level_from_exp(34000)
		scene.party[1]["exp"] = 9000
		scene.party[1]["level"] = Data.level_from_exp(9000)
		scene._show_training()
		check(scene.train_selected.size() == 3, "訓練預選3人")
	if frames == 25:
		_save("stage5-training-preview.png")
		scene._show_town()
	if frames == 40:
		_save("stage5-town-advice.png")
		print("STAGE4 DONE failures=", failures)
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
