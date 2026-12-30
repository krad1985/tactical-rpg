extends SceneTree
## 奧蘭多分支戰流程驗證：xvfb-run godot --path . --script tests/screenshot_branch_orlando.gd
## 全通（戰1友軍AI→掉落→戰2客座→掉落→加入）、戰敗重打、存檔接續、客座經驗保留。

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
	Engine.time_scale = 4.0
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("../screenshots/%s.png" % name)
	print("saved ", name)

func _guest_unit() -> Dictionary:
	for u in scene.units:
		if bool(u.get("guest", false)):
			return u
	return {}

func _ally_count() -> int:
	var n := 0
	for u in scene.units:
		if u["team"] == "ally":
			n += 1
	return n

func _press_end() -> void:
	for n in scene.end_nodes:
		if n is Button:
			n.pressed.emit()
			return

func _pick_drops() -> void:
	for i in range(mini(4, scene.drop_choices.size())):
		scene._toggle_drop(String(scene.drop_choices[i]))
	scene._confirm_drops()

func _skip_dialogues() -> void:
	var guard := 0
	while scene.screen == "dialogue" and guard < 10:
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
			# 組六人隊（原團隊4＋招募池2），第1輪主戰後城鎮
			scene.party = []
			for base in Flow.ORIGINAL_TEAM:
				scene.party.append(Data.make_member(base))
			scene.party.append(Data.make_member(Flow.RECRUIT_POOL[4], true))
			scene.party.append(Data.make_member(Flow.RECRUIT_POOL[0], true))
			scene.deployed = scene._party_names()
			scene.schedule = Flow.make_schedule(scene.rng)
			scene.round_idx = 1
			scene.actions_left = 4
			scene.town_entered = true
			for sid in ["29_a", "29_pre1", "29_b", "29_pre2", "29_c"]:
				scene.story_seen[sid] = true
			scene._show_town()
			check(scene._available_talents().any(func(t: Dictionary) -> bool: return String(t["id"]) == "orlando"), "第1輪後奧蘭多可拜訪")
			scene._begin_branch("orlando")
			check(scene.actions_left == 3, "分支戰合計只扣一次行動")
			check(scene.screen == "battle" and scene.battle_kind == "branch" and scene.branch_stage == 1, "進分支戰1")
			check(_ally_count() == 7, "客座為第7人、不佔出戰名額")
			var gu := _guest_unit()
			check(not gu.is_empty() and bool(gu["ai_controlled"]), "戰1奧蘭多友軍AI")
			check(int(gu["move"]) == int(Data.JOBS["劍聖"]["move"]) - 1, "戰1奧蘭多移動-1（跑不快）")
		2:
			_save("branch-orlando-battle1-v1")
			# 戰敗重打：我方全倒→重打按鈕→同場重開、不扣行動
			for u in scene.units:
				if u["team"] == "ally":
					u["hp"] = 0
			scene._check_end()
			check(scene.state == "over", "分支戰敗北判定")
			_press_end()
			check(scene.screen == "battle" and scene.branch_stage == 1 and scene.actions_left == 3, "戰敗原地重打不扣行動")
			check(_guest_unit()["hp"] > 0, "重打客座恢復")
		3:
			# 結束回合：玩家單位待機後友軍AI自動行動，再進敵方回合
			scene._on_end_turn()
			scene._on_end_turn() # 結束回合防誤按：還有人未行動要按兩次
		14:
			var gu := _guest_unit()
			check(bool(gu["acted"]) or scene.turn > 1, "友軍AI在敵方回合前自動行動")
			scene._on_direct_victory()
			check(scene.state == "over", "分支戰1勝利")
			_press_end()
			check(scene.screen == "drops" and scene.drop_choices.size() == 8, "戰1掉落8選4")
		15:
			var guest_exp_before := int(scene.side_progress["orlando"]["guest"]["exp"])
			check(guest_exp_before > int(Flow.ORLANDO["join_exp"]), "客座經驗比照出戰者結算")
			_pick_drops()
			_skip_dialogues()
			check(scene.screen == "battle" and scene.branch_stage == 2, "掉落後進分支戰2")
			check(int(scene.side_progress["orlando"]["stage"]) == 2, "進度旗標推進至第2場")
			var gu := _guest_unit()
			check(not gu.is_empty() and not bool(gu["ai_controlled"]), "戰2奧蘭多可操作客座")
			# 存檔接續：狀態往返後 side_progress 保留
			var snapshot: Dictionary = scene._state_dict()
			scene.side_progress = {}
			scene._apply_state(snapshot)
			check(scene.side_progress.has("orlando") and int(scene.side_progress["orlando"]["stage"]) == 2, "存檔接續保留分支進度")
			scene.actions_left = 0
			check(not scene._side_entry_disabled(), "接續分支戰不受剩餘行動限制")
			scene._show_side("orlando")
			_skip_dialogues()
			check(scene.screen == "battle" and scene.branch_stage == 2, "城鎮接續直進第2場")
		16:
			_save("branch-orlando-battle2-v1")
			scene._on_direct_victory()
			_press_end()
			check(scene.screen == "drops", "戰2掉落")
			_pick_drops()
			_skip_dialogues()
			check("奧蘭多" in scene._party_names(), "兩場後奧蘭多加入隊伍")
			check(not scene.side_progress.has("orlando") and bool(scene.side_done_map.get("orlando", false)), "加入後進度清除、完成旗標設立")
			var orlando: Dictionary = {}
			for m in scene.party:
				if m["name"] == "奧蘭多":
					orlando = m
			check(int(orlando["exp"]) > int(Flow.ORLANDO["join_exp"]) + Data.outside_exp(1), "加入後客座經驗保留（兩場）")
			check(scene.screen == "town", "登記後回城鎮")
			# 舊存檔相容：無 side_progress 欄位、已招募者不受影響
			var old_state: Dictionary = scene._state_dict()
			old_state.erase("side_progress")
			scene._apply_state(old_state)
			check(scene.side_progress.is_empty() and "奧蘭多" in scene._party_names(), "舊存檔無進度欄位可讀、已招募不受影響")
			print("failures=", failures)
			return true
	return false
