extends SceneTree
## 劇情對話流程模擬＋截圖：xvfb-run godot --path . --script tests/screenshot_dialogue.gd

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

func _press(text: String) -> bool:
	for n in scene.screen_nodes:
		if n is Button and n.text == text and not n.disabled:
			n.pressed.emit()
			return true
	for n in scene.end_nodes:
		if n is Button and n.text == text and not n.disabled:
			n.pressed.emit()
			return true
	return false

func _skip_dialogue() -> void:
	var guard := 0
	while scene.screen == "dialogue" and guard < 20:
		scene._skip_dialogue_scene()
		guard += 1

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	match step:
		1:
			scene._start_new_game()
			check(scene.screen == "dialogue" and scene.dialogue_current_id == "13_register", "新遊戲先播報名場")
		2:
			_save("dialogue-register-v1.png")
			scene._advance_dialogue()
			check(scene.dialogue_line_idx == 1, "對話下一句推進")
			_skip_dialogue()
			check(scene.screen == "recruit", "報名場後進開頭招募")
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._toggle_candidate(scene.candidates[1]["name"])
			scene._confirm_recruit()
			check(scene.screen == "supply" and scene.supply_choices.size() == 8, "選滿2人後進公會補給8選4")
			for i in range(4):
				scene._toggle_supply(scene.supply_choices[i])
			scene._confirm_supply()
			check(scene.screen == "dialogue" and scene.dialogue_current_id == "13_name_before", "補給確認後播補登名冊")
		3:
			_save("dialogue-general-v1.png")
			_skip_dialogue()
			check(scene.screen == "party_name", "補登台詞指定位置出現團名輸入")
			scene.party_name_input.text = "疾風"
		4:
			_save("dialogue-name-v1.png")
			scene._confirm_party_name()
			check(scene.party_name == "疾風冒險團" and scene.dialogue_current_id == "13_name_after", "團名輸入後續播剩餘台詞")
			_skip_dialogue()
			check(scene.screen == "battle_intro", "登記取名後進教學戰介紹")
			scene._start_battle("tutorial")
			scene._on_direct_victory()
			check(_press("查看掉落"), "教學戰勝利查看掉落按鈕")
			check(scene.screen == "drops", "教學戰勝利先領掉落")
		5:
			for i in range(4):
				scene._toggle_drop(scene.drop_choices[i])
			scene._confirm_drops()
			check(scene.screen == "dialogue" and scene.dialogue_current_id == "14_after", "掉落後播教學戰後對話")
			scene._skip_dialogue_scene()
			check(scene.screen == "dialogue" and scene.dialogue_current_id == "14_schedule", "教學戰後接賽程公告對話")
			_skip_dialogue()
			check(scene.screen == "schedule", "賽程公告對話後進賽程畫面")
			scene._show_town()
			# 城鎮招募接受播加入台詞
			var party_names: Array = []
			for m in scene.party:
				party_names.append(m["name"])
			for c in Flow.RECRUIT_POOL:
				if c["name"] not in party_names:
					scene.town_candidate = c
					break
			scene.recruit_done = false
			scene._show_town_recruit()
			check(_press("接受"), "城鎮招募接受按鈕")
			check(scene.screen == "dialogue" and scene.dialogue_current_id == DialogueData.recruit_scene(scene.party[scene.party.size() - 1]["name"]), "城鎮招募接受播加入台詞")
		6:
			_save("dialogue-recruit-v1.png")
			_skip_dialogue()
			check(scene.screen == "town", "加入台詞後回城鎮")
			scene.deployed = []
			for i in range(6):
				scene.deployed.append(scene.party[i]["name"])
			scene._show_deploy()
			check(_press("出發"), "選人出發按鈕")
			check(scene.screen == "dialogue" and scene.dialogue_current_id == "15", "第1輪出發後播賽前對話")
		7:
			_save("dialogue-chapter-v1.png")
			_skip_dialogue()
			check(scene.screen == "battle" and scene.battle_kind == "main", "賽前＋隊長台詞後進主戰鬥")
			check(bool(scene.story_seen.get("15", false)), "賽前對話已標記已看")
			for u in scene.units:
				if u["team"] == "ally":
					u["hp"] = 0
			scene._check_end()
			check(_press("重新選人"), "主戰敗北重新選人按鈕")
			check(scene.screen == "deploy" and bool(scene.story_seen.get("15", false)), "敗北回戰前保留已看旗標")
			check(_press("出發"), "敗北後再次出發")
			check(scene.screen == "battle", "敗北重打不重播賽前對話")
			# 存檔欄位與舊存檔相容
			var state: Dictionary = scene._state_dict()
			check(String(state.get("party_name", "")) == "疾風冒險團" and bool(state.get("story_seen", {}).get("15", false)), "存檔含party_name與已看旗標")
			var old_state: Dictionary = state.duplicate(true)
			old_state.erase("party_name")
			old_state.erase("story_seen")
			old_state["schedule"][4]["team"] = "全能強隊"
			old_state["schedule"][4]["captain"] = "決賽隊長"
			scene._apply_state(old_state)
			check(scene.party_name == "無名冒險團" and scene.story_seen.is_empty(), "舊存檔預設無名冒險團與空旗標")
			check(scene.schedule[4]["team"] == "輝煌冒險團" and scene.schedule[4]["captain"] == "瑟琳娜", "舊存檔決賽隊名正規化")
		8:
			# 主戰勝利賽後對話 -> 掉落 -> 城鎮；奧蘭多支線；決賽賽前/結尾
			scene._on_direct_victory()
			check(_press("查看掉落"), "主戰勝利查看掉落按鈕")
			check(scene.screen == "drops", "主戰勝利先領掉落")
			for i in range(4):
				scene._toggle_drop(scene.drop_choices[i])
			scene._confirm_drops()
			check(scene.screen == "dialogue" and String(scene.dialogue_current_id).begins_with("31_"), "掉落後播隊長賽後句")
			_skip_dialogue()
			check(scene.screen == "town" and scene.round_idx == 1, "賽後對話後回城鎮推進輪次")
			var party_before: int = scene.party.size()
			scene.side_done = false
			scene.actions_left = 4
			scene._show_side()
			check(scene.screen == "dialogue" and scene.dialogue_current_id == "29_a", "奧蘭多支線先播小酒館")
			_skip_dialogue()
			check(scene.screen == "side" and _press("邀請加入"), "奧蘭多邀請加入按鈕")
			check(scene.screen == "dialogue" and scene.dialogue_current_id == "29_b" and scene.party.size() == party_before + 1, "奧蘭多加入後播打烊後")
			_skip_dialogue()
			check(scene.screen == "town", "奧蘭多台詞後回城鎮")
			scene.round_idx = 4
			scene.deployed = []
			for i in range(6):
				scene.deployed.append(scene.party[i]["name"])
			scene._show_deploy()
			check(_press("出發"), "決賽出發按鈕")
			check(scene.screen == "dialogue" and scene.dialogue_current_id == "24_a", "決賽播階段24賽前")
			_skip_dialogue()
			check(scene.screen == "battle" and scene.units.any(func(u): return u["name"] == "瑟琳娜"), "決賽對手隊長瑟琳娜在場")
			scene._on_direct_victory()
			check(_press("查看掉落"), "決賽勝利查看掉落按鈕")
			check(scene.screen == "drops", "決賽勝利先領掉落")
			for i in range(4):
				scene._toggle_drop(scene.drop_choices[i])
			scene._confirm_drops()
			check(scene.screen == "dialogue" and scene.dialogue_current_id == "25_a", "掉落後播階段25結尾")
			_skip_dialogue()
			check(scene.screen == "town" and scene.round_idx >= scene.schedule.size(), "決賽結尾後回城鎮奪冠狀態不卡住")
		9:
			# 新周回跳過教學戰：仍登記取名，跳過階段14，掉落後直接賽程
			scene._start_new_game(1)
			_skip_dialogue()
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._toggle_candidate(scene.candidates[1]["name"])
			scene._confirm_recruit()
			for i in range(4):
				scene._toggle_supply(scene.supply_choices[i])
			scene._confirm_supply()
			_skip_dialogue()
			check(scene.screen == "party_name", "新周回跳過教學仍要取名")
			scene.party_name_input.text = ""
			scene._confirm_party_name()
			_skip_dialogue()
			check(scene.screen == "drops" and scene.party_name == "無名冒險團", "新周回空白沿用無名並領掉落")
			check(bool(scene.story_seen.get("14_after", false)) and bool(scene.story_seen.get("14_schedule", false)), "新周回跳過教學戰後對話")
			for i in range(4):
				scene._toggle_drop(scene.drop_choices[i])
			scene._confirm_drops()
			check(scene.screen == "schedule", "新周回掉落後直接進賽程")
			print("DIALOGUE FLOW DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
