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
var help_panel: Panel
var help_btn: Button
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
var drop_round := 0  # 掉落來源輪次（決定稀有度權重）
var battle_resolved := false
var round_idx := 0
var side_done := false
var deployed: Array = []
var pre_battle: Dictionary = {}
var boss_pres_skip := false
var burning: Dictionary = {}  # 燃燒格 Vector2i->{turns,stacks}（Rules.ignite/tick_burning）
var train_selected: Array = []  # 訓練勾選的隊員索引（全隊可勾，不限出戰6人）
var seen_items: Array = []  # 曾持有過的道具 id（整裝圖鑑：未見過黑遮罩）
var loadout_tab := "skills"  # 整裝下方分頁 skills/items
var loadout_picked: Dictionary = {}  # 點選待放入格子的 {type,id}
var loadout_msg := ""
var class_idx := 0
var pending_job := ""
var drag_src: Dictionary = {}  # 拖曳來源 {type,id,slot_kind,slot_idx,rect,label}
var drag_active := false
var drag_ghost: Label = null
var tooltip_panel: Panel = null
var tooltip_label: Label = null
var slot_rects: Array = []  # 整裝格子 [{kind,idx,rect}] 供拖曳命中
var achievements_owned: Array = []  # 成就道具持有（跨周回，獨立存 user://achievements.json）
var run_tracking: Dictionary = Data.new_run_tracking()  # 本輪判定追蹤（無人倒地／全外出）
var ng_cycle := 0  # 周回數（0=首輪）
var compass_bonus_used := false  # 獵手羅盤本次停留行動+1是否已生效
var battle_item_nodes: Array = []  # 戰鬥右側道具格
var skip_tutorial_ng := true  # 設定：新周回跳過教學戰（預設開，存 user://settings.json）

func _ready() -> void:
	font = ThemeDB.fallback_font
	rng.randomize()
	_load_settings()
	_load_achievements_meta()
	_make_ui()
	_show_title()

## ---- 成就道具：跨周回持有獨立存檔（與一般存檔分開）----
func _load_achievements_meta() -> void:
	if FileAccess.file_exists("user://achievements.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://achievements.json"))
		if parsed is Dictionary:
			for aid in parsed.get("owned", []):
				if str(aid) in Data.ACHIEVEMENT_ITEMS and str(aid) not in achievements_owned:
					achievements_owned.append(str(aid))

func _save_achievements_meta() -> void:
	var f := FileAccess.open("user://achievements.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"owned": achievements_owned}))

## ---- 設定（獨立存檔，跨存檔／周回共用）----
func _load_settings() -> void:
	skip_tutorial_ng = true
	if FileAccess.file_exists("user://settings.json"):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://settings.json"))
		if parsed is Dictionary:
			skip_tutorial_ng = bool(parsed.get("skip_tutorial_ng", true))

func _save_settings() -> void:
	var f := FileAccess.open("user://settings.json", FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"skip_tutorial_ng": skip_tutorial_ng}))

func _skip_tutorial_label() -> String:
	return "設定：新周回跳過教學戰［%s］" % ("開" if skip_tutorial_ng else "關")

func _toggle_skip_tutorial(refresh: Callable) -> void:
	skip_tutorial_ng = not skip_tutorial_ng
	_save_settings()
	refresh.call()

## 發放成就道具（每種只持有1件）；回傳道具名， 已持有回傳空字串
func _grant_achievement(aid: String) -> String:
	if aid in achievements_owned:
		return ""
	achievements_owned.append(aid)
	_save_achievements_meta()
	return Data.achievement_def(aid)["name"]

func _compass_equipped() -> bool:
	for m in party:
		if "hunter_compass" in m["items"]:
			return true
	return false

## 章間行動：基礎4次，獵手羅盤裝備中+1
func _base_town_actions() -> int:
	return 4 + (1 if _compass_equipped() else 0)

func _spend_town_action(kind: String) -> void:
	actions_left -= 1
	Data.track_town_action(run_tracking, kind)

func _deployed_members() -> Array:
	var out: Array = []
	for nm in deployed:
		for m in party:
			if m["name"] == nm:
				out.append(m)
	return out

## MP 上限草案（待平衡）：依職業給值；每回合自然回復 Rules.MP_REGEN（+4）。
func _unit(nm: String, job: String, team: String, x: int, y: int, hp: int, atk: int, dfn: int, mv: int, rmin: int, rmax: int, healer: bool, color: Color, max_mp: int, skills: Array) -> Dictionary:
	return {"name": nm, "job": job, "team": team, "pos": Vector2i(x, y), "hp": hp, "max_hp": hp, "mp": max_mp, "max_mp": max_mp, "atk": atk, "def": dfn, "move": mv, "min_range": rmin, "max_range": rmax, "healer": healer, "acted": false, "color": color, "skills": skills, "passives": [], "items": [], "stance": false, "struck": false, "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}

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
	u["items"] = member["items"].duplicate()
	u["passives"] = member["skills"].filter(func(sid: String) -> bool: return Data.is_passive(sid))
	return u

func _enemy_unit(nm: String, job: String, x: int, y: int, hp_scale: float = 1.0, atk_bonus: int = 0, skill_tiers: Array = [1, 2]) -> Dictionary:
	var j: Dictionary = Data.JOBS[job]
	var impl: Array = []
	for t in skill_tiers:
		var cat := Data.skill_by_id(Data.skill_id(job, int(t)))
		if cat.get("implemented", "") != "":
			impl.append(cat["implemented"])
	var u := _unit(nm, job, "enemy", x, y, int(int(j["hp"]) * hp_scale), int(j["atk"]) - 1 + atk_bonus, int(j["def"]), int(j["move"]), int(j["rmin"]), int(j["rmax"]), bool(j["healer"]), Color(0.85, 0.30, 0.30).lerp(j["color"], 0.35), int(j["mp"]), impl)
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
			var eu := _enemy_unit(foes[i]["name"], foes[i]["job"], foe_pos[i].x, foe_pos[i].y, hp_scale, round_idx, foes[i]["skill_tiers"])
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
	info_label.size = Vector2(420, 155)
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
	# 說明預設收合：右下「說明」按鈕點擊展開／再點擊收合，面板上移不貼底
	help_panel = Panel.new()
	help_panel.position = Vector2(830, 448)
	help_panel.size = Vector2(430, 198)
	help_panel.add_theme_stylebox_override("panel", _style_box(Color(0.08, 0.08, 0.12, 0.95), Color(0.9, 0.8, 0.4)))
	help_panel.visible = false
	help_panel.z_index = 50
	add_child(help_panel)
	var help := Label.new()
	help.text = "點我方單位→藍格移動，或右側選單選行動。\n紅格=攻擊／技能範圍，紫格=與移動重疊。\n點紅框目標施放，右鍵或 Esc 取消。\n技能耗 MP，每回合回復上限10%。\n草地可點燃（燃燒3回合）；森林移動成本2、防禦+2。\n岩石／水域不可通行。弓手射程2–3，治療0–2。"
	help.position = Vector2(10, 6)
	help.size = Vector2(410, 186)
	help.add_theme_font_size_override("font_size", 13)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_panel.add_child(help)
	help_btn = Button.new()
	help_btn.text = "說明"
	help_btn.position = Vector2(1140, 656)
	help_btn.size = Vector2(110, 40)
	help_btn.z_index = 51
	help_btn.pressed.connect(func() -> void:
		help_panel.visible = not help_panel.visible
		help_btn.text = "收合" if help_panel.visible else "說明")
	add_child(help_btn)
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
	menu_label.text = "%s　MP %d/%d" % [selected["name"], selected["mp"], selected["max_mp"]]
	var y := 350
	var normal := _menu_button("普通攻擊", y, _on_normal_chosen)
	normal.disabled = state == "skill"
	y += 40
	for sid in selected["skills"]:
		var def: Dictionary = Rules.skill_def(sid)
		var b := _menu_button("%s　MP %d" % [def["name"], def["mp"]], y, _on_skill_chosen.bind(sid))
		b.disabled = not Rules.can_afford(selected, sid) or sid == current_skill
		b.tooltip_text = def["desc"]
		y += 40
	if state == "skill":
		_menu_button("取消", y, _cancel_skill)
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
	for n in battle_item_nodes:
		n.queue_free()
	battle_item_nodes = []
	if u.is_empty():
		info_label.text = "點單位看數值。"
		return
	var t: Dictionary = Rules.terrain_at(map_rows, u["pos"])
	var skill_names: Array = []
	for sid in u["skills"]:
		skill_names.append(Rules.skill_def(sid)["name"])
	for pid in u.get("passives", []):
		skill_names.append("【被動】" + Data.passive_by_id(pid)["name"])
	var status := ""
	if int(u.get("slow", 0)) > 0:
		status += "　移動-%d" % u["slow"]
	if u.get("taunted_by", null) != null:
		status += "　被挑釁"
	if bool(u.get("stance", false)):
		status += "　守勢"
	if int(u.get("immovable_turns", 0)) > 0:
		status += "　不動如山%d回合" % int(u["immovable_turns"])
	if not Rules.coverer_of(u).is_empty():
		status += "　被%s掩護" % Rules.coverer_of(u)["name"]
	info_label.text = "%s（%s）%s\nHP %d/%d　MP %d/%d\n攻擊 %d　防禦 %d　移動 %d　射程 %d–%d　暴擊 %d%%\n技能：%s%s\n所在格：%s（防禦 +%d）" % [u["name"], u["job"], "【我方】" if u["team"] == "ally" else "【敵方】", u["hp"], u["max_hp"], u["mp"], u["max_mp"], u["atk"], u["def"], u["move"], u["min_range"], u["max_range"], Rules.crit_rate(u), "／".join(skill_names) if not skill_names.is_empty() else "（無）", status, t["name"], t["def"]]
	if u["team"] == "ally":
		# 右側一橫條道具格（名稱占位，hover 看效果），提醒玩家準備的能力
		var cap := Label.new()
		cap.text = "道具"
		cap.position = Vector2(830, 238)
		cap.add_theme_font_size_override("font_size", 15)
		add_child(cap)
		battle_item_nodes.append(cap)
		var slots := int(Data.JOBS[u["job"]]["item_slots"]) + (3 if "space_badge" in u.get("items", []) else 0)
		var items: Array = u.get("items", [])
		var box_w := minf(54.0, 430.0 / float(maxi(1, slots)) - 4.0)
		for i in range(slots):
			var pos := Vector2(830 + i * (box_w + 4), 262)
			if i < items.size():
				var it := Data.item_by_id(items[i])
				var box := _icon_box(it["name"], pos, Vector2(box_w, 48), Color(0.55, 0.34, 0.14), Color(1, 0.85, 0.2) if it["kind"] == "achievement" else Color(0.9, 0.8, 0.4), 12,
					{}, _item_tip(it), "", false, false)
				battle_item_nodes.append(box)
			else:
				var box2 := _icon_box("空", pos, Vector2(box_w, 48), Color(0.20, 0.20, 0.24), Color(0.5, 0.5, 0.55), 12,
					{}, "空的道具格。", "", false, false)
				battle_item_nodes.append(box2)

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
			_ally_act(clicked, current_skill, tile)
		elif current_skill in ["taunt", "cross_heal", "stance", "immovable"] and tile in skill_tiles_arr:
			_ally_act(selected, current_skill)
		elif current_skill == "iron_push" and tile in skill_tiles_arr and clicked.is_empty():
			_ally_act(selected, current_skill, tile)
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
	_update_status("%s：點藍格移動，或點紅框%s" % [u["name"], "治療" if u["healer"] else "攻擊"])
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
		_update_status("%s：已還原移動" % selected["name"])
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
		_update_status("%s：%s — 點紅框目標" % [selected["name"], Rules.skill_def(current_skill)["name"]])
	else:
		state = "action"
		targets = Rules.action_targets(selected, units)
		_update_status("%s：點紅框%s，或右鍵還原移動" % [selected["name"], "治療" if selected["healer"] else "攻擊"])
	_refresh_info(selected)
	_rebuild_menu()
	queue_redraw()

func _on_normal_chosen() -> void:
	current_skill = ""
	skill_tiles_arr = []
	state = "action" if moved else "move"
	targets = Rules.action_targets(selected, units)
	_update_status("%s：點紅框目標" % selected["name"])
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
	if skill_id in ["taunt", "cross_heal", "stance", "immovable"]:
		hint = "點自身或紅格範圍施放"
	elif skill_id == "cover":
		hint = "點相鄰隊友交換位置並掩護"
	elif skill_id == "iron_push":
		hint = "點直線1-2格方向推進"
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
	_update_status("%s：已取消" % selected["name"])
	_rebuild_menu()
	queue_redraw()

func _ally_act(target: Dictionary, skill_id: String, cast_pos: Vector2i = Vector2i(-999, -999)) -> void:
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
	elif skill_id == "stance":
		label = "守勢！"
	elif skill_id == "cover":
		label = "掩護！"
	elif skill_id == "immovable":
		label = "不動如山！"
	elif skill_id == "iron_push":
		label = "鐵壁推進！"
		var dest: Vector2i = cast_pos if cast_pos.x > -900 else target["pos"]
		var delta: Vector2i = dest - selected["pos"]
		var dir := Vector2i(signi(delta.x), signi(delta.y))
		for step in [1, 2]:
			var foe := unit_at(selected["pos"] + dir * step)
			if not foe.is_empty() and foe["team"] != selected["team"]:
				amount = Rules.skill_damage(map_rows, selected, foe, skill_id)
				target = foe
				break
	else:
		amount = Rules.skill_damage(map_rows, selected, target, skill_id)
		label = Rules.skill_def(skill_id)["name"]
	# 暴擊【已定】：必中、基礎暴擊率10%、1.5倍；一次行動一判，先判定讓橫幅與結算一致。治療不暴擊。
	var crit := false
	if not heal and amount > 0:
		crit = Rules.roll_crit(rng, selected)
		if crit:
			amount = Rules.crit_damage(amount)
			label = (label + " " if label != "" else "") + "暴擊！"
	var pres_target := target
	if skill_id == "taunt" and target == selected and not targets.is_empty():
		pres_target = targets[0]
	pres = {"attacker": selected, "target": pres_target, "amount": amount, "heal": heal, "skill": skill_id, "label": label, "t": 0.0, "cast_target": target, "crit": crit, "cast_pos": cast_pos}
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
		var result := Rules.apply_skill(map_rows, pres["attacker"], pres["cast_target"], units, pres["skill"], rng, 1 if pres.get("crit", false) else 0, pres.get("cast_pos", Vector2i(-999, -999)))
		for e in result["effects"]:
			var col := Color(0.9, 0.2, 0.2)
			if e["kind"] == "heal":
				col = Color(0.2, 0.8, 0.3)
			elif e["kind"] == "crit":
				col = Color(1.0, 0.5, 0.1)
			elif e["kind"] in ["status", "counter"]:
				col = Color(0.95, 0.75, 0.2)
			_add_floater(e["unit"]["pos"], e["text"], col)
		_update_status(result["message"])
	elif pres["heal"]:
		target["hp"] += pres["amount"]
		_add_floater(target["pos"], "+%d" % pres["amount"], Color(0.2, 0.8, 0.3))
	else:
		# 普通攻擊結算：目標未倒地才依來源反擊／荊棘反傷（基本規則不反擊，反擊可暴擊）
		for e in Rules.resolve_attack(map_rows, pres["attacker"], target, int(pres["amount"]), rng, bool(pres.get("crit", false))):
			_add_floater(e["unit"]["pos"], e["text"], Color(0.95, 0.75, 0.2) if e["kind"] == "counter" else (Color(1.0, 0.5, 0.1) if e["kind"] == "crit" else Color(0.9, 0.2, 0.2)))
	var attacker: Dictionary = pres["attacker"]
	if not pres["heal"] and pres["skill"] not in ["taunt", "stance", "cover", "immovable"]:
		attacker["struck"] = true
		if target["hp"] <= 0 and attacker["hp"] > 0 and "passive_kill_mp" in attacker.get("passives", []):
			attacker["mp"] = mini(int(attacker["max_mp"]), int(attacker["mp"]) + maxi(1, int(attacker["max_mp"]) / 10))
			_add_floater(attacker["pos"], "MP回復", Color(0.4, 0.7, 1.0))
		if attacker["hp"] <= 0 and target["hp"] > 0 and "passive_kill_mp" in target.get("passives", []):
			target["mp"] = mini(int(target["max_mp"]), int(target["mp"]) + maxi(1, int(target["max_mp"]) / 10))
			_add_floater(target["pos"], "MP回復", Color(0.4, 0.7, 1.0))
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
	_update_status("敵方回合…")
	queue_redraw()
	await get_tree().create_timer(0.5).timeout
	for u in units:
		if u["team"] != "enemy" or u["hp"] <= 0:
			continue
		if state == "over":
			return
		var skill_decision := Rules.enemy_skill_decide(map_rows, u, units)
		if not skill_decision.is_empty():
			var sres := Rules.apply_skill(map_rows, u, skill_decision["target"], units, skill_decision["skill"], rng, -1, skill_decision["target_pos"])
			for e in sres["effects"]:
				_add_floater(e["unit"]["pos"], e["text"], Color(0.95, 0.75, 0.2) if e["kind"] in ["status", "counter"] else (Color(1.0, 0.5, 0.1) if e["kind"] == "crit" else Color(0.9, 0.2, 0.2)))
			_update_status(sres["message"])
			queue_redraw()
			await get_tree().create_timer(0.55).timeout
			if _check_end():
				return
			continue
		var decision := Rules.enemy_decide(map_rows, u, units)
		u["pos"] = decision["move_to"]
		queue_redraw()
		await get_tree().create_timer(0.35).timeout
		if state == "over":
			return
		var target: Variant = decision["target"]
		if target != null and target["hp"] > 0:
			var dmg := Rules.damage(map_rows, u, target)
			var crit := false
			if bool(u.get("boss", false)) and not bool(u.get("boss_used", false)):
				u["boss_used"] = true
				dmg = int(dmg * 1.5) + 2 # Boss 大招已含倍率，不再暴擊
				await _boss_presentation(u, target, dmg)
				if state == "over":
					return
			else:
				crit = Rules.roll_crit(rng, u)
				if crit:
					dmg = Rules.crit_damage(dmg)
			for e in Rules.resolve_attack(map_rows, u, target, dmg, rng, crit):
				_add_floater(e["unit"]["pos"], e["text"], Color(0.95, 0.75, 0.2) if e["kind"] == "counter" else (Color(1.0, 0.5, 0.1) if e["kind"] == "crit" else Color(0.9, 0.2, 0.2)))
			_update_status("%s 攻擊 %s，%s造成 %d 傷害" % [u["name"], target["name"], "暴擊！" if crit else "", dmg])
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
			if u["team"] == "ally" and "passive_regen" in u.get("passives", []) and int(u["hp"]) * 2 < int(u["max_hp"]):
				var healed := mini(maxi(1, int(u["max_hp"]) / 20), int(u["max_hp"]) - int(u["hp"]))
				u["hp"] = int(u["hp"]) + healed
				_add_floater(u["pos"], "+%d 逆境回復" % healed, Color(0.2, 0.8, 0.3))
	state = "select"
	_update_status("我方回合：點選我方單位")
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
		if int(u.get("immovable_turns", 0)) > 0:
			draw_arc(c, 28, 0, TAU, 32, Color(0.95, 0.75, 0.2), 3.0)
		if not Rules.coverer_of(u).is_empty():
			draw_arc(c, 31, 0, TAU, 32, Color(0.35, 0.70, 1.0), 2.0)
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
		# 傷害／招式文字比原位置上移約 1.5 行，避免與人物頭部重疊。
		var label_y := 170.0 - font.get_height(38) * 1.5
		draw_string(font, Vector2(tx - 200, label_y), label, HORIZONTAL_ALIGNMENT_CENTER, 400, 38, Color(0.4, 1.0, 0.5) if pres["heal"] else Color(1.0, 0.85, 0.3))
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
	if help_panel:
		help_panel.visible = false
		# 說明預設收合，不隨戰鬥 UI 一起顯示
		help_btn.text = "說明"
	for n in menu_nodes:
		n.visible = v
	for n in battle_item_nodes:
		n.visible = v

func _clear_screen() -> void:
	for n in battle_item_nodes:
		n.queue_free()
	battle_item_nodes = []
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
	_screen_label("王國建國千年慶典\n原團隊 4 人，還缺 2 人才達參賽名額。", Vector2(440, 240), 22, 600)
	_screen_button("新遊戲", Vector2(460, 360), _start_new_game)
	_screen_button("讀取存檔", Vector2(460, 430), func() -> void: _show_save_load(false))
	_screen_button(_skip_tutorial_label(), Vector2(400, 500), func() -> void: _toggle_skip_tutorial(_show_title), false, 480)
	_screen_label("第2周回起招募後跳過教學戰；經驗與掉落照常發放。", Vector2(400, 556), 16, 480)
	if not achievements_owned.is_empty():
		var names: Array = []
		for aid in achievements_owned:
			names.append(Data.achievement_def(aid)["name"])
		_screen_label("成就道具（跨周回保留）：%s" % "、".join(names), Vector2(340, 592), 18, 700)
	queue_redraw()

func _start_new_game(cycle: int = 0) -> void:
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
	seen_items = Data.BASIC_ITEMS.duplicate()
	for iid in inventory.keys():
		if iid not in seen_items:
			seen_items.append(iid)
	chosen = []
	schedule = []
	ng_cycle = cycle
	run_tracking = Data.new_run_tracking()
	compass_bonus_used = false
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
	_screen_label("開頭招募", Vector2(180, 60), 34)
	_screen_label("選 2 位加入（已選 %d／2）" % chosen.size(), Vector2(180, 115), 19)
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
	_screen_button("換一批", Vector2(180, 540), func() -> void:
		candidates = Flow.draw_candidates(rng)
		_show_recruit())
	_screen_button("確認", Vector2(740, 540), _confirm_recruit, chosen.size() != 2)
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
	if Data.should_skip_tutorial(ng_cycle, skip_tutorial_ng):
		_skip_tutorial()
	else:
		_show_battle_intro()

## 新周回跳過教學戰：不吃虧結算——上場6人經驗照教學戰勝利發放，
## 掉落照常6選3（領完由 _after_drops 進賽程公告，與打完教學戰相同）。
func _skip_tutorial() -> void:
	var exp_gain := Data.battle_exp("tutorial", 0)
	var leveled: Array = []
	for m in party:
		if Data.gain_exp(m, exp_gain):
			leveled.append(m["name"])
	town_msg = "已跳過教學戰，出場者經驗 +%d。" % exp_gain
	if not leveled.is_empty():
		town_msg += "升級：" + "、".join(leveled)
	drop_kind = "tutorial"
	drop_round = 0
	_show_drops()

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
	_screen_label("對手：新手教官隊，隊長雷蒙（劍士）。\n戰敗可重打。\n\n隊伍 %d 人：\n%s" % [party.size(), _party_lines()], Vector2(180, 160), 22, 900)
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
	_update_status("%s：點選我方單位" % title)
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
		town_msg = "主戰鬥敗北，回到戰前狀態。"
	elif battle_kind != "tutorial":
		town_msg = "外出敗北，傷害保留。"
	if battle_kind == "main":
		for u in units:
			if u["team"] == "ally" and int(u["hp"]) <= 0:
				run_tracking["ally_downed_main"] = true
	if won and battle_kind == "main" and round_idx >= schedule.size() - 1:
		# 決賽判定：極致編成／無人倒地／全外出，達成當下發放
		var granted: Array = []
		for aid in Data.final_composition_achievements(_deployed_members()):
			var nm := _grant_achievement(aid)
			if nm != "":
				granted.append(nm)
		if not bool(run_tracking.get("ally_downed_main", false)):
			var nm2 := _grant_achievement("undefeated_banner")
			if nm2 != "":
				granted.append(nm2)
		if Data.all_outside_achieved(run_tracking):
			var nm3 := _grant_achievement("hunter_compass")
			if nm3 != "":
				granted.append(nm3)
		if not granted.is_empty():
			town_msg += "成就達成，取得成就道具：%s！" % "、".join(granted)
	if won and battle_kind == "main":
		round_idx += 1
		actions_left = _base_town_actions()
		compass_bonus_used = _compass_equipped()
		recruit_done = false
		_recover_party()
		town_msg += "新一輪停留，行動重置。"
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
		b.text = "重新選人"
		b.pressed.connect(func() -> void:
			_apply_state(pre_battle)
			_show_deploy())
	elif won:
		b.text = "查看掉落"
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
	var lines: Array = []
	for m in schedule:
		var label := "決賽" if m["final"] else "第 %d 輪" % m["round"]
		var mark := "✓完成" if int(m["round"]) - 1 < round_idx else ("←下一場" if int(m["round"]) - 1 == round_idx else "")
		lines.append("%s　場地：%s　對手：%s（%s，隊長 %s）%s" % [label, m["venue"], m["team"], m["style"], m["captain"], mark])
	lines.append("")
	if round_idx < schedule.size():
		lines.append(Flow.next_match_advice(schedule[round_idx]))
	else:
		lines.append("賽程全部完成，奪冠！")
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
	_screen_label("城鎮%s" % ("（第 %d 周回）" % (ng_cycle + 1) if ng_cycle > 0 else ""), Vector2(180, 40), 38)
	_screen_label("剩餘行動：%d 次　%s\n%s" % [actions_left, next_txt, town_msg], Vector2(180, 95), 20, 980)
	if round_idx < schedule.size():
		_screen_label(Flow.next_match_advice(schedule[round_idx]), Vector2(700, 168), 16, 500)
	_screen_label("隊伍 %d 人（●出戰）：\n%s" % [party.size(), _party_lines()], Vector2(700, 245), 19, 500)
	_screen_button("轉職", Vector2(180, 164), _show_class_change, false, 420)
	_screen_button("隊伍整裝", Vector2(180, 220), _show_loadout, false, 420)
	_screen_button("招募", Vector2(180, 276), _show_town_recruit, recruit_done, 420)
	_screen_button("神殿", Vector2(180, 332), _show_temple, false, 420)
	_screen_button("訓練（行動 -1）", Vector2(180, 388), _show_training, actions_left <= 0, 420)
	_screen_button("外出戰鬥（行動 -1）", Vector2(180, 444), _show_outside_select, actions_left <= 0, 420)
	_screen_button("支線事件（行動 -1）", Vector2(180, 500), _show_side, side_done or actions_left <= 0, 420)
	if round_idx >= schedule.size() and not schedule.is_empty():
		_screen_button("新周回（保留成就道具）", Vector2(180, 556), func() -> void: _start_new_game(ng_cycle + 1), false, 420)
	else:
		_screen_button("出發", Vector2(180, 556), _show_deploy, false, 420)
	_screen_button("賽程與建議", Vector2(700, 500), _show_schedule, false, 300)
	_screen_button("存檔／讀檔", Vector2(700, 562), func() -> void: _show_save_load(true), false, 300)
	_screen_button(_skip_tutorial_label(), Vector2(180, 620), func() -> void: _toggle_skip_tutorial(_show_town), false, 420)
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

# ===== 整裝（表格＋拖曳）與轉職 =====

func _style_box(bg: Color, border: Color, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb

## 可點/可拖的圖示格（Panel＋Label）；meta: src={type,id,slot_kind,slot_idx,label}、tip=浮窗文字
func _icon_box(text: String, pos: Vector2, size: Vector2, bg: Color, border: Color, font_px: int, src: Dictionary, tip: String, badge: String = "", check: bool = false, register: bool = true) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	p.add_theme_stylebox_override("panel", _style_box(bg, border, 3 if check else 2))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.set_meta("src", src)
	p.set_meta("tip", tip)
	var l := Label.new()
	l.text = text
	l.position = Vector2(4, 2)
	l.size = size - Vector2(8, 4)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_px)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	if badge != "":
		var b := Label.new()
		b.text = badge
		b.position = Vector2(size.x - 34, size.y - 20)
		b.size = Vector2(30, 18)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(b)
	if check:
		var c := Label.new()
		c.text = "✓"
		c.position = Vector2(size.x - 26, 0)
		c.size = Vector2(24, 24)
		c.add_theme_font_size_override("font_size", 20)
		c.add_theme_color_override("font_color", Color(1, 0.85, 0.2))
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(c)
	p.gui_input.connect(_on_icon_input.bind(p))
	p.mouse_entered.connect(_show_tooltip.bind(p))
	p.mouse_exited.connect(_hide_tooltip)
	add_child(p)
	if register:
		screen_nodes.append(p)
	return p

func _show_tooltip(p: Panel) -> void:
	var tip := str(p.get_meta("tip", ""))
	if tip == "" or drag_active:
		return
	_hide_tooltip()
	tooltip_panel = Panel.new()
	tooltip_panel.add_theme_stylebox_override("panel", _style_box(Color(0.08, 0.08, 0.12, 0.95), Color(0.9, 0.8, 0.4)))
	tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip_panel.z_index = 90
	tooltip_label = Label.new()
	tooltip_label.text = tip
	tooltip_label.position = Vector2(8, 6)
	tooltip_label.size = Vector2(340, 132)
	tooltip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tooltip_label.add_theme_font_size_override("font_size", 15)
	tooltip_label.add_theme_color_override("font_color", Color.WHITE)
	tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tooltip_panel.add_child(tooltip_label)
	var mp := get_global_mouse_position()
	tooltip_panel.position = Vector2(minf(mp.x + 16, 1280 - 372), minf(mp.y + 18, 720 - 162))
	tooltip_panel.size = Vector2(356, 148)
	add_child(tooltip_panel)

func _hide_tooltip() -> void:
	if tooltip_panel:
		tooltip_panel.queue_free()
		tooltip_panel = null
		tooltip_label = null

func _on_icon_input(event: InputEvent, p: Panel) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var src: Dictionary = p.get_meta("src", {})
		if src.is_empty():
			return
		drag_src = src.duplicate()
		drag_src["rect"] = Rect2(p.position, p.size)
		drag_src["press_pos"] = get_global_mouse_position()
		drag_active = false

func _input(event: InputEvent) -> void:
	if screen not in ["loadout", "drops"] or drag_src.is_empty():
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if not drag_active and get_global_mouse_position().distance_to(drag_src["press_pos"]) > 8:
			drag_active = true
			_hide_tooltip()
			drag_ghost = Label.new()
			drag_ghost.text = str(drag_src.get("label", ""))
			drag_ghost.add_theme_font_size_override("font_size", 16)
			drag_ghost.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
			drag_ghost.z_index = 95
			drag_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(drag_ghost)
		if drag_active and drag_ghost:
			drag_ghost.position = get_global_mouse_position() + Vector2(10, 10)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		var src := drag_src
		var was_drag := drag_active
		drag_src = {}
		drag_active = false
		if drag_ghost:
			drag_ghost.queue_free()
			drag_ghost = null
		if screen == "drops":
			if Rect2(src["rect"]).has_point(get_global_mouse_position()):
				_toggle_drop(src["id"])
		elif was_drag:
			_handle_drop(src, get_global_mouse_position())
		elif Rect2(src["rect"]).has_point(get_global_mouse_position()):
			_handle_icon_click(src)

func _handle_icon_click(src: Dictionary) -> void:
	var m: Dictionary = party[loadout_idx]
	if src["type"] == "slot":
		if not loadout_picked.is_empty():
			_try_equip(loadout_picked, src)
		else:
			_unequip_slot(src)
		return
	# 圖示：已裝備提示卸下方式；不可裝提示原因；其餘點選待放入
	var reason := _equip_reason(m, src)
	if reason == "已裝備":
		loadout_msg = "已裝備。點格子卸下。"
		_show_loadout()
	elif reason != "":
		loadout_msg = "不能裝備：" + reason
		_show_loadout()
	elif not loadout_picked.is_empty() and loadout_picked["type"] == src["type"] and loadout_picked["id"] == src["id"]:
		loadout_picked = {}
		loadout_msg = ""
		_show_loadout()
	else:
		loadout_picked = {"type": src["type"], "id": src["id"]}
		loadout_msg = "已選取「%s」，點%s格放入。" % [src["label"], "紫框" if src["type"] == "passive" else ("技能" if src["type"] == "skill" else "道具")]
		_show_loadout()

func _handle_drop(src: Dictionary, at: Vector2) -> void:
	for s in slot_rects:
		if Rect2(s["rect"]).has_point(at):
			if src["type"] == "slot":
				if s["kind"] == src["slot_kind"] and int(s["idx"]) == int(src["slot_idx"]):
					_show_loadout()
				else:
					loadout_msg = "拖出格子區卸下。"
					_show_loadout()
			else:
				_try_equip({"type": src["type"], "id": src["id"]}, {"slot_kind": s["kind"], "slot_idx": s["idx"]})
			return
	if src["type"] == "slot":
		_unequip_slot(src)  # 拖出格子區＝卸下
	else:
		loadout_msg = "沒有放進格子，已彈回。"
		_show_loadout()

func _equip_reason(m: Dictionary, src: Dictionary) -> String:
	if src["type"] == "passive":
		return Data.can_equip_passive(m, Data.passive_by_id(src["id"]))
	if src["type"] == "skill":
		return Data.can_equip_skill(m, Data.skill_by_id(src["id"]))
	var it := Data.item_by_id(src["id"])
	if it["kind"] != "achievement" and it["id"] not in seen_items and int(inventory.get(it["id"], 0)) == 0 and not it["basic"]:
		return "尚未取得"
	return Data.can_equip_item(m, it, inventory, party, achievements_owned)

func _try_equip(picked: Dictionary, slot: Dictionary) -> void:
	var m: Dictionary = party[loadout_idx]
	var want_kind := "skill" if picked["type"] in ["skill", "passive"] else "item"
	if slot["slot_kind"] != want_kind:
		loadout_msg = "放錯格子：%s只能放進%s格。" % ["技能" if want_kind == "skill" else "道具", "技能" if want_kind == "skill" else "道具"]
		_show_loadout()
		return
	var arr: Array = m["skills"] if want_kind == "skill" else m["items"]
	var idx := int(slot["slot_idx"])
	if picked["type"] == "passive" and idx >= Data.passive_cap(m["job"]):
		loadout_msg = "被動只能放紫框格（前 %d 格）。" % Data.passive_cap(m["job"])
		_show_loadout()
		return
	var occupant := str(arr[idx]) if idx < arr.size() else ""
	if occupant == picked["id"]:
		loadout_picked = {}
		_show_loadout()
		return
	# 替換：先暫時卸下原佔用者再驗證，失敗還原
	if occupant != "":
		arr.erase(occupant)
	var reason := _equip_reason(m, picked)
	if reason != "":
		if occupant != "":
			arr.insert(mini(idx, arr.size()), occupant)
		loadout_msg = "不能裝備：" + reason + "（已彈回）"
		_show_loadout()
		return
	arr.insert(mini(idx, arr.size()), picked["id"])
	loadout_picked = {}
	loadout_msg = "已裝備。"
	if picked["id"] == "hunter_compass" and not compass_bonus_used and town_entered and round_idx < schedule.size():
		actions_left += 1
		compass_bonus_used = true
		loadout_msg = "已裝備，章間行動 +1（剩餘 %d 次）。" % actions_left
	_show_loadout()

func _unequip_slot(src: Dictionary) -> void:
	var m: Dictionary = party[loadout_idx]
	var arr: Array = m["skills"] if src["slot_kind"] == "skill" else m["items"]
	var idx := int(src["slot_idx"])
	if idx < arr.size():
		arr.remove_at(idx)
		Data.normalize_items(m)  # 卸下空間徽章／雙武器等後，超限裝備一併卸下
		loadout_msg = "已卸下。"
	else:
		loadout_msg = ""
	loadout_picked = {}
	_show_loadout()

func _show_loadout() -> void:
	screen = "loadout"
	_clear_screen()
	_set_battle_ui_visible(false)
	_hide_tooltip()
	slot_rects = []
	loadout_idx = clampi(loadout_idx, 0, party.size() - 1)
	var m: Dictionary = party[loadout_idx]
	# 被動固定排在技能格前段（紫框區），卸下主動不會把被動擠出紫框
	m["skills"] = m["skills"].filter(func(sid: String) -> bool: return Data.is_passive(sid)) + m["skills"].filter(func(sid: String) -> bool: return not Data.is_passive(sid))
	var job: Dictionary = Data.JOBS[m["job"]]
	_screen_label("隊伍整裝", Vector2(40, 10), 24)
	_screen_button("回城鎮", Vector2(1060, 6), _show_town, false, 180)
	for i in range(party.size()):
		_small_button(("●" if i == loadout_idx else "") + party[i]["name"], Vector2(40 + i * 96, 44), func() -> void:
			loadout_idx = i
			loadout_picked = {}
			loadout_msg = ""
			_show_loadout(), false, 90)
	var st := Data.member_stats(m)
	_screen_label("%s（%s・%s）Lv%d　HP%d 攻%d 防%d 移%d 射程%d-%d MP%d　技能格%d（被動%d/%d）／道具格%d" % [m["name"], m["branch"], m["job"], m["level"], st["hp"], st["atk"], st["def"], st["move"], st["rmin"], st["rmax"], st["mp"], job["skill_slots"], Data.passive_count(m), Data.passive_cap(m["job"]), Data.item_slots(m)], Vector2(40, 76), 15, 1200)
	# 上方一橫條格子：技能格藍、道具格橘（空間徽章道具格+3，格寬自動縮小）
	var total_slots := int(job["skill_slots"]) + Data.item_slots(m)
	var slot_w := minf(112.0, 1200.0 / float(total_slots) - 8.0)
	for i in range(total_slots):
		var kind := "skill" if i < int(job["skill_slots"]) else "item"
		var idx := i if kind == "skill" else i - int(job["skill_slots"])
		var arr: Array = m["skills"] if kind == "skill" else m["items"]
		var pos := Vector2(44 + i * (slot_w + 8), 104)
		slot_rects.append({"kind": kind, "idx": idx, "rect": Rect2(pos, Vector2(slot_w, 54))})
		var bg := Color(0.16, 0.30, 0.55) if kind == "skill" else Color(0.55, 0.34, 0.14)
		var passive_slot: bool = kind == "skill" and idx < Data.passive_cap(m["job"])
		var slot_border := Color(0.75, 0.4, 1.0) if passive_slot else Color(0.9, 0.8, 0.4)
		if idx < arr.size():
			var is_p: bool = kind == "skill" and Data.is_passive(arr[idx])
			var nm: String = (Data.passive_by_id(arr[idx])["name"] if is_p else Data.skill_by_id(arr[idx])["name"]) if kind == "skill" else Data.item_by_id(arr[idx])["name"]
			var tip: String = (_passive_tip(Data.passive_by_id(arr[idx])) if is_p else _skill_tip(Data.skill_by_id(arr[idx]))) if kind == "skill" else _item_tip(Data.item_by_id(arr[idx]))
			_icon_box(("【被】" if is_p else "") + nm, pos, Vector2(slot_w, 54), Color(0.32, 0.20, 0.48) if is_p else bg.lightened(0.25), slot_border, 15,
				{"type": "slot", "slot_kind": kind, "slot_idx": idx, "label": nm}, tip + "\n點此卸下。")
		else:
			_icon_box("技能格" if kind == "skill" else "道具格", pos, Vector2(slot_w, 54), bg.darkened(0.35), slot_border if passive_slot else Color(0.6, 0.6, 0.6), 13,
				{"type": "slot", "slot_kind": kind, "slot_idx": idx, "label": ""}, "紫框格可裝被動，也可放主動。" if passive_slot else "")
	# 分頁
	_screen_button(("●" if loadout_tab == "skills" else "") + "技能表", Vector2(40, 166), func() -> void:
		loadout_tab = "skills"
		_show_loadout(), false, 200)
	_screen_button(("●" if loadout_tab == "items" else "") + "道具表", Vector2(260, 166), func() -> void:
		loadout_tab = "items"
		_show_loadout(), false, 200)
	if loadout_msg != "":
		_screen_label(loadout_msg, Vector2(490, 178), 17, 750)
	if loadout_tab == "skills":
		_render_skill_table(m)
	else:
		_render_item_table(m)
	queue_redraw()

func _equipped_by(kind: String, id: String) -> String:
	var names: Array = []
	for m in party:
		if id in (m["skills"] if kind == "skill" else m["items"]):
			names.append(m["name"])
	return "、".join(names) if not names.is_empty() else "未裝備"

func _skill_tip(s: Dictionary) -> String:
	var limit := "通用（1–2階，任何職業可裝）" if int(s["tier"]) <= 2 else "專精（限%s）" % s["job"]
	return "%s（%s %d階）\nMP %d（設計尺度）\n%s\n限制：%s；%d級解鎖\n已裝備：%s" % [s["name"], s["job"], s["tier"], s["mp_full"], Data.skill_description(s), limit, Data.tier_unlock_level(int(s["tier"])), _equipped_by("skill", s["id"])]

func _passive_tip(pv: Dictionary) -> String:
	return "%s（被動・%s型）\n%s\n限制：全職業通用，裝紫框技能格；%d級解鎖\n已裝備：%s" % [pv["name"], pv["cat"], pv["desc"], int(pv["unlock"]), _equipped_by("skill", pv["id"])]

func _item_tip(it: Dictionary) -> String:
	if it["kind"] == "achievement":
		return "%s（成就道具・%s）\n%s\n%s\n達成條件：%s\n限制：全支線，每人最多1件，佔道具格，跨周回保留；%s\n裝在：%s" % [it["name"], it["achievement"], it.get("flavor", ""), Data.item_description(it), it["condition"], "已取得" if it["id"] in achievements_owned else "尚未取得", _equipped_by("item", it["id"])]
	var owned := "基礎裝備（不限量）" if it["basic"] else "持有 %d 件" % int(inventory.get(it["id"], 0))
	var fx := Data.item_fx_text(it)
	return "%s\n%s\n%s%s\n限制：%s；%s\n裝在：%s" % [it["name"], it.get("flavor", ""), Data.item_description(it), ("\n實際影響：" + fx) if fx != "" and fx not in Data.item_description(it) else "", "不限支線" if it["limit"] == "全" else "限%s支線" % it["limit"], owned, _equipped_by("item", it["id"])]

func _render_skill_table(m: Dictionary) -> void:
	var jobs := Data.JOB_SKILLS.keys()
	for t in range(7):
		_screen_label("%d階" % (t + 1), Vector2(190 + t * 152, 218), 13, 60)
	for r in range(jobs.size()):
		var jb: String = jobs[r]
		_screen_label(jb, Vector2(40, 244 + r * 38), 15, 95)
		for t in range(7):
			var s := Data.skill_by_id(Data.skill_id(jb, t + 1))
			var equipped: bool = s["id"] in m["skills"]
			var reason := "" if equipped else Data.can_equip_skill(m, s)
			var picked: bool = not loadout_picked.is_empty() and loadout_picked["type"] == "skill" and loadout_picked["id"] == s["id"]
			var bg := Color(0.20, 0.42, 0.30) if equipped else (Color(0.45, 0.38, 0.16) if picked else (Color(0.22, 0.22, 0.26) if reason != "" else Color(0.18, 0.30, 0.52)))
			var border := Color(1, 0.85, 0.2) if picked or equipped else Color(0.55, 0.55, 0.6)
			_icon_box(s["name"], Vector2(140 + t * 152, 238 + r * 38), Vector2(144, 34), bg, border, 14,
				{"type": "skill", "id": s["id"], "label": s["name"]}, _skill_tip(s) + (("\n不可裝：" + reason) if reason != "" else ""), "", equipped)
	# 被動列（獨立池18種，全職業通用；只能放紫框格，不強制裝）
	_screen_label("被動（%d/%d）" % [Data.passive_count(m), Data.passive_cap(m["job"])], Vector2(40, 596), 15, 95)
	for i in range(Data.PASSIVES.size()):
		var pv: Dictionary = Data.PASSIVES[i]
		var equipped2: bool = pv["id"] in m["skills"]
		var reason2 := "" if equipped2 else Data.can_equip_passive(m, pv)
		var picked2: bool = not loadout_picked.is_empty() and loadout_picked["type"] == "passive" and loadout_picked["id"] == pv["id"]
		var bg2 := Color(0.20, 0.42, 0.30) if equipped2 else (Color(0.45, 0.38, 0.16) if picked2 else (Color(0.22, 0.22, 0.26) if reason2 != "" else Color(0.32, 0.20, 0.48)))
		var border2 := Color(1, 0.85, 0.2) if picked2 or equipped2 else Color(0.75, 0.4, 1.0)
		_icon_box(pv["name"], Vector2(140 + (i % 9) * 118, 584 + (i / 9) * 40), Vector2(112, 36), bg2, border2, 13,
			{"type": "passive", "id": pv["id"], "label": pv["name"]}, _passive_tip(pv) + (("\n不可裝：" + reason2) if reason2 != "" else ""), "", equipped2)

func _render_item_table(m: Dictionary) -> void:
	# 武器/防具再以職業支線分區；特殊品/工具各一區
	var sections := [
		["武器・近戰", "weapon", "近戰"], ["武器・遠攻", "weapon", "遠攻"], ["武器・輔助", "weapon", "輔助"],
		["防具・全支線", "armor", "全"], ["防具・近戰重甲", "armor", "近戰"],
		["特殊品", "special", ""], ["工具", "tool", ""], ["成就道具", "achievement", ""],
	]
	var y := 238.0
	for sec in sections:
		var ids: Array = []
		if sec[1] == "achievement":
			ids = Data.ACHIEVEMENT_ITEMS.duplicate()
		else:
			for e in Data.ITEMS:
				if e[2] == sec[1] and (sec[2] == "" or e[3] == sec[2]):
					ids.append(e[0])
		_screen_label(sec[0], Vector2(28, y + 6), 14, 108)
		for i in range(ids.size()):
			var it := Data.item_by_id(ids[i])
			var owned := int(inventory.get(it["id"], 0))
			var seen: bool = it["kind"] == "achievement" or it["basic"] or it["id"] in seen_items or owned > 0
			var equipped: bool = it["id"] in m["items"]
			var reason := "" if equipped else _equip_reason(m, {"type": "item", "id": it["id"]})
			var picked: bool = not loadout_picked.is_empty() and loadout_picked["type"] == "item" and loadout_picked["id"] == it["id"]
			var pos := Vector2(140 + (i % 11) * 102, y + (i / 11) * 42)
			if not seen:
				_icon_box("？？？", pos, Vector2(96, 38), Color(0.05, 0.05, 0.07), Color(0.3, 0.3, 0.35), 15,
					{"type": "item", "id": it["id"], "label": "？？？"}, "尚未取得。", "0")
			else:
				var bg := Color(0.20, 0.42, 0.30) if equipped else (Color(0.45, 0.38, 0.16) if picked else (Color(0.22, 0.22, 0.26) if reason != "" else (Color(0.45, 0.36, 0.10) if it["kind"] == "achievement" else Color(0.50, 0.32, 0.14))))
				var border := Color(1, 0.85, 0.2) if picked or equipped or it["kind"] == "achievement" else Color(0.55, 0.55, 0.6)
				_icon_box(it["name"], pos, Vector2(96, 38), bg, border, 13,
					{"type": "item", "id": it["id"], "label": it["name"]}, _item_tip(it) + (("\n不可裝：" + reason) if reason != "" else ""),
					"∞" if it["basic"] else (str(1 if it["id"] in achievements_owned else 0) if it["kind"] == "achievement" else str(owned)), equipped)
		y += ceil(float(ids.size()) / 11.0) * 42 + 4

# ===== 轉職（城鎮獨立，不扣行動；對話框占位，劇情之後再做） =====

func _show_class_change() -> void:
	screen = "class_change"
	_clear_screen()
	_set_battle_ui_visible(false)
	class_idx = clampi(class_idx, 0, party.size() - 1)
	var m: Dictionary = party[class_idx]
	_screen_label("轉職", Vector2(140, 40), 34)
	for i in range(party.size()):
		_small_button(("●" if i == class_idx else "") + party[i]["name"], Vector2(140 + i * 110, 96), func() -> void:
			class_idx = i
			pending_job = ""
			_show_class_change(), false, 104)
	# 對話框占位（未來劇情：公會櫃台轉職儀式）
	var panel := Panel.new()
	panel.position = Vector2(140, 150)
	panel.size = Vector2(1000, 110)
	panel.add_theme_stylebox_override("panel", _style_box(Color(0.10, 0.10, 0.16, 0.95), Color(0.9, 0.8, 0.4)))
	add_child(panel)
	screen_nodes.append(panel)
	var dlg := "公會櫃台：「%s 現在是%s。想轉成哪個職業？」" % [m["name"], m["job"]]
	if pending_job != "":
		dlg = "公會櫃台：「%s 從%s轉職為%s，確定嗎？不合的技能與道具會自動卸下。」" % [m["name"], m["job"], pending_job]
	_screen_label(dlg, Vector2(170, 185), 22, 940)
	var jobs := Data.allowed_jobs(m)
	for i in range(jobs.size()):
		var jb: String = jobs[i]
		var j: Dictionary = Data.JOBS[jb]
		_screen_button("%s%s（技能格%d／道具格%d）" % ["●" if jb == m["job"] else "", jb, j["skill_slots"], j["item_slots"]],
			Vector2(140 + (i % 3) * 350, 292 + (i / 3) * 62), func() -> void:
				pending_job = jb
				_show_class_change(), jb == m["job"], 330)
	if pending_job != "":
		_screen_button("確認", Vector2(140, 492), func() -> void:
			m["job"] = pending_job
			Data.cleanup_loadout(m)
			town_msg = "%s 轉職為%s。" % [m["name"], pending_job]
			pending_job = ""
			_show_town(), false, 330)
	_screen_button("回城鎮", Vector2(140, 560), _show_town, false, 330)
	queue_redraw()


# ===== 城鎮招募 =====

func _show_town_recruit() -> void:
	screen = "town_recruit"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label("招募", Vector2(180, 60), 32)
	if recruit_done:
		_screen_label("本次停留已招募，下次再來。", Vector2(180, 140), 20)
	elif town_candidate.is_empty():
		_screen_label("選支線後隨機一位候選。拒絕後本次不刷新。", Vector2(180, 140), 20, 900)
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
		_screen_label("%s（%s・%s）\n%s" % [c["name"], c["branch"], c["job"], c["bg"]], Vector2(180, 160), 24, 900)
		_screen_button("接受", Vector2(180, 360), func() -> void:
			party.append(Data.make_member(town_candidate))
			town_msg = "%s 加入隊伍（隊伍 %d 人）。" % [town_candidate["name"], party.size()]
			town_candidate = {}
			recruit_done = true
			_show_town())
		_screen_button("拒絕", Vector2(620, 360), func() -> void:
			town_msg = "拒絕了 %s。" % town_candidate["name"]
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
	_screen_label("神殿・經驗轉移", Vector2(120, 40), 28)
	_screen_label("來源：", Vector2(120, 100), 19)
	_screen_label("目標：", Vector2(680, 100), 19)
	for i in range(party.size()):
		var m: Dictionary = party[i]
		_small_button("%s%s Lv%d 經驗%d（距下一級%d）" % ["●" if i == temple_src else "", m["name"], m["level"], m["exp"], Data.exp_to_next(m)], Vector2(120, 140 + i * 34), func() -> void:
			temple_src = i
			_show_temple(), false, 420)
		_small_button("%s%s Lv%d 經驗%d（距下一級%d）" % ["●" if i == temple_tgt else "", m["name"], m["level"], m["exp"], Data.exp_to_next(m)], Vector2(680, 140 + i * 34), func() -> void:
			temple_tgt = i
			_show_temple(), false, 420)
	var preview := "選來源與目標。"
	var can := temple_src >= 0 and temple_tgt >= 0 and temple_src != temple_tgt and int(party[temple_src]["exp"]) > 0
	if temple_src >= 0 and temple_tgt >= 0 and temple_src != temple_tgt:
		var src: Dictionary = party[temple_src]
		var tgt: Dictionary = party[temple_tgt]
		var gain := Data.temple_gain(int(src["exp"]))
		preview = "%s 經驗 %d → 回初始 Lv1；%s 得到 %d，經驗 %d→%d（Lv%d→Lv%d）；損失 %d。" % [src["name"], src["exp"], tgt["name"], gain, tgt["exp"], int(tgt["exp"]) + gain, tgt["level"], Data.level_from_exp(int(tgt["exp"]) + gain), int(src["exp"]) - gain]
	_screen_label(preview, Vector2(120, 460), 20, 1000)
	_screen_button("確認", Vector2(120, 540), func() -> void:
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
	_screen_label("訓練", Vector2(140, 40), 30)
	_screen_label("已選 %d 人，經驗池 %d，每人 +%d（%d%%）" % [count, pool, base, int(round(Data.train_share(count) * 100.0))], Vector2(140, 95), 19, 1040)
	for i in range(party.size()):
		var m: Dictionary = party[i]
		var picked: bool = i in train_selected
		var amount := Data.catchup_amount(m, party, base) if picked else 0
		var bonus := "（追趕×1.5）" if picked and amount > base else ""
		var row_txt := "%s%s Lv%d（距下一級%d）" % ["○", m["name"], m["level"], Data.exp_to_next(m)]
		if picked:
			var pv := Data.training_preview(m, amount)
			var tier_txt := "  %d階技能開放！" % int(pv["new_tier"]) if int(pv["new_tier"]) > 0 else ""
			row_txt = "●%s +%d Lv%d→%d%s%s（距下一級%d）" % [m["name"], amount, m["level"], pv["level"], tier_txt, bonus, pv["to_next"]]
		_small_button(row_txt, Vector2(140 + (i % 2) * 520, 150 + (i / 2) * 38), func() -> void:
			if i in train_selected:
				train_selected.erase(i)
			else:
				train_selected.append(i)
			_show_training(), false, 500)
	var confirm_y := 170 + int(ceil(float(party.size()) / 2.0)) * 38
	_screen_button("開始訓練", Vector2(140, confirm_y), func() -> void:
		_spend_town_action("training")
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
	_screen_button("回城鎮", Vector2(720, confirm_y), _show_town, false, 320)
	queue_redraw()

# ===== 外出與掉落 =====

func _show_outside_select() -> void:
	screen = "outside_select"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label("外出戰鬥", Vector2(180, 60), 34)
	# 對話框占位（未來劇情：隊員詢問探索地點）
	var panel := Panel.new()
	panel.position = Vector2(180, 150)
	panel.size = Vector2(920, 120)
	panel.add_theme_stylebox_override("panel", _style_box(Color(0.10, 0.10, 0.16, 0.95), Color(0.9, 0.8, 0.4)))
	add_child(panel)
	screen_nodes.append(panel)
	var speaker := "米菈"
	for m in party:
		if m["name"] != "洛恩":
			speaker = m["name"]
			break
	_screen_label("%s：「洛恩，我們要去哪裡探索？」" % speaker, Vector2(220, 195), 26, 840)
	_screen_button("平原", Vector2(220, 330), func() -> void:
		_spend_town_action("outside")
		_start_battle("outside_plains"), actions_left <= 0, 360)
	_screen_button("洞窟", Vector2(660, 330), func() -> void:
		_spend_town_action("outside")
		_start_battle("outside_cave"), actions_left <= 0, 360)
	_screen_button("回城鎮", Vector2(220, 450), _show_town, false, 360)
	queue_redraw()

func _show_drops() -> void:
	screen = "drops"
	_clear_screen()
	_set_battle_ui_visible(false)
	var spec := Data.drop_spec(drop_kind, Data.party_has_wanbao(party))
	drop_picks = int(spec["picks"])
	drop_next = "schedule" if drop_kind == "tutorial" else "town"
	# 無章節池鎖定：稀有度權重隨輪次提高；抽選優先未持有種類、持有滿2件不掉、基礎不進池
	drop_choices = Data.draw_drops(rng, inventory, drop_round, int(spec["choices"]))
	drop_selected = []
	_render_drops()

func _render_drops() -> void:
	_clear_screen()
	var need := mini(drop_picks, drop_choices.size())
	# 已收集種數放右上（版本號下方）；標題只留「選擇 N 件帶走」，不重複寫掉落幾選幾
	var collected := _screen_label("已收集 %d／%d 種" % [Data.collected_kinds(inventory), Data.ITEMS.size()], Vector2(890, 52), 20, 300)
	collected.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if drop_choices.is_empty():
		_screen_label("本次無掉落。", Vector2(180, 180), 22)
		_screen_button("查看賽程" if drop_next == "schedule" else "回城鎮", Vector2(460, 360), _after_drops)
	else:
		_screen_label("選擇 %d 件帶走（目前 %d／%d）" % [need, drop_selected.size(), need], Vector2(90, 52), 28, 700)
		for i in range(drop_choices.size()):
			var it := Data.item_by_id(drop_choices[i])
			var owned := int(inventory.get(it["id"], 0))
			var picked: bool = it["id"] in drop_selected
			var limit_txt := "不限支線" if it["limit"] == "全" else "限%s" % it["limit"]
			var fx := Data.item_fx_text(it)
			var desc := Data.item_description(it)
			# 名稱下先風味句，再效果說明；類別不顯示，限制與持有數統一放右上
			var body := "%s%s\n%s\n%s%s" % [it["name"], "（新）" if owned == 0 else "", it.get("flavor", ""),
				desc, ("\n實際影響：" + fx) if fx != "" and fx not in desc else ""]
			var pos := Vector2(90 + (i % 3) * 380, 150 + (i / 3) * 196)
			var card := _icon_box(body, pos, Vector2(356, 176),
				Color(0.48, 0.38, 0.14) if picked else Color(0.16, 0.18, 0.26),
				Color(1, 0.85, 0.2) if picked else Color(0.55, 0.55, 0.6), 16,
				{"type": "drop", "id": it["id"], "label": it["name"]}, _item_tip(it), "", picked)
			# 卡片內文靠左上，取代置中
			var lbl: Label = card.get_child(0)
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			lbl.position = Vector2(14, 12)
			lbl.size = Vector2(356 - 28, 176 - 24)
			lbl.add_theme_constant_override("line_spacing", -3)
			lbl.clip_text = true
			# 右上：支線限制＋目前持有數（選中打勾在最右，文字留邊避開）
			var corner := Label.new()
			corner.text = "%s・持有 %d" % [limit_txt, owned]
			corner.position = Vector2(356 - 196, 10)
			corner.size = Vector2(164, 22)
			corner.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			corner.add_theme_font_size_override("font_size", 15)
			corner.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
			corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(corner)
		_screen_button("確認", Vector2(460, 560), _confirm_drops, drop_selected.size() != need, 360)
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
		if id not in seen_items:
			seen_items.append(id)
		names.append(Data.item_by_id(id)["name"])
	town_msg = "取得道具：%s。" % "、".join(names)
	if Data.collected_kinds(inventory) >= Data.ITEMS.size():
		var granted_nm := _grant_achievement("wanbao")
		if granted_nm != "":
			town_msg += "集滿60種！成就達成，取得成就道具：%s！" % granted_nm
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
	_screen_label("支線事件", Vector2(140, 60), 30)
	_screen_label("城鎮小酒館的老闆奧蘭多曾是劍聖。\n他看著你們討論賽程的熱情，擦著杯子說：\n「年輕人，冠軍不是靠嘴的。……不過，我這把老骨頭，倒想再陪你們走一程。」\n\n奧蘭多（近戰・劍士）加入隊伍，全隊恢復。", Vector2(140, 140), 22, 980)
	_screen_button("邀請奧蘭多加入", Vector2(140, 460), func() -> void:
		_spend_town_action("side")
		side_done = true
		var m := Data.make_member(Flow.ORLANDO)
		m["exp"] = 1000
		m["level"] = 2
		party.append(m)
		_recover_party()
		town_msg = "奧蘭多加入隊伍（隊伍 %d 人），全隊恢復。" % party.size()
		_show_town(), actions_left <= 0, 480)
	_screen_button("回城鎮", Vector2(680, 460), _show_town, false, 320)
	queue_redraw()

# ===== 選人出戰＋出發主戰鬥 =====

func _show_deploy() -> void:
	screen = "deploy"
	_clear_screen()
	_set_battle_ui_visible(false)
	var entry: Dictionary = schedule[round_idx]
	_screen_label("選人出戰", Vector2(140, 40), 32)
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
	_screen_button("出發", Vector2(140, 560), func() -> void:
		pre_battle = _state_dict()
		_save_slot(3)
		Data.track_depart(run_tracking, actions_left)
		_start_battle("main"), not ok, 440)
	_screen_button("回城鎮", Vector2(640, 560), _show_town, false, 320)
	queue_redraw()

# ===== 存檔／讀檔（3 手動槽＋自動槽，不做戰鬥中存檔） =====

func _state_dict() -> Dictionary:
	return JSON.parse_string(JSON.stringify({
		"party": party, "inventory": inventory, "seen_items": seen_items, "schedule": schedule,
		"round_idx": round_idx, "actions_left": actions_left,
		"recruit_done": recruit_done, "side_done": side_done,
		"deployed": deployed, "town_entered": town_entered,
		"achievements_owned": achievements_owned, "run_tracking": run_tracking,
		"ng_cycle": ng_cycle, "compass_bonus_used": compass_bonus_used,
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
	seen_items = d.get("seen_items", [])
	if seen_items.is_empty():  # 舊存檔：由基礎＋持有＋已裝備推回曾持有
		seen_items = Data.BASIC_ITEMS.duplicate()
		for iid in inventory.keys():
			if iid not in seen_items:
				seen_items.append(iid)
		for m in party:
			for iid in m.get("items", []):
				if iid not in seen_items:
					seen_items.append(iid)
	schedule = d.get("schedule", [])
	for e in schedule:
		e["round"] = int(e["round"])
	round_idx = int(d.get("round_idx", 0))
	actions_left = int(d.get("actions_left", 4))
	recruit_done = bool(d.get("recruit_done", false))
	side_done = bool(d.get("side_done", false))
	deployed = d.get("deployed", [])
	town_entered = bool(d.get("town_entered", true))
	for aid in d.get("achievements_owned", []):
		if str(aid) in Data.ACHIEVEMENT_ITEMS and str(aid) not in achievements_owned:
			achievements_owned.append(str(aid))
	_save_achievements_meta()
	run_tracking = Data.new_run_tracking()
	for k in d.get("run_tracking", {}).keys():
		run_tracking[k] = d["run_tracking"][k]
	for k in ["outside_actions", "total_actions"]:
		run_tracking[k] = int(run_tracking.get(k, 0))
	ng_cycle = int(d.get("ng_cycle", 0))
	compass_bonus_used = bool(d.get("compass_bonus_used", false))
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
	var cycle_txt := "第%d周回・" % (int(d.get("ng_cycle", 0)) + 1) if int(d.get("ng_cycle", 0)) > 0 else ""
	return "%s%s・隊伍 %d 人・行動 %d・%s" % [cycle_txt, round_txt, d.get("party", []).size(), int(d.get("actions_left", 4)), String(d.get("saved_at", "")).replace("T", " ")]

func _show_save_load(can_save: bool) -> void:
	screen = "save_load"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label("存檔／讀檔", Vector2(120, 50), 28)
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
