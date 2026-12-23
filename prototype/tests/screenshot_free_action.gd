extends SceneTree
## 不佔行動青藍標示截圖：xvfb-run godot --path . --script tests/screenshot_free_action.gd
## 整裝（青藍格＋圖例、與被動紫／已裝備綠對照）＋戰鬥選單（青藍、用過變灰）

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
			for sid in ["roar", "sidestep", "aim", "sprint"]:
				check("不佔行動" not in Rules.skill_def(sid)["desc"], sid + " 說明無不佔行動字樣")
			check(Rules.skill_def("roar")["desc"] == "攻擊+4、防禦-3，1回合", "怒吼說明只寫效果，1回合")
			check(Rules.skill_def("stance")["desc"].ends_with("，1回合"), "守勢改1回合")
			scene._start_new_game()
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._toggle_candidate(scene.candidates[1]["name"])
			scene._confirm_recruit()
			scene.party[0]["level"] = 16
			scene.party[0]["job"] = "劍士"
			scene.party[0]["branch"] = "近戰"
			# 被動紫＋不佔行動青藍（側步）＋一般已裝備綠（突刺）同畫面對照
			scene.party[0]["skills"] = ["passive_hp", "劍士_2", "劍士_1", "狂戰_1"]
			scene.loadout_idx = 0
			scene.loadout_tab = "skills"
			scene._show_loadout()
		2:
			_save("free-action-loadout-v1.png")
			scene._start_battle("tutorial")
			scene.units[0]["skills"] = ["thrust", "sidestep", "armor_break"]
			scene.units[0]["mp"] = scene.units[0]["max_mp"]
			scene._select(scene.units[0])
		3:
			_save("free-action-battle-menu-v1.png")
			scene.units[0]["self_buff_used"] = true
			scene._rebuild_menu()
		4:
			_save("free-action-battle-menu-used-v1.png")
			print("FREE ACTION SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
