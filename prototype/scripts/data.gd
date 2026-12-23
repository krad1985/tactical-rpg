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

# 職業：技能格/道具格合計10（特殊職業12）；stats 為原型戰鬥尺度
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
	# 特殊職業（特殊人才專屬，12格；技能樹沿用對應職業，見 SPECIAL_SKILL_JOBS）
	"劍聖": {"branch": "近戰", "skill_slots": 6, "item_slots": 6, "hp": 28, "atk": 12, "def": 6, "move": 5, "rmin": 1, "rmax": 1, "mp": 34, "healer": false, "color": Color(0.35, 0.55, 0.45)},
	"聖女": {"branch": "輔助", "skill_slots": 8, "item_slots": 4, "hp": 22, "atk": 9, "def": 4, "move": 5, "rmin": 1, "rmax": 2, "mp": 44, "healer": true, "color": Color(0.98, 0.92, 0.70)},
	"大魔導": {"branch": "遠攻", "skill_slots": 8, "item_slots": 4, "hp": 20, "atk": 13, "def": 3, "move": 4, "rmin": 1, "rmax": 2, "mp": 46, "healer": false, "color": Color(0.50, 0.40, 0.70)},
}

# 特殊職業可裝的專精技能樹：劍聖沿用劍士、聖女治療＋祝福兼備、大魔導沿用元素法師
const SPECIAL_SKILL_JOBS := {"劍聖": ["劍士"], "聖女": ["治療師", "祝福者"], "大魔導": ["元素法師"]}

static func is_special_job(job: String) -> bool:
	return job in SPECIAL_SKILL_JOBS

## 該職業可裝 3–7 階專精技能的職業清單（一般職業＝自己）
static func skill_jobs_for(job: String) -> Array:
	return SPECIAL_SKILL_JOBS.get(job, [job])

## 總格數（技能＋道具，不含空間徽章加成）
static func total_slots(job: String) -> int:
	return int(JOBS[job]["skill_slots"]) + int(JOBS[job]["item_slots"])

# 每職業七階技能 [名稱, MP(原尺度)]，依 SKILLS.md；1階全職業、2階同系、3-7階本職業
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
# 已實作技能 id 對照（63/63 全部實作，2026-12-20 雷鏈／混亂完成）
const IMPLEMENTED := {
	"重裝_1": "shield_bash", "重裝_2": "stance", "重裝_3": "taunt",
	"重裝_4": "cover", "重裝_5": "iron_push", "重裝_6": "immovable", "重裝_7": "city_wall",
	"狂戰_1": "roar", "狂戰_2": "reckless_strike", "狂戰_3": "leap_strike",
	"狂戰_4": "whirlwind", "狂戰_5": "blood_rage", "狂戰_6": "grapple_throw", "狂戰_7": "asura_field",
	"劍士_1": "thrust", "劍士_2": "sidestep", "劍士_3": "armor_break", "劍士_4": "swallow_return",
	"劍士_5": "gale_combo", "劍士_6": "sword_wave", "劍士_7": "musou_blade",
	"元素法師_1": "fire_spark", "元素法師_2": "ice_cone", "元素法師_3": "lightning_chain", "元素法師_4": "earth_wall",
	"元素法師_5": "flame_cross", "元素法師_6": "blizzard", "元素法師_7": "meteor",
	"弓手_1": "aim", "弓手_2": "lob", "弓手_3": "pin_arrow", "弓手_4": "double_arrow",
	"弓手_5": "blast_arrow", "弓手_6": "pierce_arrow", "弓手_7": "rain_arrow",
	"遊俠_1": "sprint", "遊俠_2": "mark", "遊俠_3": "retreat_shot", "遊俠_4": "trap",
	"遊俠_5": "forest_hide", "遊俠_6": "suppression_shot", "遊俠_7": "hunting_ground",
	"治療師_1": "minor_heal", "治療師_2": "purify", "治療師_3": "heal",
	"治療師_4": "sanctuary", "治療師_5": "cross_heal",
	"治療師_6": "revive", "治療師_7": "holy_field",
	"祝福者_1": "inspire", "祝福者_2": "swift_blessing", "祝福者_3": "aegis_blessing",
	"祝福者_4": "chain_blessing", "祝福者_5": "mana_song", "祝福者_6": "re_action", "祝福者_7": "hero_epic",
	"詛咒師_1": "weaken", "詛咒師_2": "slow_curse", "詛咒師_3": "poison_fog",
	"詛咒師_4": "silence", "詛咒師_5": "confusion", "詛咒師_6": "decay_field", "詛咒師_7": "fate_reversal",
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

# 被動技能池【已定】：獨立於9系以外，共18種（數值/地形/觸發各6），限同系職業可裝（近戰/遠攻/輔助各6，2026-12-24）
# 解鎖1級6種、7級6種、13級6種；裝技能格，上限=技能格一半無條件進位
# fx 為原型尺度（設計尺度約x10，移動不放大）；攻擊被動+4≈設計+40，與武器同尺度
const PASSIVES := [
	{"id": "passive_atk", "name": "攻擊強化", "cat": "數值", "branch": "遠攻", "unlock": 1, "fx": {"atk": 4}, "desc": "攻擊+40。"},
	{"id": "passive_hp", "name": "體魄鍛鍊", "cat": "數值", "branch": "近戰", "unlock": 1, "fx": {"hp": 8}, "desc": "HP上限+80。"},
	{"id": "passive_forest_walk", "name": "林間行者", "cat": "地形", "branch": "遠攻", "unlock": 1, "fx": {}, "desc": "森林格移動成本視為1。"},
	{"id": "passive_grass_wind", "name": "草原之風", "cat": "地形", "branch": "遠攻", "unlock": 1, "fx": {}, "desc": "站草地格攻擊+20。"},
	{"id": "passive_kill_mp", "name": "擊殺回魔", "cat": "觸發", "branch": "遠攻", "unlock": 1, "fx": {}, "desc": "擊殺敵人回復MP上限10%。"},
	{"id": "passive_heal_up", "name": "治療增幅", "cat": "觸發", "branch": "輔助", "unlock": 1, "fx": {}, "desc": "治療量+30。"},
	{"id": "passive_mp", "name": "魔力充盈", "cat": "數值", "branch": "輔助", "unlock": 7, "fx": {"mp": 8}, "desc": "MP上限+80。"},
	{"id": "passive_def", "name": "堅韌意志", "cat": "數值", "branch": "近戰", "unlock": 7, "fx": {"def": 3}, "desc": "防禦+30。"},
	{"id": "passive_water", "name": "水畔親和", "cat": "地形", "branch": "遠攻", "unlock": 7, "fx": {}, "desc": "相鄰有水域攻擊+30。"},
	{"id": "passive_rock", "name": "岩壁掩護", "cat": "地形", "branch": "輔助", "unlock": 7, "fx": {}, "desc": "相鄰有岩石防禦+30。"},
	{"id": "passive_counter", "name": "受擊反擊", "cat": "觸發", "branch": "近戰", "unlock": 7, "fx": {}, "desc": "受擊且攻擊者在射程內時，反擊30%傷害。"},
	{"id": "passive_lowhp", "name": "低血奮戰", "cat": "觸發", "branch": "近戰", "unlock": 7, "fx": {}, "desc": "HP低於30%攻擊+40。"},
	{"id": "passive_move", "name": "疾行", "cat": "數值", "branch": "近戰", "unlock": 13, "fx": {"move": 1}, "desc": "移動+1。"},
	{"id": "passive_allround", "name": "全能修練", "cat": "數值", "branch": "輔助", "unlock": 13, "fx": {"atk": 2, "hp": 5, "mp": 5}, "desc": "攻擊+20、HP上限+50、MP上限+50。"},
	{"id": "passive_burn_resist", "name": "燃燒耐性", "cat": "地形", "branch": "輔助", "unlock": 13, "fx": {}, "desc": "站燃燒格不受燃燒傷害。"},
	{"id": "passive_terrain_free", "name": "地形適應", "cat": "地形", "branch": "遠攻", "unlock": 13, "fx": {}, "desc": "移動不受地形成本加倍影響。"},
	{"id": "passive_first_strike", "name": "首擊鋒芒", "cat": "觸發", "branch": "近戰", "unlock": 13, "fx": {}, "desc": "每場第一次攻擊傷害+40、暴擊率+20%。"},
	{"id": "passive_regen", "name": "逆境回復", "cat": "觸發", "branch": "輔助", "unlock": 13, "fx": {}, "desc": "回合開始HP低於50%回復HP上限5%。"},
]

static func is_passive(id: String) -> bool:
	return id.begins_with("passive_")

static func passive_by_id(id: String) -> Dictionary:
	for p in PASSIVES:
		if p["id"] == id:
			return p
	return {}

## 被動上限=技能格一半無條件進位（弓手2/重裝2/劍士3/狂戰治療3/法師遊俠祝福詛咒4）
static func passive_cap(job: String) -> int:
	return int(ceil(float(int(JOBS[job]["skill_slots"])) / 2.0))

static func passive_count(member: Dictionary) -> int:
	var n := 0
	for sid in member["skills"]:
		if is_passive(sid):
			n += 1
	return n

static func can_equip_passive(member: Dictionary, passive: Dictionary) -> String:
	if passive["id"] in member["skills"]:
		return "已裝備"
	if String(passive.get("branch", "")) != String(JOBS[member["job"]]["branch"]):
		return "被動限%s職業" % String(passive.get("branch", ""))
	if member["skills"].size() >= int(JOBS[member["job"]]["skill_slots"]):
		return "技能格已滿"
	if passive_count(member) >= passive_cap(member["job"]):
		return "被動已達上限（%s最多%d個）" % [member["job"], passive_cap(member["job"])]
	if int(member["level"]) < int(passive["unlock"]):
		return "需 %d 級解鎖" % int(passive["unlock"])
	return ""

# 技能一句話說明（依 SKILLS.md，整裝浮窗用）
const SKILL_DESC := {
	"重裝": ["低傷害，擊退1格；撞牆／撞單位追加傷害", "防禦提升、移動歸零，受擊反擊50%傷害，1回合", "環形2格內敵人下回合優先攻擊自己", "與相鄰隊友交換位置，替其承受下一次攻擊", "向前推進2格，沿途敵人受低傷害並被擊退", "自身與相鄰隊友防禦大升、免疫擊退／拉近，2回合", "相鄰格築直向／橫向3格城牆，2回合；擋移動與直線射擊，牆後友軍遠程傷害減半"],
	"狂戰": ["攻擊+4、防禦-3，1回合", "中傷害，自身受少量反傷", "跳到2格內空地，相鄰敵人受低傷害", "周圍所有單位受中傷害（不分敵我）", "HP越低攻擊越高（最高+6），3回合；期間治療減半", "投擲相鄰敵人至3格內空地，落點與相鄰單位受中傷害（不分敵我；繩索／鉤索加強）", "十字2格內所有單位受高傷害（不分敵我），自己HP降至1"],
	"劍士": ["直線2格低傷害，可打隔一格目標", "本回合攻擊後可再移動2格", "中傷害，目標防禦下降，2回合", "中傷害，攻擊後與目標交換位置", "連擊兩次，各低傷害；第二擊可換相鄰目標", "直線4格穿透所有單位，距離越遠傷害越低", "高傷害；擊殺回復全部MP並再行動（每場1次）"],
	"弓手": ["本回合下一次攻擊最大射程+1（普攻／單體技能）", "環形3-4格低傷害，越過障礙與單位", "低傷害，目標移動-2，1回合", "射兩箭，各低傷害；可同目標或分射兩名", "十字低傷害並點燃草地；森林只燒命中格，1回合", "直線5格穿透所有單位，中傷害，距離越遠越低", "指定3×3（射程4）中傷害（不分敵我），地形變泥濘2回合（移動成本+1）"],
	"元素法師": ["射程1-2低火傷害並點燃目標格（可點空草地／森林）；火油瓶加強：傷害+30%、燃燒+1回合", "射程1-2低冰傷害，目標移動-2，1回合（可點空水面凍成冰面3回合）；冰凍裝置加強：傷害+30%、凍結+1回合", "射程1-3中雷傷害，跳至相鄰另一敵人低傷害（只跳1次）；目標站水面／冰面傷害+50%", "2格內空格築1格土牆，2回合；只擋移動；路障工具加強：持續+1回合", "射程1-3十字中火傷害，點燃草地並沿草地擴散（森林只燒十字內，1回合）；火油瓶加強：傷害+30%、燃燒+1回合", "環形2-4低冰傷害，敵人移動-2，1回合；環內水面凍結3回合；冰凍裝置加強：傷害+30%、凍結+1回合", "指定3×3（射程4）高傷害，地形變焦土3回合（防禦加成消失）"],
	"遊俠": ["本回合移動+2（移動前施放）", "射程2-4標記敵人2回合，我方對其傷害+3", "射程2-3低傷害，攻擊後退至2格內更遠離目標的空地", "相鄰空格放陷阱2回合，敵人踩上受中傷害＋定身1回合（我方可見；陷阱工具加強）", "在森林格不可被選為目標（範圍仍波及），至攻擊為止；煙霧／濃霧加強：不限森林", "射程2-4十字低傷害，敵人移動-2，1回合（只傷敵人）", "標記所有敵人2回合（我方傷害+3），我方移動不受地形成本影響，1回合"],
	"治療師": ["射程0-2（含自己）單體低回復", "射程0-2解除1個負面狀態（依優先序；淨化符多解1個）", "射程0-2（含自己）單體中回復", "射程0-2隊友護盾吸收1次傷害，2回合（不可重複）", "射程0-2選中心，十字內我方低回復", "相鄰倒地隊友以25% HP復活，本回合不可行動", "自身3×3我方中回復＋解除負面，區域2回合"],
	"祝福者": ["射程0-2隊友攻擊+3，2回合（祝福符+1回合）", "射程0-2隊友移動+2，2回合（祝福符+1回合）", "射程0-2隊友防禦+4，2回合（祝福符+1回合）", "射程0-3選中心，十字內我方攻擊+2、防禦+2，2回合（祝福符+1回合）", "周圍2格內我方回復MP上限15%（含自己）", "射程0-2已行動隊友再行動（同回合不可連續對同一人）", "全場我方攻擊+3、防禦+4、移動+2，2回合，並解除全部負面（祝福符+1回合）"],
	"詛咒師": ["射程1-3目標攻擊下降，2回合（詛咒符+1回合）", "射程1-3目標移動下降，2回合（詛咒符+1回合）", "射程1-3十字中毒，每回合低傷害，3回合（詛咒符+1回合）", "射程1-3目標不可用技能，2回合（詛咒符+1回合）", "射程1-3目標下回合攻擊最近單位（不分敵我，只用普攻；詛咒符+1回合）", "指定3×3（射程3）敵人防禦下降，2回合，離開失效（詛咒符+1回合）", "射程1-4目標攻／防／移動增益轉為等量減益，護盾消除（詛咒符+1回合）"],
}

static func skill_description(skill: Dictionary) -> String:
	var arr: Array = SKILL_DESC.get(skill["job"], [])
	var idx := int(skill["tier"]) - 1
	return str(arr[idx]) if idx >= 0 and idx < arr.size() else ""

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

## 新周回跳過教學戰【已定】：設定預設開；僅第2周回起（ng_cycle>=1）生效，第一周回不受影響。
## 跳過不吃虧：經驗與掉落照教學戰勝利結算發放（掉落仍由玩家6選3，領完進賽程公告）。
static func should_skip_tutorial(ng_cycle: int, setting_enabled: bool) -> bool:
	return setting_enabled and ng_cycle >= 1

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

## 可否裝備技能：1階全職業、2階限同系、3階以上限本職業（特殊職業沿用技能樹）；格數、等級解鎖、不可重複
static func can_equip_skill(member: Dictionary, skill: Dictionary) -> String:
	if skill.has("cat"):
		return can_equip_passive(member, skill)
	if skill["id"] in member["skills"]:
		return "已裝備"
	if member["skills"].size() >= int(JOBS[member["job"]]["skill_slots"]):
		return "技能格已滿"
	if int(skill["tier"]) == 2 and String(JOBS[skill["job"]]["branch"]) != String(JOBS[member["job"]]["branch"]):
		return "2階技能限同系職業（%s）" % String(JOBS[skill["job"]]["branch"])
	if int(skill["tier"]) >= 3 and skill["job"] not in skill_jobs_for(member["job"]):
		return "專精技能限本職業"
	if int(member["level"]) < tier_unlock_level(int(skill["tier"])):
		return "需 %d 級解鎖" % tier_unlock_level(int(skill["tier"]))
	return ""

## 可轉職業：支線內；洛恩三系。特殊人才固定特殊職業（12格），一般人不可轉入特殊職業
static func allowed_jobs(member: Dictionary) -> Array:
	if is_special_job(member["job"]):
		return [member["job"]]
	var out: Array = []
	for job in JOBS.keys():
		if is_special_job(job):
			continue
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
	["calm_heart", "殺意之心", "special", "全", 4, {"crit": 15}],
	["phoenix_feather", "鳳凰羽毛", "special", "全", 5, {"hp": 5}],
	["clear_spring", "清泉瓶", "special", "全", 1, {"hp": 4}],
	["dim_mana_stone", "微光魔石", "special", "全", 1, {"mp": 4}],
	["far_sight_lens", "遠望鏡", "special", "全", 2, {"atk": 1, "crit": 10}],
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
	["hourglass", "時之沙漏", "special", "全", 5, {"move": 1}],
	["resonance_stone", "共鳴石", "special", "全", 2, {"mp": 5}],
	["hunter_badge", "獵人徽章", "special", "全", 2, {"atk": 2}],
	["heavy_trap_tool", "強化陷阱工具", "tool", "全", 4, {}],
	["dense_fog_device", "濃霧裝置", "tool", "全", 4, {}],
	["grapple_hook", "鉤索", "tool", "全", 4, {}],
	["lucky_dice", "決鬥手套", "special", "全", 5, {}],
]
const BASIC_ITEMS := ["iron_sword", "wood_shield", "hunting_bow", "apprentice_staff", "apprentice_heal_staff", "cloth", "leather"]

## 道具與技能效果重複原則【已定】：非專精者裝備得類似效果使用權；
## 專精職業裝備時改為加強效果（不另開行動），大幅加強原技能（幅度草案待平衡，見 ITEMS.md）
const ITEM_NOTES := {
	"trap_tool": "工具（不耗MP）：相鄰空格佈置陷阱2回合，敵人踩上固定傷害12（減防禦）＋緩速移動-2一回合。遊俠職業裝備時改為加強效果：陷阱傷害+50%、定身2回合",
	"heavy_trap_tool": "工具（不耗MP）：相鄰空格佈置強化陷阱2回合，敵人踩上固定傷害20（減防禦）＋定身1回合。遊俠職業裝備時改為加強效果：陷阱傷害+100%、定身2回合、持續+1回合",
	"poison_arrow": "攻擊附毒（每回合40傷、3回合）；弓手／遊俠職業裝備時改為加強效果：60傷、4回合",
	"heal_totem": "工具（不耗MP）：相鄰空格放置圖騰3回合，3×3內友軍每回合回復5。治療師職業裝備時改為加強效果：範圍治療+60%、聖光領域持續+1回合",
	"barricade_tool": "工具（不耗MP）：相鄰空格放置1格路障2回合，只擋移動不擋射擊。元素法師／重裝職業裝備時改為加強效果：土牆／城牆持續+1回合、城牆寬度3→5格",
	"fire_oil": "工具（不耗MP）：射程1-2點燃一格草地（燃燒3回合可疊加；森林只燒命中格1回合），無立即傷害。元素法師職業裝備時改為加強效果：火系傷害+30%、燃燒持續+1回合",
	"freeze_device": "工具（不耗MP）：射程1-2凍結水面成可走冰面／凍結一格地面（移動成本+1），3回合。元素法師職業裝備時改為加強效果：冰系傷害+30%、凍結+1回合",
	"rope": "工具（不耗MP）：射程2-4將一名敵人拉近2格（不動如山免疫）。狂戰職業裝備時改為加強效果：擒抱投擲距離3→4格、傷害+50%",
	"grapple_hook": "工具（不耗MP）：射程2-5將一名敵人拉近3格（不動如山免疫）。狂戰職業裝備時改為加強效果：擒抱投擲距離3→5格、傷害+100%",
	"smoke_tool": "工具（不耗MP）：射程1-3十字敵人攻擊-2，2回合。遊俠職業裝備時改為加強效果：林間隱匿不限森林格",
	"dense_fog_device": "工具（不耗MP）：射程0-3十字濃霧2回合，霧內單位不可被遠程普通攻擊選為目標（遠望鏡看穿）。遊俠職業裝備時改為加強效果：林間隱匿不限森林格、被打破可再觸發一次",
}

# 道具風味說明（60 種各一句，奇幻輕鬆；顯示於掉落卡名稱下與整裝 hover）
const ITEM_FLAVOR := {
	"iron_sword": "鐵匠鋪最常見的一把，砍柴切菜都不在話下。",
	"steel_sword": "鋼口磨得發亮，揮起來比鐵劍輕快許多。",
	"mithril_sword": "秘銀打造，輕得像羽毛，利得不像話。",
	"battle_axe": "沉甸甸的，劈下去的聲音很嚇人。",
	"wood_shield": "木頭做的，擋箭還行，擋火就別想了。",
	"iron_shield": "敲起來噹噹響，站在後面莫名安心。",
	"hunting_bow": "獵人進山必備，拉起來順手得很。",
	"long_bow": "弓身比人還高，射程遠得讓人羨慕。",
	"elf_bow": "精靈的手藝，弓弦撥動時像在唱歌。",
	"apprentice_staff": "學徒人手一根，頂端的水晶偶爾閃一下。",
	"element_staff": "握著它，空氣裡的元素都聽話了些。",
	"star_staff": "杖頭嵌著星光，夜裡不用點燈。",
	"apprentice_heal_staff": "溫溫的，握久了心情會平靜下來。",
	"holy_heal_staff": "聖光在杖頭流轉，傷口看了都想癒合。",
	"life_staff": "杖身還長著嫩芽，生命力旺盛得驚人。",
	"bless_talisman": "紙符上寫滿祝福，字跡意外地工整。",
	"curse_talisman": "看久了頭皮發麻，還是少盯著它。",
	"purify_talisman": "帶著淡淡的清香，髒東西都不敢靠近。",
	"cloth": "透氣好穿，破了縫一縫還能再穿三年。",
	"silk_robe": "滑溜溜的，穿上走路都自帶貴氣。",
	"leather": "獵人最愛，耐磨又不礙事。",
	"hard_leather": "煮過的硬皮，敲起來像木板。",
	"travel_cloak": "風吹日曬都不怕，口袋還特別多。",
	"amulet": "家人求來的，戴著總覺得被保佑。",
	"royal_badge": "閃閃發亮，衛兵看了都會立正。",
	"shadow_cloth": "黑得像夜色，穿上存在感立刻變低。",
	"chainmail": "比鐵甲輕，可以提供一定的保護力。",
	"scale_mail": "一片片鱗甲串成，走起路沙沙作響。",
	"plate": "整塊鋼板打的，穿上像一座小堡壘。",
	"knight_armor": "騎士的榮耀，擦亮了能當鏡子照。",
	"magic_spring": "瓶裡的水永遠喝不完，還冰冰涼涼的。",
	"mana_stone": "握在手心微微發熱，魔力慢慢回來。",
	"poison_arrow": "箭頭泛著綠光，千萬別用手去摸。",
	"pierce_arrow": "箭頭特別尖，鐵甲看了都發抖。",
	"fire_arrow": "箭桿溫溫的，靠近草堆要小心。",
	"wind_boots": "穿上腳步變輕，跑起來像有人推你。",
	"thorn_armor": "甲上長滿尖刺，抱它的人會後悔。",
	"vampire_fang": "不知道哪隻吸血鬼掉的牙，還很新鮮。",
	"calm_heart": "貼在胸口，心跳快得像戰鼓。",
	"phoenix_feather": "暖洋洋的羽毛，據說能救人一命。",
	"clear_spring": "小小一瓶泉水，喝一口精神就來了。",
	"dim_mana_stone": "光芒微弱，但聊勝於無。",
	"far_sight_lens": "湊近一看，敵人的破綻一清二楚。",
	"scope": "裝在弓上，瞄準時手都不抖了。",
	"earth_heart": "沉甸甸的石心，握著覺得腳踏實地。",
	"wind_wings": "背上輕飄飄的，風都繞著你走。",
	"trap_tool": "絆住敵人腳步的設置工具。",
	"smoke_tool": "一拉繩子就冒煙，逃跑時很好用。",
	"rope": "結實的麻繩，綁什麼都牢靠。",
	"barricade_tool": "展開就是一排木樁，擋路效果一流。",
	"fire_oil": "油味很重，離火源遠一點。",
	"freeze_device": "摸起來冰冰的，夏天抱著很舒服。",
	"heal_totem": "刻著笑臉的圖騰，站在旁邊傷就好得快。",
	"hourglass": "沙子流得特別慢，總覺得時間變多了。",
	"resonance_stone": "貼近耳朵，能聽見魔力嗡嗡的回聲。",
	"hunter_badge": "老獵人的徽章，森林裡的路都記得。",
	"heavy_trap_tool": "加粗加大的陷阱，連熊都掙不脫。",
	"dense_fog_device": "霧濃得伸手不見五指，敵人也一樣。",
	"grapple_hook": "鉤子甩出去，勾住什麼拉什麼。",
	"lucky_dice": "戴上它，手就不自覺地想還手。",
}

# 道具一句話說明（無專精加強註記者；數值型另由 item_fx_text 顯示實際影響）
const ITEM_DESC := {
	"magic_spring": "每回合回復HP上限5%",
	"mana_stone": "每回合額外回復MP上限5%",
	"pierce_arrow": "攻擊無視目標部分防禦",
	"fire_arrow": "攻擊附帶火焰，可點燃草地格",
	"wind_boots": "移動+1",
	"thorn_armor": "受近戰攻擊時反傷50",
	"vampire_fang": "攻擊造成傷害的一部分回復自身HP",
	"phoenix_feather": "倒地時以HP上限20%站起（每場一次）",
	"clear_spring": "每回合回復HP上限2.5%",
	"dim_mana_stone": "每回合額外回復MP上限2.5%",
	"far_sight_lens": "看穿隱匿與煙霧",
	"scope": "攻擊+30、最大射程+1（普通攻擊；射程不與精靈弓疊加）",
	"earth_heart": "自己造成的地形／障礙／陷阱持續+1回合",
	"wind_wings": "移動+1，移動不受森林等地形成本加倍影響",
	"hourglass": "移動+1；每場一次攻擊後可再移動（待實作）",
	"hunter_badge": "攻擊+20，站在森林格時額外攻擊+20（待實作）",
	"lucky_dice": "被攻擊且攻擊者在射程內時，反擊50%傷害",
	"resonance_stone": "被治療時額外回復MP（待實作）",
	"bless_talisman": "增益技能持續+1回合",
	"curse_talisman": "減益技能持續+1回合",
	"purify_talisman": "治療／淨化時額外解除一個負面狀態",
	"shadow_cloth": "在森林格時較不易被選為目標",
}

## 道具數值實際影響（設計尺度：原型加成×10；移動／射程／暴擊率不放大）
static func item_fx_text(item: Dictionary) -> String:
	var names := {"atk": "攻擊", "def": "防禦", "hp": "HP上限", "mp": "MP上限", "move": "移動", "rmax": "最大射程", "crit": "暴擊率"}
	var parts: Array = []
	for k in ["atk", "def", "hp", "mp", "move", "rmax", "crit"]:
		if item["fx"].has(k):
			var v := int(item["fx"][k])
			if k not in ["move", "rmax", "crit"]:
				v *= 10
			parts.append(("%s%+d%%" if k == "crit" else "%s%+d") % [names[k], v])
	return "、".join(parts)

static func item_description(item: Dictionary) -> String:
	if item.get("note", "") != "":
		return item["note"]
	if ITEM_DESC.has(item["id"]):
		return ITEM_DESC[item["id"]]
	var fx := item_fx_text(item)
	return fx if fx != "" else "特殊效果道具"

# 成就道具 8 件【已實作】：跨周回保留、不進掉落池、每人最多1件、佔1格道具格
# [id, 道具名, 成就名, 達成條件, 效果說明, 風味句]
const ACHIEVEMENT_DEFS := [
	["iron_wall_emblem", "鐵壁紋章", "鐵壁同盟", "決賽以6名近戰職業出戰並通關", "可裝2件防具（一武兩防）", "紋章沉甸甸的，像把一面城牆別在胸前。"],
	["eagle_eye_lens", "鷹眼透鏡", "箭雨與星火", "決賽以6名遠攻職業出戰並通關", "普通攻擊與單體技能最大射程+1，最小射程取消（可貼身攻擊）", "透鏡裡的世界，連敵人的睫毛都數得清。"],
	["space_badge", "空間徽章", "聖歌隊", "決賽以6名輔助職業出戰並通關", "道具格+3（徽章本身佔1格，淨+2格）", "徽章背後好像藏著一個看不見的口袋。"],
	["undefeated_banner", "不敗旗幟", "無人倒地", "全程主戰鬥無我方倒地並通關", "受到的傷害減輕30%", "旗面沒有破洞，風再大也吹不倒。"],
	["wanbao", "萬寶囊", "萬寶收藏家", "一輪內集滿60種一般道具（各至少1件）", "裝備中掉落候選+1（6選3變7選3）", "袋口不大，裡面卻好像什麼都裝得下。"],
	["hunter_compass", "獵手羅盤", "野外實戰派", "全程章間行動全部用於外出戰鬥並通關", "章間行動+1（裝備後當次停留立刻生效，同次停留只生效一次）", "指針永遠指向城外，催著人出發。"],
	["dual_swordsman_proof", "雙劍士的證明", "雙劍士的證明", "決賽以6名劍士出戰並通關", "可裝2件武器、不裝防具（雙劍／雙弓／雙杖，武器仍限職業類別）", "證明上刻著兩把交叉的劍，鋒芒畢露。"],
	["strongest_firepower", "最強火力", "全魔法", "決賽以6名元素法師出戰並通關", "攻擊力加倍（治療量不加倍）", "握著它，連空氣都開始發燙。"],
]
const ACHIEVEMENT_ITEMS := ["iron_wall_emblem", "eagle_eye_lens", "space_badge", "undefeated_banner", "wanbao", "hunter_compass", "dual_swordsman_proof", "strongest_firepower"]

static func is_achievement_item(id: String) -> bool:
	return id in ACHIEVEMENT_ITEMS

static func achievement_def(id: String) -> Dictionary:
	for e in ACHIEVEMENT_DEFS:
		if e[0] == id:
			return {"id": e[0], "name": e[1], "achievement": e[2], "condition": e[3], "desc": e[4], "flavor": e[5]}
	return {}

static func item_by_id(id: String) -> Dictionary:
	for e in ITEMS:
		if e[0] == id:
			return {"id": e[0], "name": e[1], "kind": e[2], "limit": e[3], "pool": e[4], "fx": e[5], "basic": id in BASIC_ITEMS, "note": ITEM_NOTES.get(id, ""), "flavor": ITEM_FLAVOR.get(id, "")}
	var ach := achievement_def(id)
	if not ach.is_empty():
		return {"id": id, "name": ach["name"], "kind": "achievement", "limit": "全", "pool": 0, "fx": {}, "basic": false, "note": ach["desc"], "flavor": ach["flavor"], "achievement": ach["achievement"], "condition": ach["condition"]}
	return {}

## 道具格數：職業基礎＋空間徽章+3
static func item_slots(member: Dictionary) -> int:
	return int(JOBS[member["job"]]["item_slots"]) + (3 if "space_badge" in member.get("items", []) else 0)

static func achievement_item_of(member: Dictionary) -> String:
	var aid := str(member.get("achievement_item", ""))
	if aid != "":
		return aid
	for iid in member.get("items", []):
		if str(iid) in ACHIEVEMENT_ITEMS:
			return str(iid)
	return ""

## 極致編成判定（決賽出戰編成）：回傳達成的成就道具 id 陣列
## roster 為出戰6名 member（以當下職業支線判定，洛恩依當下職業）
static func final_composition_achievements(roster: Array) -> Array:
	var out: Array = []
	if roster.size() != 6:
		return out
	var branches := {}
	var jobs := {}
	for m in roster:
		branches[JOBS[m["job"]]["branch"]] = true
		jobs[m["job"]] = true
	if branches.size() == 1:
		match branches.keys()[0]:
			"近戰": out.append("iron_wall_emblem")
			"遠攻": out.append("eagle_eye_lens")
			"輔助": out.append("space_badge")
	if jobs.size() == 1 and jobs.has("劍士"):
		out.append("dual_swordsman_proof")
	if jobs.size() == 1 and jobs.has("元素法師"):
		out.append("strongest_firepower")
	return out

## 全外出追蹤：tracking={outside_actions,total_actions,all_outside_failed}
static func new_run_tracking() -> Dictionary:
	return {"ally_downed_main": false, "outside_actions": 0, "total_actions": 0, "all_outside_failed": false}

static func track_town_action(tracking: Dictionary, kind: String) -> void:
	tracking["total_actions"] = int(tracking.get("total_actions", 0)) + 1
	if kind == "outside":
		tracking["outside_actions"] = int(tracking.get("outside_actions", 0)) + 1
	else:
		tracking["all_outside_failed"] = true

## 出發主戰鬥時結算該次停留：行動沒用完（未全部外出）即失去全外出資格
static func track_depart(tracking: Dictionary, actions_left: int) -> void:
	if actions_left > 0:
		tracking["all_outside_failed"] = true

static func all_outside_achieved(tracking: Dictionary) -> bool:
	return not bool(tracking.get("all_outside_failed", false)) and int(tracking.get("total_actions", 0)) > 0 and int(tracking.get("outside_actions", 0)) == int(tracking.get("total_actions", 0))

## 可否裝備道具：格數（含空間徽章）、支線限制、一武一防（成就道具可打破）、
## 同種一人一件、持有量；成就道具每人最多1件、需已取得（achievement_owned）
static func can_equip_item(member: Dictionary, item: Dictionary, inventory: Dictionary, party: Array, achievement_owned: Array = []) -> String:
	if item["id"] in member["items"]:
		return "已裝備"
	if member["items"].size() >= item_slots(member):
		return "道具格已滿"
	var job_branch: String = JOBS[member["job"]]["branch"]
	if item["limit"] != "全" and item["limit"] != job_branch:
		return "限%s職業" % item["limit"]
	if item["kind"] == "achievement":
		if achievement_item_of(member) != "":
			return "每人最多裝1件成就道具"
		if item["id"] not in achievement_owned:
			return "尚未取得（%s）" % item.get("condition", "")
		for m in party:
			if item["id"] in m["items"]:
				return "已裝在%s身上" % m["name"]
		if item["id"] == "dual_swordsman_proof":
			for iid in member["items"]:
				if item_by_id(iid)["kind"] == "armor":
					return "雙武器不裝防具，請先卸下防具"
		return ""
	var weapon_cap := 2 if "dual_swordsman_proof" in member["items"] else 1
	var armor_cap := 0 if "dual_swordsman_proof" in member["items"] else (2 if "iron_wall_emblem" in member["items"] else 1)
	var weapons := 0
	var armors := 0
	for iid in member["items"]:
		var k: String = item_by_id(iid)["kind"]
		if k == "weapon":
			weapons += 1
		elif k == "armor":
			armors += 1
	if item["kind"] == "weapon" and weapons >= weapon_cap:
		return "已裝武器（一武一防）" if weapon_cap == 1 else "已裝2件武器"
	if item["kind"] == "armor" and armors >= armor_cap:
		return "雙武器不裝防具" if armor_cap == 0 else ("已裝防具（一武一防）" if armor_cap == 1 else "已裝2件防具")
	if not item["basic"]:
		var owned := int(inventory.get(item["id"], 0))
		var equipped_count := 0
		for m in party:
			if item["id"] in m["items"]:
				equipped_count += 1
		if equipped_count >= owned:
			return "持有量不足"
	return ""

## 卸下成就道具／轉職後整理：超格、超武器/防具上限者從尾端卸下（成就道具本身保留）
static func normalize_items(member: Dictionary) -> void:
	var weapon_cap := 2 if "dual_swordsman_proof" in member["items"] else 1
	var armor_cap := 0 if "dual_swordsman_proof" in member["items"] else (2 if "iron_wall_emblem" in member["items"] else 1)
	var kept: Array = []
	var weapons := 0
	var armors := 0
	var achievements := 0
	for iid in member["items"]:
		var it := item_by_id(iid)
		if it.is_empty():
			continue
		match it["kind"]:
			"weapon":
				if weapons >= weapon_cap:
					continue
				weapons += 1
			"armor":
				if armors >= armor_cap:
					continue
				armors += 1
			"achievement":
				if achievements >= 1:
					continue
				achievements += 1
		kept.append(iid)
	member["items"] = kept.slice(0, item_slots(member))

## 清理不合法裝備（轉職後／舊存檔讀取）：2階跨系、3階+非本職業、被動跨系、支線不符道具卸下；
## 格數超限從尾端卸下。回傳被卸下的技能／被動名稱（提示用），不卡存檔。
static func cleanup_loadout(member: Dictionary) -> Array:
	var removed: Array = []
	var kept_skills: Array = []
	var kept_passives := 0
	var job_branch: String = JOBS[member["job"]]["branch"]
	for sid in member["skills"]:
		if is_passive(sid):
			var pv := passive_by_id(sid)
			if pv.is_empty() or String(pv.get("branch", "")) != job_branch or kept_passives >= passive_cap(member["job"]):
				if not pv.is_empty():
					removed.append(pv["name"])
				continue
			kept_passives += 1
			kept_skills.append(sid)
			continue
		var sk := skill_by_id(sid)
		if sk.is_empty():
			continue
		if int(sk["tier"]) == 2 and String(JOBS[sk["job"]]["branch"]) != job_branch:
			removed.append(sk["name"])
			continue
		if int(sk["tier"]) >= 3 and sk["job"] not in skill_jobs_for(member["job"]):
			removed.append(sk["name"])
			continue
		kept_skills.append(sid)
	var slot_cap := int(JOBS[member["job"]]["skill_slots"])
	for sid in kept_skills.slice(slot_cap):
		removed.append(passive_by_id(sid)["name"] if is_passive(sid) else skill_by_id(sid)["name"])
	member["skills"] = kept_skills.slice(0, slot_cap)
	var kept_items: Array = []
	for iid in member["items"]:
		var it := item_by_id(iid)
		if it.is_empty() or (it["limit"] != "全" and it["limit"] != job_branch):
			continue
		kept_items.append(iid)
	member["items"] = kept_items
	normalize_items(member)
	return removed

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

## 掉落規格：教學戰／主戰鬥／外出勝利全部6選3；萬寶囊裝備中候選+1（7選3）
static func drop_spec(kind: String, wanbao_equipped: bool = false) -> Dictionary:
	return {"choices": 7 if wanbao_equipped else 6, "picks": 3}

static func can_equip_achievement(member: Dictionary, achievement_id: String) -> bool:
	var cur := achievement_item_of(member)
	return cur == "" or cur == achievement_id

## 萬寶囊：任一隊員裝備中，掉落候選+1
static func party_has_wanbao(party: Array) -> bool:
	for m in party:
		if achievement_item_of(m) == "wanbao":
			return true
	return false

## 稀有度權重（取消章節池鎖定）：道具階 pool 1=低階…5=高階，全部一開始就可能掉；
## 高階權重低、隨輪次提高。最高階相對最低階權重比：第1輪約1/10、第4輪約1/2、決賽輪約0.65
static func drop_weight(tier: int, round_idx: int) -> float:
	var ratios := [0.10, 0.23, 0.37, 0.50, 0.65]
	var ratio: float = ratios[clampi(round_idx, 0, 4)]
	var q := pow(ratio, 0.25)  # 每階遞減倍率，q^4 = 最高/最低比
	return pow(q, float(clampi(tier, 1, 5) - 1))

## 掉落抽選：非基礎、持有未滿2件、不重複；未擁有優先（候選先填未持有者、不足才補持有1件者），
## 同組內依稀有度權重排序（指數競賽：key=-ln(rand)/weight，越小越優先），讓集滿60種各1件在一輪內可能
static func draw_drops(rng: RandomNumberGenerator, inventory: Dictionary, round_idx: int = 0, count: int = 6) -> Array:
	var groups: Array = [[], []]  # [未持有, 持有1件]
	for e in ITEMS:
		if int(e[4]) == 0:
			continue
		var owned := int(inventory.get(e[0], 0))
		if owned >= 2:
			continue
		var w := drop_weight(int(e[4]), round_idx)
		var key := -log(maxf(rng.randf(), 0.000001)) / w
		groups[0 if owned == 0 else 1].append([key, e[0]])
	var ranked: Array = []
	for g in groups:
		g.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
		for entry in g:
			ranked.append(entry[1])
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
	# 特殊人才：沿用對應技能樹（聖女治療＋祝福各1階起手），加入經驗依解鎖輪次給（join_exp）
	if is_special_job(base["job"]):
		var trees: Array = skill_jobs_for(base["job"])
		m["skills"] = [skill_id(trees[0], 1), skill_id(trees[1], 1)] if trees.size() > 1 else [skill_id(trees[0], 1), skill_id(trees[0], 2)]
		m["exp"] = int(base.get("join_exp", 0))
		m["level"] = level_from_exp(int(m["exp"]))
		if int(m["level"]) >= tier_unlock_level(3):
			m["skills"].append(skill_id(trees[0], 3))
	else:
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
	var st := {"hp": int(j["hp"]) + (int(member["level"]) - 1) * 2, "atk": int(j["atk"]) + (int(member["level"]) - 1) / 2, "def": int(j["def"]), "move": int(j["move"]), "rmin": int(j["rmin"]), "rmax": int(j["rmax"]), "mp": int(j["mp"]), "crit": 10, "healer": j["healer"], "color": j["color"]} # crit 基礎暴擊率10%【已定】，道具再往上加
	for sid in member["skills"]:
		if is_passive(sid):
			var pfx: Dictionary = passive_by_id(sid).get("fx", {})
			for k in pfx.keys():
				st[k] = int(st[k]) + int(pfx[k])
	for iid in member["items"]:
		var fx: Dictionary = item_by_id(iid)["fx"]
		for k in fx.keys():
			st[k] = int(st[k]) + int(fx[k])
	if "eagle_eye_lens" in member["items"]:
		st["rmin"] = mini(int(st["rmin"]), 1)  # 取消最小射程：貼身可攻擊
		st["rmax"] = int(st["rmax"]) + 1
	if "strongest_firepower" in member["items"]:
		st["atk"] = int(st["atk"]) * 2
	st["move"] = maxi(1, int(st["move"]))
	return st
