extends SceneTree
## 道具方案A第三批截圖：xvfb-run godot --path . --script tests/screenshot_items_b3.gd
## 公會補給8選4／掉落8選4／萬寶囊9選4／整裝（招募自帶基礎飾品）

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
			# 固定候選：賽恩（狂戰）＋諾亞（元素法師），典型6人道具格29
			scene.candidates = [Flow.RECRUIT_POOL[4], Flow.RECRUIT_POOL[0], Flow.RECRUIT_POOL[1]]
			scene.chosen = []
			scene._toggle_candidate("賽恩")
			scene._toggle_candidate("諾亞")
			scene._confirm_recruit()
			check(scene.screen == "supply" and scene.supply_choices.size() == 8, "開局招募完成後進公會補給（8件候選）")
			check("focus_headband" in scene.party[4]["items"] and "power_bracer" in scene.party[5]["items"], "招募者自帶依系別基礎飾品")
			scene._toggle_supply(scene.supply_choices[0])
			scene._toggle_supply(scene.supply_choices[2])
		2:
			_save("items-b3-supply-v3.png")
			scene._toggle_supply(scene.supply_choices[3])
			scene._toggle_supply(scene.supply_choices[5])
			check(scene.supply_selected.size() == 4, "補給選滿4件")
			scene._confirm_supply()
			var equipped_total := 0
			for m in scene.party:
				equipped_total += m["items"].size()
			check(equipped_total == 22, "補給確認自動裝備，6人共裝22件（格29）")
			check(Data.collected_kinds(scene.inventory) == 16, "補給後已收集16/60種")
			# 掉落8選4：先給一件已持有，驗證右上角已持有標示
			scene.inventory["steel_sword"] = 1
			scene.seen_items.append("steel_sword")
			scene.drop_kind = "main"
			scene.drop_round = 0
			scene.pending_post_dialogue = []
			scene._show_drops()
			check(scene.drop_choices.size() == 8 and scene.drop_picks == 4, "掉落8選4候選8張")
			scene._toggle_drop(scene.drop_choices[0])
			scene._toggle_drop(scene.drop_choices[1])
		3:
			_save("items-b3-drops8-v3.png")
			# 整裝（賽恩：自帶力量護腕；補給自動裝備後狀態）
			scene.loadout_idx = 5
			scene.loadout_tab = "items"
			scene._show_loadout()
		4:
			_save("items-b3-loadout-v3.png")
			# 萬寶囊9選4
			if "wanbao" not in scene.achievements_owned:
				scene.achievements_owned.append("wanbao")
			if "wanbao" not in scene.party[2]["items"]:
				scene.party[2]["items"].append("wanbao")
			# 後期庫存示範：只剩4種未持有，候選混入已持有1件者，驗證右上角已持有標示
			var unowned_left := 0
			for e in Data.ITEMS:
				if int(e[4]) >= 1 and int(scene.inventory.get(e[0], 0)) == 0:
					unowned_left += 1
					if unowned_left > 4:
						scene.inventory[e[0]] = 1
			scene._show_drops()
			check(scene.drop_choices.size() == 9 and scene.drop_picks == 4, "萬寶囊掉落9選4候選9張")
			scene._toggle_drop(scene.drop_choices[0])
		5:
			_save("items-b3-drops9-wanbao-v3.png")
			print("ITEMS B3 SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
