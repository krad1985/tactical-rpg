class_name Data
extends RefCounted
## 資料層：職業／技能目錄（63）／道具目錄（60）／整裝與城鎮規則。純邏輯可測試。
## 數值方向依 DESIGN/SKILLS/ITEMS（HP 極致1500、MP 法師極致1000、MP每回合回復10%），
## 原型戰鬥數值等比縮小（技能 MP 約原值/10、道具加成約/10），規則不縮水。

const BRANCHES := ["近戰", "遠攻", "輔助"]

# 經驗經濟【已定】：遞增曲線，每級需求=1000+200×(等級-1)，到16級總36000；
# 獎勵隨輪次放大（主戰3250/4875/6500/8125/決賽9750）；只有上場者得戰鬥經驗
# 平均練6人者第四章城鎮一兩次訓練達16級開七階，可整裝並外出試招；專練3人決賽前約19級
const EXP_TUTORIAL := 1625

# 職業：技能格/道具格合計10；stats 為原型戰鬥尺度
const JOBS := {
	"重裝": {"branch": "近戰", "skill_slots": 4, "item_slots": 6, "hp": 34, "atk": 9, "def": 9, "move": 4, "rmin": 1, "rmax": 1, "mp": 24, "healer": false, "color": Color(0.20, 0.65, 0.75)},
	"狂戰": {"branch": "近戰", "skill_slots": 6, "item_slots": 4, "hp": 28, "atk": 13, "def": 4, "move": 5, "rmin": 1, "rmax": 1, "mp": 24, "healer": false, "color": Color(0.85, 0.45, 0.20)},
	"劍士": {"branch": "近戰", "skill_slots": 5, "item_slots": 5, "hp": 26, "atk": 11, "def": 5, "move": 5, "rmin": 1, "rmax": 1, "mp": 30, "healer": false, "color": Color(0.25, 0.45, 0.95)},
	"弓手": {"branch": "遠攻", "skill_slots": 3, "item_slots": 7, "hp": 20, "atk": 10, "def": 3, "move": 5, "rmin": 2, "rmax": 3, "mp": 24, "healer": false, "color": Color(0.35, 0.75, 0.40)},
	"元素法師": {"branch": "遠攻", "skill_slots": 7, "item_slots": 3, "hp": 18, "atk": 12, "def": 2, "move": 4, "rmin": 1, "rmax": 2, "mp": 40, "healer": false, "color": Color(0.60, 0.35, 0.90)},
	"遊俠": {"branch": "遠攻", "skill_slots": 7, "item_slots": 3, "hp": 20, "atk": 10, "def": 3, "move": 6, "rmin": 2, "rmax": 3, "mp": 30, "healer": false, "color": Color(0.30, 0.70, 0.55)},
	"治療師": {"branch": "輔助", "skill_slots": 6, "item_slots": 4, "hp": 20, "atk": 8, "def": 3, "move": 5, "rmin": 1, "rmax": 2, "mp": 40, "healer": true, "color": Color(0.95, 0.85, 0.35)},
	"祝福者": {"branch": "輔助", "skill_slots": 7, "item_slots": 3, "hp": 20, "atk": 7, "def": 3, "move": 5, "rmin": 1, "rmax": 2, "mp": 36, "healer": false, "color": Color(0.95, 0.65, 0.30)},
	"詛咒師": {"branch": "輔助", "skill_slots": 7, "item_slots": 3, "hp": 20, "atk": 9, "def": 3, "move": 5, "rmin": 1, "rmax": 3, "mp": 36, "healer": false, "color": Color(0.45, 0.30, 0.60)},
}

# 每職業七階技能 [名稱, MP(原尺度)]，依 SKILLS.md；1-2階通用、3-7階專精
const JOB_SKILLS := {
	"重裝": [["盾擊", 40], ["守勢", 60], ["挑釁", 90], ["掩護", 120], ["鐵壁推進", 170], ["不動如山", 240], ["城牆", 380]],
	"狂戰": [["怒吼", 40], ["捨身擊", 70], ["跳劈", 110], ["旋風斬", 150], ["血怒", 200], ["擒抱投擲", 260], ["修羅場", 400]],
	"劍士": [["突刺", 45], ["側步", 65], ["破甲斬", 100], ["燕返", 140], ["疾風連斬", 190], ["劍氣", 260], ["無想劍", 390]],
	"弓手": [["瞄準", 40], ["拋射", 60], ["釘足箭", 80], ["連珠箭", 110], ["爆裂箭", 150], ["貫穿箭", 210], ["天雨箭", 320]],
	"元素法師": [["火花", 50], ["冰錐", 80], ["雷鏈", 130], ["土牆", 180], ["烈焰十字", 260], ["暴風雪", 380], ["隕石", 620]],
	"遊俠": [["疾走", 40], ["標記", 60], ["退射", 90], ["陷阱", 130], ["林間隱匿", 180], ["牽制射擊", 260], ["獵場", 420]],
	"治療師": [["初階治療", 50], ["淨化", 70], ["治療", 120], ["庇護", 170], ["範圍治療", 250], ["蘇生", 360], ["聖光領域", 580]],
	"祝福者": [["鼓舞", 45], ["疾風祝福", 70], ["鐵壁祝福", 110], ["連鎖祝福", 170], ["回魔之歌", 220], ["再行動", 340], ["英雄史詩", 560]],
	"詛咒師": [["弱化", 50], ["緩速咒", 75], ["毒霧", 130], ["封魔", 180], ["混亂", 260], ["衰弱領域", 360], ["命運逆轉", 570]],
}
# 已實作代表技能 id 對照（其餘技能本階段只進目錄/整裝，戰鬥效果待後續階段）
const IMPLEMENTED := {
	"重裝_1": "shield_bash", "重裝_3": "taunt", "劍士_1": "thrust",
	"弓手_2": "lob", "弓手_3": "pin_arrow",
	"治療師_1": "minor_heal", "治療師_3": "heal", "治療師_5": "cross_heal",
}

static func skill_id(job: String, tier: int) -> String:
	return "%s_%d" % [job, tier]

static func skill_catalog() -> Array:
	var out: Array = []
	for job in JOB_SKILLS.keys():
		for i in range(7):
			var e: Array = JOB_SKILLS[job][i]
			var id := skill_id(job, i + 1)
			out.append({"id": id, "name": e[0], "job": job, "tier": i + 1, "mp_full": e[1], "mp": maxi(2, int(round(e[1] / 10.0))), "implemented": IMPLEMENTED.get(id, "")})
	return out

static func skill_by_id(id: String) -> Dictionary:
	for s in skill_catalog():
		if s["id"] == id:
			return s
	return {}

## 等級解鎖階級：1-2階1級、3階4級、4階7級、5階10級、6階13級、7階16級
static func tier_unlock_level(tier: int) -> int:
	return 1 if tier <= 2 else 1 + (tier - 2) * 3

## 升到下一級所需經驗（遞增曲線）
static func exp_required(level: int) -> int:
	return 1000 + 200 * maxi(0, level - 1)

## 達到某等級的累計經驗（Lv16=36000）
static func total_exp_for_level(level: int) -> int:
	var total := 0
	for lv in range(1, maxi(1, level)):
		total += exp_required(lv)
	return total

static func level_from_exp(exp_val: int) -> int:
	var lv := 1
	var rest := maxi(0, exp_val)
	while rest >= exp_required(lv):
		rest -= exp_required(lv)
		lv += 1
	return lv

## 距下一級還差多少經驗
static func exp_to_next(member: Dictionary) -> int:
	return total_exp_for_level(int(member["level"]) + 1) - int(member["exp"])

## 主戰鬥經驗依輪次（round_idx 0..4，決賽9750；平均練6人第四章開七階）
static func main_exp(round_idx: int) -> int:
	return 3250 + 1625 * clampi(round_idx, 0, 4)

## 訓練經驗池＝當輪主戰經驗；自選人數分配（人少每人多、總量略增鼓勵多人）
## 1人100%、2人每人65%、3人50%、4人42%、5人36%、6人32%，7人以上每人再遞減2%（下限20%）
static func train_pool_exp(round_idx: int) -> int:
	return main_exp(round_idx)

static func train_share(count: int) -> float:
	match count:
		1: return 1.0
		2: return 0.65
		3: return 0.50
		4: return 0.42
		5: return 0.36
		6: return 0.32
		_: return maxf(0.20, 0.32 - 0.02 * float(maxi(0, count - 6))) if count > 6 else 0.0

static func train_exp(round_idx: int, count: int) -> int:
	return int(round(float(train_pool_exp(round_idx)) * train_share(count)))

## 外出為當輪主戰五成二
static func outside_exp(round_idx: int) -> int:
	return int(round(main_exp(round_idx) * 0.52))

static func battle_exp(kind: String, round_idx: int = 0) -> int:
	return EXP_TUTORIAL if kind == "tutorial" else (main_exp(round_idx) if kind == "main" else outside_exp(round_idx))

## 追趕加成：低於隊伍平均等級者，訓練與外出經驗×1.5（神殿轉移另可補一部分）
static func party_avg_level(party: Array) -> float:
	if party.is_empty():
		return 1.0
	var total := 0
	for m in party:
		total += int(m["level"])
	return float(total) / float(party.size())

static func has_catchup(member: Dictionary, party: Array) -> bool:
	return float(int(member["level"])) < party_avg_level(party)

static func catchup_amount(member: Dictionary, party: Array, base: int) -> int:
	return int(round(float(base) * 1.5)) if has_catchup(member, party) else base

## 目前等級已解鎖的最高技能階級
static func unlocked_tier(level: int) -> int:
	var tier := 2
	for t in range(3, 8):
		if level >= tier_unlock_level(t):
			tier = t
	return tier

## 訓練預覽：練完等級、新開階級（0=無）、距下一級
static func training_preview(member: Dictionary, amount: int) -> Dictionary:
	var new_exp := int(member["exp"]) + amount
	var new_level := level_from_exp(new_exp)
	var old_tier := unlocked_tier(int(member["level"]))
	var new_tier := unlocked_tier(new_level)
	return {"level": new_level, "new_tier": new_tier if new_tier > old_tier else 0, "exp": new_exp, "to_next": total_exp_for_level(new_level + 1) - new_exp}

## 神殿轉移所得：來源80%與「來源-一級需求（隨來源等級）」取較大者，損失上限約一級
static func temple_gain(source_exp: int) -> int:
	var e := maxi(0, source_exp)
	var cap := exp_required(level_from_exp(e))
	return mini(e, maxi(int(floor(e * 0.8)), e - cap))

## 可否裝備技能：格數、通用/專精、等級解鎖、不可重複
static func can_equip_skill(member: Dictionary, skill: Dictionary) -> String:
	if skill["id"] in member["skills"]:
		return "已裝備"
	if member["skills"].size() >= int(JOBS[member["job"]]["skill_slots"]):
		return "技能格已滿"
	if int(skill["tier"]) >= 3 and skill["job"] != member["job"]:
		return "專精技能限本職業"
	if int(member["level"]) < tier_unlock_level(int(skill["tier"])):
		return "需 %d 級解鎖" % tier_unlock_level(int(skill["tier"]))
	return ""

## 可轉職業：支線內；洛恩三系
static func allowed_jobs(member: Dictionary) -> Array:
	var out: Array = []
	for job in JOBS.keys():
		if member["name"] == "洛恩" or JOBS[job]["branch"] == member["branch"]:
			out.append(job)
	return out

# 道具目錄 60 種：[id, 名稱, kind(weapon/armor/special/tool), 限制支線(全=不限), 掉落池階, 效果(原型尺度)]
const ITEMS := [
	["iron_sword", "鐵劍", "weapon", "近戰", 0, {"atk": 3}],
	["steel_sword", "鋼劍", "weapon", "近戰", 2, {"atk": 6}],
	["mithril_sword", "秘銀劍", "weapon", "近戰", 4, {"atk": 11}],
	["battle_axe", "戰斧", "weapon", "近戰", 2, {"atk": 8, "move": -1}],
	["wood_shield", "木盾", "weapon", "近戰", 0, {"def": 3}],
	["iron_shield", "鐵盾", "weapon", "近戰", 3, {"def": 6}],
	["hunting_bow", "獵弓", "weapon", "遠攻", 0, {"atk": 3}],
	["long_bow", "長弓", "weapon", "遠攻", 3, {"atk": 6}],
	["elf_bow", "精靈弓", "weapon", "遠攻", 4, {"atk": 9, "rmax": 1}],
	["apprentice_staff", "學徒法杖", "weapon", "遠攻", 0, {"atk": 3}],
	["element_staff", "元素法杖", "weapon", "遠攻", 3, {"atk": 8}],
	["star_staff", "星辰法杖", "weapon", "遠攻", 5, {"atk": 12, "mp": 15}],
	["apprentice_heal_staff", "學徒治療杖", "weapon", "輔助", 0, {"atk": 3}],
	["holy_heal_staff", "聖光治療杖", "weapon", "輔助", 3, {"atk": 8}],
	["life_staff", "生命之杖", "weapon", "輔助", 5, {"atk": 12, "mp": 10}],
	["bless_talisman", "祝福符", "weapon", "輔助", 2, {"atk": 2}],
	["curse_talisman", "詛咒符", "weapon", "輔助", 2, {"atk": 2}],
	["purify_talisman", "淨化符", "weapon", "輔助", 4, {"atk": 2}],
	["cloth", "布衣", "armor", "全", 0, {"hp": 6}],
	["silk_robe", "絲綢長袍", "armor", "全", 2, {"hp": 9, "mp": 8}],
	["leather", "皮甲", "armor", "全", 0, {"hp": 9}],
	["hard_leather", "硬皮甲", "armor", "全", 3, {"hp": 14, "def": 2}],
	["travel_cloak", "旅行斗篷", "armor", "全", 2, {"hp": 12}],
	["amulet", "護身符", "armor", "全", 2, {"hp": 8, "mp": 8}],
	["royal_badge", "王家徽章", "armor", "全", 5, {"hp": 18, "def": 2, "mp": 8}],
	["shadow_cloth", "影行衣", "armor", "全", 4, {"hp": 9}],
	["chainmail", "鎖子甲", "armor", "近戰", 2, {"hp": 15, "def": 2}],
	["scale_mail", "鱗甲", "armor", "近戰", 3, {"hp": 20, "def": 3}],
	["plate", "板甲", "armor", "近戰", 4, {"hp": 26, "def": 3, "move": -1}],
	["knight_armor", "騎士鎧", "armor", "近戰", 5, {"hp": 35, "def": 5, "move": -1}],
	["magic_spring", "神奇泉水", "special", "全", 2, {"hp": 7}],
	["mana_stone", "魔力石", "special", "全", 2, {"mp": 7}],
	["poison_arrow", "毒箭", "special", "遠攻", 2, {"atk": 1}],
	["pierce_arrow", "破甲箭", "special", "遠攻", 3, {"atk": 2}],
	["fire_arrow", "火焰箭", "special", "遠攻", 4, {"atk": 2}],
	["wind_boots", "疾風靴", "special", "全", 2, {"move": 1}],
	["thorn_armor", "荊棘甲", "special", "全", 3, {"hp": 8}],
	["vampire_fang", "吸血鬼牙", "special", "全", 4, {"atk": 1}],
	["calm_heart", "沉靜之心", "special", "全", 4, {"mp": 5}],
	["phoenix_feather", "鳳凰羽毛", "special", "全", 5, {"hp": 5}],
	["clear_spring", "清泉瓶", "special", "全", 1, {"hp": 4}],
	["dim_mana_stone", "微光魔石", "special", "全", 1, {"mp": 4}],
	["far_sight_lens", "遠望鏡", "special", "全", 2, {"atk": 1}],
	["scope", "瞄準鏡", "special", "遠攻", 3, {"atk": 3, "rmax": 1}],
	["earth_heart", "大地之心", "special", "全", 4, {"hp": 6}],
	["wind_wings", "風行羽翼", "special", "全", 5, {"move": 1}],
	["trap_tool", "陷阱工具", "tool", "全", 1, {}],
	["smoke_tool", "煙霧工具", "tool", "全", 2, {}],
	["rope", "繩索", "tool", "全", 2, {}],
	["barricade_tool", "路障工具", "tool", "全", 3, {}],
	["fire_oil", "火油瓶", "tool", "全", 3, {}],
	["freeze_device", "冰凍裝置", "tool", "全", 4, {}],
	["heal_totem", "治療圖騰", "tool", "全", 4, {}],
	["teleport_stone", "傳送石", "tool", "全", 5, {}],
	["small_heal_totem", "小型治療圖騰", "tool", "全", 2, {}],
	["scout_post", "偵查哨塔", "tool", "全", 2, {}],
	["heavy_trap_tool", "強化陷阱工具", "tool", "全", 4, {}],
	["dense_fog_device", "濃霧裝置", "tool", "全", 4, {}],
	["grapple_hook", "鉤索", "tool", "全", 4, {}],
	["terrain_anchor", "地形固定錨", "tool", "全", 5, {}],
]
const BASIC_ITEMS := ["iron_sword", "wood_shield", "hunting_bow", "apprentice_staff", "apprentice_heal_staff", "cloth", "leather"]

## 道具與技能效果重複原則【已定】：非專精者裝備得類似效果使用權；
## 專精職業裝備不另開行動、不重複生效，改大幅加強原技能（幅度草案待平衡，見 ITEMS.md）
const ITEM_NOTES := {
	"trap_tool": "非遊俠：佈置陷阱（120傷＋緩速）。遊俠：不另開行動，「陷阱」傷害+50%、定身2回合",
	"heavy_trap_tool": "非遊俠：佈置強化陷阱（200傷＋移動歸零）。遊俠：「陷阱」傷害+100%、定身2回合、持續+1回合",
	"poison_arrow": "攻擊附毒（每回合40傷、3回合）；弓手／遊俠裝備加強為60傷、4回合，法師只基本附毒",
	"small_heal_totem": "非治療師：放置圖騰，相鄰友軍每回合回復30。治療師：範圍治療回復量+30%",
	"heal_totem": "非治療師：放置圖騰，範圍內友軍每回合回復50。治療師：範圍治療+60%、聖光領域持續+1回合",
	"barricade_tool": "非專精：放置路障。法師／重裝：土牆／城牆持續+1回合，城牆寬度3→5格（可選直向／橫向，後方友軍遠程傷害減半）",
	"fire_oil": "非專精：點燃一格草地（燃燒3回合；森林只燒命中格1回合）。法師：火系技能傷害+30%、燃燒地形持續+1回合",
	"freeze_device": "非專精：凍結水面／一格地面。法師：冰系技能傷害+30%、凍結地形持續+1回合",
	"rope": "非狂戰：將一名敵人拉近2格。狂戰：「擒抱投擲」距離3→4格、傷害+50%",
	"grapple_hook": "非狂戰：將一名敵人拉近3格。狂戰：「擒抱投擲」距離3→5格、傷害+100%",
	"smoke_tool": "非遊俠：施放煙霧（敵人命中下降）。遊俠：「林間隱匿」不限森林格",
	"dense_fog_device": "非遊俠：施放濃霧（不可被遠程普通攻擊選為目標）。遊俠：「林間隱匿」不限森林格，被打破後可再觸發一次",
}

static func item_by_id(id: String) -> Dictionary:
	for e in ITEMS:
		if e[0] == id:
			return {"id": e[0], "name": e[1], "kind": e[2], "limit": e[3], "pool": e[4], "fx": e[5], "basic": id in BASIC_ITEMS, "note": ITEM_NOTES.get(id, "")}
	return {}

## 可否裝備道具：格數、支線限制（依當下職業支線）、一武一防、同種一人一件、持有量
static func can_equip_item(member: Dictionary, item: Dictionary, inventory: Dictionary, party: Array) -> String:
	if item["id"] in member["items"]:
		return "已裝備"
	if member["items"].size() >= int(JOBS[member["job"]]["item_slots"]):
		return "道具格已滿"
	var job_branch: String = JOBS[member["job"]]["branch"]
	if item["limit"] != "全" and item["limit"] != job_branch:
		return "限%s支線" % item["limit"]
	for iid in member["items"]:
		var other := item_by_id(iid)
		if item["kind"] == "weapon" and other["kind"] == "weapon":
			return "已裝武器（一武一防）"
		if item["kind"] == "armor" and other["kind"] == "armor":
			return "已裝防具（一武一防）"
	if not item["basic"]:
		var owned := int(inventory.get(item["id"], 0))
		var equipped_count := 0
		for m in party:
			if item["id"] in m["items"]:
				equipped_count += 1
		if equipped_count >= owned:
			return "持有量不足"
	return ""

## 轉職後清理不合法裝備：專精技能（非本職業3階+）與支線不符道具卸下；格數超限從尾端卸下
static func cleanup_loadout(member: Dictionary) -> void:
	var kept_skills: Array = []
	for sid in member["skills"]:
		var s := skill_by_id(sid)
		if int(s["tier"]) >= 3 and s["job"] != member["job"]:
			continue
		kept_skills.append(sid)
	member["skills"] = kept_skills.slice(0, int(JOBS[member["job"]]["skill_slots"]))
	var job_branch: String = JOBS[member["job"]]["branch"]
	var kept_items: Array = []
	var has_weapon := false
	var has_armor := false
	for iid in member["items"]:
		var it := item_by_id(iid)
		if it["limit"] != "全" and it["limit"] != job_branch:
			continue
		if it["kind"] == "weapon" and has_weapon:
			continue
		if it["kind"] == "armor" and has_armor:
			continue
		if it["kind"] == "weapon":
			has_weapon = true
		if it["kind"] == "armor":
			has_armor = true
		kept_items.append(iid)
	member["items"] = kept_items.slice(0, int(JOBS[member["job"]]["item_slots"]))

## 神殿經驗轉移：目標得來源80%、損失上限約一級需求（加在自身經驗上），來源回初始（exp0/1級）
static func temple_transfer(source: Dictionary, target: Dictionary) -> int:
	var gain := temple_gain(int(source["exp"]))
	target["exp"] = int(target["exp"]) + gain
	target["level"] = level_from_exp(int(target["exp"]))
	source["exp"] = 0
	source["level"] = 1
	return gain

static func gain_exp(member: Dictionary, amount: int) -> bool:
	var before: int = member["level"]
	member["exp"] = int(member["exp"]) + amount
	member["level"] = level_from_exp(int(member["exp"]))
	return int(member["level"]) > before

## 掉落規格：教學戰／主戰鬥／外出勝利全部5選3
static func drop_spec(kind: String) -> Dictionary:
	return {"choices": 5, "picks": 3}

## 章節池開放：教學戰與第1輪開放至第2章池，之後每輪開放下一章池，第4輪起全開（第5章池）
static func drop_open_pool(kind: String, round_idx: int) -> int:
	if kind == "tutorial":
		return 2
	return clampi(round_idx + 2, 2, 5)

## 掉落抽選：已開放池（pool<=open_pool）、非基礎、持有未滿2件、不重複；
## 優先未持有種類（先把候選填滿未持有者，不足才補持有1件者），讓集滿60種各1件在一輪內可能
static func draw_drops(rng: RandomNumberGenerator, inventory: Dictionary, open_pool: int, count: int = 5) -> Array:
	var unowned: Array = []
	var owned_one: Array = []
	for e in ITEMS:
		if int(e[4]) == 0 or int(e[4]) > open_pool:
			continue
		var owned := int(inventory.get(e[0], 0))
		if owned >= 2:
			continue
		if owned == 0:
			unowned.append(e[0])
		else:
			owned_one.append(e[0])
	# Fisher-Yates 洗牌（用傳入 rng，測試可重現）
	for arr in [unowned, owned_one]:
		for i in range(arr.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var tmp = arr[i]
			arr[i] = arr[j]
			arr[j] = tmp
	var ranked: Array = unowned + owned_one
	return ranked.slice(0, mini(count, ranked.size()))

## 已收集種類數：非基礎以持有量計；基礎裝備由起始／招募自帶，視為已收集（不進掉落池）
static func collected_kinds(inventory: Dictionary) -> int:
	var n := 0
	for e in ITEMS:
		if e[0] in BASIC_ITEMS or int(inventory.get(e[0], 0)) >= 1:
			n += 1
	return n

## 城鎮招募：選支線隨機一位（排除已在隊伍者）；無候選回傳空
static func draw_recruit(rng: RandomNumberGenerator, branch: String, party_names: Array) -> Dictionary:
	var pool: Array = []
	for c in Flow.RECRUIT_POOL:
		if c["branch"] == branch and c["name"] not in party_names:
			pool.append(c)
	if pool.is_empty():
		return {}
	return pool[rng.randi_range(0, pool.size() - 1)]

## 建立隊員（持久資料）：等級/經驗/技能/道具/目前HP
static func make_member(base: Dictionary) -> Dictionary:
	var m := {"name": base["name"], "branch": base["branch"], "job": base["job"], "bg": base["bg"], "level": 1, "exp": 0, "skills": [], "items": [], "cur_hp": -1}
	# 起始技能：本職業1、2階（通用）；原團隊代表技能在 main 另行覆寫
	m["skills"] = [skill_id(base["job"], 1), skill_id(base["job"], 2)]
	# 起始道具：依支線基礎武器＋防具（低階不計持有上限）
	match base["branch"]:
		"近戰":
			m["items"] = ["iron_sword" if base["job"] != "重裝" else "wood_shield", "leather"]
		"遠攻":
			m["items"] = ["hunting_bow" if base["job"] == "弓手" else "apprentice_staff", "cloth"]
		"輔助":
			m["items"] = ["apprentice_heal_staff", "cloth"]
	return m

## 隊員戰鬥數值（職業基礎＋等級＋道具加成）
static func member_stats(member: Dictionary) -> Dictionary:
	var j: Dictionary = JOBS[member["job"]]
	var st := {"hp": int(j["hp"]) + (int(member["level"]) - 1) * 2, "atk": int(j["atk"]) + (int(member["level"]) - 1) / 2, "def": int(j["def"]), "move": int(j["move"]), "rmin": int(j["rmin"]), "rmax": int(j["rmax"]), "mp": int(j["mp"]), "healer": j["healer"], "color": j["color"]}
	for iid in member["items"]:
		var fx: Dictionary = item_by_id(iid)["fx"]
		for k in fx.keys():
			st[k] = int(st[k]) + int(fx[k])
	st["move"] = maxi(1, int(st["move"]))
	return st
