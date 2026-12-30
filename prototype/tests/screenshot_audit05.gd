extends SceneTree
const Flow = preload("res://scripts/flow.gd")
## Friday 總檢第5段截圖：xvfb-run godot --path . --script tests/screenshot_audit05.gd
## 整裝技能/被動/道具：第一次進城鎮（6人Lv2）逐人看格數、點灰格、被動上限、一鍵裝備、青藍

const PREFIX := "audit05b"
var frames := 0
var step := 0
var scene: Node

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _labels() -> String:
	var out: Array = []
	for n in scene.screen_nodes:
		if n is Label:
			out.append(n.text.replace("\n", " / "))
	return " || ".join(out)

func _reasons(m: Dictionary) -> void:
	var sr := {}
	for s in Data.skill_catalog():
		if s["id"] in m["skills"]:
			continue
		var r: String = Data.can_equip_skill(m, s)
		sr[r if r != "" else "可裝"] = int(sr.get(r if r != "" else "可裝", 0)) + 1
	var pr := {}
	for pv in Data.PASSIVES:
		if pv["id"] in m["skills"]:
			continue
		var r2: String = Data.can_equip_passive(m, pv)
		pr[r2 if r2 != "" else "可裝"] = int(pr.get(r2 if r2 != "" else "可裝", 0)) + 1
	var ir := {}
	for e in Data.ITEMS:
		var it := Data.item_by_id(e[0])
		if it["id"] in m["items"]:
			continue
		var r3: String = scene._equip_reason(m, {"type": "item", "id": it["id"]})
		ir[r3 if r3 != "" else "可裝"] = int(ir.get(r3 if r3 != "" else "可裝", 0)) + 1
	print("REASONS ", m["name"], " ", m["job"], " Lv", m["level"], " skills=", m["skills"], " items=", m["items"])
	print("  skill reasons: ", sr)
	print("  passive reasons: ", pr)
	print("  item reasons: ", ir)
	print("  stats: ", Data.member_stats(m), " skill_slots=", Data.JOBS[m["job"]]["skill_slots"], " item_slots=", Data.item_slots(m), " passive_cap=", Data.passive_cap(m["job"]))

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	match step:
		1:
			scene._start_new_game()
			scene.party.append(Data.make_member(Flow.RECRUIT_POOL[0], true)) # 諾亞 元素法師
			scene.party.append(Data.make_member(Flow.RECRUIT_POOL[2], true)) # 奧托 祝福者
			scene.supply_selected = Data.GUILD_SUPPLY_ITEMS.slice(0, 4)
			Data.grant_guild_supply(scene.party, scene.inventory, scene.supply_selected)
			Data.fill_basic_accessories(scene.party, scene.inventory, scene.party)
			for m in scene.party:
				Data.gain_exp(m, Data.EXP_TUTORIAL)
			for m in scene.party:
				_reasons(m)
			scene.loadout_idx = 0
			scene.loadout_tab = "skills"
			scene._show_loadout()
			print("LOADOUT 洛恩 labels: ", _labels())
		2:
			_save(PREFIX + "-luoen-skills-v1.png")
			scene.loadout_tab = "items"
			scene._show_loadout()
			print("LOADOUT 洛恩 items labels: ", _labels())
		3:
			_save(PREFIX + "-luoen-items-v1.png")
			scene.loadout_idx = 1 # 巴爾特 重裝 4/6
			scene.loadout_tab = "skills"
			scene._show_loadout()
		4:
			_save(PREFIX + "-bart-skills-v1.png")
			scene.loadout_idx = 2 # 米菈 弓手 3/7
			scene._show_loadout()
		5:
			_save(PREFIX + "-mila-skills-v1.png")
			scene.loadout_idx = 3 # 希雅 治療師 6/4
			scene._show_loadout()
		6:
			_save(PREFIX + "-xiya-skills-v1.png")
			scene.loadout_tab = "items"
			scene._show_loadout()
		7:
			_save(PREFIX + "-xiya-items-v1.png")
			# 點灰格：洛恩點跨系2階（弓手_2）、本職3階未解鎖（劍士_3 Lv2）、跨系被動、未解鎖被動
			scene.loadout_idx = 0
			scene.loadout_tab = "skills"
			for sid in ["弓手_2", "劍士_3", "治療師_3", "祝福者_1"]:
				scene._handle_icon_click({"type": "skill", "id": sid, "label": Data.skill_by_id(sid)["name"]})
				print("CLICK skill ", sid, " ", Data.skill_by_id(sid)["name"], " -> msg=", scene.loadout_msg, " tip=", scene._skill_tip(Data.skill_by_id(sid)).replace("\n", " / "))
			for pid in ["passive_forest_walk", "passive_move", "passive_atk"]:
				scene._handle_icon_click({"type": "passive", "id": pid, "label": Data.passive_by_id(pid)["name"]})
				print("CLICK passive ", pid, " -> msg=", scene.loadout_msg, " skills=", scene.party[0]["skills"])
			scene._show_loadout()
		8:
			_save(PREFIX + "-luoen-after-passive-v1.png")
			# 被動上限：洛恩劍士 cap3，再裝2個通用/近戰被動看第4個訊息；同時技能格5格先滿哪個
			for pid in ["passive_hp", "passive_def", "passive_mp"]:
				scene._handle_icon_click({"type": "passive", "id": pid, "label": Data.passive_by_id(pid)["name"]})
				print("CLICK passive2 ", pid, " -> msg=", scene.loadout_msg, " skills=", scene.party[0]["skills"])
			# 道具灰格：已裝武器時點另一把、限遠攻防具、未取得、持有全被裝
			scene.loadout_tab = "items"
			scene._show_loadout()
			for iid in ["wood_shield", "hunter_cloak", "wind_boots"]:
				var it := Data.item_by_id(iid)
				print("ITEM ", iid, " ", it, " reason=", scene._equip_reason(scene.party[0], {"type": "item", "id": iid}), " tip=", scene._item_tip(it).replace("\n", " / "))
				scene._handle_icon_click({"type": "item", "id": iid, "label": it["name"]})
				print("CLICK item ", iid, " -> msg=", scene.loadout_msg, " picked=", scene.loadout_picked)
			# 換裝：格滿點木盾選取，再點鐵劍格換下
			scene.loadout_picked = {}
			scene._handle_icon_click({"type": "item", "id": "wood_shield", "label": "木盾"})
			print("SWAP pick wood_shield msg=", scene.loadout_msg, " picked=", scene.loadout_picked)
			scene._try_equip(scene.loadout_picked, {"slot_kind": "item", "slot_idx": 0})
			print("SWAP done items=", scene.party[0]["items"], " msg=", scene.loadout_msg)
			scene._handle_icon_click({"type": "item", "id": "iron_sword", "label": "鐵劍"})
			scene._try_equip(scene.loadout_picked, {"slot_kind": "item", "slot_idx": 0})
			print("SWAP back items=", scene.party[0]["items"])
		9:
			_save(PREFIX + "-luoen-items-click-v1.png")
			# 一鍵裝備：洛恩與希雅前後對照（數值、換掉什麼、工具/機制型去留）
			for idx in [0, 3, 2]:
				var m: Dictionary = scene.party[idx]
				var before: Array = m["items"].duplicate()
				var st0: Dictionary = Data.member_stats(m)
				var r: Dictionary = Data.auto_equip_numeric(m, scene.inventory, scene.party)
				print("AUTO ", m["name"], " before=", before, " after=", r["items"], " changed=", r["changed"], " stats ", st0, " -> ", Data.member_stats(m))
			scene.loadout_idx = 0
			scene.loadout_msg = "只作用洛恩。換上：治療手套、舊護符\n卸下回道具庫：疾風靴、急救包\n工具與特殊效果不自動裝，要用再手動換。"
			scene._show_loadout()
		10:
			_save(PREFIX + "-luoen-auto-v1.png")
			# 青藍：劍士_2 側步、狂戰_1 怒吼、弓手_1 瞄準、遊俠_1 疾走在表上；洛恩裝側步看格子
			scene.loadout_tab = "skills"
			scene.party[0]["skills"] = ["劍士_1", "劍士_2"]
			scene.loadout_msg = ""
			scene._show_loadout()
			print("FREE tip 劍士_2: ", scene._skill_tip(Data.skill_by_id("劍士_2")).replace("\n", " / "))
		11:
			_save(PREFIX + "-luoen-free-v1.png")
			print("AUDIT05 SHOTS DONE")
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
