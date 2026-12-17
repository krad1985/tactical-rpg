extends Node2D
## 戰鬥原型畫面層 v3：輸入、繪製、演出、技能選單。規則計算全部走 Rules（純邏輯）。
## 流程：選單位 -> 藍格移動 / 技能選單（普通攻擊・技能・待機）-> 選技能顯示範圍 -> 點目標施放；可取消返回。

const TILE := 64
const ORIGIN := Vector2(32, 80)
const MAP_TUTORIAL := [
	"............",
	"..FF....FF..",
	"..FF..RR....",
	".....WW...F.",
	".....WW.....",
	".F...WW..F..",
	".F......FF..",
	"....RR......",
	"............",
]
const MAP_PLAINS := [
	"............",
	"....FF..GGG.",
	"..GGG.......",
	"..F......F..",
	"....GGG.....",
	".....FF.....",
	".GGG....GGG.",
	"..F......F..",
	"............",
]
const MAP_CAVE := [
	"RRR......RRR",
	"R....RR....R",
	"....R.......",
	"..RR....RR..",
	"......R.....",
	"..RR....R...",
	"....R....RR.",
	"R......R...R",
	"RRR......RRR",
]
const MAP_FOREST := [
	"..FF....FF..",
	".FFFF..FFFF.",
	"..FF..GG..F.",
	".F.GG.FF...F.",
	".....FF.....",
	".F...FF.GG.F",
	"..F..GG..FF.",
	".FFFF..FFFF.",
	"..FF....FF..",
]
const MAP_LAKE := [
	"....WWWW....",
	"...WWWWWW...",
	"..F.WWWW..F.",
	"....WWWW....",
	".....WW.....",
	".F...WW...F.",
	"....WWWW....",
	"...F....F...",
	"............",
]
const MAP_MOUNTAIN := [
	"RRR......RRR",
	".R....RR....",
	"....RR......",
	"..RR....RR..",
	"......RR....",
	"..RR......R.",
	"....RR..RR..",
	"RR....RR..RR",
	"RRR......RRR",
]
const VENUE_MAPS := {"森林": MAP_FOREST, "湖邊": MAP_LAKE, "山地": MAP_MOUNTAIN}
const TERRAIN_COLORS := {
	".": Color(0.85, 0.80, 0.62),
	"G": Color(0.62, 0.78, 0.42),
	"F": Color(0.35, 0.55, 0.35),
	"R": Color(0.45, 0.42, 0.40),
	"W": Color(0.30, 0.50, 0.75),
}

var units: Array = []
var state := "select"
var selected: Dictionary = {}
var reachable: Dictionary = {}
var targets: Array = []
var moved := false
var origin_pos := Vector2i.ZERO
var current_skill := ""
var skill_tiles_arr: Array = []
var turn := 1
var floaters: Array = []
var pres: Dictionary = {}
var info_label: Label
var status_label: Label
var menu_label: Label
var font: Font
var ui_nodes: Array = []
var menu_nodes: Array = []
# 小階段一流程：title -> recruit -> battle_intro -> battle -> schedule -> town
var screen := "title"
var rng := RandomNumberGenerator.new()
var party: Array = []
var candidates: Array = []
var chosen: Array = []
var schedule: Array = []
var actions_left := 4
var screen_nodes: Array = []
var end_nodes: Array = []
var map_rows: Array = MAP_TUTORIAL
var battle_kind := "tutorial"
var inventory: Dictionary = {}
var recruit_done := false
var town_entered := false
var town_msg := ""
var loadout_idx := 0
var temple_src := -1
var temple_tgt := -1
var town_candidate: Dictionary = {}
var drop_choices: Array = []
var drop_selected: Array = []  # 掉落多選已勾選的道具 id
var drop_picks := 0  # 本次可選件數（全部戰鬥統一3）
var drop_next := "town"  # 領完掉落前往：town／schedule（教學戰後）
var drop_kind := ""  # 掉落來源戰鬥種類（結算時擷取，避免主戰 round_idx 已推進）
var drop_round := 0  # 掉落來源輪次（決定章節池）
var battle_resolved := false
var round_idx := 0
var side_done := false
var deployed: Array = []
var pre_battle: Dictionary = {}
var boss_pres_skip := false
var burning: Dictionary = {}  # 燃燒格 Vector2i->{turns,stacks}（Rules.ignite/tick_burning）
var train_selected: Array = []  # 訓練勾選的隊員索引（全隊可勾，不限出戰6人）

func _ready() -> void:
	font = ThemeDB.fallback_font
	rng.randomize()
	_make_ui()
	_show_title()

## MP 上限草案（待平衡）：依職業給值；每回合自然回復 Rules.MP_REGEN（+4）。
func _unit(nm: String, job: String, team: String, x: int, y: int, hp: int, atk: int, dfn: int, mv: int, rmin: int, rmax: int, healer: bool, color: Color, max_mp: int, skills: Array) -> Dictionary:
	return {"name": nm, "job": job, "team": team, "pos": Vector2i(x, y), "hp": hp, "max_hp": hp, "mp": max_mp, "max_mp": max_mp, "atk": atk, "def": dfn, "move": mv, "min_range": rmin, "max_range": rmax, "healer": healer, "acted": false, "color": color, "skills": skills, "slow": 0, "taunted_by": null}

func _ally_unit(member: Dictionary, x: int, y: int) -> Dictionary:
	var st := Data.member_stats(member)
	var impl: Array = []
	for sid in member["skills"]:
		var cat := Data.skill_by_id(sid)
		if cat.get("implemented", "") != "":
			impl.append(cat["implemented"])
	var u := _unit(member["name"], member["job"], "ally", x, y, int(st["hp"]), int(st["atk"]), int(st["def"]), int(st["move"]), int(st["rmin"]), int(st["rmax"]), bool(st["healer"]), st["color"], int(st["mp"]), impl)
	if int(member["cur_hp"]) >= 0:
		u["hp"] = clampi(int(member["cur_hp"]), 1, int(st["hp"]))
	u["member_name"] = member["name"]
	return u

func _enemy_unit(nm: String, job: String, x: int, y: int, hp_scale: float = 1.0, atk_bonus: int = 0) -> Dictionary:
	var j: Dictionary = Data.JOBS[job]
	var u := _unit(nm, job, "enemy", x, y, int(int(j["hp"]) * hp_scale), int(j["atk"]) - 1 + atk_bonus, int(j["def"]), int(j["move"]), int(j["rmin"]), int(j["rmax"]), bool(j["healer"]), Color(0.85, 0.30, 0.30).lerp(j["color"], 0.35), 20, [])
	u["member_name"] = ""
	u["boss"] = false
	u["signature"] = ""
	u["boss_used"] = false
	return u

func _make_units() -> void:
	units = []
	var ally_pos := [Vector2i(1, 4), Vector2i(1, 2), Vector2i(0, 6), Vector2i(0, 3), Vector2i(1, 6), Vector2i(0, 1)]
	var roster: Array = []
	if battle_kind == "tutorial" or deployed.size() != 6:
		roster = party.slice(0, mini(6, party.size()))
	else:
		for nm in deployed:
			for m in party:
				if m["name"] == nm:
					roster.append(m)
	for i in range(roster.size()):
		units.append(_ally_unit(roster[i], ally_pos[i].x, ally_pos[i].y))
	if battle_kind == "tutorial":
		units.append(_enemy_unit("雷蒙", "劍士", 10, 4, 0.8))
		units.append(_enemy_unit("教官・重裝", "重裝", 10, 2, 0.85))
		units.append(_enemy_unit("教官・弓手", "弓手", 11, 6, 0.8))
		units.append(_enemy_unit("教官・治療師", "治療師", 11, 3, 0.8))
	elif battle_kind == "main":
		var entry: Dictionary = schedule[round_idx]
		var foes := Flow.make_enemy_team(rng, entry)
		var foe_pos := [Vector2i(10, 4), Vector2i(10, 2), Vector2i(11, 6), Vector2i(11, 3), Vector2i(10, 6), Vector2i(11, 1)]
		var hp_scale := 0.95 + float(round_idx) * 0.12
		for i in range(foes.size()):
			var eu := _enemy_unit(foes[i]["name"], foes[i]["job"], foe_pos[i].x, foe_pos[i].y, hp_scale, round_idx)
			eu["boss"] = bool(foes[i]["captain"])
			eu["signature"] = foes[i]["signature"]
			units.append(eu)
	elif battle_kind == "outside_plains":
		units.append(_enemy_unit("野狼群首領", "狂戰", 10, 4, 0.9))
		units.append(_enemy_unit("盜匪弓手", "弓手", 11, 2, 0.85))
		units.append(_enemy_unit("盜匪法師", "元素法師", 11, 6, 0.85))
		units.append(_enemy_unit("盜匪重裝", "重裝", 10, 6, 0.9))
	else:
		units.append(_enemy_unit("洞窟詛咒師", "詛咒師", 10, 4, 0.9))
		units.append(_enemy_unit("洞窟遊俠", "遊俠", 11, 2, 0.85))
		units.append(_enemy_unit("洞窟重裝", "重裝", 10, 6, 0.9))
		units.append(_enemy_unit("洞窟狂戰", "狂戰", 11, 6, 0.85))

func _make_ui() -> void:
	var title := Label.new()
	title.text = "最強冒險團對抗賽 — 擂台教學戰"
	title.position = Vector2(180, 16)
	title.add_theme_font_size_override("font_size", 28)
	add_child(title)
	status_label = Label.new()
	status_label.position = Vector2(32, 50)
	status_label.add_theme_font_size_override("font_size", 18)
	add_child(status_label)
	info_label = Label.new()
	info_label.position = Vector2(830, 80)
	info_label.size = Vector2(420, 235)
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.add_theme_font_size_override("font_size", 17)
	add_child(info_label)
	menu_label = Label.new()
	menu_label.position = Vector2(830, 322)
	menu_label.add_theme_font_size_override("font_size", 17)
	add_child(menu_label)
	# 系統按鈕左下方橫排；右邊保留狀態與技能選單
	var win_btn := _button("【測試】直接勝利", Vector2(32, 664), _on_direct_victory)
	win_btn.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	_button("結束回合", Vector2(232, 664), _on_end_turn)
	_button("重新開始", Vector2(432, 664), _restart_battle)
	var help := Label.new()
	help.text = "操作：點我方單位→藍格移動，或右側選單選行動。\n選技能後紅格=技能範圍、紫格=與移動重疊；\n點紅框目標施放，右鍵或 Esc 取消返回。\nMP：技能耗 MP（不足變灰），每回合回復上限10%。\n淺綠=草地（可點燃，燃燒3回合）；森林移動成本2、防禦+2（只燒命中格1回合）；岩石／水域不可通行。\n弓手射程2–3，治療0–2（含自己）。敵方快轉。"
	help.position = Vector2(830, 602)
	help.size = Vector2(430, 108)
	help.add_theme_font_size_override("font_size", 13)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(help)
	for n in get_children():
		ui_nodes.append(n)
	_refresh_info({})
	_rebuild_menu()

func _button(text: String, pos: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = Vector2(190, 40)
	b.pressed.connect(cb)
	add_child(b)
	return b

## 技能選單：普通攻擊／技能列表（MP 不足變灰）／待機；技能狀態多一個取消
func _rebuild_menu() -> void:
	for n in menu_nodes:
		n.queue_free()
	menu_nodes = []
	if selected.is_empty() or state not in ["move", "action", "skill"]:
		menu_label.text = ""
		return
	menu_label.text = "【%s】MP %d/%d — 選擇行動" % [selected["name"], selected["mp"], selected["max_mp"]]
	var y := 350
	var normal := _menu_button("普通攻擊（不耗 MP）", y, _on_normal_chosen)
	normal.disabled = state == "skill"
	y += 40
	for sid in selected["skills"]:
		var def: Dictionary = Rules.skill_def(sid)
		var b := _menu_button("%s　MP %d" % [def["name"], def["mp"]], y, _on_skill_chosen.bind(sid))
		b.disabled = not Rules.can_afford(selected, sid) or sid == current_skill
		b.tooltip_text = def["desc"]
		y += 40
	if state == "skill":
		_menu_button("取消（返回選單）", y, _cancel_skill)
		y += 40
	_menu_button("待機", y, _on_wait)

func _menu_button(text: String, y: int, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = Vector2(830, y)
	b.size = Vector2(400, 36)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 17)
	b.pressed.connect(cb)
	add_child(b)
	menu_nodes.append(b)
	return b

func _update_status(s: String) -> void:
	status_label.text = "第 %d 回合｜%s" % [turn, s]

func _refresh_info(u: Dictionary) -> void:
	if u.is_empty():
		info_label.text = "【我方】點單位看數值。
技能選單只列已實作技能；整裝可在城鎮調整。"
		return
	var t: Dictionary = Rules.terrain_at(map_rows, u["pos"])
	var skill_names: Array = []
	for sid in u["skills"]:
		skill_names.append(Rules.skill_def(sid)["name"])
	var status := ""
	if int(u.get("slow", 0)) > 0:
		status += "　移動-%d" % u["slow"]
	if u.get("taunted_by", null) != null:
		status += "　被挑釁"
	info_label.text = "%s（%s）%s\nHP %d/%d　MP %d/%d\n攻擊 %d　防禦 %d　移動 %d　射程 %d–%d\n技能：%s%s\n所在格：%s（防禦 +%d）" % [u["name"], u["job"], "【我方】" if u["team"] == "ally" else "【敵方】", u["hp"], u["max_hp"], u["mp"], u["max_mp"], u["atk"], u["def"], u["move"], u["min_range"], u["max_range"], "／".join(skill_names) if not skill_names.is_empty() else "（無）", status, t["name"], t["def"]]

func tile_center(p: Vector2i) -> Vector2:
	return ORIGIN + Vector2(p) * TILE + Vector2(TILE, TILE) / 2.0

func pixel_to_tile(px: Vector2) -> Vector2i:
	var rel := (px - ORIGIN) / TILE
	return Vector2i(floori(rel.x), floori(rel.y))

func unit_at(p: Vector2i) -> Dictionary:
	for u in units:
		if u["hp"] > 0 and u["pos"] == p:
			return u
	return {}

func _unhandled_input(event: InputEvent) -> void:
	if screen != "battle":
		return
	if state == "boss_pres":
		if (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed and event.keycode == KEY_SPACE):
			boss_pres_skip = true
		return
	if state == "presentation":
		if (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed and event.keycode == KEY_SPACE):
			_finish_presentation()
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_cancel_or_undo()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		_cancel_or_undo()
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var tile := pixel_to_tile(event.position)
	var s := Rules.map_size(map_rows)
	if tile.x < 0 or tile.y < 0 or tile.x >= s.x or tile.y >= s.y:
		return
	var clicked := unit_at(tile)
	if state == "select":
		if not clicked.is_empty():
			_refresh_info(clicked)
			if clicked["team"] == "ally" and not clicked["acted"]:
				_select(clicked)
	elif state == "move":
		if not clicked.is_empty() and clicked in targets:
			_ally_act(clicked, "")
		elif reachable.has(tile) and clicked.is_empty():
			_move_selected(tile)
		elif not clicked.is_empty():
			_refresh_info(clicked)
			if clicked["team"] == "ally" and not clicked["acted"] and clicked != selected:
				_select(clicked)
	elif state == "action":
		if not clicked.is_empty() and clicked in targets:
			_ally_act(clicked, "")
		elif not clicked.is_empty():
			_refresh_info(clicked)
	elif state == "skill":
		if not clicked.is_empty() and clicked in targets:
			_ally_act(clicked, current_skill)
		elif current_skill in ["taunt", "cross_heal"] and tile in skill_tiles_arr:
			_ally_act(selected, current_skill)
		elif not moved and reachable.has(tile) and clicked.is_empty():
			_move_selected(tile)
		elif not clicked.is_empty():
			_refresh_info(clicked)
			if not moved and clicked["team"] == "ally" and not clicked["acted"] and clicked != selected:
				_select(clicked)

func _select(u: Dictionary) -> void:
	selected = u
	moved = false
	origin_pos = u["pos"]
	current_skill = ""
	skill_tiles_arr = []
	reachable = Rules.move_range(map_rows, u, units)
	targets = Rules.action_targets(u, units)
	state = "move"
	_refresh_info(u)
	_update_status("%s：點藍格移動、點紅框原地%s，或右側選技能" % [u["name"], "治療" if u["healer"] else "攻擊"])
	_rebuild_menu()
	queue_redraw()

func _cancel_or_undo() -> void:
	# 右鍵/Esc：技能選擇中先取消技能；已移動未行動則還原移動；未移動則取消選取。
	# 已攻擊/行動的單位無法再選取，故不存在攻擊後還原。
	if state == "skill":
		_cancel_skill()
	elif moved and state == "action" and not selected.is_empty():
		selected["pos"] = origin_pos
		moved = false
		current_skill = ""
		skill_tiles_arr = []
		reachable = Rules.move_range(map_rows, selected, units)
		targets = Rules.action_targets(selected, units)
		state = "move"
		_update_status("%s：已還原移動，重新選擇位置" % selected["name"])
		_refresh_info(selected)
		_rebuild_menu()
		queue_redraw()
	elif state == "move":
		_deselect()

func _deselect() -> void:
	selected = {}
	reachable = {}
	targets = []
	current_skill = ""
	state = "select"
	_update_status("我方回合：點選我方單位")
	_rebuild_menu()
	queue_redraw()

func _move_selected(tile: Vector2i) -> void:
	selected["pos"] = tile
	moved = true
	reachable = {}
	if state == "skill":
		_recompute_skill()
		_update_status("%s：%s — 點紅框目標施放，或取消返回" % [selected["name"], Rules.skill_def(current_skill)["name"]])
	else:
		state = "action"
		targets = Rules.action_targets(selected, units)
		_update_status("%s：點紅框目標%s、右側選技能、待機，或右鍵還原移動" % [selected["name"], "治療" if selected["healer"] else "攻擊"])
	_refresh_info(selected)
	_rebuild_menu()
	queue_redraw()

func _on_normal_chosen() -> void:
	current_skill = ""
	skill_tiles_arr = []
	state = "action" if moved else "move"
	targets = Rules.action_targets(selected, units)
	_update_status("%s：普通攻擊 — 點紅框目標" % selected["name"])
	_rebuild_menu()
	queue_redraw()

func _on_skill_chosen(skill_id: String) -> void:
	if selected.is_empty() or not Rules.can_afford(selected, skill_id):
		return
	current_skill = skill_id
	state = "skill"
	_recompute_skill()
	var def: Dictionary = Rules.skill_def(skill_id)
	var hint := "點紅框目標施放"
	if skill_id in ["taunt", "cross_heal"]:
		hint = "點自身或紅格範圍施放"
	elif not moved:
		hint += "，或先點藍格移動"
	_update_status("%s：%s（MP %d）%s — %s；右鍵取消" % [selected["name"], def["name"], def["mp"], def["desc"], hint])
	_rebuild_menu()
	queue_redraw()

func _recompute_skill() -> void:
	skill_tiles_arr = Rules.skill_tiles(map_rows, selected, current_skill)
	targets = Rules.skill_targets(map_rows, selected, units, current_skill)

func _cancel_skill() -> void:
	current_skill = ""
	skill_tiles_arr = []
	state = "action" if moved else "move"
	targets = Rules.action_targets(selected, units)
	_update_status("%s：已取消，重新選擇行動" % selected["name"])
	_rebuild_menu()
	queue_redraw()

func _ally_act(target: Dictionary, skill_id: String) -> void:
	var amount := 0
	var heal := false
	var label := ""
	if skill_id == "":
		if selected["healer"]:
			amount = mini(Rules.heal_amount(selected), target["max_hp"] - target["hp"])
			heal = true
		else:
			amount = Rules.damage(map_rows, selected, target)
	elif skill_id in ["minor_heal", "heal", "cross_heal"]:
		amount = Rules.skill_heal_amount(selected, skill_id)
		heal = true
		label = Rules.skill_def(skill_id)["name"]
	elif skill_id == "taunt":
		label = "挑釁！"
	else:
		amount = Rules.skill_damage(map_rows, selected, target, skill_id)
		label = Rules.skill_def(skill_id)["name"]
	var pres_target := target
	if skill_id == "taunt" and target == selected and not targets.is_empty():
		pres_target = targets[0]
	pres = {"attacker": selected, "target": pres_target, "amount": amount, "heal": heal, "skill": skill_id, "label": label, "t": 0.0, "cast_target": target}
	state = "presentation"
	for n in ui_nodes:
		n.visible = false
	for n in menu_nodes:
		n.visible = false
	targets = []
	queue_redraw()

func _finish_presentation() -> void:
	if state != "presentation":
		return
	var target: Dictionary = pres["target"]
	if pres["skill"] != "":
		var result := Rules.apply_skill(map_rows, pres["attacker"], pres["cast_target"], units, pres["skill"])
		for e in result["effects"]:
			var col := Color(0.9, 0.2, 0.2)
			if e["kind"] == "heal":
				col = Color(0.2, 0.8, 0.3)
			elif e["kind"] == "status":
				col = Color(0.95, 0.75, 0.2)
			_add_floater(e["unit"]["pos"], e["text"], col)
		_update_status(result["message"])
	elif pres["heal"]:
		target["hp"] += pres["amount"]
		_add_floater(target["pos"], "+%d" % pres["amount"], Color(0.2, 0.8, 0.3))
	else:
		target["hp"] = maxi(0, target["hp"] - pres["amount"])
		_add_floater(target["pos"], "-%d" % pres["amount"], Color(0.9, 0.2, 0.2))
	pres = {}
	for n in ui_nodes:
		n.visible = true
	_finish_unit()

func _finish_unit() -> void:
	if not selected.is_empty():
		selected["acted"] = true
	selected = {}
	targets = []
	reachable = {}
	current_skill = ""
	skill_tiles_arr = []
	moved = false
	if _check_end():
		_rebuild_menu()
		return
	state = "select"
	var remaining := 0
	for u in units:
		if u["team"] == "ally" and u["hp"] > 0 and not u["acted"]:
			remaining += 1
	if remaining == 0:
		_enemy_phase()
	else:
		_update_status("我方回合：還有 %d 人可行動" % remaining)
	_rebuild_menu()
	queue_redraw()

func _on_wait() -> void:
	if state in ["move", "action", "skill"]:
		_finish_unit()

func _on_end_turn() -> void:
	if state in ["select", "move", "action", "skill"]:
		selected = {}
		reachable = {}
		targets = []
		current_skill = ""
		_rebuild_menu()
		_enemy_phase()

func _enemy_phase() -> void:
	state = "enemy"
	_rebuild_menu()
	_update_status("敵方回合（快轉）…")
	queue_redraw()
	await get_tree().create_timer(0.5).timeout
	for u in units:
		if u["team"] != "enemy" or u["hp"] <= 0:
			continue
		if state == "over":
			return
		var decision := Rules.enemy_decide(map_rows, u, units)
		u["pos"] = decision["move_to"]
		queue_redraw()
		await get_tree().create_timer(0.35).timeout
		if state == "over":
			return
		var target: Variant = decision["target"]
		if target != null and target["hp"] > 0:
			var dmg := Rules.damage(map_rows, u, target)
			if bool(u.get("boss", false)) and not bool(u.get("boss_used", false)):
				u["boss_used"] = true
				dmg = int(dmg * 1.5) + 2
				await _boss_presentation(u, target, dmg)
				if state == "over":
					return
			target["hp"] = maxi(0, target["hp"] - dmg)
			_add_floater(target["pos"], "-%d" % dmg, Color(0.9, 0.2, 0.2))
			_update_status("%s 攻擊 %s，造成 %d 傷害" % [u["name"], target["name"], dmg])
			queue_redraw()
			await get_tree().create_timer(0.45).timeout
		if _check_end():
			return
	turn += 1
	Rules.tick_statuses(units)
	for u in units:
		u["acted"] = false
		if u["hp"] > 0:
			Rules.regen_mp(u)
	state = "select"
	_update_status("我方回合：點選我方單位（MP 回復上限10%）")
	queue_redraw()

func _check_end() -> bool:
	var result := Rules.check_victory(units)
	if result == "":
		return false
	state = "over"
	_update_status("勝利！" if result == "win" else "敗北…")
	_show_end_buttons(result == "win")
	queue_redraw()
	return true

func _add_floater(tile: Vector2i, text: String, color: Color) -> void:
	floaters.append({"pos": tile_center(tile) + Vector2(0, -30), "text": text, "color": color, "t": 0.0})

func _process(delta: float) -> void:
	var dirty := false
	for f in floaters:
		f["t"] += delta
		f["pos"].y -= delta * 40.0
		dirty = true
	floaters = floaters.filter(func(f: Dictionary) -> bool: return f["t"] < 1.0)
	if state == "boss_pres":
		pres["t"] += delta
		dirty = true
	elif state == "presentation":
		pres["t"] += delta
		dirty = true
		if pres["t"] >= 2.4:
			_finish_presentation()
	if dirty:
		queue_redraw()

func _draw() -> void:
	if screen != "battle":
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.16, 0.18, 0.28))
		draw_rect(Rect2(0, 560, 1280, 160), Color(0.24, 0.30, 0.24))
		return
	var s := Rules.map_size(map_rows)
	for y in range(s.y):
		for x in range(s.x):
			var ch := String(map_rows[y])[x]
			var rect := Rect2(ORIGIN + Vector2(x, y) * TILE, Vector2(TILE, TILE))
			draw_rect(rect, TERRAIN_COLORS[ch])
			draw_rect(rect, Color(0, 0, 0, 0.25), false, 1.0)
			if ch == "F":
				draw_circle(rect.get_center() + Vector2(-10, 6), 13, Color(0.20, 0.42, 0.22))
				draw_circle(rect.get_center() + Vector2(11, -4), 15, Color(0.25, 0.48, 0.26))
			elif ch == "G":
				draw_circle(rect.get_center() + Vector2(-9, 8), 7, Color(0.45, 0.65, 0.30))
				draw_circle(rect.get_center() + Vector2(9, 2), 8, Color(0.50, 0.70, 0.33))
			elif ch == "R":
				draw_circle(rect.get_center(), 20, Color(0.55, 0.52, 0.50))
	for p in burning.keys():
		var brect := Rect2(ORIGIN + Vector2(p) * TILE, Vector2(TILE, TILE))
		draw_rect(brect, Color(1.0, 0.45, 0.10, 0.45))
		draw_string(font, brect.position + Vector2(4, 18), "燃%d" % int(burning[p]["turns"]), HORIZONTAL_ALIGNMENT_LEFT, 56, 14, Color(0.45, 0.12, 0.0))
	var attack_tiles: Array = []
	if state == "skill" and not selected.is_empty():
		attack_tiles = skill_tiles_arr
	elif state in ["move", "action"] and not selected.is_empty():
		attack_tiles = Rules.range_tiles(map_rows, selected["pos"], Rules.effective_min_range(selected), selected["max_range"])
	for p in reachable.keys():
		var col := Color(0.55, 0.3, 0.9, 0.55) if p in attack_tiles else Color(0.3, 0.5, 1.0, 0.45)
		draw_rect(Rect2(ORIGIN + Vector2(p) * TILE, Vector2(TILE, TILE)), col)
	for p in attack_tiles:
		if not reachable.has(p):
			draw_rect(Rect2(ORIGIN + Vector2(p) * TILE, Vector2(TILE, TILE)), Color(1.0, 0.3, 0.3, 0.30))
	for u in units:
		if u["hp"] <= 0:
			continue
		var c := tile_center(u["pos"])
		var col: Color = u["color"]
		if u["team"] == "ally" and u["acted"]:
			col = col.lerp(Color.GRAY, 0.65)
		draw_circle(c, 24, col)
		draw_arc(c, 24, 0, TAU, 32, Color.WHITE if u == selected else Color(0, 0, 0, 0.6), 3.0)
		draw_string(font, c + Vector2(-24, 6), String(u["name"]).substr(0, 1), HORIZONTAL_ALIGNMENT_CENTER, 48, 20, Color.WHITE)
		draw_string(font, c + Vector2(-32, 50), u["name"], HORIZONTAL_ALIGNMENT_CENTER, 64, 13, Color(0.1, 0.1, 0.1))
		var bar := Rect2(c + Vector2(-24, -38), Vector2(48, 7))
		draw_rect(bar, Color(0.2, 0.2, 0.2))
		draw_rect(Rect2(bar.position, Vector2(48.0 * u["hp"] / u["max_hp"], 7)), Color(0.3, 0.85, 0.35))
		var mp_bar := Rect2(c + Vector2(-24, -30), Vector2(48, 5))
		draw_rect(mp_bar, Color(0.2, 0.2, 0.2))
		if u["max_mp"] > 0:
			draw_rect(Rect2(mp_bar.position, Vector2(48.0 * u["mp"] / u["max_mp"], 5)), Color(0.3, 0.55, 1.0))
	for u in targets:
		draw_rect(Rect2(ORIGIN + Vector2(u["pos"]) * TILE, Vector2(TILE, TILE)), Color(1, 0, 0), false, 3.0)
	for f in floaters:
		draw_string(font, f["pos"] + Vector2(-60, 0), f["text"], HORIZONTAL_ALIGNMENT_CENTER, 120, 24, f["color"])
	if state in ["presentation", "boss_pres"]:
		_draw_presentation()
	if state == "over":
		draw_rect(Rect2(0, 300, 1280, 120), Color(0, 0, 0, 0.65))
		var won := Rules.check_victory(units) == "win"
		draw_string(font, Vector2(440, 365), "勝利！" if won else "敗北…", HORIZONTAL_ALIGNMENT_CENTER, 400, 48, Color(1, 0.9, 0.4))
		draw_string(font, Vector2(440, 400), "點下方按鈕繼續", HORIZONTAL_ALIGNMENT_CENTER, 400, 20, Color.WHITE)

func _draw_presentation() -> void:
	var t: float = pres["t"]
	var atk: Dictionary = pres["attacker"]
	var tgt: Dictionary = pres["target"]
	draw_rect(Rect2(0, 0, 1280, 720), Color(0.12, 0.14, 0.25))
	draw_rect(Rect2(0, 520, 1280, 200), Color(0.30, 0.35, 0.28))
	var slide := clampf(t / 0.5, 0.0, 1.0)
	var lunge := 0.0
	if t > 0.7 and t < 1.1:
		lunge = sin((t - 0.7) / 0.4 * PI) * 90.0
	var ax := lerpf(-160.0, 330.0, slide) + lunge
	var shake := 0.0
	if t > 0.9 and t < 1.4:
		shake = sin(t * 60.0) * 8.0
	var tx := 880.0 + shake
	_draw_big_figure(Vector2(ax, 300), atk["color"], atk["name"] + "（" + atk["job"] + "）", false)
	_draw_big_figure(Vector2(tx, 300), tgt["color"], tgt["name"] + "（" + tgt["job"] + "）", true)
	if t > 0.9:
		var label: String = pres.get("label", "")
		if pres["amount"] > 0:
			label = (label + " " if label != "" else "") + (("+%d HP" % pres["amount"]) if pres["heal"] else ("%d 傷害！" % pres["amount"]))
		draw_string(font, Vector2(tx - 200, 170), label, HORIZONTAL_ALIGNMENT_CENTER, 400, 38, Color(0.4, 1.0, 0.5) if pres["heal"] else Color(1.0, 0.85, 0.3))
	draw_string(font, Vector2(440, 680), "點擊或按空白鍵跳過", HORIZONTAL_ALIGNMENT_CENTER, 400, 18, Color(1, 1, 1, 0.7))

func _draw_big_figure(center: Vector2, color: Color, label: String, flip: bool) -> void:
	var dir := -1.0 if flip else 1.0
	draw_circle(center + Vector2(0, -110), 42, Color(0.96, 0.80, 0.65))
	draw_rect(Rect2(center + Vector2(-48, -68), Vector2(96, 150)), color)
	var weapon_x := center.x + dir * 40.0 + minf(0.0, dir * 90.0)
	draw_rect(Rect2(Vector2(weapon_x, center.y - 50), Vector2(90, 16)), Color(0.75, 0.75, 0.80))
	draw_rect(Rect2(center + Vector2(-44, 82), Vector2(34, 110)), color.darkened(0.3))
	draw_rect(Rect2(center + Vector2(10, 82), Vector2(34, 110)), color.darkened(0.3))
	draw_string(font, center + Vector2(-150, 235), label, HORIZONTAL_ALIGNMENT_CENTER, 300, 24, Color.WHITE)

# ===== 小階段一畫面流程 =====

func _set_battle_ui_visible(v: bool) -> void:
	for n in ui_nodes:
		n.visible = v
	for n in menu_nodes:
		n.visible = v

func _clear_screen() -> void:
	for n in screen_nodes:
		n.queue_free()
	screen_nodes = []
	for n in end_nodes:
		n.queue_free()
	end_nodes = []

func _screen_label(text: String, pos: Vector2, size_px: int, width: float = 1000.0) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = Vector2(width, 400)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", Color.WHITE)
	add_child(l)
	screen_nodes.append(l)
	return l

func _screen_button(text: String, pos: Vector2, cb: Callable, disabled: bool = false, w: float = 360.0) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = Vector2(w, 52)
	b.disabled = disabled
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(cb)
	add_child(b)
	screen_nodes.append(b)
	return b

func _show_title() -> void:
	screen = "title"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label("最強冒險團對抗賽", Vector2(340, 150), 56)
	_screen_label("王國建國千年慶典・最強冒險團對抗賽\n原團隊 4 人，還缺 2 人才達參賽名額。", Vector2(440, 240), 22, 600)
	_screen_button("新遊戲", Vector2(460, 360), _start_new_game)
	_screen_button("讀取存檔", Vector2(460, 430), func() -> void: _show_save_load(false))
	queue_redraw()

func _start_new_game() -> void:
	party = []
	for base in Flow.ORIGINAL_TEAM:
		party.append(Data.make_member(base))
	# 原團隊起始代表技能與奇幻特殊品（起始道具已定；特殊品計入持有量）
	party[0]["skills"] = ["劍士_1", "治療師_1"]
	party[0]["items"].append("wind_boots")
	party[1]["skills"] = ["重裝_1", "重裝_3"]
	party[1]["items"].append("magic_spring")
	party[2]["skills"] = ["弓手_3", "弓手_2"]
	party[2]["items"].append("poison_arrow")
	party[3]["skills"] = ["治療師_3", "治療師_5"]
	party[3]["items"] = ["apprentice_heal_staff", "amulet", "mana_stone"]
	inventory = {"wind_boots": 1, "magic_spring": 1, "poison_arrow": 1, "mana_stone": 1, "amulet": 1}
	chosen = []
	schedule = []
	actions_left = 4
	recruit_done = false
	round_idx = 0
	side_done = false
	deployed = []
	pre_battle = {}
	town_entered = false
	town_msg = ""
	candidates = Flow.draw_candidates(rng)
	_show_recruit()

func _show_recruit() -> void:
	screen = "recruit"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label("開頭招募：選 2 位加入（可無限刷新）", Vector2(180, 60), 34)
	_screen_label("已選 %d／2　點卡片勾選或取消；未選者之後城鎮招募仍可能出現。" % chosen.size(), Vector2(180, 115), 19)
	var colors := [Color(0.30, 0.45, 0.85), Color(0.80, 0.45, 0.30), Color(0.35, 0.70, 0.45)]
	for i in range(candidates.size()):
		var c: Dictionary = candidates[i]
		var x := 110 + i * 370
		var card := Button.new()
		card.position = Vector2(x, 180)
		card.size = Vector2(330, 300)
		card.add_theme_font_size_override("font_size", 20)
		var mark := "【已選】\n" if c["name"] in chosen else ""
		card.text = "%s%s\n%s・%s\n\n%s" % [mark, c["name"], c["branch"], c["job"], c["bg"]]
		card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var sb := StyleBoxFlat.new()
		sb.bg_color = colors[i].darkened(0.25) if c["name"] in chosen else colors[i].darkened(0.55)
		sb.set_corner_radius_all(12)
		sb.set_border_width_all(4 if c["name"] in chosen else 1)
		sb.border_color = Color(1, 0.9, 0.4)
		card.add_theme_stylebox_override("normal", sb)
		card.add_theme_stylebox_override("hover", sb)
		card.add_theme_stylebox_override("pressed", sb)
		card.pressed.connect(_toggle_candidate.bind(c["name"]))
		add_child(card)
		screen_nodes.append(card)
	_screen_button("換一批（無限刷新）", Vector2(180, 540), func() -> void:
		candidates = Flow.draw_candidates(rng)
		_show_recruit())
	_screen_button("確定加入（%d／2）" % chosen.size(), Vector2(740, 540), _confirm_recruit, chosen.size() != 2)
	queue_redraw()

func _toggle_candidate(nm: String) -> void:
	if nm in chosen:
		chosen.erase(nm)
	elif chosen.size() < 2:
		chosen.append(nm)
	_show_recruit()

func _confirm_recruit() -> void:
	for c in Flow.RECRUIT_POOL:
		if c["name"] in chosen:
			party.append(Data.make_member(c))
	deployed = []
	for m in party:
		deployed.append(m["name"])
	_show_battle_intro()

func _party_lines() -> String:
	var names: Array = []
	for m in party:
		var st := Data.member_stats(m)
		var hp_txt := "HP %d/%d" % [int(st["hp"]) if int(m["cur_hp"]) < 0 else int(m["cur_hp"]), int(st["hp"])]
		names.append("%s%s（%s・%s）Lv%d（距下一級%d） %s" % ["●" if m["name"] in deployed else "　", m["name"], m["branch"], m["job"], m["level"], Data.exp_to_next(m), hp_txt])
	return "\n".join(names)

func _show_battle_intro() -> void:
	screen = "battle_intro"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label("教學戰：擂台", Vector2(180, 80), 38)
	_screen_label("對手：新手教官隊，隊長雷蒙（劍士）。\n我方 6 人出戰（新成員一同上場）。\n戰敗可重打，不扣任何資源。\n\n隊伍 %d 人：\n%s" % [party.size(), _party_lines()], Vector2(180, 160), 22, 900)
	_screen_button("開始戰鬥", Vector2(460, 560), func() -> void: _start_battle("tutorial"))
	queue_redraw()

func _start_battle(kind: String) -> void:
	battle_kind = kind
	if kind == "tutorial":
		map_rows = MAP_TUTORIAL
	elif kind == "outside_plains":
		map_rows = MAP_PLAINS
	elif kind == "main":
		map_rows = VENUE_MAPS[schedule[round_idx]["venue"]]
	else:
		map_rows = MAP_CAVE
	screen = "battle"
	burning = {}
	battle_resolved = false
	_clear_screen()
	_make_units()
	turn = 1
	state = "select"
	selected = {}
	_set_battle_ui_visible(true)
	_refresh_info({})
	_rebuild_menu()
	var title := "教學戰" if kind == "tutorial" else ("外出・平原" if kind == "outside_plains" else ("外出・洞窟" if kind == "outside_cave" else "%s・%s（%s）" % [schedule[round_idx]["venue"], schedule[round_idx]["team"], schedule[round_idx]["style"]]))
	(ui_nodes[0] as Label).text = "最強冒險團對抗賽 — " + title
	_update_status("%s：點選我方單位（藍格移動、紅格攻擊範圍、右鍵還原移動）" % title)
	queue_redraw()

func _restart_battle() -> void:
	if screen == "battle" and battle_kind == "tutorial":
		_start_battle("tutorial")

func _resolve_battle(won: bool) -> void:
	if battle_resolved:
		return
	battle_resolved = true
	var exp_gain := 0
	if won:
		exp_gain = Data.battle_exp(battle_kind, round_idx)
	var is_outside := battle_kind.begins_with("outside")
	if won:
		drop_kind = battle_kind
		drop_round = round_idx
	var catchup_names: Array = []
	var leveled: Array = []
	for u in units:
		if u["team"] != "ally":
			continue
		for m in party:
			if m["name"] == u["member_name"]:
				# 倒地戰後復活；外出傷害累積（至少留1），教學戰後進城鎮恢復
				m["cur_hp"] = maxi(1, int(u["hp"]))
				var member_gain := Data.catchup_amount(m, party, exp_gain) if is_outside else exp_gain
				if is_outside and member_gain > exp_gain:
					catchup_names.append(m["name"])
				if exp_gain > 0 and Data.gain_exp(m, member_gain):
					leveled.append(m["name"])
	if won:
		town_msg = "戰鬥勝利，出場者經驗 +%d。" % exp_gain
		if not catchup_names.is_empty():
			town_msg += "追趕加成×1.5：" + "、".join(catchup_names) + "。"
		if not leveled.is_empty():
			town_msg += "升級：" + "、".join(leveled)
	elif battle_kind == "main":
		town_msg = "主戰鬥敗北，回到戰前狀態，可重新選人整裝再戰。"
	elif battle_kind != "tutorial":
		town_msg = "外出敗北，傷害保留（訓練或進城鎮休息可恢復）。"
	if won and battle_kind == "main":
		round_idx += 1
		actions_left = 4
		recruit_done = false
		_recover_party()
		town_msg += "賽程推進，城鎮新一輪停留（行動重置 4 次）。"
		if round_idx >= schedule.size():
			town_msg += "決賽勝利，奪得最強冒險團！"
		_save_slot(3)

func _show_end_buttons(won: bool) -> void:
	_resolve_battle(won)
	for n in end_nodes:
		n.queue_free()
	end_nodes = []
	var b := Button.new()
	if battle_kind == "tutorial" and not won:
		b.text = "重打教學戰"
		b.pressed.connect(func() -> void: _start_battle("tutorial"))
	elif battle_kind == "main" and not won:
		b.text = "回戰前重新選人"
		b.pressed.connect(func() -> void:
			_apply_state(pre_battle)
			_show_deploy())
	elif won:
		var spec := Data.drop_spec(battle_kind)
		b.text = "領取掉落（%d選%d）" % [int(spec["choices"]), int(spec["picks"])]
		b.pressed.connect(_show_drops)
	else:
		b.text = "回城鎮"
		b.pressed.connect(_show_town)
	b.position = Vector2(460, 450)
	b.size = Vector2(360, 56)
	b.add_theme_font_size_override("font_size", 22)
	add_child(b)
	end_nodes.append(b)

func _show_schedule() -> void:
	screen = "schedule"
	if schedule.is_empty():
		schedule = Flow.make_schedule(rng)
	_clear_screen()
	_set_battle_ui_visible(false)
	var lines: Array = ["完整賽程（場地＋對手風格，不公布完整編成）：", ""]
	for m in schedule:
		var label := "決賽" if m["final"] else "第 %d 輪" % m["round"]
		var mark := "✓完成" if int(m["round"]) - 1 < round_idx else ("←下一場" if int(m["round"]) - 1 == round_idx else "")
		lines.append("%s　場地：%s　對手：%s（%s，隊長 %s）%s" % [label, m["venue"], m["team"], m["style"], m["captain"], mark])
	lines.append("")
	if round_idx < schedule.size():
		lines.append(Flow.next_match_advice(schedule[round_idx]))
	else:
		lines.append("賽程全部完成，最強冒險團誕生！")
	_screen_label("賽程公告", Vector2(180, 60), 38)
	_screen_label("\n".join(lines), Vector2(180, 140), 22, 980)
	_screen_button("前往城鎮" if not town_entered else "回城鎮", Vector2(400, 560), _show_town, false, 480)
	queue_redraw()

func _recover_party() -> void:
	for m in party:
		m["cur_hp"] = -1

func _show_town() -> void:
	screen = "town"
	if not town_entered:
		town_entered = true
		_recover_party()
	_clear_screen()
	_set_battle_ui_visible(false)
	var next_txt := "賽程全部完成，奪冠！"
	if round_idx < schedule.size():
		var next_m: Dictionary = schedule[round_idx]
		next_txt = "下一場：%s・%s（%s，隊長 %s）" % [next_m["venue"], next_m["team"], next_m["style"], next_m["captain"]]
	_screen_label("城鎮", Vector2(180, 40), 38)
	_screen_label("剩餘行動：%d 次　%s\n%s" % [actions_left, next_txt, town_msg], Vector2(180, 95), 20, 980)
	if round_idx < schedule.size():
		_screen_label(Flow.next_match_advice(schedule[round_idx]), Vector2(700, 168), 16, 500)
	_screen_label("隊伍 %d 人（●=出戰6人）：\n%s" % [party.size(), _party_lines()], Vector2(700, 245), 19, 500)
	_screen_button("隊伍整裝（不扣行動）", Vector2(180, 180), _show_loadout, false, 420)
	_screen_button("招募（不扣行動）" + ("（本次已用）" if recruit_done else ""), Vector2(180, 242), _show_town_recruit, recruit_done, 420)
	_screen_button("神殿・經驗轉移（不扣行動）", Vector2(180, 304), _show_temple, false, 420)
	_screen_button("訓練（行動 -1）", Vector2(180, 366), _show_training, actions_left <= 0, 420)
	_screen_button("外出戰鬥（行動 -1）", Vector2(180, 428), _show_outside_select, actions_left <= 0, 420)
	_screen_button("支線事件（行動 -1）" + ("（奧蘭多已加入）" if side_done else "：酒館的退休劍聖"), Vector2(180, 490), _show_side, side_done or actions_left <= 0, 420)
	_screen_button("出發・選人出戰（固定6人）", Vector2(180, 552), _show_deploy, round_idx >= schedule.size(), 420)
	_screen_button("賽程與建議", Vector2(700, 500), _show_schedule, false, 300)
	_screen_button("存檔／讀檔（不扣行動）", Vector2(700, 562), func() -> void: _show_save_load(true), false, 300)
	queue_redraw()

func _small_button(text: String, pos: Vector2, cb: Callable, disabled: bool = false, w: float = 220.0) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = Vector2(w, 26)
	b.disabled = disabled
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(cb)
	add_child(b)
	screen_nodes.append(b)
	return b

# ===== 整裝 =====

func _show_loadout() -> void:
	screen = "loadout"
	_clear_screen()
	_set_battle_ui_visible(false)
	loadout_idx = clampi(loadout_idx, 0, party.size() - 1)
	var m: Dictionary = party[loadout_idx]
	var job: Dictionary = Data.JOBS[m["job"]]
	_screen_label("隊伍整裝（轉職／技能／道具，不扣行動）", Vector2(40, 16), 26)
	for i in range(party.size()):
		_small_button(("●" if i == loadout_idx else "") + party[i]["name"], Vector2(40 + i * 110, 56), func() -> void:
			loadout_idx = i
			_show_loadout(), false, 104)
	var st := Data.member_stats(m)
	_screen_label("%s（%s）Lv%d 經驗%d（距下一級%d）\n職業：%s（技能格%d／道具格%d）\nHP%d 攻%d 防%d 移%d 射程%d-%d MP%d\n點已裝備可卸下；灰字為不可裝原因。\n戰鬥只列已實作技能效果。" % [m["name"], m["branch"], m["level"], m["exp"], Data.exp_to_next(m), m["job"], job["skill_slots"], job["item_slots"], st["hp"], st["atk"], st["def"], st["move"], st["rmin"], st["rmax"], st["mp"]], Vector2(40, 96), 16, 290)
	_screen_label("轉職（支線內%s）：" % ("；洛恩三系" if m["name"] == "洛恩" else ""), Vector2(40, 250), 16, 290)
	var jobs := Data.allowed_jobs(m)
	for i in range(jobs.size()):
		var jb: String = jobs[i]
		_small_button(("●" if jb == m["job"] else "") + jb, Vector2(40 + (i % 3) * 100, 282 + (i / 3) * 32), func() -> void:
			m["job"] = jb
			Data.cleanup_loadout(m)
			_show_loadout(), jb == m["job"], 94)
	# 技能：本職業專精＋全通用，兩欄
	_screen_label("技能 %d/%d（1-2階通用、3-7階專精、等級解鎖）" % [m["skills"].size(), job["skill_slots"]], Vector2(350, 96), 16, 460)
	var avail: Array = []
	for s in Data.skill_catalog():
		if int(s["tier"]) <= 2 or s["job"] == m["job"]:
			avail.append(s)
	avail.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (a["job"] == m["job"]) != (b["job"] == m["job"]):
			return a["job"] == m["job"]
		return int(a["tier"]) < int(b["tier"]))
	for i in range(avail.size()):
		var s: Dictionary = avail[i]
		var equipped: bool = s["id"] in m["skills"]
		var reason := "" if equipped else Data.can_equip_skill(m, s)
		var txt := "%s%s %d階 MP%d%s" % ["●" if equipped else "", s["name"], s["tier"], s["mp"], ("（" + reason + "）") if reason != "" else ""]
		_small_button(txt, Vector2(350 + (i % 2) * 232, 126 + (i / 2) * 29), func() -> void:
			if equipped:
				m["skills"].erase(s["id"])
			else:
				m["skills"].append(s["id"])
			_show_loadout(), reason != "", 226)
	# 道具：基礎＋持有
	_screen_label("道具 %d/%d（一武一防、支線限制）" % [m["items"].size(), job["item_slots"]], Vector2(850, 96), 16, 400)
	var item_ids: Array = []
	for iid in Data.BASIC_ITEMS:
		item_ids.append(iid)
	for iid in inventory.keys():
		if iid not in item_ids and int(inventory[iid]) > 0:
			item_ids.append(iid)
	for i in range(item_ids.size()):
		var it := Data.item_by_id(item_ids[i])
		var equipped2: bool = it["id"] in m["items"]
		var reason2 := "" if equipped2 else Data.can_equip_item(m, it, inventory, party)
		var owned := "基礎" if it["basic"] else "持有%d" % int(inventory.get(it["id"], 0))
		var kind_name: String = {"weapon": "武器", "armor": "防具", "special": "特殊品", "tool": "工具"}[it["kind"]]
		var txt2 := "%s%s（%s・%s）%s" % ["●" if equipped2 else "", it["name"], kind_name, owned, ("（" + reason2 + "）") if reason2 != "" else ""]
		var item_btn := _small_button(txt2, Vector2(850, 126 + i * 29), func() -> void:
			if equipped2:
				m["items"].erase(it["id"])
			else:
				m["items"].append(it["id"])
			_show_loadout(), reason2 != "", 400)
		if it.get("note", "") != "":
			item_btn.tooltip_text = it["note"]
	_screen_button("回城鎮", Vector2(40, 620), _show_town, false, 240)
	queue_redraw()

# ===== 城鎮招募 =====

func _show_town_recruit() -> void:
	screen = "town_recruit"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label("招募（不扣行動；本次停留一次）", Vector2(180, 60), 32)
	if recruit_done:
		_screen_label("本次停留已招募或拒絕過，下次停留再來。", Vector2(180, 140), 20)
	elif town_candidate.is_empty():
		_screen_label("先選支線，系統隨機一位該支線候選；可拒絕，拒絕後本次不刷新。", Vector2(180, 140), 20, 900)
		for i in range(Data.BRANCHES.size()):
			var br: String = Data.BRANCHES[i]
			_screen_button(br, Vector2(180 + i * 300, 240), func() -> void:
				var names: Array = []
				for m in party:
					names.append(m["name"])
				town_candidate = Data.draw_recruit(rng, br, names)
				if town_candidate.is_empty():
					town_msg = "%s支線已無可招募者。" % br
					recruit_done = true
					_show_town()
				else:
					_show_town_recruit(), false, 260)
	else:
		var c := town_candidate
		_screen_label("候選：%s（%s・%s）\n%s\n自帶基礎武器＋防具。" % [c["name"], c["branch"], c["job"], c["bg"]], Vector2(180, 160), 24, 900)
		_screen_button("接受加入", Vector2(180, 360), func() -> void:
			party.append(Data.make_member(town_candidate))
			town_msg = "%s 加入隊伍（隊伍 %d 人）。" % [town_candidate["name"], party.size()]
			town_candidate = {}
			recruit_done = true
			_show_town())
		_screen_button("拒絕（本次不刷新）", Vector2(620, 360), func() -> void:
			town_msg = "拒絕了 %s，本次停留不再招募。" % town_candidate["name"]
			town_candidate = {}
			recruit_done = true
			_show_town())
	_screen_button("回城鎮", Vector2(180, 560), _show_town)
	queue_redraw()

# ===== 神殿 =====

func _show_temple() -> void:
	screen = "temple"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label("神殿・經驗轉移（80%、損失上限約一級、來源回初始、不限次數、不扣行動）", Vector2(120, 40), 28)
	_screen_label("來源（經驗被抽走）：", Vector2(120, 100), 19)
	_screen_label("目標（得到 80%，損失最多約一級）：", Vector2(680, 100), 19)
	for i in range(party.size()):
		var m: Dictionary = party[i]
		_small_button("%s%s Lv%d 經驗%d（距下一級%d）" % ["●" if i == temple_src else "", m["name"], m["level"], m["exp"], Data.exp_to_next(m)], Vector2(120, 140 + i * 34), func() -> void:
			temple_src = i
			_show_temple(), false, 420)
		_small_button("%s%s Lv%d 經驗%d（距下一級%d）" % ["●" if i == temple_tgt else "", m["name"], m["level"], m["exp"], Data.exp_to_next(m)], Vector2(680, 140 + i * 34), func() -> void:
			temple_tgt = i
			_show_temple(), false, 420)
	var preview := "選來源與目標後預覽。"
	var can := temple_src >= 0 and temple_tgt >= 0 and temple_src != temple_tgt and int(party[temple_src]["exp"]) > 0
	if temple_src >= 0 and temple_tgt >= 0 and temple_src != temple_tgt:
		var src: Dictionary = party[temple_src]
		var tgt: Dictionary = party[temple_tgt]
		var gain := Data.temple_gain(int(src["exp"]))
		preview = "%s 經驗 %d → 回初始 Lv1；%s 得到 %d，經驗 %d→%d（Lv%d→Lv%d）；損失 %d。" % [src["name"], src["exp"], tgt["name"], gain, tgt["exp"], int(tgt["exp"]) + gain, tgt["level"], Data.level_from_exp(int(tgt["exp"]) + gain), int(src["exp"]) - gain]
	_screen_label(preview, Vector2(120, 460), 20, 1000)
	_screen_button("確認轉移", Vector2(120, 540), func() -> void:
		var gain := Data.temple_transfer(party[temple_src], party[temple_tgt])
		town_msg = "神殿轉移完成：%s 得到經驗 %d。" % [party[temple_tgt]["name"], gain]
		temple_src = -1
		temple_tgt = -1
		_show_town(), not can)
	_screen_button("回城鎮", Vector2(620, 540), _show_town)
	queue_redraw()

# ===== 訓練 =====

func _show_training() -> void:
	screen = "training"
	_clear_screen()
	_set_battle_ui_visible(false)
	# 清掉失效索引；首次進入預選前3人，方便直接確認
	train_selected = train_selected.filter(func(i): return int(i) >= 0 and int(i) < party.size())
	if train_selected.is_empty():
		for i in range(mini(3, party.size())):
			train_selected.append(i)
	var count := train_selected.size()
	var pool := Data.train_pool_exp(round_idx)
	var base := Data.train_exp(round_idx, count)
	_screen_label("訓練（行動 -1；經驗較多、無道具、自動恢復）", Vector2(140, 40), 30)
	_screen_label("勾選訓練對象（全隊可勾）：已選 %d 人，經驗池 %d，每人 +%d（%d%%），低於平均等級追趕×1.5。剩餘行動 %d。" % [count, pool, base, int(round(Data.train_share(count) * 100.0)), actions_left], Vector2(140, 95), 19, 1040)
	for i in range(party.size()):
		var m: Dictionary = party[i]
		var picked: bool = i in train_selected
		var amount := Data.catchup_amount(m, party, base) if picked else 0
		var bonus := "（追趕×1.5）" if picked and amount > base else ""
		var row_txt := "%s%s Lv%d（距下一級%d）" % ["○", m["name"], m["level"], Data.exp_to_next(m)]
		if picked:
			var pv := Data.training_preview(m, amount)
			var tier_txt := "  %d階技能開放！" % int(pv["new_tier"]) if int(pv["new_tier"]) > 0 else ""
			row_txt = "●%s Lv%d→%d%s +%d%s（距下一級%d）" % [m["name"], m["level"], pv["level"], tier_txt, amount, bonus, pv["to_next"]]
		_small_button(row_txt, Vector2(140 + (i % 2) * 520, 150 + (i / 2) * 38), func() -> void:
			if i in train_selected:
				train_selected.erase(i)
			else:
				train_selected.append(i)
			_show_training(), false, 500)
	var confirm_y := 170 + int(ceil(float(party.size()) / 2.0)) * 38
	_screen_button("開始訓練（%d 人，每人 +%d）" % [count, base], Vector2(140, confirm_y), func() -> void:
		actions_left -= 1
		var amounts := {}
		for i in train_selected:
			amounts[i] = Data.catchup_amount(party[i], party, base)
		var names: Array = []
		var boosted: Array = []
		for i in train_selected:
			var up := Data.gain_exp(party[i], amounts[i])
			names.append(party[i]["name"] + ("（升級！）" if up else ""))
			if amounts[i] > base:
				boosted.append(party[i]["name"])
		_recover_party()
		town_msg = "訓練完成：%s 每人經驗 +%d" % ["、".join(names), base]
		if not boosted.is_empty():
			town_msg += "，追趕加成×1.5：" + "、".join(boosted)
		town_msg += "，全隊恢復。"
		_show_town(), actions_left <= 0 or count == 0, 520)
	_screen_button("回城鎮（不扣行動）", Vector2(720, confirm_y), _show_town, false, 320)
	queue_redraw()

# ===== 外出與掉落 =====

func _show_outside_select() -> void:
	screen = "outside_select"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label("外出戰鬥（行動 -1；上場者經驗 +%d、低於隊伍平均等級者追趕加成×1.5、勝利掉落5選3、傷害累積）" % Data.outside_exp(round_idx), Vector2(140, 60), 24, 1100)
	_screen_label("連續外出不自動恢復；訓練可恢復。出戰名單見選人出戰（固定6人）。剩餘行動 %d。" % actions_left, Vector2(140, 130), 20, 1000)
	_screen_button("平原（盜匪）", Vector2(180, 240), func() -> void:
		actions_left -= 1
		_start_battle("outside_plains"), actions_left <= 0)
	_screen_button("洞窟", Vector2(620, 240), func() -> void:
		actions_left -= 1
		_start_battle("outside_cave"), actions_left <= 0)
	_screen_button("回城鎮（不扣行動）", Vector2(180, 420), _show_town)
	queue_redraw()

func _show_drops() -> void:
	screen = "drops"
	_clear_screen()
	_set_battle_ui_visible(false)
	var spec := Data.drop_spec(drop_kind)
	drop_picks = int(spec["picks"])
	drop_next = "schedule" if drop_kind == "tutorial" else "town"
	# 章節池依來源輪次開放；抽選優先未持有種類、持有滿2件不掉、基礎不進池
	drop_choices = Data.draw_drops(rng, inventory, Data.drop_open_pool(drop_kind, drop_round), int(spec["choices"]))
	drop_selected = []
	_render_drops()

func _render_drops() -> void:
	_clear_screen()
	var need := mini(drop_picks, drop_choices.size())
	_screen_label("掉落%d選%d（勾選 %d 件後確認）　已收集 %d／%d 種" % [drop_choices.size(), need, need, Data.collected_kinds(inventory), Data.ITEMS.size()], Vector2(140, 60), 32, 1100)
	if drop_choices.is_empty():
		_screen_label("已開放池道具皆已持有滿 2 件，本次無掉落。", Vector2(180, 180), 22)
		_screen_button("查看賽程公告" if drop_next == "schedule" else "回城鎮", Vector2(460, 360), _after_drops)
	else:
		_screen_label("已選 %d／%d　優先出現未持有種類（標示「新」）。" % [drop_selected.size(), need], Vector2(140, 115), 20, 1000)
		for i in range(drop_choices.size()):
			var it := Data.item_by_id(drop_choices[i])
			var owned := int(inventory.get(it["id"], 0))
			var mark := "【已選】" if it["id"] in drop_selected else ""
			var new_mark := "（新）" if owned == 0 else "持有%d" % owned
			var pos := Vector2(140 + (i % 3) * 370, 180 + (i / 3) * 110)
			_screen_button("%s%s%s・%s・限%s" % [mark, it["name"], new_mark, {"weapon": "武器", "armor": "防具", "special": "特殊品", "tool": "工具"}[it["kind"]], it["limit"]], pos, _toggle_drop.bind(it["id"]), false, 340)
		_screen_button("確認帶走（%d／%d）" % [drop_selected.size(), need], Vector2(460, 470), _confirm_drops, drop_selected.size() != need, 360)
	queue_redraw()

func _toggle_drop(id: String) -> void:
	if id in drop_selected:
		drop_selected.erase(id)
	elif drop_selected.size() < mini(drop_picks, drop_choices.size()):
		drop_selected.append(id)
	_render_drops()

func _confirm_drops() -> void:
	var names: Array = []
	for id in drop_selected:
		inventory[id] = int(inventory.get(id, 0)) + 1
		names.append(Data.item_by_id(id)["name"])
	town_msg = "取得道具：%s（已收集 %d／%d 種）。" % ["、".join(names), Data.collected_kinds(inventory), Data.ITEMS.size()]
	drop_choices = []
	drop_selected = []
	_after_drops()

func _after_drops() -> void:
	if drop_next == "schedule":
		_show_schedule()
	else:
		_show_town()

# ===== 測試用直接勝利（正式上線移除） =====

## 【測試用】所有戰鬥可用：敵方全滅後走正常勝利結算（經驗/掉落/下一畫面）。
func _on_direct_victory() -> void:
	if screen != "battle" or state in ["over", "presentation", "boss_pres"]:
		return
	for u in units:
		if u["team"] == "enemy":
			u["hp"] = 0
	selected = {}
	targets = []
	reachable = {}
	current_skill = ""
	_rebuild_menu()
	_check_end()

## Boss 招牌技能演出（占位）：隊長首次攻擊播橫向演出，其餘敵方快轉。
func _boss_presentation(attacker: Dictionary, target: Dictionary, dmg: int) -> void:
	pres = {"attacker": attacker, "target": target, "amount": dmg, "heal": false, "skill": "", "label": "招牌技能「%s」！" % attacker["signature"], "t": 0.0, "cast_target": target}
	boss_pres_skip = false
	state = "boss_pres"
	_set_battle_ui_visible(false)
	queue_redraw()
	while pres["t"] < 2.4 and not boss_pres_skip:
		await get_tree().process_frame
	pres = {}
	state = "enemy"
	_set_battle_ui_visible(true)
	queue_redraw()

# ===== 支線事件：奧蘭多 =====

func _show_side() -> void:
	screen = "side"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label("支線事件：酒館的退休劍聖（行動 -1）", Vector2(140, 60), 30)
	_screen_label("城鎮小酒館的老闆奧蘭多曾是劍聖。\n他看著你們討論賽程的熱情，擦著杯子說：\n「年輕人，冠軍不是靠嘴的。……不過，我這把老骨頭，倒想再陪你們走一程。」\n\n完成支線：奧蘭多（近戰・劍士，特殊人才）加入隊伍，全隊自動恢復。", Vector2(140, 140), 22, 980)
	_screen_button("邀請奧蘭多加入（行動 -1）", Vector2(140, 460), func() -> void:
		actions_left -= 1
		side_done = true
		var m := Data.make_member(Flow.ORLANDO)
		m["exp"] = 1000
		m["level"] = 2
		party.append(m)
		_recover_party()
		town_msg = "奧蘭多加入隊伍（隊伍 %d 人），全隊恢復。選人出戰時可派他上場。" % party.size()
		_show_town(), actions_left <= 0, 480)
	_screen_button("回城鎮（不扣行動）", Vector2(680, 460), _show_town, false, 320)
	queue_redraw()

# ===== 選人出戰＋出發主戰鬥 =====

func _show_deploy() -> void:
	screen = "deploy"
	_clear_screen()
	_set_battle_ui_visible(false)
	var entry: Dictionary = schedule[round_idx]
	_screen_label("選人出戰（固定 6 人，原成員可換下）", Vector2(140, 40), 32)
	_screen_label("下一場：%s・%s（%s，隊長 %s）　已選 %d／6\n%s" % [entry["venue"], entry["team"], entry["style"], entry["captain"], deployed.size(), Flow.VENUE_ADVICE[entry["venue"]]], Vector2(140, 90), 19, 1000)
	for i in range(party.size()):
		var m: Dictionary = party[i]
		var st := Data.member_stats(m)
		var hp_txt := "HP %d/%d" % [int(st["hp"]) if int(m["cur_hp"]) < 0 else int(m["cur_hp"]), int(st["hp"])]
		_small_button("%s%s（%s・%s）Lv%d %s" % ["●" if m["name"] in deployed else "○", m["name"], m["branch"], m["job"], m["level"], hp_txt], Vector2(140 + (i % 2) * 520, 170 + (i / 2) * 38), func() -> void:
			if m["name"] in deployed:
				deployed.erase(m["name"])
			elif deployed.size() < 6:
				deployed.append(m["name"])
			_show_deploy(), false, 500)
	var names: Array = []
	for m in party:
		names.append(m["name"])
	var ok := Flow.valid_deployment(deployed, names)
	_screen_button("出發！（戰前自動存檔）", Vector2(140, 560), func() -> void:
		pre_battle = _state_dict()
		_save_slot(3)
		_start_battle("main"), not ok, 440)
	_screen_button("回城鎮整裝", Vector2(640, 560), _show_town, false, 320)
	queue_redraw()

# ===== 存檔／讀檔（3 手動槽＋自動槽，不做戰鬥中存檔） =====

func _state_dict() -> Dictionary:
	return JSON.parse_string(JSON.stringify({
		"party": party, "inventory": inventory, "schedule": schedule,
		"round_idx": round_idx, "actions_left": actions_left,
		"recruit_done": recruit_done, "side_done": side_done,
		"deployed": deployed, "town_entered": town_entered,
		"saved_at": Time.get_datetime_string_from_system(),
	}))

func _apply_state(d: Dictionary) -> void:
	party = d.get("party", [])
	for m in party:
		m["level"] = int(m["level"])
		m["exp"] = int(m["exp"])
		m["cur_hp"] = int(m["cur_hp"])
	inventory = {}
	for k in d.get("inventory", {}).keys():
		inventory[k] = int(d["inventory"][k])
	schedule = d.get("schedule", [])
	for e in schedule:
		e["round"] = int(e["round"])
	round_idx = int(d.get("round_idx", 0))
	actions_left = int(d.get("actions_left", 4))
	recruit_done = bool(d.get("recruit_done", false))
	side_done = bool(d.get("side_done", false))
	deployed = d.get("deployed", [])
	town_entered = bool(d.get("town_entered", true))
	town_candidate = {}
	temple_src = -1
	temple_tgt = -1

func _save_path(slot: int) -> String:
	return "user://save_%d.json" % slot

func _save_slot(slot: int) -> void:
	var f := FileAccess.open(_save_path(slot), FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_state_dict()))

func _load_slot_data(slot: int) -> Dictionary:
	if not FileAccess.file_exists(_save_path(slot)):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_save_path(slot)))
	return parsed if parsed is Dictionary else {}

func _slot_summary(slot: int) -> String:
	var d := _load_slot_data(slot)
	if d.is_empty():
		return "空"
	var round_txt := "已奪冠" if int(d.get("round_idx", 0)) >= 5 else "第 %d 輪前" % (int(d.get("round_idx", 0)) + 1)
	return "%s・隊伍 %d 人・行動 %d・%s" % [round_txt, d.get("party", []).size(), int(d.get("actions_left", 4)), String(d.get("saved_at", "")).replace("T", " ")]

func _show_save_load(can_save: bool) -> void:
	screen = "save_load"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label("存檔／讀檔（不扣行動；自動槽於主戰鬥前與勝利後更新）", Vector2(120, 50), 28)
	for slot in range(4):
		var label := "自動存檔" if slot == 3 else "手動槽 %d" % (slot + 1)
		_screen_label("%s：%s" % [label, _slot_summary(slot)], Vector2(120, 130 + slot * 90), 20, 700)
		if can_save and slot < 3:
			_screen_button("存檔", Vector2(760, 118 + slot * 90), func() -> void:
				_save_slot(slot)
				town_msg = "已存檔至手動槽 %d。" % (slot + 1)
				_show_save_load(true), false, 180)
		_screen_button("讀取", Vector2(960, 118 + slot * 90), func() -> void:
			var d := _load_slot_data(slot)
			if not d.is_empty():
				_apply_state(d)
				town_msg = "讀檔完成。"
				_show_town(), _load_slot_data(slot).is_empty(), 180)
	_screen_button("回城鎮" if can_save else "回標題", Vector2(120, 540), _show_town if can_save else _show_title, false, 320)
	queue_redraw()
