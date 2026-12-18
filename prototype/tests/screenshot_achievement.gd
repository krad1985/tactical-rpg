extends SceneTree
## 成就道具流程檢查：xvfb-run godot --path . --script tests/screenshot_achievement.gd

var frames := 0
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
	if frames == 10:
		scene._start_new_game()
		scene._toggle_candidate(scene.candidates[0]["name"])
		scene._toggle_candidate(scene.candidates[1]["name"])
		scene._confirm_recruit()
		scene.schedule = Flow.make_schedule(scene.rng)
		scene._show_town()
		# 模擬已取得全部成就道具（不寫入 meta 存檔）
		scene.achievements_owned = Data.ACHIEVEMENT_ITEMS.duplicate()
		scene.loadout_tab = "items"
		scene.loadout_idx = 0
		scene._show_loadout()
		check(scene.slot_rects.size() == 10, "整裝初始10格")
		# 裝空間徽章：先卸一件空出格子再裝，道具格+3
		scene._handle_icon_click({"type": "item", "id": "space_badge", "label": "空間徽章"})
		check(not scene.loadout_picked.is_empty(), "點選空間徽章待放入")
		var item_slot: Dictionary = {}
		for s in scene.slot_rects:
			if s["kind"] == "item":
				item_slot = s
				break
		scene._handle_icon_click({"type": "slot", "slot_kind": "item", "slot_idx": item_slot["idx"]})
		check("space_badge" in scene.party[0]["items"], "空間徽章裝上（替換武器格）")
		check(scene.slot_rects.size() == 13, "空間徽章整裝變13格")
		# 每人最多1件：再裝萬寶囊應被擋
		scene._handle_icon_click({"type": "item", "id": "wanbao", "label": "萬寶囊"})
		check(scene.loadout_msg.contains("每人最多"), "第二件成就道具被擋下")
		# 卸下徽章回到10格
		for s in scene.slot_rects:
			if s["kind"] == "item" and int(s["idx"]) < scene.party[0]["items"].size() and scene.party[0]["items"][int(s["idx"])] == "space_badge":
				scene._handle_icon_click({"type": "slot", "slot_kind": "item", "slot_idx": s["idx"]})
				break
		check("space_badge" not in scene.party[0]["items"] and scene.slot_rects.size() == 10, "卸下空間徽章回10格")
		# 獵手羅盤：裝備當次停留行動+1、只生效一次
		var actions_before: int = scene.actions_left
		scene._handle_icon_click({"type": "item", "id": "hunter_compass", "label": "獵手羅盤"})
		var free_slot: Dictionary = {}
		for s in scene.slot_rects:
			if s["kind"] == "item" and int(s["idx"]) >= scene.party[0]["items"].size():
				free_slot = s
				break
		scene._handle_icon_click({"type": "slot", "slot_kind": "item", "slot_idx": free_slot["idx"]})
		check("hunter_compass" in scene.party[0]["items"] and scene.actions_left == actions_before + 1, "獵手羅盤裝備行動+1")
		scene._show_loadout()
	if frames == 25:
		_save("achievement-loadout-v1.png")
		# 奪冠後城鎮出現新周回；開新周回保留成就、清空其餘
		scene.round_idx = 5
		scene._show_town()
	if frames == 40:
		_save("achievement-champion-town-v1.png")
		scene._start_new_game(scene.ng_cycle + 1)
		check(scene.ng_cycle == 1, "新周回計數+1")
		check(scene.achievements_owned.size() == 8, "新周回保留成就道具")
		check(scene.party.size() == 4 and scene.party[0]["level"] == 1 and scene.round_idx == 0, "新周回等級/招募/進度清空")
		check(scene.inventory.size() == 5, "新周回一般道具清空回起始")
		# 存檔分層：state 含成就與追蹤，讀回不遺失
		scene.run_tracking["outside_actions"] = 7
		var state: Dictionary = scene._state_dict()
		check(state["achievements_owned"].size() == 8 and int(state["run_tracking"]["outside_actions"]) == 7 and int(state["ng_cycle"]) == 1, "存檔含成就/追蹤/周回欄位")
		scene.achievements_owned = []
		scene._apply_state(state)
		check(scene.achievements_owned.size() == 8 and int(scene.run_tracking["outside_actions"]) == 7, "讀檔還原成就與追蹤")
		print("ACHIEVEMENT DONE failures=", failures)
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
