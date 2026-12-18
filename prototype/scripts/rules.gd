class_name Rules
extends RefCounted
## 純邏輯規則層：不依賴場景節點，可獨立測試。
## 地圖以字串陣列表示：. 平地 / G 草地(可點燃) / F 森林(難燃) / R 岩石(不可通行) / W 水(不可通行)

const TERRAIN := {
	".": {"name": "平地", "cost": 1, "def": 0, "passable": true},
	"G": {"name": "草地", "cost": 1, "def": 0, "passable": true},
	"F": {"name": "森林", "cost": 2, "def": 2, "passable": true},
	"R": {"name": "岩石", "cost": 99, "def": 0, "passable": false},
	"W": {"name": "水域", "cost": 99, "def": 0, "passable": false},
}

static func map_size(map_rows: Array) -> Vector2i:
	return Vector2i(String(map_rows[0]).length(), map_rows.size())

static func terrain_at(map_rows: Array, pos: Vector2i) -> Dictionary:
	var s := map_size(map_rows)
	if pos.x < 0 or pos.y < 0 or pos.x >= s.x or pos.y >= s.y:
		return {}
	return TERRAIN[String(map_rows[pos.y])[pos.x]]

static func manhattan(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)

## Dijkstra 移動範圍。units: Array[Dictionary]，每單位需有 pos:Vector2i, team:String。
## 敵方單位格不可通過；我方單位格可通過但不可停留；起點可停留。
static func move_range(map_rows: Array, unit: Dictionary, units: Array) -> Dictionary:
	var start: Vector2i = unit["pos"]
	var budget: int = maxi(0, int(unit["move"]) - int(unit.get("slow", 0)))
	var occupied := {}
	for u in units:
		if u["hp"] > 0 and u["pos"] != start:
			occupied[u["pos"]] = u["team"]
	var cost := {start: 0}
	var frontier: Array[Vector2i] = [start]
	while not frontier.is_empty():
		var cur: Vector2i = frontier.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt: Vector2i = cur + d
			var t := terrain_at(map_rows, nxt)
			if t.is_empty() or not t["passable"]:
				continue
			if occupied.has(nxt) and occupied[nxt] != unit["team"]:
				continue
			var step_cost := int(t["cost"])
			if String(t["name"]) == "森林" and ("passive_forest_walk" in unit.get("passives", []) or "passive_terrain_free" in unit.get("passives", [])):
				step_cost = 1
			var nc: int = cost[cur] + step_cost
			if nc > budget:
				continue
			if not cost.has(nxt) or nc < cost[nxt]:
				cost[nxt] = nc
				frontier.append(nxt)
	var result := {}
	for p in cost.keys():
		if p == start or not occupied.has(p):
			result[p] = cost[p]
	return result

## 射程內目標格（菱形範圍，min_range..max_range）
static func range_tiles(map_rows: Array, from: Vector2i, min_r: int, max_r: int) -> Array:
	var tiles: Array = []
	var s := map_size(map_rows)
	for y in range(s.y):
		for x in range(s.x):
			var p := Vector2i(x, y)
			var d := manhattan(from, p)
			if d >= min_r and d <= max_r:
				tiles.append(p)
	return tiles

static func _adjacent_terrain(map_rows: Array, pos: Vector2i, terrain_name: String) -> bool:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var t := terrain_at(map_rows, pos + d)
		if not t.is_empty() and String(t["name"]) == terrain_name:
			return true
	return false

## 傷害公式【已定】：傷害＝攻擊總值－防禦總值，最低保底為攻擊總值的 10%（無條件進位、至少 1）。
## 攻擊總值含被動等地形／狀態加成；防禦總值含地形防禦、岩壁掩護與守勢加成。
static func attack_total(map_rows: Array, attacker: Dictionary) -> int:
	var atk_bonus := 0
	var ap: Array = attacker.get("passives", [])
	var at := terrain_at(map_rows, attacker["pos"])
	if "passive_grass_wind" in ap and not at.is_empty() and String(at["name"]) == "草地":
		atk_bonus += 2
	if "passive_water" in ap and _adjacent_terrain(map_rows, attacker["pos"], "水域"):
		atk_bonus += 3
	if "passive_lowhp" in ap and int(attacker["hp"]) * 10 < int(attacker["max_hp"]) * 3:
		atk_bonus += 4
	if "passive_first_strike" in ap and not bool(attacker.get("struck", false)):
		atk_bonus += 4
	return int(attacker["atk"]) + atk_bonus

static func defense_total(map_rows: Array, defender: Dictionary) -> int:
	var t := terrain_at(map_rows, defender["pos"])
	var total: int = int(defender["def"]) + int(t.get("def", 0))
	if "passive_rock" in defender.get("passives", []) and _adjacent_terrain(map_rows, defender["pos"], "岩石"):
		total += 3
	if bool(defender.get("stance", false)):
		total += STANCE_DEF_BONUS
	if is_immovable(defender):
		total += IMMOVABLE_DEF_BONUS
	return total

const IMMOVABLE_DEF_BONUS := 6 # 不動如山防禦大升（原型尺度，待平衡）

static func is_immovable(unit: Dictionary) -> bool:
	return int(unit.get("immovable_turns", 0)) > 0

## 掩護：被掩護者下一次受攻擊傷害改由掩護者承受（只攔截傷害，
## 擊退／緩速等附加效果仍作用於原目標）；掩護持續到被觸發或掩護者倒地。
static func coverer_of(unit: Dictionary) -> Dictionary:
	var c: Variant = unit.get("covered_by", null)
	if c == null or c == unit or int(c.get("hp", 0)) <= 0 or c.get("team", "") != unit.get("team", ""):
		return {}
	return c

## 不敗旗幟：受到的傷害減輕30%（四捨五入、至少1）；固定傷害（反傷/燃燒）同樣減輕
static func reduce_damage(defender: Dictionary, amount: int) -> int:
	if "undefeated_banner" in defender.get("items", []):
		return maxi(1, int(round(float(amount) * 0.7)))
	return amount

static func damage(map_rows: Array, attacker: Dictionary, defender: Dictionary) -> int:
	var atk_total := attack_total(map_rows, attacker)
	var floor_dmg := maxi(1, int(ceil(float(atk_total) * 0.1)))
	return reduce_damage(defender, maxi(floor_dmg, atk_total - defense_total(map_rows, defender)))

## ---- 暴擊【已定】：不做命中率（攻擊必中，不做方向／職業命中加成），做暴擊率 ----
## 基礎暴擊率 10%、暴擊傷害 1.5 倍（四捨五入、至少 1），敵我皆適用。
## 判定以一次行動為單位：多目標技能全體同判，讓演出橫幅與結算一致。
## 反擊可暴擊（依反擊者暴擊率）；荊棘反傷、燃燒／中毒等固定傷害與治療不暴擊；
## Boss 大招已含倍率，不再暴擊（畫面層處理）。
## 提升來源：道具遠望鏡 +10%、殺意之心 +15%（可疊加）；被動「首擊鋒芒」第一次攻擊 +20%。
const BASE_CRIT_RATE := 10

static func crit_rate(unit: Dictionary) -> int:
	var rate := BASE_CRIT_RATE + int(unit.get("crit_bonus", 0))
	if "far_sight_lens" in unit.get("items", []):
		rate += 10
	if "calm_heart" in unit.get("items", []): # 殺意之心（舊 id 保留相容存檔）
		rate += 15
	if "passive_first_strike" in unit.get("passives", []) and not bool(unit.get("struck", false)):
		rate += 20
	return clampi(rate, 0, 100)

static func roll_crit(rng: RandomNumberGenerator, unit: Dictionary) -> bool:
	return rng != null and rng.randf() * 100.0 < float(crit_rate(unit))

static func crit_damage(amount: int) -> int:
	return maxi(1, int(round(float(amount) * 1.5)))

## ---- 反擊【已定】：基本規則不反擊，反擊只來自打造來源 ----
## 被動「受擊反擊」30%／道具「決鬥手套」50%／重裝「守勢」期間 50%；
## 多來源取最高、不疊加。攻擊者在反擊者射程內、反擊者未倒地才反擊；
## 反擊傷害＝反擊者普通傷害×比例（四捨五入、至少 1），反擊不觸發反擊。
## 荊棘甲反傷為獨立效果：受近戰（距離 1）攻擊時固定反傷（設計 50、原型 5），與反擊可同時發生。
const THORN_REFLECT := 5 # 原型尺度（設計尺度 50）
const STANCE_DEF_BONUS := 3 # 原型尺度（設計尺度約 +30，待平衡）

static func counter_rate(unit: Dictionary) -> int:
	var rate := 0
	if "passive_counter" in unit.get("passives", []):
		rate = maxi(rate, 30)
	if "lucky_dice" in unit.get("items", []): # 決鬥手套（舊 id 保留相容存檔）
		rate = maxi(rate, 50)
	if bool(unit.get("stance", false)):
		rate = maxi(rate, 50)
	return rate

static func counter_damage(map_rows: Array, defender: Dictionary, attacker: Dictionary) -> int:
	var rate := counter_rate(defender)
	if rate <= 0 or int(defender["hp"]) <= 0 or int(attacker["hp"]) <= 0:
		return 0
	if defender["team"] == attacker["team"]:
		return 0
	var d := manhattan(defender["pos"], attacker["pos"])
	if d < int(defender["min_range"]) or d > int(defender["max_range"]):
		return 0
	return maxi(1, int(round(float(damage(map_rows, defender, attacker)) * float(rate) / 100.0)))

## 一次攻擊的完整結算：先扣目標 HP，目標未倒地才結算反擊與荊棘反傷（打在攻擊者身上）。
## amount 由呼叫端算好（普通攻擊／技能／Boss 大招皆可，暴擊倍率已含在 amount 內，
## crit 只決定飄字標示）；回傳 effects 供畫面飄字。
## 反擊可暴擊（傳入 rng 時依反擊者暴擊率判定）；反擊與反傷本身不再觸發任何反擊／反傷。
static func resolve_attack(map_rows: Array, attacker: Dictionary, defender: Dictionary, amount: int, rng: RandomNumberGenerator = null, crit: bool = false) -> Array:
	var effects: Array = []
	var coverer := coverer_of(defender)
	if not coverer.is_empty():
		defender["covered_by"] = null
		defender = coverer
		effects.append({"unit": defender, "text": "掩護！", "kind": "status"})
	defender["hp"] = maxi(0, int(defender["hp"]) - amount)
	effects.append({"unit": defender, "text": ("暴擊 -%d" % amount) if crit else ("-%d" % amount), "kind": "crit" if crit else "damage"})
	if int(defender["hp"]) > 0 and int(attacker["hp"]) > 0:
		var cdmg := counter_damage(map_rows, defender, attacker)
		if cdmg > 0:
			var counter_crit := roll_crit(rng, defender)
			if counter_crit:
				cdmg = crit_damage(cdmg)
			attacker["hp"] = maxi(0, int(attacker["hp"]) - cdmg)
			effects.append({"unit": attacker, "text": ("暴擊 -%d 反擊" % cdmg) if counter_crit else ("-%d 反擊" % cdmg), "kind": "counter"})
		if int(attacker["hp"]) > 0 and "thorn_armor" in defender.get("items", []) and manhattan(attacker["pos"], defender["pos"]) <= 1:
			var reflect := reduce_damage(attacker, THORN_REFLECT)
			attacker["hp"] = maxi(0, int(attacker["hp"]) - reflect)
			effects.append({"unit": attacker, "text": "-%d 反傷" % reflect, "kind": "counter"})
	return effects

## 最強火力只加倍攻擊、不加倍治療：治療公式以加倍前攻擊計
static func heal_atk(unit: Dictionary) -> int:
	return int(unit["atk"]) / 2 if "strongest_firepower" in unit.get("items", []) else int(unit["atk"])

static func heal_amount(healer: Dictionary) -> int:
	return heal_atk(healer) + 6 + (3 if "passive_heal_up" in healer.get("passives", []) else 0)

## 治療者可治療自己：有效射程下限為 0（含自身格）；攻擊者照 min_range。
static func effective_min_range(unit: Dictionary) -> int:
	return 0 if unit.get("healer", false) else int(unit["min_range"])

## 目前位置可行動的目標：治療者找我方（含自己，滿血除外），攻擊者找敵方。
static func action_targets(unit: Dictionary, units: Array) -> Array:
	var result: Array = []
	var want_team := "ally" if unit.get("healer", false) else "enemy"
	for u in units:
		if u["hp"] <= 0 or u["team"] != want_team:
			continue
		if unit.get("healer", false) and u["hp"] >= u["max_hp"]:
			continue
		var d := manhattan(unit["pos"], u["pos"])
		if d >= effective_min_range(unit) and d <= int(unit["max_range"]):
			result.append(u)
	return result

## 簡單敵方 AI：選「移動後能攻擊、傷害最高」的行動；打不到就朝最近我方靠近。
## 回傳 {move_to: Vector2i, target: Dictionary or null}
static func enemy_decide(map_rows: Array, unit: Dictionary, units: Array) -> Dictionary:
	var reach := move_range(map_rows, unit, units)
	var best := {"move_to": unit["pos"], "target": null, "score": -9999}
	# 挑釁：下回合優先攻擊挑釁者（打不到就朝挑釁者靠近）
	var taunter: Variant = unit.get("taunted_by", null)
	if taunter != null and (taunter["hp"] <= 0 or taunter["team"] == unit["team"]):
		taunter = null
	for p in reach.keys():
		for u in units:
			if u["team"] == unit["team"] or u["hp"] <= 0:
				continue
			if taunter != null and u != taunter:
				continue
			var d := manhattan(p, u["pos"])
			if d >= int(unit["min_range"]) and d <= int(unit["max_range"]):
				# 被掩護目標的傷害實際打在掩護者身上，評分以掩護者為準
				var eff := coverer_of(u)
				if eff.is_empty():
					eff = u
				var dmg := damage(map_rows, unit, eff)
				# 反擊風險：實際承受者未倒地且在反擊射程內時，扣分（站位以移動後位置 p 計）
				var counter_risk := 0
				if dmg < int(eff["hp"]) and counter_rate(eff) > 0:
					var cd := manhattan(eff["pos"], p)
					if cd >= int(eff["min_range"]) and cd <= int(eff["max_range"]):
						counter_risk = maxi(1, int(round(float(damage(map_rows, eff, unit)) * float(counter_rate(eff)) / 100.0)))
				var score := dmg * 10 + (100 if dmg >= eff["hp"] else 0) - counter_risk * 6 - int(reach[p])
				if score > best["score"]:
					best = {"move_to": p, "target": u, "score": score}
	if best["target"] != null:
		return best
	# 打不到：往最近敵方靠近（移動後距離最小，次選地形防禦高）
	var nearest: Dictionary = {}
	var nd := 9999
	for u in units:
		if u["team"] != unit["team"] and u["hp"] > 0 and (taunter == null or u == taunter):
			var d := manhattan(unit["pos"], u["pos"])
			if d < nd:
				nd = d
				nearest = u
	if nearest.is_empty():
		return best
	for p in reach.keys():
		var d := manhattan(p, nearest["pos"])
		var t := terrain_at(map_rows, p)
		var score := -d * 10 + int(t.get("def", 0)) * 2 - int(reach[p])
		if score > best["score"]:
			best = {"move_to": p, "target": null, "score": score}
	return best

static func check_victory(units: Array) -> String:
	var ally_alive := false
	var enemy_alive := false
	for u in units:
		if u["hp"] > 0:
			if u["team"] == "ally":
				ally_alive = true
			else:
				enemy_alive = true
	if not enemy_alive:
		return "win"
	if not ally_alive:
		return "lose"
	return ""

## ---- 技能（v3 代表技能，依 SKILLS.md；數值草案待平衡）----
## MP 草案：上限依職業（畫面層設定），每回合自然回復 MP_REGEN。
const MP_REGEN := 4 # 舊常數保留相容；實際回復為上限10%
const SKILLS := {
	"thrust": {"name": "突刺", "mp": 5, "desc": "直線2格穿透，低傷害"},
	"minor_heal": {"name": "初階治療", "mp": 5, "desc": "射程0-2（含自己）低回復，通用技能射程以技能為準"},
	"shield_bash": {"name": "盾擊", "mp": 4, "desc": "射程1，低傷害＋擊退1格（撞牆追加傷害）"},
	"stance": {"name": "守勢", "mp": 6, "desc": "自身：防禦提升、移動歸零，期間被攻擊時反擊50%傷害"},
	"taunt": {"name": "挑釁", "mp": 9, "desc": "周圍2格敵人下回合優先攻擊自己"},
	"pin_arrow": {"name": "釘足箭", "mp": 8, "desc": "射程2-3，低傷害＋目標下回合移動-2"},
	"lob": {"name": "拋射", "mp": 6, "desc": "環形3-4，越過障礙與單位，低傷害"},
	"heal": {"name": "治療", "mp": 12, "desc": "射程0-2（含自己）中回復"},
	"cross_heal": {"name": "範圍治療", "mp": 25, "desc": "自身十字2格內我方低回復"},
	"cover": {"name": "掩護", "mp": 12, "desc": "與相鄰隊友交換位置，替其承受下一次攻擊傷害（持續到觸發）"},
	"iron_push": {"name": "鐵壁推進", "mp": 17, "desc": "朝指定方向推進2格，沿途敵人受低傷害並被擊退（撞牆追加傷害）"},
	"immovable": {"name": "不動如山", "mp": 24, "desc": "自身與相鄰隊友防禦大升、免疫擊退／拉近，持續2回合"},
}

static func skill_def(skill_id: String) -> Dictionary:
	return SKILLS.get(skill_id, {})

static func can_afford(unit: Dictionary, skill_id: String) -> bool:
	return int(unit.get("mp", 0)) >= int(skill_def(skill_id).get("mp", 9999))

static func regen_mp(unit: Dictionary, amount: int = -1) -> void:
	var regen := amount if amount >= 0 else maxi(1, int(unit.get("max_mp", 0)) / 10)
	unit["mp"] = mini(int(unit.get("max_mp", 0)), int(unit.get("mp", 0)) + regen)

## 技能顯示範圍格（紅格；與藍移動格重疊為紫格，由畫面層處理）
static func skill_tiles(map_rows: Array, unit: Dictionary, skill_id: String) -> Array:
	var from: Vector2i = unit["pos"]
	match skill_id:
		"thrust":
			var tiles: Array = []
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				for step in [1, 2]:
					var p: Vector2i = from + d * step
					if not terrain_at(map_rows, p).is_empty():
						tiles.append(p)
			return tiles
		"cross_heal":
			var tiles: Array = [from]
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				for step in [1, 2]:
					var p: Vector2i = from + d * step
					if not terrain_at(map_rows, p).is_empty():
						tiles.append(p)
			return tiles
		"minor_heal", "heal", "taunt", "stance":
			return range_tiles(map_rows, from, 0, 2)
		"shield_bash", "cover":
			return range_tiles(map_rows, from, 1, 1)
		"immovable":
			return range_tiles(map_rows, from, 0, 1)
		"iron_push":
			var tiles: Array = []
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				for step in [1, 2]:
					var p: Vector2i = from + d * step
					if not terrain_at(map_rows, p).is_empty():
						tiles.append(p)
			return tiles
		"pin_arrow":
			# 鷹眼透鏡：單體技能最大射程+1、最小射程取消
			return range_tiles(map_rows, from, 1, 4) if "eagle_eye_lens" in unit.get("items", []) else range_tiles(map_rows, from, 2, 3)
		"lob":
			return range_tiles(map_rows, from, 2, 5) if "eagle_eye_lens" in unit.get("items", []) else range_tiles(map_rows, from, 3, 4)
	return []

## 可點選施放的目標單位（突刺/挑釁/範圍治療為範圍效果，點任一目標或自身格施放）
static func skill_targets(map_rows: Array, unit: Dictionary, units: Array, skill_id: String) -> Array:
	var tiles := skill_tiles(map_rows, unit, skill_id)
	var result: Array = []
	for u in units:
		if u["hp"] <= 0 or u["pos"] not in tiles:
			continue
		match skill_id:
			"stance":
				if u == unit:
					result.append(u)
			"minor_heal", "heal", "cross_heal":
				if u["team"] == unit["team"] and u["hp"] < u["max_hp"]:
					result.append(u)
			"cover":
				if u["team"] == unit["team"] and u != unit:
					result.append(u)
			"immovable":
				if u["team"] == unit["team"]:
					result.append(u)
			_:
				if u["team"] != unit["team"]:
					result.append(u)
	return result

static func skill_damage(map_rows: Array, attacker: Dictionary, defender: Dictionary, skill_id: String) -> int:
	# 代表技能皆為低傷害：普通傷害 -3（最少 1），價值在作用組合不在威力
	return maxi(1, damage(map_rows, attacker, defender) - 3)

static func skill_heal_amount(unit: Dictionary, skill_id: String) -> int:
	match skill_id:
		"minor_heal":
			return 5 + heal_atk(unit) / 3 + (3 if "passive_heal_up" in unit.get("passives", []) else 0)
		"cross_heal":
			return 4 + heal_atk(unit) / 3 + (3 if "passive_heal_up" in unit.get("passives", []) else 0)
		"heal":
			return heal_amount(unit)
	return 0

## 擊退落點：沿攻擊者->目標方向再退 1 格；不可通行或有單位則 blocked
static func knockback_result(map_rows: Array, attacker_pos: Vector2i, target: Dictionary, units: Array) -> Dictionary:
	if is_immovable(target):
		return {"pos": target["pos"], "blocked": true, "immune": true}
	var dir: Vector2i = target["pos"] - attacker_pos
	dir = Vector2i(signi(dir.x), signi(dir.y))
	var dest: Vector2i = target["pos"] + dir
	var t := terrain_at(map_rows, dest)
	if t.is_empty() or not t["passable"]:
		return {"pos": target["pos"], "blocked": true}
	for u in units:
		if u["hp"] > 0 and u["pos"] == dest:
			return {"pos": target["pos"], "blocked": true}
	return {"pos": dest, "blocked": false}

## 施放技能：扣 MP、套用效果，回傳 {effects: [{unit, text, kind}], message, crit}
## kind: damage / crit / heal / status / counter（畫面層據此選飄字顏色）
## 傷害型技能可暴擊：一次行動一判（多目標全體同判）；crit_override -1=以 rng 判定、
## 0=不暴擊、1=暴擊（畫面層先判定好，讓演出橫幅與結算一致時傳入）。治療不暴擊。
## 技能傷害落點：被掩護者改由掩護者承受傷害（掩護隨之消耗），回傳實際承受者。
static func _skill_hit(effects: Array, intended: Dictionary, amount: int, crit: bool, suffix: String = "") -> Dictionary:
	var actual := coverer_of(intended)
	if actual.is_empty():
		actual = intended
	else:
		intended["covered_by"] = null
		effects.append({"unit": actual, "text": "掩護！", "kind": "status"})
	actual["hp"] = maxi(0, int(actual["hp"]) - amount)
	effects.append({"unit": actual, "text": ("暴擊 -%d%s" % [amount, suffix]) if crit else ("-%d%s" % [amount, suffix]), "kind": "crit" if crit else "damage"})
	return actual

static func apply_skill(map_rows: Array, caster: Dictionary, target: Dictionary, units: Array, skill_id: String, rng: RandomNumberGenerator = null, crit_override: int = -1, target_pos: Vector2i = Vector2i(-999, -999)) -> Dictionary:
	if not can_afford(caster, skill_id):
		return {"effects": [], "message": "MP 不足", "crit": false}
	# 施放前驗證（不合法不扣 MP）：掩護需相鄰隊友；鐵壁推進需直線1-2格方向
	var push_dir := Vector2i.ZERO
	if skill_id == "cover":
		if target.is_empty() or target == caster or target.get("team", "") != caster["team"] or manhattan(caster["pos"], target["pos"]) != 1:
			return {"effects": [], "message": "掩護需選相鄰隊友", "crit": false}
	elif skill_id == "iron_push":
		var dest: Vector2i = target_pos if target_pos.x > -900 else (target["pos"] if not target.is_empty() else caster["pos"])
		var delta: Vector2i = dest - caster["pos"]
		if (delta.x == 0) == (delta.y == 0) or absi(delta.x) + absi(delta.y) > 2:
			return {"effects": [], "message": "鐵壁推進需選直線1-2格方向", "crit": false}
		push_dir = Vector2i(signi(delta.x), signi(delta.y))
	caster["mp"] = int(caster["mp"]) - int(skill_def(skill_id)["mp"])
	var effects: Array = []
	var nm: String = skill_def(skill_id)["name"]
	var is_crit := false
	if skill_id in ["thrust", "shield_bash", "pin_arrow", "lob", "iron_push"]:
		is_crit = crit_override == 1 if crit_override >= 0 else roll_crit(rng, caster)
	match skill_id:
		"thrust":
			for u in skill_targets(map_rows, caster, units, skill_id):
				var dmg := skill_damage(map_rows, caster, u, skill_id)
				if is_crit:
					dmg = crit_damage(dmg)
				_skill_hit(effects, u, dmg, is_crit)
		"shield_bash":
			var dmg := skill_damage(map_rows, caster, target, skill_id)
			var kb := knockback_result(map_rows, caster["pos"], target, units)
			if kb["blocked"] and not bool(kb.get("immune", false)):
				dmg += 3
			if is_crit:
				dmg = crit_damage(dmg)
			var suffix := " 免疫擊退" if bool(kb.get("immune", false)) else (" 撞牆" if kb["blocked"] else " 擊退")
			_skill_hit(effects, target, dmg, is_crit, suffix)
			if not kb["blocked"] and int(target["hp"]) > 0:
				target["pos"] = kb["pos"]
		"cover":
			var tmp_pos: Vector2i = caster["pos"]
			caster["pos"] = target["pos"]
			target["pos"] = tmp_pos
			for u in units:
				if u != target and u.get("covered_by", null) == caster:
					u["covered_by"] = null
			target["covered_by"] = caster
			effects.append({"unit": caster, "text": "掩護！", "kind": "status"})
			effects.append({"unit": target, "text": "被掩護", "kind": "status"})
		"immovable":
			for u in skill_targets(map_rows, caster, units, skill_id):
				u["immovable_turns"] = maxi(int(u.get("immovable_turns", 0)), 2)
				effects.append({"unit": u, "text": "不動如山！", "kind": "status"})
		"iron_push":
			var hit_done: Array = []
			for step in range(2):
				var nxt: Vector2i = caster["pos"] + push_dir
				var terr := terrain_at(map_rows, nxt)
				if terr.is_empty() or not terr["passable"]:
					break
				var blocker: Dictionary = {}
				for u in units:
					if int(u["hp"]) > 0 and u != caster and u["pos"] == nxt:
						blocker = u
						break
				if blocker.is_empty():
					caster["pos"] = nxt
					continue
				if blocker["team"] == caster["team"]:
					break
				# 沿途敵人：每名只受一次低傷害；被擊退1格，撞牆／撞單位追加傷害且擋住推進
				if blocker not in hit_done:
					hit_done.append(blocker)
					var dmg := skill_damage(map_rows, caster, blocker, skill_id)
					var kb := knockback_result(map_rows, caster["pos"], blocker, units)
					if kb["blocked"] and not bool(kb.get("immune", false)):
						dmg += 3
					if is_crit:
						dmg = crit_damage(dmg)
					var suffix := " 免疫擊退" if bool(kb.get("immune", false)) else (" 撞牆" if kb["blocked"] else " 擊退")
					_skill_hit(effects, blocker, dmg, is_crit, suffix)
					if int(blocker["hp"]) <= 0:
						caster["pos"] = nxt
						continue
					if kb["blocked"]:
						break
					blocker["pos"] = kb["pos"]
					caster["pos"] = nxt
				else:
					var kb2 := knockback_result(map_rows, caster["pos"], blocker, units)
					if kb2["blocked"]:
						break
					blocker["pos"] = kb2["pos"]
					caster["pos"] = nxt
		"stance":
			caster["stance"] = true
			effects.append({"unit": caster, "text": "守勢！", "kind": "status"})
		"taunt":
			effects.append({"unit": caster, "text": "挑釁！", "kind": "status"})
			for u in skill_targets(map_rows, caster, units, skill_id):
				u["taunted_by"] = caster
				effects.append({"unit": u, "text": "被挑釁", "kind": "status"})
		"pin_arrow":
			var dmg := skill_damage(map_rows, caster, target, skill_id)
			if is_crit:
				dmg = crit_damage(dmg)
			target["slow"] = 2
			_skill_hit(effects, target, dmg, is_crit, " 移動-2")
		"lob":
			var dmg := skill_damage(map_rows, caster, target, skill_id)
			if is_crit:
				dmg = crit_damage(dmg)
			_skill_hit(effects, target, dmg, is_crit)
		"minor_heal", "heal":
			var amount := mini(skill_heal_amount(caster, skill_id), target["max_hp"] - target["hp"])
			target["hp"] += amount
			effects.append({"unit": target, "text": "+%d" % amount, "kind": "heal"})
		"cross_heal":
			for u in skill_targets(map_rows, caster, units, skill_id):
				var amount := mini(skill_heal_amount(caster, skill_id), u["max_hp"] - u["hp"])
				u["hp"] += amount
				effects.append({"unit": u, "text": "+%d" % amount, "kind": "heal"})
	# 傷害型技能結算後：未倒地的受擊者依反擊來源反擊施放者（反擊不觸發反擊）；
	# 荊棘甲近戰反傷同理。治療／狀態技能不觸發。
	if skill_id in ["thrust", "shield_bash", "pin_arrow", "lob", "iron_push"]:
		var hit_units: Array = []
		for e in effects:
			if e["kind"] in ["damage", "crit"] and e["unit"] != caster and e["unit"] not in hit_units:
				hit_units.append(e["unit"])
		for u in hit_units:
			if int(u["hp"]) > 0 and int(caster["hp"]) > 0:
				var cdmg := counter_damage(map_rows, u, caster)
				if cdmg > 0:
					var counter_crit := roll_crit(rng, u)
					if counter_crit:
						cdmg = crit_damage(cdmg)
					caster["hp"] = maxi(0, int(caster["hp"]) - cdmg)
					effects.append({"unit": caster, "text": ("暴擊 -%d 反擊" % cdmg) if counter_crit else ("-%d 反擊" % cdmg), "kind": "counter"})
				if int(caster["hp"]) > 0 and "thorn_armor" in u.get("items", []) and manhattan(caster["pos"], u["pos"]) <= 1:
					var reflect := reduce_damage(caster, THORN_REFLECT)
					caster["hp"] = maxi(0, int(caster["hp"]) - reflect)
					effects.append({"unit": caster, "text": "-%d 反傷" % reflect, "kind": "counter"})
	return {"effects": effects, "message": "%s 使用%s%s" % [caster["name"], nm, "，暴擊！" if is_crit else ""], "crit": is_crit}


## ---- 燃燒地形（草地／森林）----
## 草地可點燃成燃燒格：站上每回合受傷、持續三回合、重複點燃可疊加（層數增加、持續刷新）。
## 森林是活的、不好燒：只燒被命中的那一格、不擴散、只持續一回合、不疊加。
## burning: Dictionary[Vector2i, {turns:int, stacks:int}]，由畫面層持有、每回合 tick_burning 結算。
const BURN_DAMAGE := 3 # 每層每回合傷害（原型尺度，待平衡）
const GRASS_BURN_TURNS := 3
const FOREST_BURN_TURNS := 1

## 點燃 hit_tiles 中的草地／森林格，回傳新的 burning（不改原字典）。
## spread_grass=true（烈焰十字）：燃燒沿相鄰草地擴散；擴散不進森林，森林永遠只燒被命中格。
static func ignite(map_rows: Array, hit_tiles: Array, burning: Dictionary, spread_grass: bool = false) -> Dictionary:
	var result := burning.duplicate(true)
	var queue: Array = []
	for p in hit_tiles:
		queue.append(p)
	var seen := {}
	while not queue.is_empty():
		var p: Vector2i = queue.pop_front()
		if seen.has(p):
			continue
		seen[p] = true
		var terr := terrain_at(map_rows, p)
		if terr.is_empty():
			continue
		match String(terr["name"]):
			"草地":
				var cur: Dictionary = result.get(p, {"turns": 0, "stacks": 0})
				cur["stacks"] = int(cur["stacks"]) + 1
				cur["turns"] = maxi(int(cur["turns"]), GRASS_BURN_TURNS)
				result[p] = cur
				if spread_grass:
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var n: Vector2i = p + d
						var nt := terrain_at(map_rows, n)
						if not nt.is_empty() and String(nt["name"]) == "草地" and not seen.has(n):
							queue.append(n)
			"森林":
				# 活森林不好燒：只燒被命中這一格一回合，不擴散、不疊加
				result[p] = {"turns": FOREST_BURN_TURNS, "stacks": 1}
	return result

## 回合結算：站在燃燒格的單位受 BURN_DAMAGE×層數，持續-1、歸零熄滅。
## 回傳 {effects:[{unit,text,kind}], burning:結算後字典}
static func tick_burning(units: Array, burning: Dictionary) -> Dictionary:
	var effects: Array = []
	var result := {}
	for p in burning.keys():
		var cell: Dictionary = burning[p]
		for u in units:
			if u["hp"] > 0 and u["pos"] == p and "passive_burn_resist" not in u.get("passives", []):
				var dmg := reduce_damage(u, BURN_DAMAGE * int(cell["stacks"]))
				u["hp"] = maxi(0, int(u["hp"]) - dmg)
				effects.append({"unit": u, "text": "-%d 燃燒" % dmg, "kind": "damage"})
		if int(cell["turns"]) > 1:
			result[p] = {"turns": int(cell["turns"]) - 1, "stacks": int(cell["stacks"])}
	return {"effects": effects, "burning": result}

## ---- 人身狀態施加 ----
## 狀態規則【已定】：人身狀態（中毒／緩速／定身／弱化等）重複施加只刷新持續時間，
## 不疊加傷害（強度）與時間，取較強者；弱狀態不能覆蓋強狀態，只刷新時間。
## 例外：燃燒地形可疊加層數（見 ignite）。
## statuses: Dictionary[String, {power:int, turns:int}]，power 為強度（中毒＝每回合傷害、緩速＝移動下降量等）。
## 回傳新的 statuses（不改原字典）。刷新取 max(剩餘, 新持續)，不會因弱狀態把時間縮短。
static func apply_status(statuses: Dictionary, status_id: String, power: int, turns: int) -> Dictionary:
	var result := statuses.duplicate(true)
	var cur: Dictionary = result.get(status_id, {"power": 0, "turns": 0})
	result[status_id] = {
		"power": maxi(int(cur["power"]), power),
		"turns": maxi(int(cur["turns"]), turns),
	}
	return result

## 敵方回合結束後清除一次性狀態（緩速/挑釁只影響下一個敵方回合）
static func tick_statuses(units: Array) -> void:
	for u in units:
		u["slow"] = 0
		u["taunted_by"] = null
		u["stance"] = false
		u["immovable_turns"] = maxi(0, int(u.get("immovable_turns", 0)) - 1)
		if coverer_of(u).is_empty():
			u["covered_by"] = null

## 敵方技能決策（本批：掩護／不動如山／鐵壁推進；其餘技能敵方尚不主動施放）。
## 從目前位置施放、不先移動；能普通攻擊擊殺時優先擊殺。回傳 {} 表示照常行動。
static func enemy_skill_decide(map_rows: Array, unit: Dictionary, units: Array) -> Dictionary:
	var skills: Array = unit.get("skills", [])
	for u in units:
		if u["team"] != unit["team"] and int(u["hp"]) > 0:
			var d := manhattan(unit["pos"], u["pos"])
			if d >= int(unit["min_range"]) and d <= int(unit["max_range"]):
				var eff := coverer_of(u)
				if eff.is_empty():
					eff = u
				if damage(map_rows, unit, eff) >= int(eff["hp"]):
					return {}
	if "cover" in skills and can_afford(unit, "cover"):
		for u in skill_targets(map_rows, unit, units, "cover"):
			if int(u["hp"]) * 5 <= int(u.get("max_hp", u["hp"])) * 2 and int(unit["hp"]) > int(u["hp"]) and coverer_of(u) != unit:
				for e in units:
					if e["team"] != unit["team"] and int(e["hp"]) > 0 and manhattan(e["pos"], u["pos"]) <= 6:
						return {"skill": "cover", "target": u, "target_pos": u["pos"]}
	if "immovable" in skills and can_afford(unit, "immovable") and not is_immovable(unit):
		var adj_allies := skill_targets(map_rows, unit, units, "immovable").size() - 1
		var near_foes := 0
		for e in units:
			if e["team"] != unit["team"] and int(e["hp"]) > 0 and manhattan(e["pos"], unit["pos"]) <= 3:
				near_foes += 1
		if adj_allies >= 1 and near_foes >= 2:
			return {"skill": "immovable", "target": unit, "target_pos": unit["pos"]}
	if "iron_push" in skills and can_afford(unit, "iron_push"):
		for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var foes_in_line := 0
			var far_foe := false
			for step in [1, 2]:
				for e in units:
					if e["team"] != unit["team"] and int(e["hp"]) > 0 and e["pos"] == unit["pos"] + dir * step:
						foes_in_line += 1
						if step == 2:
							far_foe = true
			# 隔一格才值得推進；兩名敵人同線也值得（普通攻擊只能打一名）
			if far_foe or foes_in_line >= 2:
				return {"skill": "iron_push", "target": unit, "target_pos": unit["pos"] + dir * 2}
	return {}
