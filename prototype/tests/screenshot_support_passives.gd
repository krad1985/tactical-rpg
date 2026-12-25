extends SceneTree
## 輔助被動替換截圖：輔助角色整裝被動區（祝福擴散/詛咒汲取/治療餘韻新圖示）
## xvfb-run godot --path . --script tests/screenshot_support_passives.gd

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
			scene._start_new_game()
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._toggle_candidate(scene.candidates[1]["name"])
			scene._confirm_recruit()
			for i in range(scene.party.size()):
				if String(Data.JOBS[scene.party[i]["job"]]["branch"]) == "輔助":
					scene.loadout_idx = i
					break
			scene.party[scene.loadout_idx]["level"] = 16
			scene.party[scene.loadout_idx]["skills"] = ["passive_rock", "passive_regen", "passive_burn_resist"]
			scene.loadout_tab = "skills"
			scene._show_loadout()
			check(Data.passive_by_id("passive_rock")["name"] == "祝福擴散", "祝福擴散名稱")
			check(scene._passive_icon_texture("passive_rock") != null, "祝福擴散圖示載入")
			check(scene._passive_icon_texture("passive_regen") != null, "詛咒汲取圖示載入")
			check(scene._passive_icon_texture("passive_burn_resist") != null, "治療餘韻圖示載入")
		2:
			_save("support-passives-v1.png")
			print("SUPPORT PASSIVES SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
