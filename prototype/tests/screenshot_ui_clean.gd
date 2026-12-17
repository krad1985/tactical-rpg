extends SceneTree
## Friday介面精簡逐畫面截圖：xvfb-run godot --path . --script tests/screenshot_ui_clean.gd
var frames := 0
var scene: Node
var step := 0
func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
func _process(_delta: float) -> bool:
	frames += 1
	if frames % 12 != 0:
		return false
	step += 1
	if step == 1:
		_save("ui-clean-01-title.png")
		scene._start_new_game()
	elif step == 2:
		_save("ui-clean-02-recruit.png")
		scene._toggle_candidate(scene.candidates[0]["name"])
		scene._toggle_candidate(scene.candidates[1]["name"])
		scene._confirm_recruit()
	elif step == 3:
		_save("ui-clean-03-battle-intro.png")
		scene._show_schedule()
	elif step == 4:
		_save("ui-clean-04-schedule.png")
		scene._show_town()
	elif step == 5:
		_save("ui-clean-05-town.png")
		scene.loadout_tab = "skills"
		scene._show_loadout()
	elif step == 6:
		_save("ui-clean-06-loadout-skills.png")
		scene.loadout_tab = "items"
		scene._show_loadout()
	elif step == 7:
		_save("ui-clean-07-loadout-items.png")
		scene._show_class_change()
	elif step == 8:
		_save("ui-clean-08-class-change.png")
		scene._show_temple()
	elif step == 9:
		_save("ui-clean-09-temple.png")
		scene._show_training()
	elif step == 10:
		_save("ui-clean-10-training.png")
		scene._show_outside_select()
	elif step == 11:
		_save("ui-clean-11-outside.png")
		scene._show_side()
	elif step == 12:
		_save("ui-clean-12-side.png")
		scene._show_town_recruit()
	elif step == 13:
		_save("ui-clean-13-town-recruit.png")
		scene._show_deploy()
	elif step == 14:
		_save("ui-clean-14-deploy.png")
		scene._show_save_load(true)
	elif step == 15:
		_save("ui-clean-15-save-load.png")
		scene.drop_kind = "outside_plains"
		scene.drop_round = 0
		scene._show_drops()
		for i in range(mini(3, scene.drop_choices.size())):
			scene._toggle_drop(scene.drop_choices[i])
	elif step == 16:
		_save("ui-clean-16-drops.png")
		scene._start_battle("tutorial")
		for u in scene.units:
			if u["team"] == "ally" and u["name"] == "洛恩":
				scene._select(u)
				break
	elif step == 17:
		_save("ui-clean-17-battle.png")
		for n in scene.get_children():
			if n is Button and n.text == "說明":
				n.pressed.emit()
				break
	elif step == 18:
		_save("ui-clean-18-battle-help.png")
		print("UI CLEAN DONE")
		return true
	return false
func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_texture().get_image().save_png(dir + "/" + name)
	print("saved ", name)
