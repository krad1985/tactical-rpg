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

static func damage(map_rows: Array, attacker: Dictionary, defender: Dictionary) -> int:
	var t := terrain_at(map_rows, defender["pos"])
	var terrain_def: int = int(t.get("def", 0))
	var atk_bonus := 0
	var ap: Array = attacker.get("passives", [])
	var dp: Array = defender.get("passives", [])
	var at := terrain_at(map_rows, attacker["pos"])
	if "passive_grass_wind" in ap and not at.is_empty() and String(at["name"]) == "草地":
		atk_bonus += 2
	if "passive_water" in ap and _adjacent_terrain(map_rows, attacker["pos"], "水域"):
		atk_bonus += 3
	if "passive_lowhp" in ap and int(attacker["hp"]) * 10 < int(attacker["max_hp"]) * 3:
		atk_bonus += 4
	if "passive_first_strike" in ap and not bool(attacker.get("struck", false)):
		atk_bonus += 4
	if "passive_rock" in dp and _adjacent_terrain(map_rows, defender["pos"], "岩石"):
		terrain_def += 3
	return maxi(1, int(attacker["atk"]) + atk_bonus - int(defender["def"]) - terrain_def)

static func heal_amount(healer: Dictionary) -> int:
	return int(healer["atk"]) + 6 + (3 if "passive_heal_up" in healer.get("passives", []) else 0)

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
				var dmg := damage(map_rows, unit, u)
				var score := dmg * 10 + (100 if dmg >= u["hp"] else 0) - int(reach[p])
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
	"taunt": {"name": "挑釁", "mp": 9, "desc": "周圍2格敵人下回合優先攻擊自己"},
	"pin_arrow": {"name": "釘足箭", "mp": 8, "desc": "射程2-3，低傷害＋目標下回合移動-2"},
	"lob": {"name": "拋射", "mp": 6, "desc": "環形3-4，越過障礙與單位，低傷害"},
	"heal": {"name": "治療", "mp": 12, "desc": "射程0-2（含自己）中回復"},
	"cross_heal": {"name": "範圍治療", "mp": 25, "desc": "自身十字2格內我方低回復"},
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
		"minor_heal", "heal", "taunt":
			return range_tiles(map_rows, from, 0, 2)
		"shield_bash":
			return range_tiles(map_rows, from, 1, 1)
		"pin_arrow":
			return range_tiles(map_rows, from, 2, 3)
		"lob":
			return range_tiles(map_rows, from, 3, 4)
	return []

## 可點選施放的目標單位（突刺/挑釁/範圍治療為範圍效果，點任一目標或自身格施放）
static func skill_targets(map_rows: Array, unit: Dictionary, units: Array, skill_id: String) -> Array:
	var tiles := skill_tiles(map_rows, unit, skill_id)
	var result: Array = []
	for u in units:
		if u["hp"] <= 0 or u["pos"] not in tiles:
			continue
		match skill_id:
			"minor_heal", "heal", "cross_heal":
				if u["team"] == unit["team"] and u["hp"] < u["max_hp"]:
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
			return 5 + int(unit["atk"]) / 3 + (3 if "passive_heal_up" in unit.get("passives", []) else 0)
		"cross_heal":
			return 4 + int(unit["atk"]) / 3 + (3 if "passive_heal_up" in unit.get("passives", []) else 0)
		"heal":
			return heal_amount(unit)
	return 0

## 擊退落點：沿攻擊者->目標方向再退 1 格；不可通行或有單位則 blocked
static func knockback_result(map_rows: Array, attacker_pos: Vector2i, target: Dictionary, units: Array) -> Dictionary:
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

## 施放技能：扣 MP、套用效果，回傳 {effects: [{unit, text, kind}], message}
## kind: damage / heal / status（畫面層據此選飄字顏色）
static func apply_skill(map_rows: Array, caster: Dictionary, target: Dictionary, units: Array, skill_id: String) -> Dictionary:
	if not can_afford(caster, skill_id):
		return {"effects": [], "message": "MP 不足"}
	caster["mp"] = int(caster["mp"]) - int(skill_def(skill_id)["mp"])
	var effects: Array = []
	var nm: String = skill_def(skill_id)["name"]
	match skill_id:
		"thrust":
			for u in skill_targets(map_rows, caster, units, skill_id):
				var dmg := skill_damage(map_rows, caster, u, skill_id)
				u["hp"] = maxi(0, u["hp"] - dmg)
				effects.append({"unit": u, "text": "-%d" % dmg, "kind": "damage"})
		"shield_bash":
			var dmg := skill_damage(map_rows, caster, target, skill_id)
			var kb := knockback_result(map_rows, caster["pos"], target, units)
			if kb["blocked"]:
				dmg += 3
				target["hp"] = maxi(0, target["hp"] - dmg)
				effects.append({"unit": target, "text": "-%d 撞牆" % dmg, "kind": "damage"})
			else:
				target["hp"] = maxi(0, target["hp"] - dmg)
				target["pos"] = kb["pos"]
				effects.append({"unit": target, "text": "-%d 擊退" % dmg, "kind": "damage"})
		"taunt":
			effects.append({"unit": caster, "text": "挑釁！", "kind": "status"})
			for u in skill_targets(map_rows, caster, units, skill_id):
				u["taunted_by"] = caster
				effects.append({"unit": u, "text": "被挑釁", "kind": "status"})
		"pin_arrow":
			var dmg := skill_damage(map_rows, caster, target, skill_id)
			target["hp"] = maxi(0, target["hp"] - dmg)
			target["slow"] = 2
			effects.append({"unit": target, "text": "-%d 移動-2" % dmg, "kind": "damage"})
		"lob":
			var dmg := skill_damage(map_rows, caster, target, skill_id)
			target["hp"] = maxi(0, target["hp"] - dmg)
			effects.append({"unit": target, "text": "-%d" % dmg, "kind": "damage"})
		"minor_heal", "heal":
			var amount := mini(skill_heal_amount(caster, skill_id), target["max_hp"] - target["hp"])
			target["hp"] += amount
			effects.append({"unit": target, "text": "+%d" % amount, "kind": "heal"})
		"cross_heal":
			for u in skill_targets(map_rows, caster, units, skill_id):
				var amount := mini(skill_heal_amount(caster, skill_id), u["max_hp"] - u["hp"])
				u["hp"] += amount
				effects.append({"unit": u, "text": "+%d" % amount, "kind": "heal"})
	return {"effects": effects, "message": "%s 使用%s" % [caster["name"], nm]}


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
				var dmg := BURN_DAMAGE * int(cell["stacks"])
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
