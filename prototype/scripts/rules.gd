class_name Rules
extends RefCounted
## 純邏輯規則層：不依賴場景節點，可獨立測試。
## 地圖以字串陣列表示：. 平地 / G 草地(可點燃) / F 森林(難燃) / R 岩石(不可通行) / W 水(不可通行)

const TERRAIN := {
	".": {"name": "平地", "cost": 1, "def": 0, "passable": true},
	"G": {"name": "草地", "cost": 1, "def": 0, "passable": true},
	"F": {"name": "森林", "cost": 2, "def": 20, "passable": true},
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
static func move_range(map_rows: Array, unit: Dictionary, units: Array, walls: Dictionary = {}, muddy: Dictionary = {}, frozen: Dictionary = {}, budget_override: int = -1) -> Dictionary:
	var start: Vector2i = unit["pos"]
	# 定身（陷阱）：生效回合移動力歸零（fresh=剛踩上、尚未到其下一個行動回合，見 apply_root）
	# 疾走（遊俠1）移動+2 與疾風祝福取較強不疊加；定身歸零優先。budget_override 供側步額外移動（預算2）
	var budget: int = 0 if is_rooted(unit) else (budget_override if budget_override >= 0 else maxi(0, int(unit["move"]) + maxi(buff_amount(unit, "move"), SPRINT_MOVE if bool(unit.get("sprint_active", false)) else 0) - slow_amount(unit)))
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
			# 冰面（冰錐凍結水面）：水域格凍結期間可通行、成本1；融化時站在上面的人不掉水，
			# 只是該格恢復不可通行（起點格本就可停留，可走離開）
			var on_ice: bool = frozen.has(nxt) and String(t.get("name", "")) == "水域"
			if t.is_empty() or (not t["passable"] and not on_ice) or walls.has(nxt):
				continue
			if occupied.has(nxt) and occupied[nxt] != unit["team"]:
				continue
			var step_cost := 1 if on_ice else int(t["cost"])
			# 旅行斗篷：森林地形移動不加倍；風行羽翼：森林等特殊地形加倍成本皆不受影響
			if String(t["name"]) == "森林" and ("passive_forest_walk" in unit.get("passives", []) or "passive_terrain_free" in unit.get("passives", []) or is_terrain_free(unit) or "travel_cloak" in unit.get("items", []) or "wind_wings" in unit.get("items", [])):
				step_cost = 1 # 獵場：我方移動不受地形成本影響
			# 泥濘（天雨箭）：移動成本+1，敵我皆受影響；「地形適應」抵銷此加成
			# （2026-12-27 已定案：地形適應優先權最高；「林間行者」只抵森林成本、不抵泥濘）
			if muddy.has(nxt) and "passive_terrain_free" not in unit.get("passives", []) and not is_terrain_free(unit) and "wind_wings" not in unit.get("items", []):
				step_cost += 1
			# 凍結地面（冰凍裝置工具）：地面結冰難走、移動成本+1（水面冰面成本1不套）；
			# 地形適應／獵場地形自由抵銷（2026-12-27 已定案：地形適應優先權最高）
			if frozen.has(nxt) and not on_ice and "passive_terrain_free" not in unit.get("passives", []) and not is_terrain_free(unit) and "wind_wings" not in unit.get("items", []):
				step_cost += 1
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
## 攻擊總值含被動等地形／狀態加成；防禦總值含地形防禦與守勢加成。
static func attack_total(map_rows: Array, attacker: Dictionary) -> int:
	var atk_bonus := 0
	var ap: Array = attacker.get("passives", [])
	var at := terrain_at(map_rows, attacker["pos"])
	if "passive_grass_wind" in ap and not at.is_empty() and String(at["name"]) == "草地":
		atk_bonus += 20
	if "hunter_badge" in attacker.get("items", []) and not at.is_empty() and String(at["name"]) == "森林":
		atk_bonus += 20 # 獵人徽章：站在森林格額外攻擊+20（基礎攻擊+20在道具數值）
	if "passive_water" in ap and _adjacent_terrain(map_rows, attacker["pos"], "水域"):
		atk_bonus += 30
	if "passive_lowhp" in ap and int(attacker["hp"]) * 10 < int(attacker["max_hp"]) * 3:
		atk_bonus += 40
	if "passive_first_strike" in ap and not bool(attacker.get("struck", false)):
		atk_bonus += 40
	atk_bonus += blood_rage_bonus(attacker)
	atk_bonus += maxi(buff_amount(attacker, "atk"), ROAR_ATK if bool(attacker.get("roar_active", false)) else 0) # 鼓舞／怒吼攻擊提升取較強不疊加（普通攻擊／技能／反擊皆吃；治療量不吃，見 heal_atk）
	atk_bonus -= atk_down_amount(attacker) # 弱化攻擊下降（與鼓舞相抵；治療量不吃，見 heal_atk）
	return maxi(0, int(attacker["atk"]) + atk_bonus)

## 血怒（狂戰5）：HP 越低攻擊越高，持續3回合；期間治療效果減半。
## 分段加成（待平衡）：滿血+0、<75% +20、<50% +40、<25% +60。
static func blood_rage_bonus(unit: Dictionary) -> int:
	if int(unit.get("blood_rage_turns", 0)) <= 0:
		return 0
	var hp := int(unit.get("hp", 0))
	var max_hp := maxi(1, int(unit.get("max_hp", hp)))
	if hp * 4 < max_hp:
		return 60
	if hp * 2 < max_hp:
		return 40
	if hp * 4 < max_hp * 3:
		return 20
	return 0

static func is_blood_raging(unit: Dictionary) -> bool:
	return int(unit.get("blood_rage_turns", 0)) > 0

## 血怒期間受到的治療減半（無條件進位、至少1；只套治療，不套被動回復）
static func heal_received(unit: Dictionary, amount: int) -> int:
	if amount <= 0:
		return 0
	return maxi(1, int(ceil(float(amount) * 0.5))) if is_blood_raging(unit) else amount

static func defense_total(map_rows: Array, defender: Dictionary, decay_zones: Dictionary = {}, scorched: Dictionary = {}) -> int:
	var t := terrain_at(map_rows, defender["pos"])
	# 焦土（隕石）：地形防禦加成消失（森林+2 不計）
	var terrain_def := 0 if scorched.has(defender["pos"]) else int(t.get("def", 0))
	var total: int = int(defender["def"]) + terrain_def
	if bool(defender.get("stance", false)):
		total += STANCE_DEF_BONUS
	if is_immovable(defender):
		total += IMMOVABLE_DEF_BONUS
	total += buff_amount(defender, "def") # 鐵壁祝福防禦提升
	total -= maxi(maxi(def_down_amount(defender), decay_zone_amount(defender, decay_zones)), ROAR_DEF_DOWN if bool(defender.get("roar_active", false)) else 0) # 破甲／衰弱領域／怒吼防禦下降取較強不疊加；與鐵壁相抵後不低於0
	return maxi(0, total) # 破甲後防禦總值不低於0（不讓傷害超過攻擊總值）

const IMMOVABLE_DEF_BONUS := 60 # 不動如山防禦大升（待平衡）

static func is_immovable(unit: Dictionary) -> bool:
	return int(unit.get("immovable_turns", 0)) > 0

## 破甲（劍士3）：防禦下降狀態。def_down_amount 為下降量（正值）、def_down_turns 為剩餘回合；
## 舊單位字典沒有欄位時以 .get 預設0相容。重複施加依狀態原則：只刷新持續、不疊加、取較強。
const ARMOR_BREAK_DEF_DOWN := 40 # 待平衡
const ARMOR_BREAK_TURNS := 2

static func def_down_amount(unit: Dictionary) -> int:
	return int(unit.get("def_down_amount", 0)) if int(unit.get("def_down_turns", 0)) > 0 else 0

static func is_def_down(unit: Dictionary) -> bool:
	return def_down_amount(unit) > 0

static func apply_def_down(unit: Dictionary, amount: int = ARMOR_BREAK_DEF_DOWN, turns: int = ARMOR_BREAK_TURNS) -> void:
	unit["def_down_amount"] = maxi(def_down_amount(unit), amount)
	unit["def_down_turns"] = maxi(int(unit.get("def_down_turns", 0)), turns)

## 標記（遊俠2）：標記者一方對被標記者傷害提升（+30，比照破甲尺度，待平衡），持續2回合。
## 只刷新不疊加、取較強；加成在實際承受者結算（_skill_hit／resolve_attack），
## 掩護攔截時傷害打在掩護者身上、不吃標記加成（附加效果在原目標原則）。
## 「位置永遠可見」目前無迷霧系統，以圖示／資訊標示呈現（畫面層）。
const MARK_BONUS := 30 # 待平衡
const MARK_TURNS := 2

static func is_marked(unit: Dictionary) -> bool:
	return int(unit.get("marked_turns", 0)) > 0 and int(unit.get("marked_amount", 0)) > 0

static func marked_bonus(attacker: Dictionary, defender: Dictionary) -> int:
	if attacker.is_empty() or not is_marked(defender):
		return 0
	if String(attacker.get("team", "")) != String(defender.get("marked_by_team", "")):
		return 0
	if String(attacker.get("team", "")) == String(defender.get("team", "")):
		return 0
	return int(defender.get("marked_amount", 0))

static func apply_mark(unit: Dictionary, by_team: String, amount: int = MARK_BONUS, turns: int = MARK_TURNS) -> void:
	unit["marked_amount"] = maxi(int(unit.get("marked_amount", 0)) if is_marked(unit) else 0, amount)
	unit["marked_turns"] = maxi(int(unit.get("marked_turns", 0)), turns)
	unit["marked_by_team"] = by_team

## 詛咒減益（弱化／緩速咒／毒霧）：攻擊下降、移動下降、中毒。
## 幅度（待平衡）：弱化攻擊-30（比照鼓舞+30鏡像）、緩速咒移動-2（比照疾風祝福+2／
## 釘足箭-2）、毒霧每回合30傷（比照燃燒一層；毒箭未來附毒可給較強 amount）。
## 弱化／緩速咒持續2回合、毒霧3回合；詛咒符（ITEMS.md「減益技能效果+1回合」）
## 裝備者施放持續+1，非專精限定（弱化／緩速咒本為通用技能，比照祝福符／淨化符）。
## 持續以「目標的行動回合」計（fresh 機制比照定身）：施放當下標記 fresh，
## 目標隊伍回合開始 clear_debuff_fresh、回合結束 tick_debuffs 遞減，
## 使敵我雙方施放都完整生效指定回合數（舊緩速只在敵方回合末清除，敵方施放的
## 緩速會在玩家移動前被清掉；釘足箭／冰錐／暴風雪／牽制射擊的1回合緩速一併改走此模型）。
## 重複施加只刷新持續、不疊加、取較強（狀態原則）。中毒 tick 在目標回合結束結算
## （先行動、後扣血），走統一傷害入口：護盾吸收整次、不敗旗幟減輕、打破隱匿。
const WEAKEN_ATK_DOWN := 30
const WEAKEN_TURNS := 2
const SLOW_CURSE_AMOUNT := 2
const SLOW_CURSE_TURNS := 2
const POISON_DAMAGE := 30
const POISON_TURNS := 3
const SILENCE_TURNS := 2 # 封魔（詛咒師4）：2回合不可使用技能，普通攻擊可用
const DECAY_DEF_DOWN := 40 # 衰弱領域（詛咒師6）：區域內敵人防禦-40（比照破甲幅度，待平衡）
const DECAY_TURNS := 2

static func curse_bonus_turns(caster: Dictionary) -> int:
	return 1 if "curse_talisman" in caster.get("items", []) else 0

static func atk_down_amount(unit: Dictionary) -> int:
	return int(unit.get("atk_down_amount", 0)) if int(unit.get("atk_down_turns", 0)) > 0 else 0

static func is_weakened(unit: Dictionary) -> bool:
	return atk_down_amount(unit) > 0

static func apply_atk_down(unit: Dictionary, amount: int = WEAKEN_ATK_DOWN, turns: int = WEAKEN_TURNS) -> void:
	unit["atk_down_amount"] = maxi(atk_down_amount(unit), amount)
	unit["atk_down_turns"] = maxi(int(unit.get("atk_down_turns", 0)), turns)
	unit["atk_down_fresh"] = true

## 緩速量：slow 為下降量、slow_turns 為剩餘目標回合（到期／淨化時 slow 一併清零；
## 舊字典只有 slow 時視為生效中）
static func slow_amount(unit: Dictionary) -> int:
	return int(unit.get("slow", 0))

static func is_slowed(unit: Dictionary) -> bool:
	return slow_amount(unit) > 0

static func apply_slow(unit: Dictionary, amount: int, turns: int = 1) -> void:
	unit["slow"] = maxi(slow_amount(unit), amount)
	unit["slow_turns"] = maxi(int(unit.get("slow_turns", 0)) if slow_amount(unit) > 0 else 0, turns)
	unit["slow_fresh"] = true

static func poison_amount(unit: Dictionary) -> int:
	return int(unit.get("poison_amount", 0)) if int(unit.get("poison_turns", 0)) > 0 else 0

static func is_poisoned(unit: Dictionary) -> bool:
	return poison_amount(unit) > 0

static func apply_poison(unit: Dictionary, amount: int = POISON_DAMAGE, turns: int = POISON_TURNS) -> void:
	unit["poison_amount"] = maxi(poison_amount(unit), amount)
	unit["poison_turns"] = maxi(int(unit.get("poison_turns", 0)), turns)
	unit["poison_fresh"] = true

## 封魔（詛咒師4）：2回合內不可使用技能（普通攻擊／移動／反擊／被動照常；
## 工具行動非技能、不受封魔，見工具行動段）。持續以目標行動
## 回合計（fresh 同弱化）；重複施加只刷新。詛咒符持續+1。
static func is_silenced(unit: Dictionary) -> bool:
	return int(unit.get("silence_turns", 0)) > 0 and int(unit.get("hp", 0)) > 0

static func apply_silence(unit: Dictionary, turns: int = SILENCE_TURNS) -> void:
	unit["silence_turns"] = maxi(int(unit.get("silence_turns", 0)), turns)
	unit["silence_fresh"] = true

## 混亂（詛咒師5）【2026-12-20 已定】：目標下回合朝最近單位（不分敵我，
## 同距離隨機挑一個）移動後只用普通攻擊，不用技能／工具／自 buff。
## 以「目標隊伍回合」計：施放後目標下一個隊伍回合整回合受控（再行動的
## 額外啟動同樣受控），該隊回合結束 expire_confusion 遞減；詛咒符持續+1
## （減益通用加強，解讀待確認）。淨化／聖光／英雄史詩可解除（負面清單），
## 隊友可在其啟動前先淨化（玩家混亂單位點選才自動行動、結束回合時
## 未行動者自動行動，留淨化機會；敵方啟動順序在前者亦可先淨化）。
## 挑釁與混亂並存時混亂優先（最近單位，不理挑釁者，解讀待確認）。
const CONFUSION_TURNS := 1

static func is_confused(unit: Dictionary) -> bool:
	return int(unit.get("confused_turns", 0)) > 0 and int(unit.get("hp", 0)) > 0

static func apply_confusion(unit: Dictionary, turns: int = CONFUSION_TURNS) -> void:
	unit["confused_turns"] = maxi(int(unit.get("confused_turns", 0)), turns)

## 目標隊伍回合結束遞減（畫面層在該隊回合結束呼叫）
static func expire_confusion(units: Array, team: String) -> void:
	for u in units:
		if String(u.get("team", "")) == team:
			u["confused_turns"] = maxi(0, int(u.get("confused_turns", 0)) - 1)

## 能否施放技能：MP 足夠且未被封魔（畫面層選單／apply_skill／敵AI共用）
static func can_use_skill(unit: Dictionary, skill_id: String) -> bool:
	if is_self_buff(skill_id) and (self_buff_used(unit) or bool(unit.get("revived_this_turn", false))):
		return false # 自 buff 每回合限一招；蘇生復活者本回合不可用
	return can_afford(unit, skill_id) and not is_silenced(unit)

## 衰弱領域（詛咒師6）：指定3×3區域（中心射程0-3）持續2回合，區域內
## 施放者敵人防禦-40，離開即失效、站入即生效（defense_total 以當下位置判定，
## 位移／交換／退射後位置即時反映）。與破甲取較強不疊加（狀態原則）；
## 淨化／聖光不解除領域（非人身狀態，離開或到期才消失）。
## decay_zones: Dictionary[Vector2i, {team: {turns, amount}}] 由畫面層持有，
## 兩隊領域可重疊同格互不覆蓋（同聖光領域）；詛咒符持續+1。
static func decay_zone_amount(unit: Dictionary, decay_zones: Dictionary) -> int:
	if decay_zones.is_empty() or int(unit.get("hp", 0)) <= 0:
		return 0
	var cell: Dictionary = decay_zones.get(unit["pos"], {})
	var amount := 0
	for team in cell.keys():
		if String(team) != String(unit.get("team", "")):
			amount = maxi(amount, int(cell[team].get("amount", 0)))
	return amount

static func in_decay_zone(unit: Dictionary, decay_zones: Dictionary) -> bool:
	return decay_zone_amount(unit, decay_zones) > 0

## 衰弱領域3×3區域格（中心±1，限地圖內；含不可通行格，領域不挑地形）
static func decay_area_tiles(map_rows: Array, center: Vector2i) -> Array:
	return rain_area_tiles(map_rows, center)

## 區域內施放者的敵人（防禦下降對象；隊友在區域內不受影響）
static func decay_field_units(map_rows: Array, caster: Dictionary, units: Array, center: Vector2i) -> Array:
	var area := decay_area_tiles(map_rows, center)
	var result: Array = []
	for u in units:
		if int(u["hp"]) > 0 and u["team"] != caster["team"] and u["pos"] in area:
			result.append(u)
	return result

## 衰弱領域可選中心：射程0-3（含自身格，可預先鋪在敵人將經過的區域）、
## 中心可通行非牆格、直線不被城牆阻擋（土牆不擋）；區域內無敵人也可放
## （比照聖光領域預先施放／天雨箭純鋪地形，玩家自選）；鷹眼不適用（非單體）。
static func decay_center_tiles(map_rows: Array, unit: Dictionary, walls: Dictionary = {}, frozen: Dictionary = {}) -> Array:
	var tiles: Array = []
	for p in range_tiles(map_rows, unit["pos"], 0, 3):
		var t := terrain_at(map_rows, p)
		if t.is_empty() or (not t["passable"] and not (frozen.has(p) and String(t["name"]) == "水域")) or walls.has(p):
			continue
		if line_blocked_by_wall(unit["pos"], p, walls):
			continue
		tiles.append(p)
	return tiles

## 回合結算（敵方回合結束時呼叫，同聖光領域節奏）：持續-1、歸零移除。就地修改。
static func tick_decay_zones(decay_zones: Dictionary) -> void:
	for pos in decay_zones.keys():
		var cell: Dictionary = decay_zones[pos]
		for team in cell.keys():
			cell[team]["turns"] = int(cell[team]["turns"]) - 1
			if int(cell[team]["turns"]) <= 0:
				cell.erase(team)
		if cell.is_empty():
			decay_zones.erase(pos)

## 目標隊伍回合開始：減益正式生效（fresh 清除，回合結束才遞減）
static func clear_debuff_fresh(units: Array, team: String) -> void:
	for u in units:
		if String(u.get("team", "")) == team:
			u["atk_down_fresh"] = false
			u["slow_fresh"] = false
			u["poison_fresh"] = false
			u["silence_fresh"] = false

## 目標隊伍回合結束：中毒扣血後，弱化／緩速／中毒持續-1、歸零清除。
## fresh（剛被施加、還沒輪到其行動回合）不遞減。回傳中毒 effects 供飄字。
static func tick_debuffs(units: Array, team: String) -> Array:
	var effects: Array = []
	for u in units:
		if String(u.get("team", "")) != team:
			continue
		if is_poisoned(u) and not bool(u.get("poison_fresh", false)) and int(u.get("hp", 0)) > 0:
			var dmg := reduce_damage(u, poison_amount(u))
			if deal_damage(u, dmg):
				effects.append({"unit": u, "text": "護盾吸收！", "kind": "status", "absorbed": true})
			else:
				effects.append({"unit": u, "text": "-%d 中毒" % dmg, "kind": "damage"})
				note_hidden_damage(u, effects) # 中毒受傷打破隱匿（濃霧可再觸發一次）
		if not bool(u.get("atk_down_fresh", false)):
			u["atk_down_turns"] = maxi(0, int(u.get("atk_down_turns", 0)) - 1)
			if int(u["atk_down_turns"]) <= 0:
				u["atk_down_amount"] = 0
		if not bool(u.get("slow_fresh", false)) and u.has("slow_turns"):
			u["slow_turns"] = maxi(0, int(u.get("slow_turns", 0)) - 1)
			if int(u["slow_turns"]) <= 0:
				u["slow"] = 0
		if not bool(u.get("poison_fresh", false)):
			u["poison_turns"] = maxi(0, int(u.get("poison_turns", 0)) - 1)
			if int(u["poison_turns"]) <= 0:
				u["poison_amount"] = 0
		if not bool(u.get("silence_fresh", false)):
			u["silence_turns"] = maxi(0, int(u.get("silence_turns", 0)) - 1)
		if int(u.get("hp", 0)) <= 0:
			u["atk_down_amount"] = 0
			u["atk_down_turns"] = 0
			u["slow"] = 0
			u["slow_turns"] = 0
			u["poison_amount"] = 0
			u["poison_turns"] = 0
			u["silence_turns"] = 0
			u["confused_turns"] = 0
	effects.append_array(collect_phoenix_effects(units))
	return effects

## 毒霧十字內敵人（只毒敵人，隊友十字內不受影響；隱匿者仍被範圍波及）
static func poison_fog_units(map_rows: Array, caster: Dictionary, units: Array, center: Vector2i) -> Array:
	var cross := blast_cross_tiles(map_rows, center)
	var result: Array = []
	for u in units:
		if int(u["hp"]) > 0 and u["team"] != caster["team"] and u["pos"] in cross:
			result.append(u)
	return result

## 毒霧可選中心：射程1-3、中心可通行非牆格、直線不被城牆阻擋（土牆不擋），
## 十字內須有敵人才可選（無地形效果，不浪費MP，比照牽制射擊）；鷹眼透鏡不適用（非單體）。
static func poison_fog_center_tiles(map_rows: Array, unit: Dictionary, units: Array = [], walls: Dictionary = {}, frozen: Dictionary = {}) -> Array:
	var tiles: Array = []
	for p in range_tiles(map_rows, unit["pos"], 1, 3):
		var t := terrain_at(map_rows, p)
		if t.is_empty() or (not t["passable"] and not (frozen.has(p) and String(t["name"]) == "水域")) or walls.has(p):
			continue
		if line_blocked_by_wall(unit["pos"], p, walls):
			continue
		if not poison_fog_units(map_rows, unit, units, p).is_empty():
			tiles.append(p)
	return tiles

## 定身（陷阱）：下一個行動回合移動力歸零。rooted_fresh 表示剛踩上、還沒輪到
## 其下一個行動回合：畫面層在該隊回合開始 clear_root_fresh、回合結束 tick_rooted，
## 使「踩上當下」與「被位移落上」都恰好定身其下一個行動回合（刷新不疊加、取較長）。
static func is_rooted(unit: Dictionary) -> bool:
	return int(unit.get("rooted_turns", 0)) > 0 and not bool(unit.get("rooted_fresh", false))

static func apply_root(unit: Dictionary, turns: int) -> void:
	unit["rooted_turns"] = maxi(int(unit.get("rooted_turns", 0)), turns)
	unit["rooted_fresh"] = true

static func clear_root_fresh(units: Array, team: String) -> void:
	for u in units:
		if String(u.get("team", "")) == team:
			u["rooted_fresh"] = false

static func tick_rooted(units: Array, team: String) -> void:
	for u in units:
		if String(u.get("team", "")) == team and not bool(u.get("rooted_fresh", false)):
			u["rooted_turns"] = maxi(0, int(u.get("rooted_turns", 0)) - 1)

## 林間隱匿（遊俠5）：自身狀態，站在森林格時不可被敵方選為目標
## （普通攻擊／單體技能／敵AI選目標；範圍技能仍可波及），持續到自己攻擊為止。
## 解讀（待使用者確認）：狀態本身持續，離開森林暫時失效（可被選）、回到森林恢復，
## 直到自己進行普通攻擊或傷害技能才解除；治療／標記／陷阱等非傷害行動不解除，
## 反擊／荊棘反傷（非自選行動）不解除。受任何傷害（範圍波及／陷阱／燃燒等）也會打破。
## 煙霧工具／濃霧裝置專精加強（ITEMS.md）：遊俠裝備放寬不限森林格；
## 濃霧裝置另使隱匿被傷害打破後可再觸發一次（自動重新隱匿，第二次受傷不再觸發）。
## 遠望鏡（far_sight_lens）：持有者看穿隱匿，可選為目標（ITEMS.md 特殊品）。
## 同隊單位（治療／掩護等）不受隱匿影響，隱匿只擋敵方選目標。
static func smoke_enhanced(caster: Dictionary) -> bool:
	return String(caster.get("job", "")) == "遊俠" and ("smoke_tool" in caster.get("items", []) or "dense_fog_device" in caster.get("items", []))

static func dense_fog_enhanced(caster: Dictionary) -> bool:
	return String(caster.get("job", "")) == "遊俠" and "dense_fog_device" in caster.get("items", [])

static func is_hidden(unit: Dictionary) -> bool:
	return bool(unit.get("hidden", false)) and int(unit.get("hp", 0)) > 0

## 隱匿目前是否生效（不可被選）：不限地形（專精加強）或站在森林格
static func hidden_active(map_rows: Array, unit: Dictionary) -> bool:
	if not is_hidden(unit):
		return false
	if bool(unit.get("hidden_anywhere", false)):
		return true
	if map_rows.is_empty():
		return false
	var t := terrain_at(map_rows, unit["pos"])
	return not t.is_empty() and String(t["name"]) == "森林"

## attacker 能否把 target 選為目標（普通攻擊／單體技能）：同隊不受影響，
## 遠望鏡持有者看穿隱匿；範圍技能波及不走此判定。
static func can_be_targeted_by(map_rows: Array, attacker: Dictionary, target: Dictionary) -> bool:
	if String(attacker.get("team", "")) == String(target.get("team", "")):
		return true
	if not hidden_active(map_rows, target):
		return true
	return "far_sight_lens" in attacker.get("items", [])

## 濃霧裝置基本效果（工具10/10）：十字範圍持續2回合，霧內單位不可被
## 遠程普通攻擊選為目標（ITEMS.md）。解讀（待使用者確認）：設計未寫施放
## 射程，比照煙霧工具十字形狀、但屬防禦型取射程0-3點中心（可罩自己與
## 相鄰隊友）、十字內須有我方才可選（無人受惠不浪費行動，比照連鎖祝福）；
## 「範圍內單位」比照字面不分敵我——敵人站進霧裡同樣受保護（放霧要避開
## 敵人站位），霧內單位向外普通攻擊不受限制（設計只寫不可被選為目標）。
## 遠程＝攻擊距離>=2（距離1近戰照常可打）；單體／範圍技能、反擊（非自選
## 目標）不受濃霧影響；遠望鏡看穿煙霧（ITEMS.md）可選霧內目標。
## fog_zones: Dictionary[Vector2i, {turns, team}] 由畫面層持有，十字格逐格
## 記錄、重疊只刷新持續不疊加；離開霧格即失去保護、站入即受保護。
const DENSE_FOG_TURNS := 2

static func fog_turns_at(fog_zones: Dictionary, pos: Vector2i) -> int:
	return int(fog_zones.get(pos, {}).get("turns", 0))

static func in_dense_fog(unit: Dictionary, fog_zones: Dictionary) -> bool:
	return int(unit.get("hp", 0)) > 0 and fog_turns_at(fog_zones, unit["pos"]) > 0

## attacker 從 from_pos 能否以普通攻擊選 target：霧內目標距離>=2不可選，
## 遠望鏡持有者看穿；同隊（治療）不受影響。技能選目標不走此判定。
static func can_be_normal_attacked_by(attacker: Dictionary, target: Dictionary, fog_zones: Dictionary, from_pos: Vector2i = Vector2i(-999, -999)) -> bool:
	if String(attacker.get("team", "")) == String(target.get("team", "")):
		return true
	if not in_dense_fog(target, fog_zones):
		return true
	var origin: Vector2i = attacker["pos"] if from_pos.x <= -900 else from_pos
	if manhattan(origin, target["pos"]) < 2:
		return true
	return "far_sight_lens" in attacker.get("items", [])

## 濃霧十字內我方（受惠對象；保護本身不分敵我，見上）
static func dense_fog_units(map_rows: Array, caster: Dictionary, units: Array, center: Vector2i) -> Array:
	var cross := blast_cross_tiles(map_rows, center)
	var result: Array = []
	for u in units:
		if int(u["hp"]) > 0 and u["team"] == caster["team"] and u["pos"] in cross:
			result.append(u)
	return result

## 濃霧可選中心：射程0-3、中心可通行非牆格（冰面可）、直線不被城牆阻擋
## （土牆／路障不擋），十字內須有我方才可選；鷹眼不適用（非單體）。
static func dense_fog_center_tiles(map_rows: Array, unit: Dictionary, units: Array = [], walls: Dictionary = {}, frozen: Dictionary = {}) -> Array:
	var tiles: Array = []
	for p in range_tiles(map_rows, unit["pos"], 0, 3):
		var t := terrain_at(map_rows, p)
		if t.is_empty() or (not t["passable"] and not (frozen.has(p) and String(t["name"]) == "水域")) or walls.has(p):
			continue
		if line_blocked_by_wall(unit["pos"], p, walls):
			continue
		if not dense_fog_units(map_rows, unit, units, p).is_empty():
			tiles.append(p)
	return tiles

## 把十字格寫入 fog_zones（就地修改，刷新不疊加；邊緣裁切比照十字技能）
static func apply_dense_fog(map_rows: Array, caster: Dictionary, center: Vector2i, fog_zones: Dictionary) -> void:
	for p in blast_cross_tiles(map_rows, center):
		var cur: Dictionary = fog_zones.get(p, {"turns": 0, "team": caster["team"]})
		cur["turns"] = maxi(int(cur["turns"]), DENSE_FOG_TURNS + earth_heart_bonus(caster)) # 大地之心：濃霧持續+1
		cur["team"] = caster["team"]
		fog_zones[p] = cur

## 回合結算（敵方回合結束時呼叫，同衰弱領域節奏）：持續-1、歸零移除。就地修改。
static func tick_fog_zones(fog_zones: Dictionary) -> void:
	for pos in fog_zones.keys():
		fog_zones[pos]["turns"] = int(fog_zones[pos]["turns"]) - 1
		if int(fog_zones[pos]["turns"]) <= 0:
			fog_zones.erase(pos)

static func apply_hidden(caster: Dictionary) -> void:
	caster["hidden"] = true
	caster["hidden_anywhere"] = smoke_enhanced(caster)
	caster["hidden_retrigger"] = dense_fog_enhanced(caster)

static func clear_hidden(unit: Dictionary) -> void:
	unit["hidden"] = false
	unit["hidden_anywhere"] = false
	unit["hidden_retrigger"] = false

## 自己攻擊（普通攻擊／傷害技能）解除隱匿；濃霧再觸發不適用於自己攻擊。
static func break_hidden_on_attack(unit: Dictionary, effects: Array) -> void:
	if is_hidden(unit):
		clear_hidden(unit)
		effects.append({"unit": unit, "text": "隱匿解除", "kind": "status"})

## 受傷害打破隱匿：濃霧裝置專精加強可再觸發一次（自動重新隱匿、消耗機會），
## 第二次受傷正式解除。倒地直接清除、不飄字。
static func note_hidden_damage(unit: Dictionary, effects: Array) -> void:
	if not bool(unit.get("hidden", false)):
		return
	if int(unit.get("hp", 0)) <= 0:
		clear_hidden(unit)
		return
	if bool(unit.get("hidden_retrigger", false)):
		unit["hidden_retrigger"] = false
		effects.append({"unit": unit, "text": "濃霧再隱匿！", "kind": "status"})
	else:
		clear_hidden(unit)
		effects.append({"unit": unit, "text": "隱匿解除", "kind": "status"})

## 掩護：被掩護者下一次受攻擊傷害改由掩護者承受（只攔截傷害，
## 擊退／緩速等附加效果仍作用於原目標）；掩護持續到被觸發或掩護者倒地。
## 淨化（治療師2）／庇護（治療師4）：負面狀態清單與護盾。
## 已實作負面狀態：定身（陷阱）、封魔（詛咒師）、緩速（釘足箭／冰錐／暴風雪／牽制射擊／緩速咒）、
## 中毒（毒霧）、攻擊下降（弱化）、破甲（破甲斬）、標記（遊俠）、挑釁（重裝）。
## 正面狀態不解除：不動如山、血怒、隱匿、守勢、被掩護、護盾本身。
## 解除順序（解讀待使用者確認）：控制優先——定身＞封魔＞緩速＞中毒＞攻擊下降＞破甲＞
## 標記＞挑釁，一次解除一個；淨化符加強時依同順序再解除下一個。
const NEGATIVE_ORDER := ["rooted", "confusion", "silence", "slow", "poison", "atk_down", "def_down", "marked", "taunt"]
const NEGATIVE_LABELS := {"rooted": "定身", "confusion": "混亂", "silence": "封魔", "slow": "緩速", "poison": "中毒", "atk_down": "攻擊下降", "def_down": "破甲", "marked": "標記", "taunt": "挑釁"}

static func negative_statuses(unit: Dictionary) -> Array:
	var out: Array = []
	if int(unit.get("rooted_turns", 0)) > 0:
		out.append("rooted")
	if is_confused(unit):
		out.append("confusion")
	if is_silenced(unit):
		out.append("silence")
	if is_slowed(unit):
		out.append("slow")
	if is_poisoned(unit):
		out.append("poison")
	if is_weakened(unit):
		out.append("atk_down")
	if is_def_down(unit):
		out.append("def_down")
	if is_marked(unit):
		out.append("marked")
	if unit.get("taunted_by", null) != null:
		out.append("taunt")
	return out

static func has_negative(unit: Dictionary) -> bool:
	return not negative_statuses(unit).is_empty()

## 依 NEGATIVE_ORDER 解除最多 count 個負面狀態，回傳已解除的名稱陣列（不加 effects，
## 飄字由呼叫端決定：淨化技能／淨化符治療附加）。
static func cleanse_negative(unit: Dictionary, count: int) -> Array:
	var removed: Array = []
	for sid in negative_statuses(unit):
		if removed.size() >= count:
			break
		match sid:
			"rooted":
				unit["rooted_turns"] = 0
				unit["rooted_fresh"] = false
			"confusion":
				unit["confused_turns"] = 0
			"silence":
				unit["silence_turns"] = 0
				unit["silence_fresh"] = false
			"slow":
				unit["slow"] = 0
				unit["slow_turns"] = 0
				unit["slow_fresh"] = false
			"poison":
				unit["poison_amount"] = 0
				unit["poison_turns"] = 0
				unit["poison_fresh"] = false
			"atk_down":
				unit["atk_down_amount"] = 0
				unit["atk_down_turns"] = 0
				unit["atk_down_fresh"] = false
			"def_down":
				unit["def_down_turns"] = 0
				unit["def_down_amount"] = 0
			"marked":
				unit["marked_turns"] = 0
				unit["marked_amount"] = 0
				unit["marked_by_team"] = ""
			"taunt":
				unit["taunted_by"] = null
		removed.append(NEGATIVE_LABELS[sid])
	return removed

## 淨化符（ITEMS.md 輔助武器）：治療／淨化時額外解除一種狀態。
## 非專精限定（淨化本為通用技能、治療各職業皆可學），裝備者施放即生效。
static func purify_talisman_bonus(caster: Dictionary) -> int:
	return 1 if "purify_talisman" in caster.get("items", []) else 0

## 庇護護盾：吸收「一次傷害」整次（暴擊整次吸收），持續2回合、刷新不疊加
## （已有護盾不可重複施放，見 skill_targets／apply_skill 驗證）。
## 吸收判定在所有減傷結算之後：掩護攔截先把傷害轉給掩護者（吃掩護者的護盾），
## 標記加成、不敗旗幟、城牆掩護減半先算出最終傷害，護盾再整次吸收。
## 適用所有傷害來源：普通攻擊／技能／反擊／荊棘反傷／捨身反傷／陷阱／燃燒／中毒 tick。
## 不適用：修羅場「HP降至1」是狀態結果非傷害（同不敗旗幟不減輕），護盾不消耗。
## 被吸收時附加效果照常作用（擊退／緩速／破甲／定身等，比照掩護原則），
## 反擊／荊棘照常觸發（攻擊有命中、只是傷害被吸收）；隱匿不打破（未受傷害）。
const SHIELD_TURNS := 2

static func has_shield(unit: Dictionary) -> bool:
	return int(unit.get("shield_turns", 0)) > 0 and int(unit.get("hp", 0)) > 0

static func apply_shield(unit: Dictionary) -> void:
	unit["shield_turns"] = maxi(int(unit.get("shield_turns", 0)), SHIELD_TURNS)

## ---- 道具方案A第一批（2026-12-25）：補齊說明寫了但未接的效果 ----
## 數值以 ITEMS.md／data.gd 說明為準（移動／百分比為格數與比例）。
## 解讀（待使用者確認）：毒箭／火焰箭／吸血鬼牙只觸發於主動普通攻擊（技能／反擊不觸發，
## 避免範圍技能全體附毒吸血）；共鳴石只觸發於主動治療（普治／治療技能／範圍治療，
## 圖騰／聖光／道具自回復不觸發）；時之沙漏攻擊後再移動用完整移動力、每場一次，
## 與側步同次攻擊不疊加（側步優先、沙漏保留到之後的攻擊）；影行衣只影響敵AI普通攻擊
## 選目標評分（玩家手動選目標／技能決策不受影響）；大地之心與專精加強持續+1可疊加。
const POISON_ARROW_DAMAGE := 40 # 毒箭中毒每回合40
const POISON_ARROW_TURNS := 3
const POISON_ARROW_DAMAGE_PRO := 60 # 弓手／遊俠專精加強60
const POISON_ARROW_TURNS_PRO := 4
const LIFE_STAFF_REGEN := 30 # 生命之杖每回合回復自身HP 30
const SHADOW_CLOTH_AI_PENALTY := 500 # 影行衣森林格敵AI選目標扣分（約5點傷害的價值；擊殺加分100仍可蓋過）

static func has_item(unit: Dictionary, item_id: String) -> bool:
	return item_id in unit.get("items", [])

## 大地之心：自己施放／佈置的地形、障礙物與陷阱持續+1回合（牆／陷阱／燃燒／凍結／
## 泥濘／焦土／衰弱領域／聖光領域／濃霧／路障／治療圖騰皆計；人身狀態不計）
static func earth_heart_bonus(caster: Dictionary) -> int:
	return 1 if has_item(caster, "earth_heart") else 0

## 道具每回合回復：該隊回合開始結算（畫面層在敵我回合開始各呼叫一次）。
## 神奇泉水HP上限5%／清泉瓶2.5%／生命之杖固定3；魔力石MP上限5%／微光魔石2.5%
## （與自然回復10%疊加）。被動回復不吃血怒治療減半。
## 百分比無條件捨去、至少1（比照 MP 自然回復）；多件不同道具可疊加。
static func item_turn_start(units: Array, team: String) -> Array:
	var effects: Array = []
	for u in units:
		if String(u.get("team", "")) != team or int(u.get("hp", 0)) <= 0:
			continue
		var hp_gain := 0
		var hp_label := ""
		if has_item(u, "magic_spring"):
			hp_gain += maxi(1, int(u.get("max_hp", 0)) * 5 / 100)
			hp_label = "神奇泉水"
		if has_item(u, "clear_spring"):
			hp_gain += maxi(1, int(u.get("max_hp", 0)) * 25 / 1000)
			hp_label = "清泉瓶" if hp_label == "" else hp_label + "＋清泉瓶"
		if has_item(u, "life_staff"):
			hp_gain += LIFE_STAFF_REGEN
			hp_label = "生命之杖" if hp_label == "" else hp_label + "＋生命之杖"
		if hp_gain > 0:
			var healed := mini(hp_gain, int(u.get("max_hp", 0)) - int(u["hp"]))
			if healed > 0:
				u["hp"] = int(u["hp"]) + healed
				effects.append({"unit": u, "text": "+%d %s" % [healed, hp_label], "kind": "heal"})
		var mp_gain := 0
		var mp_label := ""
		if has_item(u, "mana_stone"):
			mp_gain += maxi(1, int(u.get("max_mp", 0)) * 5 / 100)
			mp_label = "魔力石"
		if has_item(u, "dim_mana_stone"):
			mp_gain += maxi(1, int(u.get("max_mp", 0)) * 25 / 1000)
			mp_label = "微光魔石" if mp_label == "" else mp_label + "＋微光魔石"
		if mp_gain > 0:
			var gained := mini(mp_gain, int(u.get("max_mp", 0)) - int(u.get("mp", 0)))
			if gained > 0:
				u["mp"] = int(u.get("mp", 0)) + gained
				effects.append({"unit": u, "text": "+%d MP %s" % [gained, mp_label], "kind": "status"})
	return effects

## 共鳴石：被主動治療（實際回復>0）時額外回復 MP 上限10%（設計未寫數值，2026-12-25
## 定為10%＝一回合自然回復量，待平衡；無條件捨去、至少1）。就地加 MP，回傳實際回復量。
static func resonance_mp_gain(unit: Dictionary, healed_amount: int) -> int:
	if healed_amount <= 0 or int(unit.get("hp", 0)) <= 0 or not has_item(unit, "resonance_stone"):
		return 0
	var gain := mini(maxi(1, int(unit.get("max_mp", 0)) / 10), int(unit.get("max_mp", 0)) - int(unit.get("mp", 0)))
	if gain > 0:
		unit["mp"] = int(unit.get("mp", 0)) + gain
	return maxi(0, gain)

## 時之沙漏：移動+1（道具數值）＋每場一次攻擊後可再移動（完整移動力，
## 地形費用／定身／緩速照 move_range 規則）。hourglass_used 每場重置（新單位字典）。
static func hourglass_available(unit: Dictionary) -> bool:
	return has_item(unit, "hourglass") and not bool(unit.get("hourglass_used", false)) and int(unit.get("hp", 0)) > 0

static func consume_hourglass(unit: Dictionary) -> bool:
	if not hourglass_available(unit):
		return false
	unit["hourglass_used"] = true
	return true

static func hourglass_tiles(map_rows: Array, unit: Dictionary, units: Array, walls: Dictionary = {}, muddy: Dictionary = {}, frozen: Dictionary = {}) -> Dictionary:
	return move_range(map_rows, unit, units, walls, muddy, frozen)

## 敵AI時之沙漏退開落點：再移動範圍內離最近敵人最遠（比照側步退開）
static func hourglass_retreat_tile(map_rows: Array, unit: Dictionary, units: Array, walls: Dictionary = {}, muddy: Dictionary = {}, frozen: Dictionary = {}) -> Vector2i:
	return _retreat_tile_from(hourglass_tiles(map_rows, unit, units, walls, muddy, frozen), map_rows, unit, units)

## 影行衣：站在森林格時較不易被敵AI選為普通攻擊目標（評分扣分、靠近目標距離+2；
## 不是免疫，唯一目標／可擊殺時仍會被打）。data.gd 說明為準（ITEMS.md 原寫受遠攻-20%已同步）。
static func shadow_cloth_active(map_rows: Array, unit: Dictionary) -> bool:
	if not has_item(unit, "shadow_cloth") or map_rows.is_empty():
		return false
	var t := terrain_at(map_rows, unit["pos"])
	return not t.is_empty() and String(t["name"]) == "森林"

## 鳳凰羽毛觸發飄字收集：deal_damage 倒地站起時標記，結算函式回傳 effects 前呼叫
static func collect_phoenix_effects(units: Array) -> Array:
	var effects: Array = []
	for u in units:
		if bool(u.get("phoenix_just_triggered", false)):
			u["phoenix_just_triggered"] = false
			effects.append({"unit": u, "text": "鳳凰羽毛！HP %d" % int(u["hp"]), "kind": "heal"})
	return effects

## 統一傷害入口：有護盾整次吸收（護盾消失、HP不變）回傳 true，否則扣 HP 回傳 false。
## amount<=0 不消耗護盾。呼叫端據回傳決定飄字（「護盾吸收！」）與隱匿打破。
static func deal_damage(unit: Dictionary, amount: int) -> bool:
	if amount <= 0:
		return false
	if has_shield(unit):
		unit["shield_turns"] = 0
		return true
	unit["hp"] = maxi(0, int(unit["hp"]) - amount)
	# 鳳凰羽毛：一場戰鬥中倒地時自動以 HP 上限20% 站起一次（無條件捨去、至少1；
	# 比照蘇生清除負面狀態與隱匿，增益保留）。所有傷害走此入口，陷阱／燃燒／中毒
	# tick 致死同樣觸發；修羅場 HP 降至1 非倒地、不觸發。
	if int(unit["hp"]) <= 0 and has_item(unit, "phoenix_feather") and not bool(unit.get("phoenix_used", false)):
		unit["phoenix_used"] = true
		unit["phoenix_just_triggered"] = true
		unit["hp"] = maxi(1, int(unit.get("max_hp", 1)) / 5)
		cleanse_negative(unit, 99)
		clear_hidden(unit)
	return false

## 祝福增益（鼓舞／疾風祝福／鐵壁祝福）：攻擊／移動／防禦提升狀態，
## 欄位 atk_up_amount/turns、move_up_*、def_up_*（舊單位字典以 .get 預設0相容）。
## 幅度（待平衡）：鼓舞攻擊+30（比照標記+30）、疾風祝福移動+2、
## 鐵壁祝福防禦+40（比照破甲-4鏡像）；皆持續2回合。重複施加只刷新持續、
## 不疊加、取較強（狀態原則）。淨化只解負面、不解增益；命運逆轉把增益轉為等量減益（見 apply_fate_reversal）。
## 祝福符（ITEMS.md 輔助武器「增益技能效果+1回合」）：裝備者施放增益技能持續+1，
## 非專精限定（鼓舞／疾風祝福本為通用技能，比照淨化符）。
const INSPIRE_ATK := 30
const SWIFT_MOVE := 2
const AEGIS_DEF := 40
const BLESS_TURNS := 2

static func buff_amount(unit: Dictionary, kind: String) -> int:
	return int(unit.get(kind + "_up_amount", 0)) if int(unit.get(kind + "_up_turns", 0)) > 0 else 0

static func apply_buff(unit: Dictionary, kind: String, amount: int, turns: int = BLESS_TURNS) -> void:
	unit[kind + "_up_amount"] = maxi(buff_amount(unit, kind), amount)
	unit[kind + "_up_turns"] = maxi(int(unit.get(kind + "_up_turns", 0)), turns)

static func bless_bonus_turns(caster: Dictionary) -> int:
	return 1 if "bless_talisman" in caster.get("items", []) else 0

## 輔助專用被動（2026-12-25 替換，沿用原ID）：祝福擴散 passive_rock／
## 詛咒汲取 passive_regen／治療餘韻 passive_burn_resist。舊岩壁掩護／
## 逆境回復／燃燒耐性效果移除，舊存檔已裝者直接換成新效果、不卸下。

## 祝福擴散受惠者：目標相鄰存活隊友（含施放者本人，不含主目標）。
## 施放者沒裝被動回空陣列（hover 預覽與結算共用）。
static func bless_spread_units(caster: Dictionary, target: Dictionary, units: Array) -> Array:
	var out: Array = []
	if "passive_rock" not in caster.get("passives", []):
		return out
	for u in units:
		if int(u["hp"]) > 0 and u["team"] == target["team"] and u != target and manhattan(u["pos"], target["pos"]) == 1:
			out.append(u)
	return out

## 祝福擴散結算：相鄰隊友獲相同增益、幅度減半（無條件捨去、至少1）、
## 持續1回合；祝福符只延長主目標，擴散不吃。回傳飄字 effects。
static func bless_spread_effects(caster: Dictionary, target: Dictionary, units: Array, kind: String, amount: int, label: String) -> Array:
	var effects: Array = []
	var half := maxi(1, amount / 2)
	for u in bless_spread_units(caster, target, units):
		apply_buff(u, kind, half, 1)
		effects.append({"unit": u, "text": "擴散 %s+%d" % [label, half], "kind": "status"})
	return effects

## 詛咒汲取：施放減益每影響1名敵人回復MP上限5%、單次最多10%
## （無條件捨去、至少1；不超過MP上限）。affected 為施放當下受影響
## 敵人數（衰弱領域只算當下區域內，之後走進來的不回）。回傳飄字。
static func curse_drain_effects(caster: Dictionary, affected: int) -> Array:
	var effects: Array = []
	if "passive_regen" not in caster.get("passives", []) or affected <= 0:
		return effects
	var pct := mini(affected, 2) * 5
	var gain := mini(maxi(1, int(caster.get("max_mp", 0)) * pct / 100), int(caster.get("max_mp", 0)) - int(caster.get("mp", 0)))
	if gain > 0:
		caster["mp"] = int(caster.get("mp", 0)) + gain
		effects.append({"unit": caster, "text": "汲取MP +%d" % gain, "kind": "status"})
	return effects

## 治療餘韻受惠者：目標相鄰、HP比例最低的受傷隊友（不含主目標；
## 同比例取 units 順序第一名）。沒裝被動或無受傷相鄰隊友回空字典
## （hover 預覽與結算共用）。
static func heal_echo_target(caster: Dictionary, target: Dictionary, units: Array) -> Dictionary:
	var best: Dictionary = {}
	if "passive_burn_resist" not in caster.get("passives", []):
		return best
	for u in units:
		if int(u["hp"]) > 0 and int(u["hp"]) < int(u["max_hp"]) and u["team"] == target["team"] and u != target and manhattan(u["pos"], target["pos"]) == 1:
			if best.is_empty() or float(u["hp"]) / float(u["max_hp"]) < float(best["hp"]) / float(best["max_hp"]):
				best = u
	return best

## 治療餘韻結算：單體治療溢出量50%（無條件捨去）轉給受惠者；
## 受惠者血怒治療減半照常套用、回復不超過上限；共鳴石照常觸發。
## 範圍治療／聖光領域不呼叫此函式。回傳飄字 effects。
static func heal_echo_effects(caster: Dictionary, target: Dictionary, units: Array, overflow: int) -> Array:
	var effects: Array = []
	var echo_amount := overflow / 2
	if echo_amount <= 0:
		return effects
	var recipient := heal_echo_target(caster, target, units)
	if recipient.is_empty():
		return effects
	var amount := mini(heal_received(recipient, echo_amount), int(recipient["max_hp"]) - int(recipient["hp"]))
	if amount <= 0:
		return effects
	recipient["hp"] = int(recipient["hp"]) + amount
	effects.append({"unit": recipient, "text": "餘韻 +%d" % amount, "kind": "heal"})
	var resonance_gain := resonance_mp_gain(recipient, amount)
	if resonance_gain > 0:
		effects.append({"unit": recipient, "text": "+%d MP 共鳴" % resonance_gain, "kind": "status"})
	return effects

## 自 buff 四招（怒吼狂戰1／側步劍士2／瞄準弓手1／疾走遊俠1）【2026-12-20 已定】：
## 不佔行動、每人每回合限用一招（self_buff_used，該隊回合開始 reset_self_buff_turn
## 重置；再行動不重置，同一回合仍限一招，解讀待確認；蘇生復活者本回合不可用，
## revived_this_turn 標記擋下、該隊下回合開始清除）。
## 幅度（解讀待使用者確認）：怒吼攻+40／防-30、疾走移動+2、瞄準下一次攻擊
## 最大射程+1、側步攻擊後再移動2格。用獨立欄位（roar_active／sprint_active／
## aim_pending／sidestep_pending）而非 atk_up／def_down／move_up：怒吼的防禦下降是
## 施放代價，不應被淨化解除、也不被命運逆轉計入（怒吼本身已是攻防交換，再轉一次
## 會雙重懲罰）；攻擊／移動加成與鼓舞／疾風祝福取較強不疊加，防禦下降與破甲／
## 衰弱領域取較強不疊加。持續：怒吼到施放者下一個行動回合開始前（涵蓋敵方回合，
## 防禦下降有代價）；疾走／瞄準／側步只到施放者所屬隊伍本回合結束
## （expire_self_buff_end_turn），瞄準／側步本回合沒攻擊就消失、不留到下回合。
## 祝福符只加增益技能持續，自 buff 為本回合制、不適用（不延長）；四招無對應
## 專精加強道具（ITEMS.md 查無）。時之沙漏「每場一次攻擊後可再移動」已實作
## （2026-12-25，見道具方案A第一批）：與側步同次攻擊不疊加，側步優先、沙漏保留。
const SELF_BUFF_SKILLS := ["roar", "sidestep", "aim", "sprint"]
const ROAR_ATK := 40
const ROAR_DEF_DOWN := 30
const SPRINT_MOVE := 2
const SIDESTEP_MOVE := 2
## 瞄準適用的單體攻擊技能（最大射程+1、最小射程不變；與鷹眼透鏡疊加——鷹眼
## 單體+1且取消最小射程，瞄準再+1；普通攻擊射程已含瞄準鏡／精靈弓／鷹眼的
## max_range，瞄準再+1疊加，解讀待確認）。範圍／直線／十字／點格地形技能
## （火花／冰錐點格）不吃射程加成；標記／弱化等非傷害單體不吃也不消耗。
const AIM_SINGLE_SKILLS := ["shield_bash", "reckless_strike", "armor_break", "swallow_return", "gale_combo", "musou_blade", "pin_arrow", "double_arrow", "retreat_shot", "lob", "lightning_chain"]
## 傷害技能（瞄準消耗／側步觸發判定）：第一次攻擊（普通攻擊或傷害技能）消耗
## 瞄準、觸發側步；非單體傷害技能不吃瞄準射程加成但仍消耗瞄準（解讀待確認）。
const DAMAGE_SKILLS := ["thrust", "shield_bash", "pin_arrow", "lob", "iron_push", "reckless_strike", "leap_strike", "whirlwind", "grapple_throw", "asura_field", "armor_break", "swallow_return", "gale_combo", "sword_wave", "double_arrow", "blast_arrow", "pierce_arrow", "rain_arrow", "musou_blade", "fire_spark", "ice_cone", "flame_cross", "blizzard", "retreat_shot", "suppression_shot", "meteor", "lightning_chain"]

static func is_self_buff(skill_id: String) -> bool:
	return skill_id in SELF_BUFF_SKILLS

static func is_damage_skill(skill_id: String) -> bool:
	return skill_id in DAMAGE_SKILLS

static func self_buff_used(unit: Dictionary) -> bool:
	return bool(unit.get("self_buff_used", false))

static func aim_pending(unit: Dictionary) -> bool:
	return bool(unit.get("aim_pending", false)) and int(unit.get("hp", 0)) > 0

static func sidestep_pending(unit: Dictionary) -> bool:
	return bool(unit.get("sidestep_pending", false)) and int(unit.get("hp", 0)) > 0

## 普通攻擊有效最大射程（瞄準+1；治療者普通治療不吃瞄準、反擊不吃也不消耗，
## counter_damage 仍用原始 max_range）
static func effective_max_range(unit: Dictionary) -> int:
	return int(unit["max_range"]) + (1 if aim_pending(unit) and not bool(unit.get("healer", false)) else 0)

## 該隊回合開始：自 buff 額度與狀態重置（怒吼持續到此時才消失）
static func reset_self_buff_turn(units: Array, team: String) -> void:
	for u in units:
		if String(u.get("team", "")) == team:
			u["self_buff_used"] = false
			u["roar_active"] = false
			u["sprint_active"] = false
			u["aim_pending"] = false
			u["sidestep_pending"] = false
			u["revived_this_turn"] = false

## 該隊回合結束：疾走／瞄準／側步到期消失（怒吼保留到下一個行動回合開始前）
static func expire_self_buff_end_turn(units: Array, team: String) -> void:
	for u in units:
		if String(u.get("team", "")) == team:
			u["sprint_active"] = false
			u["aim_pending"] = false
			u["sidestep_pending"] = false

## 側步額外移動落點：預算2、地形費用照算、不可停敵人格（move_range 規則），
## 定身時歸零；緩速不扣額外移動預算（解讀待確認）
static func sidestep_tiles(map_rows: Array, unit: Dictionary, units: Array, walls: Dictionary = {}, muddy: Dictionary = {}, frozen: Dictionary = {}) -> Dictionary:
	return move_range(map_rows, unit, units, walls, muddy, frozen, SIDESTEP_MOVE)

## 敵AI側步退開落點：額外移動範圍內離最近敵人最遠的格（同距離取地形防禦高者）；
## 沒有比原地更遠的落點回原位置（不亂退）
static func sidestep_retreat_tile(map_rows: Array, unit: Dictionary, units: Array, walls: Dictionary = {}, muddy: Dictionary = {}, frozen: Dictionary = {}) -> Vector2i:
	return _retreat_tile_from(sidestep_tiles(map_rows, unit, units, walls, muddy, frozen), map_rows, unit, units)

static func _retreat_tile_from(tiles: Dictionary, map_rows: Array, unit: Dictionary, units: Array) -> Vector2i:
	var best: Vector2i = unit["pos"]
	var best_score := -9999
	for p in tiles.keys():
		var nd := 9999
		for e in units:
			if e["team"] != unit["team"] and int(e["hp"]) > 0:
				nd = mini(nd, manhattan(p, e["pos"]))
		var score := nd * 100 + int(terrain_at(map_rows, p).get("def", 0)) * 2 - (0 if p == unit["pos"] else 10)
		if score > best_score:
			best_score = score
			best = p
	return best

## 命運逆轉（詛咒師7）：射程1-4，目標攻／防／移動增益全部轉為等量減益、護盾消除。
## 解讀（待使用者確認）：「增益」指數值型增益（鼓舞／疾風／鐵壁／連鎖／英雄史詩的
## atk/move/def_up），不動如山／血怒／守勢／隱匿／掩護／地形自由等狀態型正面效果
## 不轉不消除（無等量減益可對應）；護盾依設計明文消除。轉換後減益幅度等於原增益、
## 持續等於原增益剩餘回合（詛咒符使轉換出的減益持續+1，比照其他減益技能）；
## 與既有同種減益依狀態原則取較強刷新。無增益也無護盾的目標不可選（不浪費MP）。
## 無傷害：掩護不攔截、護盾不擋（直接消除）、不觸發反擊、不解除施放者隱匿。
static func has_reversible_buff(unit: Dictionary) -> bool:
	return buff_amount(unit, "atk") > 0 or buff_amount(unit, "move") > 0 or buff_amount(unit, "def") > 0 or has_shield(unit)

## 敵AI估值：增益幅度總和＋護盾計4（約一次中傷害的價值）
static func fate_reversal_value(unit: Dictionary) -> int:
	var v := buff_amount(unit, "atk") + buff_amount(unit, "move") * 10 + buff_amount(unit, "def")
	if has_shield(unit):
		v += 40
	return v

## 就地轉換，回傳轉換說明陣列（飄字用）
static func apply_fate_reversal(unit: Dictionary, bonus_turns: int = 0) -> Array:
	var parts: Array = []
	var atk_amt := buff_amount(unit, "atk")
	var atk_turns := int(unit.get("atk_up_turns", 0))
	var move_amt := buff_amount(unit, "move")
	var move_turns := int(unit.get("move_up_turns", 0))
	var def_amt := buff_amount(unit, "def")
	var def_turns := int(unit.get("def_up_turns", 0))
	for kind in ["atk", "move", "def"]:
		unit[kind + "_up_amount"] = 0
		unit[kind + "_up_turns"] = 0
	if atk_amt > 0:
		apply_atk_down(unit, atk_amt, atk_turns + bonus_turns)
		parts.append("攻擊+%d→-%d" % [atk_amt, atk_amt])
	if move_amt > 0:
		apply_slow(unit, move_amt, move_turns + bonus_turns)
		parts.append("移動+%d→-%d" % [move_amt, move_amt])
	if def_amt > 0:
		apply_def_down(unit, def_amt, def_turns + bonus_turns)
		parts.append("防禦+%d→-%d" % [def_amt, def_amt])
	if has_shield(unit):
		unit["shield_turns"] = 0
		parts.append("護盾消除")
	return parts

## 連鎖祝福（祝福者4）：十字內我方攻擊與防禦小幅提升——攻+20／防+20
## （小於鼓舞+3／鐵壁+4 的單體幅度，待平衡），持續2回合，祝福符+1同理。
## 回魔之歌（祝福者5）：自身周圍2格內我方回復 MP 上限15%（設計草案值，
## 四捨五入、最少1、不超過上限）；含施放者自己，但須有其他隊友缺 MP 才可放
## （只回自己是淨虧，不浪費 MP）。祝福符只加增益持續，對回魔／再行動無效。
## 再行動（祝福者6）：射程0-2、目標須為本回合已行動的隊友（未行動者本來
## 就能行動、給了無效；施放者自己未行動故不可對自己），目標再完整行動
## 一次（移動＋一次行動，畫面層 _start_reaction／敵方多一次啟動）。
## 「不可對同一人連續使用」：目標標記 reaction_blessed，同回合不可再被
## 再行動（防兩名祝福者接力讓同一人行動三次），tick_statuses 回合末清除。
const CHAIN_ATK := 20
const CHAIN_DEF := 20
const SONG_MP_RATIO := 0.15

static func song_mp_amount(unit: Dictionary) -> int:
	return maxi(1, int(round(float(int(unit.get("max_mp", 0))) * SONG_MP_RATIO)))

## 回魔之歌受益者：施放者周圍2格內（含自己）存活且 MP 未滿的我方
static func song_units(caster: Dictionary, units: Array) -> Array:
	var result: Array = []
	for u in units:
		if int(u["hp"]) > 0 and u["team"] == caster["team"] and manhattan(caster["pos"], u["pos"]) <= 2 and int(u.get("mp", 0)) < int(u.get("max_mp", 0)):
			result.append(u)
	return result

static func song_castable(caster: Dictionary, units: Array) -> bool:
	for u in song_units(caster, units):
		if u != caster:
			return true
	return false

## 連鎖祝福十字內我方（含施放者自己若在十字內）
static func chain_blessing_units(map_rows: Array, caster: Dictionary, units: Array, center: Vector2i) -> Array:
	var cross := blast_cross_tiles(map_rows, center)
	var result: Array = []
	for u in units:
		if int(u["hp"]) > 0 and u["team"] == caster["team"] and u["pos"] in cross:
			result.append(u)
	return result

## 連鎖祝福可選中心：射程0-3，十字內須有我方才可選（無人受惠不浪費MP）
static func chain_blessing_center_tiles(map_rows: Array, unit: Dictionary, units: Array = []) -> Array:
	var tiles: Array = []
	for center in range_tiles(map_rows, unit["pos"], 0, 3):
		if units.is_empty() or not chain_blessing_units(map_rows, unit, units, center).is_empty():
			tiles.append(center)
	return tiles

## 獵場（遊俠7）：標記所有敵人2回合（同標記+3、刷新不疊加，隱匿者亦被全場標記波及），
## 且我方全體移動不受地形成本影響1回合（森林成本視為1、泥濘+1抵銷；同地形適應優先權最高，2026-12-27 已定案，
## 施放回合剩餘行動者即時受益，tick_statuses 敵方回合末遞減到期）。
## 英雄史詩（祝福者7）：全場我方攻擊／防禦／移動提升2回合（幅度同單體
## 鼓舞+3／鐵壁+4／疾風+2，待平衡）＋解除全部負面；祝福符持續+1（增益技能）。
## 隕石（元素法師7）：指定3×3（射程4）高傷害（普通+6，同修羅場／無想劍），
## 區域地形變焦土3回合（狀態地形持續三回合）：焦土格地形防禦加成消失。
## 設計未標不分敵我，比照爆裂箭只傷敵人（隊友在區域內不受傷、腳下照樣焦土）；
## 中心比照天雨箭射程0-4、可空格／單位格／不可通行格、不受城牆阻擋、鷹眼不適用。
## 三招皆無對應專精加強道具（ITEMS.md 查無；祝福符為增益通用加強）。
const EPIC_ATK := 30
const EPIC_DEF := 40
const EPIC_MOVE := 2
const SCORCHED_TURNS := 3

static func is_terrain_free(unit: Dictionary) -> bool:
	return int(unit.get("terrain_free_turns", 0)) > 0 and int(unit.get("hp", 0)) > 0

static func hunting_ground_foes(caster: Dictionary, units: Array) -> Array:
	var result: Array = []
	for u in units:
		if int(u["hp"]) > 0 and u["team"] != caster["team"]:
			result.append(u)
	return result

static func team_units(caster: Dictionary, units: Array) -> Array:
	var result: Array = []
	for u in units:
		if int(u["hp"]) > 0 and u["team"] == caster["team"]:
			result.append(u)
	return result

static func meteor_center_tiles(map_rows: Array, unit: Dictionary) -> Array:
	return rain_center_tiles(map_rows, unit)

static func meteor_area_tiles(map_rows: Array, center: Vector2i) -> Array:
	return rain_area_tiles(map_rows, center)

static func meteor_units(map_rows: Array, caster: Dictionary, units: Array, center: Vector2i) -> Array:
	var area := meteor_area_tiles(map_rows, center)
	var result: Array = []
	for u in units:
		if int(u["hp"]) > 0 and u["team"] != caster["team"] and u["pos"] in area:
			result.append(u)
	return result

## 把 hit_tiles 中的可通行非牆格變焦土，回傳新的 scorched（不改原字典）；
## 水域／岩石本無防禦加成不變焦土，與燃燒／泥濘並存互不消除，刷新不疊加。
static func apply_scorched(map_rows: Array, hit_tiles: Array, scorched: Dictionary, walls: Dictionary = {}, bonus_turns: int = 0) -> Dictionary:
	var result := scorched.duplicate(true)
	for p in hit_tiles:
		var terr := terrain_at(map_rows, p)
		if terr.is_empty() or not terr["passable"] or walls.has(p):
			continue
		var cur: Dictionary = result.get(p, {"turns": 0})
		cur["turns"] = maxi(int(cur["turns"]), SCORCHED_TURNS + bonus_turns) # bonus：大地之心+1
		result[p] = cur
	return result

## 回合結算（敵方回合結束時呼叫，同 tick_muddy 節奏）：持續-1、歸零移除。就地修改。
static func tick_scorched(scorched: Dictionary) -> void:
	for pos in scorched.keys():
		scorched[pos]["turns"] = int(scorched[pos]["turns"]) - 1
		if int(scorched[pos]["turns"]) <= 0:
			scorched.erase(pos)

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

## ---- 臨時牆（城牆／土牆、未來路障共用）----
## walls: Dictionary[Vector2i, {team:String, turns:int, kind:String}]，由畫面層持有（同 burning 模式）。
## kind="city"（城牆，舊資料無 kind 視同城牆）：阻擋移動與直線射擊，另給後方友軍掩護；
## kind="earth"（土牆）：只阻擋移動，不擋直線射擊、無掩護（SKILLS.md 分工，解讀待確認）；
## kind="barricade"（路障工具基本效果）：同土牆只擋移動、不擋直線射擊、無掩護。
## 防守者相鄰有自己隊伍的牆格、且牆在攻擊者那一側（內積>0）時，遠程（距離>1）傷害減半。
## 拋射越過障礙，不受直線阻擋與掩護影響（skill_damage 處理）。
static func wall_width(caster: Dictionary) -> int:
	# 路障工具專精加強【已定】：重裝裝備時城牆寬度3→5、持續+1回合（ITEMS.md）
	return 5 if "barricade_tool" in caster.get("items", []) else 3

static func wall_turns(caster: Dictionary) -> int:
	# 路障工具專精加強：城牆／土牆持續+1回合（2→3）；大地之心再+1（可疊加）
	return (3 if "barricade_tool" in caster.get("items", []) else 2) + earth_heart_bonus(caster)

## 是否為擋直線射擊的牆（只有城牆；土牆／路障只擋移動）
static func is_shooting_wall(walls: Dictionary, pos: Vector2i) -> bool:
	var w: Dictionary = walls.get(pos, {})
	return not w.is_empty() and String(w.get("kind", "city")) == "city"

## 城牆格：以施放者相鄰格 center 為中心、與施放方向垂直的一列（點東邊格＝直向牆、點北邊格＝橫向牆）
static func wall_cells(caster: Dictionary, center: Vector2i) -> Array:
	var dir: Vector2i = center - caster["pos"]
	if manhattan(caster["pos"], center) != 1:
		return []
	var perp := Vector2i(absi(dir.y), absi(dir.x))
	var half := wall_width(caster) / 2
	var cells: Array = []
	for i in range(-half, half + 1):
		cells.append(center + perp * i)
	return cells

static func wall_placement_valid(map_rows: Array, caster: Dictionary, center: Vector2i, units: Array, walls: Dictionary) -> bool:
	var cells := wall_cells(caster, center)
	if cells.is_empty():
		return false
	for c in cells:
		var t := terrain_at(map_rows, c)
		if t.is_empty() or not t["passable"] or walls.has(c):
			return false
		for u in units:
			if int(u["hp"]) > 0 and u["pos"] == c:
				return false
	return true

## 直線射擊阻擋：同行或同列、距離>1、中間任一格有牆（不分隊伍，牆是實體）
static func line_blocked_by_wall(from: Vector2i, to: Vector2i, walls: Dictionary) -> bool:
	if walls.is_empty() or (from.x != to.x and from.y != to.y):
		return false
	var d := manhattan(from, to)
	if d <= 1:
		return false
	var step := Vector2i(signi(to.x - from.x), signi(to.y - from.y))
	for i in range(1, d):
		if is_shooting_wall(walls, from + step * i):
			return true
	return false

static func wall_cover(attacker: Dictionary, defender: Dictionary, walls: Dictionary) -> bool:
	if walls.is_empty() or manhattan(attacker["pos"], defender["pos"]) <= 1:
		return false
	var to_atk: Vector2i = attacker["pos"] - defender["pos"]
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var w: Dictionary = walls.get(defender["pos"] + d, {})
		if not w.is_empty() and String(w.get("kind", "city")) == "city" and String(w.get("team", "")) == String(defender["team"]) and to_atk.x * d.x + to_atk.y * d.y > 0:
			return true
	return false

## 回合結算（敵方回合結束時呼叫，同 tick_statuses 節奏）：持續-1、歸零移除。就地修改 walls。
static func tick_walls(walls: Dictionary) -> void:
	for pos in walls.keys():
		walls[pos]["turns"] = int(walls[pos]["turns"]) - 1
		if int(walls[pos]["turns"]) <= 0:
			walls.erase(pos)

## ---- 擒抱投擲（狂戰6）專精加強：繩索距離3→4傷害+50%、鉤索3→5傷害+100%（ITEMS.md）----
static func grapple_range(caster: Dictionary) -> int:
	if "grapple_hook" in caster.get("items", []):
		return 5
	return 4 if "rope" in caster.get("items", []) else 3

static func grapple_damage_mult(caster: Dictionary) -> float:
	if "grapple_hook" in caster.get("items", []):
		return 2.0
	return 1.5 if "rope" in caster.get("items", []) else 1.0

## 投擲落點：施放者 grapple_range 格內可通行空地（可越過單位／牆／地形，只看落點；不含施放者格）
static func grapple_landing_tiles(map_rows: Array, caster: Dictionary, units: Array, walls: Dictionary = {}, frozen: Dictionary = {}) -> Array:
	var tiles: Array = []
	for p in range_tiles(map_rows, caster["pos"], 1, grapple_range(caster)):
		var t := terrain_at(map_rows, p)
		if t.is_empty() or (not t["passable"] and not (frozen.has(p) and String(t["name"]) == "水域")) or walls.has(p):
			continue
		var occupied := false
		for u in units:
			if int(u["hp"]) > 0 and u["pos"] == p:
				occupied = true
		if not occupied:
			tiles.append(p)
	return tiles

static func damage(map_rows: Array, attacker: Dictionary, defender: Dictionary, walls: Dictionary = {}, decay_zones: Dictionary = {}, scorched: Dictionary = {}) -> int:
	var atk_total := attack_total(map_rows, attacker)
	var floor_dmg := maxi(1, int(ceil(float(atk_total) * 0.1)))
	var dmg := maxi(floor_dmg, atk_total - defense_total(map_rows, defender, decay_zones, scorched))
	if wall_cover(attacker, defender, walls):
		dmg = maxi(1, int(round(float(dmg) * 0.5)))
	return reduce_damage(defender, dmg)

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
## 荊棘甲反傷為獨立效果：受近戰（距離 1）攻擊時固定反傷50，與反擊可同時發生。
const THORN_REFLECT := 50
const STANCE_DEF_BONUS := 30 # 待平衡

static func counter_rate(unit: Dictionary) -> int:
	var rate := 0
	if "passive_counter" in unit.get("passives", []):
		rate = maxi(rate, 30)
	if "lucky_dice" in unit.get("items", []): # 決鬥手套（舊 id 保留相容存檔）
		rate = maxi(rate, 50)
	if bool(unit.get("stance", false)):
		rate = maxi(rate, 50)
	return rate

static func counter_damage(map_rows: Array, defender: Dictionary, attacker: Dictionary, walls: Dictionary = {}, decay_zones: Dictionary = {}, scorched: Dictionary = {}) -> int:
	var rate := counter_rate(defender)
	if rate <= 0 or int(defender["hp"]) <= 0 or int(attacker["hp"]) <= 0:
		return 0
	if defender["team"] == attacker["team"]:
		return 0
	var d := manhattan(defender["pos"], attacker["pos"])
	if d < int(defender["min_range"]) or d > int(defender["max_range"]):
		return 0
	if line_blocked_by_wall(defender["pos"], attacker["pos"], walls):
		return 0
	return maxi(1, int(round(float(damage(map_rows, defender, attacker, walls, decay_zones, scorched)) * float(rate) / 100.0)))

## 一次攻擊的完整結算：先扣目標 HP，目標未倒地才結算反擊與荊棘反傷（打在攻擊者身上）。
## amount 由呼叫端算好（普通攻擊／技能／Boss 大招皆可，暴擊倍率已含在 amount 內，
## crit 只決定飄字標示）；回傳 effects 供畫面飄字。
## 反擊可暴擊（傳入 rng 時依反擊者暴擊率判定）；反擊與反傷本身不再觸發任何反擊／反傷。
## 毒箭／火焰箭／吸血鬼牙在此觸發（主動普通攻擊限定）：附毒／點燃作用實際承受者
## （掩護者吃箭），護盾吸收仍附毒點燃（附加效果照常）但吸血以實際HP傷害計、吸收為0；
## 火焰箭點燃承受者腳下格（草地3回合可疊加／森林只燒命中格1回合，大地之心+1），
## burning 字典就地更新（畫面層持有同一字典）。鳳凰羽毛站起者不吃本次附毒。
static func resolve_attack(map_rows: Array, attacker: Dictionary, defender: Dictionary, amount: int, rng: RandomNumberGenerator = null, crit: bool = false, walls: Dictionary = {}, decay_zones: Dictionary = {}, scorched: Dictionary = {}, burning: Dictionary = {}) -> Array:
	var effects: Array = []
	attacker["aim_pending"] = false # 瞄準：下一次主動攻擊消耗（反擊者 aim 不在此消耗）
	break_hidden_on_attack(attacker, effects) # 普通攻擊解除自己的隱匿（持續到攻擊為止）
	var _intended_defender := defender
	var coverer := coverer_of(defender)
	if not coverer.is_empty():
		defender["covered_by"] = null
		defender = coverer
		effects.append({"unit": defender, "text": "掩護！", "kind": "status"})
	if defender == _intended_defender:
		amount += marked_bonus(attacker, defender) # 標記加成只打在被標記者本人，掩護者不吃
	# 護盾（庇護）：最終傷害整次吸收（含暴擊）；被吸收仍算命中，
	# 反擊／荊棘照常觸發，隱匿不打破（未受傷害）
	var defender_hp_before := int(defender["hp"])
	var absorbed := deal_damage(defender, amount)
	if absorbed:
		effects.append({"unit": defender, "text": "護盾吸收！", "kind": "status", "absorbed": true})
	else:
		effects.append({"unit": defender, "text": ("暴擊 -%d" % amount) if crit else ("-%d" % amount), "kind": "crit" if crit else "damage"})
		note_hidden_damage(defender, effects) # 受傷打破隱匿（濃霧可再觸發一次）
	# 吸血鬼牙：回復造成傷害的20%（實際HP傷害、過量不計，四捨五入至少1；
	# 反擊結算前先回復，可因此撐過反擊）
	if not absorbed and has_item(attacker, "vampire_fang") and int(attacker["hp"]) > 0:
		var dealt := mini(amount, defender_hp_before)
		var drain := mini(maxi(1, int(round(float(dealt) * 0.2))), int(attacker.get("max_hp", attacker["hp"])) - int(attacker["hp"]))
		if dealt > 0 and drain > 0:
			attacker["hp"] = int(attacker["hp"]) + drain
			effects.append({"unit": attacker, "text": "+%d 吸血" % drain, "kind": "heal"})
	# 毒箭：攻擊附中毒（每回合40傷3回合；弓手／遊俠裝備加強60傷4回合；
	# 重複施加只刷新取較強，見 apply_poison）
	if has_item(attacker, "poison_arrow") and int(defender["hp"]) > 0 and not bool(defender.get("phoenix_just_triggered", false)):
		var pro := job_matches(attacker, "弓手") or job_matches(attacker, "遊俠")
		apply_poison(defender, POISON_ARROW_DAMAGE_PRO if pro else POISON_ARROW_DAMAGE, POISON_ARROW_TURNS_PRO if pro else POISON_ARROW_TURNS)
		effects.append({"unit": defender, "text": "中毒！", "kind": "status"})
	# 火焰箭：點燃承受者腳下格（草地／森林才有效；承受者倒地照樣點燃）
	if has_item(attacker, "fire_arrow"):
		var terr := terrain_at(map_rows, defender["pos"])
		if not terr.is_empty() and String(terr["name"]) in ["草地", "森林"]:
			var ignited := ignite(map_rows, [defender["pos"]], burning, false, earth_heart_bonus(attacker))
			burning.clear()
			for k in ignited.keys():
				burning[k] = ignited[k]
			effects.append({"unit": defender, "text": "點燃！", "kind": "status"})
	if int(defender["hp"]) > 0 and int(attacker["hp"]) > 0:
		var cdmg := counter_damage(map_rows, defender, attacker, walls, decay_zones, scorched)
		if cdmg > 0:
			cdmg += marked_bonus(defender, attacker) # 反擊打在被標記者身上同樣吃加成
			var counter_crit := roll_crit(rng, defender)
			if counter_crit:
				cdmg = crit_damage(cdmg)
			if deal_damage(attacker, cdmg):
				effects.append({"unit": attacker, "text": "護盾吸收！", "kind": "status", "absorbed": true})
			else:
				effects.append({"unit": attacker, "text": ("暴擊 -%d 反擊" % cdmg) if counter_crit else ("-%d 反擊" % cdmg), "kind": "counter"})
				note_hidden_damage(attacker, effects)
		if int(attacker["hp"]) > 0 and "thorn_armor" in defender.get("items", []) and manhattan(attacker["pos"], defender["pos"]) <= 1:
			var reflect := reduce_damage(attacker, THORN_REFLECT)
			if deal_damage(attacker, reflect):
				effects.append({"unit": attacker, "text": "護盾吸收！", "kind": "status", "absorbed": true})
			else:
				effects.append({"unit": attacker, "text": "-%d 反傷" % reflect, "kind": "counter"})
				note_hidden_damage(attacker, effects)
	effects.append_array(collect_phoenix_effects([attacker, defender]))
	return effects

## 最強火力只加倍攻擊、不加倍治療：治療公式以加倍前攻擊計
static func heal_atk(unit: Dictionary) -> int:
	return int(unit["atk"]) / 2 if "strongest_firepower" in unit.get("items", []) else int(unit["atk"])

static func heal_amount(healer: Dictionary) -> int:
	return heal_atk(healer) + 60 + (30 if "passive_heal_up" in healer.get("passives", []) else 0)

## 治療者可治療自己：有效射程下限為 0（含自身格）；攻擊者照 min_range。
static func effective_min_range(unit: Dictionary) -> int:
	return 0 if unit.get("healer", false) else int(unit["min_range"])

## 目前位置可行動的目標：治療者找我方（含自己，滿血除外），攻擊者找敵方。
static func action_targets(unit: Dictionary, units: Array, walls: Dictionary = {}, map_rows: Array = [], fog_zones: Dictionary = {}) -> Array:
	var result: Array = []
	var want_team := "ally" if unit.get("healer", false) else "enemy"
	for u in units:
		if u["hp"] <= 0 or u["team"] != want_team:
			continue
		if unit.get("healer", false) and u["hp"] >= u["max_hp"]:
			continue
		if not unit.get("healer", false) and not can_be_targeted_by(map_rows, unit, u):
			continue # 林間隱匿生效中不可被選為普通攻擊目標（遠望鏡可看穿）
		if not unit.get("healer", false) and not can_be_normal_attacked_by(unit, u, fog_zones):
			continue # 濃霧內不可被遠程普通攻擊選為目標（距離1／遠望鏡除外）
		var d := manhattan(unit["pos"], u["pos"])
		if d >= effective_min_range(unit) and d <= effective_max_range(unit): # 瞄準：普通攻擊最大射程+1（治療不吃）
			# 城牆阻擋直線射擊（治療不受牆阻擋）
			if not unit.get("healer", false) and line_blocked_by_wall(unit["pos"], u["pos"], walls):
				continue
			result.append(u)
	return result

## 簡單敵方 AI：選「移動後能攻擊、傷害最高」的行動；打不到就朝最近我方靠近。
## 回傳 {move_to: Vector2i, target: Dictionary or null}
static func enemy_decide(map_rows: Array, unit: Dictionary, units: Array, walls: Dictionary = {}, muddy: Dictionary = {}, frozen: Dictionary = {}, decay_zones: Dictionary = {}, scorched: Dictionary = {}, fog_zones: Dictionary = {}) -> Dictionary:
	var reach := move_range(map_rows, unit, units, walls, muddy, frozen)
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
			if not can_be_targeted_by(map_rows, unit, u):
				continue # 敵AI選目標遵守林間隱匿（遠望鏡持有者除外）
			if not can_be_normal_attacked_by(unit, u, fog_zones, p):
				continue # 敵AI選目標遵守濃霧（移動後距離>=2不可選霧內目標）
			var d := manhattan(p, u["pos"])
			if d >= int(unit["min_range"]) and d <= effective_max_range(unit) and not line_blocked_by_wall(p, u["pos"], walls): # 瞄準射程+1
				# 被掩護目標的傷害實際打在掩護者身上，評分以掩護者為準
				var eff := coverer_of(u)
				if eff.is_empty():
					eff = u
				# 城牆掩護以移動後位置 p 判定（damage 以 attacker pos 計，暫借 unit 位置）
				var dmg := damage(map_rows, unit, eff, walls, decay_zones, scorched) if p == unit["pos"] else damage(map_rows, {"pos": p, "atk": unit["atk"], "hp": unit["hp"], "max_hp": unit.get("max_hp", unit["hp"]), "passives": unit.get("passives", []), "items": unit.get("items", []), "struck": unit.get("struck", false), "blood_rage_turns": unit.get("blood_rage_turns", 0), "atk_up_amount": unit.get("atk_up_amount", 0), "atk_up_turns": unit.get("atk_up_turns", 0), "roar_active": unit.get("roar_active", false)}, eff, walls, decay_zones, scorched)
				# 反擊風險：實際承受者未倒地且在反擊射程內時，扣分（站位以移動後位置 p 計）；
				# 護盾吸收整次傷害、承受者必存活反擊，斬殺加分不成立（打掉護盾本身仍有價值）
				var counter_risk := 0
				if (dmg < int(eff["hp"]) or has_shield(eff)) and counter_rate(eff) > 0:
					var cd := manhattan(eff["pos"], p)
					if cd >= int(eff["min_range"]) and cd <= int(eff["max_range"]):
						counter_risk = maxi(1, int(round(float(damage(map_rows, eff, unit, walls, decay_zones, scorched)) * float(counter_rate(eff)) / 100.0)))
				var score := dmg * 10 + (1000 if dmg >= eff["hp"] and not has_shield(eff) else 0) - counter_risk * 6 - int(reach[p]) * 10
				if shadow_cloth_active(map_rows, u):
					score -= SHADOW_CLOTH_AI_PENALTY # 影行衣：森林格較不易被選為目標
				if score > best["score"]:
					best = {"move_to": p, "target": u, "score": score}
	if best["target"] != null:
		return best
	# 打不到：往最近敵方靠近（移動後距離最小，次選地形防禦高）
	var nearest: Dictionary = {}
	var nd := 9999
	for u in units:
		if u["team"] != unit["team"] and u["hp"] > 0 and (taunter == null or u == taunter):
			var d := manhattan(unit["pos"], u["pos"]) + (2 if shadow_cloth_active(map_rows, u) else 0) # 影行衣森林格降低靠近優先
			if d < nd:
				nd = d
				nearest = u
	if nearest.is_empty():
		return best
	for p in reach.keys():
		var d := manhattan(p, nearest["pos"])
		var t := terrain_at(map_rows, p)
		var score := -d * 100 + int(t.get("def", 0)) * 2 - int(reach[p]) * 10
		if score > best["score"]:
			best = {"move_to": p, "target": null, "score": score}
	return best

## 混亂目標：離自己最近的存活單位（不分敵我、不含自己；同距離以 rng
## 隨機挑一個，rng 為 null 時取清單第一名）。隱匿生效中的敵方單位不可選
## （比照普通攻擊選目標，遠望鏡可看穿；同隊隱匿者隊友知道位置、可被選）。
static func confused_target(map_rows: Array, unit: Dictionary, units: Array, rng: RandomNumberGenerator = null) -> Dictionary:
	var best_dist := 9999
	var cands: Array = []
	for u in units:
		if u == unit or int(u["hp"]) <= 0:
			continue
		if not can_be_targeted_by(map_rows, unit, u):
			continue
		var d := manhattan(unit["pos"], u["pos"])
		if d < best_dist:
			best_dist = d
			cands = [u]
		elif d == best_dist:
			cands.append(u)
	if cands.is_empty():
		return {}
	return cands[rng.randi_range(0, cands.size() - 1)] if rng != null and cands.size() > 1 else cands[0]

## 混亂啟動決策：朝最近單位移動後只用普通攻擊（治療師也打傷害、不治療；
## Boss 大招不觸發，畫面層處理）。移動範圍含定身／緩速／地形費用；
## 能攻擊的落點選傷害高、能擊殺者（不特別避反擊，混亂不算計）；
## 打不到就朝目標靠近（移動後距離最小）。濃霧內目標距離>=2不可選
## （不分敵我，遠望鏡看穿；距離1照常）。回傳 {move_to, target or null}，
## target 為 null 表示本回合打不到（仍朝其移動）。無其他單位時原地不動。
static func confused_decide(map_rows: Array, unit: Dictionary, units: Array, walls: Dictionary = {}, muddy: Dictionary = {}, frozen: Dictionary = {}, decay_zones: Dictionary = {}, scorched: Dictionary = {}, fog_zones: Dictionary = {}, rng: RandomNumberGenerator = null) -> Dictionary:
	var target := confused_target(map_rows, unit, units, rng)
	if target.is_empty():
		return {"move_to": unit["pos"], "target": null}
	var reach := move_range(map_rows, unit, units, walls, muddy, frozen)
	var best := {"move_to": unit["pos"], "target": null, "score": -99999}
	for p in reach.keys():
		var d := manhattan(p, target["pos"])
		var fog_blocked: bool = in_dense_fog(target, fog_zones) and d >= 2 and "far_sight_lens" not in unit.get("items", [])
		if d >= int(unit["min_range"]) and d <= effective_max_range(unit) and not fog_blocked and not line_blocked_by_wall(p, target["pos"], walls):
			var eff := coverer_of(target)
			if eff.is_empty():
				eff = target
			var probe := unit.duplicate()
			probe["pos"] = p
			var dmg := damage(map_rows, probe, eff, walls, decay_zones, scorched)
			var score := 100000 + dmg * 10 + (10000 if dmg >= int(eff["hp"]) and not has_shield(eff) else 0) + int(terrain_at(map_rows, p).get("def", 0)) * 2 - int(reach[p]) * 10
			if score > best["score"]:
				best = {"move_to": p, "target": target, "score": score}
	if best["target"] != null:
		return best
	for p in reach.keys():
		var d := manhattan(p, target["pos"])
		var score := -d * 100 + int(terrain_at(map_rows, p).get("def", 0)) * 2 - int(reach[p]) * 10
		if score > best["score"]:
			best = {"move_to": p, "target": null, "score": score}
	return best

## 勝負判定：保護目標（protect_npc）倒地優先判負（同場全滅敵人也不算勝）；
## 其餘全滅敵方勝、我方全倒負。
static func check_victory(units: Array) -> String:
	for u in units:
		if bool(u.get("protect_npc", false)) and int(u["hp"]) <= 0:
			return "lose"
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
const MP_REGEN := 40 # 舊常數保留相容；實際回復為上限10%
const SKILLS := {
	"thrust": {"name": "突刺", "mp": 45, "desc": "直線2格低傷害，可打隔一格目標"},
	"minor_heal": {"name": "初階治療", "mp": 50, "desc": "射程0-2（含自己）單體低回復"},
	"shield_bash": {"name": "盾擊", "mp": 40, "desc": "低傷害，擊退1格；撞牆／撞單位追加傷害"},
	"stance": {"name": "守勢", "mp": 60, "desc": "防禦提升、移動歸零，受擊反擊50%傷害，1回合"},
	"taunt": {"name": "挑釁", "mp": 90, "desc": "環形2格內敵人下回合優先攻擊自己"},
	"pin_arrow": {"name": "釘足箭", "mp": 80, "desc": "射程2-3低傷害，目標移動-2，1回合"},
	"lob": {"name": "拋射", "mp": 60, "desc": "環形3-4格低傷害，越過障礙與單位"},
	"heal": {"name": "治療", "mp": 120, "desc": "射程0-2（含自己）單體中回復"},
	"cross_heal": {"name": "範圍治療", "mp": 250, "desc": "射程0-2選中心，十字內我方低回復"},
	"cover": {"name": "掩護", "mp": 120, "desc": "與相鄰隊友交換位置，替其承受下一次攻擊"},
	"iron_push": {"name": "鐵壁推進", "mp": 170, "desc": "向前推進2格，沿途敵人受低傷害並被擊退"},
	"immovable": {"name": "不動如山", "mp": 240, "desc": "自身與相鄰隊友防禦大升、免疫擊退／拉近，2回合"},
	"city_wall": {"name": "城牆", "mp": 270, "desc": "相鄰格築3格城牆，2回合；擋移動與直線射擊，牆後友軍遠程傷害減半"},
	"reckless_strike": {"name": "捨身擊", "mp": 70, "desc": "中傷害，自身受少量反傷"},
	"leap_strike": {"name": "跳劈", "mp": 110, "desc": "跳到2格內空地，相鄰敵人受低傷害"},
	"whirlwind": {"name": "旋風斬", "mp": 150, "desc": "周圍所有單位受中傷害（不分敵我）"},
	"blood_rage": {"name": "血怒", "mp": 200, "desc": "HP越低攻擊越高（最高+60），3回合；期間治療減半"},
	"grapple_throw": {"name": "擒抱投擲", "mp": 260, "desc": "投擲相鄰敵人至3格內空地，落點與相鄰單位受中傷害（不分敵我）"},
	"asura_field": {"name": "修羅場", "mp": 280, "desc": "十字2格內所有單位受高傷害（不分敵我），自己HP降至1"},
	"armor_break": {"name": "破甲斬", "mp": 100, "desc": "中傷害，目標防禦-40，2回合"},
	"swallow_return": {"name": "燕返", "mp": 140, "desc": "中傷害，攻擊後與目標交換位置"},
	"gale_combo": {"name": "疾風連斬", "mp": 190, "desc": "連擊兩次，各低傷害；第二擊可換相鄰目標"},
	"sword_wave": {"name": "劍氣", "mp": 260, "desc": "直線4格穿透所有單位，距離越遠傷害越低"},
	"double_arrow": {"name": "連珠箭", "mp": 110, "desc": "射程2-3射兩箭，各低傷害；可同目標或分射兩名"},
	"blast_arrow": {"name": "爆裂箭", "mp": 150, "desc": "射程2-3十字低傷害並點燃草地；森林只燒命中格，1回合"},
	"pierce_arrow": {"name": "貫穿箭", "mp": 210, "desc": "直線5格穿透所有單位，中傷害，距離越遠越低"},
	"rain_arrow": {"name": "天雨箭", "mp": 260, "desc": "指定3×3（射程4）中傷害（不分敵我），平地／草地變泥濘2回合（移動成本+1）"},
	"musou_blade": {"name": "無想劍", "mp": 300, "desc": "高傷害；擊殺回復全部MP並再行動（每場1次）"},
	"fire_spark": {"name": "火花", "mp": 50, "desc": "射程1-2低火傷害並點燃目標格（可點空草地／森林）；裝備火油瓶時傷害+30%、燃燒+1回合"},
	"ice_cone": {"name": "冰錐", "mp": 80, "desc": "射程1-2低冰傷害，目標移動-2，1回合（可點空水面凍成冰面3回合）；裝備冰凍裝置時傷害+30%、凍結+1回合"},
	"lightning_chain": {"name": "雷鏈", "mp": 130, "desc": "射程1-3中雷傷害，跳至相鄰另一敵人低傷害（只跳1次）；目標站水面／冰面傷害+50%"},
	"earth_wall": {"name": "土牆", "mp": 180, "desc": "2格內空格築1格土牆，2回合；只擋移動；路障工具加強：持續+1回合"},
	"flame_cross": {"name": "烈焰十字", "mp": 260, "desc": "射程1-3十字中火傷害，點燃草地並沿草地擴散；裝備火油瓶時傷害+30%、燃燒+1回合"},
	"blizzard": {"name": "暴風雪", "mp": 320, "desc": "環形2-4低冰傷害，敵人移動-2，1回合；環內水面凍結3回合；裝備冰凍裝置時傷害+30%、凍結+1回合"},
	"mark": {"name": "標記", "mp": 60, "desc": "射程2-4標記敵人2回合，我方對其傷害+30"},
	"retreat_shot": {"name": "退射", "mp": 90, "desc": "射程2-3低傷害，攻擊後退至更遠離目標的空地"},
	"trap": {"name": "陷阱", "mp": 130, "desc": "相鄰空格放陷阱2回合，敵人踩上受中傷害＋定身1回合"},
	"forest_hide": {"name": "林間隱匿", "mp": 180, "desc": "在森林格不可被選為目標（範圍仍波及），至攻擊為止"},
	"suppression_shot": {"name": "牽制射擊", "mp": 260, "desc": "射程2-4十字低傷害，敵人移動-2，1回合（只傷敵人）"},
	"purify": {"name": "淨化", "mp": 70, "desc": "射程0-2解除1個負面狀態（依優先序；淨化符多解1個）"},
	"sanctuary": {"name": "庇護", "mp": 170, "desc": "射程0-2隊友護盾吸收1次傷害，2回合（不可重複）"},
	"inspire": {"name": "鼓舞", "mp": 45, "desc": "射程0-2隊友攻擊+30，2回合（祝福符+1回合）"},
	"swift_blessing": {"name": "疾風祝福", "mp": 70, "desc": "射程0-2隊友移動+2，2回合（祝福符+1回合）"},
	"aegis_blessing": {"name": "鐵壁祝福", "mp": 110, "desc": "射程0-2隊友防禦+40，2回合（祝福符+1回合）"},
	"chain_blessing": {"name": "連鎖祝福", "mp": 170, "desc": "射程0-3選中心，十字內我方攻擊+20、防禦+20，2回合（祝福符+1回合）"},
	"mana_song": {"name": "回魔之歌", "mp": 220, "desc": "周圍2格內我方回復MP上限15%（含自己）"},
	"re_action": {"name": "再行動", "mp": 300, "desc": "射程0-2已行動隊友再行動（同回合不可連續對同一人）"},
	"weaken": {"name": "弱化", "mp": 50, "desc": "射程1-3目標攻擊-30，2回合（詛咒符+1回合）"},
	"slow_curse": {"name": "緩速咒", "mp": 75, "desc": "射程1-3目標移動-2，2回合（詛咒符+1回合）"},
	"poison_fog": {"name": "毒霧", "mp": 130, "desc": "射程1-3十字中毒，每回合30傷，3回合（詛咒符+1回合）"},
	"silence": {"name": "封魔", "mp": 180, "desc": "射程1-3目標不可用技能，2回合（詛咒符+1回合）"},
	"confusion": {"name": "混亂", "mp": 260, "desc": "射程1-3目標下回合攻擊最近單位（不分敵我，只用普攻）"},
	"decay_field": {"name": "衰弱領域", "mp": 300, "desc": "指定3×3（射程3）敵人防禦-40，2回合，離開失效（詛咒符+1回合）"},
	"revive": {"name": "蘇生", "mp": 320, "desc": "相鄰倒地隊友以25% HP復活，本回合不可行動"},
	"holy_field": {"name": "聖光領域", "mp": 380, "desc": "自身3×3我方中回復＋解除負面，區域2回合（治療圖騰+1回合）"},
	"hunting_ground": {"name": "獵場", "mp": 300, "desc": "標記所有敵人2回合，我方移動不受地形成本影響，1回合"},
	"meteor": {"name": "隕石", "mp": 380, "desc": "指定3×3（射程4）高傷害，地形變焦土3回合"},
	"hero_epic": {"name": "英雄史詩", "mp": 350, "desc": "全場我方攻擊+30、防禦+40、移動+2，2回合，並解除全部負面（祝福符+1回合）"},
	"fate_reversal": {"name": "命運逆轉", "mp": 350, "desc": "射程1-4目標攻／防／移動增益轉為等量減益，護盾消除（詛咒符+1回合）"},
	"roar": {"name": "怒吼", "mp": 40, "desc": "攻擊+40、防禦-30，1回合"},
	"sidestep": {"name": "側步", "mp": 65, "desc": "本回合攻擊後可再移動2格"},
	"aim": {"name": "瞄準", "mp": 40, "desc": "本回合下一次攻擊最大射程+1（普攻／單體技能）"},
	"sprint": {"name": "疾走", "mp": 40, "desc": "本回合移動+2（移動前施放）"},
}

static func skill_def(skill_id: String) -> Dictionary:
	return SKILLS.get(skill_id, {})

static func can_afford(unit: Dictionary, skill_id: String) -> bool:
	return int(unit.get("mp", 0)) >= int(skill_def(skill_id).get("mp", 9999))

static func regen_mp(unit: Dictionary, amount: int = -1) -> void:
	var regen := amount if amount >= 0 else maxi(1, int(unit.get("max_mp", 0)) / 10)
	unit["mp"] = mini(int(unit.get("max_mp", 0)), int(unit.get("mp", 0)) + regen)

## 技能顯示範圍格（紅格；與藍移動格重疊為紫格，由畫面層處理）
static func skill_tiles(map_rows: Array, unit: Dictionary, skill_id: String, units: Array = [], walls: Dictionary = {}, frozen: Dictionary = {}, traps: Dictionary = {}) -> Array:
	var from: Vector2i = unit["pos"]
	match skill_id:
		"thrust":
			var tiles: Array = []
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				for step in [1, 2]:
					var p: Vector2i = from + d * step
					if is_shooting_wall(walls, p):
						break # 城牆阻擋直線：牆格與牆後都不在範圍（土牆不擋射擊）
					if not terrain_at(map_rows, p).is_empty():
						tiles.append(p)
			return tiles
		"city_wall":
			# 回傳可點選的相鄰中心格（牆身預覽由畫面層以 wall_cells 繪製）
			var tiles: Array = []
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var c: Vector2i = from + d
				if units.is_empty():
					if not terrain_at(map_rows, c).is_empty():
						tiles.append(c)
				elif wall_placement_valid(map_rows, unit, c, units, walls):
					tiles.append(c)
			return tiles
		"leap_strike":
			# 跳格2：落點限1-2格內可通行空地（可越過單位／牆／地形，只看落點）
			var tiles: Array = []
			for p in range_tiles(map_rows, from, 1, 2):
				var t := terrain_at(map_rows, p)
				if t.is_empty() or (not t["passable"] and not (frozen.has(p) and String(t["name"]) == "水域")) or walls.has(p):
					continue
				var occupied := false
				for u in units:
					if int(u["hp"]) > 0 and u["pos"] == p:
						occupied = true
				if not occupied:
					tiles.append(p)
			return tiles
		"earth_wall":
			return earth_wall_tiles(map_rows, unit, units, walls)
		"asura_field":
			# 自身十字2：四方向各1-2格（同範圍治療十字形狀，不含斜角、不含自身格）
			var tiles: Array = []
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				for step in [1, 2]:
					var p: Vector2i = from + d * step
					if not terrain_at(map_rows, p).is_empty():
						tiles.append(p)
			return tiles
		"cross_heal":
			return cross_heal_center_tiles(map_rows, unit, units)
		"chain_blessing":
			return chain_blessing_center_tiles(map_rows, unit, units)
		"mana_song":
			return range_tiles(map_rows, from, 0, 2)
		"re_action":
			return range_tiles(map_rows, from, 0, 2)
		"weaken", "slow_curse", "silence", "confusion":
			# 單體減益射程1-3；鷹眼透鏡單體技能最大射程+1（最小射程本就1）
			return range_tiles(map_rows, from, 1, 4) if "eagle_eye_lens" in unit.get("items", []) else range_tiles(map_rows, from, 1, 3)
		"lightning_chain":
			# 單體攻擊技能射程1-3；鷹眼透鏡+1、瞄準再+1疊加（比照釘足箭）
			var lc_bonus := (1 if "eagle_eye_lens" in unit.get("items", []) else 0) + (1 if aim_pending(unit) else 0)
			return range_tiles(map_rows, from, 1, 3 + lc_bonus)
		"fate_reversal":
			# 命運逆轉射程1-4；鷹眼透鏡單體技能最大射程+1
			return range_tiles(map_rows, from, 1, 5) if "eagle_eye_lens" in unit.get("items", []) else range_tiles(map_rows, from, 1, 4)
		"poison_fog":
			return poison_fog_center_tiles(map_rows, unit, units, walls, frozen)
		"decay_field":
			return decay_center_tiles(map_rows, unit, walls, frozen)
		"minor_heal", "heal", "taunt", "stance", "purify", "sanctuary", "inspire", "swift_blessing", "aegis_blessing":
			return range_tiles(map_rows, from, 0, 2)
		"roar", "sidestep", "aim", "sprint":
			return [from] # 自 buff：點自身格施放（不佔行動）
		"cover", "whirlwind", "grapple_throw":
			return range_tiles(map_rows, from, 1, 1)
		"shield_bash", "reckless_strike", "armor_break", "swallow_return", "gale_combo", "musou_blade":
			return range_tiles(map_rows, from, 1, 2 if aim_pending(unit) else 1) # 瞄準：單體攻擊技能最大射程+1
		"fire_spark":
			return fire_spark_tiles(map_rows, unit, units, walls)
		"ice_cone":
			return ice_cone_tiles(map_rows, unit, units, walls)
		"sword_wave", "pierce_arrow":
			# 直線穿透：劍氣4格／貫穿箭5格，城牆格與牆後不在範圍（直線射擊被牆阻擋）
			var max_len := 4 if skill_id == "sword_wave" else 5
			var tiles: Array = []
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				for step in range(1, max_len + 1):
					var p: Vector2i = from + d * step
					if is_shooting_wall(walls, p):
						break # 城牆擋直線，土牆不擋
					if not terrain_at(map_rows, p).is_empty():
						tiles.append(p)
			return tiles
		"blast_arrow":
			return blast_center_tiles(map_rows, unit, walls, frozen)
		"flame_cross":
			return flame_center_tiles(map_rows, unit, walls, frozen)
		"blizzard":
			# 環形2-4：以施放者為中心、曼哈頓距離2-4的一圈（貼身與自身格不在範圍）
			return range_tiles(map_rows, from, 2, 4)
		"rain_arrow", "meteor":
			return rain_center_tiles(map_rows, unit)
		"hunting_ground", "hero_epic":
			return [from] # 全場技能，點自身施放（目標紅框由 skill_targets 標示）
		"immovable", "blood_rage":
			return range_tiles(map_rows, from, 0, 1)
		"iron_push":
			var tiles: Array = []
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				for step in [1, 2]:
					var p: Vector2i = from + d * step
					if not terrain_at(map_rows, p).is_empty():
						tiles.append(p)
			return tiles
		"pin_arrow", "double_arrow", "retreat_shot":
			# 鷹眼透鏡：單體技能最大射程+1、最小射程取消（退射為單體射擊，比照連珠箭適用）；瞄準再+1疊加、最小射程不變
			var aim_bonus := 1 if aim_pending(unit) else 0
			return range_tiles(map_rows, from, 1, 4 + aim_bonus) if "eagle_eye_lens" in unit.get("items", []) else range_tiles(map_rows, from, 2, 3 + aim_bonus)
		"mark":
			# 標記射程2-4；鷹眼透鏡單體技能同理1-5
			return range_tiles(map_rows, from, 1, 5) if "eagle_eye_lens" in unit.get("items", []) else range_tiles(map_rows, from, 2, 4)
		"trap":
			return trap_tiles(map_rows, unit, units, walls, frozen, traps)
		"forest_hide":
			return [from]
		"suppression_shot":
			return suppression_center_tiles(map_rows, unit, units, walls, frozen)
		"revive":
			return range_tiles(map_rows, from, 1, 1)
		"holy_field":
			return holy_field_tiles(map_rows, unit)
		"lob":
			var lob_aim := 1 if aim_pending(unit) else 0 # 瞄準與鷹眼疊加、最小射程不變
			return range_tiles(map_rows, from, 2, 5 + lob_aim) if "eagle_eye_lens" in unit.get("items", []) else range_tiles(map_rows, from, 3, 4 + lob_aim)
	return []

## 可點選施放的目標單位（突刺/挑釁/範圍治療為範圍效果，點任一目標或自身格施放）
static func skill_targets(map_rows: Array, unit: Dictionary, units: Array, skill_id: String, walls: Dictionary = {}, frozen: Dictionary = {}, traps: Dictionary = {}) -> Array:
	if skill_id in ["city_wall", "leap_strike", "blast_arrow", "rain_arrow", "earth_wall", "flame_cross", "trap", "suppression_shot", "cross_heal", "thrust", "chain_blessing", "poison_fog", "decay_field", "meteor"]:
		return [] # 格子目標技能，點格施放（爆裂箭點命中格／天雨箭點區域中心／土牆點空格，範圍預覽由畫面層 hover 顯示）
	var tiles := skill_tiles(map_rows, unit, skill_id, units, walls, frozen, traps)
	var result: Array = []
	if skill_id == "revive":
		# 蘇生：相鄰倒地隊友；倒地格被存活單位佔著或已有牆時不可復活（會重疊／卡牆）
		for u in units:
			if int(u["hp"]) > 0 or u["team"] != unit["team"] or u["pos"] not in tiles or walls.has(u["pos"]):
				continue
			var occupied := false
			for o in units:
				if int(o["hp"]) > 0 and o["pos"] == u["pos"]:
					occupied = true
			if not occupied:
				result.append(u)
		return result
	if skill_id == "holy_field":
		return holy_field_units(map_rows, unit, units) # 3×3內我方受益者（紅框標示）
	# 林間隱匿：單體技能不可選隱匿生效中的敵人（遠望鏡除外）；範圍／直線穿透／
	# 環形／挑釁等波及型技能仍可波及，不在此過濾。火花／冰錐點格打人屬單體選目標。
	if skill_id == "hunting_ground":
		return hunting_ground_foes(unit, units)
	if skill_id == "hero_epic":
		return team_units(unit, units)
	var area_skill: bool = skill_id in ["whirlwind", "asura_field", "sword_wave", "pierce_arrow", "blizzard", "taunt", "thrust", "hunting_ground"] # 獵場全場標記波及隱匿者
	for u in units:
		if u["hp"] <= 0 or u["pos"] not in tiles:
			continue
		if not area_skill and u["team"] != unit["team"] and not can_be_targeted_by(map_rows, unit, u):
			continue
		match skill_id:
			"roar", "sidestep", "aim", "sprint":
				if u == unit:
					result.append(u)
			"blood_rage", "forest_hide":
				if u == unit:
					result.append(u)
			"whirlwind", "asura_field", "sword_wave", "pierce_arrow":
				if u != unit:
					result.append(u) # 不分敵我，隊友也列入紅框警示
			"grapple_throw":
				if u["team"] != unit["team"] and not is_immovable(u):
					result.append(u) # 不動如山免疫拉近／投擲，不可選為擒抱目標
			"stance":
				if u == unit:
					result.append(u)
			"minor_heal", "heal":
				if u["team"] == unit["team"] and u["hp"] < u["max_hp"]:
					result.append(u)
			"purify":
				# 含自己；須有可解除負面狀態才可選（無負面不浪費MP）
				if u["team"] == unit["team"] and has_negative(u):
					result.append(u)
			"sanctuary":
				# 含自己；已有護盾不可重複施放（刷新不疊加，解讀待確認）
				if u["team"] == unit["team"] and not has_shield(u):
					result.append(u)
			"inspire", "swift_blessing", "aegis_blessing":
				# 含自己；已有同種增益仍可選（只刷新持續、不疊加，玩家自選）
				if u["team"] == unit["team"]:
					result.append(u)
			"mana_song":
				# 周圍2格內 MP 未滿的我方（含自己）為受益者，紅框標示
				if u["team"] == unit["team"] and int(u.get("mp", 0)) < int(u.get("max_mp", 0)):
					result.append(u)
			"re_action":
				# 本回合已行動、尚未被再行動過的隊友（未行動者給了無效，不可選）
				if u["team"] == unit["team"] and u != unit and bool(u.get("acted", false)) and not bool(u.get("reaction_blessed", false)):
					result.append(u)
			"fate_reversal":
				# 須有可逆轉增益或護盾才可選（無增益不浪費MP）；城牆阻擋直線
				if u["team"] != unit["team"] and has_reversible_buff(u) and not line_blocked_by_wall(unit["pos"], u["pos"], walls):
					result.append(u)
			"cover":
				if u["team"] == unit["team"] and u != unit:
					result.append(u)
			"immovable":
				if u["team"] == unit["team"]:
					result.append(u)
			_:
				if u["team"] != unit["team"]:
					# 釘足箭等直線射擊被城牆阻擋；拋射越過障礙不受影響
					if skill_id in ["pin_arrow", "double_arrow", "mark", "retreat_shot", "weaken", "slow_curse", "silence", "confusion", "lightning_chain"] and line_blocked_by_wall(unit["pos"], u["pos"], walls):
						continue
					result.append(u)
	return result

## 雷鏈（元素法師3）：射程1-3中雷傷害，跳躍到相鄰另一敵人（低傷害，
## 只跳躍一次【2026-12-20 已定】）；站在水面或冰面上的目標傷害+50%。
## 跳躍目標由系統選（玩家不選）：主目標相鄰（曼哈頓1）的敵人中 HP 最低者
## （同 HP 取清單順序），hover 預覽標示讓玩家可預期；隱匿者可被跳躍波及
## （比照範圍波及），隊友不被跳躍（設計明文另一敵人）。無專精對應道具
## （ITEMS.md 查無；火油瓶／冰凍裝置只加強火／冰系）。
static func lightning_wet(map_rows: Array, unit: Dictionary, frozen: Dictionary = {}) -> bool:
	var t := terrain_at(map_rows, unit["pos"])
	return (not t.is_empty() and String(t["name"]) == "水域") or frozen.has(unit["pos"])

static func lightning_chain_target(caster: Dictionary, primary: Dictionary, units: Array) -> Dictionary:
	var best: Dictionary = {}
	for u in units:
		if u == primary or int(u["hp"]) <= 0 or u["team"] == caster["team"]:
			continue
		if manhattan(primary["pos"], u["pos"]) != 1:
			continue
		if best.is_empty() or int(u["hp"]) < int(best["hp"]):
			best = u
	return best

const RECKLESS_RECOIL := 30 # 捨身擊自身反傷（待平衡；可致死）

static func skill_damage(map_rows: Array, attacker: Dictionary, defender: Dictionary, skill_id: String, walls: Dictionary = {}, decay_zones: Dictionary = {}, scorched: Dictionary = {}, frozen: Dictionary = {}, chain_jump: bool = false) -> int:
	# 低傷害＝普通傷害-3（最少1，疾風連斬／連珠箭每擊皆低傷害）；中傷害＝普通傷害（旋風斬／擒抱投擲／天雨箭，代價是不分敵我與MP）；
	# 捨身擊／破甲斬／燕返同為中傷害但單體+30；高傷害（修羅場／無想劍）＝普通傷害+60（待平衡）。
	# 劍氣／貫穿箭：距離1＝普通傷害（中傷害），每遠1格-20（遞減幅度待平衡），最少10。
	# 爆裂箭十字低傷害走預設（普通-3）。拋射越過障礙：不吃城牆掩護減半
	var base := damage(map_rows, attacker, defender, {} if skill_id == "lob" else walls, decay_zones, scorched)
	if skill_id in ["sword_wave", "pierce_arrow"]:
		return maxi(10, base - (manhattan(attacker["pos"], defender["pos"]) - 1) * 20)
	if skill_id == "lightning_chain":
		# 中雷傷害＝普通傷害（兩名目標分攤，比照旋風斬中傷害）；跳躍低傷害＝普通-3。
		# 站在水面或冰面（凍結格，含凍結地面）上的目標傷害+50%【2026-12-20 已定】，
		# 主目標與跳躍目標各自判定（解讀待確認：凍結地面視同冰面）。
		var lc := base if not chain_jump else maxi(10, base - 30)
		return maxi(1, int(round(float(lc) * 1.5))) if lightning_wet(map_rows, defender, frozen) else lc
	if skill_id in ["asura_field", "musou_blade", "meteor"]: # 高傷害＝普通+6
		return base + 60
	if skill_id == "fire_spark":
		# 低火傷害；法師裝火油瓶專精加強傷害+30%（ITEMS.md，非專精裝火油瓶不加強本招）
		var low := maxi(10, base - 30)
		return maxi(1, int(round(float(low) * 1.3))) if fire_oil_enhanced(attacker) else low
	if skill_id == "flame_cross":
		# 中火傷害（＝普通傷害，同旋風斬中傷害；單體中傷害才+30）；火油瓶專精加強+30%
		return maxi(1, int(round(float(base) * 1.3))) if fire_oil_enhanced(attacker) else base
	if skill_id in ["ice_cone", "blizzard"]:
		# 低冰傷害；法師裝冰凍裝置專精加強傷害+30%（ITEMS.md，非專精裝冰凍裝置不加強本招）
		var low_ice := maxi(10, base - 30)
		return maxi(1, int(round(float(low_ice) * 1.3))) if freeze_device_enhanced(attacker) else low_ice
	if skill_id in ["reckless_strike", "armor_break", "swallow_return"]:
		return base + 30
	if skill_id in ["whirlwind", "grapple_throw", "rain_arrow"]:
		var mult := grapple_damage_mult(attacker) if skill_id == "grapple_throw" else 1.0
		return maxi(1, int(round(float(base) * mult)))
	return maxi(10, base - 30)

static func skill_heal_amount(unit: Dictionary, skill_id: String) -> int:
	match skill_id:
		"minor_heal":
			return 50 + heal_atk(unit) / 3 + (30 if "passive_heal_up" in unit.get("passives", []) else 0)
		"cross_heal":
			var cross_base := 40 + heal_atk(unit) / 3 + (30 if "passive_heal_up" in unit.get("passives", []) else 0)
			# 治療圖騰專精加強（ITEMS.md）：治療師裝備範圍治療回復量+60%
			return maxi(1, int(round(float(cross_base) * 1.6))) if heal_totem_enhanced(unit) else cross_base
		"heal", "holy_field":
			return heal_amount(unit) # 聖光領域中回復＝治療量
	return 0

## 擊退落點：沿攻擊者->目標方向再退 1 格；不可通行或有單位則 blocked
static func knockback_result(map_rows: Array, attacker_pos: Vector2i, target: Dictionary, units: Array, walls: Dictionary = {}, frozen: Dictionary = {}) -> Dictionary:
	if is_immovable(target):
		return {"pos": target["pos"], "blocked": true, "immune": true}
	var dir: Vector2i = target["pos"] - attacker_pos
	dir = Vector2i(signi(dir.x), signi(dir.y))
	var dest: Vector2i = target["pos"] + dir
	var t := terrain_at(map_rows, dest)
	if t.is_empty() or (not t["passable"] and not (frozen.has(dest) and String(t["name"]) == "水域")) or walls.has(dest):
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
static func _skill_hit(effects: Array, attacker: Dictionary, intended: Dictionary, amount: int, crit: bool, suffix: String = "") -> Dictionary:
	var actual := coverer_of(intended)
	if actual.is_empty():
		actual = intended
		amount += marked_bonus(attacker, intended) # 標記加成（掩護攔截時不加，見下）
	else:
		intended["covered_by"] = null
		effects.append({"unit": actual, "text": "掩護！", "kind": "status"})
	# 護盾整次吸收（掩護攔截時吃掩護者的護盾）；附加效果仍作用原目標、
	# 反擊／荊棘仍觸發（absorbed 標記供 apply_skill 認定受擊者），隱匿不打破
	if deal_damage(actual, amount):
		effects.append({"unit": actual, "text": "護盾吸收！", "kind": "status", "absorbed": true})
	else:
		effects.append({"unit": actual, "text": ("暴擊 -%d%s" % [amount, suffix]) if crit else ("-%d%s" % [amount, suffix]), "kind": "crit" if crit else "damage"})
		note_hidden_damage(actual, effects) # 範圍波及等受傷打破隱匿（濃霧可再觸發一次）
	return actual

## 直線穿透技能線上的單位（依距離由近到遠，不分敵我）；cast_pos 決定方向
## （直線1-max_len格任一格），城牆格之後的單位不在線上（牆阻擋直線射擊）。
## 方向不合法回傳空陣列。
static func line_skill_units(map_rows: Array, caster: Dictionary, units: Array, cast_pos: Vector2i, max_len: int, walls: Dictionary = {}) -> Array:
	var delta: Vector2i = cast_pos - caster["pos"]
	if (delta.x == 0) == (delta.y == 0) or absi(delta.x) + absi(delta.y) > max_len:
		return []
	var dir := Vector2i(signi(delta.x), signi(delta.y))
	var result: Array = []
	for step in range(1, max_len + 1):
		var p: Vector2i = caster["pos"] + dir * step
		if is_shooting_wall(walls, p) or terrain_at(map_rows, p).is_empty():
			break # 城牆擋直線，土牆不擋
		for u in units:
			if int(u["hp"]) > 0 and u != caster and u["pos"] == p:
				result.append(u)
	return result

## 劍氣直線4上的單位
static func sword_wave_units(map_rows: Array, caster: Dictionary, units: Array, cast_pos: Vector2i, walls: Dictionary = {}) -> Array:
	return line_skill_units(map_rows, caster, units, cast_pos, 4, walls)

## 貫穿箭直線5上的單位
static func pierce_arrow_units(map_rows: Array, caster: Dictionary, units: Array, cast_pos: Vector2i, walls: Dictionary = {}) -> Array:
	return line_skill_units(map_rows, caster, units, cast_pos, 5, walls)

## 火油瓶專精加強（ITEMS.md）：只有元素法師裝備時加強火系技能
## （傷害+30%、燃燒持續+1回合）；非專精者裝火油瓶是工具基本效果、不加強火花。
static func fire_oil_enhanced(caster: Dictionary) -> bool:
	return job_matches(caster, "元素法師") and "fire_oil" in caster.get("items", [])

## 火花可選格：射程1-2（曼哈頓）、非牆格、直線不被城牆阻擋，且格上有敵人
## （低火傷害＋點燃該格）或為無人站的草地／森林格（只點燃地形）；
## 隊友站的格不可選（不燒隊友腳下），空平地／岩石／水域無效果不可選。
static func fire_spark_tiles(map_rows: Array, unit: Dictionary, units: Array = [], walls: Dictionary = {}) -> Array:
	var tiles: Array = []
	for p in range_tiles(map_rows, unit["pos"], 1, 2):
		var t := terrain_at(map_rows, p)
		if t.is_empty() or walls.has(p) or line_blocked_by_wall(unit["pos"], p, walls):
			continue
		var occupant: Dictionary = {}
		for u in units:
			if int(u["hp"]) > 0 and u["pos"] == p:
				occupant = u
				break
		if not occupant.is_empty():
			if occupant["team"] != unit["team"] and can_be_targeted_by(map_rows, unit, occupant):
				tiles.append(p) # 隱匿生效中不可點其格選為目標（遠望鏡除外）
		elif String(t["name"]) in ["草地", "森林"]:
			tiles.append(p)
	return tiles

## 冰凍裝置專精加強（ITEMS.md）：只有元素法師裝備時加強冰系技能
## （傷害+30%、凍結地形持續+1回合）；非專精者裝冰凍裝置是工具基本效果、不加強冰錐。
static func freeze_device_enhanced(caster: Dictionary) -> bool:
	return job_matches(caster, "元素法師") and "freeze_device" in caster.get("items", [])

const ICE_SLOW := 2 # 冰錐緩速移動下降量（同釘足箭，待平衡；持續1回合）

## 冰錐可選格：射程1-2（曼哈頓）、非城牆格、直線不被城牆阻擋，且格上有敵人
## （低冰傷害＋緩速）或為無人站的水面格（只凍結成冰面，已凍結可重點刷新）；
## 隊友站的格不可選，空平地／草地／森林／岩石無效果不可選（凍結地面是冰凍裝置工具效果）。
static func ice_cone_tiles(map_rows: Array, unit: Dictionary, units: Array = [], walls: Dictionary = {}) -> Array:
	var tiles: Array = []
	for p in range_tiles(map_rows, unit["pos"], 1, 2):
		var t := terrain_at(map_rows, p)
		if t.is_empty() or is_shooting_wall(walls, p) or line_blocked_by_wall(unit["pos"], p, walls):
			continue
		var occupant: Dictionary = {}
		for u in units:
			if int(u["hp"]) > 0 and u["pos"] == p:
				occupant = u
				break
		if not occupant.is_empty():
			if occupant["team"] != unit["team"] and can_be_targeted_by(map_rows, unit, occupant):
				tiles.append(p) # 隱匿生效中不可點其格選為目標（遠望鏡除外）
		elif String(t["name"]) == "水域" and not walls.has(p):
			tiles.append(p)
	return tiles

## 土牆可選格：2格內（曼哈頓1-2，設計「2（空格）」解讀為2格內）可通行空地；
## 水域（含冰面）／岩石／已有牆／有單位的格不可築。土牆只擋移動、不擋射擊、無掩護。
static func earth_wall_tiles(map_rows: Array, unit: Dictionary, units: Array = [], walls: Dictionary = {}) -> Array:
	var tiles: Array = []
	for p in range_tiles(map_rows, unit["pos"], 1, 2):
		var t := terrain_at(map_rows, p)
		if t.is_empty() or not t["passable"] or walls.has(p):
			continue
		var occupied := false
		for u in units:
			if int(u["hp"]) > 0 and u["pos"] == p:
				occupied = true
		if not occupied:
			tiles.append(p)
	return tiles

## 爆裂箭可選的命中格：射程2-3（曼哈頓）、可通行地形、非牆格、直線射擊不被城牆阻擋。
## 鷹眼透鏡只加強普通攻擊與單體技能，爆裂箭／貫穿箭為範圍／直線技能不適用。
static func blast_center_tiles(map_rows: Array, unit: Dictionary, walls: Dictionary = {}, frozen: Dictionary = {}) -> Array:
	var tiles: Array = []
	for p in range_tiles(map_rows, unit["pos"], 2, 3):
		var t := terrain_at(map_rows, p)
		if t.is_empty() or (not t["passable"] and not (frozen.has(p) and String(t["name"]) == "水域")) or walls.has(p):
			continue
		if line_blocked_by_wall(unit["pos"], p, walls):
			continue
		tiles.append(p)
	return tiles

## 爆裂箭十字範圍格（命中格＋四鄰，限地圖內）
static func blast_cross_tiles(map_rows: Array, center: Vector2i) -> Array:
	var tiles: Array = []
	for p in [center, center + Vector2i(1, 0), center + Vector2i(-1, 0), center + Vector2i(0, 1), center + Vector2i(0, -1)]:
		if not terrain_at(map_rows, p).is_empty():
			tiles.append(p)
	return tiles

## 範圍治療可選中心：射程0-2（含自身格）；十字內須有受傷友軍才可選（不浪費MP）
static func cross_heal_center_tiles(map_rows: Array, unit: Dictionary, units: Array = []) -> Array:
	var tiles: Array = []
	for center in range_tiles(map_rows, unit["pos"], 0, 2):
		if units.is_empty() or not cross_heal_units(map_rows, unit, units, center).is_empty():
			tiles.append(center)
	return tiles

## 範圍治療十字格（中心＋四鄰）
static func cross_heal_cross_tiles(map_rows: Array, center: Vector2i) -> Array:
	return blast_cross_tiles(map_rows, center)

## 範圍治療十字內受傷友軍（含施放者自己若在十字內）
static func cross_heal_units(map_rows: Array, caster: Dictionary, units: Array, center: Vector2i) -> Array:
	var cross := cross_heal_cross_tiles(map_rows, center)
	var result: Array = []
	for u in units:
		if int(u["hp"]) > 0 and u["team"] == caster["team"] and int(u["hp"]) < int(u["max_hp"]) and u["pos"] in cross:
			result.append(u)
	return result

## 突刺單方向直線2格上的敵人（cast_pos 決定方向；只打該方向，不打其他三方向）
static func thrust_units(map_rows: Array, caster: Dictionary, units: Array, cast_pos: Vector2i, walls: Dictionary = {}) -> Array:
	var result: Array = []
	for u in line_skill_units(map_rows, caster, units, cast_pos, 2, walls):
		if u["team"] != caster["team"]:
			result.append(u)
	return result

## 突刺方向預覽格（hover 方向的直線2格，城牆阻擋）
static func thrust_preview_tiles(map_rows: Array, caster: Dictionary, cast_pos: Vector2i, walls: Dictionary = {}) -> Array:
	var delta: Vector2i = cast_pos - caster["pos"]
	if (delta.x == 0) == (delta.y == 0) or absi(delta.x) + absi(delta.y) > 2:
		return []
	var dir := Vector2i(signi(delta.x), signi(delta.y))
	var tiles: Array = []
	for step in [1, 2]:
		var p: Vector2i = caster["pos"] + dir * step
		if is_shooting_wall(walls, p) or terrain_at(map_rows, p).is_empty():
			break
		tiles.append(p)
	return tiles

## 天雨箭可選的區域中心：射程4（曼哈頓0-4，設計未寫下限、比照字面不設下限；
## 中心可為空格／單位格／不可通行格，箭雨自上落下不受城牆直線阻擋，鷹眼透鏡不適用）。
static func rain_center_tiles(map_rows: Array, unit: Dictionary) -> Array:
	return range_tiles(map_rows, unit["pos"], 0, 4)

## 天雨箭3×3區域格（中心±1，限地圖內；地圖邊緣自然裁切）
static func rain_area_tiles(map_rows: Array, center: Vector2i) -> Array:
	var tiles: Array = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var p := center + Vector2i(dx, dy)
			if not terrain_at(map_rows, p).is_empty():
				tiles.append(p)
	return tiles

## 烈焰十字可選的中心格：射程1-3（曼哈頓）、可通行地形（冰面可）、非牆格、
## 直線不被城牆阻擋（比照火花／爆裂箭；土牆不擋）。鷹眼透鏡不適用（範圍技能）。
static func flame_center_tiles(map_rows: Array, unit: Dictionary, walls: Dictionary = {}, frozen: Dictionary = {}) -> Array:
	var tiles: Array = []
	for p in range_tiles(map_rows, unit["pos"], 1, 3):
		var t := terrain_at(map_rows, p)
		if t.is_empty() or (not t["passable"] and not (frozen.has(p) and String(t["name"]) == "水域")) or walls.has(p):
			continue
		if line_blocked_by_wall(unit["pos"], p, walls):
			continue
		tiles.append(p)
	return tiles

## 烈焰十字十字範圍格（中心＋四鄰，同爆裂箭十字形狀）
static func flame_cross_tiles(map_rows: Array, center: Vector2i) -> Array:
	return blast_cross_tiles(map_rows, center)

## 烈焰十字實際點燃格預覽：十字內草地／森林點燃，草地沿相鄰草地擴散（不限十字範圍、
## 不進森林；森林只燒十字內被命中格）。畫面層 hover 預覽與敵AI避燒隊友共用。
static func flame_ignite_preview(map_rows: Array, center: Vector2i) -> Array:
	return ignite(map_rows, flame_cross_tiles(map_rows, center), {}, true).keys()

## 牽制射擊（遊俠6）：射程2-4點中心格，十字範圍低傷害＋移動下降。
## 中心可為空格或單位格，十字波及；設計未標不分敵我，比照爆裂箭／烈焰十字
## 只傷敵人（隊友在十字內不受傷不緩速）。緩速移動-2持續1回合（比照冰錐／暴風雪）。
## 中心直線被城牆阻擋不可選（比照爆裂箭／烈焰十字，土牆不擋）；
## 鷹眼透鏡不適用（非單體）；無對應專精加強道具（ITEMS.md 查無）。
## 十字內無敵人的中心不可選（無地形效果，不浪費MP，比照暴風雪無效果不可放）。
const SUPPRESSION_SLOW := 2

static func suppression_cross_tiles(map_rows: Array, center: Vector2i) -> Array:
	return blast_cross_tiles(map_rows, center)

static func suppression_center_tiles(map_rows: Array, unit: Dictionary, units: Array = [], walls: Dictionary = {}, frozen: Dictionary = {}) -> Array:
	var tiles: Array = []
	for p in range_tiles(map_rows, unit["pos"], 2, 4):
		var t := terrain_at(map_rows, p)
		if t.is_empty() or (not t["passable"] and not (frozen.has(p) and String(t["name"]) == "水域")) or walls.has(p):
			continue
		if line_blocked_by_wall(unit["pos"], p, walls):
			continue
		var cross := suppression_cross_tiles(map_rows, p)
		var has_foe := false
		for u in units:
			if int(u["hp"]) > 0 and u["team"] != unit["team"] and u["pos"] in cross:
				has_foe = true
		if has_foe:
			tiles.append(p)
	return tiles

## 暴風雪環形2-4內的水面格（大片凍結對象，含已有冰面刷新）
static func blizzard_water_tiles(map_rows: Array, unit: Dictionary) -> Array:
	var tiles: Array = []
	for p in range_tiles(map_rows, unit["pos"], 2, 4):
		var t := terrain_at(map_rows, p)
		if not t.is_empty() and String(t["name"]) == "水域":
			tiles.append(p)
	return tiles

## 暴風雪可施放：環內有敵人（傷害＋緩速）或有水面（純凍結）才可放，無效果不浪費MP
static func blizzard_castable(map_rows: Array, unit: Dictionary, units: Array, walls: Dictionary = {}) -> bool:
	return not skill_targets(map_rows, unit, units, "blizzard", walls).is_empty() or not blizzard_water_tiles(map_rows, unit).is_empty()

## 兩段選擇技能（疾風連斬／連珠箭）的第二目標：以 target_pos 找單位，須為存活敵人；
## 是否在射程內由呼叫端以 skill_targets 驗證（第二擊可與第一擊同目標）。
static func second_target_at(units: Array, caster: Dictionary, target_pos: Vector2i) -> Dictionary:
	if target_pos.x <= -900:
		return {}
	for u in units:
		if int(u["hp"]) > 0 and u["team"] != caster["team"] and u["pos"] == target_pos:
			return u
	return {}

## 退射（遊俠3）落點：施放者2格內可通行空地（比照跳劈可越單位／牆、認冰面），
## 且與目標距離大於施放者原位置與目標距離（真的有退）。無合法落點時畫面層停在
## 第一段選擇、不施放不扣MP（比照兩段選擇取消慣例，解讀待使用者確認）。
static func retreat_landing_tiles(map_rows: Array, caster: Dictionary, target: Dictionary, units: Array, walls: Dictionary = {}, frozen: Dictionary = {}) -> Array:
	var tiles: Array = []
	var orig_dist := manhattan(caster["pos"], target["pos"])
	for p in range_tiles(map_rows, caster["pos"], 1, 2):
		if manhattan(p, target["pos"]) <= orig_dist:
			continue
		var t := terrain_at(map_rows, p)
		if t.is_empty() or (not t["passable"] and not (frozen.has(p) and String(t["name"]) == "水域")) or walls.has(p):
			continue
		var occupied := false
		for u in units:
			if int(u["hp"]) > 0 and u["pos"] == p:
				occupied = true
		if not occupied:
			tiles.append(p)
	return tiles

## 陷阱（遊俠4）：相鄰1格空格放置、持續2回合，敵人踩上中傷害＋定身1回合。
## 地形狀態比照泥濘／冰面：traps 由畫面層持有、敵方回合結束 tick_traps。
## traps: Dictionary[Vector2i, {team, turns, atk, mult, root_turns}]，atk 為放置時攻擊總值快照，
## 觸發傷害＝中傷害（atk－防禦總值＋3）×專精倍率，標記者一方陷阱另吃標記加成。
## 專精加強（ITEMS.md）：遊俠裝陷阱工具傷害+50%、定身2回合；強化陷阱工具
## 傷害+100%、定身2回合、持續+1回合（兩件都裝取強化版）；非遊俠不加強。
const TRAP_TURNS := 2

static func trap_damage_mult(caster: Dictionary) -> float:
	if String(caster.get("job", "")) != "遊俠":
		return 1.0
	if "heavy_trap_tool" in caster.get("items", []):
		return 2.0
	return 1.5 if "trap_tool" in caster.get("items", []) else 1.0

static func trap_root_turns(caster: Dictionary) -> int:
	if String(caster.get("job", "")) == "遊俠" and ("trap_tool" in caster.get("items", []) or "heavy_trap_tool" in caster.get("items", [])):
		return 2
	return 1

static func trap_turns(caster: Dictionary) -> int:
	# 強化陷阱工具專精加強持續+1；大地之心再+1（可疊加）
	return TRAP_TURNS + (1 if String(caster.get("job", "")) == "遊俠" and "heavy_trap_tool" in caster.get("items", []) else 0) + earth_heart_bonus(caster)

## 陷阱可放格：相鄰1格可通行空地（冰面可放）；有單位／牆／已有陷阱不可放
static func trap_tiles(map_rows: Array, unit: Dictionary, units: Array = [], walls: Dictionary = {}, frozen: Dictionary = {}, traps: Dictionary = {}) -> Array:
	var tiles: Array = []
	for p in range_tiles(map_rows, unit["pos"], 1, 1):
		var t := terrain_at(map_rows, p)
		if t.is_empty() or (not t["passable"] and not (frozen.has(p) and String(t["name"]) == "水域")) or walls.has(p) or traps.has(p):
			continue
		var occupied := false
		for u in units:
			if int(u["hp"]) > 0 and u["pos"] == p:
				occupied = true
		if not occupied:
			tiles.append(p)
	return tiles

static func trap_damage(map_rows: Array, trap: Dictionary, victim: Dictionary, decay_zones: Dictionary = {}, scorched: Dictionary = {}) -> int:
	var dmg := 0
	if String(trap.get("kind", "skill")) == "tool":
		# 工具陷阱：固定傷害120減防禦總值、最少10，不吃放置者攻擊
		dmg = maxi(10, int(trap.get("damage", TOOL_TRAP_DAMAGE)) - defense_total(map_rows, victim, decay_zones, scorched))
	else:
		var mid := maxi(10, int(trap.get("atk", 0)) - defense_total(map_rows, victim, decay_zones, scorched)) + 30 # 中傷害＝普通+30
		dmg = maxi(10, int(round(float(mid) * float(trap.get("mult", 1.0)))))
	if is_marked(victim) and String(victim.get("marked_by_team", "")) == String(trap.get("team", "")):
		dmg += int(victim.get("marked_amount", 0))
	return reduce_damage(victim, dmg)

## 單位落點踩陷阱結算：只傷放置者敵方（己方踩不觸發不消耗）；觸發後陷阱消耗、
## 技能陷阱受中傷害＋定身、工具陷阱（kind="tool"）受固定傷害＋緩速。
## 就地修改 traps 與 unit，回傳 effects（未觸發回空陣列）。
## 觸發時機（解讀待確認）：一般移動落點與技能位移落點（擊退／跳劈／擒抱／
## 燕返交換／掩護交換／退射／鐵壁推進最終位置）皆觸發；移動路徑經過不觸發。
static func check_trap(map_rows: Array, unit: Dictionary, traps: Dictionary, decay_zones: Dictionary = {}, scorched: Dictionary = {}) -> Array:
	if int(unit.get("hp", 0)) <= 0 or not traps.has(unit["pos"]):
		return []
	var trap: Dictionary = traps[unit["pos"]]
	if String(trap.get("team", "")) == String(unit.get("team", "")):
		return []
	traps.erase(unit["pos"])
	var dmg := trap_damage(map_rows, trap, unit, decay_zones, scorched)
	# 護盾吸收陷阱傷害整次；定身附加效果照常作用（比照掩護原則）
	var effects: Array = []
	if deal_damage(unit, dmg):
		effects.append({"unit": unit, "text": "護盾吸收！", "kind": "status", "absorbed": true})
	else:
		effects.append({"unit": unit, "text": "-%d 陷阱！" % dmg, "kind": "damage"})
		note_hidden_damage(unit, effects) # 踩陷阱受傷打破隱匿（濃霧可再觸發一次）
	if int(unit["hp"]) > 0:
		if String(trap.get("kind", "skill")) == "tool" and int(trap.get("root_turns", 0)) > 0:
			# 強化陷阱工具附加下回合移動歸零（定身）；護盾吸收傷害時定身照常
			apply_root(unit, int(trap["root_turns"]))
			effects.append({"unit": unit, "text": "定身%d回合" % int(trap["root_turns"]), "kind": "status"})
		elif String(trap.get("kind", "skill")) == "tool":
			# 工具陷阱附加緩速（非定身，與遊俠陷阱區分）；護盾吸收傷害時緩速照常
			apply_slow(unit, int(trap.get("slow", TOOL_TRAP_SLOW)), int(trap.get("slow_turns", 1)))
			effects.append({"unit": unit, "text": "緩速移動-%d" % int(trap.get("slow", TOOL_TRAP_SLOW)), "kind": "status"})
		else:
			apply_root(unit, int(trap.get("root_turns", 1)))
			effects.append({"unit": unit, "text": "定身%d回合" % int(trap.get("root_turns", 1)), "kind": "status"})
	effects.append_array(collect_phoenix_effects([unit]))
	return effects

## 回合結算（敵方回合結束時呼叫，同 tick_muddy 節奏）：持續-1、歸零移除。就地修改 traps。
static func tick_traps(traps: Dictionary) -> void:
	for pos in traps.keys():
		traps[pos]["turns"] = int(traps[pos]["turns"]) - 1
		if int(traps[pos]["turns"]) <= 0:
			traps.erase(pos)

## ---- 工具行動（ITEMS.md 工具：裝備後多一個行動選項，不耗 MP、佔一次行動）----
## 已實作基本效果：陷阱工具／路障工具／煙霧工具／繩索／火油瓶／冰凍裝置／
## 濃霧裝置（工具累計 10/10，全部工具基本效果完成）。
## 專精分工【已定】：專精職業且已裝備對應技能者不另開工具行動（只加強原技能，
## 加強已接：陷阱傷害倍率／定身、土牆城牆持續與城牆寬度）；專精者未裝對應
## 技能時比照非專精給基本效果。單位 skills 陣列存實作 id（如 "trap"）。
## 工具行動非技能：封魔不擋、不扣 MP；非傷害行動不解除林間隱匿、不算 struck、
## 不判暴擊（畫面層比照陷阱技能處理）。解讀待使用者確認：路障設計未寫射程／
## 形狀，取相鄰 1 格（弱於土牆 2 格內，符合非專精定位）；工具陷阱固定傷害
## 固定傷害120減防禦總值（最少10），附加緩速移動-2、1 回合（非定身）。
## 煙霧工具設計只寫「範圍內敵人攻擊下降」，解讀為射程1-3點中心、十字內敵人
## 攻擊-2持續2回合（弱於弱化單體-3；隊友十字內不受影響、隱匿者被範圍波及、
## 掩護／護盾不擋、城牆擋中心直線土牆不擋、十字無敵人中心不可選、詛咒符不加
## 持續——工具非技能）。繩索設計只寫「拉近2格」，解讀為射程2-4單體敵人
## 朝施放者拉近最多2格（逐步選縮短距離的可通行空格，擋路／有人／牆停在前一格，
## 至少拉近1格才可選，貼身不可選；不動如山免疫拉近不可選、隱匿不可選、城牆
## 擋直線土牆不擋、掩護／護盾不擋、無傷害不觸發反擊；落點踩陷阱／站入聖光
## 領域照常結算，路徑經過陷阱不觸發）。火油瓶／冰凍裝置設計未寫射程，解讀
## 比照火花／冰錐點格射程1-2、無傷害只改地形（弱於專精技能）：火油瓶點燃
## 一格草地（燃3回合可疊加）／森林（只燒命中格1回合不擴散），可點敵人站的
## 草地／森林格（腳下點燃、無立即傷害，隱匿者格不可選比照火花），隊友格與
## 平地／水域／岩石不可選；冰凍裝置凍結一格水面成可走冰面3回合，或凍結一格
## 地面（平地／草地／森林）3回合、該格移動成本+1（結冰難走、比照泥濘單格，
## 地形適應／獵場抵銷；站在上面的人不緩速、不受傷），可點敵人站的地面格、
## 隊友格／岩石／牆格不可選，已凍結可重點刷新不疊加。兩者城牆擋直線、土牆／
## 路障不擋；與燃燒／泥濘／焦土並存互不消除（比照泥濘與燃燒並存）。法師已裝
## 火系（火花／烈焰十字）／冰系（冰錐／暴風雪）技能不另開行動、只加強原技能，
## 未裝對應系技能給基本效果（只裝火系仍可用冰凍裝置、反之亦然）。強化陷阱
## 工具比照陷阱工具相鄰佈置2回合，踩上固定傷害200減防禦總值
## （最少1）＋下回合移動歸零（定身1回合）；鉤索比照繩索、拉近3格，射程解讀
## 為2-5（設計只寫拉近3格，射程比繩索多1格，待使用者確認），其餘規則同繩索。
const TOOLS := {
	"trap_tool": {"name": "陷阱工具", "desc": "相鄰空格佈置陷阱2回合，敵人踩上固定傷害＋緩速（不耗MP）", "jobs": ["遊俠"], "skills": ["trap"]},
	"smoke_tool": {"name": "煙霧工具", "desc": "射程1-3十字敵人攻擊-20，2回合（不耗MP）", "jobs": ["遊俠"], "skills": ["forest_hide"]},
	"rope": {"name": "繩索", "desc": "射程2-4將一名敵人拉近2格（不耗MP）", "jobs": ["狂戰"], "skills": ["grapple_throw"]},
	"barricade_tool": {"name": "路障工具", "desc": "相鄰空格放置路障2回合，只擋移動不擋射擊（不耗MP）", "jobs": ["元素法師", "重裝"], "skills": ["earth_wall", "city_wall"]},
	"fire_oil": {"name": "火油瓶", "desc": "射程1-2點燃一格草地／森林（無立即傷害、不耗MP）", "jobs": ["元素法師"], "skills": ["fire_spark", "flame_cross"]},
	"freeze_device": {"name": "冰凍裝置", "desc": "射程1-2凍結水面成冰面／凍結地面移動成本+1，3回合（不耗MP）", "jobs": ["元素法師"], "skills": ["ice_cone", "blizzard"]},
	"heal_totem": {"name": "治療圖騰", "desc": "相鄰空格放置圖騰3回合，3×3內友軍每回合回復50（不耗MP）", "jobs": ["治療師"], "skills": ["cross_heal", "holy_field"]},
	"heavy_trap_tool": {"name": "強化陷阱工具", "desc": "相鄰空格佈置強化陷阱2回合，敵人踩上固定傷害＋定身（不耗MP）", "jobs": ["遊俠"], "skills": ["trap"]},
	"grapple_hook": {"name": "鉤索", "desc": "射程2-5將一名敵人拉近3格（不耗MP）", "jobs": ["狂戰"], "skills": ["grapple_throw"]},
	"dense_fog_device": {"name": "濃霧裝置", "desc": "射程0-3十字濃霧2回合，霧內不可被遠程普通攻擊選為目標（不耗MP）", "jobs": ["遊俠"], "skills": ["forest_hide"]},
	# 方案A第二批簡單工具急救包：無對應專精技能、不做專精加強，全職業可用（jobs/skills 空）；投石索／木柵板／閃光粉補滿方案移除
	"first_aid_kit": {"name": "急救包", "desc": "回復相鄰友軍或自己HP（不耗MP）", "jobs": [], "skills": []},
}
const SMOKE_ATK_DOWN := 20 # 弱於弱化單體-30（非專精定位，待平衡）
const SMOKE_TURNS := 2
const ROPE_PULL := 2
const ROPE_MIN_RANGE := 2
const ROPE_MAX_RANGE := 4
const TOOL_TRAP_DAMAGE := 120 # 待平衡
const TOOL_TRAP_TURNS := 2
const TOOL_TRAP_SLOW := 2
const BARRICADE_TURNS := 2
const TOTEM_HEAL := 50 # 每回合回復50（待平衡）
const TOTEM_TURNS := 3 # 設計未寫持續，解讀3回合（待使用者確認）
const HEAVY_TOOL_TRAP_DAMAGE := 200 # 待平衡
const HOOK_PULL := 3
const HOOK_MAX_RANGE := 5 # 設計未寫射程，比繩索多1格（解讀待使用者確認）
const FIRST_AID_HEAL := 40 # 急救包回復40（弱於治療圖騰每回合50，待平衡）

## 特殊職業視同對應職業（工具專精加強）：劍聖=劍士、聖女=治療師/祝福者、大魔導=元素法師
static func job_matches(caster: Dictionary, job: String) -> bool:
	var j := String(caster.get("job", ""))
	if j == job:
		return true
	match j:
		"劍聖":
			return job == "劍士"
		"聖女":
			return job in ["治療師", "祝福者"]
		"大魔導":
			return job == "元素法師"
	return false

static func tool_def(tool_id: String) -> Dictionary:
	return TOOLS.get(tool_id, {})

## 目前可用的工具行動 id 清單（選單／apply_tool／敵AI共用）：已裝備該工具，
## 且非「專精職業＋已裝對應技能」（該情況只加強原技能、不另開行動）。
static func usable_tools(unit: Dictionary) -> Array:
	var out: Array = []
	if int(unit.get("hp", 0)) <= 0:
		return out
	for tool_id in TOOLS.keys():
		if tool_id not in unit.get("items", []):
			continue
		var def: Dictionary = TOOLS[tool_id]
		var job_ok := false
		for jb in def["jobs"]:
			if job_matches(unit, jb):
				job_ok = true
		if job_ok:
			var has_skill := false
			for sid in def["skills"]:
				if sid in unit.get("skills", []):
					has_skill = true
			if has_skill:
				continue
		out.append(tool_id)
	return out

## 能否使用工具行動：封魔不擋（封魔只擋技能）、不耗 MP
static func can_use_tool(unit: Dictionary, tool_id: String) -> bool:
	return tool_id in usable_tools(unit)

## 路障可放格：相鄰 1 格可通行空地；水域（含冰面，比照土牆現行規則）／岩石／
## 已有牆／有單位的格不可放。路障只擋移動、不擋直線射擊、無掩護（kind 區分）。
static func barricade_tiles(map_rows: Array, unit: Dictionary, units: Array = [], walls: Dictionary = {}) -> Array:
	var tiles: Array = []
	for p in range_tiles(map_rows, unit["pos"], 1, 1):
		var t := terrain_at(map_rows, p)
		if t.is_empty() or not t["passable"] or walls.has(p):
			continue
		var occupied := false
		for u in units:
			if int(u["hp"]) > 0 and u["pos"] == p:
				occupied = true
		if not occupied:
			tiles.append(p)
	return tiles

## 治療圖騰可放格：相鄰空格（比照路障地形規則，水域含冰面／岩石／牆／
## 有單位格不可放）；圖騰是實體，佔格擋移動與位移落點、不擋直線射擊、無掩護
## （存 walls kind="totem"，tick_walls 遞減）。設計只寫「放置圖騰，範圍內
## 友軍每回合回復50」，放置射程／範圍形狀／持續為解讀（相鄰放置、3×3、3回合，
## 待使用者確認）。治療師已裝範圍治療／聖光領域不另開行動（只加強原技能），
## 未裝給基本效果。
static func totem_tiles(map_rows: Array, unit: Dictionary, units: Array = [], walls: Dictionary = {}) -> Array:
	return barricade_tiles(map_rows, unit, units, walls)

## 圖騰回復範圍：圖騰為中心3×3（含斜角，邊緣裁切）
static func totem_area_tiles(map_rows: Array, center: Vector2i) -> Array:
	var tiles: Array = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var p := center + Vector2i(dx, dy)
			if not terrain_at(map_rows, p).is_empty():
				tiles.append(p)
	return tiles

## 圖騰回復結算：該隊所有圖騰3×3內存活友軍回復 TOTEM_HEAL（血怒減半照常、
## 不超過上限；多座圖騰重疊每人只回復一次，不疊加）。放置當下與該隊回合
## 開始各結算一次（畫面層呼叫），不因站入／進出觸發，防刷回復。
static func totem_heal_team(units: Array, walls: Dictionary, team: String) -> Array:
	var centers: Array = []
	for pos in walls.keys():
		if String(walls[pos].get("kind", "")) == "totem" and String(walls[pos].get("team", "")) == team:
			centers.append(pos)
	var effects: Array = []
	if centers.is_empty():
		return effects
	for u in units:
		if int(u["hp"]) <= 0 or u["team"] != team:
			continue
		var in_range := false
		for c in centers:
			if absi(u["pos"].x - c.x) <= 1 and absi(u["pos"].y - c.y) <= 1:
				in_range = true
		if not in_range:
			continue
		var amount := mini(heal_received(u, TOTEM_HEAL), int(u["max_hp"]) - int(u["hp"]))
		if amount > 0:
			u["hp"] = int(u["hp"]) + amount
			effects.append({"unit": u, "text": "+%d 圖騰" % amount, "kind": "heal"})
	return effects

## 煙霧十字內敵人（只降敵人攻擊，隊友十字內不受影響；隱匿者仍被範圍波及，
## 比照毒霧／牽制射擊）
static func smoke_units(map_rows: Array, caster: Dictionary, units: Array, center: Vector2i) -> Array:
	var cross := blast_cross_tiles(map_rows, center)
	var result: Array = []
	for u in units:
		if int(u["hp"]) > 0 and u["team"] != caster["team"] and u["pos"] in cross:
			result.append(u)
	return result

## 煙霧可選中心：射程1-3、中心可通行非牆格（冰面可）、直線不被城牆阻擋
## （土牆／路障不擋），十字內須有敵人才可選（比照毒霧）；鷹眼不適用（非單體）。
static func smoke_center_tiles(map_rows: Array, unit: Dictionary, units: Array = [], walls: Dictionary = {}, frozen: Dictionary = {}) -> Array:
	var tiles: Array = []
	for p in range_tiles(map_rows, unit["pos"], 1, 3):
		var t := terrain_at(map_rows, p)
		if t.is_empty() or (not t["passable"] and not (frozen.has(p) and String(t["name"]) == "水域")) or walls.has(p):
			continue
		if line_blocked_by_wall(unit["pos"], p, walls):
			continue
		if not smoke_units(map_rows, unit, units, p).is_empty():
			tiles.append(p)
	return tiles

## 繩索拉近落點：自目標位置逐步朝施放者移動最多 ROPE_PULL 格，每步選能縮短
## 曼哈頓距離的可通行空格（冰面可、牆／岩石／未凍水域／存活單位格不可，
## 含施放者格）；兩軸皆可走時先走差距較大的軸。被擋住停在前一格（可只拉1格），
## 貼身（距離1）不再拉。回傳 {pos, pulled}。
static func rope_pull_result(map_rows: Array, caster: Dictionary, target: Dictionary, units: Array, walls: Dictionary = {}, frozen: Dictionary = {}, pull_max: int = ROPE_PULL) -> Dictionary:
	if is_immovable(target):
		return {"pos": target["pos"], "pulled": 0, "immune": true}
	var cur: Vector2i = target["pos"]
	var pulled := 0
	while pulled < pull_max and manhattan(cur, caster["pos"]) > 1:
		var delta: Vector2i = caster["pos"] - cur
		var dirs: Array = []
		if delta.x != 0:
			dirs.append(Vector2i(signi(delta.x), 0))
		if delta.y != 0:
			dirs.append(Vector2i(0, signi(delta.y)))
		if dirs.size() == 2 and absi(delta.y) > absi(delta.x):
			dirs.reverse()
		var moved := false
		for d in dirs:
			var nxt: Vector2i = cur + d
			var t := terrain_at(map_rows, nxt)
			if t.is_empty() or (not t["passable"] and not (frozen.has(nxt) and String(t["name"]) == "水域")) or walls.has(nxt):
				continue
			var occupied := false
			for u in units:
				if int(u["hp"]) > 0 and u != target and u["pos"] == nxt:
					occupied = true
			if occupied:
				continue
			cur = nxt
			pulled += 1
			moved = true
			break
		if not moved:
			break
	return {"pos": cur, "pulled": pulled}

## 繩索可選目標：射程2-4敵人、不動如山免疫不可選、隱匿不可選（單體比照弱化）、
## 城牆擋直線（土牆／路障不擋）、至少能拉近1格（落點全被擋不可選）。
static func rope_targets(map_rows: Array, unit: Dictionary, units: Array, walls: Dictionary = {}, frozen: Dictionary = {}, pull_max: int = ROPE_PULL, max_range: int = ROPE_MAX_RANGE) -> Array:
	var result: Array = []
	for u in units:
		if int(u["hp"]) <= 0 or u["team"] == unit["team"] or is_immovable(u):
			continue
		var d := manhattan(unit["pos"], u["pos"])
		if d < ROPE_MIN_RANGE or d > max_range:
			continue
		if not can_be_targeted_by(map_rows, unit, u):
			continue
		if line_blocked_by_wall(unit["pos"], u["pos"], walls):
			continue
		if int(rope_pull_result(map_rows, unit, u, units, walls, frozen, pull_max)["pulled"]) >= 1:
			result.append(u)
	return result

## 火油瓶可選格：射程1-2草地／森林格（空地或敵人站的格，點燃腳下地形、
## 無立即傷害；隱匿生效中敵人格不可選比照火花、遠望鏡除外），隊友格／
## 平地／水域／岩石／牆格不可選，城牆擋直線、土牆／路障不擋。
static func fire_oil_tiles(map_rows: Array, unit: Dictionary, units: Array = [], walls: Dictionary = {}) -> Array:
	var tiles: Array = []
	for p in range_tiles(map_rows, unit["pos"], 1, 2):
		var t := terrain_at(map_rows, p)
		if t.is_empty() or String(t["name"]) not in ["草地", "森林"] or walls.has(p) or line_blocked_by_wall(unit["pos"], p, walls):
			continue
		var occupant: Dictionary = {}
		for u in units:
			if int(u["hp"]) > 0 and u["pos"] == p:
				occupant = u
				break
		if occupant.is_empty():
			tiles.append(p)
		elif occupant["team"] != unit["team"] and can_be_targeted_by(map_rows, unit, occupant):
			tiles.append(p)
	return tiles

## 冰凍裝置可選格：射程1-2水面（凍成可走冰面）或地面（平地／草地／森林，
## 凍結後移動成本+1）格，空地或敵人站的格（隱匿生效中不可選比照冰錐），
## 隊友格／岩石／牆格不可選，城牆擋直線、土牆／路障不擋；已凍結可重點刷新。
static func freeze_device_tiles(map_rows: Array, unit: Dictionary, units: Array = [], walls: Dictionary = {}) -> Array:
	var tiles: Array = []
	for p in range_tiles(map_rows, unit["pos"], 1, 2):
		var t := terrain_at(map_rows, p)
		if t.is_empty() or walls.has(p) or line_blocked_by_wall(unit["pos"], p, walls):
			continue
		if String(t["name"]) != "水域" and not t["passable"]:
			continue # 岩石不可凍
		var occupant: Dictionary = {}
		for u in units:
			if int(u["hp"]) > 0 and u["pos"] == p:
				occupant = u
				break
		if occupant.is_empty():
			tiles.append(p)
		elif occupant["team"] != unit["team"] and can_be_targeted_by(map_rows, unit, occupant):
			tiles.append(p)
	return tiles

## 急救包目標：相鄰友軍或自己、未滿血才可選（滿血不浪費行動）
static func first_aid_targets(unit: Dictionary, units: Array) -> Array:
	var result: Array = []
	for u in units:
		if int(u["hp"]) <= 0 or u["team"] != unit["team"]:
			continue
		if manhattan(unit["pos"], u["pos"]) > 1:
			continue
		if int(u["hp"]) >= int(u.get("max_hp", u["hp"])):
			continue
		result.append(u)
	return result

## 工具單體目標（畫面紅框用）：繩索／鉤索打敵人、急救包補友軍，其餘回空陣列
static func tool_targets(map_rows: Array, unit: Dictionary, tool_id: String, units: Array, walls: Dictionary = {}, frozen: Dictionary = {}) -> Array:
	if tool_id == "rope":
		return rope_targets(map_rows, unit, units, walls, frozen)
	if tool_id == "grapple_hook":
		return rope_targets(map_rows, unit, units, walls, frozen, HOOK_PULL, HOOK_MAX_RANGE)
	if tool_id == "first_aid_kit":
		return first_aid_targets(unit, units)
	return []

## 工具選格範圍（紅格顯示與合法性共用）：陷阱工具比照陷阱技能可放格
## （相鄰可通行含冰面、無單位／牆／已有陷阱）；路障工具比照土牆地形規則；
## 煙霧工具為可選中心格；繩索為可選目標敵人的所在格。
static func tool_tiles(map_rows: Array, unit: Dictionary, tool_id: String, units: Array = [], walls: Dictionary = {}, frozen: Dictionary = {}, traps: Dictionary = {}) -> Array:
	match tool_id:
		"trap_tool", "heavy_trap_tool":
			return trap_tiles(map_rows, unit, units, walls, frozen, traps)
		"smoke_tool":
			return smoke_center_tiles(map_rows, unit, units, walls, frozen)
		"rope", "grapple_hook", "first_aid_kit":
			var tiles: Array = []
			for u in tool_targets(map_rows, unit, tool_id, units, walls, frozen):
				tiles.append(u["pos"])
			return tiles
		"barricade_tool":
			return barricade_tiles(map_rows, unit, units, walls)
		"fire_oil":
			return fire_oil_tiles(map_rows, unit, units, walls)
		"freeze_device":
			return freeze_device_tiles(map_rows, unit, units, walls)
		"heal_totem":
			return totem_tiles(map_rows, unit, units, walls)
		"dense_fog_device":
			return dense_fog_center_tiles(map_rows, unit, units, walls, frozen)
	return []

## 使用工具行動：不扣 MP、封魔不擋；不合法不生效回訊息（比照 apply_skill 形狀，
## 回傳 traps／walls／burning／frozen 供畫面層接回）。就地修改 traps／walls，
## burning／frozen 回傳新字典（比照 ignite／freeze_tiles 不改原字典）。
static func apply_tool(map_rows: Array, caster: Dictionary, units: Array, tool_id: String, target_pos: Vector2i = Vector2i(-999, -999), walls: Dictionary = {}, frozen: Dictionary = {}, traps: Dictionary = {}, decay_zones: Dictionary = {}, scorched: Dictionary = {}, holy_zones: Dictionary = {}, burning: Dictionary = {}, fog_zones: Dictionary = {}) -> Dictionary:
	var def := tool_def(tool_id)
	if def.is_empty():
		return {"effects": [], "message": "未實作的工具", "crit": false, "traps": traps, "walls": walls, "burning": burning, "frozen": frozen, "fog_zones": fog_zones}
	if not can_use_tool(caster, tool_id):
		return {"effects": [], "message": "%s未裝備%s，或專精已裝對應技能（只加強原技能）" % [caster["name"], def["name"]], "crit": false, "traps": traps, "walls": walls, "burning": burning, "frozen": frozen, "fog_zones": fog_zones}
	if target_pos.x <= -900 or target_pos not in tool_tiles(map_rows, caster, tool_id, units, walls, frozen, traps):
		var need := "需選相鄰空格放置"
		if tool_id == "smoke_tool":
			need = "需選射程1-3十字內有敵人的中心格"
		elif tool_id == "rope":
			need = "需選射程2-4可拉近的敵人"
		elif tool_id == "grapple_hook":
			need = "需選射程2-5可拉近的敵人"
		elif tool_id == "fire_oil":
			need = "需選射程1-2草地／森林格點燃"
		elif tool_id == "freeze_device":
			need = "需選射程1-2水面／地面格凍結"
		elif tool_id == "heal_totem":
			need = "需選相鄰空格放置圖騰"
		elif tool_id == "dense_fog_device":
			need = "需選射程0-3十字內有我方的中心格"
		elif tool_id == "first_aid_kit":
			need = "需選相鄰未滿血友軍或自己"
		return {"effects": [], "message": "%s%s" % [def["name"], need], "crit": false, "traps": traps, "walls": walls, "burning": burning, "frozen": frozen, "fog_zones": fog_zones}
	var effects: Array = []
	match tool_id:
		"trap_tool":
			traps[target_pos] = {"team": caster["team"], "turns": TOOL_TRAP_TURNS + earth_heart_bonus(caster), "kind": "tool", "damage": TOOL_TRAP_DAMAGE, "slow": TOOL_TRAP_SLOW, "slow_turns": 1}
			effects.append({"unit": caster, "text": "陷阱工具！", "kind": "status"})
		"heavy_trap_tool":
			traps[target_pos] = {"team": caster["team"], "turns": TOOL_TRAP_TURNS + earth_heart_bonus(caster), "kind": "tool", "heavy": true, "damage": HEAVY_TOOL_TRAP_DAMAGE, "root_turns": 1}
			effects.append({"unit": caster, "text": "強化陷阱！", "kind": "status"})
		"smoke_tool":
			# 十字敵人攻擊下降（掩護／護盾不擋無傷害減益，比照弱化；不疊加取較強）
			effects.append({"unit": caster, "text": "煙霧！", "kind": "status"})
			for u in smoke_units(map_rows, caster, units, target_pos):
				apply_atk_down(u, SMOKE_ATK_DOWN, SMOKE_TURNS)
				effects.append({"unit": u, "text": "攻擊-%d" % SMOKE_ATK_DOWN, "kind": "status"})
		"rope", "grapple_hook":
			var target: Dictionary = {}
			for u in tool_targets(map_rows, caster, tool_id, units, walls, frozen):
				if u["pos"] == target_pos:
					target = u
			var pull := rope_pull_result(map_rows, caster, target, units, walls, frozen, HOOK_PULL if tool_id == "grapple_hook" else ROPE_PULL)
			target["pos"] = pull["pos"]
			effects.append({"unit": target, "text": "拉近%d格！" % int(pull["pulled"]), "kind": "status"})
			# 位移落點踩陷阱／站入聖光領域照常結算（比照技能位移；路徑經過不觸發）
			effects.append_array(check_trap(map_rows, target, traps, decay_zones, scorched))
			if int(target["hp"]) > 0 and not holy_zones.is_empty():
				effects.append_array(holy_field_heal(target, holy_zones))
		"barricade_tool":
			walls[target_pos] = {"team": caster["team"], "turns": BARRICADE_TURNS + earth_heart_bonus(caster), "kind": "barricade"}
			effects.append({"unit": caster, "text": "路障！", "kind": "status"})
		"fire_oil":
			# 只點燃地形、無立即傷害（弱於火花）；草地可疊加、森林只燒命中格不擴散
			burning = ignite(map_rows, [target_pos], burning, false, earth_heart_bonus(caster)) # 火油瓶；大地之心+1
			effects.append({"unit": caster, "text": "點燃！", "kind": "status"})
		"freeze_device":
			# 水面凍成可走冰面、地面凍結移動成本+1，皆3回合刷新不疊加
			frozen = freeze_tiles(map_rows, [target_pos], frozen, earth_heart_bonus(caster), true) # 冰凍裝置；大地之心+1
			effects.append({"unit": caster, "text": "凍結！", "kind": "status"})
		"heal_totem":
			walls[target_pos] = {"team": caster["team"], "turns": TOTEM_TURNS + earth_heart_bonus(caster), "kind": "totem", "heal": TOTEM_HEAL}
			effects.append({"unit": caster, "text": "治療圖騰！", "kind": "status"})
			# 放置當下先回復一次（之後該隊回合開始再結算，共3次）
			effects.append_array(totem_heal_team(units, walls, String(caster["team"])))
		"dense_fog_device":
			apply_dense_fog(map_rows, caster, target_pos, fog_zones)
			effects.append({"unit": caster, "text": "濃霧！", "kind": "status"})
		"first_aid_kit":
			var aid_target: Dictionary = {}
			for u in tool_targets(map_rows, caster, tool_id, units, walls, frozen):
				if u["pos"] == target_pos:
					aid_target = u
			var aid_amount := mini(heal_received(aid_target, FIRST_AID_HEAL), int(aid_target.get("max_hp", aid_target["hp"])) - int(aid_target["hp"]))
			aid_target["hp"] = int(aid_target["hp"]) + aid_amount
			effects.append({"unit": aid_target, "text": "+%d 急救" % aid_amount, "kind": "heal"})
	effects.append_array(collect_phoenix_effects(units)) # 鳳凰羽毛倒地站起飄字（繩索落點陷阱等）
	return {"effects": effects, "message": "%s 使用%s" % [caster["name"], def["name"]], "crit": false, "traps": traps, "walls": walls, "burning": burning, "frozen": frozen, "fog_zones": fog_zones, "tool": tool_id}

## 敵方 AI 工具決策（保守條件，比照敵AI陷阱／土牆）：陷阱／強化陷阱工具打不到人、
## 敵人接近中（3-6格）朝敵方向相鄰格放，已有己方陷阱不重複放；路障工具
## 自己 HP<=40%、最近近戰敵人在 2-4 格時朝敵方向相鄰格放（對遠攻敵人不用，
## 路障擋不住射擊）；煙霧工具十字有效對象（未被攻-2以上覆蓋）≥2、且打不到人
## 或自己 HP<=40% 時選覆蓋最多中心；繩索打不到人時把遠攻／治療敵人拉到距離
## <=2（或拉上己方陷阱），供隊友集火／打亂站位（鉤索同理、優先於繩索）；火油瓶打不到人時點燃敵人
## 腳下草地（優先）／森林；治療圖騰受惠隊友>=2或殘血隊友在範圍內且無己方圖騰時放；冰凍裝置打不到人、近戰敵人接近中（3-6格）時凍結
## 朝敵方向未凍結的空地面格拖慢進攻（不凍水面開路、避免幫敵人開路）。回傳 {tool, target_pos}，
## 不用回 {}。敵方目前不帶工具，實戰不觸發；畫面層接在技能決策之後、
## 移動攻擊之前。
static func enemy_tool_decide(map_rows: Array, unit: Dictionary, units: Array, walls: Dictionary = {}, frozen: Dictionary = {}, traps: Dictionary = {}, fog_zones: Dictionary = {}) -> Dictionary:
	if is_confused(unit):
		return {} # 混亂：只朝最近單位移動＋普通攻擊，不用工具
	var tools := usable_tools(unit)
	if tools.is_empty():
		return {}
	var nearest_foe: Dictionary = {}
	var nfd := 9999
	var can_hit_any := false
	for e in units:
		if e["team"] != unit["team"] and int(e["hp"]) > 0:
			var d := manhattan(unit["pos"], e["pos"])
			if d < nfd:
				nfd = d
				nearest_foe = e
			if d >= int(unit["min_range"]) and d <= int(unit["max_range"]) and not line_blocked_by_wall(unit["pos"], e["pos"], walls) and can_be_targeted_by(map_rows, unit, e) and can_be_normal_attacked_by(unit, e, fog_zones):
				can_hit_any = true
	if nearest_foe.is_empty():
		return {}
	for trap_tool_id in ["heavy_trap_tool", "trap_tool"]:
		if trap_tool_id not in tools:
			continue
		var has_own_trap := false
		for tp in traps.keys():
			if String(traps[tp].get("team", "")) == String(unit["team"]):
				has_own_trap = true
		if not has_own_trap and not can_hit_any and nfd >= 3 and nfd <= 6:
			var best_pos := Vector2i(-999, -999)
			var best_dist := 9999
			for cell in tool_tiles(map_rows, unit, trap_tool_id, units, walls, frozen, traps):
				var cd := manhattan(cell, nearest_foe["pos"])
				if cd < best_dist:
					best_dist = cd
					best_pos = cell
			if best_pos.x > -900 and best_dist < nfd:
				return {"tool": trap_tool_id, "target": unit, "target_pos": best_pos}
	if "barricade_tool" in tools and int(unit["hp"]) * 5 <= int(unit.get("max_hp", unit["hp"])) * 2:
		if nfd >= 2 and nfd <= 4 and int(nearest_foe["max_range"]) <= 1:
			var delta: Vector2i = nearest_foe["pos"] - unit["pos"]
			var dir := Vector2i(signi(delta.x), 0) if absi(delta.x) >= absi(delta.y) else Vector2i(0, signi(delta.y))
			var cell: Vector2i = unit["pos"] + dir
			if cell in tool_tiles(map_rows, unit, "barricade_tool", units, walls, frozen, traps):
				return {"tool": "barricade_tool", "target": unit, "target_pos": cell}
	if "smoke_tool" in tools and (not can_hit_any or int(unit["hp"]) * 5 <= int(unit.get("max_hp", unit["hp"])) * 2):
		var best_center := Vector2i(-999, -999)
		var best_count := 1 # 至少覆蓋2名有效對象才放
		for center in tool_tiles(map_rows, unit, "smoke_tool", units, walls, frozen, traps):
			var count := 0
			for u in smoke_units(map_rows, unit, units, center):
				if atk_down_amount(u) < SMOKE_ATK_DOWN or int(u.get("atk_down_turns", 0)) <= 1:
					count += 1
			if count > best_count:
				best_count = count
				best_center = center
		if best_center.x > -900:
			return {"tool": "smoke_tool", "target": unit, "target_pos": best_center}
	for pull_tool_id in ["grapple_hook", "rope"]:
		if pull_tool_id not in tools or can_hit_any:
			continue
		var pull_max := HOOK_PULL if pull_tool_id == "grapple_hook" else ROPE_PULL
		var pull_range := HOOK_MAX_RANGE if pull_tool_id == "grapple_hook" else ROPE_MAX_RANGE
		for u in rope_targets(map_rows, unit, units, walls, frozen, pull_max, pull_range):
			if int(u["max_range"]) < 2 and not bool(u.get("healer", false)):
				continue
			var pull := rope_pull_result(map_rows, unit, u, units, walls, frozen, pull_max)
			var landing: Vector2i = pull["pos"]
			var onto_trap: bool = traps.has(landing) and String(traps[landing].get("team", "")) == String(unit["team"])
			if manhattan(landing, unit["pos"]) <= 2 or onto_trap:
				return {"tool": pull_tool_id, "target": u, "target_pos": u["pos"]}
	if "fire_oil" in tools and not can_hit_any:
		var best_oil := Vector2i(-999, -999)
		var best_oil_score := -1
		for cell in tool_tiles(map_rows, unit, "fire_oil", units, walls, frozen, traps):
			for u in units:
				if int(u["hp"]) > 0 and u["team"] != unit["team"] and u["pos"] == cell:
					var score := 2 if String(terrain_at(map_rows, cell)["name"]) == "草地" else 1
					if score > best_oil_score:
						best_oil_score = score
						best_oil = cell
		if best_oil.x > -900:
			return {"tool": "fire_oil", "target": unit, "target_pos": best_oil}
	if "freeze_device" in tools and not can_hit_any and nfd >= 3 and nfd <= 6 and int(nearest_foe["max_range"]) <= 1:
		var best_frz := Vector2i(-999, -999)
		var best_frz_dist := 9999
		for cell in tool_tiles(map_rows, unit, "freeze_device", units, walls, frozen, traps):
			if frozen.has(cell) or String(terrain_at(map_rows, cell)["name"]) == "水域":
				continue
			var occupied := false
			for u in units:
				if int(u["hp"]) > 0 and u["pos"] == cell:
					occupied = true
			if occupied:
				continue
			var cd := manhattan(cell, nearest_foe["pos"])
			if cd < nfd and cd < best_frz_dist:
				best_frz_dist = cd
				best_frz = cell
		if best_frz.x > -900:
			return {"tool": "freeze_device", "target": unit, "target_pos": best_frz}
	if "heal_totem" in tools:
		var has_own_totem := false
		for wp in walls.keys():
			if String(walls[wp].get("kind", "")) == "totem" and String(walls[wp].get("team", "")) == String(unit["team"]):
				has_own_totem = true
		if not has_own_totem:
			var best_totem := Vector2i(-999, -999)
			var best_totem_score := 0
			for cell in tool_tiles(map_rows, unit, "heal_totem", units, walls, frozen, traps):
				var injured := 0
				var potential := 0
				var critical := false
				for u in units:
					if int(u["hp"]) > 0 and u["team"] == unit["team"] and absi(u["pos"].x - cell.x) <= 1 and absi(u["pos"].y - cell.y) <= 1 and int(u["hp"]) < int(u["max_hp"]):
						injured += 1
						potential += mini(TOTEM_HEAL, int(u["max_hp"]) - int(u["hp"]))
						if int(u["hp"]) * 5 <= int(u["max_hp"]) * 2:
							critical = true
				# 受惠>=2且回復總量>=8，或有殘血（<=40%）隊友在範圍內才放
				if (injured >= 2 and potential >= 8) or critical:
					if potential > best_totem_score:
						best_totem_score = potential
						best_totem = cell
			if best_totem.x > -900:
				return {"tool": "heal_totem", "target": unit, "target_pos": best_totem}
	if "dense_fog_device" in tools:
		# 濃霧：有遠程敵人（射程>=2、無遠望鏡）接近時，罩住未在霧內的隊友；
		# 霧不分敵我，十字罩到敵人扣分。淨受惠>=2，或自己殘血且罩得到自己。
		var ranged_foe_near := false
		for e in units:
			if e["team"] != unit["team"] and int(e["hp"]) > 0 and int(e["max_range"]) >= 2 and "far_sight_lens" not in e.get("items", []) and manhattan(unit["pos"], e["pos"]) <= 6:
				ranged_foe_near = true
		if ranged_foe_near:
			var best_fog := Vector2i(-999, -999)
			var best_fog_score := 1 # 淨受惠至少2才放（殘血罩自己例外見下）
			var critical := int(unit["hp"]) * 5 <= int(unit.get("max_hp", unit["hp"])) * 2
			for center in tool_tiles(map_rows, unit, "dense_fog_device", units, walls, frozen, traps):
				var cross := blast_cross_tiles(map_rows, center)
				var score := 0
				var covers_self := false
				for u in units:
					if int(u["hp"]) <= 0 or u["pos"] not in cross:
						continue
					if u["team"] == unit["team"]:
						if not in_dense_fog(u, fog_zones):
							score += 1
						if u == unit:
							covers_self = true
					else:
						score -= 1 # 敵人站進霧裡同樣受保護，避開
				if critical and covers_self and score >= 1 and score > best_fog_score - 1:
					best_fog_score = score + 1
					best_fog = center
				elif score > best_fog_score:
					best_fog_score = score
					best_fog = center
			if best_fog.x > -900:
				return {"tool": "dense_fog_device", "target": unit, "target_pos": best_fog}
	# 方案A第二批簡單工具急救包（保守條件比照既有工具）：相鄰殘血隊友（含自己）<=40%才補
	if "first_aid_kit" in tools:
		for u in first_aid_targets(unit, units):
			if int(u["hp"]) * 5 <= int(u.get("max_hp", u["hp"])) * 2:
				return {"tool": "first_aid_kit", "target": u, "target_pos": u["pos"]}
	return {}

## 蘇生（治療師6）：相鄰倒地隊友以低 HP 復活、本回合不可行動（acted=true，
## 畫面層敵方迴圈亦跳過 acted 者，敵方蘇生同理）。低 HP 幅度＝上限25%
## （最少1，待平衡）。復活清除全部負面與護盾／守勢／掩護／隱匿（倒地前的
## 一次性防護不帶回來），增益（鼓舞等）與血怒／不動如山保留；MP 不變。
## 倒地格被存活單位佔著或有牆時不可選（見 skill_targets）；復活在敵方陷阱格
## 上照常踩陷阱（apply_skill 落點檢查）、在聖光領域內照常觸發回復。
static func revive_hp(unit: Dictionary) -> int:
	return maxi(1, int(unit.get("max_hp", 1)) / 4)

## 聖光領域（治療師7）：自身3×3區域持續2回合，區域內我方中回復＋解除
## 全部負面狀態。觸發時機（解讀待使用者確認）：施放當下、站入（移動／位移
## 落點）、該隊回合開始站在區域內；每名單位每回合最多觸發一次
## （holy_healed 標記、tick_statuses 回合末重置，防還原移動／反覆進出刷回復）。
## holy_zones: Dictionary[Vector2i, {team: {turns, heal}}] 由畫面層持有，
## 兩隊領域可重疊同格、互不覆蓋；heal 為施放時治療量快照。
## 治療圖騰專精加強（ITEMS.md）：治療師裝備持續+1回合；非治療師不加強。
const HOLY_TURNS := 2

static func heal_totem_enhanced(caster: Dictionary) -> bool:
	return job_matches(caster, "治療師") and "heal_totem" in caster.get("items", [])

static func holy_turns(caster: Dictionary) -> int:
	# 治療圖騰專精加強持續+1；大地之心再+1（可疊加）
	return HOLY_TURNS + (1 if heal_totem_enhanced(caster) else 0) + earth_heart_bonus(caster)

## 自身3×3格（中心＝施放者，邊緣裁切；含不可通行格，領域不挑地形）
static func holy_field_tiles(map_rows: Array, caster: Dictionary) -> Array:
	var tiles: Array = []
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var p: Vector2i = caster["pos"] + Vector2i(dx, dy)
			if not terrain_at(map_rows, p).is_empty():
				tiles.append(p)
	return tiles

## 3×3內存活我方（含施放者）
static func holy_field_units(map_rows: Array, caster: Dictionary, units: Array) -> Array:
	var tiles := holy_field_tiles(map_rows, caster)
	var result: Array = []
	for u in units:
		if int(u["hp"]) > 0 and u["team"] == caster["team"] and u["pos"] in tiles:
			result.append(u)
	return result

static func holy_zone_at(holy_zones: Dictionary, pos: Vector2i, team: String) -> Dictionary:
	var cell: Dictionary = holy_zones.get(pos, {})
	return cell.get(team, {})

## 單位站在自己隊伍的聖光領域觸發：中回復（血怒減半照常）＋解除全部負面。
## 滿血且無負面不觸發（不消耗本回合額度）；已觸發過本回合不重複。
static func holy_field_heal(unit: Dictionary, holy_zones: Dictionary) -> Array:
	if int(unit.get("hp", 0)) <= 0 or bool(unit.get("holy_healed", false)):
		return []
	var zone := holy_zone_at(holy_zones, unit["pos"], String(unit["team"]))
	if zone.is_empty():
		return []
	var amount := mini(heal_received(unit, int(zone.get("heal", 0))), int(unit["max_hp"]) - int(unit["hp"]))
	var cleansed := cleanse_negative(unit, 99)
	if amount <= 0 and cleansed.is_empty():
		return []
	unit["holy_healed"] = true
	unit["hp"] = int(unit["hp"]) + amount
	var effects: Array = []
	if amount > 0:
		effects.append({"unit": unit, "text": "+%d 聖光" % amount, "kind": "heal"})
	if not cleansed.is_empty():
		effects.append({"unit": unit, "text": "聖光 解除%s" % "、".join(cleansed), "kind": "status"})
	return effects

## 回合結算（敵方回合結束時呼叫，同 tick_walls 節奏）：持續-1、歸零移除。就地修改。
static func tick_holy_zones(holy_zones: Dictionary) -> void:
	for pos in holy_zones.keys():
		var cell: Dictionary = holy_zones[pos]
		for team in cell.keys():
			cell[team]["turns"] = int(cell[team]["turns"]) - 1
			if int(cell[team]["turns"]) <= 0:
				cell.erase(team)
		if cell.is_empty():
			holy_zones.erase(pos)

static func apply_skill(map_rows: Array, caster: Dictionary, target: Dictionary, units: Array, skill_id: String, rng: RandomNumberGenerator = null, crit_override: int = -1, target_pos: Vector2i = Vector2i(-999, -999), walls: Dictionary = {}, burning: Dictionary = {}, muddy: Dictionary = {}, frozen: Dictionary = {}, traps: Dictionary = {}, holy_zones: Dictionary = {}, decay_zones: Dictionary = {}, scorched: Dictionary = {}) -> Dictionary:
	if is_silenced(caster):
		return {"effects": [], "message": "封魔中，不可使用技能（普通攻擊可用）", "crit": false}
	if not can_afford(caster, skill_id):
		return {"effects": [], "message": "MP 不足", "crit": false}
	# 施放前驗證（不合法不扣 MP）：掩護需相鄰隊友；鐵壁推進需直線1-2格方向
	var push_dir := Vector2i.ZERO
	if skill_id == "thrust":
		var tdest: Vector2i = target_pos if target_pos.x > -900 else (target["pos"] if not target.is_empty() else Vector2i(-999, -999))
		if tdest.x <= -900 or thrust_units(map_rows, caster, units, tdest, walls).is_empty():
			return {"effects": [], "message": "突刺需選直線2格內有敵人的方向", "crit": false}
	elif skill_id == "cross_heal":
		if target_pos.x <= -900 or target_pos not in cross_heal_center_tiles(map_rows, caster, units):
			return {"effects": [], "message": "範圍治療需選射程0-2、十字內有受傷友軍的中心格", "crit": false}
	if is_self_buff(skill_id):
		if target.is_empty() or target != caster:
			return {"effects": [], "message": "%s為自身技能，需點自己施放" % skill_def(skill_id)["name"], "crit": false}
		if self_buff_used(caster):
			return {"effects": [], "message": "本回合已用過", "crit": false}
		if bool(caster.get("revived_this_turn", false)):
			return {"effects": [], "message": "蘇生復活者本回合不可行動", "crit": false}
		if int(caster.get("hp", 0)) <= 0:
			return {"effects": [], "message": "倒地不可施放", "crit": false}
	elif skill_id == "shield_bash":
		if target.is_empty() or target.get("team", "") == caster["team"] or manhattan(caster["pos"], target["pos"]) < 1 or manhattan(caster["pos"], target["pos"]) > (2 if aim_pending(caster) else 1):
			return {"effects": [], "message": "盾擊需選相鄰敵人（瞄準射程+1）", "crit": false}
	if skill_id == "cover":
		if target.is_empty() or target == caster or target.get("team", "") != caster["team"] or manhattan(caster["pos"], target["pos"]) != 1:
			return {"effects": [], "message": "掩護需選相鄰隊友", "crit": false}
	elif skill_id == "iron_push":
		var dest: Vector2i = target_pos if target_pos.x > -900 else (target["pos"] if not target.is_empty() else caster["pos"])
		var delta: Vector2i = dest - caster["pos"]
		if (delta.x == 0) == (delta.y == 0) or absi(delta.x) + absi(delta.y) > 2:
			return {"effects": [], "message": "鐵壁推進需選直線1-2格方向", "crit": false}
		push_dir = Vector2i(signi(delta.x), signi(delta.y))
	elif skill_id == "city_wall":
		if target_pos.x <= -900 or not wall_placement_valid(map_rows, caster, target_pos, units, walls):
			return {"effects": [], "message": "城牆需選相鄰格，且牆身3格皆為可通行空地", "crit": false}
	elif skill_id == "leap_strike":
		if target_pos.x <= -900 or target_pos not in skill_tiles(map_rows, caster, skill_id, units, walls, frozen):
			return {"effects": [], "message": "跳劈需選2格內可通行空地", "crit": false}
	elif skill_id == "reckless_strike":
		if target.is_empty() or target.get("team", "") == caster["team"] or manhattan(caster["pos"], target["pos"]) < 1 or manhattan(caster["pos"], target["pos"]) > (2 if aim_pending(caster) else 1):
			return {"effects": [], "message": "捨身擊需選相鄰敵人（瞄準射程+1）", "crit": false}
	elif skill_id == "whirlwind":
		if skill_targets(map_rows, caster, units, skill_id, walls).is_empty():
			return {"effects": [], "message": "旋風斬周圍沒有單位", "crit": false}
	elif skill_id == "asura_field":
		if skill_targets(map_rows, caster, units, skill_id, walls).is_empty():
			return {"effects": [], "message": "修羅場十字2格內沒有單位", "crit": false}
	elif skill_id in ["armor_break", "swallow_return", "musou_blade"]:
		if target.is_empty() or target.get("team", "") == caster["team"] or manhattan(caster["pos"], target["pos"]) < 1 or manhattan(caster["pos"], target["pos"]) > (2 if aim_pending(caster) else 1):
			return {"effects": [], "message": "%s需選相鄰敵人（瞄準射程+1）" % skill_def(skill_id)["name"], "crit": false}
	elif skill_id == "fire_spark":
		# 點格施放：格上有敵人（傷害＋點燃該格）或空草地／森林格（只點燃）
		if target_pos.x <= -900 or target_pos not in fire_spark_tiles(map_rows, caster, units, walls):
			return {"effects": [], "message": "火花需選射程1-2的敵人或草地／森林格", "crit": false}
	elif skill_id == "ice_cone":
		# 點格施放：格上有敵人（傷害＋緩速）或空水面格（只凍結成冰面）
		if target_pos.x <= -900 or target_pos not in ice_cone_tiles(map_rows, caster, units, walls):
			return {"effects": [], "message": "冰錐需選射程1-2的敵人或水面格", "crit": false}
	elif skill_id == "earth_wall":
		if target_pos.x <= -900 or target_pos not in earth_wall_tiles(map_rows, caster, units, walls):
			return {"effects": [], "message": "土牆需選2格內可通行空地", "crit": false}
	elif skill_id in ["gale_combo", "double_arrow"]:
		# 兩段選擇：第一目標 target、第二目標以 target_pos 指定（可同目標、可換目標，皆須在射程內）
		var valid_targets := skill_targets(map_rows, caster, units, skill_id, walls)
		if target.is_empty() or target not in valid_targets:
			return {"effects": [], "message": "%s需選射程內敵人" % skill_def(skill_id)["name"], "crit": false}
		if second_target_at(units, caster, target_pos) not in valid_targets:
			return {"effects": [], "message": "%s第二擊需選射程內敵人（可同目標）" % skill_def(skill_id)["name"], "crit": false}
	elif skill_id == "sword_wave":
		if target_pos.x <= -900 or sword_wave_units(map_rows, caster, units, target_pos, walls).is_empty():
			return {"effects": [], "message": "劍氣需選直線4格內有單位的方向", "crit": false}
	elif skill_id == "pierce_arrow":
		if target_pos.x <= -900 or pierce_arrow_units(map_rows, caster, units, target_pos, walls).is_empty():
			return {"effects": [], "message": "貫穿箭需選直線5格內有單位的方向", "crit": false}
	elif skill_id == "blast_arrow":
		# 命中格可為空格（只為點燃草地也可施放）；十字內無敵人且無可燃地形時仍可放（玩家自選）
		if target_pos.x <= -900 or target_pos not in blast_center_tiles(map_rows, caster, walls, frozen):
			return {"effects": [], "message": "爆裂箭需選射程2-3的命中格", "crit": false}
	elif skill_id == "flame_cross":
		# 中心可為空格（只為點燃／擴散草地也可施放）；十字內無敵人仍可放（玩家自選）
		if target_pos.x <= -900 or target_pos not in flame_center_tiles(map_rows, caster, walls, frozen):
			return {"effects": [], "message": "烈焰十字需選射程1-3的中心格", "crit": false}
	elif skill_id == "blizzard":
		if not blizzard_castable(map_rows, caster, units, walls):
			return {"effects": [], "message": "暴風雪環形2-4內沒有敵人或水面", "crit": false}
	elif skill_id == "rain_arrow":
		# 中心可為空格（只為鋪泥濘也可施放）；區域內無單位仍可放（玩家自選）
		if target_pos.x <= -900 or target_pos not in rain_center_tiles(map_rows, caster):
			return {"effects": [], "message": "天雨箭需選射程4內的區域中心", "crit": false}
	elif skill_id == "mark":
		if target.is_empty() or target not in skill_targets(map_rows, caster, units, skill_id, walls, frozen, traps):
			return {"effects": [], "message": "標記需選射程2-4敵人", "crit": false}
	elif skill_id == "retreat_shot":
		# 兩段選擇：先選射程2-3敵人、再選退的落點（2格內空地且更遠離目標）
		if target.is_empty() or target not in skill_targets(map_rows, caster, units, skill_id, walls, frozen, traps):
			return {"effects": [], "message": "退射需選射程2-3敵人", "crit": false}
		if target_pos.x <= -900 or target_pos not in retreat_landing_tiles(map_rows, caster, target, units, walls, frozen):
			return {"effects": [], "message": "退射需選2格內更遠離目標的空地為落點", "crit": false}
	elif skill_id == "trap":
		if target_pos.x <= -900 or target_pos not in trap_tiles(map_rows, caster, units, walls, frozen, traps):
			return {"effects": [], "message": "陷阱需選相鄰空格放置", "crit": false}
	elif skill_id == "forest_hide":
		if not target.is_empty() and target != caster:
			return {"effects": [], "message": "林間隱匿為自身技能", "crit": false}
	elif skill_id == "suppression_shot":
		# 中心可為空格或單位格，十字波及敵人；十字內無敵人的中心不可選
		if target_pos.x <= -900 or target_pos not in suppression_center_tiles(map_rows, caster, units, walls, frozen):
			return {"effects": [], "message": "牽制射擊需選射程2-4、十字內有敵人的中心格", "crit": false}
	elif skill_id == "purify":
		if target.is_empty() or target not in skill_targets(map_rows, caster, units, skill_id, walls, frozen, traps):
			return {"effects": [], "message": "淨化需選射程0-2、有負面狀態的隊友（含自己）", "crit": false}
	elif skill_id == "sanctuary":
		if target.is_empty() or target not in skill_targets(map_rows, caster, units, skill_id, walls, frozen, traps):
			return {"effects": [], "message": "庇護需選射程0-2、尚無護盾的隊友（含自己）", "crit": false}
	elif skill_id in ["inspire", "swift_blessing", "aegis_blessing"]:
		if target.is_empty() or target not in skill_targets(map_rows, caster, units, skill_id, walls, frozen, traps):
			return {"effects": [], "message": "%s需選射程0-2隊友（含自己）" % skill_def(skill_id)["name"], "crit": false}
	elif skill_id == "chain_blessing":
		if target_pos.x <= -900 or target_pos not in chain_blessing_center_tiles(map_rows, caster, units):
			return {"effects": [], "message": "連鎖祝福需選射程0-3、十字內有我方的中心格", "crit": false}
	elif skill_id == "mana_song":
		if not song_castable(caster, units):
			return {"effects": [], "message": "回魔之歌周圍2格內沒有缺MP的隊友", "crit": false}
	elif skill_id == "re_action":
		if target.is_empty() or target not in skill_targets(map_rows, caster, units, skill_id, walls, frozen, traps):
			return {"effects": [], "message": "再行動需選射程0-2、本回合已行動的隊友（同回合不可連續對同一人）", "crit": false}
	elif skill_id in ["weaken", "slow_curse", "silence", "confusion", "lightning_chain"]:
		if target.is_empty() or target not in skill_targets(map_rows, caster, units, skill_id, walls, frozen, traps):
			return {"effects": [], "message": "%s需選射程1-3敵人" % skill_def(skill_id)["name"], "crit": false}
	elif skill_id == "fate_reversal":
		if target.is_empty() or target not in skill_targets(map_rows, caster, units, skill_id, walls, frozen, traps):
			return {"effects": [], "message": "命運逆轉需選射程1-4、有增益或護盾的敵人", "crit": false}
	elif skill_id == "decay_field":
		if target_pos.x <= -900 or target_pos not in decay_center_tiles(map_rows, caster, walls, frozen):
			return {"effects": [], "message": "衰弱領域需選射程3內的區域中心", "crit": false}
	elif skill_id == "poison_fog":
		if target_pos.x <= -900 or target_pos not in poison_fog_center_tiles(map_rows, caster, units, walls, frozen):
			return {"effects": [], "message": "毒霧需選射程1-3、十字內有敵人的中心格", "crit": false}
	elif skill_id == "revive":
		if target.is_empty() or target not in skill_targets(map_rows, caster, units, skill_id, walls, frozen, traps):
			return {"effects": [], "message": "蘇生需選相鄰倒地隊友（倒地格被佔或有牆不可復活）", "crit": false}
	elif skill_id == "holy_field":
		if not target.is_empty() and target != caster:
			return {"effects": [], "message": "聖光領域為自身技能", "crit": false}
	elif skill_id == "meteor":
		# 中心可為空格（只為鋪焦土也可施放，比照天雨箭純鋪泥濘，玩家自選）
		if target_pos.x <= -900 or target_pos not in meteor_center_tiles(map_rows, caster):
			return {"effects": [], "message": "隕石需選射程4內的區域中心", "crit": false}
	elif skill_id in ["hunting_ground", "hero_epic"]:
		if not target.is_empty() and target != caster:
			return {"effects": [], "message": "%s為全場技能，點自身施放" % skill_def(skill_id)["name"], "crit": false}
		if skill_id == "hunting_ground" and hunting_ground_foes(caster, units).is_empty():
			return {"effects": [], "message": "獵場沒有可標記的敵人", "crit": false}
	# 林間隱匿：單體技能不可選隱匿生效中的敵人（遠望鏡除外）；範圍技能波及不在此擋。
	# skill_targets 已過濾，此處擋直接呼叫 apply_skill 繞過選目標的路徑。
	if skill_id in ["shield_bash", "pin_arrow", "lob", "reckless_strike", "armor_break", "swallow_return", "gale_combo", "double_arrow", "musou_blade", "grapple_throw", "weaken", "slow_curse", "silence", "fate_reversal", "confusion", "lightning_chain"] and not target.is_empty() and target.get("team", "") != caster["team"] and not can_be_targeted_by(map_rows, caster, target):
		return {"effects": [], "message": "目標隱匿中，不可選為目標（遠望鏡可看穿）", "crit": false}
	if skill_id in ["gale_combo", "double_arrow"]:
		var second_guard := second_target_at(units, caster, target_pos)
		if not second_guard.is_empty() and not can_be_targeted_by(map_rows, caster, second_guard):
			return {"effects": [], "message": "目標隱匿中，不可選為目標（遠望鏡可看穿）", "crit": false}
	if skill_id == "grapple_throw":
		if target.is_empty() or target.get("team", "") == caster["team"] or manhattan(caster["pos"], target["pos"]) != 1:
			return {"effects": [], "message": "擒抱投擲需選相鄰敵人", "crit": false}
		if is_immovable(target):
			return {"effects": [], "message": "目標不動如山，免疫投擲", "crit": false}
		if target_pos.x <= -900 or target_pos not in grapple_landing_tiles(map_rows, caster, units, walls, frozen):
			return {"effects": [], "message": "擒抱投擲需選%d格內可通行空地為落點" % grapple_range(caster), "crit": false}
	caster["mp"] = int(caster["mp"]) - int(skill_def(skill_id)["mp"])
	if is_damage_skill(skill_id):
		caster["aim_pending"] = false # 瞄準：第一次攻擊消耗（非單體不吃射程加成但仍消耗，解讀待確認）
	# 聖光領域站入判定：記施放前位置與倒地狀態，結算後位移落入／復活者觸發
	var pos_before: Array = [] # 與 units 平行（單位字典含 covered_by 循環參照、不可當 key）
	var downed_before: Array = []
	for u in units:
		pos_before.append(u["pos"])
		downed_before.append(int(u["hp"]) <= 0)
	var effects: Array = []
	var nm: String = skill_def(skill_id)["name"]
	var is_crit := false
	var react := false # 無想劍擊殺觸發再行動（畫面層據此不結束該單位回合）
	var react_target: Dictionary = {} # 再行動目標（畫面層據此讓目標再行動一次）
	if skill_id in ["thrust", "shield_bash", "pin_arrow", "lob", "iron_push", "reckless_strike", "leap_strike", "whirlwind", "grapple_throw", "asura_field", "armor_break", "swallow_return", "gale_combo", "sword_wave", "double_arrow", "blast_arrow", "pierce_arrow", "rain_arrow", "musou_blade", "fire_spark", "ice_cone", "flame_cross", "blizzard", "retreat_shot", "suppression_shot", "meteor", "lightning_chain"]:
		is_crit = crit_override == 1 if crit_override >= 0 else roll_crit(rng, caster)
	if skill_id in ["thrust", "shield_bash", "pin_arrow", "lob", "iron_push", "reckless_strike", "leap_strike", "whirlwind", "grapple_throw", "asura_field", "armor_break", "swallow_return", "gale_combo", "sword_wave", "double_arrow", "blast_arrow", "pierce_arrow", "rain_arrow", "musou_blade", "fire_spark", "ice_cone", "flame_cross", "blizzard", "retreat_shot", "suppression_shot", "meteor", "lightning_chain"]:
		break_hidden_on_attack(caster, effects) # 傷害技能解除自己的隱匿（治療／標記／陷阱等非傷害行動不解除）
	match skill_id:
		"roar", "sidestep", "aim", "sprint":
			caster["self_buff_used"] = true
			match skill_id:
				"roar":
					caster["roar_active"] = true
					effects.append({"unit": caster, "text": "怒吼！攻+40防-30", "kind": "status"})
				"sprint":
					caster["sprint_active"] = true
					effects.append({"unit": caster, "text": "疾走！移動+2", "kind": "status"})
				"aim":
					caster["aim_pending"] = true
					effects.append({"unit": caster, "text": "瞄準！射程+1", "kind": "status"})
				"sidestep":
					caster["sidestep_pending"] = true
					effects.append({"unit": caster, "text": "側步待發", "kind": "status"})
		"thrust":
			var tdest2: Vector2i = target_pos if target_pos.x > -900 else target["pos"]
			for u in thrust_units(map_rows, caster, units, tdest2, walls):
				var dmg := skill_damage(map_rows, caster, u, skill_id, walls, decay_zones, scorched)
				if is_crit:
					dmg = crit_damage(dmg)
				_skill_hit(effects, caster, u, dmg, is_crit)
		"shield_bash":
			var dmg := skill_damage(map_rows, caster, target, skill_id, walls, decay_zones, scorched)
			var kb := knockback_result(map_rows, caster["pos"], target, units, walls, frozen)
			if kb["blocked"] and not bool(kb.get("immune", false)):
				dmg += 30
			if is_crit:
				dmg = crit_damage(dmg)
			var suffix := " 免疫擊退" if bool(kb.get("immune", false)) else (" 撞牆" if kb["blocked"] else " 擊退")
			_skill_hit(effects, caster, target, dmg, is_crit, suffix)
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
			for u in skill_targets(map_rows, caster, units, skill_id, walls):
				u["immovable_turns"] = maxi(int(u.get("immovable_turns", 0)), 2)
				effects.append({"unit": u, "text": "不動如山！", "kind": "status"})
		"iron_push":
			var hit_done: Array = []
			for step in range(2):
				var nxt: Vector2i = caster["pos"] + push_dir
				var terr := terrain_at(map_rows, nxt)
				if terr.is_empty() or (not terr["passable"] and not (frozen.has(nxt) and String(terr["name"]) == "水域")) or walls.has(nxt):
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
					var dmg := skill_damage(map_rows, caster, blocker, skill_id, walls, decay_zones, scorched)
					var kb := knockback_result(map_rows, caster["pos"], blocker, units, walls, frozen)
					if kb["blocked"] and not bool(kb.get("immune", false)):
						dmg += 30
					if is_crit:
						dmg = crit_damage(dmg)
					var suffix := " 免疫擊退" if bool(kb.get("immune", false)) else (" 撞牆" if kb["blocked"] else " 擊退")
					_skill_hit(effects, caster, blocker, dmg, is_crit, suffix)
					if int(blocker["hp"]) <= 0:
						caster["pos"] = nxt
						continue
					if kb["blocked"]:
						break
					blocker["pos"] = kb["pos"]
					caster["pos"] = nxt
				else:
					var kb2 := knockback_result(map_rows, caster["pos"], blocker, units, walls, frozen)
					if kb2["blocked"]:
						break
					blocker["pos"] = kb2["pos"]
					caster["pos"] = nxt
		"city_wall":
			for c in wall_cells(caster, target_pos):
				walls[c] = {"team": caster["team"], "turns": wall_turns(caster), "kind": "city"}
			effects.append({"unit": caster, "text": "城牆！", "kind": "status"})
		"earth_wall":
			# 1格土牆：只擋移動（移動/擊退/推進撞牆比照），不擋直線射擊、無掩護；
			# 路障工具專精加強持續+1（wall_turns）。牆格上的泥濘照常遞減、牆消失後泥濘仍在。
			walls[target_pos] = {"team": caster["team"], "turns": wall_turns(caster), "kind": "earth"}
			effects.append({"unit": caster, "text": "土牆！", "kind": "status"})
		"reckless_strike":
			var dmg := skill_damage(map_rows, caster, target, skill_id, walls, decay_zones, scorched)
			if is_crit:
				dmg = crit_damage(dmg)
			_skill_hit(effects, caster, target, dmg, is_crit)
			# 自身反傷：固定傷害（不暴擊、不敗旗幟可減輕），可致死；自己的護盾可吸收
			var recoil := reduce_damage(caster, RECKLESS_RECOIL)
			if deal_damage(caster, recoil):
				effects.append({"unit": caster, "text": "護盾吸收！", "kind": "status", "absorbed": true})
			else:
				effects.append({"unit": caster, "text": "-%d 反傷" % recoil, "kind": "counter"})
		"leap_strike":
			caster["pos"] = target_pos
			effects.append({"unit": caster, "text": "跳劈！", "kind": "status"})
			for u in units:
				if int(u["hp"]) > 0 and u["team"] != caster["team"] and manhattan(caster["pos"], u["pos"]) == 1:
					var dmg := skill_damage(map_rows, caster, u, skill_id, walls, decay_zones, scorched)
					if is_crit:
						dmg = crit_damage(dmg)
					_skill_hit(effects, caster, u, dmg, is_crit)
		"whirlwind":
			effects.append({"unit": caster, "text": "旋風斬！", "kind": "status"})
			for u in skill_targets(map_rows, caster, units, skill_id, walls):
				var dmg := skill_damage(map_rows, caster, u, skill_id, walls, decay_zones, scorched)
				if is_crit:
					dmg = crit_damage(dmg)
				_skill_hit(effects, caster, u, dmg, is_crit)
		"blood_rage":
			caster["blood_rage_turns"] = maxi(int(caster.get("blood_rage_turns", 0)), 3)
			effects.append({"unit": caster, "text": "血怒！", "kind": "status"})
		"grapple_throw":
			target["pos"] = target_pos
			effects.append({"unit": caster, "text": "擒抱投擲！", "kind": "status"})
			# 落點的被投擲者與相鄰所有單位（不分敵我，含施放者）受中傷害
			var victims: Array = [target]
			for u in units:
				if u != target and int(u["hp"]) > 0 and manhattan(target_pos, u["pos"]) == 1:
					victims.append(u)
			for u in victims:
				var dmg := skill_damage(map_rows, caster, u, skill_id, walls, decay_zones, scorched)
				if is_crit:
					dmg = crit_damage(dmg)
				_skill_hit(effects, caster, u, dmg, is_crit)
		"asura_field":
			effects.append({"unit": caster, "text": "修羅場！", "kind": "status"})
			for u in skill_targets(map_rows, caster, units, skill_id, walls):
				var dmg := skill_damage(map_rows, caster, u, skill_id, walls, decay_zones, scorched)
				if is_crit:
					dmg = crit_damage(dmg)
				_skill_hit(effects, caster, u, dmg, is_crit)
			# 結算順序：先傷害、再自己HP降至1、最後反擊（反擊可打死只剩1HP的施放者，不特例保護）。
			# 「降至1」是狀態結果、非傷害：直接設為1，不套不敗旗幟減輕；已是1不變。
			# 若掩護攔截使施放者已倒地（替十字內隊友承受），不以此復活。
			if int(caster["hp"]) > 0:
				caster["hp"] = mini(int(caster["hp"]), 1)
				effects.append({"unit": caster, "text": "HP降至1", "kind": "status"})
		"armor_break":
			var dmg := skill_damage(map_rows, caster, target, skill_id, walls, decay_zones, scorched)
			if is_crit:
				dmg = crit_damage(dmg)
			_skill_hit(effects, caster, target, dmg, is_crit)
			# 掩護攔截時傷害由掩護者承受，破甲附加效果仍作用於原目標（比照掩護原則）
			if int(target["hp"]) > 0:
				apply_def_down(target)
				effects.append({"unit": target, "text": "破甲 防禦-%d" % ARMOR_BREAK_DEF_DOWN, "kind": "status"})
		"swallow_return":
			var dmg := skill_damage(map_rows, caster, target, skill_id, walls, decay_zones, scorched)
			if is_crit:
				dmg = crit_damage(dmg)
			_skill_hit(effects, caster, target, dmg, is_crit)
			# 掩護攔截時傷害由掩護者承受，交換仍與原目標交換（附加效果在原目標）。
			# 目標被打死不交換（避免免費位移）；不動如山免疫強制位移、只吃傷害不交換。
			# 交換在反擊結算前（交換後仍相鄰，反擊距離不變）。
			if int(target["hp"]) > 0 and int(caster["hp"]) > 0:
				if is_immovable(target):
					effects.append({"unit": target, "text": "免疫交換", "kind": "status"})
				else:
					var tmp_pos: Vector2i = caster["pos"]
					caster["pos"] = target["pos"]
					target["pos"] = tmp_pos
					effects.append({"unit": caster, "text": "燕返 交換！", "kind": "status"})
		"gale_combo", "double_arrow":
			# 連續兩擊、各低傷害；第二擊可換目標也可同目標。第一擊打死第二目標
			# （同目標、或第二目標替第一目標掩護而倒地）時第二擊落空、不改打別人。
			# 掩護逐擊消耗：第一擊被掩護攔截後，第二擊打回原目標。
			effects.append({"unit": caster, "text": "%s！" % nm, "kind": "status"})
			var second := second_target_at(units, caster, target_pos)
			var dmg1 := skill_damage(map_rows, caster, target, skill_id, walls, decay_zones, scorched)
			if is_crit:
				dmg1 = crit_damage(dmg1)
			_skill_hit(effects, caster, target, dmg1, is_crit)
			if not second.is_empty() and int(second["hp"]) > 0:
				var dmg2 := skill_damage(map_rows, caster, second, skill_id, walls, decay_zones, scorched)
				if is_crit:
					dmg2 = crit_damage(dmg2)
				_skill_hit(effects, caster, second, dmg2, is_crit, " 二擊" if skill_id == "gale_combo" else " 二箭")
		"sword_wave", "pierce_arrow":
			# 直線穿透所有單位（不分敵我，劍氣4格／貫穿箭5格），依距離由近到遠結算、傷害遞減；
			# 線上單位替前一位掩護而倒地時，其本身那一擊落空。
			effects.append({"unit": caster, "text": "%s！" % nm, "kind": "status"})
			var line_units := sword_wave_units(map_rows, caster, units, target_pos, walls) if skill_id == "sword_wave" else pierce_arrow_units(map_rows, caster, units, target_pos, walls)
			for u in line_units:
				if int(u["hp"]) <= 0:
					continue
				var dmg := skill_damage(map_rows, caster, u, skill_id, walls, decay_zones, scorched)
				if is_crit:
					dmg = crit_damage(dmg)
				_skill_hit(effects, caster, u, dmg, is_crit)
		"blast_arrow":
			# 命中格十字範圍：敵人受低傷害（SKILLS.md 未標不分敵我，比照字面只傷敵人；
			# 隊友站在十字內不受爆傷，但腳下草地照樣點燃）。十字內草地點燃3回合可疊加；
			# 森林只燒被命中格1回合（十字臂的森林不燒），故 ignite 只餵草地格＋命中格。
			effects.append({"unit": caster, "text": "爆裂箭！", "kind": "status"})
			var cross := blast_cross_tiles(map_rows, target_pos)
			for u in units:
				if int(u["hp"]) > 0 and u["team"] != caster["team"] and u["pos"] in cross:
					var dmg := skill_damage(map_rows, caster, u, skill_id, walls, decay_zones, scorched)
					if is_crit:
						dmg = crit_damage(dmg)
					_skill_hit(effects, caster, u, dmg, is_crit)
			var ignite_tiles: Array = [target_pos]
			for p in cross:
				var t := terrain_at(map_rows, p)
				if not t.is_empty() and String(t["name"]) == "草地":
					ignite_tiles.append(p)
			var before := burning.size()
			burning = ignite(map_rows, ignite_tiles, burning, false, earth_heart_bonus(caster)) # 爆裂箭點燃；大地之心+1
			if burning.size() > before:
				effects.append({"unit": caster, "text": "點燃！", "kind": "status"})
		"rain_arrow":
			# 3×3區域內所有單位不分敵我中傷害（設計「所有單位」，同旋風斬／劍氣解讀；
			# 施放者自己站在區域內也受傷，hover 預覽以紅框警示隊友與自己）。
			# 區域地形變泥濘2回合：只上平地／草地非牆格（森林／水域／岩石／城牆格不變泥濘，2026-12-27 已定案），
			# 與燃燒並存（不滅火），重複施放只刷新持續、不疊加移動成本。
			effects.append({"unit": caster, "text": "天雨箭！", "kind": "status"})
			var area := rain_area_tiles(map_rows, target_pos)
			for u in units:
				if int(u["hp"]) > 0 and u["pos"] in area:
					var dmg := skill_damage(map_rows, caster, u, skill_id, walls, decay_zones, scorched)
					if is_crit:
						dmg = crit_damage(dmg)
					_skill_hit(effects, caster, u, dmg, is_crit)
			muddy = apply_mud(map_rows, area, muddy, walls, earth_heart_bonus(caster)) # 天雨箭泥濘；大地之心+1
			effects.append({"unit": caster, "text": "泥濘！", "kind": "status"})
		"musou_blade":
			var dmg := skill_damage(map_rows, caster, target, skill_id, walls, decay_zones, scorched)
			if is_crit:
				dmg = crit_damage(dmg)
			_skill_hit(effects, caster, target, dmg, is_crit)
			# 擊殺「目標」才觸發：掩護攔截打死掩護者、目標存活不觸發（附加效果在原目標原則）。
			# 每場一次指觸發（回滿MP＋再行動）一次：未擊殺的施放不消耗觸發，
			# 觸發後再擊殺不再回MP／再行動（防回滿MP連鎖）。再行動含移動＋一次行動，
			# 由畫面層重置該單位回合（敵方則多一次完整啟動）。
			if int(target["hp"]) <= 0 and int(caster["hp"]) > 0 and not bool(caster.get("musou_used", false)):
				caster["musou_used"] = true
				caster["mp"] = int(caster.get("max_mp", caster["mp"]))
				react = true
				effects.append({"unit": caster, "text": "再行動！", "kind": "status"})
		"fire_spark":
			# 點格施放：格上有敵人受低火傷害（掩護攔截傷害、點燃仍在原目標格），
			# 空草地／森林格只點燃。草地燃3回合可疊加、森林只燒命中格1回合不疊加；
			# 法師裝火油瓶：傷害+30%（skill_damage）、燃燒持續+1回合（草地4／森林2）。
			effects.append({"unit": caster, "text": "火花！", "kind": "status"})
			var victim: Dictionary = {}
			for u in units:
				if int(u["hp"]) > 0 and u["team"] != caster["team"] and u["pos"] == target_pos:
					victim = u
					break
			if not victim.is_empty():
				var dmg := skill_damage(map_rows, caster, victim, skill_id, walls, decay_zones, scorched)
				if is_crit:
					dmg = crit_damage(dmg)
				_skill_hit(effects, caster, victim, dmg, is_crit)
			else:
				is_crit = false # 純點燃地形不判暴擊
			var burn_before := burning.duplicate(true)
			burning = ignite(map_rows, [target_pos], burning, false, (1 if fire_oil_enhanced(caster) else 0) + earth_heart_bonus(caster))
			if burning != burn_before:
				effects.append({"unit": caster, "text": "點燃！", "kind": "status"})
		"ice_cone":
			# 點格施放：格上有敵人受低冰傷害＋緩速（掩護攔截傷害、緩速仍作用原目標，
			# 比照釘足箭；緩速取較強不疊加），空水面格只凍結。敵人站在冰面水格時
			# 同時刷新該格凍結；站在陸地不凍結地面（那是冰凍裝置工具效果）。
			# 法師裝冰凍裝置：傷害+30%（skill_damage）、凍結持續+1回合。
			effects.append({"unit": caster, "text": "冰錐！", "kind": "status"})
			var ice_victim: Dictionary = {}
			for u in units:
				if int(u["hp"]) > 0 and u["team"] != caster["team"] and u["pos"] == target_pos:
					ice_victim = u
					break
			if not ice_victim.is_empty():
				var dmg := skill_damage(map_rows, caster, ice_victim, skill_id, walls, decay_zones, scorched)
				if is_crit:
					dmg = crit_damage(dmg)
				_skill_hit(effects, caster, ice_victim, dmg, is_crit, " 移動-%d" % ICE_SLOW)
				if int(ice_victim["hp"]) > 0:
					apply_slow(ice_victim, ICE_SLOW, 1)
			else:
				is_crit = false # 純凍結水面不判暴擊
			var freeze_before := frozen.duplicate(true)
			frozen = freeze_tiles(map_rows, [target_pos], frozen, (1 if freeze_device_enhanced(caster) else 0) + earth_heart_bonus(caster))
			if frozen != freeze_before:
				effects.append({"unit": caster, "text": "凍結！", "kind": "status"})
		"flame_cross":
			# 十字範圍：敵人受中火傷害（設計未標不分敵我，比照爆裂箭字面只傷敵人；
			# 隊友站十字內不受傷，但腳下草地照樣點燃）。十字內草地／森林點燃，
			# 草地沿相鄰草地擴散（不限十字、不進森林），森林只燒十字內被命中格1回合；
			# 法師裝火油瓶：傷害+30%（skill_damage）、燃燒持續+1回合（草地4／森林2）。
			effects.append({"unit": caster, "text": "烈焰十字！", "kind": "status"})
			var fcross := flame_cross_tiles(map_rows, target_pos)
			var flame_hit := false
			for u in units:
				if int(u["hp"]) > 0 and u["team"] != caster["team"] and u["pos"] in fcross:
					flame_hit = true
					var dmg := skill_damage(map_rows, caster, u, skill_id, walls, decay_zones, scorched)
					if is_crit:
						dmg = crit_damage(dmg)
					_skill_hit(effects, caster, u, dmg, is_crit)
			if not flame_hit:
				is_crit = false # 純點燃地形不判暴擊
			var flame_before := burning.duplicate(true)
			burning = ignite(map_rows, fcross, burning, true, (1 if fire_oil_enhanced(caster) else 0) + earth_heart_bonus(caster))
			if burning != flame_before:
				effects.append({"unit": caster, "text": "點燃擴散！", "kind": "status"})
		"blizzard":
			# 環形2-4：敵人受低冰傷害＋緩速（設計未標不分敵我，比照字面只傷敵人；
			# 掩護攔截傷害、緩速仍作用原目標，取較強不疊加），環內水面大片凍結3回合。
			# 法師裝冰凍裝置：傷害+30%（skill_damage）、凍結持續+1回合。
			effects.append({"unit": caster, "text": "暴風雪！", "kind": "status"})
			var bliz_hit := false
			for u in skill_targets(map_rows, caster, units, skill_id, walls):
				bliz_hit = true
				var dmg := skill_damage(map_rows, caster, u, skill_id, walls, decay_zones, scorched)
				if is_crit:
					dmg = crit_damage(dmg)
				_skill_hit(effects, caster, u, dmg, is_crit, " 移動-%d" % ICE_SLOW)
				if int(u["hp"]) > 0:
					apply_slow(u, ICE_SLOW, 1)
			if not bliz_hit:
				is_crit = false # 純凍結水面不判暴擊
			var bliz_before := frozen.duplicate(true)
			frozen = freeze_tiles(map_rows, range_tiles(map_rows, caster["pos"], 2, 4), frozen, (1 if freeze_device_enhanced(caster) else 0) + earth_heart_bonus(caster))
			if frozen != bliz_before:
				effects.append({"unit": caster, "text": "大片凍結！", "kind": "status"})
		"mark":
			# 無傷害；掩護不攔截標記（非攻擊傷害），標記直接作用於所選目標
			apply_mark(target, String(caster["team"]))
			effects.append({"unit": target, "text": "標記！傷害+%d" % MARK_BONUS, "kind": "status"})
		"retreat_shot":
			# 低傷害後退到所選落點；目標倒地照常退（射完就退）。
			# 結算順序：傷害→退移動（落點陷阱觸發）→反擊（以退後位置判反擊射程，
			# 退得夠遠可避開反擊）；掩護／暴擊比照既有單體技能。
			var dmg := skill_damage(map_rows, caster, target, skill_id, walls, decay_zones, scorched)
			if is_crit:
				dmg = crit_damage(dmg)
			_skill_hit(effects, caster, target, dmg, is_crit)
			if int(caster["hp"]) > 0:
				caster["pos"] = target_pos
				effects.append({"unit": caster, "text": "退射！", "kind": "status"})
		"trap":
			traps[target_pos] = {"team": caster["team"], "turns": trap_turns(caster), "kind": "skill", "atk": attack_total(map_rows, caster), "mult": trap_damage_mult(caster), "root_turns": trap_root_turns(caster)}
			effects.append({"unit": caster, "text": "陷阱設置！", "kind": "status"})
		"forest_hide":
			# 自身狀態：森林格生效不可被選（專精加強不限地形），持續到自己攻擊為止；
			# 非森林施放狀態先潛伏、進森林才生效（解讀待確認）。重複施放刷新再觸發機會。
			apply_hidden(caster)
			effects.append({"unit": caster, "text": "林間隱匿！", "kind": "status"})
		"suppression_shot":
			# 十字範圍：敵人受低傷害＋移動-2（只傷敵人，隊友十字內不受影響；
			# 掩護攔截傷害、緩速仍作用原目標，取較強不疊加）。隱匿者仍被十字波及。
			effects.append({"unit": caster, "text": "牽制射擊！", "kind": "status"})
			var scross := suppression_cross_tiles(map_rows, target_pos)
			for u in units:
				if int(u["hp"]) > 0 and u["team"] != caster["team"] and u["pos"] in scross:
					var dmg := skill_damage(map_rows, caster, u, skill_id, walls, decay_zones, scorched)
					if is_crit:
						dmg = crit_damage(dmg)
					_skill_hit(effects, caster, u, dmg, is_crit, " 移動-%d" % SUPPRESSION_SLOW)
					if int(u["hp"]) > 0:
						apply_slow(u, SUPPRESSION_SLOW, 1)
		"stance":
			caster["stance"] = true
			effects.append({"unit": caster, "text": "守勢！", "kind": "status"})
		"taunt":
			effects.append({"unit": caster, "text": "挑釁！", "kind": "status"})
			for u in skill_targets(map_rows, caster, units, skill_id, walls):
				u["taunted_by"] = caster
				effects.append({"unit": u, "text": "被挑釁", "kind": "status"})
		"pin_arrow":
			var dmg := skill_damage(map_rows, caster, target, skill_id, walls, decay_zones, scorched)
			if is_crit:
				dmg = crit_damage(dmg)
			_skill_hit(effects, caster, target, dmg, is_crit, " 移動-2")
			if int(target["hp"]) > 0:
				apply_slow(target, 2, 1) # 掩護攔截傷害、緩速仍作用原目標
		"lob":
			var dmg := skill_damage(map_rows, caster, target, skill_id, walls, decay_zones, scorched)
			if is_crit:
				dmg = crit_damage(dmg)
			_skill_hit(effects, caster, target, dmg, is_crit)
		"minor_heal", "heal":
			# 血怒減半先結算，溢出量再供治療餘韻轉給相鄰隊友
			var heal_raw := heal_received(target, skill_heal_amount(caster, skill_id))
			var amount := mini(heal_raw, target["max_hp"] - target["hp"])
			target["hp"] += amount
			effects.append({"unit": target, "text": "+%d" % amount, "kind": "heal"})
			var resonance_gain := resonance_mp_gain(target, amount) # 共鳴石：被治療額外回復MP
			if resonance_gain > 0:
				effects.append({"unit": target, "text": "+%d MP 共鳴" % resonance_gain, "kind": "status"})
			effects.append_array(heal_echo_effects(caster, target, units, heal_raw - amount)) # 治療餘韻
			# 淨化符：治療時額外解除一個負面狀態（依淨化順序）
			if purify_talisman_bonus(caster) > 0:
				var cleansed := cleanse_negative(target, 1)
				if not cleansed.is_empty():
					effects.append({"unit": target, "text": "淨化符 解除%s" % cleansed[0], "kind": "status"})
		"cross_heal":
			for u in cross_heal_units(map_rows, caster, units, target_pos):
				var amount := mini(heal_received(u, skill_heal_amount(caster, skill_id)), u["max_hp"] - u["hp"])
				u["hp"] += amount
				effects.append({"unit": u, "text": "+%d" % amount, "kind": "heal"})
				var resonance_gain := resonance_mp_gain(u, amount) # 共鳴石：被治療額外回復MP
				if resonance_gain > 0:
					effects.append({"unit": u, "text": "+%d MP 共鳴" % resonance_gain, "kind": "status"})
				if purify_talisman_bonus(caster) > 0:
					var cleansed := cleanse_negative(u, 1)
					if not cleansed.is_empty():
						effects.append({"unit": u, "text": "淨化符 解除%s" % cleansed[0], "kind": "status"})
		"purify":
			# 解除一個負面狀態（淨化符額外解除一個）；正面狀態不動
			var removed := cleanse_negative(target, 1 + purify_talisman_bonus(caster))
			effects.append({"unit": target, "text": "淨化 解除%s" % "、".join(removed), "kind": "status"})
		"sanctuary":
			apply_shield(target)
			effects.append({"unit": target, "text": "護盾！", "kind": "status"})
		"inspire":
			apply_buff(target, "atk", INSPIRE_ATK, BLESS_TURNS + bless_bonus_turns(caster))
			effects.append({"unit": target, "text": "鼓舞 攻擊+%d" % INSPIRE_ATK, "kind": "status"})
			effects.append_array(bless_spread_effects(caster, target, units, "atk", INSPIRE_ATK, "攻擊")) # 祝福擴散
		"swift_blessing":
			apply_buff(target, "move", SWIFT_MOVE, BLESS_TURNS + bless_bonus_turns(caster))
			effects.append({"unit": target, "text": "疾風 移動+%d" % SWIFT_MOVE, "kind": "status"})
			effects.append_array(bless_spread_effects(caster, target, units, "move", SWIFT_MOVE, "移動")) # 祝福擴散
		"aegis_blessing":
			apply_buff(target, "def", AEGIS_DEF, BLESS_TURNS + bless_bonus_turns(caster))
			effects.append({"unit": target, "text": "鐵壁 防禦+%d" % AEGIS_DEF, "kind": "status"})
			effects.append_array(bless_spread_effects(caster, target, units, "def", AEGIS_DEF, "防禦")) # 祝福擴散
		"chain_blessing":
			for u in chain_blessing_units(map_rows, caster, units, target_pos):
				apply_buff(u, "atk", CHAIN_ATK, BLESS_TURNS + bless_bonus_turns(caster))
				apply_buff(u, "def", CHAIN_DEF, BLESS_TURNS + bless_bonus_turns(caster))
				effects.append({"unit": u, "text": "連鎖 攻+%d防+%d" % [CHAIN_ATK, CHAIN_DEF], "kind": "status"})
		"mana_song":
			# 扣 MP 在前，施放者自己也受益（淨虧，價值在幫隊友）；回復不超過上限
			for u in song_units(caster, units):
				var gained := mini(song_mp_amount(u), int(u.get("max_mp", 0)) - int(u.get("mp", 0)))
				u["mp"] = int(u.get("mp", 0)) + gained
				effects.append({"unit": u, "text": "MP+%d" % gained, "kind": "status"})
		"re_action":
			target["reaction_blessed"] = true # 同回合不可再被再行動（tick_statuses 清除）
			react_target = target
			effects.append({"unit": target, "text": "再行動！", "kind": "status"})
		"weaken":
			# 無傷害；掩護不攔截減益（非攻擊傷害），弱化直接作用於所選目標；護盾不擋
			apply_atk_down(target, WEAKEN_ATK_DOWN, WEAKEN_TURNS + curse_bonus_turns(caster))
			effects.append({"unit": target, "text": "弱化 攻擊-%d" % WEAKEN_ATK_DOWN, "kind": "status"})
			effects.append_array(curse_drain_effects(caster, 1)) # 詛咒汲取
		"slow_curse":
			apply_slow(target, SLOW_CURSE_AMOUNT, SLOW_CURSE_TURNS + curse_bonus_turns(caster))
			effects.append({"unit": target, "text": "緩速咒 移動-%d" % SLOW_CURSE_AMOUNT, "kind": "status"})
			effects.append_array(curse_drain_effects(caster, 1)) # 詛咒汲取
		"poison_fog":
			# 十字範圍只毒敵人（設計未標不分敵我，比照爆裂箭字面；隊友十字內不受影響）；
			# 無立即傷害、不暴擊、不觸發反擊；隱匿者仍被範圍波及，中毒 tick 受傷才打破隱匿
			effects.append({"unit": caster, "text": "毒霧！", "kind": "status"})
			var fog_victims := poison_fog_units(map_rows, caster, units, target_pos)
			for u in fog_victims:
				apply_poison(u, POISON_DAMAGE, POISON_TURNS + curse_bonus_turns(caster))
				effects.append({"unit": u, "text": "中毒！每回合%d傷" % POISON_DAMAGE, "kind": "status"})
			effects.append_array(curse_drain_effects(caster, fog_victims.size())) # 詛咒汲取
		"silence":
			# 無傷害；掩護不攔截封魔（非攻擊傷害），護盾不擋；普通攻擊仍可用
			apply_silence(target, SILENCE_TURNS + curse_bonus_turns(caster))
			effects.append({"unit": target, "text": "封魔！不可用技能", "kind": "status"})
			effects.append_array(curse_drain_effects(caster, 1)) # 詛咒汲取
		"fate_reversal":
			# 無傷害；掩護不攔截、護盾不擋（直接消除）、不觸發反擊
			var reversed := apply_fate_reversal(target, curse_bonus_turns(caster))
			effects.append({"unit": target, "text": "命運逆轉！%s" % "、".join(reversed), "kind": "status"})
			effects.append_array(curse_drain_effects(caster, 1)) # 詛咒汲取
		"decay_field":
			for p in decay_area_tiles(map_rows, target_pos):
				var cell: Dictionary = decay_zones.get(p, {})
				var old: Dictionary = cell.get(caster["team"], {})
				cell[caster["team"]] = {"turns": maxi(int(old.get("turns", 0)), DECAY_TURNS + curse_bonus_turns(caster) + earth_heart_bonus(caster)), "amount": maxi(int(old.get("amount", 0)), DECAY_DEF_DOWN)}
				decay_zones[p] = cell
			effects.append({"unit": caster, "text": "衰弱領域！", "kind": "status"})
			var decay_victims := decay_field_units(map_rows, caster, units, target_pos)
			for u in decay_victims:
				effects.append({"unit": u, "text": "衰弱 防禦-%d" % DECAY_DEF_DOWN, "kind": "status"})
			effects.append_array(curse_drain_effects(caster, decay_victims.size())) # 詛咒汲取（只算施放當下）
		"revive":
			cleanse_negative(target, 99) # 全部負面清除
			target["shield_turns"] = 0
			target["stance"] = false
			clear_hidden(target)
			target["covered_by"] = null
			for u in units:
				if u.get("covered_by", null) == target:
					u["covered_by"] = null # 倒地前的掩護關係不帶回來
			target["hp"] = revive_hp(target)
			target["acted"] = true # 本回合不可行動（敵方迴圈亦跳過 acted）
			target["revived_this_turn"] = true # 本回合也不可用自 buff（該隊下回合開始清除）
			effects.append({"unit": target, "text": "蘇生！HP %d" % int(target["hp"]), "kind": "heal"})
		"meteor":
			# 3×3區域敵人高傷害（只傷敵人，隊友不受傷）；先結算傷害（森林防禦仍在），
			# 再把區域地形變焦土3回合（之後站焦土格地形防禦加成消失，敵我皆受）
			effects.append({"unit": caster, "text": "隕石！", "kind": "status"})
			for u in meteor_units(map_rows, caster, units, target_pos):
				var dmg := skill_damage(map_rows, caster, u, skill_id, walls, decay_zones, scorched)
				if is_crit:
					dmg = crit_damage(dmg)
				_skill_hit(effects, caster, u, dmg, is_crit)
			scorched = apply_scorched(map_rows, meteor_area_tiles(map_rows, target_pos), scorched, walls, earth_heart_bonus(caster)) # 隕石焦土；大地之心+1
			effects.append({"unit": caster, "text": "焦土！防禦加成消失", "kind": "status"})
		"lightning_chain":
			# 主目標中雷傷害；跳躍目標在施放當下決定（主目標倒地仍跳躍，
			# 只跳一次、不再連鎖）。掩護逐擊攔截、護盾逐擊吸收（比照連擊）；
			# 水面／冰面+50% 主／跳躍各自判定。反擊由結算後統一處理（兩名受擊者）。
			var chain_target := lightning_chain_target(caster, target, units)
			var dmg := skill_damage(map_rows, caster, target, skill_id, walls, decay_zones, scorched, frozen)
			if is_crit:
				dmg = crit_damage(dmg)
			_skill_hit(effects, caster, target, dmg, is_crit, " 雷鏈" + (" 導電+50%" if lightning_wet(map_rows, target, frozen) else ""))
			if not chain_target.is_empty():
				var cdmg := skill_damage(map_rows, caster, chain_target, skill_id, walls, decay_zones, scorched, frozen, true)
				if is_crit:
					cdmg = crit_damage(cdmg)
				_skill_hit(effects, caster, chain_target, cdmg, is_crit, " 跳躍" + (" 導電+50%" if lightning_wet(map_rows, chain_target, frozen) else ""))
		"confusion":
			# 無傷害；掩護不攔截、護盾不擋（比照封魔）；下回合受控（詛咒符+1）
			apply_confusion(target, CONFUSION_TURNS + curse_bonus_turns(caster))
			effects.append({"unit": target, "text": "混亂！下回合攻擊最近單位", "kind": "status"})
			effects.append_array(curse_drain_effects(caster, 1)) # 詛咒汲取
		"hunting_ground":
			# 標記所有敵人2回合（掩護／護盾不擋標記，比照標記）；我方全體
			# 移動不受地形成本影響1回合（森林視為1、泥濘+1抵銷）
			effects.append({"unit": caster, "text": "獵場！", "kind": "status"})
			for u in hunting_ground_foes(caster, units):
				apply_mark(u, String(caster["team"]))
				effects.append({"unit": u, "text": "標記！傷害+%d" % MARK_BONUS, "kind": "status"})
			for u in team_units(caster, units):
				u["terrain_free_turns"] = maxi(int(u.get("terrain_free_turns", 0)), 1)
		"hero_epic":
			# 全場我方攻／防／移動提升2回合（祝福符+1）＋解除全部負面；
			# 已有較強增益不蓋弱（apply_buff 取較強刷新），正面狀態不動
			effects.append({"unit": caster, "text": "英雄史詩！", "kind": "status"})
			var epic_turns := BLESS_TURNS + bless_bonus_turns(caster)
			for u in team_units(caster, units):
				apply_buff(u, "atk", EPIC_ATK, epic_turns)
				apply_buff(u, "def", EPIC_DEF, epic_turns)
				apply_buff(u, "move", EPIC_MOVE, epic_turns)
				var cleansed := cleanse_negative(u, 99)
				if u != caster:
					effects.append({"unit": u, "text": "攻+%d防+%d速+%d" % [EPIC_ATK, EPIC_DEF, EPIC_MOVE], "kind": "status"})
				if not cleansed.is_empty():
					effects.append({"unit": u, "text": "解除%s" % "、".join(cleansed), "kind": "status"})
		"holy_field":
			for p in holy_field_tiles(map_rows, caster):
				var cell: Dictionary = holy_zones.get(p, {})
				var old: Dictionary = cell.get(caster["team"], {})
				cell[caster["team"]] = {"turns": maxi(int(old.get("turns", 0)), holy_turns(caster)), "heal": maxi(int(old.get("heal", 0)), skill_heal_amount(caster, "holy_field"))}
				holy_zones[p] = cell
			effects.append({"unit": caster, "text": "聖光領域！", "kind": "status"})
			for u in holy_field_units(map_rows, caster, units):
				effects.append_array(holy_field_heal(u, holy_zones))
	# 位移落點踩陷阱：技能結算後檢查所有存活單位站的格（擊退／跳劈／擒抱／
	# 燕返／掩護交換／退射／鐵壁推進最終位置皆算落點；己方陷阱不觸發）。
	# 放置陷阱當下相鄰格無人，不會誤觸；退射落點陷阱在反擊結算前觸發。
	for u in units:
		if int(u["hp"]) > 0:
			effects.append_array(check_trap(map_rows, u, traps, decay_zones, scorched))
	# 聖光領域站入：位移落點（擊退／跳劈／擒抱／交換／退射等）或剛復活者，
	# 站在自己隊伍領域內觸發回復（每人每回合一次，holy_field_heal 把關；
	# 踩陷阱倒地者 hp<=0 不觸發）。施放者原地施放已在技能結算內觸發、不重複。
	if not holy_zones.is_empty():
		for i in range(units.size()):
			var u: Dictionary = units[i]
			if int(u["hp"]) > 0 and (u["pos"] != pos_before[i] or bool(downed_before[i])):
				effects.append_array(holy_field_heal(u, holy_zones))
	# 傷害型技能結算後：未倒地的受擊者依反擊來源反擊施放者（反擊不觸發反擊）；
	# 荊棘甲近戰反傷同理。治療／狀態技能不觸發。
	if skill_id in ["thrust", "shield_bash", "pin_arrow", "lob", "iron_push", "reckless_strike", "leap_strike", "whirlwind", "grapple_throw", "asura_field", "armor_break", "swallow_return", "gale_combo", "sword_wave", "double_arrow", "blast_arrow", "pierce_arrow", "rain_arrow", "musou_blade", "fire_spark", "ice_cone", "flame_cross", "blizzard", "retreat_shot", "suppression_shot", "meteor", "lightning_chain"]:
		var hit_units: Array = []
		for e in effects:
			# 護盾吸收仍算命中（absorbed），受擊者照常反擊／荊棘
			if (e["kind"] in ["damage", "crit"] or bool(e.get("absorbed", false))) and e["unit"] != caster and e["unit"] not in hit_units:
				hit_units.append(e["unit"])
		for u in hit_units:
			if int(u["hp"]) > 0 and int(caster["hp"]) > 0:
				var cdmg := counter_damage(map_rows, u, caster, walls, decay_zones, scorched)
				if cdmg > 0:
					cdmg += marked_bonus(u, caster)
					var counter_crit := roll_crit(rng, u)
					if counter_crit:
						cdmg = crit_damage(cdmg)
					if deal_damage(caster, cdmg):
						effects.append({"unit": caster, "text": "護盾吸收！", "kind": "status", "absorbed": true})
					else:
						effects.append({"unit": caster, "text": ("暴擊 -%d 反擊" % cdmg) if counter_crit else ("-%d 反擊" % cdmg), "kind": "counter"})
						note_hidden_damage(caster, effects)
				if int(caster["hp"]) > 0 and "thorn_armor" in u.get("items", []) and manhattan(caster["pos"], u["pos"]) <= 1:
					var reflect := reduce_damage(caster, THORN_REFLECT)
					if deal_damage(caster, reflect):
						effects.append({"unit": caster, "text": "護盾吸收！", "kind": "status", "absorbed": true})
					else:
						effects.append({"unit": caster, "text": "-%d 反傷" % reflect, "kind": "counter"})
						note_hidden_damage(caster, effects)
	effects.append_array(collect_phoenix_effects(units)) # 鳳凰羽毛倒地站起飄字
	return {"effects": effects, "message": "%s 使用%s%s%s%s" % [caster["name"], nm, "，暴擊！" if is_crit else "", "，擊殺！MP全回復、可再行動一次" if react else "", "，%s可再行動一次" % react_target["name"] if not react_target.is_empty() else ""], "crit": is_crit, "burning": burning, "muddy": muddy, "frozen": frozen, "traps": traps, "holy_zones": holy_zones, "decay_zones": decay_zones, "scorched": scorched, "react": react, "react_target": react_target, "self_buff": skill_id if is_self_buff(skill_id) else "", "sidestep_ready": sidestep_pending(caster) and is_damage_skill(skill_id)}


## ---- 燃燒地形（草地／森林）----
## 草地可點燃成燃燒格：站上每回合受傷、持續三回合、重複點燃可疊加（層數增加、持續刷新）。
## 森林是活的、不好燒：只燒被命中的那一格、不擴散、只持續一回合、不疊加。
## burning: Dictionary[Vector2i, {turns:int, stacks:int}]，由畫面層持有、每回合 tick_burning 結算。
const BURN_DAMAGE := 30 # 每層每回合傷害（待平衡）
const GRASS_BURN_TURNS := 3
const FOREST_BURN_TURNS := 1

## 點燃 hit_tiles 中的草地／森林格，回傳新的 burning（不改原字典）。
## spread_grass=true（烈焰十字）：燃燒沿相鄰草地擴散；擴散不進森林，森林永遠只燒被命中格。
## bonus_turns（火油瓶專精加強）：燃燒持續+bonus回合（草地3+bonus、森林1+bonus）。
static func ignite(map_rows: Array, hit_tiles: Array, burning: Dictionary, spread_grass: bool = false, bonus_turns: int = 0) -> Dictionary:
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
				cur["turns"] = maxi(int(cur["turns"]), GRASS_BURN_TURNS + bonus_turns)
				result[p] = cur
				if spread_grass:
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						var n: Vector2i = p + d
						var nt := terrain_at(map_rows, n)
						if not nt.is_empty() and String(nt["name"]) == "草地" and not seen.has(n):
							queue.append(n)
			"森林":
				# 活森林不好燒：只燒被命中這一格一回合（火油瓶加強+1），不擴散、不疊加；
				# 已有較長持續（加強版點的）不因普通版重點燃而縮短
				var cur_f: Dictionary = result.get(p, {"turns": 0, "stacks": 0})
				result[p] = {"turns": maxi(int(cur_f["turns"]), FOREST_BURN_TURNS + bonus_turns), "stacks": 1}
	return result

## 回合結算：站在燃燒格的單位受 BURN_DAMAGE×層數，持續-1、歸零熄滅。
## 回傳 {effects:[{unit,text,kind}], burning:結算後字典}
static func tick_burning(units: Array, burning: Dictionary) -> Dictionary:
	var effects: Array = []
	var result := {}
	for p in burning.keys():
		var cell: Dictionary = burning[p]
		for u in units:
			if u["hp"] > 0 and u["pos"] == p:
				var dmg := reduce_damage(u, BURN_DAMAGE * int(cell["stacks"]))
				# 護盾吸收該回合燃燒整次；燃燒地形照常持續、下一回合再燒
				if deal_damage(u, dmg):
					effects.append({"unit": u, "text": "護盾吸收！", "kind": "status", "absorbed": true})
				else:
					effects.append({"unit": u, "text": "-%d 燃燒" % dmg, "kind": "damage"})
					note_hidden_damage(u, effects) # 燃燒受傷打破隱匿（濃霧可再觸發一次）
		if int(cell["turns"]) > 1:
			result[p] = {"turns": int(cell["turns"]) - 1, "stacks": int(cell["stacks"])}
	effects.append_array(collect_phoenix_effects(units))
	return {"effects": effects, "burning": result}

## ---- 泥濘地形（天雨箭）----
## 區域地形變泥濘：移動成本+1（move_range 套用，敵我皆受影響），持續2回合，
## 重複施放只刷新持續、不疊加成本。muddy: Dictionary[Vector2i, {turns:int}]，
## 由畫面層持有（同 burning／walls 模式）、敵方回合結束 tick_muddy 結算。
## 只上平地（.）與草地（G）非牆格（2026-12-27 已定案）：森林／水域／岩石不變泥濘，
## 城牆格有牆不變泥濘（牆下先有泥濘則照常遞減）；與燃燒並存、互不消除。
const MUD_TURNS := 2

## 把 hit_tiles 中的平地／草地非牆格變泥濘，回傳新的 muddy（不改原字典）
static func apply_mud(map_rows: Array, hit_tiles: Array, muddy: Dictionary, walls: Dictionary = {}, bonus_turns: int = 0) -> Dictionary:
	var result := muddy.duplicate(true)
	for p in hit_tiles:
		var terr := terrain_at(map_rows, p)
		if terr.is_empty() or String(terr["name"]) not in ["平地", "草地"] or walls.has(p):
			continue
		var cur: Dictionary = result.get(p, {"turns": 0})
		cur["turns"] = maxi(int(cur["turns"]), MUD_TURNS + bonus_turns) # bonus：大地之心+1
		result[p] = cur
	return result

## 回合結算（敵方回合結束時呼叫，同 tick_walls 節奏）：持續-1、歸零移除。就地修改 muddy。
static func tick_muddy(muddy: Dictionary) -> void:
	for pos in muddy.keys():
		muddy[pos]["turns"] = int(muddy[pos]["turns"]) - 1
		if int(muddy[pos]["turns"]) <= 0:
			muddy.erase(pos)

## ---- 冰面地形（冰錐）----
## 水面凍結成可走冰面：移動成本1（move_range 套用，敵我皆可走）、防禦加成0，
## 持續3回合（SKILLS.md 狀態地形持續三回合；解讀待確認），重複凍結只刷新持續、
## 不疊加。frozen: Dictionary[Vector2i, {turns:int}]，由畫面層持有（同 muddy 模式）、
## 敵方回合結束 tick_frozen 結算。融化時站在上面的人不掉水、不受傷，只是該格
## 恢復不可通行（可走離開；擊退／投擲落點判定以當下冰面為準）。
## 冰面與泥濘：泥濘不上水域格（含冰面），兩者不並存；燃燒只上草地／森林，不影響冰面。
## 凍結地面（冰凍裝置工具）與燃燒／泥濘／焦土並存互不消除（解讀待確認）。
const FROZEN_TURNS := 3

## 把 hit_tiles 中的水域格凍結，回傳新的 frozen（不改原字典）。
## bonus_turns（冰凍裝置專精加強）：凍結持續+bonus回合。
## include_ground=true（冰凍裝置工具基本效果）：可通行地面格一併凍結
## （移動成本+1，見 move_range）；冰錐／暴風雪不傳、只凍水面不變。
static func freeze_tiles(map_rows: Array, hit_tiles: Array, frozen: Dictionary, bonus_turns: int = 0, include_ground: bool = false) -> Dictionary:
	var result := frozen.duplicate(true)
	for p in hit_tiles:
		var terr := terrain_at(map_rows, p)
		if terr.is_empty() or (String(terr["name"]) != "水域" and not (include_ground and terr["passable"])):
			continue
		var cur: Dictionary = result.get(p, {"turns": 0})
		cur["turns"] = maxi(int(cur["turns"]), FROZEN_TURNS + bonus_turns)
		result[p] = cur
	return result

## 回合結算（敵方回合結束時呼叫，同 tick_muddy 節奏）：持續-1、歸零融化。就地修改 frozen。
static func tick_frozen(frozen: Dictionary) -> void:
	for pos in frozen.keys():
		frozen[pos]["turns"] = int(frozen[pos]["turns"]) - 1
		if int(frozen[pos]["turns"]) <= 0:
			frozen.erase(pos)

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

## 敵方回合結束後清除一次性狀態（挑釁只影響下一個敵方回合）。
## 弱化／緩速／中毒以目標行動回合計，由 tick_debuffs 在目標隊伍回合結束遞減，不在此清除。
static func tick_statuses(units: Array) -> void:
	for u in units:
		u["taunted_by"] = null
		u["stance"] = false
		u["immovable_turns"] = maxi(0, int(u.get("immovable_turns", 0)) - 1)
		u["blood_rage_turns"] = maxi(0, int(u.get("blood_rage_turns", 0)) - 1)
		u["def_down_turns"] = maxi(0, int(u.get("def_down_turns", 0)) - 1)
		if int(u["def_down_turns"]) <= 0:
			u["def_down_amount"] = 0
		u["marked_turns"] = maxi(0, int(u.get("marked_turns", 0)) - 1)
		if int(u["marked_turns"]) <= 0:
			u["marked_amount"] = 0
			u["marked_by_team"] = ""
		if coverer_of(u).is_empty():
			u["covered_by"] = null
		u["shield_turns"] = maxi(0, int(u.get("shield_turns", 0)) - 1) # 庇護護盾2回合到期消失
		for kind in ["atk", "move", "def"]: # 祝福增益2回合到期消失（祝福符+1同理遞減）
			u[kind + "_up_turns"] = maxi(0, int(u.get(kind + "_up_turns", 0)) - 1)
			if int(u[kind + "_up_turns"]) <= 0:
				u[kind + "_up_amount"] = 0
		u["terrain_free_turns"] = maxi(0, int(u.get("terrain_free_turns", 0)) - 1) # 獵場地形自由1回合到期
		u["reaction_blessed"] = false # 再行動同回合限制回合末解除
		u["holy_healed"] = false # 聖光領域每回合觸發額度重置
		if int(u["hp"]) <= 0:
			u["shield_turns"] = 0
			u["roar_active"] = false
			u["sprint_active"] = false
			u["aim_pending"] = false
			u["sidestep_pending"] = false
			u["confused_turns"] = 0
			clear_hidden(u) # 隱匿持續到攻擊／受傷打破為止，不隨回合遞減；倒地清除

## 敵方技能決策（掩護／不動如山／鐵壁推進／城牆／捨身擊／跳劈／修羅場／破甲斬／燕返／疾風連斬／劍氣／連珠箭／爆裂箭／貫穿箭／天雨箭／旋風斬／擒抱投擲／血怒／無想劍／火花／冰錐／土牆／烈焰十字／暴風雪／標記／退射／陷阱／林間隱匿／牽制射擊／淨化／庇護／鼓舞／疾風祝福／鐵壁祝福／連鎖祝福／回魔之歌／再行動／弱化／緩速咒／毒霧／封魔／衰弱領域／蘇生／聖光領域／獵場／隕石／英雄史詩／命運逆轉／雷鏈／混亂）。
## 從目前位置施放、不先移動；能普通攻擊擊殺時優先擊殺。回傳 {} 表示照常行動。
## 敵方自 buff 決策（不佔行動，畫面層在 _enemy_activation 先呼叫、用完照常
## 移動＋攻擊／傷害技能）：條件不符不用、不浪費 MP。優先序：疾走／瞄準
## （原本搆不到、用了才搆得到）＞怒吼（搆得到且攻擊增益未達+4）＞側步
## （搆得到、近戰敵人多或殘血、且有退開落點，攻擊後朝安全方向退2格）。
static func _can_attack_after_move(map_rows: Array, unit: Dictionary, units: Array, walls: Dictionary, muddy: Dictionary, frozen: Dictionary, fog_zones: Dictionary, max_range_bonus: int = 0) -> bool:
	var reach := move_range(map_rows, unit, units, walls, muddy, frozen)
	for p in reach.keys():
		for u in units:
			if u["team"] == unit["team"] or int(u["hp"]) <= 0:
				continue
			if not can_be_targeted_by(map_rows, unit, u):
				continue
			if not can_be_normal_attacked_by(unit, u, fog_zones, p):
				continue
			var d := manhattan(p, u["pos"])
			if d >= int(unit["min_range"]) and d <= int(unit["max_range"]) + max_range_bonus and not line_blocked_by_wall(p, u["pos"], walls):
				return true
	return false

static func enemy_self_buff_decide(map_rows: Array, unit: Dictionary, units: Array, walls: Dictionary = {}, frozen: Dictionary = {}, muddy: Dictionary = {}, fog_zones: Dictionary = {}) -> Dictionary:
	if is_confused(unit):
		return {} # 混亂：只朝最近單位移動＋普通攻擊，不用自 buff
	if is_silenced(unit) or self_buff_used(unit) or bool(unit.get("revived_this_turn", false)) or int(unit.get("hp", 0)) <= 0:
		return {}
	var skills: Array = unit.get("skills", [])
	var can_attack := _can_attack_after_move(map_rows, unit, units, walls, muddy, frozen, fog_zones)
	# 疾走：移動力不足搆不到、+2 後搆得到（定身／已有疾風+2 時無效不用）
	if "sprint" in skills and can_use_skill(unit, "sprint") and not can_attack and not is_rooted(unit) and buff_amount(unit, "move") < SPRINT_MOVE:
		unit["sprint_active"] = true
		var sprint_reach := _can_attack_after_move(map_rows, unit, units, walls, muddy, frozen, fog_zones)
		unit["sprint_active"] = false
		if sprint_reach:
			return {"skill": "sprint", "target": unit, "target_pos": unit["pos"]}
	# 瞄準：射程+1 後搆得到（原本搆不到）才用
	if "aim" in skills and can_use_skill(unit, "aim") and not can_attack and not bool(unit.get("healer", false)):
		if _can_attack_after_move(map_rows, unit, units, walls, muddy, frozen, fog_zones, 1):
			return {"skill": "aim", "target": unit, "target_pos": unit["pos"]}
	if not can_attack:
		return {}
	# 怒吼：本回合搆得到敵人可攻擊時用（已有攻+4 以上增益時只剩防禦下降、不用）
	if "roar" in skills and can_use_skill(unit, "roar") and buff_amount(unit, "atk") < ROAR_ATK:
		return {"skill": "roar", "target": unit, "target_pos": unit["pos"]}
	# 側步：搆得到敵人、近戰敵人多（5格內>=2）或殘血（<=50%且近戰敵人>=1），
	# 且攻擊位置附近有退開落點（以目前位置估算）才用；攻擊後朝安全方向退
	if "sidestep" in skills and can_use_skill(unit, "sidestep"):
		var melee_foes := 0
		for e in units:
			if e["team"] != unit["team"] and int(e["hp"]) > 0 and int(e["max_range"]) <= 1 and manhattan(e["pos"], unit["pos"]) <= 5:
				melee_foes += 1
		var low_hp := int(unit["hp"]) * 2 <= int(unit.get("max_hp", unit["hp"]))
		if (melee_foes >= 2 or (low_hp and melee_foes >= 1)) and sidestep_retreat_tile(map_rows, unit, units, walls, muddy, frozen) != unit["pos"]:
			return {"skill": "sidestep", "target": unit, "target_pos": unit["pos"]}
	return {}

static func enemy_skill_decide(map_rows: Array, unit: Dictionary, units: Array, walls: Dictionary = {}, frozen: Dictionary = {}, traps: Dictionary = {}, decay_zones: Dictionary = {}, scorched: Dictionary = {}) -> Dictionary:
	if is_confused(unit):
		return {} # 混亂：只朝最近單位移動＋普通攻擊，不用技能
	if is_silenced(unit):
		return {} # 封魔：不可使用技能，照常移動＋普通攻擊
	var skills: Array = unit.get("skills", [])
	for u in units:
		if u["team"] != unit["team"] and int(u["hp"]) > 0 and can_be_targeted_by(map_rows, unit, u):
			var d := manhattan(unit["pos"], u["pos"])
			if d >= int(unit["min_range"]) and d <= int(unit["max_range"]):
				var eff := coverer_of(u)
				if eff.is_empty():
					eff = u
				if damage(map_rows, unit, eff, walls, decay_zones, scorched) >= int(eff["hp"]) and not has_shield(eff):
					return {}
	if "cover" in skills and can_afford(unit, "cover"):
		for u in skill_targets(map_rows, unit, units, "cover", walls):
			if int(u["hp"]) * 5 <= int(u.get("max_hp", u["hp"])) * 2 and int(unit["hp"]) > int(u["hp"]) and coverer_of(u) != unit:
				for e in units:
					if e["team"] != unit["team"] and int(e["hp"]) > 0 and manhattan(e["pos"], u["pos"]) <= 6:
						return {"skill": "cover", "target": u, "target_pos": u["pos"]}
	if "immovable" in skills and can_afford(unit, "immovable") and not is_immovable(unit):
		var adj_allies := skill_targets(map_rows, unit, units, "immovable", walls).size() - 1
		var near_foes := 0
		for e in units:
			if e["team"] != unit["team"] and int(e["hp"]) > 0 and manhattan(e["pos"], unit["pos"]) <= 3:
				near_foes += 1
		if adj_allies >= 1 and near_foes >= 2:
			return {"skill": "immovable", "target": unit, "target_pos": unit["pos"]}
	# 蘇生：相鄰倒地隊友優先復活（選上限 HP 最高者；復活者本回合不可行動）
	if "revive" in skills and can_afford(unit, "revive"):
		var best_revive: Dictionary = {}
		for u in skill_targets(map_rows, unit, units, "revive", walls, frozen, traps):
			if best_revive.is_empty() or int(u.get("max_hp", 0)) > int(best_revive.get("max_hp", 0)):
				best_revive = u
		if not best_revive.is_empty():
			return {"skill": "revive", "target": best_revive, "target_pos": best_revive["pos"]}
	# 聖光領域：3×3內至少2名我方實際受惠（受傷或有負面）才放（MP380）
	if "holy_field" in skills and can_afford(unit, "holy_field"):
		var holy_benefit := 0
		for u in holy_field_units(map_rows, unit, units):
			if int(u["hp"]) < int(u["max_hp"]) or has_negative(u):
				holy_benefit += 1
		if holy_benefit >= 2:
			return {"skill": "holy_field", "target": unit, "target_pos": unit["pos"]}
	# 淨化：射程0-2隊友（含自己）有負面狀態時解除，控制優先（定身＞緩速＞破甲＞標記＞挑釁），
	# 同級選 HP 比例最低者。敵方治療師編成（Flow 隊伍池含治療師、階級抽到2階）即會使用。
	if "purify" in skills and can_afford(unit, "purify"):
		var best_purify: Dictionary = {}
		var best_purify_score := -9999
		for u in skill_targets(map_rows, unit, units, "purify", walls, frozen, traps):
			var negs := negative_statuses(u)
			var severity := (NEGATIVE_ORDER.size() - NEGATIVE_ORDER.find(negs[0])) * 100 if not negs.is_empty() else 0
			var score := severity - int(u["hp"]) * 100 / maxi(1, int(u.get("max_hp", u["hp"])))
			if score > best_purify_score:
				best_purify_score = score
				best_purify = u
		if not best_purify.is_empty():
			return {"skill": "purify", "target": best_purify, "target_pos": best_purify["pos"]}
	# 庇護：射程0-2殘血隊友（含自己、尚無護盾）HP<=60% 且敵人接近（4格內，可能被集火）
	# 或 HP<=40% 時上護盾，選 HP 比例最低者；滿血／敵人還遠不浪費 MP。
	if "sanctuary" in skills and can_afford(unit, "sanctuary"):
		var best_shield: Dictionary = {}
		var best_shield_ratio := 101
		for u in skill_targets(map_rows, unit, units, "sanctuary", walls, frozen, traps):
			var ratio := int(u["hp"]) * 100 / maxi(1, int(u.get("max_hp", u["hp"])))
			if ratio > 60:
				continue
			var foe_near := false
			for e in units:
				if e["team"] != unit["team"] and int(e["hp"]) > 0 and manhattan(e["pos"], u["pos"]) <= 4:
					foe_near = true
			if (foe_near or ratio <= 40) and ratio < best_shield_ratio:
				best_shield_ratio = ratio
				best_shield = u
		if not best_shield.is_empty():
			return {"skill": "sanctuary", "target": best_shield, "target_pos": best_shield["pos"]}
	# 英雄史詩：我方（不含自己）至少2名實際受惠（增益未達幅度／剩<=1回合／有負面）
	# 且敵人接近中才放（MP350）
	if "hero_epic" in skills and can_afford(unit, "hero_epic"):
		var epic_benefit := 0
		var epic_foe_near := false
		for u in team_units(unit, units):
			if u != unit and (buff_amount(u, "atk") < EPIC_ATK or buff_amount(u, "def") < EPIC_DEF or buff_amount(u, "move") < EPIC_MOVE or int(u.get("atk_up_turns", 0)) <= 1 or has_negative(u)):
				epic_benefit += 1
			for e in units:
				if e["team"] != unit["team"] and int(e["hp"]) > 0 and manhattan(e["pos"], u["pos"]) <= 7:
					epic_foe_near = true
		if epic_benefit >= 2 and epic_foe_near:
			return {"skill": "hero_epic", "target": unit, "target_pos": unit["pos"]}
	# 連鎖祝福：選十字內受惠隊友最多（不含自己；攻或防增益未達連鎖幅度、或剩<=1回合）的中心，
	# 至少2名隊友受惠才用（只 buff 自己＋1人不比單體鼓舞／鐵壁划算）；敵人接近中才放。
	if "chain_blessing" in skills and can_afford(unit, "chain_blessing"):
		var best_chain_center := Vector2i(-999, -999)
		var best_chain_count := 1
		for center in chain_blessing_center_tiles(map_rows, unit, units):
			var count := 0
			var foe_near_chain := false
			for u in chain_blessing_units(map_rows, unit, units, center):
				if u != unit and (buff_amount(u, "atk") < CHAIN_ATK or buff_amount(u, "def") < CHAIN_DEF or int(u.get("atk_up_turns", 0)) <= 1 or int(u.get("def_up_turns", 0)) <= 1):
					count += 1
				for e in units:
					if e["team"] != unit["team"] and int(e["hp"]) > 0 and manhattan(e["pos"], u["pos"]) <= 6:
						foe_near_chain = true
			if foe_near_chain and count > best_chain_count:
				best_chain_count = count
				best_chain_center = center
		if best_chain_center.x > -900:
			return {"skill": "chain_blessing", "target": unit, "target_pos": best_chain_center}
	# 再行動：本回合已行動的隊友再打一次，選攻擊最高、且敵人在其移動+射程
	# 搆得到範圍（或治療師有受傷隊友在移動+2內）者；同回合已被再行動者不可選
	# （skill_targets 已擋）。MP34 高，搆不到敵人不浪費。
	if "re_action" in skills and can_afford(unit, "re_action"):
		var best_react: Dictionary = {}
		var best_react_atk := -1
		for u in skill_targets(map_rows, unit, units, "re_action", walls, frozen, traps):
			var useful := false
			for e in units:
				if int(e["hp"]) <= 0:
					continue
				if e["team"] != unit["team"] and manhattan(e["pos"], u["pos"]) <= int(u["move"]) + buff_amount(u, "move") - slow_amount(u) + int(u["max_range"]):
					useful = true
				if bool(u.get("healer", false)) and e["team"] == unit["team"] and int(e["hp"]) < int(e.get("max_hp", e["hp"])) and manhattan(e["pos"], u["pos"]) <= int(u["move"]) + 2:
					useful = true
			if useful and int(u["atk"]) > best_react_atk:
				best_react_atk = int(u["atk"])
				best_react = u
		if not best_react.is_empty():
			return {"skill": "re_action", "target": best_react, "target_pos": best_react["pos"]}
	# 回魔之歌：周圍2格隊友（不含自己）至少2人缺 MP 且實際回復總量>=8 才唱
	# （MP22 成本高，幫1人或只回一點不划算）。
	if "mana_song" in skills and can_afford(unit, "mana_song"):
		var song_beneficiaries := 0
		var song_total := 0
		for u in song_units(unit, units):
			if u != unit:
				song_beneficiaries += 1
				song_total += mini(song_mp_amount(u), int(u.get("max_mp", 0)) - int(u.get("mp", 0)))
		if song_beneficiaries >= 2 and song_total >= 8:
			return {"skill": "mana_song", "target": unit, "target_pos": unit["pos"]}
	# 鐵壁祝福：射程0-2殘血隊友（HP<=60%、敵人4格內或HP<=40%）防禦+40，
	# 已有防禦增益剩>1回合不重複；選HP比例最低者（比照庇護條件，兩招皆有時先庇護）。
	if "aegis_blessing" in skills and can_afford(unit, "aegis_blessing"):
		var best_aegis: Dictionary = {}
		var best_aegis_ratio := 101
		for u in skill_targets(map_rows, unit, units, "aegis_blessing", walls, frozen, traps):
			if int(u.get("def_up_turns", 0)) > 1:
				continue
			var ratio := int(u["hp"]) * 100 / maxi(1, int(u.get("max_hp", u["hp"])))
			if ratio > 60:
				continue
			var foe_near := false
			for e in units:
				if e["team"] != unit["team"] and int(e["hp"]) > 0 and manhattan(e["pos"], u["pos"]) <= 4:
					foe_near = true
			if (foe_near or ratio <= 40) and ratio < best_aegis_ratio:
				best_aegis_ratio = ratio
				best_aegis = u
		if not best_aegis.is_empty():
			return {"skill": "aegis_blessing", "target": best_aegis, "target_pos": best_aegis["pos"]}
	# 鼓舞：給射程0-2、敵人在6格內（即將交戰）的攻擊最高隊友攻擊+30；
	# 不給自己（施放佔行動、自己當回合打不到，價值低），已有攻擊增益剩>1回合不重複。
	if "inspire" in skills and can_afford(unit, "inspire"):
		var best_inspire: Dictionary = {}
		var best_inspire_atk := -1
		for u in skill_targets(map_rows, unit, units, "inspire", walls, frozen, traps):
			if u == unit or int(u.get("atk_up_turns", 0)) > 1:
				continue
			var foe_near := false
			for e in units:
				if e["team"] != unit["team"] and int(e["hp"]) > 0 and manhattan(e["pos"], u["pos"]) <= 6:
					foe_near = true
			if foe_near and int(u["atk"]) > best_inspire_atk:
				best_inspire_atk = int(u["atk"])
				best_inspire = u
		if not best_inspire.is_empty():
			return {"skill": "inspire", "target": best_inspire, "target_pos": best_inspire["pos"]}
	# 疾風祝福：隊友差2格就搆得到敵人（移動+射程<距離<=移動+2+射程）時給移動+2；
	# 已有移動增益剩>1回合不重複，不給自己（同鼓舞理由）。
	if "swift_blessing" in skills and can_afford(unit, "swift_blessing"):
		for u in skill_targets(map_rows, unit, units, "swift_blessing", walls, frozen, traps):
			if u == unit or int(u.get("move_up_turns", 0)) > 1:
				continue
			var reach_now := int(u["move"]) + buff_amount(u, "move") - slow_amount(u) + int(u["max_range"])
			for e in units:
				if e["team"] != unit["team"] and int(e["hp"]) > 0:
					var d := manhattan(e["pos"], u["pos"])
					if d > reach_now and d <= reach_now + SWIFT_MOVE:
						return {"skill": "swift_blessing", "target": u, "target_pos": u["pos"]}
	# 命運逆轉：選增益總值最高（幅度總和＋護盾計4）的敵人，總值>=6才放
	# （MP350；
	# 單一小增益不值得，英雄史詩全套攻3防4速2或護盾＋增益才划算）
	if "fate_reversal" in skills and can_afford(unit, "fate_reversal"):
		var best_fate: Dictionary = {}
		var best_fate_value := 50
		for u in skill_targets(map_rows, unit, units, "fate_reversal", walls, frozen, traps):
			var v := fate_reversal_value(u)
			if v > best_fate_value:
				best_fate_value = v
				best_fate = u
		if not best_fate.is_empty():
			return {"skill": "fate_reversal", "target": best_fate, "target_pos": best_fate["pos"]}
	# 衰弱領域：選3×3內有效對象最多（尚未站在我方衰弱領域、或領域剩<=1回合）
	# 的中心，至少2名才放（MP300，單名不比破甲類划算）；隊友在區域內不受影響。
	if "decay_field" in skills and can_afford(unit, "decay_field"):
		var best_decay_center := Vector2i(-999, -999)
		var best_decay_score := 1
		for center in decay_center_tiles(map_rows, unit, walls, frozen):
			var score := 0
			for u in decay_field_units(map_rows, unit, units, center):
				var cell: Dictionary = decay_zones.get(u["pos"], {})
				var own: Dictionary = cell.get(unit["team"], {})
				if own.is_empty() or int(own.get("turns", 0)) <= 1:
					score += 1
			if score > best_decay_score:
				best_decay_score = score
				best_decay_center = center
		if best_decay_center.x > -900:
			return {"skill": "decay_field", "target": unit, "target_pos": best_decay_center}
	# 混亂：目標下回合攻擊最近單位。最近單位是其隊友（友軍誤傷）時價值最高；
	# 其次高攻目標（>=11）即使打向我方也剝奪其技能／走位選擇。已混亂不重複。
	if "confusion" in skills and can_afford(unit, "confusion"):
		var best_conf: Dictionary = {}
		var best_conf_score := -1
		for u in skill_targets(map_rows, unit, units, "confusion", walls, frozen, traps):
			if is_confused(u):
				continue
			var nearest_u := confused_target(map_rows, u, units)
			var friendly_fire: bool = not nearest_u.is_empty() and nearest_u["team"] == u["team"]
			if not friendly_fire and int(u["atk"]) < 110:
				continue
			var score := int(u["atk"]) * 10 + (1000 if friendly_fire else 0)
			if score > best_conf_score:
				best_conf_score = score
				best_conf = u
		if not best_conf.is_empty():
			return {"skill": "confusion", "target": best_conf, "target_pos": best_conf["pos"]}
	# 毒霧：選十字內有效中毒對象最多（未中毒、或剩<=1回合需刷新）的中心，
	# 至少2名才放；單名有護盾者也放（普通攻擊會被整次吸收，毒 tick 只有第一下被吸收）。
	if "poison_fog" in skills and can_afford(unit, "poison_fog"):
		var best_poison_center := Vector2i(-999, -999)
		var best_poison_score := 1
		for center in poison_fog_center_tiles(map_rows, unit, units, walls, frozen):
			var score := 0
			for u in poison_fog_units(map_rows, unit, units, center):
				if not is_poisoned(u) or int(u.get("poison_turns", 0)) <= 1:
					score += 2 if has_shield(u) else 1
			if score > best_poison_score:
				best_poison_score = score
				best_poison_center = center
		if best_poison_center.x > -900:
			return {"skill": "poison_fog", "target": unit, "target_pos": best_poison_center}
	# 緩速咒：近戰敵人下回合本來搆得到我方、移動-2後搆不到時拖住（已緩速剩>1回合不重複）；
	# 已經貼身打得到的人緩速擋不住攻擊，改由弱化／普通攻擊處理。
	if "slow_curse" in skills and can_afford(unit, "slow_curse"):
		for u in skill_targets(map_rows, unit, units, "slow_curse", walls, frozen, traps):
			if int(u["max_range"]) > 1 or (slow_amount(u) >= SLOW_CURSE_AMOUNT and int(u.get("slow_turns", 0)) > 1):
				continue
			var reach_now := int(u["move"]) + buff_amount(u, "move") - slow_amount(u) + int(u["max_range"])
			var reach_slowed := int(u["move"]) + buff_amount(u, "move") - maxi(slow_amount(u), SLOW_CURSE_AMOUNT) + int(u["max_range"])
			for e in units:
				if e["team"] == unit["team"] and int(e["hp"]) > 0:
					var d := manhattan(e["pos"], u["pos"])
					if d > reach_slowed and d <= reach_now:
						return {"skill": "slow_curse", "target": u, "target_pos": u["pos"]}
	# 封魔：射程內有技能且放得起的敵人（治療師優先、其次技能多／MP高者），
	# 已封魔剩>1回合不重複；沒技能或MP放不起任何技能的目標不值得封。
	if "silence" in skills and can_afford(unit, "silence"):
		var best_silence: Dictionary = {}
		var best_silence_score := -1
		for u in skill_targets(map_rows, unit, units, "silence", walls, frozen, traps):
			if int(u.get("silence_turns", 0)) > 1:
				continue
			var usable := 0
			for sid in u.get("skills", []):
				if can_afford(u, String(sid)):
					usable += 1
			if usable == 0:
				continue
			var score := usable * 100 + int(u.get("mp", 0)) + (1000 if bool(u.get("healer", false)) else 0)
			if score > best_silence_score:
				best_silence_score = score
				best_silence = u
		if not best_silence.is_empty():
			return {"skill": "silence", "target": best_silence, "target_pos": best_silence["pos"]}
	# 弱化：射程內攻擊最高（>=9）且未弱化（或剩<=1回合）的敵人攻擊-30；
	# 低攻目標不值得佔行動，留 MP 普通攻擊。
	if "weaken" in skills and can_afford(unit, "weaken"):
		var best_weaken: Dictionary = {}
		var best_weaken_atk := 80
		for u in skill_targets(map_rows, unit, units, "weaken", walls, frozen, traps):
			if atk_down_amount(u) >= WEAKEN_ATK_DOWN and int(u.get("atk_down_turns", 0)) > 1:
				continue
			if int(u["atk"]) > best_weaken_atk:
				best_weaken_atk = int(u["atk"])
				best_weaken = u
		if not best_weaken.is_empty():
			return {"skill": "weaken", "target": best_weaken, "target_pos": best_weaken["pos"]}
	# 無想劍：相鄰敵人能擊殺（普通攻擊殺不掉）時使用，擊殺觸發回滿MP＋再行動（每場一次）；
	# 觸發已用過仍可作斬殺技（MP300）。
	# 掩護攔截時傷害打在掩護者身上、目標不死不觸發，AI 只對無掩護目標施放。
	if "musou_blade" in skills and can_afford(unit, "musou_blade"):
		for u in skill_targets(map_rows, unit, units, "musou_blade", walls):
			if coverer_of(u).is_empty() and not has_shield(u) and skill_damage(map_rows, unit, u, "musou_blade", walls, decay_zones, scorched) >= int(u["hp"]):
				return {"skill": "musou_blade", "target": u, "target_pos": u["pos"]}
	# 捨身擊：相鄰敵人、捨身擊能擊殺（普通攻擊殺不掉）且自己撐得住反傷時使用
	if "reckless_strike" in skills and can_afford(unit, "reckless_strike") and int(unit["hp"]) > RECKLESS_RECOIL:
		for u in skill_targets(map_rows, unit, units, "reckless_strike", walls):
			var eff := coverer_of(u)
			if eff.is_empty():
				eff = u
			if skill_damage(map_rows, unit, eff, "reckless_strike", walls, decay_zones, scorched) >= int(eff["hp"]):
				return {"skill": "reckless_strike", "target": u, "target_pos": u["pos"]}
	# 跳劈：落點相鄰敵人>=2，或跳過去能擊殺原本打不到的敵人
	if "leap_strike" in skills and can_afford(unit, "leap_strike"):
		var best_dest := Vector2i(-999, -999)
		var best_score := 0
		for dest in skill_tiles(map_rows, unit, "leap_strike", units, walls, frozen):
			var foes := 0
			var kills := 0
			for u in units:
				if int(u["hp"]) > 0 and u["team"] != unit["team"] and manhattan(dest, u["pos"]) == 1:
					foes += 1
					var eff := coverer_of(u)
					if eff.is_empty():
						eff = u
					if skill_damage(map_rows, unit, eff, "leap_strike", walls, decay_zones, scorched) >= int(eff["hp"]):
						kills += 1
			var score := foes * 10 + kills * 5
			if foes >= 2 or (kills >= 1 and manhattan(unit["pos"], dest) > 0 and foes == 1):
				if score > best_score:
					best_score = score
					best_dest = dest
		if best_dest.x > -900:
			return {"skill": "leap_strike", "target": unit, "target_pos": best_dest}
	# 城牆：前方4格內敵人>=2、朝最近敵人方向能築牆時使用（MP270）
	if "city_wall" in skills and can_afford(unit, "city_wall"):
		var nearest: Dictionary = {}
		var nd := 9999
		var near_foes := 0
		for e in units:
			if e["team"] != unit["team"] and int(e["hp"]) > 0:
				var d := manhattan(unit["pos"], e["pos"])
				if d <= 4:
					near_foes += 1
				if d < nd:
					nd = d
					nearest = e
		if near_foes >= 2 and not nearest.is_empty() and nd >= 2:
			var delta: Vector2i = nearest["pos"] - unit["pos"]
			var dir := Vector2i(signi(delta.x), 0) if absi(delta.x) >= absi(delta.y) else Vector2i(0, signi(delta.y))
			var center: Vector2i = unit["pos"] + dir
			if wall_placement_valid(map_rows, unit, center, units, walls):
				return {"skill": "city_wall", "target": unit, "target_pos": center}
	# 修羅場：十字2內敵人>=2或能擊殺、不打死隊友、淨收益明顯大於自己HP降至1的代價，
	# 且存活敵人的反擊不會當場打死只剩1HP的自己時才用（MP280）
	if "asura_field" in skills and can_afford(unit, "asura_field"):
		var foe_dmg := 0
		var ally_dmg := 0
		var foe_n := 0
		var kills := 0
		var ally_kill := false
		var counter_death := false
		for u in skill_targets(map_rows, unit, units, "asura_field", walls):
			var eff := coverer_of(u)
			if eff.is_empty():
				eff = u
			var dmg := skill_damage(map_rows, unit, eff, "asura_field", walls, decay_zones, scorched)
			if eff["team"] != unit["team"]:
				foe_n += 1
				foe_dmg += dmg
				if dmg >= int(eff["hp"]):
					kills += 1
				elif counter_damage(map_rows, eff, unit, walls, decay_zones, scorched) > 0:
					counter_death = true # 降至1後被反擊打死
			else:
				ally_dmg += dmg
				if dmg >= int(eff["hp"]):
					ally_kill = true
		var self_cost := maxi(0, int(unit["hp"]) - 1)
		if (foe_n >= 2 or kills >= 1) and not ally_kill and not counter_death and foe_dmg + kills * 120 > ally_dmg * 2 + self_cost + 60:
			return {"skill": "asura_field", "target": unit, "target_pos": unit["pos"]}
	# 破甲斬：相鄰高防敵人（防禦總值>=7）存活吃破甲、或能斬殺（普通攻擊殺不掉）時優先於普通攻擊；
	# 目標已破甲且剩餘>1回合不重複浪費（剩1回合可刷新）
	if "armor_break" in skills and can_afford(unit, "armor_break"):
		for u in skill_targets(map_rows, unit, units, "armor_break", walls):
			var eff := coverer_of(u)
			if eff.is_empty():
				eff = u
			var dmg := skill_damage(map_rows, unit, eff, "armor_break", walls, decay_zones, scorched)
			if dmg >= int(eff["hp"]):
				return {"skill": "armor_break", "target": u, "target_pos": u["pos"]}
			if defense_total(map_rows, u, decay_zones) >= 70 and int(u.get("def_down_turns", 0)) <= 1 and int(u["hp"]) > dmg:
				return {"skill": "armor_break", "target": u, "target_pos": u["pos"]}
	# 燕返：能斬殺（普通攻擊殺不掉）時用；或交換後位置有利——把治療／遠攻目標拉到自己原位、
	# 自己站上其位置且周圍敵人<=1、自己HP過半，不亂換位送死。不動如山免疫交換時只考慮斬殺。
	if "swallow_return" in skills and can_afford(unit, "swallow_return"):
		for u in skill_targets(map_rows, unit, units, "swallow_return", walls):
			var eff := coverer_of(u)
			if eff.is_empty():
				eff = u
			if eff == u and skill_damage(map_rows, unit, u, "swallow_return", walls, decay_zones, scorched) >= int(u["hp"]):
				return {"skill": "swallow_return", "target": u, "target_pos": u["pos"]}
			if is_immovable(u) or not coverer_of(u).is_empty():
				continue
			if (bool(u.get("healer", false)) or int(u["max_range"]) > 1) and int(unit["hp"]) * 2 > int(unit.get("max_hp", unit["hp"])):
				var foes_around := 0
				for e in units:
					if e != u and e["team"] != unit["team"] and int(e["hp"]) > 0 and manhattan(u["pos"], e["pos"]) == 1:
						foes_around += 1
				if foes_around <= 1:
					return {"skill": "swallow_return", "target": u, "target_pos": u["pos"]}
	# 疾風連斬／連珠箭：兩擊能擊殺（同目標合計或分射各殺）、或分打兩名敵人時使用；
	# 單目標兩擊殺不掉又無第二目標時留MP普通攻擊（MP不便宜，不為多一點傷害亂放）
	for combo_id in ["gale_combo", "double_arrow"]:
		if combo_id in skills and can_afford(unit, combo_id):
			var combo_targets := skill_targets(map_rows, unit, units, combo_id, walls)
			var best_combo: Dictionary = {}
			var best_combo_score := 0
			for first in combo_targets:
				for second in combo_targets:
					var score := 0
					var kills := 0
					var hit_foes := 0
					# 逐擊模擬（含掩護逐擊消耗）：第一擊後掩護已消耗，第二擊打回原目標
					var sim_hp := {}
					var sim_covered := {}
					for hit in [first, second]:
						var eff := coverer_of(hit)
						if eff.is_empty() or sim_covered.get(hit, false):
							eff = hit
						else:
							sim_covered[hit] = true
						var cur_hp: int = sim_hp.get(eff, int(eff["hp"]))
						if cur_hp <= 0:
							continue
						var dmg := skill_damage(map_rows, unit, eff, combo_id, walls, decay_zones, scorched)
						score += mini(dmg, cur_hp)
						if dmg >= cur_hp:
							kills += 1
							score += 120
						sim_hp[eff] = cur_hp - dmg
					hit_foes = sim_hp.size()
					if (kills >= 1 or hit_foes >= 2) and score > best_combo_score:
						best_combo_score = score
						best_combo = {"skill": combo_id, "target": first, "target_pos": second["pos"]}
			if not best_combo.is_empty():
				return best_combo
	# 劍氣／貫穿箭：直線上有>=2名敵人或能擊殺、不打死隊友且敵方傷害明顯大於己方時使用（不分敵我）
	for line_id in ["sword_wave", "pierce_arrow"]:
		if line_id in skills and can_afford(unit, line_id):
			var best_wave: Dictionary = {}
			var best_wave_score := 0
			for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var foe_dmg := 0
				var ally_dmg := 0
				var foe_n := 0
				var kills := 0
				var ally_kill := false
				var line_units := sword_wave_units(map_rows, unit, units, unit["pos"] + dir, walls) if line_id == "sword_wave" else pierce_arrow_units(map_rows, unit, units, unit["pos"] + dir, walls)
				for u in line_units:
					var eff := coverer_of(u)
					if eff.is_empty():
						eff = u
					var dmg := skill_damage(map_rows, unit, eff, line_id, walls, decay_zones, scorched)
					if eff["team"] != unit["team"]:
						foe_n += 1
						foe_dmg += dmg
						if dmg >= int(eff["hp"]):
							kills += 1
					else:
						ally_dmg += dmg
						if dmg >= int(eff["hp"]):
							ally_kill = true
				var score := foe_dmg + kills * 120 - ally_dmg * 2
				if (foe_n >= 2 or kills >= 1) and not ally_kill and foe_dmg > ally_dmg * 2 and score > best_wave_score:
					best_wave_score = score
					best_wave = {"skill": line_id, "target": unit, "target_pos": unit["pos"] + dir}
			if not best_wave.is_empty():
				return best_wave
	# 爆裂箭：選十字波及敵人總傷害最高的命中格；至少兩名敵人或能擊殺才用
	# （爆傷只傷敵人；點燃草地不計分，AI 不為地形單獨施放）
	if "blast_arrow" in skills and can_afford(unit, "blast_arrow"):
		var best_blast: Dictionary = {}
		var best_blast_score := 0
		for center in blast_center_tiles(map_rows, unit, walls):
			var cross := blast_cross_tiles(map_rows, center)
			var foe_n := 0
			var kills := 0
			var score := 0
			for u in units:
				if int(u["hp"]) > 0 and u["team"] != unit["team"] and u["pos"] in cross:
					var eff := coverer_of(u)
					if eff.is_empty():
						eff = u
					var dmg := skill_damage(map_rows, unit, eff, "blast_arrow", walls, decay_zones, scorched)
					foe_n += 1
					score += mini(dmg, int(eff["hp"]))
					if dmg >= int(eff["hp"]):
						kills += 1
						score += 120
			if (foe_n >= 2 or kills >= 1) and score > best_blast_score:
				best_blast_score = score
				best_blast = {"skill": "blast_arrow", "target": unit, "target_pos": center}
		if not best_blast.is_empty():
			return best_blast
	# 天雨箭：選3×3波及敵人淨收益最高的中心；至少兩名敵人或能擊殺、不打死隊友（含自己）、
	# 敵方傷害明顯大於己方時使用（不分敵我，泥濘價值不計分，AI 不為地形單獨施放；
	# MP260）
	if "rain_arrow" in skills and can_afford(unit, "rain_arrow"):
		var best_rain: Dictionary = {}
		var best_rain_score := 0
		for center in rain_center_tiles(map_rows, unit):
			var area := rain_area_tiles(map_rows, center)
			var foe_dmg := 0
			var ally_dmg := 0
			var foe_n := 0
			var kills := 0
			var ally_kill := false
			for u in units:
				if int(u["hp"]) > 0 and u["pos"] in area:
					var eff := coverer_of(u)
					if eff.is_empty():
						eff = u
					var dmg := skill_damage(map_rows, unit, eff, "rain_arrow", walls, decay_zones, scorched)
					if eff["team"] != unit["team"]:
						foe_n += 1
						foe_dmg += mini(dmg, int(eff["hp"]))
						if dmg >= int(eff["hp"]):
							kills += 1
					else:
						ally_dmg += mini(dmg, int(eff["hp"]))
						if dmg >= int(eff["hp"]):
							ally_kill = true
			var score := foe_dmg + kills * 120 - ally_dmg * 2
			if (foe_n >= 2 or kills >= 1) and not ally_kill and foe_dmg > ally_dmg * 2 and score > best_rain_score:
				best_rain_score = score
				best_rain = {"skill": "rain_arrow", "target": unit, "target_pos": center}
		if not best_rain.is_empty():
			return best_rain
	# 隕石：選3×3波及敵人總傷害最高的中心；至少兩名敵人或能擊殺才用
	# （只傷敵人，隊友在區域內不受傷；焦土價值不計分，AI 不為地形單獨施放；
	# MP62 高於法師基礎40，未堆MP不會觸發，同城牆尺度問題）
	if "meteor" in skills and can_afford(unit, "meteor"):
		var best_meteor: Dictionary = {}
		var best_meteor_score := 0
		for center in meteor_center_tiles(map_rows, unit):
			var foe_n := 0
			var kills := 0
			var score := 0
			for u in meteor_units(map_rows, unit, units, center):
				var eff := coverer_of(u)
				if eff.is_empty():
					eff = u
				var dmg := skill_damage(map_rows, unit, eff, "meteor", walls, decay_zones, scorched)
				foe_n += 1
				score += mini(dmg, int(eff["hp"]))
				if dmg >= int(eff["hp"]) and not has_shield(eff):
					kills += 1
					score += 120
			if (foe_n >= 2 or kills >= 1) and score > best_meteor_score:
				best_meteor_score = score
				best_meteor = {"skill": "meteor", "target": unit, "target_pos": center}
		if not best_meteor.is_empty():
			return best_meteor
	# 旋風斬：相鄰敵人>=2、敵方總傷害>己方且不打死隊友時使用（不分敵我）
	if "whirlwind" in skills and can_afford(unit, "whirlwind"):
		var foe_dmg := 0
		var ally_dmg := 0
		var foe_n := 0
		var ally_kill := false
		for u in skill_targets(map_rows, unit, units, "whirlwind", walls):
			var eff := coverer_of(u)
			if eff.is_empty():
				eff = u
			var dmg := skill_damage(map_rows, unit, eff, "whirlwind", walls, decay_zones, scorched)
			if u["team"] != unit["team"]:
				foe_n += 1
				foe_dmg += dmg
			else:
				ally_dmg += dmg
				if dmg >= int(eff["hp"]):
					ally_kill = true
		if foe_n >= 2 and foe_dmg > ally_dmg and not ally_kill:
			return {"skill": "whirlwind", "target": unit, "target_pos": unit["pos"]}
	# 擒抱投擲：選淨收益最高落點（敵方傷害+擊殺加權-己方傷害）；至少波及另一名敵人或能擊殺，且不打死隊友
	if "grapple_throw" in skills and can_afford(unit, "grapple_throw"):
		var best_grapple: Dictionary = {}
		var best_grapple_score := 0
		for tgt in skill_targets(map_rows, unit, units, "grapple_throw", walls):
			for dest in grapple_landing_tiles(map_rows, unit, units, walls, frozen):
				var score := 0
				var foe_hit := 0
				var kills := 0
				var bad := false
				var victims: Array = [tgt]
				for u in units:
					if u != tgt and int(u["hp"]) > 0 and manhattan(dest, u["pos"]) == 1:
						victims.append(u)
				for u in victims:
					var eff := coverer_of(u)
					if eff.is_empty():
						eff = u
					var dmg := skill_damage(map_rows, unit, eff, "grapple_throw", walls, decay_zones, scorched)
					if eff["team"] != unit["team"]:
						foe_hit += 1
						score += dmg
						if dmg >= int(eff["hp"]):
							kills += 1
							score += 10
					else:
						score -= dmg * 2
						if dmg >= int(eff["hp"]):
							bad = true
				if not bad and (foe_hit >= 2 or kills >= 1) and score > best_grapple_score:
					best_grapple_score = score
					best_grapple = {"skill": "grapple_throw", "target": tgt, "target_pos": dest}
		if not best_grapple.is_empty():
			return best_grapple
	# 烈焰十字：選十字波及敵人總傷害最高的中心；至少兩名敵人或能擊殺才用
	# （只傷敵人；點燃擴散不計分，但不選會燒到隊友腳下草地的中心，AI 不自傷）
	if "flame_cross" in skills and can_afford(unit, "flame_cross"):
		var best_flame: Dictionary = {}
		var best_flame_score := 0
		for center in flame_center_tiles(map_rows, unit, walls, frozen):
			var burn_tiles := flame_ignite_preview(map_rows, center)
			var burns_ally := false
			for u in units:
				if int(u["hp"]) > 0 and u["team"] == unit["team"] and u["pos"] in burn_tiles:
					burns_ally = true
			if burns_ally:
				continue
			var cross := flame_cross_tiles(map_rows, center)
			var foe_n := 0
			var kills := 0
			var score := 0
			for u in units:
				if int(u["hp"]) > 0 and u["team"] != unit["team"] and u["pos"] in cross:
					var eff := coverer_of(u)
					if eff.is_empty():
						eff = u
					var dmg := skill_damage(map_rows, unit, eff, "flame_cross", walls, decay_zones, scorched)
					foe_n += 1
					score += mini(dmg, int(eff["hp"]))
					if dmg >= int(eff["hp"]):
						kills += 1
						score += 120
			if (foe_n >= 2 or kills >= 1) and score > best_flame_score:
				best_flame_score = score
				best_flame = {"skill": "flame_cross", "target": unit, "target_pos": center}
		if not best_flame.is_empty():
			return best_flame
	# 暴風雪：環形2-4敵人>=2或能擊殺時使用（緩速近戰敵人加權；純凍結水面不單獨施放；
	# MP320）
	if "blizzard" in skills and can_afford(unit, "blizzard"):
		var bliz_foes := skill_targets(map_rows, unit, units, "blizzard", walls)
		var bliz_kills := 0
		var bliz_score := 0
		for u in bliz_foes:
			var eff := coverer_of(u)
			if eff.is_empty():
				eff = u
			var dmg := skill_damage(map_rows, unit, eff, "blizzard", walls, decay_zones, scorched)
			bliz_score += mini(dmg, int(eff["hp"]))
			if dmg >= int(eff["hp"]):
				bliz_kills += 1
				bliz_score += 1200
			elif int(u["max_range"]) <= 1 and slow_amount(u) < ICE_SLOW:
				bliz_score += 400 # 緩速拖住近戰敵人
		if (bliz_foes.size() >= 2 or bliz_kills >= 1) and bliz_score > 0:
			return {"skill": "blizzard", "target": unit, "target_pos": unit["pos"]}
	# 牽制射擊：選十字波及敵人總收益最高的中心；至少兩名敵人或能擊殺才用
	# （只傷敵人；緩速近戰敵人加權，隱匿敵人十字波及照常計入）
	if "suppression_shot" in skills and can_afford(unit, "suppression_shot"):
		var best_sup: Dictionary = {}
		var best_sup_score := 0
		for center in suppression_center_tiles(map_rows, unit, units, walls, frozen):
			var cross := suppression_cross_tiles(map_rows, center)
			var foe_n := 0
			var kills := 0
			var score := 0
			for u in units:
				if int(u["hp"]) > 0 and u["team"] != unit["team"] and u["pos"] in cross:
					var eff := coverer_of(u)
					if eff.is_empty():
						eff = u
					var dmg := skill_damage(map_rows, unit, eff, "suppression_shot", walls, decay_zones, scorched)
					foe_n += 1
					score += mini(dmg, int(eff["hp"]))
					if dmg >= int(eff["hp"]):
						kills += 1
						score += 120
					elif int(u["max_range"]) <= 1 and slow_amount(u) < SUPPRESSION_SLOW:
						score += 40 # 緩速拖住近戰敵人
			if (foe_n >= 2 or kills >= 1) and score > best_sup_score:
				best_sup_score = score
				best_sup = {"skill": "suppression_shot", "target": unit, "target_pos": center}
		if not best_sup.is_empty():
			return best_sup
	# 退射：被近戰敵人逼近（距離<=2）或自己殘血時，射擊後退到離敵人更遠的落點；
	# 落點須真的拉開與最近敵人的距離才用，不為低傷害亂放（普通攻擊傷害較高）。
	if "retreat_shot" in skills and can_afford(unit, "retreat_shot"):
		var nearest_foe_dist := 9999
		for e in units:
			if e["team"] != unit["team"] and int(e["hp"]) > 0:
				nearest_foe_dist = mini(nearest_foe_dist, manhattan(unit["pos"], e["pos"]))
		if nearest_foe_dist <= 2 or int(unit["hp"]) * 2 <= int(unit.get("max_hp", unit["hp"])):
			var best_retreat: Dictionary = {}
			var best_retreat_score := -9999
			for tgt in skill_targets(map_rows, unit, units, "retreat_shot", walls, frozen, traps):
				for dest in retreat_landing_tiles(map_rows, unit, tgt, units, walls, frozen):
					var min_dist := 9999
					for e in units:
						if e["team"] != unit["team"] and int(e["hp"]) > 0:
							min_dist = mini(min_dist, manhattan(dest, e["pos"]))
					if min_dist <= nearest_foe_dist:
						continue # 退了沒有更安全不用
					var score := min_dist * 100 + int(terrain_at(map_rows, dest).get("def", 0)) * 2 + mini(skill_damage(map_rows, unit, tgt, "retreat_shot", walls, decay_zones, scorched), int(tgt["hp"]))
					if score > best_retreat_score:
						best_retreat_score = score
						best_retreat = {"skill": "retreat_shot", "target": tgt, "target_pos": dest}
			if not best_retreat.is_empty():
				return best_retreat
	# 林間隱匿：站在森林（或煙霧／濃霧專精加強不限地形）、敵人接近中時施放；
	# 殘血（HP<=60%）或敵人已可攻擊自己時優先隱匿，滿血打得到人時先攻擊不浪費回合。
	# 已隱匿不重複施放（下回合攻擊打破，或移動換位仍持續）。
	if "forest_hide" in skills and can_afford(unit, "forest_hide") and not is_hidden(unit):
		var hide_terrain_ok := smoke_enhanced(unit)
		if not hide_terrain_ok:
			var ht := terrain_at(map_rows, unit["pos"])
			hide_terrain_ok = not ht.is_empty() and String(ht["name"]) == "森林"
		if hide_terrain_ok:
			var nearest_hide_dist := 9999
			var foe_can_attack := false
			for e in units:
				if e["team"] != unit["team"] and int(e["hp"]) > 0:
					var hd := manhattan(unit["pos"], e["pos"])
					nearest_hide_dist = mini(nearest_hide_dist, hd)
					if hd >= int(e["min_range"]) and hd <= int(e["max_range"]):
						foe_can_attack = true
			if nearest_hide_dist <= 5 and (int(unit["hp"]) * 5 <= int(unit.get("max_hp", unit["hp"])) * 3 or foe_can_attack):
				return {"skill": "forest_hide", "target": unit, "target_pos": unit["pos"]}
	# 獵場：未標記（或剩<=1回合）敵人至少2名、我方至少2人可集火才放
	# （全場標記＋地形自由；MP42 高於遊俠基礎30，未堆MP不會觸發，同城牆尺度問題）
	if "hunting_ground" in skills and can_afford(unit, "hunting_ground"):
		var unmarked := 0
		for u in hunting_ground_foes(unit, units):
			if int(u.get("marked_turns", 0)) <= 1:
				unmarked += 1
		if unmarked >= 2 and team_units(unit, units).size() >= 2:
			return {"skill": "hunting_ground", "target": unit, "target_pos": unit["pos"]}
	# 標記：打不到（距離4，普通射程外）或高防目標、且不是殘血可斬殺時標記，
	# 讓隊友集火吃+3；已標記剩>1回合不重複，單人無隊友可集火不用。
	if "mark" in skills and can_afford(unit, "mark"):
		var ally_n := 0
		for a in units:
			if a["team"] == unit["team"] and int(a["hp"]) > 0:
				ally_n += 1
		if ally_n >= 2:
			var best_mark: Dictionary = {}
			var best_mark_score := 0
			for tgt in skill_targets(map_rows, unit, units, "mark", walls, frozen, traps):
				if int(tgt.get("marked_turns", 0)) > 1:
					continue
				var d := manhattan(unit["pos"], tgt["pos"])
				var can_normal_hit := d >= int(unit["min_range"]) and d <= int(unit["max_range"])
				if can_normal_hit and defense_total(map_rows, tgt, decay_zones, scorched) < 7:
					continue # 打得到又不高防，普通攻擊較划算
				if int(tgt["hp"]) <= maxi(8, damage(map_rows, unit, tgt, walls, decay_zones, scorched)):
					continue # 殘血留給斬殺，不浪費標記
				var score := int(tgt["hp"]) + defense_total(map_rows, tgt, decay_zones, scorched) * 3
				if score > best_mark_score:
					best_mark_score = score
					best_mark = {"skill": "mark", "target": tgt, "target_pos": tgt["pos"]}
			if not best_mark.is_empty():
				return best_mark
	# 陷阱：自己打不到人、敵人接近中（最近敵人3-6格）時，朝敵方向相鄰格放陷阱；
	# 已有己方陷阱在場不重複放（避免鋪滿），玩家陷阱 AI 不迴避（解讀待確認）。
	if "trap" in skills and can_afford(unit, "trap"):
		var has_own_trap := false
		for tp in traps.keys():
			if String(traps[tp].get("team", "")) == String(unit["team"]):
				has_own_trap = true
		var nearest_foe2: Dictionary = {}
		var nfd2 := 9999
		var can_hit_any := false
		for e in units:
			if e["team"] != unit["team"] and int(e["hp"]) > 0:
				var d := manhattan(unit["pos"], e["pos"])
				if d < nfd2:
					nfd2 = d
					nearest_foe2 = e
				if d >= int(unit["min_range"]) and d <= int(unit["max_range"]) and not line_blocked_by_wall(unit["pos"], e["pos"], walls) and can_be_targeted_by(map_rows, unit, e):
					can_hit_any = true
		if not has_own_trap and not can_hit_any and not nearest_foe2.is_empty() and nfd2 >= 3 and nfd2 <= 6:
			var best_trap_pos := Vector2i(-999, -999)
			var best_trap_dist := 9999
			for cell in trap_tiles(map_rows, unit, units, walls, frozen, traps):
				var cd := manhattan(cell, nearest_foe2["pos"])
				if cd < best_trap_dist:
					best_trap_dist = cd
					best_trap_pos = cell
			if best_trap_pos.x > -900 and best_trap_dist < nfd2:
				return {"skill": "trap", "target": unit, "target_pos": best_trap_pos}
	# 雷鏈：有跳躍目標（兩名總傷害）或主目標站水面／冰面導電+50% 或能擊殺時使用，
	# 選總傷害最高的主目標；單名乾燥目標普通攻擊同傷不浪費MP。
	if "lightning_chain" in skills and can_afford(unit, "lightning_chain"):
		var best_lc: Dictionary = {}
		var best_lc_score := 0
		for u in skill_targets(map_rows, unit, units, "lightning_chain", walls, frozen, traps):
			var eff := coverer_of(u)
			if eff.is_empty():
				eff = u
			var dmg := skill_damage(map_rows, unit, eff, "lightning_chain", walls, decay_zones, scorched, frozen)
			var score := mini(dmg, int(eff["hp"])) + (120 if dmg >= int(eff["hp"]) and not has_shield(eff) else 0)
			var chain_u := lightning_chain_target(unit, u, units)
			if not chain_u.is_empty():
				var ceff := coverer_of(chain_u)
				if ceff.is_empty():
					ceff = chain_u
				var cdmg := skill_damage(map_rows, unit, ceff, "lightning_chain", walls, decay_zones, scorched, frozen, true)
				score += mini(cdmg, int(ceff["hp"])) + (120 if cdmg >= int(ceff["hp"]) and not has_shield(ceff) else 0)
			if (not chain_u.is_empty() or lightning_wet(map_rows, u, frozen) or dmg >= int(eff["hp"])) and score > best_lc_score:
				best_lc_score = score
				best_lc = u
		if not best_lc.is_empty():
			return {"skill": "lightning_chain", "target": best_lc, "target_pos": best_lc["pos"]}
	# 火花：射程1-2敵人站在草地／森林格時使用（低傷害＋點燃其腳下，燃燒tick追加）；
	# 敵人站平地時普通攻擊傷害較高，不浪費MP；AI 不為點燃空地單獨施放（同爆裂箭）
	if "fire_spark" in skills and can_afford(unit, "fire_spark"):
		for u in skill_targets(map_rows, unit, units, "fire_spark", walls):
			var t := terrain_at(map_rows, u["pos"])
			if not t.is_empty() and String(t["name"]) in ["草地", "森林"]:
				return {"skill": "fire_spark", "target": unit, "target_pos": u["pos"]}
	# 土牆：自己HP<=40%、最近敵人在2-4格時，在朝敵方向相鄰格築牆擋路爭取喘息
	# （只擋移動，敵人仍可繞路／遠程射擊；MP18，法師基礎40放得出）。
	# 築牆格須為可選空格（敵人站的格築不了，距離2時朝敵相鄰格為空格）。
	if "earth_wall" in skills and can_afford(unit, "earth_wall") and int(unit["hp"]) * 5 <= int(unit.get("max_hp", unit["hp"])) * 2:
		var nearest_foe: Dictionary = {}
		var nfd := 9999
		for e in units:
			if e["team"] != unit["team"] and int(e["hp"]) > 0:
				var d := manhattan(unit["pos"], e["pos"])
				if d < nfd:
					nfd = d
					nearest_foe = e
		if not nearest_foe.is_empty() and nfd >= 2 and nfd <= 4 and int(nearest_foe["max_range"]) <= 1: # 土牆擋不住遠程射擊，對遠攻敵人不用
			var delta: Vector2i = nearest_foe["pos"] - unit["pos"]
			var dir := Vector2i(signi(delta.x), 0) if absi(delta.x) >= absi(delta.y) else Vector2i(0, signi(delta.y))
			var cell: Vector2i = unit["pos"] + dir
			if cell in earth_wall_tiles(map_rows, unit, units, walls):
				return {"skill": "earth_wall", "target": unit, "target_pos": cell}
	# 冰錐：距離2未緩速的近戰敵人（下回合要貼上來打）時緩速拖住；貼身敵人緩速也擋不住其攻擊不用；
	# 敵人已緩速、或遠攻敵人（緩速不影響其射擊）不用，普通攻擊傷害較高。
	# AI 不為凍結空水面單獨施放（同火花不點空地）。
	if "ice_cone" in skills and can_afford(unit, "ice_cone"):
		for u in skill_targets(map_rows, unit, units, "ice_cone", walls, frozen):
			if manhattan(unit["pos"], u["pos"]) == 2 and slow_amount(u) < ICE_SLOW and int(u["max_range"]) <= 1 and int(u["hp"]) > skill_damage(map_rows, unit, u, "ice_cone", walls, decay_zones, scorched):
				return {"skill": "ice_cone", "target": unit, "target_pos": u["pos"]}
	# 血怒：HP<=60%、尚未啟動、且目前打不到敵人（施放佔行動）時先開，之後兩回合攻擊吃加成
	if "blood_rage" in skills and can_afford(unit, "blood_rage") and not is_blood_raging(unit):
		if int(unit["hp"]) * 5 <= int(unit.get("max_hp", unit["hp"])) * 3:
			var can_hit := false
			var foe_near := false
			for u in units:
				if u["team"] != unit["team"] and int(u["hp"]) > 0:
					var d := manhattan(unit["pos"], u["pos"])
					if d <= 6:
						foe_near = true
					if d >= int(unit["min_range"]) and d <= int(unit["max_range"]) and can_be_targeted_by(map_rows, unit, u):
						can_hit = true
			if foe_near and not can_hit:
				return {"skill": "blood_rage", "target": unit, "target_pos": unit["pos"]}
	# 範圍治療：選十字內受傷友軍總回復最高的中心；至少2名受傷或單名重傷（HP<=50%）才用
	if "cross_heal" in skills and can_afford(unit, "cross_heal"):
		var best_heal_center := Vector2i(-999, -999)
		var best_heal_score := 0
		for center in cross_heal_center_tiles(map_rows, unit, units):
			var targets_h := cross_heal_units(map_rows, unit, units, center)
			var score_h := 0
			var badly := false
			for u in targets_h:
				score_h += mini(heal_received(u, skill_heal_amount(unit, "cross_heal")), int(u["max_hp"]) - int(u["hp"]))
				if int(u["hp"]) * 2 <= int(u["max_hp"]):
					badly = true
			if (targets_h.size() >= 2 or badly) and score_h > best_heal_score:
				best_heal_score = score_h
				best_heal_center = center
		if best_heal_center.x > -900:
			return {"skill": "cross_heal", "target": unit, "target_pos": best_heal_center}
	# 突刺：單方向直線2格有2名敵人或能擊殺隔格敵人時用（只打該方向）
	if "thrust" in skills and can_afford(unit, "thrust"):
		var best_thrust_dir := Vector2i(-999, -999)
		var best_thrust_score := 0
		for dir in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var foes_t := thrust_units(map_rows, unit, units, unit["pos"] + dir, walls)
			var score_t := 0
			var kills_t := 0
			var far_t := false
			for u in foes_t:
				var eff := coverer_of(u)
				if eff.is_empty():
					eff = u
				var dmg_t := skill_damage(map_rows, unit, eff, "thrust", walls, decay_zones, scorched)
				score_t += mini(dmg_t, int(eff["hp"]))
				if dmg_t >= int(eff["hp"]):
					kills_t += 1
					score_t += 12
				if manhattan(unit["pos"], u["pos"]) == 2:
					far_t = true
			if (foes_t.size() >= 2 or (far_t and kills_t >= 1)) and score_t > best_thrust_score:
				best_thrust_score = score_t
				best_thrust_dir = unit["pos"] + dir
		if best_thrust_dir.x > -900:
			return {"skill": "thrust", "target": unit, "target_pos": best_thrust_dir}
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
