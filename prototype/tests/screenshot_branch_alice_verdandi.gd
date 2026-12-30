extends SceneTree
## 艾莉絲／薇爾丹蒂分支戰流程驗證：xvfb-run godot --path . --script tests/screenshot_branch_alice_verdandi.gd
## 艾莉絲：戰1保護NPC判負重打、支援型AI只治療祝福→掉落→戰2客座→加入；
## 薇爾丹蒂：戰1友軍AI（雷鏈）→掉落→戰2客座→加入。合計各扣一次行動、客座經驗保留。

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

func _npc_unit() -> Dictionary:
	for u in scene.units:
		if bool(u.get("protect_npc", false)):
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

func _setup_party() -> void:
	scene.party = []
	for base in Flow.ORIGINAL_TEAM:
		scene.party.append(Data.make_member(base))
	scene.party.append(Data.make_member(Flow.RECRUIT_POOL[4], true))
	scene.party.append(Data.make_member(Flow.RECRUIT_POOL[0], true))
	scene.deployed = scene._party_names()
	scene.schedule = Flow.make_schedule(scene.rng)
	scene.town_entered = true
	for sid in ["28_a", "28_pre1", "28_b", "28_pre2", "28_c", "30_a", "30_pre1", "30_b", "30_pre2", "30_c"]:
		scene.story_seen[sid] = true

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	match step:
		1:
			scene._start_new_game()
			_setup_party()
			scene.round_idx = 2
			scene.actions_left = 4
			scene._show_town()
			check(scene._available_talents().any(func(t: Dictionary) -> bool: return String(t["id"]) == "alice"), "第2輪後艾莉絲可拜訪")
			scene._begin_branch("alice")
			_skip_dialogues()
			check(scene.actions_left == 3, "艾莉絲分支戰合計只扣一次行動")
			check(scene.screen == "battle" and scene.battle_kind == "branch" and scene.branch_stage == 1, "進艾莉絲分支戰1")
			check(_ally_count() == 8, "出戰6＋客座艾莉絲＋保護NPC")
			var gu := _guest_unit()
			check(not gu.is_empty() and bool(gu["ai_controlled"]) and String(gu.get("ai_mode", "")) == "support", "戰1艾莉絲支援型友軍AI")
			var npc := _npc_unit()
			check(not npc.is_empty() and String(npc["name"]) == "送貨大哥" and int(npc["hp"]) > 0, "保護NPC送貨大哥在場")
			# 支援型決策：有人受傷先治療（不攻擊），全滿血改鼓舞
			for u in scene.units:
				if u["team"] == "ally" and u != gu and not bool(u.get("protect_npc", false)):
					u["hp"] = maxi(1, int(u["max_hp"]) / 3)
					u["pos"] = Vector2i(2, 3)
					break
			var dec: Dictionary = scene._support_ai_decide(gu)
			check(String(dec.get("skill", "")) in ["minor_heal", "heal"], "支援AI受傷隊友優先治療")
			for u in scene.units:
				if u["team"] == "ally":
					u["hp"] = int(u["max_hp"])
			dec = scene._support_ai_decide(gu)
			check(String(dec.get("skill", "")) == "inspire", "支援AI無人受傷改鼓舞、不攻擊")
		2:
			_save("branch-alice-battle1-v1")
			# 保護判負：NPC 倒地立即敗北→重打同場、不扣行動、NPC 恢復
			_npc_unit()["hp"] = 0
			scene._check_end()
			check(scene.state == "over", "保護NPC倒地判負")
			_press_end()
			check(scene.screen == "battle" and scene.branch_stage == 1 and scene.actions_left == 3, "保護失敗原地重打不扣行動")
			check(int(_npc_unit()["hp"]) > 0, "重打保護NPC恢復")
			scene._on_end_turn()
			scene._on_end_turn() # 結束回合防誤按：還有人未行動要按兩次
		16:
			var gu := _guest_unit()
			check(bool(gu["acted"]) or scene.turn > 1, "艾莉絲友軍AI自動行動（治療／祝福）")
			scene._on_direct_victory()
			check(scene.state == "over", "艾莉絲分支戰1勝利")
			_press_end()
			check(scene.screen == "drops" and scene.drop_choices.size() == 8, "艾莉絲戰1掉落8選4")
		17:
			check(int(scene.side_progress["alice"]["guest"]["exp"]) > int(Flow.ALICE["join_exp"]), "艾莉絲客座經驗結算")
			_pick_drops()
			_skip_dialogues()
			check(scene.screen == "battle" and scene.branch_stage == 2, "掉落後進艾莉絲分支戰2")
			var gu := _guest_unit()
			check(not gu.is_empty() and not bool(gu["ai_controlled"]), "戰2艾莉絲可操作客座")
			check(_npc_unit().is_empty(), "戰2無保護NPC")
			scene._on_direct_victory()
			_press_end()
			check(scene.screen == "drops", "艾莉絲戰2掉落")
			_pick_drops()
			_skip_dialogues()
			check("艾莉絲" in scene._party_names(), "兩場後艾莉絲加入隊伍")
			check(not scene.side_progress.has("alice") and bool(scene.side_done_map.get("alice", false)), "艾莉絲加入後進度清除")
			var alice: Dictionary = {}
			for m in scene.party:
				if m["name"] == "艾莉絲":
					alice = m
			check(int(alice["level"]) >= 3 and int(alice["exp"]) > int(Flow.ALICE["join_exp"]), "艾莉絲加入Lv3起、客座經驗保留")
			check(scene.screen == "town", "艾莉絲登記後回城鎮")
		18:
			# 薇爾丹蒂：第3輪後洞窟
			scene.round_idx = 3
			scene.actions_left = 4
			scene._show_town()
			check(scene._available_talents().any(func(t: Dictionary) -> bool: return String(t["id"]) == "verdandi"), "第3輪後薇爾丹蒂可拜訪")
			scene._begin_branch("verdandi")
			_skip_dialogues()
			check(scene.actions_left == 3, "薇爾丹蒂分支戰合計只扣一次行動")
			check(scene.screen == "battle" and scene.branch_stage == 1, "進薇爾丹蒂分支戰1")
			var gu := _guest_unit()
			check(not gu.is_empty() and bool(gu["ai_controlled"]), "戰1薇爾丹蒂友軍AI")
			check("lightning_chain" in gu["skills"], "薇爾丹蒂友軍AI帶雷鏈")
			scene._on_end_turn()
			scene._on_end_turn() # 結束回合防誤按：還有人未行動要按兩次
		34:
			var gu := _guest_unit()
			check(bool(gu["acted"]) or scene.turn > 1, "薇爾丹蒂友軍AI自動行動")
			scene._on_direct_victory()
			_press_end()
			check(scene.screen == "drops" and scene.drop_choices.size() == 8, "薇爾丹蒂戰1掉落8選4")
			_pick_drops()
			_skip_dialogues()
			check(scene.screen == "battle" and scene.branch_stage == 2, "掉落後進薇爾丹蒂分支戰2")
			gu = _guest_unit()
			check(not gu.is_empty() and not bool(gu["ai_controlled"]), "戰2薇爾丹蒂可操作客座")
			# 存檔接續
			var snapshot: Dictionary = scene._state_dict()
			scene.side_progress = {}
			scene._apply_state(snapshot)
			check(scene.side_progress.has("verdandi") and int(scene.side_progress["verdandi"]["stage"]) == 2, "存檔接續保留薇爾丹蒂分支進度")
			scene.actions_left = 0
			check(not scene._side_entry_disabled(), "接續分支戰不受剩餘行動限制")
			scene._show_side("verdandi")
			_skip_dialogues()
			check(scene.screen == "battle" and scene.branch_stage == 2, "城鎮接續直進薇爾丹蒂第2場")
		35:
			_save("branch-verdandi-battle2-v1")
			scene._on_direct_victory()
			_press_end()
			_pick_drops()
			_skip_dialogues()
			check("薇爾丹蒂" in scene._party_names(), "兩場後薇爾丹蒂加入隊伍")
			check(not scene.side_progress.has("verdandi") and bool(scene.side_done_map.get("verdandi", false)), "薇爾丹蒂加入後進度清除")
			var verd: Dictionary = {}
			for m in scene.party:
				if m["name"] == "薇爾丹蒂":
					verd = m
			check(int(verd["level"]) >= 5 and int(verd["exp"]) > int(Flow.VERDANDI["join_exp"]), "薇爾丹蒂加入Lv5起、客座經驗保留")
			check(scene.screen == "town", "薇爾丹蒂登記後回城鎮")
			# 舊存檔相容
			var old_state: Dictionary = scene._state_dict()
			old_state.erase("side_progress")
			scene._apply_state(old_state)
			check(scene.side_progress.is_empty() and "薇爾丹蒂" in scene._party_names() and "艾莉絲" in scene._party_names(), "舊存檔無進度欄位可讀、已招募不受影響")
			print("failures=", failures)
			return true
	return false
