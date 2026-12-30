class_name Flow
extends RefCounted
## 流程純邏輯：招募池、開頭招募抽選、賽程隨機排。可獨立測試，不依賴場景節點。

const ORIGINAL_TEAM := [
	{"name": "洛恩", "branch": "近戰", "job": "劍士", "bg": "隊長。隱瞞身分離家歷練的侯爵家三子。"},
	{"name": "巴爾特", "branch": "近戰", "job": "重裝", "bg": "退役衛兵，年紀最長，話少可靠。"},
	{"name": "米菈", "branch": "遠攻", "job": "弓手", "bg": "獵戶出身，消息靈通，想靠決定賽出名。"},
	{"name": "希雅", "branch": "輔助", "job": "治療師", "bg": "神殿修女出身，管帳與後勤。"},
]

const RECRUIT_POOL := [
	{"name": "諾亞", "branch": "遠攻", "job": "元素法師", "bg": "學院退學生，理論派，想用實戰證明論文。"},
	{"name": "芙蕾", "branch": "遠攻", "job": "元素法師", "bg": "流浪魔術師，招式華麗，為知名度與酒錢而來。"},
	{"name": "奧托", "branch": "輔助", "job": "祝福者", "bg": "吟遊詩人，想把決定賽寫成史詩。"},
	{"name": "維拉", "branch": "輔助", "job": "詛咒師", "bg": "藥草師，說話刻薄但可靠，需要獎金買藥材。"},
	{"name": "賽恩", "branch": "近戰", "job": "狂戰", "bg": "傭兵出身，豪爽好戰，單純想跟強者打。"},
	{"name": "琳恩", "branch": "遠攻", "job": "弓手", "bg": "邊境巡林客，沉穩寡言，擅長地形。"},
	{"name": "葛倫", "branch": "近戰", "job": "重裝", "bg": "礦工出身，力氣大、怕魔法，想回鄉開礦場。"},
	{"name": "塔妮亞", "branch": "近戰", "job": "劍士", "bg": "決鬥場常勝者，來找值得一戰的對手。"},
	{"name": "尤金", "branch": "近戰", "job": "狂戰", "bg": "前海盜，爽朗粗魯，獎金想買一艘船。"},
	{"name": "柯爾", "branch": "遠攻", "job": "元素法師", "bg": "占星師，說星象顯示他該參賽。"},
	{"name": "莉瑟", "branch": "輔助", "job": "治療師", "bg": "鄉村醫師，溫和務實，想見識王都醫療。"},
	{"name": "馬可", "branch": "輔助", "job": "祝福者", "bg": "退役軍樂手，想在千年慶典留下名字。"},
]

const VENUES := ["森林", "湖邊", "山地"]
const VENUE_ADVICE := {
	"森林": "前輩建議：森林移動成本高、掩體多，弓手別被貼身，擊退與範圍技能好用。",
	"湖邊": "前輩建議：湖邊水域切分戰場，遠攻與能跨越狹口的機動單位吃香。",
	"山地": "前輩建議：山地通道狹窄，重裝守口效果好，但小心被魔法與範圍技能集火。",
}
const STYLE_ADVICE := {
	"重裝突進": "建議準備：破甲／魔法與擊退技能，別讓重裝貼住後排。",
	"遠攻壓制": "建議準備：機動單位切後排、掩體與治療，弓手避免被集火。",
	"詛咒控制": "建議準備：淨化與解控、分散站位，避免全隊被衰弱領域覆蓋。",
	"機動游擊": "建議準備：緩速／釘足與範圍技能，保護後排並守住狹口。",
	"全能": "建議準備：主力技能與道具配齊，保留 MP 應付隊長招牌技能。",
}

## 下一場建議（純文字；冒險公會窗口人物與美術劇情後續再做）
static func next_match_advice(match_entry: Dictionary) -> String:
	return "%s\n%s" % [VENUE_ADVICE.get(match_entry["venue"], ""), STYLE_ADVICE.get(match_entry["style"], "")]

const STYLE_TEAMS := [
	{"team": "鐵砧傭兵團", "style": "重裝突進", "captain": "葛拉漢"},
	{"team": "蒼鷹射手團", "style": "遠攻壓制", "captain": "賽拉斯"},
	{"team": "紫霧結社", "style": "詛咒控制", "captain": "莫爾嘉娜"},
	{"team": "疾風盜賊團", "style": "機動游擊", "captain": "凱伊"},
]
const FINAL_TEAM := {"team": "輝煌冒險團", "style": "全能", "captain": "瑟琳娜"}

## 開頭招募：從池子隨機抽 3 位不重複候選（可無限刷新重抽）。
static func draw_candidates(rng: RandomNumberGenerator) -> Array:
	var idx: Array = []
	while idx.size() < 3:
		var i := rng.randi_range(0, RECRUIT_POOL.size() - 1)
		if i not in idx:
			idx.append(i)
	var out: Array = []
	for i in idx:
		out.append(RECRUIT_POOL[i])
	return out

## 開頭招募選取切換：兩位限定同一批候選。再點已選者取消（釋出名額可改選）；
## 未選者僅在未滿 2 位時加入；不在本批的名單一律不接受（換批後舊選擇不殘留）。
## 回傳新的已選名單，不修改傳入的 chosen。
static func toggle_recruit_choice(chosen: Array, candidates: Array, member_name: String) -> Array:
	var in_batch := false
	for c in candidates:
		if c["name"] == member_name:
			in_batch = true
	if not in_batch:
		return chosen.duplicate()
	var out := chosen.duplicate()
	if member_name in out:
		out.erase(member_name)
	elif out.size() < 2:
		out.append(member_name)
	return out

## 開頭招募可否確認：恰好選滿 2 位、皆屬本批候選、且不重複。
static func recruit_ready(chosen: Array, candidates: Array) -> bool:
	if chosen.size() != 2 or chosen[0] == chosen[1]:
		return false
	var names: Array = []
	for c in candidates:
		names.append(c["name"])
	return chosen[0] in names and chosen[1] in names

## 賽程：教學戰後隨機排。場地與風格隊順序隨機，決賽固定輝煌冒險團（瑟琳娜）、場地隨機。
## 回傳 5 場：前 4 場風格隊（不重複）＋決賽。
static func make_schedule(rng: RandomNumberGenerator) -> Array:
	var teams := STYLE_TEAMS.duplicate()
	_shuffle(teams, rng)
	var venues: Array = []
	for i in range(5):
		venues.append(VENUES[rng.randi_range(0, VENUES.size() - 1)])
	var out: Array = []
	for i in range(4):
		out.append({"round": i + 1, "venue": venues[i], "team": teams[i]["team"], "style": teams[i]["style"], "captain": teams[i]["captain"], "final": false})
	out.append({"round": 5, "venue": venues[4], "team": FINAL_TEAM["team"], "style": FINAL_TEAM["style"], "captain": FINAL_TEAM["captain"], "final": true})
	return out

static func _shuffle(arr: Array, rng: RandomNumberGenerator) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp

## 特殊人才（支線招募）：地點拜訪＋賽程進度解鎖，不隨機；決賽後不再觸發。
## 解鎖時機（2026-12-20 特殊人才系統定）：奧蘭多第1輪主戰鬥後（小酒館）、
## 艾莉絲第2輪後（旅店）、薇爾丹蒂第3輪後（洞窟深處）；錯過該次停留之後仍可完成，
## 開放至決賽前最後一次城鎮（round_idx<=4）。加入經驗依解鎖輪次給，避免等級落差過大。
const ORLANDO := {"id": "orlando", "name": "奧蘭多", "branch": "近戰", "job": "劍聖", "bg": "退休劍聖，在城鎮開小酒館，被年輕隊伍的熱情打動而復出。", "place": "小酒館", "unlock_round": 1, "scene_a": "29_a", "scene_b": "29_b", "join_exp": 1000, "hint": "米菈：聽說小酒館的湯很好喝，老闆以前好像很厲害。", "intro": "打完一場，大家來小酒館吃頓熱的。老闆奧蘭多端上湯，順手把大家的杯子都添滿。"}
const ALICE := {"id": "alice", "name": "艾莉絲", "branch": "輔助", "job": "聖女", "bg": "旅店幫忙的女僕，做事完美無缺；其實是被召喚的最強聖女，治療與祝福兼備。", "place": "旅店", "unlock_round": 2, "scene_a": "28_a", "scene_b": "28_b", "join_exp": 3250, "hint": "希雅：旅店那位女僕做事很俐落，聽說附近的人受傷都先找她。", "intro": "回旅店休息。後巷傳來木箱倒下的聲音，還有人喊痛。"}
const VERDANDI := {"id": "verdandi", "name": "薇爾丹蒂", "branch": "遠攻", "job": "大魔導", "bg": "隱居洞窟深處的大魔導，通過她的考驗才願意加入；元素法術是全隊天花板。", "place": "洞窟深處", "unlock_round": 3, "scene_a": "30_a", "scene_b": "30_b", "join_exp": 6500, "hint": "米菈：洞窟練習場深處好像住著人，獵戶說別隨便靠近。", "intro": "往洞窟練習場深處走。石壁旁有小爐，蘑菇湯的味道飄出來。"}
const SPECIAL_TALENTS := [ORLANDO, ALICE, VERDANDI]

static func talent_by_id(talent_id: String) -> Dictionary:
	for t in SPECIAL_TALENTS:
		if t["id"] == talent_id:
			return t
	return {}

## 是否可拜訪：已解鎖、未完成、未在隊伍、決賽前（round_idx 為下一場主戰鬥索引，決賽=4）
static func talent_available(talent: Dictionary, round_idx: int, done_map: Dictionary, party_names: Array) -> bool:
	return round_idx >= int(talent["unlock_round"]) and round_idx <= 4 and not bool(done_map.get(talent["id"], false)) and talent["name"] not in party_names

## 分支招募戰（2026-12-25 使用者定案模板）：每位特殊人才兩場，合計只扣一次城鎮行動。
## 第一場特殊人才友軍 AI 露一手、第二場可操作客座（第 7 人，不佔出戰 6 人名額），
## 兩場皆全滅勝、掉落 8 選 4、經驗比照同輪外出戰；戰敗可原地重打或回城鎮接續同一場（2026-12-30定案），不扣行動、不重播對話。
## 三位皆已照模板實作（奧蘭多驗證流程後複製艾莉絲／薇爾丹蒂）。
## enemies: [名稱, 職業, x, y, hp倍率, 技能階級]；強度另依拖延輪次在畫面層微幅縮放。
## guest_ai_mode: "support"=友軍 AI 只治療／祝福不攻擊（艾莉絲）；guest_move_delta 友軍 AI 移動調整。
## protect_npc: 保護目標（倒地判負），通用機制見 Rules.check_victory。
const BRANCH_BATTLES := {
	"orlando": [
		{"title": "酒館門外", "map": "plains", "guest_ai": true, "guest_move_delta": -1, "pre_scene": "29_pre1", "post_scene": "29_b",
			"enemies": [["挑戰者・劍士", "劍士", 10, 4, 0.9, [1, 2]], ["挑戰者・狂戰", "狂戰", 10, 2, 0.9, [1, 2]], ["挑戰者・弓手", "弓手", 11, 6, 0.85, [1, 2]], ["挑戰者・劍士", "劍士", 11, 3, 0.85, [1, 2]], ["挑戰者・弓手", "弓手", 10, 6, 0.85, [1, 2]]]},
		{"title": "休店一天", "map": "forest", "guest_ai": false, "pre_scene": "29_pre2", "post_scene": "29_c",
			"enemies": [["野狼", "狂戰", 10, 4, 0.95, [1, 2]], ["野狼", "狂戰", 11, 6, 0.95, [1, 2]], ["獵人・弓手", "弓手", 11, 2, 0.95, [1, 2]], ["獵人・遊俠", "遊俠", 10, 6, 1.0, [1, 2]], ["獵人・劍士", "劍士", 11, 3, 1.0, [1, 2, 3]]]},
	],
	"alice": [
		{"title": "後巷", "map": "plains", "guest_ai": true, "guest_ai_mode": "support", "pre_scene": "28_pre1", "post_scene": "28_b",
			"protect_npc": {"name": "送貨大哥", "job": "重裝", "x": 3, "y": 4, "hp": 180, "def": 20},
			"enemies": [["混混・劍士", "劍士", 10, 4, 0.9, [1, 2]], ["混混・狂戰", "狂戰", 10, 2, 0.9, [1, 2]], ["混混・弓手", "弓手", 11, 6, 0.85, [1, 2]], ["混混・劍士", "劍士", 11, 3, 0.85, [1, 2]], ["混混・遊俠", "遊俠", 10, 6, 0.9, [1, 2]]]},
		{"title": "送貨的路", "map": "lake", "guest_ai": false, "pre_scene": "28_pre2", "post_scene": "28_c",
			"enemies": [["野狼", "狂戰", 10, 4, 0.95, [1, 2]], ["野狼", "狂戰", 11, 6, 0.95, [1, 2]], ["盜匪・弓手", "弓手", 11, 2, 0.95, [1, 2]], ["盜匪・劍士", "劍士", 11, 3, 1.0, [1, 2, 3]], ["盜匪・遊俠", "遊俠", 10, 6, 1.0, [1, 2]]]},
	],
	"verdandi": [
		{"title": "湯還沒好", "map": "cave", "guest_ai": true, "pre_scene": "30_pre1", "post_scene": "30_b",
			"enemies": [["洞窟野獸", "狂戰", 10, 4, 1.0, [1, 2]], ["洞窟野獸", "狂戰", 11, 6, 1.0, [1, 2]], ["洞窟野獸", "遊俠", 11, 2, 0.95, [1, 2]], ["洞窟野獸", "狂戰", 10, 6, 1.0, [1, 2, 3]], ["洞窟野獸", "遊俠", 11, 3, 0.95, [1, 2]]]},
		{"title": "走出洞窟", "map": "cave", "guest_ai": false, "pre_scene": "30_pre2", "post_scene": "30_c",
			"enemies": [["洞窟野獸", "狂戰", 10, 4, 1.1, [1, 2, 3]], ["洞窟野獸", "狂戰", 11, 6, 1.1, [1, 2, 3]], ["洞窟野獸", "遊俠", 11, 2, 1.05, [1, 2, 3]], ["洞窟野獸", "狂戰", 10, 6, 1.1, [1, 2, 3]], ["洞窟精怪", "元素法師", 11, 3, 1.0, [1, 2, 3]], ["洞窟野獸", "遊俠", 10, 1, 1.05, [1, 2]]]},
	],
}

static func has_branch_battles(talent_id: String) -> bool:
	return BRANCH_BATTLES.has(talent_id)

## stage 為 1 起算的場次；超出回傳空
static func branch_battle_def(talent_id: String, stage: int) -> Dictionary:
	var defs: Array = BRANCH_BATTLES.get(talent_id, [])
	return defs[stage - 1] if stage >= 1 and stage <= defs.size() else {}

## 風格隊生成：隊名/隊長固定，核心職業保證，其餘隨機湊滿6人；技能階級上限依輪次。
const TEAM_DEFS := {
	"鐵砧傭兵團": {"captain_job": "重裝", "signature": "鐵壁推進", "core": ["重裝", "重裝"], "pool": ["劍士", "狂戰", "重裝", "治療師", "祝福者", "劍士"]},
	"蒼鷹射手團": {"captain_job": "弓手", "signature": "爆裂箭", "core": ["弓手", "弓手"], "pool": ["弓手", "遊俠", "元素法師", "祝福者", "遊俠"]},
	"紫霧結社": {"captain_job": "詛咒師", "signature": "混亂", "core": ["詛咒師", "詛咒師"], "pool": ["詛咒師", "元素法師", "治療師", "劍士", "祝福者"]},
	"疾風盜賊團": {"captain_job": "遊俠", "signature": "牽制射擊", "core": ["遊俠", "遊俠"], "pool": ["遊俠", "弓手", "劍士", "狂戰", "詛咒師"]},
	"輝煌冒險團": {"captain_job": "劍士", "signature": "無想劍", "core": ["重裝", "元素法師", "治療師"], "pool": ["劍士", "弓手", "祝福者", "狂戰", "遊俠", "詛咒師"]},
}

static func skill_tier_cap(round_no: int) -> int:
	return mini(7, round_no + 3)  # 提前一輪：第1輪4階、第4輪7階、決賽7階（對照玩家七階提前）

## 回傳6名敵人 [{name,job,captain,signature,skill_tiers:[..]}]；隊長在首位。
static func make_enemy_team(rng: RandomNumberGenerator, match_entry: Dictionary) -> Array:
	var def: Dictionary = TEAM_DEFS[match_entry["team"]]
	var cap := skill_tier_cap(int(match_entry["round"]))
	var jobs: Array = [def["captain_job"]]
	jobs.append_array(def["core"])
	while jobs.size() < 6:
		jobs.append(def["pool"][rng.randi_range(0, def["pool"].size() - 1)])
	var out: Array = []
	for i in range(6):
		var tiers: Array = []
		for t in range(1, cap + 1):
			if rng.randf() < 0.55:
				tiers.append(t)
		if tiers.is_empty():
			tiers.append(1)
		out.append({
			"name": match_entry["captain"] if i == 0 else "%s・%s" % [match_entry["team"], jobs[i]],
			"job": jobs[i], "captain": i == 0,
			"signature": def["signature"] if i == 0 else "",
			"skill_tiers": tiers, "tier_cap": cap,
		})
	return out

## 選人出戰驗證：固定6人、不重複、皆在隊伍中（原成員可換下）
static func valid_deployment(deployed: Array, party_names: Array) -> bool:
	if deployed.size() != 6:
		return false
	var seen := {}
	for n in deployed:
		if n in seen or n not in party_names:
			return false
		seen[n] = true
	return true
