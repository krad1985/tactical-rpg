extends SceneTree
## 美術第12批續截圖：xvfb-run godot --path . --script tests/screenshot_batch12_support.gd
## 技能圖示：輔助三職業21招（累計63/63，完成），整裝技能表／技能格＋戰鬥行動選單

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
			check(scene.SKILL_ICON_PATHS.size() == 63, "技能圖示累計63張（全部完成）")
			for impl_id in scene.SKILL_ICON_PATHS:
				check(scene._skill_icon_texture(impl_id) != null, impl_id + " 圖示載入")
			scene._start_new_game()
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._toggle_candidate(scene.candidates[1]["name"])
			scene._confirm_recruit()
			# 整裝：裝滿治療師5招，看技能格圖示＋技能表輔助三列
			scene.party[0]["level"] = 16
			scene.party[0]["skills"] = ["治療師_1", "治療師_2", "治療師_3", "治療師_4", "治療師_5"]
			scene.loadout_idx = 0
			scene.loadout_tab = "skills"
			scene._show_loadout()
		2:
			_save("skill-icons-support-loadout-v1.png")
			scene._start_battle("tutorial")
			scene.units[0]["skills"] = ["minor_heal", "purify", "heal", "sanctuary", "cross_heal", "revive", "holy_field"]
			scene.units[0]["mp"] = scene.units[0]["max_mp"]
			scene._select(scene.units[0])
		3:
			_save("skill-icons-battle-healer-v1.png")
			scene.units[0]["skills"] = ["inspire", "swift_blessing", "aegis_blessing", "chain_blessing", "mana_song", "re_action", "hero_epic"]
			scene._rebuild_menu()
		4:
			_save("skill-icons-battle-blessing-v1.png")
			scene.units[0]["skills"] = ["weaken", "slow_curse", "poison_fog", "silence", "confusion", "decay_field", "fate_reversal"]
			scene._rebuild_menu()
		5:
			_save("skill-icons-battle-curse-v1.png")
			print("BATCH12 SUPPORT SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
