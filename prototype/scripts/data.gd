class_name Data
extends RefCounted
## 資料層：職業／技能目錄（63）／道具目錄（99）／整裝與城鎮規則。純邏輯可測試。
## 數值依 DESIGN/SKILLS/ITEMS（2026-12-27 尺度統一：全遊戲一套數字；
## 目前可達 HP 約1530／MP 約1070，非上限；MP每回合回復10%）。

const BRANCHES := ["近戰", "遠攻", "輔助"]

# 經驗經濟【已定】：遞增曲線，每級需求=1000+200×(等級-1)，到16級總36000；
# 獎勵隨輪次放大（主戰3250/4875/6500/8125/決賽9750）；只有上場者得戰鬥經驗
# 平均練6人者第四章城鎮一兩次訓練達16級開七階，可整裝並外出試招；專練3人決賽前約19級
const EXP_TUTORIAL := 1625

# 職業：技能格/道具格合計10（特殊職業12）
const JOBS := {
	"重裝": {"branch": "近戰", "skill_slots": 4, "item_slots": 6, "hp": 340, "atk": 90, "def": 90, "move": 4, "rmin": 1, "rmax": 1, "mp": 240, "healer": false, "color": Color(0.20, 0.65, 0.75)},
	"狂戰": {"branch": "近戰", "skill_slots": 6, "item_slots": 4, "hp": 280, "atk": 130, "def": 40, "move": 5, "rmin": 1, "rmax": 1, "mp": 240, "healer": false, "color": Color(0.85, 0.45, 0.20)},
	"劍士": {"branch": "近戰", "skill_slots": 5, "item_slots": 5, "hp": 260, "atk": 110, "def": 50, "move": 5, "rmin": 1, "rmax": 1, "mp": 300, "healer": false, "color": Color(0.25, 0.45, 0.95)},
	"弓手": {"branch": "遠攻", "skill_slots": 3, "item_slots": 7, "hp": 200, "atk": 100, "def": 30, "move": 5, "rmin": 2, "rmax": 3, "mp": 240, "healer": false, "color": Color(0.35, 0.75, 0.40)},
	"元素法師": {"branch": "遠攻", "skill_slots": 7, "item_slots": 3, "hp": 180, "atk": 120, "def": 20, "move": 4, "rmin": 1, "rmax": 2, "mp": 400, "healer": false, "color": Color(0.60, 0.35, 0.90)},
	"遊俠": {"branch": "遠攻", "skill_slots": 7, "item_slots": 3, "hp": 200, "atk": 100, "def": 30, "move": 6, "rmin": 2, "rmax": 3, "mp": 300, "healer": false, "color": Color(0.30, 0.70, 0.55)},
	"治療師": {"branch": "輔助", "skill_slots": 6, "item_slots": 4, "hp": 200, "atk": 80, "def": 30, "move": 5, "rmin": 1, "rmax": 2, "mp": 400, "healer": true, "color": Color(0.95, 0.85, 0.35)},
	"祝福者": {"branch": "輔助", "skill_slots": 7, "item_slots": 3, "hp": 200, "atk": 70, "def": 30, "move": 5, "rmin": 1, "rmax": 2, "mp": 360, "healer": false, "color": Color(0.95, 0.65, 0.30)},
	"詛咒師": {"branch": "輔助", "skill_slots": 7, "item_slots": 3, "hp": 200, "atk": 90, "def": 30, "move": 5, "rmin": 1, "rmax": 3, "mp": 360, "healer": false, "color": Color(0.45, 0.30, 0.60)},
	# 特殊職業（特殊人才專屬，12格；技能樹沿用對應職業，見 SPECIAL_SKILL_JOBS）
	"劍聖": {"branch": "近戰", "skill_slots": 6, "item_slots": 6, "hp": 280, "atk": 120, "def": 60, "move": 5, "rmin": 1, "rmax": 1, "mp": 340, "healer": false, "color": Color(0.35, 0.55, 0.45)},
	"聖女": {"branch": "輔助", "skill_slots": 8, "item_slots": 4, "hp": 220, "atk": 90, "def": 40, "move": 5, "rmin": 1, "rmax": 2, "mp": 440, "healer": true, "color": Color(0.98, 0.92, 0.70)},
	"大魔導": {"branch": "遠攻", "skill_slots": 8, "item_slots": 4, "hp": 200, "atk": 130, "def": 30, "move": 4, "rmin": 1, "rmax": 2, "mp": 460, "healer": false, "color": Color(0.50, 0.40, 0.70)},
}

# 職業定位一句話（招募卡顯示，第一次玩先知道這職業在隊伍裡做什麼）
const JOB_ROLE := {
	"重裝": "站前排擋攻擊，防禦最高、移動較慢",
	"狂戰": "近身高攻擊，防禦低、怕被集火",
	"劍士": "攻防均衡的近戰，什麼都能做一點",
	"弓手": "射程2-3的物理遠攻，貼身打不到人",
	"元素法師": "範圍魔法攻擊，血少防低、站後排",
	"遊俠": "移動最快，陷阱與控制為主的遠攻",
	"治療師": "回復隊友HP，隊伍的續航來源",
	"祝福者": "給隊友增益（攻擊／移動／防禦）",
	"詛咒師": "給敵人減益與中毒，削弱對手",
	"劍聖": "攻防俱佳的特殊近戰",
	"聖女": "治療與祝福兼備的特殊輔助",
	"大魔導": "魔法攻擊天花板的特殊遠攻",
}

# 職業成長率（2026-12-27 使用者定案，設計尺度/級：HP/MP/攻擊/防禦）
# 升級當下依當前職業累積進 member["growth"]（float）；轉職保留舊累積、之後用新職業成長率。
# 支援三職 HP+12（2026-12-30 使用者拍板由+10提高，仍脆皮站後排、可裝道具補）。敵方不套此表（維持 hp_scale/atk_bonus 與 MP 成長）。
const GROWTH := {
	"重裝": {"hp": 30.0, "mp": 8.0, "atk": 4.0, "def": 1.5},
	"狂戰": {"hp": 25.0, "mp": 9.0, "atk": 7.0, "def": 0.5},
	"劍士": {"hp": 20.0, "mp": 10.0, "atk": 6.0, "def": 1.0},
	"弓手": {"hp": 15.0, "mp": 9.0, "atk": 6.0, "def": 0.5},
	"元素法師": {"hp": 12.0, "mp": 16.0, "atk": 7.0, "def": 0.0},
	"遊俠": {"hp": 15.0, "mp": 11.0, "atk": 5.0, "def": 0.5},
	"治療師": {"hp": 12.0, "mp": 14.0, "atk": 4.0, "def": 0.5},
	"祝福者": {"hp": 12.0, "mp": 12.0, "atk": 3.0, "def": 1.0},
	"詛咒師": {"hp": 12.0, "mp": 12.0, "atk": 5.0, "def": 0.5},
	"劍聖": {"hp": 25.0, "mp": 11.0, "atk": 7.0, "def": 1.0},
	"聖女": {"hp": 12.0, "mp": 16.0, "atk": 5.0, "def": 1.0},
	"大魔導": {"hp": 15.0, "mp": 18.0, "atk": 8.0, "def": 0.5},
}
const GROWTH_KEYS := ["hp", "mp", "atk", "def"]

static func zero_growth() -> Dictionary:
	return {"hp": 0.0, "mp": 0.0, "atk": 0.0, "def": 0.0}

## 某職業成長率 × levels 級的累積值
static func growth_for_levels(job: String, levels: int) -> Dictionary:
	var rate: Dictionary = GROWTH.get(job, {})
	var out := zero_growth()
	for k in GROWTH_KEYS:
		out[k] = float(rate.get(k, 0.0)) * float(maxi(0, levels))
	return out

## 確保 member 有 growth 累積字典；缺欄位（舊存檔）以當前職業成長率 × (等級-1) 回推補上。
## base_level 預設取 member 目前等級；升級路徑傳入升級前等級，避免回推多算。
static func ensure_growth(member: Dictionary, base_level: int = -1) -> Dictionary:
	var lv := int(member.get("level", 1)) if base_level < 0 else base_level
	if not (member.get("growth") is Dictionary):
		member["growth"] = growth_for_levels(String(member.get("job", "")), lv - 1)
	else:
		var backfill := growth_for_levels(String(member.get("job", "")), lv - 1)
		for k in GROWTH_KEYS:
			if not member["growth"].has(k):
				member["growth"][k] = backfill[k]
			else:
				member["growth"][k] = float(member["growth"][k])
	return member["growth"]

## 升級累積：from_level→to_level 每升一級依 member 當下職業成長率累積（轉職後自然用新職業）。
## 所有等級提升路徑（戰鬥/訓練/分支客座走 gain_exp、神殿走 temple_transfer）集中呼叫此函式。
static func apply_growth(member: Dictionary, from_level: int, to_level: int) -> void:
	if to_level <= from_level:
		ensure_growth(member, from_level)
		return
	var g := ensure_growth(member, from_level)
	var add := growth_for_levels(String(member.get("job", "")), to_level - from_level)
	for k in GROWTH_KEYS:
		g[k] = float(g[k]) + float(add[k])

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

# 每職業七階技能 [名稱, MP]，依 SKILLS.md；1階全職業、2階同系、3-7階本職業
const JOB_SKILLS := {
	"重裝": [["盾擊", 40], ["守勢", 60], ["挑釁", 90], ["掩護", 120], ["鐵壁推進", 170], ["不動如山", 240], ["城牆", 270]],
	"狂戰": [["怒吼", 40], ["捨身擊", 70], ["跳劈", 110], ["旋風斬", 150], ["血怒", 200], ["擒抱投擲", 260], ["修羅場", 280]],
	"劍士": [["突刺", 45], ["側步", 65], ["破甲斬", 100], ["燕返", 140], ["疾風連斬", 190], ["劍氣", 260], ["無想劍", 300]],
	"弓手": [["瞄準", 40], ["拋射", 60], ["釘足箭", 80], ["連珠箭", 110], ["爆裂箭", 150], ["貫穿箭", 210], ["天雨箭", 260]],
	"元素法師": [["火花", 50], ["冰錐", 80], ["雷鏈", 130], ["土牆", 180], ["烈焰十字", 260], ["暴風雪", 320], ["隕石", 380]],
	"遊俠": [["疾走", 40], ["標記", 60], ["退射", 90], ["陷阱", 130], ["林間隱匿", 180], ["牽制射擊", 260], ["獵場", 300]],
	"治療師": [["初階治療", 50], ["淨化", 70], ["治療", 120], ["庇護", 170], ["範圍治療", 250], ["蘇生", 320], ["聖光領域", 380]],
	"祝福者": [["鼓舞", 45], ["疾風祝福", 70], ["鐵壁祝福", 110], ["連鎖祝福", 170], ["回魔之歌", 220], ["再行動", 300], ["英雄史詩", 350]],
	"詛咒師": [["弱化", 50], ["緩速咒", 75], ["毒霧", 130], ["封魔", 180], ["混亂", 260], ["衰弱領域", 300], ["命運逆轉", 350]],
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
			out.append({"id": id, "name": e[0], "job": job, "tier": i + 1, "mp": e[1], "implemented": IMPLEMENTED.get(id, "")})
	return out

static func skill_by_id(id: String) -> Dictionary:
	for s in skill_catalog():
		if s["id"] == id:
			return s
	return {}

# 被動技能池【已定】：獨立於9系以外，共18種（數值/地形/觸發各6），四類：通用6（全職業可裝）＋近戰/遠攻/輔助專用各4（2026-12-25）
# 解鎖只降不升（堅韌意志/祝福擴散1級、全能修練/詛咒汲取7級）；裝技能格，上限=技能格一半無條件進位
# 輔助專用2026-12-25替換：岩壁掩護→祝福擴散、逆境回復→詛咒汲取、燃燒耐性→治療餘韻（沿用原ID，舊存檔不卸下）
# fx 與 desc 同尺度；攻擊被動+40，與武器同尺度
const PASSIVES := [
	{"id": "passive_atk", "name": "攻擊強化", "cat": "數值", "branch": "通用", "unlock": 1, "fx": {"atk": 40}, "desc": "攻擊+40。"},
	{"id": "passive_hp", "name": "體魄鍛鍊", "cat": "數值", "branch": "通用", "unlock": 1, "fx": {"hp": 80}, "desc": "HP上限+80。"},
	{"id": "passive_forest_walk", "name": "林間行者", "cat": "地形", "branch": "遠攻", "unlock": 1, "fx": {}, "desc": "森林格移動成本視為1。"},
	{"id": "passive_grass_wind", "name": "草原之風", "cat": "地形", "branch": "遠攻", "unlock": 1, "fx": {}, "desc": "站草地格攻擊+20。"},
	{"id": "passive_kill_mp", "name": "擊殺回魔", "cat": "觸發", "branch": "遠攻", "unlock": 1, "fx": {}, "desc": "擊殺敵人回復MP上限10%。"},
	{"id": "passive_heal_up", "name": "治療增幅", "cat": "觸發", "branch": "輔助", "unlock": 1, "fx": {}, "desc": "治療量+30。"},
	{"id": "passive_mp", "name": "魔力充盈", "cat": "數值", "branch": "通用", "unlock": 7, "fx": {"mp": 80}, "desc": "MP上限+80。"},
	{"id": "passive_def", "name": "堅韌意志", "cat": "數值", "branch": "近戰", "unlock": 1, "fx": {"def": 30}, "desc": "防禦+30。"},
	{"id": "passive_water", "name": "水畔親和", "cat": "地形", "branch": "遠攻", "unlock": 7, "fx": {}, "desc": "相鄰有水域攻擊+30。"},
	{"id": "passive_rock", "name": "祝福擴散", "cat": "觸發", "branch": "輔助", "unlock": 1, "fx": {}, "desc": "單體增益時，目標相鄰隊友也獲得半幅增益，1回合。"},
	{"id": "passive_counter", "name": "受擊反擊", "cat": "觸發", "branch": "近戰", "unlock": 7, "fx": {}, "desc": "受擊且攻擊者在射程內時，反擊30%傷害。"},
	{"id": "passive_lowhp", "name": "低血奮戰", "cat": "觸發", "branch": "近戰", "unlock": 7, "fx": {}, "desc": "HP低於30%攻擊+40。"},
	{"id": "passive_move", "name": "疾行", "cat": "數值", "branch": "通用", "unlock": 13, "fx": {"move": 1}, "desc": "移動+1。"},
	{"id": "passive_allround", "name": "全能修練", "cat": "數值", "branch": "通用", "unlock": 7, "fx": {"atk": 20, "hp": 50, "mp": 50}, "desc": "攻擊+20、HP上限+50、MP上限+50。"},
	{"id": "passive_burn_resist", "name": "治療餘韻", "cat": "觸發", "branch": "輔助", "unlock": 13, "fx": {}, "desc": "單體治療溢出量50%轉給目標相鄰HP比例最低的隊友。"},
	{"id": "passive_terrain_free", "name": "地形適應", "cat": "地形", "branch": "通用", "unlock": 13, "fx": {}, "desc": "森林移動成本視為1，泥濘／凍結地面的移動成本+1也不受影響。"},
	{"id": "passive_first_strike", "name": "首擊鋒芒", "cat": "觸發", "branch": "近戰", "unlock": 13, "fx": {}, "desc": "每場第一次攻擊傷害+40、暴擊率+20%。"},
	{"id": "passive_regen", "name": "詛咒汲取", "cat": "觸發", "branch": "輔助", "unlock": 7, "fx": {}, "desc": "施放減益每影響1名敵人回復MP上限5%，單次最多10%。"},
]

static func is_passive(id: String) -> bool:
	return id.begins_with("passive_")

static func passive_by_id(id: String) -> Dictionary:
	for p in PASSIVES:
		if p["id"] == id:
			return p
	return {}

## 整裝表被動四區塊：通用3欄、近戰/遠攻/輔助各2欄（共9欄×2列）；區塊內解鎖低在左上（同解鎖照名稱）
static func passive_table_groups() -> Array:
	var out: Array = []
	for branch in ["通用", "近戰", "遠攻", "輔助"]:
		var ids: Array = []
		for pv in PASSIVES:
			if String(pv["branch"]) == branch:
				ids.append(pv["id"])
		ids.sort_custom(func(a: String, b: String) -> bool:
			var pa := passive_by_id(a)
			var pb := passive_by_id(b)
			if int(pa["unlock"]) != int(pb["unlock"]):
				return int(pa["unlock"]) < int(pb["unlock"])
			return String(pa["name"]) < String(pb["name"]))
		out.append({"branch": branch, "cols": 3 if branch == "通用" else 2, "ids": ids})
	return out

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
	var pv_branch := String(passive.get("branch", ""))
	if pv_branch != "通用" and pv_branch != String(JOBS[member["job"]]["branch"]):
		return "限%s職業" % pv_branch
	if int(member["level"]) < int(passive["unlock"]):
		return "需 %d 級解鎖" % int(passive["unlock"])
	if passive_count(member) >= passive_cap(member["job"]):
		return "被動已達上限（%s最多%d個）" % [member["job"], passive_cap(member["job"])]
	if member["skills"].size() >= int(JOBS[member["job"]]["skill_slots"]):
		return "技能格已滿"
	return ""

# 技能一句話說明（依 SKILLS.md，整裝浮窗用）
const SKILL_DESC := {
	"重裝": ["低傷害，擊退1格；撞牆／撞單位追加傷害", "防禦提升、移動歸零，受擊反擊50%傷害，1回合", "環形2格內敵人下回合優先攻擊自己", "與相鄰隊友交換位置，替其承受下一次攻擊", "向前推進2格，沿途敵人受低傷害並被擊退", "自身與相鄰隊友防禦大升、免疫擊退／拉近，2回合", "相鄰格築直向／橫向3格城牆，2回合；擋移動與直線射擊，牆後友軍遠程傷害減半"],
	"狂戰": ["攻擊+40、防禦-30，1回合", "中傷害，自身受少量反傷", "跳到2格內空地，相鄰敵人受低傷害", "周圍所有單位受中傷害（不分敵我）", "HP越低攻擊越高（最高+60），3回合；期間治療減半", "投擲相鄰敵人至3格內空地，落點與相鄰單位受中傷害（不分敵我；繩索／鉤索加強）", "十字2格內所有單位受高傷害（不分敵我），自己HP降至1"],
	"劍士": ["直線2格低傷害，可打隔一格目標", "本回合攻擊後可再移動2格", "中傷害，目標防禦下降，2回合", "中傷害，攻擊後與目標交換位置", "連擊兩次，各低傷害；第二擊可換相鄰目標", "直線4格穿透所有單位，距離越遠傷害越低", "高傷害；擊殺回復全部MP並再行動（每場1次）"],
	"弓手": ["本回合下一次攻擊最大射程+1（普攻／單體技能）", "環形3-4格低傷害，越過障礙與單位", "低傷害，目標移動-2，1回合", "射兩箭，各低傷害；可同目標或分射兩名", "十字低傷害並點燃草地；森林只燒命中格，1回合", "直線5格穿透所有單位，中傷害，距離越遠越低", "指定3×3（射程4）中傷害（不分敵我），平地／草地變泥濘2回合（移動成本+1）"],
	"元素法師": ["射程1-2低火傷害並點燃目標格（可點空草地／森林）；火油瓶加強：傷害+30%、燃燒+1回合", "射程1-2低冰傷害，目標移動-2，1回合（可點空水面凍成冰面3回合）；冰凍裝置加強：傷害+30%、凍結+1回合", "射程1-3中雷傷害，跳至相鄰另一敵人低傷害（只跳1次）；目標站水面／冰面傷害+50%", "2格內空格築1格土牆，2回合；只擋移動；路障工具加強：持續+1回合", "射程1-3十字中火傷害，點燃草地並沿草地擴散（森林只燒十字內，1回合）；火油瓶加強：傷害+30%、燃燒+1回合", "環形2-4低冰傷害，敵人移動-2，1回合；環內水面凍結3回合；冰凍裝置加強：傷害+30%、凍結+1回合", "指定3×3（射程4）高傷害，地形變焦土3回合（防禦加成消失）"],
	"遊俠": ["本回合移動+2（移動前施放）", "射程2-4標記敵人2回合，我方對其傷害+30", "射程2-3低傷害，攻擊後退至2格內更遠離目標的空地", "相鄰空格放陷阱2回合，敵人踩上受中傷害＋定身1回合（我方可見；陷阱工具加強）", "在森林格不可被選為目標（範圍仍波及），至攻擊為止；煙霧／濃霧加強：不限森林", "射程2-4十字低傷害，敵人移動-2，1回合（只傷敵人）", "標記所有敵人2回合（我方傷害+30），我方移動不受地形成本影響，1回合"],
	"治療師": ["射程0-2（含自己）單體低回復", "射程0-2解除1個負面狀態（依優先序；淨化符多解1個）", "射程0-2（含自己）單體中回復", "射程0-2隊友護盾吸收1次傷害，2回合（不可重複）", "射程0-2選中心，十字內我方低回復", "相鄰倒地隊友以25% HP復活，本回合不可行動", "自身3×3我方中回復＋解除負面，區域2回合"],
	"祝福者": ["射程0-2隊友攻擊+30，2回合（祝福符+1回合）", "射程0-2隊友移動+2，2回合（祝福符+1回合）", "射程0-2隊友防禦+40，2回合（祝福符+1回合）", "射程0-3選中心，十字內我方攻擊+20、防禦+20，2回合（祝福符+1回合）", "周圍2格內我方回復MP上限15%（含自己）", "射程0-2已行動隊友再行動（同回合不可連續對同一人）", "全場我方攻擊+30、防禦+40、移動+2，2回合，並解除全部負面（祝福符+1回合）"],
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

## 訓練經驗池＝當輪主戰經驗×(1+7%×輪次)（2026-12-30 使用者拍板：後期升級費用增加，
## 訓練跟著輪次多漲一點，拉近與外出的差距；外出敵人不動）。
## 對照（訓練6人每人 vs 外出每人）：輪0 1040/1690(62%)、輪1 1669/2535(66%)、
## 輪2 2371/3380(70%)、輪3 3146/4225(74%)、決賽前3994/5070(79%)——同量級但不勝外出
## （外出另有掉落8選4；訓練沒掉落、保證拿到、全隊恢復、可練板凳）。
## 自選人數分配（人少每人多、總量略增鼓勵多人）
## 1人100%、2人每人65%、3人50%、4人42%、5人36%、6人32%，7人以上每人再遞減2%（下限20%）
static func train_pool_exp(round_idx: int) -> int:
	return int(round(float(main_exp(round_idx)) * (1.0 + 0.07 * float(clampi(round_idx, 0, 4)))))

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
	# 分支招募戰（branch）經驗比照同輪外出戰
	return EXP_TUTORIAL if kind == "tutorial" else (main_exp(round_idx) if kind == "main" else outside_exp(round_idx))

## 新周回跳過教學戰【已定】：設定預設開；僅第2周回起（ng_cycle>=1）生效，第一周回不受影響。
## 跳過不吃虧：經驗與掉落照教學戰勝利結算發放（掉落仍由玩家8選4，領完進賽程公告）。
static func should_skip_tutorial(ng_cycle: int, setting_enabled: bool) -> bool:
	return setting_enabled and ng_cycle >= 1

## 追趕加成（2026-12-30 使用者拍板）：低於出戰6人平均等級者，訓練／外出／分支經驗×1.5。
## 門檻只看出戰名單，板凳替補不拉低門檻；訓練練板凳也用同一門檻。
static func party_avg_level(party: Array) -> float:
	if party.is_empty():
		return 1.0
	var total := 0
	for m in party:
		total += int(m["level"])
	return float(total) / float(party.size())

static func deployed_avg_level(party: Array, deployed_names: Array) -> float:
	var total := 0
	var n := 0
	for m in party:
		if m["name"] in deployed_names:
			total += int(m["level"])
			n += 1
	return float(total) / float(n) if n > 0 else party_avg_level(party)

## 追趕門檻以結算當下出戰6人平均為準；戰鬥結算先快照平均再逐人發經驗，
## 免得先升級的人拉高平均、讓後面的人才突然符合（同場結果不該看名單順序）。
static func catchup_eligible(member: Dictionary, avg_level: float) -> bool:
	return float(int(member["level"])) < avg_level

static func has_catchup(member: Dictionary, party: Array) -> bool:
	return catchup_eligible(member, party_avg_level(party))

static func catchup_amount(member: Dictionary, party: Array, base: int) -> int:
	return int(round(float(base) * 1.5)) if has_catchup(member, party) else base

static func catchup_amount_avg(member: Dictionary, avg_level: float, base: int) -> int:
	return int(round(float(base) * 1.5)) if catchup_eligible(member, avg_level) else base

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
	if int(skill["tier"]) == 2 and String(JOBS[skill["job"]]["branch"]) != String(JOBS[member["job"]]["branch"]):
		return "2階技能限同系職業（%s）" % String(JOBS[skill["job"]]["branch"])
	if int(skill["tier"]) >= 3 and skill["job"] not in skill_jobs_for(member["job"]):
		return "專精技能限本職業"
	if int(member["level"]) < tier_unlock_level(int(skill["tier"])):
		return "需 %d 級解鎖" % tier_unlock_level(int(skill["tier"]))
	if member["skills"].size() >= int(JOBS[member["job"]]["skill_slots"]):
		return "技能格已滿"
	return ""

## 可轉職業：支線內；洛恩三系。特殊人才固定特殊職業（12格），一般人不可轉入特殊職業
static func allowed_jobs(member: Dictionary) -> Array:
	if is_special_job(member["job"]):
		return [member["job"]]
	var out: Array = []
	for job in JOBS.keys():
		if is_special_job(job):
			continue
		# 以目前職業的系別為準，不看 member["branch"]（舊存檔洛恩跨系後該欄位可能還停在舊系）
		if member["name"] == "洛恩" or JOBS[job]["branch"] == JOBS[member["job"]]["branch"]:
			out.append(job)
	return out

# 道具目錄 99 種（原60＋方案A第二批36＋補滿方案加6去3）：[id, 名稱, kind(weapon/armor/special/tool), 限制支線(全=不限), 掉落池階, 效果]
# 掉落池階 0=不進掉落池（低階基礎裝備與低階基礎飾品起始／招募自帶）；1=低階權重最高…5=高階權重最低
# 設計原則【使用者拍板】：一開始有很多可以裝、只是比較弱；特殊品以數值型小飾品為主、不強調特殊作用
const ITEMS := [
	["iron_sword", "鐵劍", "weapon", "近戰", 0, {"atk": 30}],
	["steel_sword", "鋼劍", "weapon", "近戰", 2, {"atk": 60}],
	["mithril_sword", "秘銀劍", "weapon", "近戰", 4, {"atk": 110}],
	["battle_axe", "戰斧", "weapon", "近戰", 2, {"atk": 80, "move": -1}],
	["wood_shield", "木盾", "weapon", "近戰", 0, {"def": 30}],
	["iron_shield", "鐵盾", "weapon", "近戰", 3, {"def": 60}],
	["short_sword", "短劍", "weapon", "近戰", 1, {"atk": 20, "crit": 5}],
	["long_spear", "長槍", "weapon", "近戰", 2, {"atk": 50, "rmax": 1}],
	["war_hammer", "重錘", "weapon", "近戰", 3, {"atk": 100, "move": -1}],
	["tower_shield", "塔盾", "weapon", "近戰", 4, {"def": 80, "move": -1}],
	["knight_sword", "騎士劍", "weapon", "近戰", 3, {"atk": 80, "def": 20}], # 補滿方案：攻防型，介於鋼劍與秘銀劍之間
	["hunting_bow", "獵弓", "weapon", "遠攻", 0, {"atk": 30}],
	["long_bow", "長弓", "weapon", "遠攻", 3, {"atk": 60}],
	["elf_bow", "精靈弓", "weapon", "遠攻", 4, {"atk": 90, "rmax": 1}],
	["apprentice_staff", "學徒法杖", "weapon", "遠攻", 0, {"atk": 30}],
	["element_staff", "元素法杖", "weapon", "遠攻", 3, {"atk": 80}],
	["star_staff", "星辰法杖", "weapon", "遠攻", 5, {"atk": 120, "mp": 150}],
	["short_bow", "短弓", "weapon", "遠攻", 1, {"atk": 20, "crit": 5}],
	["guardian_staff", "守護法杖", "weapon", "遠攻", 2, {"atk": 40, "def": 20}],
	["heavy_crossbow", "重弩", "weapon", "遠攻", 3, {"atk": 100, "move": -1}],
	["hawk_bow", "鷹羽弓", "weapon", "遠攻", 4, {"atk": 70, "crit": 10}],
	["element_book", "元素法書", "weapon", "遠攻", 3, {"atk": 60, "mp": 100}], # 補滿方案：MP型法師取向
	["apprentice_heal_staff", "學徒治療杖", "weapon", "輔助", 0, {"atk": 30}],
	["holy_heal_staff", "聖光治療杖", "weapon", "輔助", 3, {"atk": 80}],
	["life_staff", "生命之杖", "weapon", "輔助", 5, {"atk": 120, "mp": 100}],
	["bless_talisman", "祝福符", "weapon", "輔助", 2, {"atk": 20}],
	["curse_talisman", "詛咒符", "weapon", "輔助", 2, {"atk": 20}],
	["purify_talisman", "淨化符", "weapon", "輔助", 4, {"atk": 20}],
	["wooden_heal_staff", "木治療杖", "weapon", "輔助", 1, {"atk": 20, "hp": 40}],
	["guardian_emblem", "守護聖徽", "weapon", "輔助", 2, {"atk": 20, "def": 30}],
	["battle_tome", "戰鬥聖典", "weapon", "輔助", 3, {"atk": 70, "crit": 5}],
	["far_heal_staff", "遠距治療杖", "weapon", "輔助", 4, {"atk": 60, "rmax": 1}],
	["prayer_book", "祈禱書", "weapon", "輔助", 2, {"atk": 40, "mp": 80}], # 補滿方案：MP型，治療量隨攻擊
	["cloth", "布衣", "armor", "全", 0, {"hp": 60}],
	["silk_robe", "絲綢長袍", "armor", "全", 2, {"hp": 90, "mp": 80}],
	["leather", "皮甲", "armor", "全", 0, {"hp": 90}],
	["hard_leather", "硬皮甲", "armor", "全", 3, {"hp": 140, "def": 20}],
	["travel_cloak", "旅行斗篷", "armor", "全", 2, {"hp": 120}],
	["amulet", "護身符", "armor", "全", 2, {"hp": 80, "mp": 80}],
	["royal_badge", "王家徽章", "armor", "全", 5, {"hp": 180, "def": 20, "mp": 80}],
	["shadow_cloth", "影行衣", "armor", "全", 4, {"hp": 90}],
	["coarse_cloth", "粗布衣", "armor", "全", 1, {"hp": 40, "mp": 30}],
	["padded_armor", "棉甲", "armor", "全", 1, {"hp": 70, "def": 10}],
	["patrol_leather", "巡邏皮衣", "armor", "全", 2, {"hp": 100, "def": 10, "mp": 40}],
	["swift_leather", "疾行輕甲", "armor", "全", 3, {"hp": 80, "move": 1}],
	["mage_robe", "法師長袍", "armor", "全", 3, {"hp": 60, "mp": 80, "def": 20}],
	["chainmail", "鎖子甲", "armor", "近戰", 2, {"hp": 150, "def": 20}],
	["scale_mail", "鱗甲", "armor", "近戰", 3, {"hp": 200, "def": 30}],
	["plate", "板甲", "armor", "近戰", 4, {"hp": 260, "def": 30, "move": -1}],
	["knight_armor", "騎士鎧", "armor", "近戰", 5, {"hp": 350, "def": 50, "move": -1}],
	["bronze_armor", "青銅甲", "armor", "近戰", 1, {"hp": 120, "def": 20}],
	["cavalry_armor", "騎兵甲", "armor", "近戰", 4, {"hp": 240, "def": 20}],
	["heavy_plate", "重型板甲", "armor", "近戰", 5, {"hp": 280, "def": 70, "move": -1}],
	["hunter_cloak", "獵手斗篷", "armor", "遠攻", 3, {"hp": 110, "crit": 5}], # 補滿方案：遠攻專屬防具
	["priest_robe", "祭司長袍", "armor", "輔助", 3, {"hp": 100, "mp": 120, "def": 10}], # 補滿方案：輔助專屬防具
	["magic_spring", "神奇泉水", "special", "全", 2, {"hp": 70}],
	["mana_stone", "魔力石", "special", "全", 2, {"mp": 70}],
	["poison_arrow", "毒箭", "special", "遠攻", 2, {"atk": 10}],
	["pierce_arrow", "破甲箭", "special", "遠攻", 3, {"atk": 20}],
	["fire_arrow", "火焰箭", "special", "遠攻", 4, {"atk": 20}],
	["wind_boots", "疾風靴", "special", "全", 2, {"move": 1}],
	["thorn_armor", "荊棘甲", "special", "全", 3, {"hp": 80}],
	["vampire_fang", "吸血鬼牙", "special", "全", 4, {"atk": 10}],
	["calm_heart", "殺意之心", "special", "全", 4, {"crit": 15}],
	["phoenix_feather", "鳳凰羽毛", "special", "全", 5, {"hp": 50}],
	["clear_spring", "清泉瓶", "special", "全", 1, {"hp": 40}],
	["dim_mana_stone", "微光魔石", "special", "全", 1, {"mp": 40}],
	["far_sight_lens", "遠望鏡", "special", "全", 2, {"atk": 10, "crit": 10}],
	["scope", "瞄準鏡", "special", "遠攻", 3, {"atk": 30, "rmax": 1}],
	["earth_heart", "大地之心", "special", "全", 4, {"hp": 60}],
	["wind_wings", "風行羽翼", "special", "全", 5, {"move": 1}],
	["trap_tool", "陷阱工具", "tool", "全", 1, {}],
	["smoke_tool", "煙霧工具", "tool", "全", 2, {}],
	["rope", "繩索", "tool", "全", 2, {}],
	["barricade_tool", "路障工具", "tool", "全", 3, {}],
	["fire_oil", "火油瓶", "tool", "全", 3, {}],
	["freeze_device", "冰凍裝置", "tool", "全", 4, {}],
	["heal_totem", "治療圖騰", "tool", "全", 4, {}],
	["hourglass", "時之沙漏", "special", "全", 5, {"move": 1}],
	["resonance_stone", "共鳴石", "special", "全", 2, {"mp": 50}],
	["hunter_badge", "獵人徽章", "special", "全", 2, {"atk": 20}],
	["heavy_trap_tool", "強化陷阱工具", "tool", "全", 4, {}],
	["dense_fog_device", "濃霧裝置", "tool", "全", 4, {}],
	["grapple_hook", "鉤索", "tool", "全", 4, {}],
	["lucky_dice", "決鬥手套", "special", "全", 5, {}],
	# 方案A第二批特殊品：數值型小飾品（純 fx、無新機制）；前8件低階基礎飾品（BASIC_ACCESSORIES，池階0不進掉落池，招募自帶供給）
	["power_bracer", "力量護腕", "special", "全", 0, {"atk": 10}],
	["stamina_belt", "耐力腰帶", "special", "全", 0, {"hp": 30}],
	["mana_earring", "魔力耳環", "special", "全", 0, {"mp": 30}],
	["defense_brooch", "防禦胸針", "special", "全", 0, {"def": 10}],
	["focus_headband", "專注頭巾", "special", "全", 0, {"crit": 5}],
	["heal_gloves", "治療手套", "special", "全", 0, {"atk": 10}],
	["apprentice_badge", "學徒徽章", "special", "全", 0, {"hp": 20, "mp": 20}],
	["old_talisman", "舊護符", "special", "全", 0, {"hp": 20, "def": 10}],
	["element_ring", "元素戒指", "special", "全", 2, {"atk": 20, "mp": 30}],
	["archer_finger_guard", "弓手護指", "special", "遠攻", 2, {"atk": 20, "crit": 5}],
	["tough_necklace", "堅韌項鍊", "special", "全", 2, {"hp": 50, "def": 10}],
	["lucky_coin", "幸運銅幣", "special", "全", 2, {"crit": 8, "hp": 20}],
	["guardian_pendant", "守護吊墜", "special", "全", 2, {"def": 20, "mp": 30}], # 補滿方案：數值型，補特殊品最後1格
	# 方案A第二批工具急救包（效果已實作接上，見 Rules.TOOLS）；投石索／木柵板／閃光粉於補滿方案移除（未推送、無存檔問題）
	["first_aid_kit", "急救包", "tool", "全", 2, {}],
]
const BASIC_ITEMS := ["iron_sword", "wood_shield", "hunting_bow", "apprentice_staff", "apprentice_heal_staff", "cloth", "leather"]
## 低階基礎飾品（方案A第二批標記，第三批實作供給：招募者依系別自帶1件弱飾品）：
## 不計每種上限2件（裝備不查持有量、比照基礎裝備不限量）、不計集滿（collected_kinds 排除）、不進掉落池（池階0）
const BASIC_ACCESSORIES := ["power_bracer", "stamina_belt", "mana_earring", "defense_brooch", "focus_headband", "heal_gloves", "apprentice_badge", "old_talisman"]
## 招募者自帶基礎飾品（依系別）：開頭招募／城鎮招募／特殊人才加入時自動裝備，不進 inventory（不限量）
const RECRUIT_ACCESSORY := {"近戰": "power_bracer", "遠攻": "focus_headband", "輔助": "heal_gloves"}

static func recruit_accessory(branch: String) -> String:
	return String(RECRUIT_ACCESSORY.get(branch, "old_talisman"))

## 公會補給（方案A第三批）：開局招募完成後從8件弱特殊品／工具選4件。
## 固定清單皆池階1–2、全職業可用、與原團隊起始特殊品不重複，選到的必為新種類；
## 確認後進 inventory 並自動裝給有空格的隊員，其餘空格以基礎飾品自動補滿
## （使用者要求第1章主戰開打前就要可滿；基礎飾品不限量，保證不靠掉落運氣）。
const GUILD_SUPPLY_ITEMS := ["clear_spring", "dim_mana_stone", "trap_tool", "first_aid_kit", "smoke_tool", "tough_necklace", "lucky_coin", "element_ring"] # 補滿方案：投石索／木柵板換急救包／煙霧工具
const GUILD_SUPPLY_PICKS := 4

## 道具與技能效果重複原則【已定】：非專精者裝備得類似效果使用權；
## 專精職業裝備時改為加強效果（不另開行動），大幅加強原技能（幅度草案待平衡，見 ITEMS.md）
const ITEM_NOTES := {
	"trap_tool": "工具（不耗MP）：相鄰空格佈置陷阱2回合，敵人踩上固定傷害120（減防禦）＋緩速移動-2一回合。遊俠職業裝備時改為加強效果：陷阱傷害+50%、定身2回合",
	"heavy_trap_tool": "工具（不耗MP）：相鄰空格佈置強化陷阱2回合，敵人踩上固定傷害200（減防禦）＋定身1回合。遊俠職業裝備時改為加強效果：陷阱傷害+100%、定身2回合、持續+1回合",
	"poison_arrow": "攻擊附毒（每回合40傷、3回合）；弓手／遊俠職業裝備時改為加強效果：60傷、4回合",
	"heal_totem": "工具（不耗MP）：相鄰空格放置圖騰3回合，3×3內友軍每回合回復50。治療師職業裝備時改為加強效果：範圍治療+60%、聖光領域持續+1回合",
	"barricade_tool": "工具（不耗MP）：相鄰空格放置1格路障2回合，只擋移動不擋射擊。元素法師／重裝職業裝備時改為加強效果：土牆／城牆持續+1回合、城牆寬度3→5格",
	"fire_oil": "工具（不耗MP）：射程1-2點燃一格草地（燃燒3回合可疊加；森林只燒命中格1回合），無立即傷害。元素法師職業裝備時改為加強效果：火系傷害+30%、燃燒持續+1回合",
	"freeze_device": "工具（不耗MP）：射程1-2凍結水面成可走冰面／凍結一格地面（移動成本+1），3回合。元素法師職業裝備時改為加強效果：冰系傷害+30%、凍結+1回合",
	"rope": "工具（不耗MP）：射程2-4將一名敵人拉近2格（不動如山免疫）。狂戰職業裝備時改為加強效果：擒抱投擲距離3→4格、傷害+50%",
	"grapple_hook": "工具（不耗MP）：射程2-5將一名敵人拉近3格（不動如山免疫）。狂戰職業裝備時改為加強效果：擒抱投擲距離3→5格、傷害+100%",
	"smoke_tool": "工具（不耗MP）：射程1-3十字敵人攻擊-20，2回合。遊俠職業裝備時改為加強效果：林間隱匿不限森林格",
	"dense_fog_device": "工具（不耗MP）：射程0-3十字濃霧2回合，霧內單位不可被遠程普通攻擊選為目標（遠望鏡看穿）。遊俠職業裝備時改為加強效果：林間隱匿不限森林格、被打破可再觸發一次",
	"first_aid_kit": "工具（不耗MP）：回復相鄰友軍或自己HP 40",
}

# 道具風味說明（99 種各一句，奇幻輕鬆；顯示於掉落卡名稱下與整裝 hover）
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
	"short_sword": "短歸短，貼身時反而更好用。",
	"long_spear": "槍身夠長，敵人還沒靠近就先挨一下。",
	"war_hammer": "一錘下去，盾牌都要凹一個洞。",
	"tower_shield": "高得像一扇門，躲在後面很安心。",
	"short_bow": "小巧好拉，獵兔子剛剛好。",
	"guardian_staff": "杖上的小盾牌晃呀晃，看著就安心。",
	"heavy_crossbow": "上弦要費點力，射出去也特別有力。",
	"hawk_bow": "弓身綁著鷹羽，箭像長了眼睛。",
	"wooden_heal_staff": "隨手削的木杖，頂端還冒著嫩芽。",
	"guardian_emblem": "翅膀徽章擦得亮亮的，祈禱都順一點。",
	"battle_tome": "厚得能砸人，裡面的咒文也不好惹。",
	"far_heal_staff": "杖身特別長，隔著老遠也搆得到。",
	"coarse_cloth": "粗布織的，穿久了反而越穿越軟。",
	"padded_armor": "棉花絮得厚厚的，挨打沒那麼痛。",
	"patrol_leather": "巡邏隊的制式皮衣，口袋一樣多。",
	"swift_leather": "輕得像沒穿，跑起來風都在追你。",
	"mage_robe": "袍角繡著金邊，施法時特別有氣勢。",
	"bronze_armor": "青銅打的，顏色舊了點，保護力還在。",
	"cavalry_armor": "騎兵的甲，跑起來也不礙事。",
	"heavy_plate": "厚得誇張，穿上走路都咚咚響。",
	"power_bracer": "綁緊一點，手臂好像真的有力了。",
	"stamina_belt": "腰帶勒緊，趕路都不覺得累。",
	"mana_earring": "耳邊的水晶輕輕晃，魔力也跟著晃回來。",
	"defense_brooch": "小小的盾形胸針，別在胸口很安心。",
	"focus_headband": "頭巾綁好，雜念好像少了一點。",
	"heal_gloves": "手套軟軟的，包紮傷口特別順手。",
	"apprentice_badge": "學徒的徽章，戴著提醒自己還在學。",
	"old_talisman": "紙都黃了，護佑的心意還在。",
	"element_ring": "四色小寶石，元素們都打過招呼了。",
	"archer_finger_guard": "拉弓不怕弦割手，瞄準也穩一點。",
	"tough_necklace": "綠石墜子沉沉的，心也跟著定下來。",
	"lucky_coin": "四葉草銅幣，擲之前先吹一口氣。",
	"first_aid_kit": "繃帶和藥草都備齊了，小傷不怕。",
	"knight_sword": "劍身擦得雪亮，握著就想站直一點。",
	"element_book": "封面鑲著四色寶石，翻頁時劈啪作響。",
	"prayer_book": "書頁邊緣都翻軟了，祈禱詞背得滾瓜爛熟。",
	"hunter_cloak": "兜帽拉起來，整個人就融進林子裡。",
	"priest_robe": "袍角垂得整整齊齊，站著就有莊嚴感。",
	"guardian_pendant": "盾形藍寶石墜子，貼在胸口涼涼的很安心。",
}

# 道具一句話說明（無專精加強註記者；數值型另由 item_fx_text 顯示實際影響）
const ITEM_DESC := {
	"magic_spring": "每回合回復HP上限5%",
	"mana_stone": "每回合額外回復MP上限5%",
	"pierce_arrow": "攻擊無視目標部分防禦",
	"fire_arrow": "普通攻擊點燃目標腳下格（草地燃燒3回合可疊加、森林只燒命中格1回合）",
	"wind_boots": "移動+1",
	"thorn_armor": "受近戰攻擊時反傷50",
	"vampire_fang": "普通攻擊回復造成傷害的20% HP",
	"phoenix_feather": "倒地時以HP上限20%站起（每場一次）",
	"clear_spring": "每回合回復HP上限2.5%",
	"dim_mana_stone": "每回合額外回復MP上限2.5%",
	"far_sight_lens": "看穿隱匿與煙霧",
	"scope": "攻擊+30、最大射程+1（普通攻擊；射程不與精靈弓疊加）",
	"earth_heart": "自己施放／佈置的地形、障礙物與陷阱持續+1回合",
	"wind_wings": "移動+1，移動不受森林等地形成本加倍影響",
	"hourglass": "移動+1；每場一次攻擊後可再移動（完整移動力）",
	"hunter_badge": "攻擊+20，站在森林格時額外攻擊+20",
	"lucky_dice": "被攻擊且攻擊者在射程內時，反擊50%傷害",
	"resonance_stone": "被治療時額外回復MP上限10%",
	"bless_talisman": "增益技能持續+1回合",
	"curse_talisman": "減益技能持續+1回合",
	"purify_talisman": "治療／淨化時額外解除一個負面狀態",
	"shadow_cloth": "站在森林格時較不易被敵方選為攻擊目標",
	"travel_cloak": "森林地形移動不加倍",
	"life_staff": "每回合回復自身HP 30",
}

## 道具數值實際影響（移動／射程／暴擊率為格數與百分比）
static func item_fx_text(item: Dictionary) -> String:
	var names := {"atk": "攻擊", "def": "防禦", "hp": "HP上限", "mp": "MP上限", "move": "移動", "rmax": "最大射程", "crit": "暴擊率"}
	var parts: Array = []
	for k in ["atk", "def", "hp", "mp", "move", "rmax", "crit"]:
		if item["fx"].has(k):
			var v := int(item["fx"][k])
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
	["wanbao", "萬寶囊", "萬寶收藏家", "一輪內收集60種一般道具（99種池中各至少1件60種，低階基礎飾品不計）", "裝備中掉落候選+1（8選4變9選4）", "袋口不大，裡面卻好像什麼都裝得下。"],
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
			return {"id": e[0], "name": e[1], "kind": e[2], "limit": e[3], "pool": e[4], "fx": e[5], "basic": id in BASIC_ITEMS or id in BASIC_ACCESSORIES, "basic_accessory": id in BASIC_ACCESSORIES, "note": ITEM_NOTES.get(id, ""), "flavor": ITEM_FLAVOR.get(id, "")}
	var ach := achievement_def(id)
	if not ach.is_empty():
		return {"id": id, "name": ach["name"], "kind": "achievement", "limit": "全", "pool": 0, "fx": {}, "basic": false, "note": ach["desc"], "flavor": ach["flavor"], "achievement": ach["achievement"], "condition": ach["condition"]}
	return {}

## 道具表顯示排序：同分區池階（pool）低在前（上列左邊）、高在後（下列右邊）；
## 同階先照限制分群（全→近戰→遠攻→輔助，防具合併區靠此保留分群感、系別另由 hover 限制說明標示），
## 再依數值分數低到高、最後名稱穩定排序。成就道具不走此排序（順序不動）。
static func item_table_ids(kind: String, limit: String = "") -> Array:
	var group_order := {"全": 0, "近戰": 1, "遠攻": 2, "輔助": 3}
	var weights := {"atk": 1.0, "def": 0.8, "hp": 0.1, "mp": 0.05, "move": 15.0, "rmax": 15.0, "crit": 1.0}
	var rows: Array = []
	for e in ITEMS:
		if e[2] == kind and (limit == "" or e[3] == limit):
			var score := 0.0
			for k in e[5].keys():
				score += float(weights.get(k, 0.0)) * float(e[5][k])
			rows.append({"id": e[0], "name": e[1], "limit": e[3], "pool": int(e[4]), "score": score})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a["pool"] != b["pool"]:
			return a["pool"] < b["pool"]
		if group_order.get(a["limit"], 9) != group_order.get(b["limit"], 9):
			return group_order.get(a["limit"], 9) < group_order.get(b["limit"], 9)
		if not is_equal_approx(float(a["score"]), float(b["score"])):
			return float(a["score"]) < float(b["score"])
		return String(a["name"]) < String(b["name"]))
	var out: Array = []
	for r in rows:
		out.append(r["id"])
	return out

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
		if member["items"].size() >= item_slots(member):
			return "道具格已滿"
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
	if member["items"].size() >= item_slots(member):
		return "道具格已滿"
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

## 清理不合法裝備（轉職後／舊存檔讀取）：2階跨系、3階+非本職業、被動專用跨系（通用放行）、支線不符道具卸下；
## 格數超限從尾端卸下。回傳被卸下的技能／被動名稱（提示用），不卡存檔。
static func cleanup_loadout(member: Dictionary) -> Array:
	var removed: Array = []
	var kept_skills: Array = []
	var kept_passives := 0
	var job_branch: String = JOBS[member["job"]]["branch"]
	for sid in member["skills"]:
		if is_passive(sid):
			var pv := passive_by_id(sid)
			if pv.is_empty() or (String(pv.get("branch", "")) != "通用" and String(pv.get("branch", "")) != job_branch) or kept_passives >= passive_cap(member["job"]):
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

## 正式轉職：只換職業基礎，累積成長與等級保留、之後升級用新職業成長率；
## branch 跟著新職業（整裝／出發／招募組成顯示用），不合技能道具自動卸下。
## 目前HP不回血；新上限較低時夾到上限（戰鬥本來也會夾，先夾免得畫面顯示超過上限）。
## 回傳被卸下的技能／被動名稱。
static func change_job(member: Dictionary, job: String) -> Array:
	member["job"] = job
	member["branch"] = JOBS[job]["branch"]
	var removed := cleanup_loadout(member)
	if int(member.get("cur_hp", -1)) >= 0:
		member["cur_hp"] = mini(int(member["cur_hp"]), int(member_stats(member)["hp"]))
	return removed

## 轉職預覽（不改本人）：複製一份實際轉職清理，算轉後數值與會卸下的技能／道具名稱，
## 讓玩家確認前先看見代價（超格從尾端卸下、跨系武器卸下、專精技能卸下）。
static func job_change_preview(member: Dictionary, job: String) -> Dictionary:
	var copy: Dictionary = member.duplicate(true)
	var before_items: Array = copy["items"].duplicate()
	var removed_skills := change_job(copy, job)
	var kept: Array = copy["items"].duplicate()
	var removed_items: Array = []
	for iid in before_items:
		if iid in kept:
			kept.erase(iid)
		else:
			removed_items.append(item_by_id(iid)["name"])
	return {"stats": member_stats(copy), "removed_skills": removed_skills,
		"removed_items": removed_items, "skills": copy["skills"], "items": copy["items"]}

## 卸下超過目前等級解鎖的技能／被動（2026-12-30 使用者拍板：神殿來源回Lv1技能卸下）。
## 技能照階級解鎖（1-2階Lv1保留、3階起卸下），被動照各自unlock；道具不動。
## 注意 cleanup_loadout 不查等級（原團隊起始代表技能超階保留是定案），此函式只給神殿來源用。
## 回傳卸下的技能／被動名稱。
static func unequip_above_level(member: Dictionary) -> Array:
	var removed: Array = []
	var kept: Array = []
	for sid in member["skills"]:
		if is_passive(sid):
			var pv := passive_by_id(sid)
			if not pv.is_empty() and int(member["level"]) < int(pv["unlock"]):
				removed.append(pv["name"])
				continue
		else:
			var sk := skill_by_id(sid)
			if not sk.is_empty() and int(member["level"]) < tier_unlock_level(int(sk["tier"])):
				removed.append(sk["name"])
				continue
		kept.append(sid)
	member["skills"] = kept
	return removed

## 神殿轉移預覽（不改本人）：複製一份實際轉移，算損失、雙方等級與數值變化、
## 目標新開階級、來源歸零的已累積成長、目標依目前職業得到的成長。
## 讓玩家確認前看見代價全貌，不只經驗數字（成長暫行規則本身待使用者另外討論）。
static func temple_preview(source: Dictionary, target: Dictionary) -> Dictionary:
	var src_copy: Dictionary = source.duplicate(true)
	var tgt_copy: Dictionary = target.duplicate(true)
	var src_growth: Dictionary = ensure_growth(src_copy).duplicate()
	var tgt_growth_before: Dictionary = ensure_growth(tgt_copy).duplicate()
	var src_removed: Array = []
	var gain := temple_transfer(src_copy, tgt_copy, src_removed)
	var tgt_growth_gain := zero_growth()
	for k in GROWTH_KEYS:
		tgt_growth_gain[k] = float(tgt_copy["growth"][k]) - float(tgt_growth_before[k])
	var old_tier := unlocked_tier(int(target["level"]))
	var new_tier := unlocked_tier(int(tgt_copy["level"]))
	return {"gain": gain, "loss": int(source["exp"]) - gain, "src_removed_skills": src_removed,
		"src_level": int(src_copy["level"]), "tgt_level": int(tgt_copy["level"]),
		"tgt_exp": int(tgt_copy["exp"]), "new_tier": new_tier if new_tier > old_tier else 0,
		"src_stats": member_stats(src_copy), "tgt_stats": member_stats(tgt_copy),
		"src_growth_cleared": src_growth, "tgt_growth_gain": tgt_growth_gain}

## 神殿經驗轉移：目標得來源80%、損失上限約一級需求（加在自身經驗上），來源回初始（exp0/1級）
## 成長暫行規則（2026-12-27，待使用者另外討論新人/神殿設計）：來源 growth 歸零；
## 接收者獲得的等級依其當下職業成長率累積。
static func temple_transfer(source: Dictionary, target: Dictionary, removed_out: Array = []) -> int:
	var gain := temple_gain(int(source["exp"]))
	var target_before: int = int(target["level"])
	ensure_growth(target, target_before)
	target["exp"] = int(target["exp"]) + gain
	target["level"] = level_from_exp(int(target["exp"]))
	apply_growth(target, target_before, int(target["level"]))
	source["exp"] = 0
	source["level"] = 1
	source["growth"] = zero_growth()
	# 回Lv1後超過解鎖的技能／被動卸下（2026-12-30 定案）；道具不動
	removed_out.append_array(unequip_above_level(source))
	return gain

static func gain_exp(member: Dictionary, amount: int) -> bool:
	var before: int = member["level"]
	ensure_growth(member, before)
	member["exp"] = int(member["exp"]) + amount
	member["level"] = level_from_exp(int(member["exp"]))
	apply_growth(member, before, int(member["level"]))
	return int(member["level"]) > before

## 掉落規格（方案A第三批）：教學戰／主戰鬥／外出勝利全部8選4；萬寶囊裝備中候選+1（9選4）
static func drop_spec(kind: String, wanbao_equipped: bool = false) -> Dictionary:
	return {"choices": 9 if wanbao_equipped else 8, "picks": 4}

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

## 掉落抽選（2026-12-30 使用者拍板混入已持有）：非基礎、持有未滿2件、不重複；
## 8選4候選＝6未持有＋2已持有（萬寶囊9選4＝7＋2），任一組不足由另一組補齊。
## 想集種類的人仍可4件全選新道具（未持有候選6件≥可選4件），收集節奏不變；
## 想湊第2件分給第二人的人從開局後就有機會，不必等收集約84種。
## 組內依稀有度權重排序（指數競賽 key=-ln(rand)/weight），選出後依key混排呈現。
static func draw_drops(rng: RandomNumberGenerator, inventory: Dictionary, round_idx: int = 0, count: int = 8) -> Array:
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
	for g in groups:
		g.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var owned_quota := mini(2, count)
	var take_owned := mini(owned_quota, groups[1].size())
	var take_new := mini(count - take_owned, groups[0].size())
	take_owned = mini(count - take_new, groups[1].size())  # 未持有不足時已持有補齊
	var picked: Array = groups[0].slice(0, take_new) + groups[1].slice(0, take_owned)
	picked.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var out: Array = []
	for entry in picked:
		out.append(entry[1])
	return out

## 收集成就目標種類數（方案A第三批使用者拍板，補滿方案維持）：99種池中收集60種達成萬寶收藏家。
## 可計種類上限91種（99扣低階基礎飾品8種不計）。
const COLLECTION_TARGET := 60

static func collection_target() -> int:
	return COLLECTION_TARGET

## 已收集種類數：非基礎以持有量計；基礎裝備由起始／招募自帶，視為已收集（不進掉落池）；
## 低階基礎飾品不計集滿（招募自帶，持有也不算）
static func collected_kinds(inventory: Dictionary) -> int:
	var n := 0
	for e in ITEMS:
		if e[0] in BASIC_ACCESSORIES:
			continue
		if e[0] in BASIC_ITEMS or int(inventory.get(e[0], 0)) >= 1:
			n += 1
	return n

## 收集成就是否達成（領掉落當下與舊存檔讀取時判定；已取得者不重複發放，判定不倒退）
static func collection_achieved(inventory: Dictionary) -> bool:
	return collected_kinds(inventory) >= collection_target()

## 公會補給確認：選到的進 inventory，並自動裝給空格最多的隊員（同種一人一件、支線限制照 can_equip_item）。
## 回傳 {道具id: 隊員名} 裝備對照；裝不下者留在 inventory，之後整裝再裝。
static func grant_guild_supply(party: Array, inventory: Dictionary, selected: Array) -> Dictionary:
	var assigned := {}
	for iid in selected:
		inventory[iid] = int(inventory.get(iid, 0)) + 1
	for iid in selected:
		var it := item_by_id(iid)
		var best: Dictionary = {}
		var best_free := -1
		for m in party:
			if can_equip_item(m, it, inventory, party) != "":
				continue
			var free: int = item_slots(m) - m["items"].size()
			if free > best_free:
				best_free = free
				best = m
		if not best.is_empty():
			best["items"].append(iid)
			assigned[iid] = best["name"]
	return assigned

## 基礎飾品補滿優先序（依系別）：弱數值填格用，掉到好東西再換下
const BASIC_ACCESSORY_PREF := {
	"近戰": ["power_bracer", "stamina_belt", "defense_brooch", "old_talisman", "apprentice_badge", "focus_headband", "mana_earring", "heal_gloves"],
	"遠攻": ["focus_headband", "power_bracer", "mana_earring", "apprentice_badge", "stamina_belt", "defense_brooch", "old_talisman", "heal_gloves"],
	"輔助": ["heal_gloves", "mana_earring", "apprentice_badge", "old_talisman", "stamina_belt", "defense_brooch", "focus_headband", "power_bracer"],
}

## 以基礎飾品補滿指定成員的道具空格（同種一人一件、不限量、不計收集）。
## 回傳實際補上件數。開局補給確認後全隊補滿、新成員加入時補本人、整裝可一鍵補滿。
static func fill_basic_accessories(members: Array, inventory: Dictionary, party: Array) -> int:
	var filled := 0
	for m in members:
		var pref: Array = BASIC_ACCESSORY_PREF.get(String(m["branch"]), BASIC_ACCESSORIES)
		for iid in pref:
			if m["items"].size() >= item_slots(m):
				break
			if can_equip_item(m, item_by_id(iid), inventory, party) == "":
				m["items"].append(iid)
				filled += 1
	return filled

## 一鍵裝備（整裝畫面，只作用於目前選取角色）：自動裝「數值總和最高」的組合。
## 使用者需求：數值先堆滿，要特殊效果自己手動替換。因此：
## - 機制型道具（ITEM_NOTES／ITEM_DESC 有特殊效果說明者）與工具（佔行動）不自動選入；
##   只有在該類別沒有純數值候選可填時，才以數值最高的機制型補位。
## - 已裝備的成就道具保留不動（打破一武一防／格數規則的選擇不被一鍵推翻），
##   其餘格子在其規則下最佳化；不自動新裝成就道具。
## - 可用庫存＝持有量扣除「他人」已裝備（不搶他人裝備）；基礎裝備／基礎飾品不限量。
## 評分表（每單位數值的分數，依角色系別；調整權重改這裡即可）：
##   近戰重攻擊／防禦／HP，遠攻重攻擊／暴擊／射程，輔助重攻擊(治療量)／MP。
##   移動負值（如重甲 move-1）會扣分，數值總和仍最高才會被選。
const AUTO_EQUIP_WEIGHTS := {
	"近戰": {"atk": 1.0, "def": 0.8, "hp": 0.1, "mp": 0.03, "move": 15.0, "rmax": 10.0, "crit": 0.8},
	"遠攻": {"atk": 1.2, "def": 0.4, "hp": 0.08, "mp": 0.1, "move": 12.0, "rmax": 20.0, "crit": 1.2},
	"輔助": {"atk": 0.8, "def": 0.5, "hp": 0.08, "mp": 0.15, "move": 12.0, "rmax": 15.0, "crit": 0.3},
}

## 是否機制型道具（有特殊效果說明、非純數值）
static func is_mechanism_item(id: String) -> bool:
	return ITEM_NOTES.has(id) or ITEM_DESC.has(id)

## 單件道具對該系別的數值分數
static func auto_equip_score(branch: String, item: Dictionary) -> float:
	var w: Dictionary = AUTO_EQUIP_WEIGHTS.get(branch, AUTO_EQUIP_WEIGHTS["近戰"])
	var score := 0.0
	for k in item["fx"].keys():
		score += float(w.get(k, 0.0)) * float(item["fx"][k])
	return score

## 一鍵裝備：回傳 {items: 新裝備 id 陣列, score: 總分, changed: 是否與原裝備不同}
## 精確最佳化：枚舉武器件數(0..上限)×防具件數(0..上限)，其餘格以分數最高的特殊品填，
## 取總分最高者（不預設一定要裝武器／防具，數值輸給特殊品就讓格）。
static func auto_equip_numeric(member: Dictionary, inventory: Dictionary, party: Array) -> Dictionary:
	var branch: String = JOBS[member["job"]]["branch"]
	var kept_achievement := achievement_item_of(member)
	var slots := item_slots(member) - (1 if kept_achievement != "" else 0)
	var weapon_cap := 2 if kept_achievement == "dual_swordsman_proof" else 1
	var armor_cap := 0 if kept_achievement == "dual_swordsman_proof" else (2 if kept_achievement == "iron_wall_emblem" else 1)
	# 可用候選：系別符合、非工具、持有量扣除他人已裝備（本人現裝視為可用）
	var by_kind := {"weapon": [], "armor": [], "special": []}
	for e in ITEMS:
		var it := item_by_id(e[0])
		if it["kind"] not in by_kind:
			continue  # 工具不自動裝
		if it["limit"] != "全" and it["limit"] != branch:
			continue
		if not it["basic"]:
			var used_by_others := 0
			for m in party:
				if m != member and it["id"] in m["items"]:
					used_by_others += 1
			if int(inventory.get(it["id"], 0)) - used_by_others < 1:
				continue
		by_kind[it["kind"]].append(it)
	# 每類排序：純數值優先（機制型只在純數值不足以填該類格數時補位），同組分數高到低
	for kind in by_kind.keys():
		var pure: Array = by_kind[kind].filter(func(it: Dictionary) -> bool: return not is_mechanism_item(it["id"]))
		var mech: Array = by_kind[kind].filter(func(it: Dictionary) -> bool: return is_mechanism_item(it["id"]))
		var by_score := func(a: Dictionary, b: Dictionary) -> bool: return auto_equip_score(branch, a) > auto_equip_score(branch, b)
		pure.sort_custom(by_score)
		mech.sort_custom(by_score)
		by_kind[kind] = pure + mech
	var best_items: Array = []
	var best_score := -1.0e18
	for nw in range(mini(weapon_cap, slots) + 1):
		for na in range(mini(armor_cap, slots - nw) + 1):
			var ns := mini(slots - nw - na, by_kind["special"].size())
			# 機制型特殊品不主動選入：純數值特殊品夠填就不碰機制型
			var pure_specials := 0
			for it in by_kind["special"]:
				if not is_mechanism_item(it["id"]):
					pure_specials += 1
			ns = mini(ns, pure_specials) if pure_specials > 0 else ns
			var combo: Array = []
			var total := 0.0
			for i in range(nw):
				if i < by_kind["weapon"].size():
					combo.append(by_kind["weapon"][i]["id"])
					total += auto_equip_score(branch, by_kind["weapon"][i])
			for i in range(na):
				if i < by_kind["armor"].size():
					combo.append(by_kind["armor"][i]["id"])
					total += auto_equip_score(branch, by_kind["armor"][i])
			for i in range(ns):
				combo.append(by_kind["special"][i]["id"])
				total += auto_equip_score(branch, by_kind["special"][i])
			if total > best_score:
				best_score = total
				best_items = combo
	var new_items: Array = ([kept_achievement] if kept_achievement != "" else []) + best_items
	var changed: bool = new_items != member["items"]
	member["items"] = new_items
	return {"items": new_items, "score": best_score, "changed": changed}

## 城鎮招募：選支線隨機一位（排除已在隊伍者）；無候選回傳空
static func draw_recruit(rng: RandomNumberGenerator, branch: String, party_names: Array) -> Dictionary:
	var pool: Array = []
	for c in Flow.RECRUIT_POOL:
		if c["branch"] == branch and c["name"] not in party_names:
			pool.append(c)
	if pool.is_empty():
		return {}
	return pool[rng.randi_range(0, pool.size() - 1)]

## 建立隊員（持久資料）：等級/經驗/技能/道具/目前HP。
## is_recruit=true（開頭／城鎮招募、特殊人才）另自帶1件依系別基礎飾品並自動裝備；
## 原團隊起始特殊品在 main 另行給，不重複自帶。
## 特殊人才加入經驗：原定 join_exp 為底；拖延招募時加入等級至少隊伍平均-1，避免拖延懲罰。
## party 為空（測試／無隊伍脈絡）回原定值。
static func talent_join_exp(base: Dictionary, party: Array = []) -> int:
	var join_exp := int(base.get("join_exp", 0))
	if party.is_empty():
		return join_exp
	var target_level := maxi(level_from_exp(join_exp), int(round(party_avg_level(party))) - 1)
	return maxi(join_exp, total_exp_for_level(maxi(1, target_level)))

static func make_member(base: Dictionary, is_recruit: bool = false, party: Array = []) -> Dictionary:
	var m := {"name": base["name"], "branch": base["branch"], "job": base["job"], "bg": base["bg"], "level": 1, "exp": 0, "skills": [], "items": [], "cur_hp": -1, "growth": zero_growth()}
	# 起始技能：本職業1、2階（通用）；原團隊代表技能在 main 另行覆寫
	# 特殊人才：沿用對應技能樹（聖女治療＋祝福各1階起手），加入經驗依解鎖輪次給（join_exp）
	if is_special_job(base["job"]):
		var trees: Array = skill_jobs_for(base["job"])
		m["skills"] = [skill_id(trees[0], 1), skill_id(trees[1], 1)] if trees.size() > 1 else [skill_id(trees[0], 1), skill_id(trees[0], 2)]
		m["exp"] = talent_join_exp(base, party)
		m["level"] = level_from_exp(int(m["exp"]))
		m["growth"] = growth_for_levels(base["job"], int(m["level"]) - 1) # 加入等級照自己職業成長（含延遲加入）
		for tier in range(3, unlocked_tier(int(m["level"])) + 1):
			m["skills"].append(skill_id(trees[0], tier))
	else:
		m["skills"] = [skill_id(base["job"], 1), skill_id(base["job"], 2)]
	# 起始道具：依支線基礎武器＋防具（低階不計持有上限）；招募者再自帶依系別基礎飾品
	match base["branch"]:
		"近戰":
			m["items"] = ["iron_sword" if base["job"] != "重裝" else "wood_shield", "leather"]
		"遠攻":
			m["items"] = ["hunting_bow" if base["job"] == "弓手" else "apprentice_staff", "cloth"]
		"輔助":
			m["items"] = ["apprentice_heal_staff", "cloth"]
	if is_recruit:
		m["items"].append(recruit_accessory(base["branch"]))
	return m

## 隊員戰鬥數值（當前職業基礎＋累積成長＋被動＋道具；成長 float 累積、加總四捨五入）
## 轉職只換職業基礎，累積成長保留；舊存檔無 growth 欄位在此回推補上（ensure_growth）。
static func member_stats(member: Dictionary) -> Dictionary:
	var j: Dictionary = JOBS[member["job"]]
	var g := ensure_growth(member)
	var st := {"hp": int(round(float(j["hp"]) + float(g["hp"]))), "atk": int(round(float(j["atk"]) + float(g["atk"]))), "def": int(round(float(j["def"]) + float(g["def"]))), "move": int(j["move"]), "rmin": int(j["rmin"]), "rmax": int(j["rmax"]), "mp": int(round(float(j["mp"]) + float(g["mp"]))), "crit": 10, "healer": j["healer"], "color": j["color"]} # crit 基礎暴擊率10%【已定】，道具再往上加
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
