extends SceneTree
## UI大批修改截圖與流程檢查：xvfb-run godot --path . --script tests/screenshot_stage7.gd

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
		scene._show_town()
		# 整裝：點選技能再點格子
		scene.loadout_tab = "skills"
		scene._show_loadout()
		check(scene.slot_rects.size() == 10, "整裝一橫條10格")
		scene._handle_icon_click({"type": "skill", "id": "劍士_2", "label": "側步"})
		check("劍士_2" in scene.party[0]["skills"], "點選技能直接裝上（無序集合）")
		scene._handle_icon_click({"type": "skill", "id": "劍士_2", "label": "側步"})
		check("劍士_2" not in scene.party[0]["skills"], "再點技能直接卸下")
		scene._handle_icon_click({"type": "passive", "id": "passive_atk", "label": "攻擊強化"})
		check("passive_atk" in scene.party[0]["skills"], "點選被動直接裝上")
		# 拖曳道具進格子（模擬放開位置在道具格上）
		scene.loadout_tab = "items"
		scene.inventory["steel_sword"] = 1
		if "steel_sword" not in scene.seen_items:
			scene.seen_items.append("steel_sword")
		scene._show_loadout()
		var item_slot: Dictionary = {}
		for s in scene.slot_rects:
			if s["kind"] == "item":
				item_slot = s
				break
		scene._handle_drop({"type": "item", "id": "steel_sword", "label": "鋼劍"}, Rect2(item_slot["rect"]).get_center())
		check("steel_sword" in scene.party[0]["items"] and "iron_sword" not in scene.party[0]["items"], "拖曳替換武器")
		# 不合法：技能拖進道具格彈回
		scene._handle_drop({"type": "skill", "id": "劍士_1", "label": "突刺"}, Rect2(item_slot["rect"]).get_center())
		check(scene.loadout_msg.contains("放錯格子"), "不合法拖曳提示原因")
		# 點格子卸下
		scene._handle_icon_click({"type": "slot", "slot_kind": "item", "slot_idx": 0})
		check("steel_sword" not in scene.party[0]["items"], "點格子卸下道具")
		scene._show_loadout()
	if frames == 25:
		_save("stage7-loadout-items.png")
		scene.loadout_tab = "skills"
		scene._show_loadout()
	if frames == 40:
		_save("stage7-loadout-skills.png")
		# 轉職獨立畫面
		scene._show_class_change()
		scene.pending_job = "狂戰"
		scene._show_class_change()
	if frames == 55:
		_save("stage7-class-change.png")
		scene.pending_job = ""
		scene._show_training()
	if frames == 70:
		_save("stage7-training.png")
		scene._show_outside_select()
	if frames == 85:
		_save("stage7-outside.png")
		# 掉落選取
		scene.drop_kind = "outside_plains"
		scene.drop_round = 0
		scene._show_drops()
		scene._toggle_drop(scene.drop_choices[0])
		scene._toggle_drop(scene.drop_choices[2])
	if frames == 100:
		_save("stage7-drops.png")
		scene._start_battle("tutorial")
		for u in scene.units:
			if u["team"] == "ally" and u["name"] == "米菈":
				scene._select(u)
				break
		check(scene.battle_item_nodes.size() > 1, "戰鬥右側道具格顯示")
	if frames == 115:
		_save("stage7-battle-items.png")
		check(scene.drop_selected.size() == 2, "掉落卡片選取2件")
		# 說明按鈕：預設收合，點擊展開
		for n in scene.get_children():
			if n is Button and n.text == "說明":
				n.pressed.emit()
				break
	if frames == 130:
		_save("stage7-battle-help.png")
		var help_open := false
		for n in scene.get_children():
			if n is Button and n.text == "收合":
				help_open = true
				n.pressed.emit()
		check(help_open, "說明按鈕點擊展開、再點擊收合")
		print("STAGE7 DONE failures=", failures)
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
