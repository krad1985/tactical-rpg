extends SceneTree
## 整裝邊框分級截圖：xvfb-run godot --path . --script tests/screenshot_loadout_skin.gd
## 小按鈕／格子素色細邊、字級依字數分級；整裝技能表／道具表＋戰鬥選單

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
			check(scene._cell_font_size("突刺", 14) == 14, "2字正常字級")
			check(scene._cell_font_size("破甲斬", 14) == 14, "3字正常字級")
			check(scene._cell_font_size("初階治療", 14) == 12, "4字縮一級")
			check(scene._cell_font_size("五個字的技能", 14) == 10, "5字再縮一級")
			check(scene._cell_font_size("【被】攻擊強化", 15) == 13, "被動前綴不計字數")
			check(scene._cell_font_size("五個字的道具", 13) == 10, "字級下限10")
			scene._start_new_game()
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._toggle_candidate(scene.candidates[1]["name"])
			scene._confirm_recruit()
			scene.party[0]["level"] = 16
			scene.party[0]["skills"] = ["劍士_1", "劍士_2", "劍士_3", "劍士_4", "劍士_5"]
			scene.loadout_idx = 0
			scene.loadout_tab = "skills"
			scene._show_loadout()
		2:
			_save("loadout-skin-skills-v1.png")
			scene.seen_items = []
			for e in Data.ITEMS:
				scene.seen_items.append(e[0])
			scene.loadout_tab = "items"
			scene._show_loadout()
		3:
			_save("loadout-skin-items-v1.png")
			scene._start_battle("tutorial")
			scene.units[0]["skills"] = ["thrust", "sidestep", "armor_break", "swallow_return", "gale_combo", "sword_wave", "musou_blade"]
			scene.units[0]["mp"] = scene.units[0]["max_mp"]
			scene._select(scene.units[0])
		4:
			_save("loadout-skin-battle-menu-v1.png")
			print("LOADOUT SKIN SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
