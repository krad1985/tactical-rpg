extends SceneTree
## 掉落多選畫面截圖與流程檢查：xvfb-run godot --path . --script tests/screenshot_stage6.gd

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
		check(scene.drop_kind == "tutorial", "教學戰結算擷取掉落來源")
		scene._show_drops()
		check(scene.drop_choices.size() == 5 and scene.drop_picks == 3, "教學戰掉落5選3")
		scene._toggle_drop(scene.drop_choices[0])
		scene._toggle_drop(scene.drop_choices[1])
		scene._toggle_drop(scene.drop_choices[2])
		check(scene.drop_selected.size() == 3, "多選勾選3件")
	if frames == 25:
		_save("stage6-drops-main.png")
		var before := 0
		for k in scene.inventory.keys():
			before += int(scene.inventory[k])
		scene._confirm_drops()
		var after := 0
		for k in scene.inventory.keys():
			after += int(scene.inventory[k])
		check(after == before + 3, "確認帶走3件入庫")
		check(scene.screen == "schedule", "教學戰領完掉落進賽程公告")
		scene._show_town()
		scene.drop_kind = "outside_plains"
		scene.drop_round = scene.round_idx
		scene._show_drops()
		check(scene.drop_choices.size() == 5 and scene.drop_picks == 3, "外出掉落5選3")
		scene._toggle_drop(scene.drop_choices[0])
		scene._toggle_drop(scene.drop_choices[1])
		scene._toggle_drop(scene.drop_choices[2])
		scene._toggle_drop(scene.drop_choices[3])
		check(scene.drop_selected.size() == 3, "多選上限3件")
	if frames == 40:
		_save("stage6-drops-outside.png")
		scene._confirm_drops()
		check(scene.screen == "town", "外出領完掉落回城鎮")
		print("STAGE6 DONE failures=", failures)
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
