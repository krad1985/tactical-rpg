extends SceneTree
## 美術第13批截圖：xvfb-run godot --path . --script tests/screenshot_batch13_special.gd
## 道具圖示奇幻特殊品20件（累計50/60）：整裝道具表／道具格＋戰鬥道具條＋掉落卡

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
			check(scene.ITEM_ICON_PATHS.size() == 50, "道具圖示累計50張")
			for item_id in scene.ITEM_ICON_PATHS:
				check(scene._item_icon_texture(item_id) != null, item_id + " 圖示載入")
			check(scene._item_icon_texture("trap_tool") == null, "未做圖示的工具回null")
			scene._start_new_game()
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._toggle_candidate(scene.candidates[1]["name"])
			scene._confirm_recruit()
			scene.seen_items = []
			for e in Data.ITEMS:
				scene.seen_items.append(e[0])
				scene.inventory[e[0]] = 1
			scene.party[0]["items"] = ["mithril_sword", "knight_armor", "wind_boots", "phoenix_feather", "hourglass"]
			scene.loadout_idx = 0
			scene.loadout_tab = "items"
			scene._show_loadout()
		2:
			_save("item-icons-special-loadout-v1.png")
			scene._start_battle("tutorial")
			scene.units[0]["items"] = ["mithril_sword", "knight_armor", "wind_boots", "phoenix_feather"]
			scene._select(scene.units[0])
		3:
			_save("item-icons-special-battle-v1.png")
			scene.drop_choices = ["magic_spring", "mana_stone", "phoenix_feather", "wind_wings", "vampire_fang", "scope"]
			scene.drop_selected = ["phoenix_feather"]
			scene.drop_picks = 3
			scene.screen = "drops"
			scene._set_battle_ui_visible(false)
			scene._render_drops()
			scene.queue_redraw()
		4:
			_save("item-icons-special-drops-v1.png")
			print("BATCH13_SPECIAL SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
