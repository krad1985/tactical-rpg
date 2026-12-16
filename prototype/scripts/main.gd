extends Node2D
## 戰鬥原型畫面層 v3：輸入、繪製、演出、技能選單。規則計算全部走 Rules（純邏輯）。
## 流程：選單位 -> 藍格移動 / 技能選單（普通攻擊・技能・待機）-> 選技能顯示範圍 -> 點目標施放；可取消返回。

const TILE := 64
const ORIGIN := Vector2(32, 80)
const MAP := [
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
const TERRAIN_COLORS := {
	".": Color(0.85, 0.80, 0.62),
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

func _ready() -> void:
	font = ThemeDB.fallback_font
	rng.randomize()
	_make_units()
	_make_ui()
	_show_title()

## MP 上限草案（待平衡）：依職業給值；每回合自然回復 Rules.MP_REGEN（+4）。
func _unit(nm: String, job: String, team: String, x: int, y: int, hp: int, atk: int, dfn: int, mv: int, rmin: int, rmax: int, healer: bool, color: Color, max_mp: int, skills: Array) -> Dictionary:
	return {"name": nm, "job": job, "team": team, "pos": Vector2i(x, y), "hp": hp, "max_hp": hp, "mp": max_mp, "max_mp": max_mp, "atk": atk, "def": dfn, "move": mv, "min_range": rmin, "max_range": rmax, "healer": healer, "acted": false, "color": color, "skills": skills, "slow": 0, "taunted_by": null}

func _make_units() -> void:
	units = [
		_unit("洛恩", "劍士", "ally", 1, 4, 26, 11, 5, 5, 1, 1, false, Color(0.25, 0.45, 0.95), 30, ["thrust", "minor_heal"]),
		_unit("巴爾特", "重裝", "ally", 1, 2, 34, 9, 9, 4, 1, 1, false, Color(0.20, 0.65, 0.75), 24, ["shield_bash", "taunt"]),
		_unit("米菈", "弓手", "ally", 0, 6, 20, 10, 3, 5, 2, 3, false, Color(0.35, 0.75, 0.40), 24, ["pin_arrow", "lob"]),
		_unit("希雅", "治療師", "ally", 0, 3, 20, 8, 3, 5, 1, 2, true, Color(0.95, 0.85, 0.35), 40, ["heal", "cross_heal"]),
		_unit("雷蒙", "劍士", "enemy", 10, 4, 20, 9, 4, 5, 1, 1, false, Color(0.85, 0.30, 0.30), 20, []),
		_unit("教官・重裝", "重裝", "enemy", 10, 2, 28, 8, 7, 4, 1, 1, false, Color(0.65, 0.25, 0.35), 20, []),
		_unit("教官・弓手", "弓手", "enemy", 11, 6, 16, 8, 2, 5, 2, 3, false, Color(0.90, 0.45, 0.25), 20, []),
		_unit("教官・治療師", "治療師", "enemy", 11, 3, 16, 6, 2, 5, 1, 2, true, Color(0.70, 0.35, 0.85), 20, []),
	]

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
	_button("結束回合", Vector2(830, 556), _on_end_turn)
	_button("重新開始", Vector2(1030, 556), _restart_battle)
	var help := Label.new()
	help.text = "操作：點我方單位→藍格移動，或右側選單選行動。\n選技能後紅格=技能範圍、紫格=與移動重疊；\n點紅框目標施放，右鍵或 Esc 取消返回。\nMP：技能耗 MP（不足變灰），每回合回復 +4（待平衡）。\n森林移動成本2、防禦+2；岩石／水域不可通行。\n弓手射程2–3，治療0–2（含自己）。敵方快轉。"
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
		info_label.text = "【我方】\n洛恩（劍士）移動5 射程1 MP30：突刺／初階治療\n巴爾特（重裝）移動4 射程1 MP24：盾擊／挑釁\n米菈（弓手）移動5 射程2–3 MP24：釘足箭／拋射\n希雅（治療師）移動5 治療0–2 MP40：治療／範圍治療\n\n點單位看數值。"
		return
	var t: Dictionary = Rules.terrain_at(MAP, u["pos"])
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
	var s := Rules.map_size(MAP)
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
	reachable = Rules.move_range(MAP, u, units)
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
		reachable = Rules.move_range(MAP, selected, units)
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
	skill_tiles_arr = Rules.skill_tiles(MAP, selected, current_skill)
	targets = Rules.skill_targets(MAP, selected, units, current_skill)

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
			amount = Rules.damage(MAP, selected, target)
	elif skill_id in ["minor_heal", "heal", "cross_heal"]:
		amount = Rules.skill_heal_amount(selected, skill_id)
		heal = true
		label = Rules.skill_def(skill_id)["name"]
	elif skill_id == "taunt":
		label = "挑釁！"
	else:
		amount = Rules.skill_damage(MAP, selected, target, skill_id)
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
		var result := Rules.apply_skill(MAP, pres["attacker"], pres["cast_target"], units, pres["skill"])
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
		var decision := Rules.enemy_decide(MAP, u, units)
		u["pos"] = decision["move_to"]
		queue_redraw()
		await get_tree().create_timer(0.35).timeout
		var target: Variant = decision["target"]
		if target != null and target["hp"] > 0:
			var dmg := Rules.damage(MAP, u, target)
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
	_update_status("我方回合：點選我方單位（MP 回復 +%d）" % Rules.MP_REGEN)
	queue_redraw()

func _check_end() -> bool:
	var result := Rules.check_victory(units)
	if result == "":
		return false
	state = "over"
	_update_status("勝利！教學戰完成。" if result == "win" else "敗北…教學戰可重打，不扣資源。")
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
	if state == "presentation":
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
	var s := Rules.map_size(MAP)
	for y in range(s.y):
		for x in range(s.x):
			var ch := String(MAP[y])[x]
			var rect := Rect2(ORIGIN + Vector2(x, y) * TILE, Vector2(TILE, TILE))
			draw_rect(rect, TERRAIN_COLORS[ch])
			draw_rect(rect, Color(0, 0, 0, 0.25), false, 1.0)
			if ch == "F":
				draw_circle(rect.get_center() + Vector2(-10, 6), 13, Color(0.20, 0.42, 0.22))
				draw_circle(rect.get_center() + Vector2(11, -4), 15, Color(0.25, 0.48, 0.26))
			elif ch == "R":
				draw_circle(rect.get_center(), 20, Color(0.55, 0.52, 0.50))
	var attack_tiles: Array = []
	if state == "skill" and not selected.is_empty():
		attack_tiles = skill_tiles_arr
	elif state in ["move", "action"] and not selected.is_empty():
		attack_tiles = Rules.range_tiles(MAP, selected["pos"], Rules.effective_min_range(selected), selected["max_range"])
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
	if state == "presentation":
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
	_screen_button("讀取存檔（下一階段）", Vector2(460, 430), func() -> void: pass, true)
	queue_redraw()

func _start_new_game() -> void:
	party = Flow.ORIGINAL_TEAM.duplicate()
	chosen = []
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
			party.append(c)
	_show_battle_intro()

func _show_battle_intro() -> void:
	screen = "battle_intro"
	_clear_screen()
	_set_battle_ui_visible(false)
	var names: Array = []
	for m in party:
		names.append("%s（%s・%s）" % [m["name"], m["branch"], m["job"]])
	_screen_label("教學戰：擂台", Vector2(180, 80), 38)
	_screen_label("對手：新手教官隊，隊長雷蒙（劍士）。\n教學戰先由原團隊 4 人上場，新成員觀摩。\n戰敗可重打，不扣任何資源。\n\n隊伍 6 人：\n" + "\n".join(names), Vector2(180, 160), 22, 900)
	_screen_button("開始戰鬥", Vector2(460, 540), _start_battle)
	queue_redraw()

func _start_battle() -> void:
	screen = "battle"
	_clear_screen()
	_make_units()
	turn = 1
	state = "select"
	selected = {}
	_set_battle_ui_visible(true)
	_refresh_info({})
	_rebuild_menu()
	_update_status("教學戰：點選我方單位（藍格移動、紅格攻擊範圍、右鍵還原移動）")
	queue_redraw()

func _restart_battle() -> void:
	if screen == "battle":
		_start_battle()

func _show_end_buttons(won: bool) -> void:
	for n in end_nodes:
		n.queue_free()
	end_nodes = []
	var b := Button.new()
	b.text = "查看賽程公告" if won else "重打教學戰"
	b.position = Vector2(460, 450)
	b.size = Vector2(360, 56)
	b.add_theme_font_size_override("font_size", 22)
	b.pressed.connect(_show_schedule if won else _start_battle)
	add_child(b)
	end_nodes.append(b)

func _show_schedule() -> void:
	screen = "schedule"
	if schedule.is_empty():
		schedule = Flow.make_schedule(rng)
	_clear_screen()
	_set_battle_ui_visible(false)
	var lines: Array = ["教學戰完成！完整賽程公布（場地＋對手風格，不公布完整編成）：", ""]
	for m in schedule:
		var label := "決賽" if m["final"] else "第 %d 輪" % m["round"]
		lines.append("%s　場地：%s　對手：%s（%s，隊長 %s）" % [label, m["venue"], m["team"], m["style"], m["captain"]])
	lines.append("")
	lines.append(Flow.VENUE_ADVICE[schedule[0]["venue"]])
	_screen_label("賽程公告", Vector2(180, 60), 38)
	_screen_label("\n".join(lines), Vector2(180, 140), 22, 980)
	_screen_button("前往城鎮（休息一晚，恢復完畢）", Vector2(400, 560), _show_town, false, 480)
	queue_redraw()

func _show_town() -> void:
	screen = "town"
	_clear_screen()
	_set_battle_ui_visible(false)
	var next_m: Dictionary = schedule[0]
	_screen_label("城鎮", Vector2(180, 50), 38)
	_screen_label("剩餘行動：%d 次　下一場：%s・%s（%s）" % [actions_left, next_m["venue"], next_m["team"], next_m["style"]], Vector2(180, 110), 22, 980)
	var names: Array = []
	for m in party:
		names.append("%s（%s・%s）" % [m["name"], m["branch"], m["job"]])
	_screen_label("隊伍 %d 人：\n%s" % [party.size(), "\n".join(names)], Vector2(700, 170), 20, 480)
	var items := ["隊伍整裝", "招募", "神殿", "訓練（行動 -1）", "外出戰鬥（行動 -1）", "支線事件（行動 -1）", "出發"]
	var y := 170
	for it in items:
		_screen_button(it + "（下一階段）", Vector2(180, y), func() -> void: pass, true, 420)
		y += 62
	_screen_button("賽程與建議", Vector2(180, y), _show_schedule, false, 420)
	queue_redraw()
