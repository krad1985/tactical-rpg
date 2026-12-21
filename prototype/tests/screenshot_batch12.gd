extends SceneTree
## 美術第12批截圖：xvfb-run godot --path . --script tests/screenshot_batch12.gd
## 技能圖示：近戰三職業21招，整裝技能表／技能格＋戰鬥行動選單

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
			check(scene.SKILL_ICON_PATHS.size() == 21, "近戰技能圖示共21張")
			for impl_id in scene.SKILL_ICON_PATHS:
				check(scene._skill_icon_texture(impl_id) != null, impl_id + " 圖示載入")
			check(scene._skill_icon_texture("aim") == null, "未做圖示的技能回 null（維持純文字）")
			scene._start_new_game()
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._toggle_candidate(scene.candidates[1]["name"])
			scene._confirm_recruit()
			# 整裝：洛恩裝滿劍士5招，看技能格圖示＋技能表近戰三列
			scene.party[0]["level"] = 16
			scene.party[0]["skills"] = ["劍士_1", "劍士_2", "劍士_3", "劍士_4", "劍士_5"]
			scene.loadout_idx = 0
			scene.loadout_tab = "skills"
			scene._show_loadout()
		2:
			_save("skill-icons-loadout-v1.png")
			scene._start_battle("tutorial")
			scene.units[0]["skills"] = ["shield_bash", "stance", "taunt", "cover", "iron_push", "immovable", "city_wall"]
			scene.units[0]["mp"] = scene.units[0]["max_mp"]
			scene._select(scene.units[0])
		3:
			_save("skill-icons-battle-heavy-v1.png")
			scene.units[0]["skills"] = ["roar", "reckless_strike", "leap_strike", "whirlwind", "blood_rage", "grapple_throw", "asura_field"]
			scene._rebuild_menu()
		4:
			_save("skill-icons-battle-berserker-v1.png")
			scene.units[0]["skills"] = ["thrust", "sidestep", "armor_break", "swallow_return", "gale_combo", "sword_wave", "musou_blade"]
			scene._rebuild_menu()
		5:
			_save("skill-icons-battle-swordsman-v1.png")
			print("BATCH12 SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
