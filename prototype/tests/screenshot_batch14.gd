extends SceneTree
## 美術第14批截圖：xvfb-run godot --path . --script tests/screenshot_batch14.gd
## 被動圖示18＋成就道具圖示8：整裝技能表（被動列）／道具表（成就區）＋戰鬥道具條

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
			check(scene.PASSIVE_ICON_PATHS.size() == 18, "被動圖示18張")
			for pv in Data.PASSIVES:
				check(scene._passive_icon_texture(pv["id"]) != null, pv["id"] + " 圖示載入")
			check(scene.ITEM_ICON_PATHS.size() == 68, "道具圖示累計68張（一般60＋成就8）")
			for aid in Data.ACHIEVEMENT_ITEMS:
				check(scene._item_icon_texture(aid) != null, aid + " 成就圖示載入")
			scene._start_new_game()
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._toggle_candidate(scene.candidates[1]["name"])
			scene._confirm_recruit()
			scene.seen_items = []
			for e in Data.ITEMS:
				scene.seen_items.append(e[0])
				scene.inventory[e[0]] = 1
			scene.achievements_owned = Data.ACHIEVEMENT_ITEMS.duplicate()
			scene.party[0]["level"] = 13
			scene.party[0]["skills"] = ["passive_atk", "passive_forest_walk"] + scene.party[0]["skills"].slice(0, 2)
			scene.party[0]["items"] = ["mithril_sword", "knight_armor", "undefeated_banner"]
			scene.loadout_idx = 0
			scene.loadout_tab = "skills"
			scene._show_loadout()
		2:
			_save("passive-icons-loadout-v2.png")
			scene.loadout_tab = "items"
			scene._show_loadout()
		3:
			_save("achievement-icons-loadout-v2.png")
			scene._start_battle("tutorial")
			scene.units[0]["items"] = ["mithril_sword", "knight_armor", "undefeated_banner", "strongest_firepower"]
			scene._select(scene.units[0])
		4:
			_save("achievement-icons-battle-v2.png")
			print("BATCH14 SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
