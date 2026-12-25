extends SceneTree
## 被動四區塊截圖：通用3欄＋近戰/遠攻/輔助各2欄，區塊內解鎖低在左上
## xvfb-run godot --path . --script tests/screenshot_passive_groups.gd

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
			# 選近戰角色看被動區：通用亮、近戰亮、遠攻/輔助灰
			for i in range(scene.party.size()):
				if String(Data.JOBS[scene.party[i]["job"]]["branch"]) == "近戰":
					scene.loadout_idx = i
					break
			scene.party[scene.loadout_idx]["level"] = 16
			scene.party[scene.loadout_idx]["skills"] = ["passive_hp", "passive_counter"]
			scene.loadout_tab = "skills"
			scene._show_loadout()
			var groups := Data.passive_table_groups()
			check(groups.size() == 4 and String(groups[0]["branch"]) == "通用" and groups[0]["ids"].size() == 6, "通用區塊6種")
			check(scene._passive_tip(Data.passive_by_id("passive_hp")).contains("全職業可裝"), "通用被動說明全職業可裝")
			check(scene._passive_tip(Data.passive_by_id("passive_heal_up")).contains("限輔助職業"), "專用被動說明限輔助職業")
		2:
			_save("passive-groups-v1.png")
			print("PASSIVE GROUPS SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
