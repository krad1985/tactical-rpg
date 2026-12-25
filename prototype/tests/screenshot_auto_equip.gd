extends SceneTree
## 一鍵裝備截圖：整裝道具表按「一鍵裝備」後，選取角色數值最高組合
var frames := 0
var step := 0
var scene: Node
var failures := 0
func check(cond: bool, label: String) -> void:
	if cond: print("PASS: ", label)
	else:
		failures += 1
		printerr("FAIL: ", label)
func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0: return false
	step += 1
	match step:
		1:
			scene._start_new_game()
			scene.candidates = [Flow.RECRUIT_POOL[6], Flow.RECRUIT_POOL[5], Flow.RECRUIT_POOL[0]]
			scene.chosen = []
			scene._toggle_candidate("葛倫")
			scene._toggle_candidate("琳恩")
			scene._confirm_recruit()
			for k in range(4):
				scene._toggle_supply(scene.supply_choices[k])
			scene._confirm_supply()
			# 給庫存幾件高數值與機制型道具，驗證一鍵只堆數值
			for iid in ["mithril_sword", "knight_armor", "calm_heart", "lucky_coin", "magic_spring", "trap_tool"]:
				scene.inventory[iid] = int(scene.inventory.get(iid, 0)) + 1
				if iid not in scene.seen_items:
					scene.seen_items.append(iid)
			scene.loadout_idx = 0
			scene.loadout_tab = "items"
			scene._show_loadout()
		2:
			_save("auto-equip-no-fill-before-v1.png")
			var pressed := false
			for n in scene.screen_nodes:
				if n is Button and n.text == "一鍵裝備":
					n.pressed.emit()
					pressed = true
			check(pressed, "整裝畫面有一鍵裝備按鈕")
			var has_fill_button := false
			for n in scene.screen_nodes:
				if n is Button and n.text == "基礎飾品補滿空格":
					has_fill_button = true
			check(not has_fill_button, "整裝畫面已移除基礎飾品補滿空格按鈕")
			var items: Array = scene.party[0]["items"]
			check("magic_spring" not in items and "trap_tool" not in items, "一鍵後機制型/工具未被選入")
			check(items.size() == Data.item_slots(scene.party[0]), "一鍵後格數裝滿")
		3:
			_save("auto-equip-no-fill-after-v1.png")
			print("AUTO EQUIP SHOTS DONE failures=", failures)
			return true
	return false
func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_texture().get_image().save_png(dir + "/" + name)
