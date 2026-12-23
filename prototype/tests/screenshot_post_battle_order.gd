extends SceneTree
## 戰後順序驗證：勝利先選掉落、領完才播戰後對話（教學／主戰統一，外出無對話直回城鎮）；
## 敗北不領掉落不播對話。順帶截弓箭演出（單支箭）。
## xvfb-run godot --path . --script tests/screenshot_post_battle_order.gd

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

func _finish_dialogue() -> void:
	var guard := 0
	while scene.screen in ["dialogue", "party_name"] and guard < 30:
		if scene.screen == "party_name":
			scene.party_name_input.text = ""
			scene._confirm_party_name()
		else:
			scene._skip_dialogue_scene()
		guard += 1

func _kill(team: String) -> void:
	for u in scene.units:
		if u["team"] == team:
			u["hp"] = 0
	scene._check_end()

func _press_end() -> void:
	(scene.end_nodes[0] as Button).pressed.emit()

func _pick_drops() -> void:
	for i in range(mini(3, scene.drop_choices.size())):
		scene._toggle_drop(scene.drop_choices[i])
	scene._confirm_drops()

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 10:
		scene._start_new_game(0)
		_finish_dialogue()
		scene._toggle_candidate(scene.candidates[0]["name"])
		scene._toggle_candidate(scene.candidates[1]["name"])
		scene._confirm_recruit()
		_finish_dialogue()
		check(scene.screen == "battle_intro", "招募後進教學戰介紹")
		scene._start_battle("tutorial")
		# 弓箭演出截圖：米菈（弓手）定身箭，箭矢飛行完成時點
		var archer: Dictionary = {}
		for u in scene.units:
			if u["team"] == "ally" and u["job"] == "弓手":
				archer = u
		scene.state = "presentation"
		scene.pres = {"attacker": archer, "target": scene.units[6], "amount": 96,
			"heal": false, "skill": "pin_arrow", "label": "定身箭", "t": 1.0,
			"cast_target": scene.units[6]}
		scene._set_battle_ui_visible(false)
		scene.queue_redraw()
	if frames == 20:
		_save("presentation-arrow-single-v1.png")
		# 教學戰勝利：先掉落、後對話
		scene.state = "select"
		scene._set_battle_ui_visible(true)
		_kill("enemy")
		check(scene.pending_post_dialogue == ["14_after"], "教學戰勝利 pending 戰後對話")
		check(not bool(scene.story_seen.get("14_after", false)), "選掉落前對話未標已看")
		_press_end()
		check(scene.screen == "drops", "教學戰勝利先進掉落選擇")
		check(scene.drop_choices.size() == 6 and scene.drop_picks == 3, "教學戰掉落6選3")
	if frames == 30:
		_save("post-battle-drops-first-v1.png")
		_pick_drops()
		check(scene.screen == "dialogue" and scene.dialogue_current_id == "14_after", "領完掉落才播教學戰後對話")
		check(scene.pending_post_dialogue.is_empty(), "pending 已清空不重播")
		_finish_dialogue()
		check(scene.screen == "schedule", "對話後進賽程公告")
		check(bool(scene.story_seen.get("14_after", false)) and bool(scene.story_seen.get("14_schedule", false)), "14_after/14_schedule 已標已看")
		# 主戰勝利：同樣先掉落、後對話、再回城鎮
		scene.deployed = []
		for m in scene.party:
			scene.deployed.append(m["name"])
		scene._start_battle("main")
		_kill("enemy")
		check(not scene.pending_post_dialogue.is_empty(), "主戰勝利 pending 戰後對話")
		_press_end()
		check(scene.screen == "drops", "主戰勝利先進掉落選擇")
		_pick_drops()
		check(scene.screen == "dialogue", "主戰領完掉落才播對話")
		_finish_dialogue()
		check(scene.screen == "town", "主戰對話後回城鎮")
		check(scene.round_idx == 1, "主戰勝利輪次推進")
		# 外出勝利：無對話，領完直回城鎮
		scene._start_battle("outside_plains")
		_kill("enemy")
		check(scene.pending_post_dialogue.is_empty(), "外出無戰後對話")
		_press_end()
		check(scene.screen == "drops", "外出勝利進掉落選擇")
		_pick_drops()
		check(scene.screen == "town", "外出領完掉落直回城鎮")
		# 教學戰敗北：不領掉落、不播對話、可重打
		var inv_before: int = scene.inventory.size()
		scene._start_battle("tutorial")
		_kill("ally")
		check(scene.pending_post_dialogue.is_empty(), "敗北無 pending 對話")
		check((scene.end_nodes[0] as Button).text == "重打教學戰", "敗北按鈕重打教學戰")
		_press_end()
		check(scene.screen == "battle" and scene.battle_kind == "tutorial", "敗北重打進教學戰")
		check(scene.inventory.size() == inv_before, "敗北未領掉落")
		print("POST BATTLE ORDER DONE failures=", failures)
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir.path_join(name))
	print("saved ", name)
