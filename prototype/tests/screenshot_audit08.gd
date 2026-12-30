extends SceneTree
const Flow = preload("res://scripts/flow.gd")
## Friday 總檢第8段截圖：xvfb-run ~/workspace/tools/godot/Godot_v4.3-stable_linux.x86_64 --path . --script tests/screenshot_audit08.gd
## 特殊人才分支戰：地點提示、邀請、友軍AI/客座/保護、戰敗重打、接續

const PREFIX := "audit08b"
var frames := 0
var step := 0
var scene: Node

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("../screenshots/%s-%s.png" % [PREFIX, name])
	print("saved ", name)

func _texts() -> String:
	var out: Array = []
	for n in scene.screen_nodes:
		if n is Label or n is Button:
			out.append(n.text.replace("\n", " / "))
	return " || ".join(out)

func _setup(round_no: int, party_exp: int) -> void:
	scene._start_new_game()
	scene.party = []
	for base in Flow.ORIGINAL_TEAM:
		scene.party.append(Data.make_member(base))
	scene.party.append(Data.make_member(Flow.RECRUIT_POOL[0], true)) # 諾亞
	scene.party.append(Data.make_member(Flow.RECRUIT_POOL[2], true)) # 奧托
	scene.supply_selected = Data.GUILD_SUPPLY_ITEMS.slice(0, 4)
	Data.grant_guild_supply(scene.party, scene.inventory, scene.supply_selected)
	Data.fill_basic_accessories(scene.party, scene.inventory, scene.party)
	for m in scene.party:
		Data.gain_exp(m, party_exp)
	scene.deployed = scene._party_names()
	scene.schedule = Flow.make_schedule(scene.rng)
	scene.round_idx = round_no
	scene.actions_left = 4
	scene.town_entered = true
	for sid in ["29_a", "29_pre1", "29_b", "29_pre2", "29_c", "28_a", "28_pre1", "28_b", "28_pre2", "28_c", "30_a", "30_pre1", "30_b", "30_pre2", "30_c"]:
		scene.story_seen[sid] = true

func _guest() -> Dictionary:
	for u in scene.units:
		if bool(u.get("guest", false)):
			return u
	return {}

func _npc() -> Dictionary:
	for u in scene.units:
		if bool(u.get("protect_npc", false)):
			return u
	return {}

func _report() -> void:
	for t in Flow.SPECIAL_TALENTS:
		for r in [int(t["unlock_round"]), 4]:
			_setup(r, 1625 + 3250 * r)
			var m := Data.make_member(t, true, scene.party)
			var st := Data.member_stats(m)
			var jd: Dictionary = Data.JOBS[t["job"]]
			print("TALENT ", t["name"], " round_idx=", r, " joinLv=", m["level"], " exp=", m["exp"],
				" invite_base HP", jd["hp"], " atk", jd["atk"], " def", jd["def"],
				" actual HP", st["hp"], " atk", st["atk"], " def", st["def"], " mp", st["mp"],
				" skills=", m["skills"], " items=", m["items"],
				" branch_exp_each=", Data.battle_exp("branch", r), " outside_each=", Data.outside_exp(r))
	for r in range(5):
		print("EXP round_idx=", r, " branch_each=", Data.battle_exp("branch", r), " two_battles_total=", Data.battle_exp("branch", r) * 2)

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	match step:
		1:
			_report()
			_setup(1, 4875)
			scene._show_town()
			print("TOWN1 ", _texts())
		2:
			_save("town-orlando-v1")
			_setup(3, 11375)
			scene._show_town()
			print("TOWN3 ", _texts())
		3:
			_save("town-three-v1")
			scene._show_side_places()
			print("PLACES3 ", _texts())
		4:
			_save("places-three-v1")
			_setup(2, 8125)
			scene._show_side_invite("alice")
			print("INVITE_ALICE ", _texts())
		5:
			_save("invite-alice-v1")
			_setup(3, 11375)
			scene._show_side_invite("verdandi")
			print("INVITE_VERDANDI ", _texts())
		6:
			_save("invite-verdandi-v1")
			_setup(1, 4875)
			scene._begin_branch("orlando")
			print("ORLANDO_B1 status=", scene.status_label.text, " actions=", scene.actions_left, " guest=", _guest())
		7:
			_save("orlando-battle1-v1")
			scene._refresh_info(_guest())
			print("GUEST_INFO ", scene.info_label.text.replace("\n", " / "))
		8:
			_save("orlando-guest-info-v1")
			# 戰敗畫面：我方全倒
			for u in scene.units:
				if u["team"] == "ally":
					u["hp"] = 0
			scene._check_end()
			print("DEFEAT status=", scene.status_label.text, " end_buttons=", scene.end_nodes.size())
		9:
			_save("defeat-v1")
			_setup(2, 8125)
			scene._begin_branch("alice")
			print("ALICE_B1 status=", scene.status_label.text, " npc=", _npc(), " guest_ai_mode=", _guest().get("ai_mode"))
		10:
			_save("alice-battle1-v1")
			scene._refresh_info(_npc())
			print("NPC_INFO ", scene.info_label.text.replace("\n", " / "))
		11:
			_save("alice-npc-info-v1")
			scene._refresh_info(_guest())
			print("ALICE_GUEST_INFO ", scene.info_label.text.replace("\n", " / "))
		12:
			_save("alice-guest-info-v1")
			# 保護對象倒地判負（敵人還活著）
			_npc()["hp"] = 0
			scene._check_end()
			print("PROTECT_DOWN status=", scene.status_label.text)
		13:
			_save("protect-down-v1")
			_setup(3, 11375)
			scene._begin_branch("verdandi")
			scene.side_progress["verdandi"]["stage"] = 2
			scene._start_branch_battle("verdandi", 2)
			print("VERDANDI_B2 status=", scene.status_label.text, " guest_ai=", _guest().get("ai_controlled"))
		14:
			_save("verdandi-battle2-v1")
			scene._select(_guest())
			print("GUEST_SELECT status=", scene.status_label.text, " info=", scene.info_label.text.replace("\n", " / "))
		15:
			_save("verdandi-guest-select-v1")
			# 中途接續：行動用完回城鎮，地點拜訪入口與清單
			scene.actions_left = 0
			scene._show_town()
			print("TOWN_RESUME ", _texts())
		16:
			_save("town-resume-v1")
			scene._show_side_places()
			print("PLACES_RESUME ", _texts())
		17:
			_save("places-resume-v1")
			# 行動用完、未開始：邀請畫面按鈕狀態
			_setup(1, 4875)
			scene.actions_left = 0
			scene._show_side_invite("orlando")
			print("INVITE_NO_ACTION ", _texts())
		18:
			_save("invite-no-action-v1")
			# 大隊伍（14人）城鎮提示重疊檢查
			_setup(3, 11375)
			for i in range(8):
				scene.party.append(Data.make_member(Flow.RECRUIT_POOL[i + 2], true))
			scene._show_town()
			print("TOWN14 party=", scene.party.size())
		19:
			_save("town14-v1")
			return true
	return false
