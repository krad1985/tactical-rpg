class_name Flow
extends RefCounted
## 流程純邏輯：招募池、開頭招募抽選、賽程隨機排。可獨立測試，不依賴場景節點。

const ORIGINAL_TEAM := [
	{"name": "洛恩", "branch": "近戰", "job": "劍士", "bg": "隊長。隱瞞身分離家歷練的侯爵家三子。"},
	{"name": "巴爾特", "branch": "近戰", "job": "重裝", "bg": "退役衛兵，年紀最長，話少可靠。"},
	{"name": "米菈", "branch": "遠攻", "job": "弓手", "bg": "獵戶出身，消息靈通，想靠對抗賽出名。"},
	{"name": "希雅", "branch": "輔助", "job": "治療師", "bg": "神殿修女出身，管帳與後勤。"},
]

const RECRUIT_POOL := [
	{"name": "諾亞", "branch": "遠攻", "job": "元素法師", "bg": "學院退學生，理論派，想用實戰證明論文。"},
	{"name": "芙蕾", "branch": "遠攻", "job": "元素法師", "bg": "流浪魔術師，招式華麗，為知名度與酒錢而來。"},
	{"name": "奧托", "branch": "輔助", "job": "祝福者", "bg": "吟遊詩人，想把對抗賽寫成史詩。"},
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
const STYLE_TEAMS := [
	{"team": "鐵砧傭兵團", "style": "重裝突進", "captain": "葛拉漢"},
	{"team": "蒼鷹射手團", "style": "遠攻壓制", "captain": "賽拉斯"},
	{"team": "紫霧結社", "style": "詛咒控制", "captain": "莫爾嘉娜"},
	{"team": "疾風盜賊團", "style": "機動游擊", "captain": "凱伊"},
]
const FINAL_TEAM := {"team": "全能強隊", "style": "全能", "captain": "決賽隊長"}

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

## 賽程：教學戰後隨機排。場地與風格隊順序隨機，決賽固定全能強隊、場地隨機。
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
