extends SceneTree
## 美術第12批續截圖：xvfb-run godot --path . --script tests/screenshot_batch12_ranged.gd
## 技能圖示：遠攻三職業21招（累計42/63），整裝技能表／技能格＋戰鬥行動選單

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
			check(scene.SKILL_ICON_PATHS.size() == 42, "技能圖示累計42張")
			for impl_id in scene.SKILL_ICON_PATHS:
				check(scene._skill_icon_texture(impl_id) != null, impl_id + " 圖示載入")
			check(scene._skill_icon_texture("minor_heal") == null, "未做圖示的技能回 null（維持純文字）")
			scene._start_new_game()
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._toggle_candidate(scene.candidates[1]["name"])
			scene._confirm_recruit()
			# 整裝：裝滿弓手5招，看技能格圖示＋技能表遠攻三列
			scene.party[0]["level"] = 16
			scene.party[0]["skills"] = ["弓手_1", "弓手_2", "弓手_3", "弓手_4", "弓手_5"]
			scene.loadout_idx = 0
			scene.loadout_tab = "skills"
			scene._show_loadout()
		2:
			_save("skill-icons-ranged-loadout-v1.png")
			scene._start_battle("tutorial")
			scene.units[0]["skills"] = ["aim", "lob", "pin_arrow", "double_arrow", "blast_arrow", "pierce_arrow", "rain_arrow"]
			scene.units[0]["mp"] = scene.units[0]["max_mp"]
			scene._select(scene.units[0])
		3:
			_save("skill-icons-battle-archer-v1.png")
			scene.units[0]["skills"] = ["fire_spark", "ice_cone", "lightning_chain", "earth_wall", "flame_cross", "blizzard", "meteor"]
			scene._rebuild_menu()
		4:
			_save("skill-icons-battle-elemental-v1.png")
			scene.units[0]["skills"] = ["sprint", "mark", "retreat_shot", "trap", "forest_hide", "suppression_shot", "hunting_ground"]
			scene._rebuild_menu()
		5:
			_save("skill-icons-battle-ranger-v1.png")
			print("BATCH12 RANGED SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
