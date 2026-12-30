extends Node2D
## 戰鬥原型畫面層 v3：輸入、繪製、演出、技能選單。規則計算全部走 Rules（純邏輯）。
## 流程：選單位 -> 藍格移動 / 技能選單（普通攻擊・技能・待機）-> 選技能顯示範圍 -> 點目標施放；可取消返回。

const TILE := 64
## 不佔行動技能（怒吼／側步／瞄準／疾走）青藍色標示：與一般技能深藍、被動紫、已裝備綠填分開
const FREE_ACTION_BG := Color(0.07, 0.40, 0.48)
const FREE_ACTION_BG_EQUIPPED := Color(0.10, 0.52, 0.60)
const FREE_ACTION_BORDER := Color(0.35, 0.85, 0.90)
const FREE_ACTION_ICON_TINT := Color(0.65, 1.0, 1.05)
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
	".F.GG.FF...F",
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
## 地形圖磚（美術第8批：擂台＋森林；第9批：湖邊＋山地；第10批：平原＋洞窟，沒有圖磚就維持色塊＋形狀）
const TILE_PATHS := {
	"arena": {
		".": ["res://assets/tiles/arena-floor-a-v1.webp", "res://assets/tiles/arena-floor-b-v1.webp"],
		"F": ["res://assets/tiles/arena-forest-v2.webp"],
		"R": ["res://assets/tiles/arena-rock-v1.webp"],
		"W": ["res://assets/tiles/arena-water-v1.webp"],
	},
	"forest": {
		".": ["res://assets/tiles/forest-ground-b-v1.webp", "res://assets/tiles/forest-ground-a-v1.webp", "res://assets/tiles/forest-dirt-v1.webp"],
		"G": ["res://assets/tiles/forest-grass-v1.webp"],
		"F": ["res://assets/tiles/forest-tree-a-v1.webp", "res://assets/tiles/forest-tree-b-v1.webp"],
	},
	"lake": {
		".": ["res://assets/tiles/lake-ground-a-v1.webp", "res://assets/tiles/lake-shore-v1.webp"],
		"F": ["res://assets/tiles/lake-tree-a-v2.webp", "res://assets/tiles/lake-tree-b-v2.webp"],
		"W": ["res://assets/tiles/lake-water-a-v1.webp", "res://assets/tiles/lake-water-b-v1.webp"],
	},
	"mountain": {
		".": ["res://assets/tiles/mountain-ground-a-v1.webp", "res://assets/tiles/mountain-gravel-v1.webp", "res://assets/tiles/mountain-drygrass-v1.webp"],
		"R": ["res://assets/tiles/mountain-rock-a-v1.webp", "res://assets/tiles/mountain-rock-b-v1.webp", "res://assets/tiles/mountain-rock-c-v1.webp"],
	},
	"plains": {
		".": ["res://assets/tiles/plains-ground-a-v1.webp", "res://assets/tiles/plains-ground-b-v1.webp", "res://assets/tiles/plains-dirt-v1.webp"],
		"G": ["res://assets/tiles/plains-grass-v1.webp"],
		"F": ["res://assets/tiles/plains-tree-a-v1.webp", "res://assets/tiles/plains-tree-b-v1.webp"],
	},
	"cave": {
		".": ["res://assets/tiles/cave-floor-a-v1.webp", "res://assets/tiles/cave-floor-b-v1.webp", "res://assets/tiles/cave-rubble-v1.webp"],
		"R": ["res://assets/tiles/cave-rock-a-v1.webp", "res://assets/tiles/cave-rock-b-v1.webp", "res://assets/tiles/cave-rock-c-v1.webp"],
	},
}
var tile_tex_cache: Dictionary = {}

## 整圖地圖（2026-12-21 六場地整圖重繪正式啟用）：整張生成美化的背景圖，格線／範圍／單位照舊疊加。
## 圖磚素材保留作備援，use_fullimage_map=false 可切回圖磚版。
const MAP_BG_PATHS := {
	"arena": "res://assets/maps/arena-fullimage-v1.webp",
	"forest": "res://assets/maps/forest-fullimage-v1.webp",
	"lake": "res://assets/maps/lake-fullimage-v1.webp",
	"mountain": "res://assets/maps/mountain-fullimage-v1.webp",
	"plains": "res://assets/maps/plains-fullimage-v1.webp",
	"cave": "res://assets/maps/cave-fullimage-v1.webp",
}
var use_fullimage_map := true
var map_bg_cache: Dictionary = {}

func _map_bg_texture() -> Texture2D:
	if not use_fullimage_map:
		return null
	var theme := _map_theme()
	if theme not in MAP_BG_PATHS:
		return null
	if theme not in map_bg_cache:
		var path := String(MAP_BG_PATHS[theme])
		map_bg_cache[theme] = load(path) if ResourceLoader.exists(path) else null
	return map_bg_cache[theme]

## 目前戰鬥地圖主題：教學戰擂台、外出平原／洞窟、正式戰依場地（森林／湖邊／山地）；其餘回空字串走舊色塊
func _map_theme() -> String:
	if battle_kind == "tutorial":
		return "arena"
	if battle_kind == "outside_plains":
		return "plains"
	if battle_kind == "outside_cave":
		return "cave"
	if battle_kind == "branch":
		return String(Flow.branch_battle_def(branch_talent_id, branch_stage).get("map", "plains"))
	if battle_kind == "main" and round_idx < schedule.size():
		match String(schedule[round_idx].get("venue", "")):
			"森林":
				return "forest"
			"湖邊":
				return "lake"
			"山地":
				return "mountain"
	return ""

## 依座標決定圖磚變體（固定雜湊，同一格每次都同一張）：擂台外圈深色石板、森林地面混土路、
## 湖邊地面偶見沙岸、水面偶見淺水荷葉、山地地面偶見碎石／乾草、平原地面偶見花草／土路、
## 洞窟地面偶見深色石板／碎石（變體太頻繁會斑駁或誤認地形）
func _tile_texture(theme: String, ch: String, x: int, y: int, map_size: Vector2i) -> Texture2D:
	if theme == "" or theme not in TILE_PATHS or ch not in TILE_PATHS[theme]:
		return null
	var variants: Array = TILE_PATHS[theme][ch]
	var idx := 0
	var h := absi(x * 7 + y * 13)
	if theme == "arena" and ch == ".":
		idx = 1 if (x == 0 or y == 0 or x == map_size.x - 1 or y == map_size.y - 1) else 0
	elif theme == "forest" and ch == ".":
		idx = 2 if h % 11 == 0 else (1 if h % 5 == 0 else 0)
	elif theme == "lake" and ch == ".":
		idx = 1 if h % 9 == 0 else 0
	elif theme == "lake" and ch == "W":
		idx = 1 if (x * 3 + y * 11) % 7 == 0 else 0
	elif theme == "mountain" and ch == ".":
		idx = 2 if h % 11 == 0 else (1 if (x * 11 + y * 5) % 8 == 0 else 0)
	elif theme == "plains" and ch == ".":
		# 土路用乘法雜湊：線性雜湊係數與格距同倍數時會整排／整列出現
		idx = 2 if absi((x * 73856093) ^ (y * 19349663)) % 13 == 0 else (1 if h % 5 == 0 else 0)
	elif theme == "cave" and ch == ".":
		idx = 2 if h % 11 == 0 else (1 if absi((x * 73856093) ^ (y * 19349663)) % 7 == 0 else 0)
	elif variants.size() > 1:
		idx = h % variants.size()
	var path := String(variants[idx])
	if path not in tile_tex_cache:
		tile_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return tile_tex_cache[path]

## 地圖單位圖：有名角色專屬圖（雷蒙、野狼群首領含）；無名敵人依職業用通用圖（JOB_UNIT_PATHS），色圓只作最後備援。
const UNIT_PATHS := {
	"洛恩": "res://assets/units/lorn-unit-v2.webp",
	"巴爾特": "res://assets/units/balt-unit-v1.webp",
	"米菈": "res://assets/units/mira-unit-v2.webp",
	"希雅": "res://assets/units/shia-unit-v1.webp",
	"賽恩": "res://assets/units/sain-unit-v1.webp",
	"葛倫": "res://assets/units/glenn-unit-v1.webp",
	"塔妮亞": "res://assets/units/tania-unit-v1.webp",
	"尤金": "res://assets/units/eugene-unit-v1.webp",
	"諾亞": "res://assets/units/noah-unit-v1.webp",
	"芙蕾": "res://assets/units/fray-unit-v1.webp",
	"琳恩": "res://assets/units/lynn-unit-v1.webp",
	"柯爾": "res://assets/units/cole-unit-v1.webp",
	"奧托": "res://assets/units/otto-unit-v1.webp",
	"維拉": "res://assets/units/vera-unit-v1.webp",
	"莉瑟": "res://assets/units/lise-unit-v1.webp",
	"馬可": "res://assets/units/marco-unit-v1.webp",
	"艾莉絲": "res://assets/units/alice-unit-v1.webp",
	"奧蘭多": "res://assets/units/orlando-unit-v1.webp",
	"薇爾丹蒂": "res://assets/units/verdandi-unit-v2.webp",
	"葛拉漢": "res://assets/units/graham-unit-v1.webp",
	"賽拉斯": "res://assets/units/silas-unit-v1.webp",
	"莫爾嘉娜": "res://assets/units/morgana-unit-v1.webp",
	"凱伊": "res://assets/units/kai-unit-v1.webp",
	"瑟琳娜": "res://assets/units/serena-unit-v1.webp",
	"雷蒙": "res://assets/units/raymond-unit-v1.webp",
	"野狼群首領": "res://assets/units/wolf-unit-v1.webp",
}
## 無名敵人通用單位圖（九職業各一，教官／主戰鬥雜兵／外出盜匪共用）
const JOB_UNIT_PATHS := {
	"重裝": "res://assets/units/enemy-heavy-unit-v1.webp",
	"狂戰": "res://assets/units/enemy-berserker-unit-v1.webp",
	"劍士": "res://assets/units/enemy-swordsman-unit-v1.webp",
	"弓手": "res://assets/units/enemy-archer-unit-v1.webp",
	"元素法師": "res://assets/units/enemy-mage-unit-v1.webp",
	"遊俠": "res://assets/units/enemy-ranger-unit-v1.webp",
	"治療師": "res://assets/units/enemy-healer-unit-v1.webp",
	"祝福者": "res://assets/units/enemy-blesser-unit-v1.webp",
	"詛咒師": "res://assets/units/enemy-curser-unit-v1.webp",
}
var unit_tex_cache: Dictionary = {}
## 白框貼紙（2026-12-21 正式啟用純白框）：0=關閉（原圖）、1=純白框、2=陣營色細邊＋白框。
## 素材由 tools/make_unit_sticker.py 預處理至 assets/units-sticker/，不覆蓋原圖。
var unit_sticker_mode := 1

func _unit_texture(unit_name: String, team: String = "", job: String = "") -> Texture2D:
	var path := ""
	if unit_name in UNIT_PATHS:
		path = String(UNIT_PATHS[unit_name])
	elif job in JOB_UNIT_PATHS: # 無名單位依職業通用圖（敵人與保護 NPC 共用）
		path = String(JOB_UNIT_PATHS[job])
	else:
		return null
	if unit_sticker_mode > 0:
		var stem := path.get_file().trim_suffix(".webp")
		var suffix := "white" if unit_sticker_mode == 1 else ("ally" if team == "ally" else "enemy")
		path = "res://assets/units-sticker/%s-%s.webp" % [stem, suffix]
	if path not in unit_tex_cache:
		unit_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return unit_tex_cache[path]

## 技能圖示（美術第12批：近戰三職業21招＋遠攻三職業21招；鍵為實作 id，沒有圖示的技能維持純文字，輔助之後小批補上）
const SKILL_ICON_PATHS := {
	"shield_bash": "res://assets/icons/skill-shield-bash-v1.webp",
	"stance": "res://assets/icons/skill-stance-v1.webp",
	"taunt": "res://assets/icons/skill-taunt-v1.webp",
	"cover": "res://assets/icons/skill-cover-v1.webp",
	"iron_push": "res://assets/icons/skill-iron-push-v1.webp",
	"immovable": "res://assets/icons/skill-immovable-v1.webp",
	"city_wall": "res://assets/icons/skill-city-wall-v1.webp",
	"roar": "res://assets/icons/skill-roar-v1.webp",
	"reckless_strike": "res://assets/icons/skill-reckless-strike-v1.webp",
	"leap_strike": "res://assets/icons/skill-leap-strike-v1.webp",
	"whirlwind": "res://assets/icons/skill-whirlwind-v1.webp",
	"blood_rage": "res://assets/icons/skill-blood-rage-v1.webp",
	"grapple_throw": "res://assets/icons/skill-grapple-throw-v1.webp",
	"asura_field": "res://assets/icons/skill-asura-field-v1.webp",
	"thrust": "res://assets/icons/skill-thrust-v1.webp",
	"sidestep": "res://assets/icons/skill-sidestep-v1.webp",
	"armor_break": "res://assets/icons/skill-armor-break-v1.webp",
	"swallow_return": "res://assets/icons/skill-swallow-return-v1.webp",
	"gale_combo": "res://assets/icons/skill-gale-combo-v1.webp",
	"sword_wave": "res://assets/icons/skill-sword-wave-v1.webp",
	"musou_blade": "res://assets/icons/skill-musou-blade-v1.webp",
	"aim": "res://assets/icons/skill-aim-v1.webp",
	"lob": "res://assets/icons/skill-lob-v1.webp",
	"pin_arrow": "res://assets/icons/skill-pin-arrow-v1.webp",
	"double_arrow": "res://assets/icons/skill-double-arrow-v1.webp",
	"blast_arrow": "res://assets/icons/skill-blast-arrow-v1.webp",
	"pierce_arrow": "res://assets/icons/skill-pierce-arrow-v1.webp",
	"rain_arrow": "res://assets/icons/skill-rain-arrow-v1.webp",
	"fire_spark": "res://assets/icons/skill-fire-spark-v1.webp",
	"ice_cone": "res://assets/icons/skill-ice-cone-v1.webp",
	"lightning_chain": "res://assets/icons/skill-lightning-chain-v1.webp",
	"earth_wall": "res://assets/icons/skill-earth-wall-v1.webp",
	"flame_cross": "res://assets/icons/skill-flame-cross-v1.webp",
	"blizzard": "res://assets/icons/skill-blizzard-v1.webp",
	"meteor": "res://assets/icons/skill-meteor-v1.webp",
	"sprint": "res://assets/icons/skill-sprint-v1.webp",
	"mark": "res://assets/icons/skill-mark-v1.webp",
	"retreat_shot": "res://assets/icons/skill-retreat-shot-v1.webp",
	"trap": "res://assets/icons/skill-trap-v1.webp",
	"forest_hide": "res://assets/icons/skill-forest-hide-v1.webp",
	"suppression_shot": "res://assets/icons/skill-suppression-shot-v1.webp",
	"hunting_ground": "res://assets/icons/skill-hunting-ground-v1.webp",
	"minor_heal": "res://assets/icons/skill-minor-heal-v1.webp",
	"purify": "res://assets/icons/skill-purify-v1.webp",
	"heal": "res://assets/icons/skill-heal-v1.webp",
	"sanctuary": "res://assets/icons/skill-sanctuary-v1.webp",
	"cross_heal": "res://assets/icons/skill-cross-heal-v1.webp",
	"revive": "res://assets/icons/skill-revive-v1.webp",
	"holy_field": "res://assets/icons/skill-holy-field-v1.webp",
	"inspire": "res://assets/icons/skill-inspire-v1.webp",
	"swift_blessing": "res://assets/icons/skill-swift-blessing-v1.webp",
	"aegis_blessing": "res://assets/icons/skill-aegis-blessing-v1.webp",
	"chain_blessing": "res://assets/icons/skill-chain-blessing-v1.webp",
	"mana_song": "res://assets/icons/skill-mana-song-v1.webp",
	"re_action": "res://assets/icons/skill-re-action-v1.webp",
	"hero_epic": "res://assets/icons/skill-hero-epic-v1.webp",
	"weaken": "res://assets/icons/skill-weaken-v1.webp",
	"slow_curse": "res://assets/icons/skill-slow-curse-v1.webp",
	"poison_fog": "res://assets/icons/skill-poison-fog-v1.webp",
	"silence": "res://assets/icons/skill-silence-v1.webp",
	"confusion": "res://assets/icons/skill-confusion-v1.webp",
	"decay_field": "res://assets/icons/skill-decay-field-v1.webp",
	"fate_reversal": "res://assets/icons/skill-fate-reversal-v1.webp",
}
var skill_icon_cache: Dictionary = {}

func _skill_icon_texture(impl_id: String) -> Texture2D:
	if impl_id not in SKILL_ICON_PATHS:
		return null
	if impl_id not in skill_icon_cache:
		var path := String(SKILL_ICON_PATHS[impl_id])
		skill_icon_cache[impl_id] = load(path) if ResourceLoader.exists(path) else null
	return skill_icon_cache[impl_id]

## 被動圖示（美術第14批：被動18種；鍵為被動 id）
const PASSIVE_ICON_PATHS := {
	"passive_atk": "res://assets/icons/passive-atk-v1.webp",
	"passive_hp": "res://assets/icons/passive-hp-v1.webp",
	"passive_forest_walk": "res://assets/icons/passive-forest-walk-v1.webp",
	"passive_grass_wind": "res://assets/icons/passive-grass-wind-v1.webp",
	"passive_kill_mp": "res://assets/icons/passive-kill-mp-v1.webp",
	"passive_heal_up": "res://assets/icons/passive-heal-up-v1.webp",
	"passive_mp": "res://assets/icons/passive-mp-v1.webp",
	"passive_def": "res://assets/icons/passive-def-v1.webp",
	"passive_water": "res://assets/icons/passive-water-v1.webp",
	"passive_rock": "res://assets/icons/passive-bless-spread-v1.webp",
	"passive_counter": "res://assets/icons/passive-counter-v1.webp",
	"passive_lowhp": "res://assets/icons/passive-lowhp-v1.webp",
	"passive_move": "res://assets/icons/passive-move-v1.webp",
	"passive_allround": "res://assets/icons/passive-allround-v1.webp",
	"passive_burn_resist": "res://assets/icons/passive-heal-echo-v1.webp",
	"passive_terrain_free": "res://assets/icons/passive-terrain-free-v1.webp",
	"passive_first_strike": "res://assets/icons/passive-first-strike-v1.webp",
	"passive_regen": "res://assets/icons/passive-curse-drain-v1.webp",
}
var passive_icon_cache: Dictionary = {}

func _passive_icon_texture(passive_id: String) -> Texture2D:
	if passive_id not in PASSIVE_ICON_PATHS:
		return null
	if passive_id not in passive_icon_cache:
		var path := String(PASSIVE_ICON_PATHS[passive_id])
		passive_icon_cache[passive_id] = load(path) if ResourceLoader.exists(path) else null
	return passive_icon_cache[passive_id]

## 道具圖示（美術第13批一般道具60件＋第14批成就道具8件＋方案A第二批36件＋補滿方案加6去3；鍵為道具 id）
const ITEM_ICON_PATHS := {
	"iron_sword": "res://assets/icons/item-iron-sword-v1.webp",
	"steel_sword": "res://assets/icons/item-steel-sword-v1.webp",
	"mithril_sword": "res://assets/icons/item-mithril-sword-v1.webp",
	"battle_axe": "res://assets/icons/item-battle-axe-v1.webp",
	"wood_shield": "res://assets/icons/item-wood-shield-v1.webp",
	"iron_shield": "res://assets/icons/item-iron-shield-v1.webp",
	"hunting_bow": "res://assets/icons/item-hunting-bow-v1.webp",
	"long_bow": "res://assets/icons/item-long-bow-v1.webp",
	"elf_bow": "res://assets/icons/item-elf-bow-v1.webp",
	"apprentice_staff": "res://assets/icons/item-apprentice-staff-v1.webp",
	"element_staff": "res://assets/icons/item-element-staff-v1.webp",
	"star_staff": "res://assets/icons/item-star-staff-v1.webp",
	"apprentice_heal_staff": "res://assets/icons/item-apprentice-heal-staff-v1.webp",
	"holy_heal_staff": "res://assets/icons/item-holy-heal-staff-v1.webp",
	"life_staff": "res://assets/icons/item-life-staff-v1.webp",
	"bless_talisman": "res://assets/icons/item-bless-talisman-v1.webp",
	"curse_talisman": "res://assets/icons/item-curse-talisman-v1.webp",
	"purify_talisman": "res://assets/icons/item-purify-talisman-v1.webp",
	"cloth": "res://assets/icons/item-cloth-v1.webp",
	"silk_robe": "res://assets/icons/item-silk-robe-v1.webp",
	"leather": "res://assets/icons/item-leather-v1.webp",
	"hard_leather": "res://assets/icons/item-hard-leather-v1.webp",
	"travel_cloak": "res://assets/icons/item-travel-cloak-v1.webp",
	"amulet": "res://assets/icons/item-amulet-v1.webp",
	"royal_badge": "res://assets/icons/item-royal-badge-v1.webp",
	"shadow_cloth": "res://assets/icons/item-shadow-cloth-v1.webp",
	"chainmail": "res://assets/icons/item-chainmail-v1.webp",
	"scale_mail": "res://assets/icons/item-scale-mail-v1.webp",
	"plate": "res://assets/icons/item-plate-v1.webp",
	"knight_armor": "res://assets/icons/item-knight-armor-v1.webp",
	"magic_spring": "res://assets/icons/item-magic-spring-v1.webp",
	"clear_spring": "res://assets/icons/item-clear-spring-v1.webp",
	"mana_stone": "res://assets/icons/item-mana-stone-v1.webp",
	"dim_mana_stone": "res://assets/icons/item-dim-mana-stone-v1.webp",
	"resonance_stone": "res://assets/icons/item-resonance-stone-v1.webp",
	"earth_heart": "res://assets/icons/item-earth-heart-v1.webp",
	"poison_arrow": "res://assets/icons/item-poison-arrow-v1.webp",
	"pierce_arrow": "res://assets/icons/item-pierce-arrow-v1.webp",
	"fire_arrow": "res://assets/icons/item-fire-arrow-v1.webp",
	"wind_boots": "res://assets/icons/item-wind-boots-v1.webp",
	"thorn_armor": "res://assets/icons/item-thorn-armor-v1.webp",
	"vampire_fang": "res://assets/icons/item-vampire-fang-v1.webp",
	"calm_heart": "res://assets/icons/item-calm-heart-v1.webp",
	"phoenix_feather": "res://assets/icons/item-phoenix-feather-v1.webp",
	"far_sight_lens": "res://assets/icons/item-far-sight-lens-v1.webp",
	"scope": "res://assets/icons/item-scope-v1.webp",
	"hunter_badge": "res://assets/icons/item-hunter-badge-v1.webp",
	"hourglass": "res://assets/icons/item-hourglass-v1.webp",
	"lucky_dice": "res://assets/icons/item-lucky-dice-v1.webp",
	"wind_wings": "res://assets/icons/item-wind-wings-v1.webp",
	"trap_tool": "res://assets/icons/item-trap-tool-v1.webp",
	"smoke_tool": "res://assets/icons/item-smoke-tool-v1.webp",
	"rope": "res://assets/icons/item-rope-v1.webp",
	"barricade_tool": "res://assets/icons/item-barricade-tool-v1.webp",
	"fire_oil": "res://assets/icons/item-fire-oil-v1.webp",
	"freeze_device": "res://assets/icons/item-freeze-device-v1.webp",
	"heal_totem": "res://assets/icons/item-heal-totem-v1.webp",
	"heavy_trap_tool": "res://assets/icons/item-heavy-trap-tool-v1.webp",
	"dense_fog_device": "res://assets/icons/item-dense-fog-device-v1.webp",
	"grapple_hook": "res://assets/icons/item-grapple-hook-v1.webp",
	"iron_wall_emblem": "res://assets/icons/item-iron-wall-emblem-v1.webp",
	"eagle_eye_lens": "res://assets/icons/item-eagle-eye-lens-v1.webp",
	"space_badge": "res://assets/icons/item-space-badge-v1.webp",
	"undefeated_banner": "res://assets/icons/item-undefeated-banner-v1.webp",
	"wanbao": "res://assets/icons/item-wanbao-v1.webp",
	"hunter_compass": "res://assets/icons/item-hunter-compass-v1.webp",
	"dual_swordsman_proof": "res://assets/icons/item-dual-swordsman-proof-v1.webp",
	"strongest_firepower": "res://assets/icons/item-strongest-firepower-v1.webp",
	"short_sword": "res://assets/icons/item-short-sword-v1.webp",
	"long_spear": "res://assets/icons/item-long-spear-v1.webp",
	"war_hammer": "res://assets/icons/item-war-hammer-v1.webp",
	"tower_shield": "res://assets/icons/item-tower-shield-v1.webp",
	"short_bow": "res://assets/icons/item-short-bow-v1.webp",
	"guardian_staff": "res://assets/icons/item-guardian-staff-v1.webp",
	"heavy_crossbow": "res://assets/icons/item-heavy-crossbow-v1.webp",
	"hawk_bow": "res://assets/icons/item-hawk-bow-v1.webp",
	"wooden_heal_staff": "res://assets/icons/item-wooden-heal-staff-v1.webp",
	"guardian_emblem": "res://assets/icons/item-guardian-emblem-v1.webp",
	"battle_tome": "res://assets/icons/item-battle-tome-v1.webp",
	"far_heal_staff": "res://assets/icons/item-far-heal-staff-v1.webp",
	"coarse_cloth": "res://assets/icons/item-coarse-cloth-v1.webp",
	"padded_armor": "res://assets/icons/item-padded-armor-v1.webp",
	"patrol_leather": "res://assets/icons/item-patrol-leather-v1.webp",
	"swift_leather": "res://assets/icons/item-swift-leather-v1.webp",
	"mage_robe": "res://assets/icons/item-mage-robe-v1.webp",
	"bronze_armor": "res://assets/icons/item-bronze-armor-v1.webp",
	"cavalry_armor": "res://assets/icons/item-cavalry-armor-v1.webp",
	"heavy_plate": "res://assets/icons/item-heavy-plate-v1.webp",
	"power_bracer": "res://assets/icons/item-power-bracer-v1.webp",
	"stamina_belt": "res://assets/icons/item-stamina-belt-v1.webp",
	"mana_earring": "res://assets/icons/item-mana-earring-v1.webp",
	"defense_brooch": "res://assets/icons/item-defense-brooch-v1.webp",
	"focus_headband": "res://assets/icons/item-focus-headband-v1.webp",
	"heal_gloves": "res://assets/icons/item-heal-gloves-v1.webp",
	"apprentice_badge": "res://assets/icons/item-apprentice-badge-v1.webp",
	"old_talisman": "res://assets/icons/item-old-talisman-v1.webp",
	"element_ring": "res://assets/icons/item-element-ring-v1.webp",
	"archer_finger_guard": "res://assets/icons/item-archer-finger-guard-v1.webp",
	"tough_necklace": "res://assets/icons/item-tough-necklace-v1.webp",
	"lucky_coin": "res://assets/icons/item-lucky-coin-v1.webp",
	"first_aid_kit": "res://assets/icons/item-first-aid-kit-v1.webp",
	"knight_sword": "res://assets/icons/item-knight-sword-v1.webp",
	"element_book": "res://assets/icons/item-element-book-v1.webp",
	"prayer_book": "res://assets/icons/item-prayer-book-v1.webp",
	"hunter_cloak": "res://assets/icons/item-hunter-cloak-v1.webp",
	"priest_robe": "res://assets/icons/item-priest-robe-v1.webp",
	"guardian_pendant": "res://assets/icons/item-guardian-pendant-v1.webp",
}
var item_icon_cache: Dictionary = {}

func _item_icon_texture(item_id: String) -> Texture2D:
	if item_id not in ITEM_ICON_PATHS:
		return null
	if item_id not in item_icon_cache:
		var path := String(ITEM_ICON_PATHS[item_id])
		item_icon_cache[item_id] = load(path) if ResourceLoader.exists(path) else null
	return item_icon_cache[item_id]

## 單位圖顯示框：高58（格64，寬約一格55%）、腳底落在格中心下28。
## 貼紙版素材四周墊了40px（原圖512高），顯示高同比放大，人物本體大小不變。
func _unit_sprite_rect(c: Vector2, tex: Texture2D) -> Rect2:
	var h := 58.0 * (592.0 / 512.0) if unit_sticker_mode > 0 else 58.0
	var w := h * float(tex.get_width()) / float(tex.get_height())
	return Rect2(c + Vector2(-w / 2.0, 28.0 - h), Vector2(w, h))

var units: Array = []
var state := "select"
var selected: Dictionary = {}
var reachable: Dictionary = {}
var targets: Array = []
var moved := false
var extra_move_kind := "" # 攻擊後額外移動種類：sidestep 側步2格／hourglass 時之沙漏完整移動（共用 sidestep 狀態）
var origin_pos := Vector2i.ZERO
var current_skill := ""
var current_tool := "" # 工具行動選格中（state 沿用 "skill"，與 current_skill 互斥）
var skill_tiles_arr: Array = []
var pending_grapple_target: Dictionary = {} # 擒抱投擲兩段選擇：先選相鄰敵人，再選落點
var pending_combo_target: Dictionary = {} # 疾風連斬／連珠箭兩段選擇：先選第一目標，再選第二目標（可同目標）
var pending_retreat_target: Dictionary = {} # 退射兩段選擇：先選敵人，再選退的落點
var hover_tile := Vector2i(-999, -999) # 滑鼠所在格（爆裂箭十字／天雨箭3×3預覽用）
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
var terrain_label: Label # 滑鼠停留格地形（第一次玩不用猜森林／水域效果）
var forecast_label: Label # 滑鼠停在紅框目標上的預估傷害／回復
var end_turn_armed := false # 結束回合防誤按：還有人未行動時要按兩次
var restart_armed := false # 重新開始防誤按（教學戰）
var deploy_armed := false # 出發防浪費：還剩行動／招募未用時要按兩次（回城鎮重置）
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
var load_notice := ""  # 讀檔自動卸下不合規技能的提示
var loadout_idx := 0
var temple_src := -1
var temple_tgt := -1
var temple_armed := false  # 神殿轉移不可逆，確認要按兩次；換來源／目標就解除
var town_candidate: Dictionary = {}
var recruit_notice := "" # 招募畫面提示（如該系已無可招募者），不用 town_msg 免得帶進戰後訊息
var drop_choices: Array = []
var drop_selected: Array = []  # 掉落多選已勾選的道具 id
var drop_picks := 0  # 本次可選件數（全部戰鬥統一4，8選4／萬寶囊9選4）
var supply_choices: Array = []  # 公會補給候選（8件弱特殊品／工具）
var supply_selected: Array = []  # 公會補給已勾選（選滿4件才可確認）
var drop_next := "town"  # 領完掉落前往：town／schedule（教學戰後）
var drop_kind := ""  # 掉落來源戰鬥種類（結算時擷取，避免主戰 round_idx 已推進）
var drop_round := 0  # 掉落來源輪次（決定稀有度權重）
var pending_post_dialogue: Array = []  # 戰後對話場景 id：先選掉落、領完才播（教學／主戰）
var battle_resolved := false
var round_idx := 0
var side_done := false  # 舊存檔相容（奧蘭多完成旗標）；三位特殊人才以 side_done_map 為準
var side_done_map: Dictionary = {}  # 特殊人才 id -> true（進存檔）
var side_talent_id := ""  # 地點拜訪邀請畫面目前的人才（決定背景：酒館／洞窟）
var side_progress: Dictionary = {}  # 分支招募戰進度 talent_id->{stage:下一場場次, guest:客座隊員資料}（進存檔，中途接續）
var branch_talent_id := ""  # 目前分支戰人才 id
var branch_stage := 0  # 目前分支戰場次（1 起算）
var deployed: Array = []
var pre_battle: Dictionary = {}
var boss_pres_skip := false
var burning: Dictionary = {}  # 燃燒格 Vector2i->{turns,stacks}（Rules.ignite/tick_burning）
var walls: Dictionary = {}  # 臨時牆 Vector2i->{team,turns,kind}（城牆／土牆／路障；Rules.wall_*／tick_walls）
var muddy: Dictionary = {}  # 泥濘格 Vector2i->{turns}（天雨箭；Rules.apply_mud／tick_muddy，移動成本+1）
var frozen: Dictionary = {}  # 冰面格 Vector2i->{turns}（冰錐凍結水面；Rules.freeze_tiles／tick_frozen，可通行成本1）
var holy_zones: Dictionary = {}  # 聖光領域格 Vector2i->{team:{turns,heal}}（治療師聖光領域；Rules.holy_*／tick_holy_zones）
var scorched: Dictionary = {}  # 焦土格 Vector2i->{turns}（隕石；Rules.apply_scorched／tick_scorched，地形防禦加成消失）
var decay_zones: Dictionary = {}  # 衰弱領域格 Vector2i->{team:{turns,amount}}（詛咒師衰弱領域；Rules.decay_*／tick_decay_zones）
var fog_zones: Dictionary = {}  # 濃霧格 Vector2i->{turns,team}（濃霧裝置十字；Rules.*dense_fog*／tick_fog_zones，霧內不可被遠程普通攻擊選為目標）
var traps: Dictionary = {}  # 陷阱格 Vector2i->{team,turns,kind,...}（技能陷阱／工具陷阱；我方可見、敵方隱藏不繪製）
var train_selected: Array = []  # 訓練勾選的隊員索引（全隊可勾，不限出戰6人）
var seen_items: Array = []  # 曾持有過的道具 id（整裝圖鑑：未見過黑遮罩）
var loadout_tab := "skills"  # 整裝下方分頁 skills/items
var loadout_picked: Dictionary = {}  # 點選待放入格子的 {type,id}
var loadout_msg := ""
var loadout_context := "town"  # town=城鎮整裝；tutorial=教學戰前裝備道具教學（補給後）
var town_place_idx := 0  # 城鎮裡逛逛目前看的去處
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
var party_name := DialogueData.DEFAULT_PARTY_NAME
var story_seen: Dictionary = {}  # 已看劇情場景 id -> true（進存檔；敗北回戰前不重播賽前）
var dialogue_queue: Array = []
var dialogue_current_id := ""
var dialogue_line_idx := 0
var dialogue_callback := Callable()
var party_name_input: LineEdit = null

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
	return "新周回跳過教學戰［%s］" % ("開" if skip_tutorial_ng else "關")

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

## MP 上限（待平衡）：依職業給值；每回合自然回復上限10%。
func _unit(nm: String, job: String, team: String, x: int, y: int, hp: int, atk: int, dfn: int, mv: int, rmin: int, rmax: int, healer: bool, color: Color, max_mp: int, skills: Array) -> Dictionary:
	return {"name": nm, "job": job, "team": team, "pos": Vector2i(x, y), "hp": hp, "max_hp": hp, "mp": max_mp, "max_mp": max_mp, "atk": atk, "def": dfn, "move": mv, "min_range": rmin, "max_range": rmax, "healer": healer, "acted": false, "color": color, "skills": skills, "passives": [], "items": [], "stance": false, "struck": false, "slow": 0, "slow_turns": 0, "slow_fresh": false, "atk_down_amount": 0, "atk_down_turns": 0, "atk_down_fresh": false, "poison_amount": 0, "poison_turns": 0, "poison_fresh": false, "taunted_by": null, "covered_by": null, "immovable_turns": 0, "blood_rage_turns": 0, "def_down_turns": 0, "def_down_amount": 0, "musou_used": false, "marked_turns": 0, "marked_amount": 0, "marked_by_team": "", "rooted_turns": 0, "rooted_fresh": false, "hidden": false, "hidden_anywhere": false, "hidden_retrigger": false, "shield_turns": 0, "atk_up_amount": 0, "atk_up_turns": 0, "move_up_amount": 0, "move_up_turns": 0, "def_up_amount": 0, "def_up_turns": 0, "reaction_blessed": false, "holy_healed": false, "silence_turns": 0, "silence_fresh": false, "confused_turns": 0, "self_buff_used": false, "roar_active": false, "sprint_active": false, "aim_pending": false, "sidestep_pending": false, "revived_this_turn": false, "phoenix_used": false, "hourglass_used": false}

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
	u["guest"] = false  # 分支戰客座（未正式加入）
	u["ai_controlled"] = false  # 友軍 AI（分支戰第一場特殊人才）
	u["ai_mode"] = ""  # support=只治療／祝福不攻擊（艾莉絲）
	u["protect_npc"] = false  # 保護目標（倒地判負，分支戰艾莉絲戰1送貨大哥）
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
	# 敵方 MP 成長（2026-12-27）：基礎 + (最高技能階解鎖等級-1)*10，解鎖等級 [1,1,4,7,10,13,16]；敵方不套玩家職業成長表
	var max_tier := 1
	for t in skill_tiers:
		max_tier = maxi(max_tier, int(t))
	var enemy_mp := int(j["mp"]) + (Data.tier_unlock_level(max_tier) - 1) * 10
	var u := _unit(nm, job, "enemy", x, y, int(int(j["hp"]) * hp_scale), int(j["atk"]) - 10 + atk_bonus * 10, int(j["def"]), int(j["move"]), int(j["rmin"]), int(j["rmax"]), bool(j["healer"]), Color(0.85, 0.30, 0.30).lerp(j["color"], 0.35), enemy_mp, impl)
	u["member_name"] = ""
	u["boss"] = false
	u["signature"] = ""
	u["boss_used"] = false
	return u

func _make_units() -> void:
	units = []
	var ally_pos := [Vector2i(1, 4), Vector2i(1, 2), Vector2i(0, 6), Vector2i(0, 3), Vector2i(1, 6), Vector2i(0, 1)]
	var roster: Array = []
	if battle_kind == "branch":
		# 出戰 6 人照 deployed（不合法時取前 6），客座為第 7 人不佔名額
		if Flow.valid_deployment(deployed, _party_names()):
			for nm in deployed:
				for m in party:
					if m["name"] == nm:
						roster.append(m)
		else:
			roster = party.slice(0, mini(6, party.size()))
	elif battle_kind == "tutorial" or deployed.size() != 6:
		roster = party.slice(0, mini(6, party.size()))
	else:
		for nm in deployed:
			for m in party:
				if m["name"] == nm:
					roster.append(m)
	for i in range(roster.size()):
		units.append(_ally_unit(roster[i], ally_pos[i].x, ally_pos[i].y))
	if battle_kind == "branch":
		var def := Flow.branch_battle_def(branch_talent_id, branch_stage)
		var guest_member: Dictionary = side_progress.get(branch_talent_id, {}).get("guest", {})
		if not guest_member.is_empty():
			var gu := _ally_unit(guest_member, 2, 4)
			gu["guest"] = true
			gu["ai_controlled"] = bool(def.get("guest_ai", false))
			gu["ai_mode"] = String(def.get("guest_ai_mode", ""))
			if gu["ai_controlled"]:
				gu["move"] = maxi(2, int(gu["move"]) + int(def.get("guest_move_delta", 0)))  # 奧蘭多自述跑不快：友軍 AI 移動-1
			units.append(gu)
		# 保護 NPC（艾莉絲戰1送貨大哥）：受傷坐著不移動不行動，通用重裝圖，倒地判負
		var npc_def: Dictionary = def.get("protect_npc", {})
		if not npc_def.is_empty():
			var nj: Dictionary = Data.JOBS[String(npc_def.get("job", "重裝"))]
			var npc := _unit(String(npc_def["name"]), String(npc_def.get("job", "重裝")), "ally", int(npc_def["x"]), int(npc_def["y"]), int(npc_def["hp"]), 0, int(npc_def.get("def", 20)), 0, 1, 1, false, nj["color"], 0, [])
			npc["member_name"] = ""
			npc["guest"] = false
			npc["ai_controlled"] = true # 玩家不可選、友軍 AI 階段跳過（不移動不行動）
			npc["ai_mode"] = ""
			npc["protect_npc"] = true
			npc["acted"] = true
			units.append(npc)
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
	elif battle_kind == "branch":
		var bdef := Flow.branch_battle_def(branch_talent_id, branch_stage)
		var delay := maxi(0, round_idx - int(Flow.talent_by_id(branch_talent_id).get("unlock_round", round_idx)))
		for e in bdef.get("enemies", []):
			units.append(_enemy_unit(String(e[0]), String(e[1]), int(e[2]), int(e[3]), float(e[4]) + 0.08 * delay, delay, e[5]))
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
	title.text = "最強冒險團決定賽 — 擂台教學戰"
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
	# 停留資訊：地形與預估傷害（z 高於行動選單，滑鼠移開地圖即清空，不擋選單點擊）
	forecast_label = Label.new()
	forecast_label.position = Vector2(830, 556)
	forecast_label.size = Vector2(420, 44)
	forecast_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	forecast_label.add_theme_font_size_override("font_size", 16)
	forecast_label.add_theme_stylebox_override("normal", _style_box(Color(0.08, 0.08, 0.12, 0.92), Color(0.9, 0.8, 0.4)))
	forecast_label.z_index = 40
	forecast_label.visible = false
	add_child(forecast_label)
	terrain_label = Label.new()
	terrain_label.position = Vector2(830, 604)
	terrain_label.size = Vector2(300, 44)
	terrain_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	terrain_label.add_theme_font_size_override("font_size", 15)
	terrain_label.add_theme_stylebox_override("normal", _style_box(Color(0.08, 0.08, 0.12, 0.92), Color(0.52, 0.59, 0.74)))
	terrain_label.z_index = 40
	terrain_label.visible = false
	add_child(terrain_label)
	# 說明預設收合：右下「說明」按鈕點擊展開／再點擊收合。面板要夠高裝下全部文字（舊版 198 高會溢出）
	help_panel = Panel.new()
	help_panel.position = Vector2(830, 60)
	help_panel.size = Vector2(430, 586)
	help_panel.add_theme_stylebox_override("panel", _style_box(Color(0.08, 0.08, 0.12, 1.0), Color(0.9, 0.8, 0.4)))
	help_panel.visible = false
	help_panel.z_index = 50
	add_child(help_panel)
	var help := Label.new()
	help.text = "【基本】勝利：擊倒全部敵人；我方全倒地敗北。倒地不會永久死亡，戰後復活。\n每人每回合：移動＋一次行動（攻擊／技能／工具／待機）。全員行動完或按結束回合，換敵方行動。\n點我方單位→藍格移動，或右側選單選行動。紅格=攻擊／技能範圍，紫格=與移動重疊；範圍內可打的目標有紅框，滑鼠停上去看預估傷害。\n移動後、行動前按右鍵或 Esc 可還原移動；攻擊後不能還原。選技能後右鍵取消。\n傷害約=攻擊-防禦（地形防禦另計），攻擊必中；暴擊率看單位資訊，暴擊1.5倍。\n普通攻擊／普通治療不耗 MP；技能耗 MP，每回合回復上限10%，每場戰鬥 MP 重新補滿，不用留到下一場。\n森林移動成本2、防禦+20（少受20傷害）；岩石／水域不可通行；草地可點燃。滑鼠停在格子上看地形。\n弓手射程2–3，貼身打不到；治療師普通治療射程0–2（含自己），滿血隊友不能選。\n分支戰：客座不佔出戰6人，第一場友軍AI不可操作、第二場由你操作；標「保護」者倒地就敗北。\n【之後才會遇到】城牆阻擋移動與直線射擊，牆後友軍遠程傷害減半。\n旋風斬／擒抱／修羅場／劍氣／貫穿箭不分敵我；修羅場自己HP降至1。\n疾風連斬／連珠箭選兩次目標，第二擊可同目標。\n爆裂箭點命中格十字傷敵點燃；天雨箭指定3×3不分敵我、平地／草地泥濘移動+1。\n無想劍擊殺再行動；火花點燃；冰錐緩速／凍水面；土牆只擋移動。\n林間隱匿森林不可選目標（範圍波及）；牽制射擊十字傷敵緩速。\n鼓舞攻+30／疾風移動+2／鐵壁防+40；連鎖攻防+20；回魔周圍回MP；再行動。\n弱化攻-30／緩速咒移動-2（2回合）；毒霧十字中毒每回合30傷（3回合）。\n封魔2回合不可用技能；混亂下回合攻擊最近單位（不分敵我、只用普攻）。\n雷鏈跳躍相鄰另一敵人（只跳一次），水面／冰面目標傷害+50%。\n衰弱領域3×3防-40、離開失效。\n獵場全場標記＋地形自由；隕石3×3高傷焦土；英雄史詩全體增益解負面。\n命運逆轉射程1-4：敵人攻／防／移動增益轉等量減益、護盾消除。\n青藍色技能不佔行動；疾走移動前施放、側步攻擊後再移動2格。"
	help.add_theme_font_size_override("font_size", 12)
	help.add_theme_constant_override("line_spacing", -1)
	help.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY # 中文無空格，WORD_SMART 不斷行會溢出面板右邊
	help.clip_text = true
	help_panel.add_child(help)
	help.position = Vector2(10, 6)
	help.size = Vector2(410, 574) # 先加進面板再定尺寸，避免文字最小寬度把標籤撐出面板
	help_btn = Button.new()
	help_btn.text = "說明"
	help_btn.position = Vector2(1140, 656)
	help_btn.size = Vector2(110, 40)
	help_btn.z_index = 51
	_plain_button(help_btn)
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
	_plain_button(b)
	b.pressed.connect(cb)
	add_child(b)
	return b

## 行動選單：普通攻擊／技能列表（MP 不足變灰）／工具行動（不耗 MP、封魔不擋）／
## 待機；選格狀態多一個取消。專精且已裝對應技能者不另開工具行動（Rules.usable_tools）。
func _rebuild_menu() -> void:
	for n in menu_nodes:
		n.queue_free()
	menu_nodes = []
	if selected.is_empty() or state not in ["move", "action", "skill", "sidestep"]:
		menu_label.text = ""
		_update_hover_info(hover_tile)
		return
	if state == "sidestep":
		menu_label.text = "%s　%s" % [selected["name"], "時之沙漏：攻擊後再移動（每場一次）" if extra_move_kind == "hourglass" else "側步：再移動2格"]
		_menu_button("原地結束", 350, _on_wait, 36)
		return
	menu_label.text = "%s　MP %d/%d（每回合回復%d）" % [selected["name"], selected["mp"], selected["max_mp"], maxi(1, int(selected["max_mp"]) / 10)]
	var tools := Rules.usable_tools(selected)
	var count: int = 2 + selected["skills"].size() + tools.size() + (1 if state == "skill" else 0)
	var step: int = 40 if count <= 9 else maxi(30, 356 / count)
	var y := 350
	var normal := _menu_button("%s（射程%d-%d，不耗 MP）" % ["普通治療" if selected["healer"] else "普通攻擊", Rules.effective_min_range(selected), Rules.effective_max_range(selected)], y, _on_normal_chosen, step - 4)
	normal.tooltip_text = "射程內受傷隊友（含自己）回復；滿血不能選" if selected["healer"] else "射程內敵人有紅框，滑鼠停上去看預估傷害"
	normal.disabled = state == "skill"
	y += step
	for sid in selected["skills"]:
		var def: Dictionary = Rules.skill_def(sid)
		var b := _menu_button("%s　MP %d" % [def["name"], def["mp"]], y, _on_skill_chosen.bind(sid), step - 4)
		if Rules.is_self_buff(sid):
			_free_action_button(b)  # 青藍色標示不佔行動；用過後 disabled 灰掉
		var sicon := _skill_icon_texture(sid)
		if sicon != null:
			b.icon = sicon
			b.expand_icon = true
		b.disabled = not Rules.can_use_skill(selected, sid) or sid == current_skill or (sid == "sprint" and moved)
		# MP 消耗要連剩餘一起看：七階一放吃掉大半池，只寫消耗不知道放完還剩什麼、
		# 要等幾回合才能再放；MP 不足變灰也要講差多少，不要只灰掉
		var mp_cost := int(def["mp"])
		var mp_regen := maxi(1, int(selected["max_mp"]) / 10)
		var mp_note := ""
		if int(selected["mp"]) >= mp_cost:
			var mp_left := int(selected["mp"]) - mp_cost
			mp_note = "（放完剩 %d MP%s）" % [mp_left, "，約 %d 回合後可再放這招" % int(ceil(float(mp_cost - mp_left) / float(mp_regen))) if mp_left < mp_cost else ""]
		else:
			mp_note = "（MP 不足，還差 %d，每回合回復 %d，約 %d 回合後可用）" % [mp_cost - int(selected["mp"]), mp_regen, int(ceil(float(mp_cost - int(selected["mp"])) / float(mp_regen)))]
		b.tooltip_text = def["desc"] + mp_note + ("（封魔中，不可使用技能）" if Rules.is_silenced(selected) else "") + ("（本回合已用過）" if Rules.is_self_buff(sid) and Rules.self_buff_used(selected) else "") + ("（已移動，疾走須在移動前施放）" if sid == "sprint" and moved else "")
		y += step
	for tid in tools:
		var tdef: Dictionary = Rules.tool_def(tid)
		var tb := _menu_button("工具：%s" % tdef["name"], y, _on_tool_chosen.bind(tid), step - 4)
		tb.disabled = tid == current_tool
		tb.tooltip_text = tdef["desc"] + "（佔一次行動；封魔不擋）"
		y += step
	if state == "skill":
		_menu_button("取消", y, _cancel_skill, step - 4)
		y += step
	_menu_button("待機（結束這人回合）", y, _on_wait, step - 4)
	_update_hover_info(hover_tile)

func _menu_button(text: String, y: int, cb: Callable, h: int = 36) -> Button:
	var b := Button.new()
	b.text = text
	b.position = Vector2(830, y)
	b.size = Vector2(400, h)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 17)
	_plain_button(b)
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
	if Rules.is_slowed(u):
		status += "　移動-%d（%d回）" % [Rules.slow_amount(u), int(u.get("slow_turns", 1))]
	if Rules.is_weakened(u):
		status += "　攻擊-%d（%d回）" % [Rules.atk_down_amount(u), int(u["atk_down_turns"])]
	if Rules.is_poisoned(u):
		status += "　中毒%d傷（%d回）" % [Rules.poison_amount(u), int(u["poison_turns"])]
	if Rules.is_silenced(u):
		status += "　封魔%d回（不可用技能）" % int(u["silence_turns"])
	if Rules.is_confused(u):
		status += "　混亂%d回（下回合攻擊最近單位）" % int(u["confused_turns"])
	if u.get("taunted_by", null) != null:
		status += "　被挑釁"
	if bool(u.get("stance", false)):
		status += "　守勢"
	if int(u.get("immovable_turns", 0)) > 0:
		status += "　不動如山%d回合" % int(u["immovable_turns"])
	if Rules.is_blood_raging(u):
		status += "　血怒%d回+攻%d" % [int(u["blood_rage_turns"]), Rules.blood_rage_bonus(u)]
	if Rules.is_def_down(u):
		status += "　破甲防禦-%d（%d回合）" % [Rules.def_down_amount(u), int(u["def_down_turns"])]
	if not Rules.coverer_of(u).is_empty():
		status += "　被%s掩護" % Rules.coverer_of(u)["name"]
	if bool(u.get("musou_used", false)):
		status += "　無想劍已觸發"
	if Rules.is_marked(u):
		status += "　標記傷害+%d（%d回合）" % [int(u["marked_amount"]), int(u["marked_turns"])]
	if int(u.get("rooted_turns", 0)) > 0:
		status += "　定身%d回合" % int(u["rooted_turns"])
	if Rules.has_shield(u):
		status += "　護盾%d回合（吸收一次傷害）" % int(u["shield_turns"])
	if Rules.buff_amount(u, "atk") > 0:
		status += "　攻擊+%d（%d回合）" % [Rules.buff_amount(u, "atk"), int(u["atk_up_turns"])]
	if Rules.buff_amount(u, "move") > 0:
		status += "　疾風移動+%d（%d回合）" % [Rules.buff_amount(u, "move"), int(u["move_up_turns"])]
	if Rules.buff_amount(u, "def") > 0:
		status += "　防禦+%d（%d回合）" % [Rules.buff_amount(u, "def"), int(u["def_up_turns"])]
	if bool(u.get("roar_active", false)):
		status += "　怒吼攻+40防-30（1回合）"
	if bool(u.get("sprint_active", false)):
		status += "　疾走移動+2（本回合）"
	if Rules.aim_pending(u):
		status += "　瞄準待發（下一次攻擊射程+1）"
	if Rules.sidestep_pending(u):
		status += "　側步待發（攻擊後再移動2格）"
	if Rules.hourglass_available(u):
		status += "　時之沙漏可用（攻擊後再移動，每場一次）"
	if "phoenix_feather" in u.get("items", []) and not bool(u.get("phoenix_used", false)):
		status += "　鳳凰羽毛未用（倒地以20%站起）"
	if Rules.is_terrain_free(u):
		status += "　地形自由（獵場）"
	if Rules.is_hidden(u):
		if Rules.hidden_active(map_rows, u):
			status += "　隱匿中（不可選目標）" if not bool(u.get("hidden_anywhere", false)) else "　隱匿中（不限地形）"
		else:
			status += "　隱匿潛伏（進森林生效）"
		if bool(u.get("hidden_retrigger", false)):
			status += "　濃霧可再觸發"
	if int(u["hp"]) <= 0:
		status += "　倒地（蘇生可復活）"
	var mud_note := "　泥濘%d回合（移動成本+1）" % int(muddy[u["pos"]]["turns"]) if muddy.has(u["pos"]) else ""
	var holy_zone := Rules.holy_zone_at(holy_zones, u["pos"], String(u["team"]))
	if not holy_zone.is_empty():
		mud_note += "　聖光領域%d回合" % int(holy_zone["turns"])
	if Rules.in_decay_zone(u, decay_zones):
		mud_note += "　衰弱領域防禦-%d（離開失效）" % Rules.decay_zone_amount(u, decay_zones)
	if Rules.in_dense_fog(u, fog_zones):
		mud_note += "　濃霧%d回合（不可被遠程普通攻擊選為目標）" % Rules.fog_turns_at(fog_zones, u["pos"])
	if scorched.has(u["pos"]):
		mud_note += "　焦土%d回合（防禦加成消失）" % int(scorched[u["pos"]]["turns"])
	if frozen.has(u["pos"]):
		mud_note += "　冰面%d回合（可通行）" % int(frozen[u["pos"]]["turns"]) if String(t["name"]) == "水域" else "　凍結地面%d回合（移動成本+1）" % int(frozen[u["pos"]]["turns"])
	for wp in walls.keys():
		if String(walls[wp].get("kind", "")) == "totem" and String(walls[wp].get("team", "")) == String(u["team"]) and absi(u["pos"].x - wp.x) <= 1 and absi(u["pos"].y - wp.y) <= 1:
			mud_note += "　治療圖騰範圍（回合開始回復50）"
	if traps.has(u["pos"]) and String(traps[u["pos"]]["team"]) == "ally":
		mud_note += "　我方%s陷阱%d回合" % ["強化工具" if bool(traps[u["pos"]].get("heavy", false)) else ("工具" if String(traps[u["pos"]].get("kind", "skill")) == "tool" else ""), int(traps[u["pos"]]["turns"])]
	var side_tag := "【敵方】" if u["team"] != "ally" else ("【保護對象・倒地敗北・不會移動】" if bool(u.get("protect_npc", false)) else ("【友軍 AI・不可操作】" if bool(u.get("ai_controlled", false)) else ("【客座・未正式加入】" if bool(u.get("guest", false)) else "【我方】")))
	info_label.text = "%s（%s）%s\nHP %d/%d　MP %d/%d\n攻擊 %d　防禦 %d　移動 %d　射程 %d–%d　暴擊 %d%%\n技能：%s%s\n所在格：%s（防禦 +%d）%s" % [u["name"], u["job"], side_tag, u["hp"], u["max_hp"], u["mp"], u["max_mp"], u["atk"], u["def"], u["move"], u["min_range"], Rules.effective_max_range(u), Rules.crit_rate(u), "／".join(skill_names) if not skill_names.is_empty() else "（無）", status, t["name"], t["def"], mud_note]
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
				var iicon := _item_icon_texture(it["id"])
				var box := _icon_box("" if iicon != null else it["name"], pos, Vector2(box_w, 48), Color(0.55, 0.34, 0.14), Color(0.62, 0.52, 0.30) if it["kind"] == "achievement" else Color(0.48, 0.54, 0.68), 12,
					{}, _item_tip(it), "", false, false, iicon)
				battle_item_nodes.append(box)
			else:
				var box2 := _icon_box("空", pos, Vector2(box_w, 48), Color(0.20, 0.20, 0.24), Color(0.5, 0.5, 0.55), 12,
					{}, "空的道具格。", "", false, false)
				battle_item_nodes.append(box2)

## 滑鼠停留資訊：地形效果＋紅框目標預估（第一次玩不用猜森林加成與傷害怎麼算）
func _update_hover_info(tile: Vector2i) -> void:
	if terrain_label == null or forecast_label == null:
		return
	terrain_label.text = ""
	forecast_label.text = ""
	terrain_label.visible = false
	forecast_label.visible = false
	if screen != "battle":
		return
	var s := Rules.map_size(map_rows)
	if tile.x < 0 or tile.y < 0 or tile.x >= s.x or tile.y >= s.y:
		return
	var t: Dictionary = Rules.terrain_at(map_rows, tile)
	if not t.is_empty():
		if not bool(t["passable"]):
			terrain_label.text = "地形：%s（不可通行）" % t["name"]
		elif int(t["def"]) > 0:
			terrain_label.text = "地形：%s（移動成本%d，防禦+%d，少受%d傷害）" % [t["name"], int(t["cost"]), int(t["def"]), int(t["def"])]
		elif String(t["name"]) == "草地":
			terrain_label.text = "地形：草地（可被點燃）"
		else:
			terrain_label.text = "地形：%s" % t["name"]
		# 地面狀態也要講（泥濘／凍結／焦土／燃燒），不然停在泥濘格只看到「平地」，
		# 第一次遇到不知道為什麼移動變貴；有地形適應者標明不受影響
		var ground_notes: Array = []
		var terrain_free: bool = not selected.is_empty() and ("passive_terrain_free" in selected.get("passives", []) or Rules.is_terrain_free(selected))
		if muddy.has(tile):
			ground_notes.append("泥濘%d回合（移動成本+1%s）" % [int(muddy[tile]["turns"]), "，你有地形適應不受影響" if terrain_free else ""])
		if frozen.has(tile):
			ground_notes.append("冰面%d回合（可通行）" % int(frozen[tile]["turns"]) if String(t["name"]) == "水域" else "凍結地面%d回合（移動成本+1%s）" % [int(frozen[tile]["turns"]), "，你有地形適應不受影響" if terrain_free else ""])
		if scorched.has(tile):
			ground_notes.append("焦土%d回合（地形防禦加成消失）" % int(scorched[tile]["turns"]))
		if burning.has(tile):
			ground_notes.append("燃燒%d回合（站上面每回合受傷）" % int(burning[tile]["turns"]))
		if not ground_notes.is_empty():
			terrain_label.text += "　" + "、".join(ground_notes)
	terrain_label.visible = terrain_label.text != ""
	if selected.is_empty() or state not in ["move", "action", "skill"]:
		return
	var hovered := unit_at(tile)
	# 友傷預估：不分敵我的範圍技能停在會被波及的隊友身上，先講會打掉多少，
	# 不要按下去才知道（旋風斬相鄰、修羅場十字2、天雨箭以停留格為中心的3×3）
	if state == "skill" and current_skill in ["whirlwind", "asura_field", "rain_arrow"] and not hovered.is_empty() and hovered["team"] == selected["team"]:
		var in_area := false
		if current_skill == "whirlwind":
			in_area = Rules.manhattan(selected["pos"], hovered["pos"]) == 1
		elif current_skill == "asura_field":
			in_area = hovered != selected and ((hovered["pos"] in Rules.blast_cross_tiles(map_rows, selected["pos"])) or (Rules.manhattan(selected["pos"], hovered["pos"]) == 2 and (selected["pos"].x == hovered["pos"].x or selected["pos"].y == hovered["pos"].y)))
		else:
			in_area = tile in skill_tiles_arr and hovered["pos"] in Rules.rain_area_tiles(map_rows, tile)
		if in_area:
			var fdmg := Rules.skill_damage(map_rows, selected, hovered, current_skill, walls, decay_zones, scorched, frozen)
			forecast_label.text = "注意友傷：%s會受 %d 傷害（HP %d→%d）" % [hovered["name"], fdmg, int(hovered["hp"]), maxi(0, int(hovered["hp"]) - fdmg)]
			forecast_label.visible = true
			return
	if hovered.is_empty() or hovered not in targets:
		return
	if state == "skill" and current_skill in ["minor_heal", "heal"]:
		var amt := mini(Rules.heal_received(hovered, Rules.skill_heal_amount(selected, current_skill)), int(hovered["max_hp"]) - int(hovered["hp"]))
		forecast_label.text = "預估：%s回復 %d（HP %d→%d）" % [hovered["name"], amt, int(hovered["hp"]), int(hovered["hp"]) + amt]
	elif state == "skill" and current_skill != "" and Rules.is_damage_skill(current_skill) and hovered["team"] != selected["team"]:
		var dmg := Rules.skill_damage(map_rows, selected, hovered, current_skill, walls, decay_zones, scorched, frozen)
		forecast_label.text = "預估：對%s造成 %d 傷害（暴擊%d，%d%%；HP %d→%d）" % [hovered["name"], dmg, Rules.crit_damage(dmg), Rules.crit_rate(selected), int(hovered["hp"]), maxi(0, int(hovered["hp"]) - dmg)]
	elif state in ["move", "action"] and bool(selected.get("healer", false)):
		var amt2 := mini(Rules.heal_received(hovered, Rules.heal_amount(selected)), int(hovered["max_hp"]) - int(hovered["hp"]))
		forecast_label.text = "預估：%s回復 %d（HP %d→%d）" % [hovered["name"], amt2, int(hovered["hp"]), int(hovered["hp"]) + amt2]
	elif state in ["move", "action"]:
		var dmg2 := Rules.damage(map_rows, selected, hovered, walls, decay_zones, scorched)
		forecast_label.text = "預估：對%s造成 %d 傷害（暴擊%d，%d%%；HP %d→%d）" % [hovered["name"], dmg2, Rules.crit_damage(dmg2), Rules.crit_rate(selected), int(hovered["hp"]), maxi(0, int(hovered["hp"]) - dmg2)]
	forecast_label.visible = forecast_label.text != ""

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

func downed_at(p: Vector2i) -> Dictionary:
	for u in units:
		if u["hp"] <= 0 and u["pos"] == p:
			return u
	return {}

func _unhandled_input(event: InputEvent) -> void:
	if screen == "dialogue":
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_advance_dialogue()
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_advance_dialogue()
		return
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
	if event is InputEventMouseMotion:
		var ht := pixel_to_tile(event.position)
		if ht != hover_tile:
			hover_tile = ht
			_update_hover_info(ht)
			queue_redraw()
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
			if bool(clicked.get("protect_npc", false)):
				_update_status("%s受傷坐著、不會移動；他倒地就敗北，治療師可治療他" % clicked["name"])
			elif bool(clicked.get("ai_controlled", false)):
				_update_status("%s是友軍 AI，不能操作；我方行動完、敵方行動前會自動行動" % clicked["name"])
			if clicked["team"] == "ally" and not clicked["acted"] and not bool(clicked.get("ai_controlled", false)) and Rules.is_confused(clicked):
				_run_confused_ally(clicked) # 混亂：點選即自動朝最近單位移動＋普攻（可先用隊友淨化再點）
			elif clicked["team"] == "ally" and not clicked["acted"] and not bool(clicked.get("ai_controlled", false)):
				_select(clicked)
		elif not downed_at(tile).is_empty():
			_refresh_info(downed_at(tile)) # 點倒地單位看資訊（蘇生目標位置）
	elif state == "move":
		if not clicked.is_empty() and clicked in targets:
			_ally_act(clicked, "")
		elif reachable.has(tile) and clicked.is_empty():
			_move_selected(tile)
		elif not clicked.is_empty():
			_refresh_info(clicked)
			if clicked["team"] == "ally" and not clicked["acted"] and not bool(clicked.get("ai_controlled", false)) and clicked != selected and Rules.is_confused(clicked):
				_run_confused_ally(clicked)
			elif clicked["team"] == "ally" and not clicked["acted"] and not bool(clicked.get("ai_controlled", false)) and clicked != selected:
				_select(clicked)
	elif state == "sidestep":
		if tile == selected["pos"]:
			_finish_unit() # 側步原地結束
		elif reachable.has(tile) and clicked.is_empty():
			selected["pos"] = tile
			if _check_trap_landing(selected) and int(selected["hp"]) <= 0:
				_finish_unit()
				return
			_check_holy_entry(selected)
			_finish_unit()
		elif not clicked.is_empty():
			_refresh_info(clicked)
	elif state == "action":
		if not clicked.is_empty() and clicked in targets:
			_ally_act(clicked, "")
		elif not clicked.is_empty():
			_refresh_info(clicked)
	elif state == "skill":
		if current_tool != "" and tile in skill_tiles_arr:
			# 陷阱／路障點空格、煙霧點中心格（可有單位）、繩索點目標敵人格
			_ally_act_tool(tile)
		elif current_skill == "revive":
			var revived := false
			for u in targets:
				if u["pos"] == tile:
					_ally_act(u, current_skill, tile)
					revived = true
					break
			if not revived and not downed_at(tile).is_empty():
				_refresh_info(downed_at(tile))
		elif current_skill == "grapple_throw" and not pending_grapple_target.is_empty():
			if tile in skill_tiles_arr and clicked.is_empty():
				_ally_act(pending_grapple_target, current_skill, tile)
			elif not clicked.is_empty():
				_refresh_info(clicked)
		elif current_skill == "grapple_throw" and not clicked.is_empty() and clicked in targets:
			pending_grapple_target = clicked
			skill_tiles_arr = Rules.grapple_landing_tiles(map_rows, selected, units, walls, frozen)
			targets = [clicked]
			_update_status("%s：擒抱投擲 — %s；右鍵取消" % [selected["name"], ("點%d格內空地為落點（落點相鄰單位不分敵我受傷）" % Rules.grapple_range(selected)) if not skill_tiles_arr.is_empty() else "沒有可投擲的落點"])
			queue_redraw()
		elif current_skill == "retreat_shot" and not pending_retreat_target.is_empty():
			if tile in skill_tiles_arr and clicked.is_empty():
				_ally_act(pending_retreat_target, current_skill, tile)
			elif not clicked.is_empty():
				_refresh_info(clicked)
		elif current_skill == "retreat_shot" and not clicked.is_empty() and clicked in targets:
			var landings := Rules.retreat_landing_tiles(map_rows, selected, clicked, units, walls, frozen)
			if landings.is_empty():
				# 無合法落點：停在第一段選擇、不施放不扣MP，可改選目標或右鍵取消
				_update_status("%s：退射沒有可退落點，改選目標或右鍵取消" % selected["name"])
			else:
				pending_retreat_target = clicked
				skill_tiles_arr = landings
				targets = [clicked]
				_update_status("%s：退射 — 點空地為退的落點（更遠離目標）；右鍵取消" % selected["name"])
			queue_redraw()
		elif current_skill == "trap" and tile in skill_tiles_arr and clicked.is_empty():
			_ally_act(selected, current_skill, tile)
		elif current_skill in ["gale_combo", "double_arrow"] and not pending_combo_target.is_empty():
			if not clicked.is_empty() and clicked in targets:
				_ally_act(pending_combo_target, current_skill, tile)
			elif not clicked.is_empty():
				_refresh_info(clicked)
		elif current_skill in ["gale_combo", "double_arrow"] and not clicked.is_empty() and clicked in targets:
			pending_combo_target = clicked
			_update_status("%s：%s — 再點第二擊目標（可同目標、可換目標）；右鍵取消" % [selected["name"], Rules.skill_def(current_skill)["name"]])
			queue_redraw()
		elif current_skill == "cross_heal" and tile in skill_tiles_arr:
			_ally_act(selected, current_skill, tile)
		elif current_skill == "chain_blessing" and tile in skill_tiles_arr:
			# 連鎖祝福點中心格施放（十字內我方攻防提升；停留看十字預覽）
			_ally_act(selected, current_skill, tile)
		elif current_skill == "mana_song" and (tile in skill_tiles_arr or tile == selected["pos"]):
			if Rules.song_castable(selected, units):
				_ally_act(selected, current_skill)
			else:
				_update_status("%s：回魔之歌周圍2格內沒有缺MP的隊友，先移動或取消" % selected["name"])
		elif current_skill == "thrust" and tile in skill_tiles_arr and not Rules.thrust_units(map_rows, selected, units, tile, walls).is_empty():
			_ally_act(selected, current_skill, tile)
		elif current_skill == "blast_arrow" and tile in skill_tiles_arr:
			# 爆裂箭點命中格施放（格上有單位也算點該格，不需點空地）
			_ally_act(selected, current_skill, tile)
		elif current_skill == "decay_field" and tile in skill_tiles_arr:
			# 衰弱領域點中心格施放（可空格／單位格；3×3內敵人防禦下降，隊友不受影響）
			_ally_act(selected, current_skill, tile)
		elif current_skill == "poison_fog" and tile in skill_tiles_arr:
			# 毒霧點中心格施放（可空格／單位格；十字只毒敵人，隊友不受影響）
			_ally_act(selected, current_skill, tile)
		elif current_skill == "suppression_shot" and tile in skill_tiles_arr:
			# 牽制射擊點中心格施放（可空格／單位格；十字傷敵緩速，隊友不受影響）
			_ally_act(selected, current_skill, tile)
		elif current_skill == "flame_cross" and tile in skill_tiles_arr:
			# 烈焰十字點中心格施放（格上有單位也算點該格；十字傷敵、草地擴散點燃）
			_ally_act(selected, current_skill, tile)
		elif current_skill == "meteor" and tile in skill_tiles_arr:
			# 隕石點區域中心施放（格上有單位也算點該格；只傷敵人，區域變焦土）
			_ally_act(selected, current_skill, tile)
		elif current_skill == "rain_arrow" and tile in skill_tiles_arr:
			# 天雨箭點區域中心施放（格上有單位也算點該格；區域不分敵我，含自己）
			_ally_act(selected, current_skill, tile)
		elif current_skill == "fire_spark" and tile in skill_tiles_arr:
			# 火花點格施放（格上有敵人＝傷害＋點燃該格；空草地／森林格＝只點燃）
			_ally_act(selected, current_skill, tile)
		elif current_skill == "ice_cone" and tile in skill_tiles_arr:
			# 冰錐點格施放（格上有敵人＝傷害＋緩速；空水面格＝只凍結成冰面）
			_ally_act(selected, current_skill, tile)
		elif current_skill in ["sword_wave", "pierce_arrow", "city_wall", "leap_strike", "iron_push", "earth_wall"] and clicked.is_empty() and tile in skill_tiles_arr:
			# 格子目標技能：點範圍內空格施放（劍氣／貫穿箭點方向、城牆點中心、跳劈點落點、鐵壁推進點方向）
			_ally_act(selected, current_skill, tile)
		elif current_skill == "blizzard" and (tile in skill_tiles_arr or tile == selected["pos"]):
			if Rules.blizzard_castable(map_rows, selected, units, walls):
				_ally_act(selected, current_skill)
			else:
				_update_status("%s：暴風雪環形2-4內沒有敵人或水面，先移動或取消" % selected["name"])
		elif not clicked.is_empty() and clicked in targets and current_skill not in ["whirlwind", "asura_field"]:
			_ally_act(clicked, current_skill, tile)
		elif current_skill in ["whirlwind", "asura_field"] and targets.is_empty() and (tile in skill_tiles_arr or tile == selected["pos"]):
			_update_status("%s：%s範圍內沒有單位，先移動或取消" % [selected["name"], Rules.skill_def(current_skill)["name"]])
		elif current_skill in ["taunt", "stance", "immovable", "whirlwind", "blood_rage", "asura_field", "forest_hide", "holy_field", "hunting_ground", "hero_epic", "roar", "sidestep", "aim", "sprint"] and (tile in skill_tiles_arr or tile == selected["pos"]):
			_ally_act(selected, current_skill)
		elif not moved and reachable.has(tile) and clicked.is_empty():
			_move_selected(tile)
		elif not clicked.is_empty():
			_refresh_info(clicked)
			if not moved and clicked["team"] == "ally" and not clicked["acted"] and not bool(clicked.get("ai_controlled", false)) and clicked != selected:
				_select(clicked)

func _select(u: Dictionary) -> void:
	selected = u
	moved = false
	origin_pos = u["pos"]
	current_skill = ""
	current_tool = ""
	pending_grapple_target = {}
	pending_combo_target = {}
	pending_retreat_target = {}
	skill_tiles_arr = []
	reachable = Rules.move_range(map_rows, u, units, walls, muddy, frozen)
	targets = Rules.action_targets(u, units, walls, map_rows, fog_zones)
	state = "move"
	end_turn_armed = false
	restart_armed = false
	_refresh_info(u)
	if not targets.is_empty():
		_update_status("%s：點藍格移動，或點紅框%s（停留看預估）" % [u["name"], "治療" if u["healer"] else "攻擊"])
	elif u["healer"]:
		_update_status("%s：點藍格移動；附近沒有受傷隊友可治療" % u["name"])
	else:
		_update_status("%s：點藍格移動；紅／紫格是攻擊範圍，範圍內敵人有紅框" % u["name"])
	_rebuild_menu()
	_update_hover_info(hover_tile)
	queue_redraw()

func _cancel_or_undo() -> void:
	# 右鍵/Esc：技能選擇中先取消技能；已移動未行動則還原移動；未移動則取消選取。
	# 已攻擊/行動的單位無法再選取，故不存在攻擊後還原。
	if state == "sidestep":
		_finish_unit() # 側步取消＝原地結束回合
	elif state == "skill":
		_cancel_skill()
	elif moved and state == "action" and not selected.is_empty():
		selected["pos"] = origin_pos
		moved = false
		current_skill = ""
		current_tool = ""
		skill_tiles_arr = []
		reachable = Rules.move_range(map_rows, selected, units, walls, muddy, frozen)
		targets = Rules.action_targets(selected, units, walls, map_rows, fog_zones)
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
	current_tool = ""
	state = "select"
	_update_status("我方回合：點選我方單位（每人移動＋一次行動）")
	_rebuild_menu()
	_update_hover_info(hover_tile)
	queue_redraw()

## 移動／位移落點踩陷阱（己方陷阱不觸發）；回傳是否觸發
func _check_trap_landing(u: Dictionary) -> bool:
	var effects := Rules.check_trap(map_rows, u, traps, decay_zones, scorched)
	for e in effects:
		_add_floater(e["unit"]["pos"], e["text"], Color(0.95, 0.75, 0.2) if e["kind"] == "status" else Color(0.9, 0.2, 0.2))
	if not effects.is_empty():
		_update_status("%s 踩到陷阱！" % u["name"])
		queue_redraw()
	return not effects.is_empty()

func _move_selected(tile: Vector2i) -> void:
	selected["pos"] = tile
	moved = true
	if _check_trap_landing(selected) and int(selected["hp"]) <= 0:
		_finish_unit() # 踩陷阱倒地：回合結束（勝敗由 _finish_unit 檢查）
		return
	_check_holy_entry(selected) # 站入聖光領域回復（陷阱先結算、倒地不觸發）
	reachable = {}
	if state == "skill":
		_recompute_skill()
		if current_tool != "":
			_update_status("%s：工具：%s — %s；右鍵取消" % [selected["name"], Rules.tool_def(current_tool)["name"], _tool_hint(current_tool)])
		else:
			_update_status("%s：%s — 點紅框目標" % [selected["name"], Rules.skill_def(current_skill)["name"]])
	else:
		state = "action"
		targets = Rules.action_targets(selected, units, walls, map_rows, fog_zones)
		if not targets.is_empty():
			_update_status("%s：點紅框%s，或右鍵還原移動" % [selected["name"], "治療" if selected["healer"] else "攻擊"])
		elif selected["healer"]:
			_update_status("%s：附近沒有受傷隊友；可選右側行動、待機，或右鍵還原移動" % selected["name"])
		else:
			_update_status("%s：攻擊範圍內沒有敵人；可選右側技能、待機，或右鍵還原移動" % selected["name"])
	_refresh_info(selected)
	_rebuild_menu()
	_update_hover_info(hover_tile)
	queue_redraw()

## 站入聖光領域觸發（移動落點；位移落點在 Rules.apply_skill 內處理）
func _check_holy_entry(u: Dictionary) -> void:
	for e in Rules.holy_field_heal(u, holy_zones):
		_add_floater(e["unit"]["pos"], e["text"], Color(0.2, 0.8, 0.3) if e["kind"] == "heal" else Color(0.95, 0.75, 0.2))
		queue_redraw()

func _on_normal_chosen() -> void:
	current_skill = ""
	current_tool = ""
	skill_tiles_arr = []
	state = "action" if moved else "move"
	targets = Rules.action_targets(selected, units, walls, map_rows, fog_zones)
	if not targets.is_empty():
		_update_status("%s：點紅框目標（停留看預估）" % selected["name"])
	elif selected["healer"]:
		_update_status("%s：射程內沒有受傷隊友%s" % [selected["name"], "，先點藍格移動" if not moved else "；可待機或右鍵還原移動"])
	else:
		_update_status("%s：射程%d-%d內沒有敵人%s" % [selected["name"], Rules.effective_min_range(selected), Rules.effective_max_range(selected), "，先點藍格移動" if not moved else "；可待機或右鍵還原移動"])
	_rebuild_menu()
	_update_hover_info(hover_tile)
	queue_redraw()

func _on_skill_chosen(skill_id: String) -> void:
	if selected.is_empty():
		return
	if skill_id == "sprint" and moved:
		_update_status("%s：已移動，疾走須在移動前施放（或右鍵還原移動）" % selected["name"])
		return
	if not Rules.can_use_skill(selected, skill_id):
		if Rules.is_self_buff(skill_id) and Rules.self_buff_used(selected):
			_update_status("%s：本回合已用過" % selected["name"])
		return
	current_skill = skill_id
	current_tool = ""
	pending_grapple_target = {}
	pending_combo_target = {}
	pending_retreat_target = {}
	state = "skill"
	_recompute_skill()
	var def: Dictionary = Rules.skill_def(skill_id)
	var hint := "點紅框目標施放"
	if skill_id in ["taunt", "stance", "immovable", "blood_rage"]:
		hint = "點自身或紅格範圍施放"
	elif skill_id == "whirlwind":
		hint = "點自身或紅格施放（周圍不分敵我）"
	elif skill_id == "asura_field":
		hint = "點自身或紅格施放（十字2不分敵我，自己HP降至1）"
	elif skill_id == "armor_break":
		hint = "點相鄰敵人，防禦下降2回合"
	elif skill_id == "swallow_return":
		hint = "點相鄰敵人，攻擊後與其交換位置"
	elif skill_id == "grapple_throw":
		hint = "先點相鄰敵人，再點落點"
	elif skill_id == "gale_combo":
		hint = "先點相鄰敵人，再點第二擊目標（可同目標）"
	elif skill_id == "double_arrow":
		hint = "先點射程內敵人，再點第二箭目標（可同目標）"
	elif skill_id == "sword_wave":
		hint = "點直線4格內方向施放（穿透不分敵我，隊友紅框警示）"
	elif skill_id == "pierce_arrow":
		hint = "點直線5格內方向施放（穿透不分敵我，隊友紅框警示）"
	elif skill_id == "cross_heal":
		hint = "點射程0-2中心，十字內友軍回復（停留看十字）"
	elif skill_id == "thrust":
		hint = "點方向施放，只打該方向直線2格（停留看方向）"
	elif skill_id == "blast_arrow":
		hint = "點射程2-3命中格，十字傷敵並點燃草地（滑鼠停留看十字範圍）"
	elif skill_id == "rain_arrow":
		hint = "點射程4內中心，3×3不分敵我、平地／草地泥濘移動+1（停留看範圍）"
	elif skill_id == "musou_blade":
		hint = "點相鄰敵人，擊殺再行動"
	elif skill_id == "fire_spark":
		hint = "點敵人或空草地／森林格"
	elif skill_id == "ice_cone":
		hint = "點敵人緩速，或點空水面凍成冰面"
	elif skill_id == "earth_wall":
		hint = "點2格內空地築土牆（只擋移動）"
	elif skill_id == "flame_cross":
		hint = "點1-3中心，十字傷敵、草地擴散點燃（停留看範圍）"
	elif skill_id == "mark":
		hint = "點射程2-4敵人標記（我方傷害+30）"
	elif skill_id == "retreat_shot":
		hint = "先點射程2-3敵人，再點退的落點"
	elif skill_id == "trap":
		hint = "點相鄰空格放陷阱（敵方看不見）"
	elif skill_id == "forest_hide":
		hint = "點自身施放（煙霧／濃霧不限森林）"
	elif skill_id == "suppression_shot":
		hint = "點中心（停留看十字，隊友不受影響）"
	elif skill_id == "purify":
		hint = "點有負面狀態的隊友（含自己）解除一個"
	elif skill_id == "sanctuary":
		hint = "點尚無護盾的隊友（含自己）上護盾"
	elif skill_id == "inspire":
		hint = "點隊友（含自己）攻擊+30"
	elif skill_id == "swift_blessing":
		hint = "點隊友（含自己）移動+2"
	elif skill_id == "aegis_blessing":
		hint = "點隊友（含自己）防禦+40"
	elif skill_id == "chain_blessing":
		hint = "點中心（停留看十字）"
	elif skill_id == "mana_song":
		hint = "點自身或紅格施放，周圍2格我方回MP"
	elif skill_id == "re_action":
		hint = "點已行動隊友（同回合不可連續）"
	elif skill_id == "weaken":
		hint = "點射程1-3敵人，攻擊下降2回合"
	elif skill_id == "slow_curse":
		hint = "點射程1-3敵人，移動下降2回合"
	elif skill_id == "poison_fog":
		hint = "點中心（停留看十字，隊友不受影響）"
	elif skill_id == "silence":
		hint = "點射程1-3敵人，2回合不可使用技能"
	elif skill_id == "confusion":
		hint = "點射程1-3敵人，下回合攻擊最近單位（不分敵我）"
	elif skill_id == "lightning_chain":
		hint = "停留看跳躍目標"
	elif skill_id == "decay_field":
		hint = "點射程3內中心（停留看3×3，隊友不受影響）"
	elif skill_id == "fate_reversal":
		hint = "點有增益或護盾的敵人"
	elif skill_id == "revive":
		hint = "點相鄰倒地隊友復活（本回合不可行動）" if not targets.is_empty() else "相鄰沒有可復活的倒地隊友，先移動或取消"
	elif skill_id == "holy_field":
		hint = "點自身施放"
	elif skill_id == "hunting_ground":
		hint = "點自身施放"
	elif skill_id == "hero_epic":
		hint = "點自身施放"
	elif skill_id == "meteor":
		hint = "點中心（停留看3×3，隊友不受傷）"
	elif skill_id == "blizzard":
		hint = "點自身或紅格施放（環形2-4傷敵緩速、凍結水面）"
	elif Rules.is_self_buff(skill_id):
		hint = "點自身施放" + ("；疾走後藍格立即擴大" if skill_id == "sprint" else ("；瞄準後紅格射程+1" if skill_id == "aim" else ("；攻擊後再移動2格" if skill_id == "sidestep" else "")))
	elif skill_id == "cover":
		hint = "點相鄰隊友交換位置並掩護"
	elif skill_id == "iron_push":
		hint = "點直線1-2格方向推進"
	elif skill_id == "city_wall":
		hint = "點相鄰格築牆（牆與你垂直）"
	elif skill_id == "leap_strike":
		hint = "點2格內空地跳劈"
	elif not moved:
		hint += "，或先點藍格移動"
	_update_status("%s：%s（MP %d）%s — %s；右鍵取消" % [selected["name"], def["name"], def["mp"], String(def["desc"]).split("；")[0], hint]) # 狀態列只放說明第一句，完整說明在選單 hover
	_rebuild_menu()
	queue_redraw()

func _recompute_skill() -> void:
	if current_tool != "":
		skill_tiles_arr = Rules.tool_tiles(map_rows, selected, current_tool, units, walls, frozen, traps)
		targets = Rules.tool_targets(map_rows, selected, current_tool, units, walls, frozen)
	else:
		skill_tiles_arr = Rules.skill_tiles(map_rows, selected, current_skill, units, walls, frozen, traps)
		targets = Rules.skill_targets(map_rows, selected, units, current_skill, walls, frozen, traps)

func _tool_hint(tool_id: String) -> String:
	match tool_id:
		"trap_tool":
			return "點相鄰空格佈置陷阱（敵方看不見）"
		"heavy_trap_tool":
			return "點相鄰空格佈置強化陷阱（敵方看不見）"
		"smoke_tool":
			return "點射程1-3中心，十字敵人攻擊-20（停留看預覽）"
		"rope":
			return "點射程2-4敵人拉近2格（停留看落點）"
		"grapple_hook":
			return "點射程2-5敵人拉近3格（停留看落點）"
		"fire_oil":
			return "點射程1-2草地／森林格點燃"
		"freeze_device":
			return "點射程1-2水面／地面格凍結"
		"heal_totem":
			return "點相鄰空格放圖騰（停留看3×3回復範圍）"
		"dense_fog_device":
			return "點射程0-3中心放濃霧十字（停留看預覽）"
		"first_aid_kit":
			return "點相鄰未滿血友軍或自己回復"
		_:
			return "點相鄰空格放置路障（只擋移動）"

## 工具行動選格（比照技能：範圍高亮、右鍵／Esc 取消、可先移動再用；
## 不耗 MP、封魔不擋，佔一次行動）
func _on_tool_chosen(tool_id: String) -> void:
	if selected.is_empty() or not Rules.can_use_tool(selected, tool_id):
		return
	current_tool = tool_id
	current_skill = ""
	pending_grapple_target = {}
	pending_combo_target = {}
	pending_retreat_target = {}
	state = "skill"
	_recompute_skill()
	var hint := _tool_hint(tool_id)
	if not moved:
		hint += "，或先點藍格移動"
	_update_status("%s：工具：%s — %s；右鍵取消" % [selected["name"], Rules.tool_def(tool_id)["name"], hint])
	_rebuild_menu()
	queue_redraw()

## 工具行動演出（非傷害：不判暴擊、不解除隱匿、不算 struck，結算在 _finish_presentation）
func _ally_act_tool(cast_pos: Vector2i) -> void:
	pres = {"attacker": selected, "target": selected, "amount": 0, "heal": false, "skill": "", "tool": current_tool, "label": "%s！" % Rules.tool_def(current_tool)["name"], "t": 0.0, "cast_target": selected, "crit": false, "cast_pos": cast_pos}
	state = "presentation"
	for n in ui_nodes:
		n.visible = false
	for n in menu_nodes:
		n.visible = false
	for n in battle_item_nodes:
		n.visible = false
	targets = []
	queue_redraw()

func _cancel_skill() -> void:
	current_skill = ""
	current_tool = ""
	pending_grapple_target = {}
	pending_combo_target = {}
	pending_retreat_target = {}
	skill_tiles_arr = []
	state = "action" if moved else "move"
	targets = Rules.action_targets(selected, units, walls, map_rows, fog_zones)
	_update_status("%s：已取消" % selected["name"])
	_rebuild_menu()
	queue_redraw()

func _ally_act(target: Dictionary, skill_id: String, cast_pos: Vector2i = Vector2i(-999, -999)) -> void:
	var amount := 0
	var heal := false
	var label := ""
	if skill_id == "":
		if selected["healer"]:
			amount = mini(Rules.heal_received(target, Rules.heal_amount(selected)), target["max_hp"] - target["hp"])
			heal = true
		else:
			amount = Rules.damage(map_rows, selected, target, walls, decay_zones, scorched)
	elif skill_id in ["minor_heal", "heal"]:
		amount = Rules.skill_heal_amount(selected, skill_id)
		heal = true
		label = Rules.skill_def(skill_id)["name"]
	elif skill_id == "cross_heal":
		amount = Rules.skill_heal_amount(selected, skill_id)
		heal = true
		label = "範圍治療！"
		for u in Rules.cross_heal_units(map_rows, selected, units, cast_pos):
			target = u
			break
	elif skill_id == "thrust":
		label = "突刺！"
		for u in Rules.thrust_units(map_rows, selected, units, cast_pos, walls):
			amount = Rules.skill_damage(map_rows, selected, u, skill_id, walls, decay_zones, scorched)
			target = u
			break
	elif skill_id == "taunt":
		label = "挑釁！"
	elif skill_id == "stance":
		label = "守勢！"
	elif skill_id == "cover":
		label = "掩護！"
	elif skill_id == "immovable":
		label = "不動如山！"
	elif skill_id == "city_wall":
		label = "城牆！"
	elif skill_id == "blood_rage":
		label = "血怒！"
	elif skill_id == "whirlwind":
		label = "旋風斬！"
		for u in units:
			if u["hp"] > 0 and u != selected and Rules.manhattan(selected["pos"], u["pos"]) == 1:
				amount = Rules.skill_damage(map_rows, selected, u, skill_id, walls, decay_zones, scorched)
				target = u
				break
	elif skill_id == "asura_field":
		label = "修羅場！"
		for u in Rules.skill_targets(map_rows, selected, units, skill_id, walls):
			amount = Rules.skill_damage(map_rows, selected, u, skill_id, walls, decay_zones, scorched)
			target = u
			break
	elif skill_id == "armor_break":
		label = "破甲斬！"
		amount = Rules.skill_damage(map_rows, selected, target, skill_id, walls, decay_zones, scorched)
	elif skill_id == "swallow_return":
		label = "燕返！"
		amount = Rules.skill_damage(map_rows, selected, target, skill_id, walls, decay_zones, scorched)
	elif skill_id == "musou_blade":
		label = "無想劍！"
		amount = Rules.skill_damage(map_rows, selected, target, skill_id, walls, decay_zones, scorched)
	elif skill_id == "earth_wall":
		label = "土牆！"
	elif skill_id == "mark":
		label = "標記！"
	elif skill_id == "trap":
		label = "陷阱！"
	elif skill_id == "forest_hide":
		label = "林間隱匿！"
	elif skill_id == "purify":
		label = "淨化！"
	elif skill_id == "sanctuary":
		label = "庇護！"
	elif skill_id == "inspire":
		label = "鼓舞！"
	elif skill_id == "swift_blessing":
		label = "疾風祝福！"
	elif skill_id == "aegis_blessing":
		label = "鐵壁祝福！"
	elif skill_id == "chain_blessing":
		label = "連鎖祝福！"
	elif skill_id == "mana_song":
		label = "回魔之歌！"
	elif skill_id == "re_action":
		label = "再行動！"
	elif skill_id == "weaken":
		label = "弱化！"
	elif skill_id == "slow_curse":
		label = "緩速咒！"
	elif skill_id == "revive":
		label = "蘇生！"
		amount = Rules.revive_hp(target)
		heal = true
	elif skill_id == "holy_field":
		label = "聖光領域！"
		amount = Rules.skill_heal_amount(selected, skill_id)
		heal = true
	elif skill_id == "silence":
		label = "封魔！"
	elif skill_id == "confusion":
		label = "混亂！"
	elif skill_id == "lightning_chain":
		label = "雷鏈！"
		amount = Rules.skill_damage(map_rows, selected, target, skill_id, walls, decay_zones, scorched, frozen)
	elif skill_id == "fate_reversal":
		label = "命運逆轉！"
	elif skill_id == "decay_field":
		label = "衰弱領域！"
		# 演出對象：區域內第一名敵人（沒有就對自己）；cast_target 保持 selected
		for u in Rules.decay_field_units(map_rows, selected, units, cast_pos):
			target = u
			break
	elif skill_id == "poison_fog":
		label = "毒霧！"
		# 演出對象：十字內第一名敵人；cast_target 保持 selected
		for u in Rules.poison_fog_units(map_rows, selected, units, cast_pos):
			target = u
			break
	elif skill_id == "suppression_shot":
		label = "牽制射擊！"
		# 演出對象：十字內第一名敵人；cast_target 保持 selected
		var scross := Rules.suppression_cross_tiles(map_rows, cast_pos)
		for u in units:
			if u["hp"] > 0 and u["team"] != selected["team"] and u["pos"] in scross:
				amount = Rules.skill_damage(map_rows, selected, u, skill_id, walls, decay_zones, scorched)
				target = u
				break
	elif skill_id == "retreat_shot":
		label = "退射！"
		amount = Rules.skill_damage(map_rows, selected, target, skill_id, walls, decay_zones, scorched)
	elif skill_id == "flame_cross":
		label = "烈焰十字！"
		# 演出對象：十字內第一名敵人（純點燃地形時沒有，amount維持0不判暴擊）；cast_target 保持 selected
		var fcross := Rules.flame_cross_tiles(map_rows, cast_pos)
		for u in units:
			if u["hp"] > 0 and u["team"] != selected["team"] and u["pos"] in fcross:
				amount = Rules.skill_damage(map_rows, selected, u, skill_id, walls, decay_zones, scorched)
				target = u
				break
	elif skill_id == "blizzard":
		label = "暴風雪！"
		# 演出對象：環內第一名敵人（純凍結水面時沒有，amount維持0不判暴擊）；cast_target 保持 selected
		for u in Rules.skill_targets(map_rows, selected, units, skill_id, walls):
			amount = Rules.skill_damage(map_rows, selected, u, skill_id, walls, decay_zones, scorched)
			target = u
			break
	elif skill_id == "ice_cone":
		label = "冰錐！"
		# 演出對象：命中格上的敵人（純凍結水面時沒有，amount維持0不判暴擊）；cast_target 保持 selected
		var ice_victim := unit_at(cast_pos)
		if not ice_victim.is_empty() and ice_victim["team"] != selected["team"]:
			amount = Rules.skill_damage(map_rows, selected, ice_victim, skill_id, walls, decay_zones, scorched)
			target = ice_victim
	elif skill_id == "fire_spark":
		label = "火花！"
		# 演出對象：命中格上的敵人（純點燃空地時沒有，amount維持0不判暴擊）；cast_target 保持 selected
		var victim := unit_at(cast_pos)
		if not victim.is_empty() and victim["team"] != selected["team"]:
			amount = Rules.skill_damage(map_rows, selected, victim, skill_id, walls, decay_zones, scorched)
			target = victim
	elif skill_id == "grapple_throw":
		label = "擒抱投擲！"
		amount = Rules.skill_damage(map_rows, selected, target, skill_id, walls, decay_zones, scorched)
	elif skill_id == "gale_combo":
		label = "疾風連斬！"
		amount = Rules.skill_damage(map_rows, selected, target, skill_id, walls, decay_zones, scorched)
	elif skill_id == "double_arrow":
		label = "連珠箭！"
		amount = Rules.skill_damage(map_rows, selected, target, skill_id, walls, decay_zones, scorched)
	elif skill_id in ["sword_wave", "pierce_arrow"]:
		label = "%s！" % Rules.skill_def(skill_id)["name"]
		# 演出對象：該方向直線上第一名單位（沒有就對自己）；cast_target 保持 selected
		var line_units := Rules.sword_wave_units(map_rows, selected, units, cast_pos, walls) if skill_id == "sword_wave" else Rules.pierce_arrow_units(map_rows, selected, units, cast_pos, walls)
		for u in line_units:
			amount = Rules.skill_damage(map_rows, selected, u, skill_id, walls, decay_zones, scorched)
			target = u
			break
	elif skill_id == "blast_arrow":
		label = "爆裂箭！"
		# 演出對象：十字內第一名敵人（純點燃地形時沒有，amount 維持0不判暴擊）；cast_target 保持 selected
		var cross := Rules.blast_cross_tiles(map_rows, cast_pos)
		for u in units:
			if u["hp"] > 0 and u["team"] != selected["team"] and u["pos"] in cross:
				amount = Rules.skill_damage(map_rows, selected, u, skill_id, walls, decay_zones, scorched)
				target = u
				break
	elif skill_id in ["roar", "sidestep", "aim", "sprint"]:
		label = "%s！" % Rules.skill_def(skill_id)["name"]
	elif skill_id == "hunting_ground":
		label = "獵場！"
	elif skill_id == "hero_epic":
		label = "英雄史詩！"
	elif skill_id == "meteor":
		label = "隕石！"
		# 演出對象：區域內第一名敵人（純鋪焦土時沒有，amount維持0不判暴擊）；cast_target 保持 selected
		var marea := Rules.meteor_area_tiles(map_rows, cast_pos)
		for u in units:
			if u["hp"] > 0 and u["team"] != selected["team"] and u["pos"] in marea:
				amount = Rules.skill_damage(map_rows, selected, u, skill_id, walls, decay_zones, scorched)
				target = u
				break
	elif skill_id == "rain_arrow":
		label = "天雨箭！"
		# 演出對象：區域內第一名敵人（沒有敵人時取區域內第一名單位；純鋪泥濘時沒有，amount維持0不判暴擊）
		var area := Rules.rain_area_tiles(map_rows, cast_pos)
		for u in units:
			if u["hp"] > 0 and u["team"] != selected["team"] and u["pos"] in area:
				amount = Rules.skill_damage(map_rows, selected, u, skill_id, walls, decay_zones, scorched)
				target = u
				break
		if amount == 0:
			for u in units:
				if u["hp"] > 0 and u["pos"] in area:
					amount = Rules.skill_damage(map_rows, selected, u, skill_id, walls, decay_zones, scorched)
					target = u
					break
	elif skill_id == "leap_strike":
		label = "跳劈！"
		# 演出對象：落點相鄰的第一名敵人（沒有就對自己）；cast_target 保持 selected
		for u in units:
			if u["hp"] > 0 and u["team"] != selected["team"] and Rules.manhattan(cast_pos, u["pos"]) == 1:
				target = u
				break
	elif skill_id == "iron_push":
		label = "鐵壁推進！"
		var dest: Vector2i = cast_pos if cast_pos.x > -900 else target["pos"]
		var delta: Vector2i = dest - selected["pos"]
		var dir := Vector2i(signi(delta.x), signi(delta.y))
		for step in [1, 2]:
			var foe := unit_at(selected["pos"] + dir * step)
			if not foe.is_empty() and foe["team"] != selected["team"]:
				amount = Rules.skill_damage(map_rows, selected, foe, skill_id, walls, decay_zones, scorched)
				target = foe
				break
	else:
		amount = Rules.skill_damage(map_rows, selected, target, skill_id, walls, decay_zones, scorched)
		label = Rules.skill_def(skill_id)["name"]
	# 暴擊【已定】：必中、基礎暴擊率10%、1.5倍；一次行動一判，先判定讓橫幅與結算一致。治療不暴擊。
	var crit := false
	if not heal and amount > 0:
		crit = Rules.roll_crit(rng, selected)
		if crit:
			amount = Rules.crit_damage(amount)
			label = (label + " " if label != "" else "") + "暴擊！"
	var pres_target := target
	if skill_id in ["taunt", "asura_field"] and target == selected and not targets.is_empty():
		pres_target = targets[0]
	var cast_target := selected if skill_id in ["whirlwind", "blood_rage", "leap_strike", "city_wall", "iron_push", "asura_field", "sword_wave", "pierce_arrow", "blast_arrow", "rain_arrow", "fire_spark", "ice_cone", "earth_wall", "flame_cross", "blizzard", "trap", "suppression_shot", "cross_heal", "thrust", "chain_blessing", "mana_song", "poison_fog", "holy_field", "decay_field", "meteor", "hunting_ground", "hero_epic"] else target
	pres = {"attacker": selected, "target": pres_target, "amount": amount, "heal": heal, "skill": skill_id, "label": label, "t": 0.0, "cast_target": cast_target, "crit": crit, "cast_pos": cast_pos}
	state = "presentation"
	for n in ui_nodes:
		n.visible = false
	for n in menu_nodes:
		n.visible = false
	for n in battle_item_nodes:
		n.visible = false
	targets = []
	queue_redraw()

func _finish_presentation() -> void:
	if state != "presentation":
		return
	var target: Dictionary = pres["target"]
	var react := false
	var react_target: Dictionary = {}
	if String(pres.get("tool", "")) != "":
		var tresult := Rules.apply_tool(map_rows, pres["attacker"], units, pres["tool"], pres.get("cast_pos", Vector2i(-999, -999)), walls, frozen, traps, decay_zones, scorched, holy_zones, burning, fog_zones)
		traps = tresult["traps"]
		walls = tresult["walls"]
		burning = tresult["burning"]
		frozen = tresult["frozen"]
		fog_zones = tresult["fog_zones"]
		for e in tresult["effects"]:
			_add_floater(e["unit"]["pos"], e["text"], Color(0.9, 0.2, 0.2) if e["kind"] == "damage" else (Color(0.2, 0.8, 0.3) if e["kind"] == "heal" else Color(0.95, 0.75, 0.2)))
		_update_status(tresult["message"])
	elif pres["skill"] != "":
		var result := Rules.apply_skill(map_rows, pres["attacker"], pres["cast_target"], units, pres["skill"], rng, 1 if pres.get("crit", false) else 0, pres.get("cast_pos", Vector2i(-999, -999)), walls, burning, muddy, frozen, traps, holy_zones, decay_zones, scorched)
		if result.has("burning"):
			burning = result["burning"]
		if result.has("muddy"):
			muddy = result["muddy"]
		if result.has("frozen"):
			frozen = result["frozen"]
		if result.has("traps"):
			traps = result["traps"]
		if result.has("holy_zones"):
			holy_zones = result["holy_zones"]
		if result.has("decay_zones"):
			decay_zones = result["decay_zones"]
		if result.has("scorched"):
			scorched = result["scorched"]
		react = bool(result.get("react", false))
		react_target = result.get("react_target", {})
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
		# 治療餘韻：普通治療溢出50%轉給目標相鄰HP比例最低隊友（血怒減半先結算）
		var heal_overflow := maxi(0, Rules.heal_received(target, Rules.heal_amount(pres["attacker"])) - int(pres["amount"]))
		target["hp"] += pres["amount"]
		_add_floater(target["pos"], "+%d" % pres["amount"], Color(0.2, 0.8, 0.3))
		for e in Rules.heal_echo_effects(pres["attacker"], target, units, heal_overflow):
			_add_floater(e["unit"]["pos"], e["text"], Color(0.2, 0.8, 0.3))
		var resonance_gain := Rules.resonance_mp_gain(target, int(pres["amount"])) # 共鳴石：被治療額外回復MP
		if resonance_gain > 0:
			_add_floater(target["pos"], "+%d MP 共鳴" % resonance_gain, Color(0.4, 0.7, 1.0))
		# 淨化符：普通治療時額外解除一個負面狀態（治療技能在 rules 內處理）
		if Rules.purify_talisman_bonus(pres["attacker"]) > 0:
			var cleansed := Rules.cleanse_negative(target, 1)
			if not cleansed.is_empty():
				_add_floater(target["pos"], "淨化符 解除%s" % cleansed[0], Color(0.95, 0.75, 0.2))
	else:
		# 普通攻擊結算：目標未倒地才依來源反擊／荊棘反傷（基本規則不反擊，反擊可暴擊）
		for e in Rules.resolve_attack(map_rows, pres["attacker"], target, int(pres["amount"]), rng, bool(pres.get("crit", false)), walls, decay_zones, scorched, burning):
			_add_floater(e["unit"]["pos"], e["text"], Color(0.95, 0.75, 0.2) if e["kind"] == "counter" else (Color(1.0, 0.5, 0.1) if e["kind"] == "crit" else Color(0.9, 0.2, 0.2)))
	var attacker: Dictionary = pres["attacker"]
	if not pres["heal"] and String(pres.get("tool", "")) == "" and pres["skill"] not in ["taunt", "stance", "cover", "immovable", "city_wall", "blood_rage", "earth_wall", "mark", "trap", "forest_hide", "purify", "sanctuary", "inspire", "swift_blessing", "aegis_blessing", "chain_blessing", "mana_song", "re_action", "weaken", "slow_curse", "poison_fog", "silence", "confusion", "decay_field", "hunting_ground", "hero_epic", "fate_reversal", "roar", "sidestep", "aim", "sprint"]:
		attacker["struck"] = true
		if target["hp"] <= 0 and attacker["hp"] > 0 and "passive_kill_mp" in attacker.get("passives", []):
			attacker["mp"] = mini(int(attacker["max_mp"]), int(attacker["mp"]) + maxi(1, int(attacker["max_mp"]) / 10))
			_add_floater(attacker["pos"], "MP回復", Color(0.4, 0.7, 1.0))
		if attacker["hp"] <= 0 and target["hp"] > 0 and "passive_kill_mp" in target.get("passives", []):
			target["mp"] = mini(int(target["max_mp"]), int(target["mp"]) + maxi(1, int(target["max_mp"]) / 10))
			_add_floater(target["pos"], "MP回復", Color(0.4, 0.7, 1.0))
	var pres_skill := String(pres.get("skill", ""))
	var pres_heal := bool(pres.get("heal", false))
	var pres_tool := String(pres.get("tool", ""))
	pres = {}
	for n in ui_nodes:
		n.visible = true
	for n in battle_item_nodes:
		n.visible = true
	if help_panel:
		help_panel.visible = help_btn.text == "收合" # 說明面板還原演出前的開合狀態，不被 ui_nodes 全開帶出來
	_update_hover_info(hover_tile) # 停留資訊框依有無文字顯示，不被 ui_nodes 全開帶出空框
	# 自 buff：不佔行動、不標 acted，回到可移動／行動選單（依 moved 狀態）
	if Rules.is_self_buff(pres_skill) and int(attacker["hp"]) > 0 and Rules.check_victory(units) == "":
		selected = attacker
		current_skill = ""
		current_tool = ""
		skill_tiles_arr = []
		reachable = Rules.move_range(map_rows, attacker, units, walls, muddy, frozen) if not moved else {}
		targets = Rules.action_targets(attacker, units, walls, map_rows, fog_zones)
		state = "action" if moved else "move"
		_refresh_info(attacker)
		_update_status("%s：%s — %s" % [attacker["name"], Rules.skill_def(pres_skill)["name"], "點紅框行動，或待機" if moved else "點藍格移動，或點紅框行動"])
		_rebuild_menu()
		queue_redraw()
		return
	# 無想劍擊殺再行動：不結束該單位回合，重置移動＋一次行動（勝敗已分時照常結算）
	if react and int(attacker["hp"]) > 0 and Rules.check_victory(units) == "":
		attacker["sidestep_pending"] = false # 再行動已含完整移動，側步額外移動不疊加
		_start_reaction(attacker, "%s：無想劍擊殺！MP全回復，可再行動一次（移動＋一次行動）" % attacker["name"])
	elif not react_target.is_empty() and int(react_target.get("hp", 0)) > 0 and Rules.check_victory(units) == "":
		# 祝福者再行動：施放者回合結束，目標再完整行動一次
		attacker["acted"] = true
		_start_reaction(react_target, "%s：再行動！可再完整行動一次（移動＋一次行動）" % react_target["name"])
	elif Rules.sidestep_pending(attacker) and pres_tool == "" and not pres_heal and (pres_skill == "" or Rules.is_damage_skill(pres_skill)) and int(attacker["hp"]) > 0 and Rules.check_victory(units) == "":
		# 側步：攻擊結束後額外移動2格（玩家選落點，可原地結束；落點陷阱／聖光照常）
		# 與時之沙漏同次攻擊不疊加：側步優先，沙漏保留到之後的攻擊
		attacker["sidestep_pending"] = false
		selected = attacker
		current_skill = ""
		current_tool = ""
		skill_tiles_arr = []
		targets = []
		reachable = Rules.sidestep_tiles(map_rows, attacker, units, walls, muddy, frozen)
		extra_move_kind = "sidestep"
		state = "sidestep"
		_refresh_info(attacker)
		_update_status("%s：側步 — 點藍格再移動2格，或點自身／待機原地結束" % attacker["name"])
		_rebuild_menu()
		queue_redraw()
	elif Rules.hourglass_available(attacker) and pres_tool == "" and not pres_heal and (pres_skill == "" or Rules.is_damage_skill(pres_skill)) and Rules.check_victory(units) == "" and Rules.hourglass_tiles(map_rows, attacker, units, walls, muddy, frozen).size() > 1:
		# 時之沙漏：每場一次攻擊後可再移動（完整移動力；無可移動落點不消耗）
		Rules.consume_hourglass(attacker)
		selected = attacker
		current_skill = ""
		current_tool = ""
		skill_tiles_arr = []
		targets = []
		reachable = Rules.hourglass_tiles(map_rows, attacker, units, walls, muddy, frozen)
		extra_move_kind = "hourglass"
		state = "sidestep"
		_refresh_info(attacker)
		_update_status("%s：時之沙漏 — 點藍格再移動，或點自身／待機原地結束（每場一次已使用）" % attacker["name"])
		_rebuild_menu()
		queue_redraw()
	else:
		attacker["sidestep_pending"] = false
		_finish_unit()

## 再行動（無想劍擊殺觸發／祝福者「再行動」共用入口）：
## 該單位本回合可再完整行動一次（移動＋一次行動），移動還原點重置為目前位置，
## 不能還原回再行動之前。待機或切換選其他單位皆可（未行動狀態保留）。
func _start_reaction(u: Dictionary, status_text: String = "") -> void:
	if Rules.is_confused(u) and int(u["hp"]) > 0:
		# 再行動的額外啟動同樣受混亂控制（整回合受控），自動朝最近單位普攻
		u["acted"] = false
		_run_confused_ally(u)
		return
	selected = u
	u["acted"] = false
	moved = false
	origin_pos = u["pos"]
	current_skill = ""
	current_tool = ""
	pending_grapple_target = {}
	pending_combo_target = {}
	pending_retreat_target = {}
	skill_tiles_arr = []
	reachable = Rules.move_range(map_rows, u, units, walls, muddy, frozen)
	targets = Rules.action_targets(u, units, walls, map_rows, fog_zones)
	state = "move"
	_refresh_info(u)
	_update_status(status_text if status_text != "" else "%s：可再行動一次（移動＋一次行動）" % u["name"])
	_rebuild_menu()
	queue_redraw()

func _finish_unit() -> void:
	end_turn_armed = false
	restart_armed = false
	if not selected.is_empty():
		selected["acted"] = true
		selected["sidestep_pending"] = false # 沒攻擊就結束：側步消失
	selected = {}
	targets = []
	reachable = {}
	current_skill = ""
	current_tool = ""
	pending_grapple_target = {}
	pending_combo_target = {}
	pending_retreat_target = {}
	skill_tiles_arr = []
	moved = false
	if _check_end():
		_rebuild_menu()
		return
	state = "select"
	var remaining := _player_units_remaining()
	if remaining == 0:
		_ally_ai_phase()
	else:
		_update_status("我方回合：還有 %d 人可行動" % remaining)
	_rebuild_menu()
	queue_redraw()

func _on_wait() -> void:
	if state in ["move", "action", "skill", "sidestep"]:
		_finish_unit()

func _on_end_turn() -> void:
	if state in ["select", "move", "action", "skill"]:
		var remaining := _player_units_remaining()
		if remaining > 0 and not end_turn_armed:
			end_turn_armed = true
			_update_status("還有 %d 人未行動，再按一次「結束回合」才換敵方行動" % remaining)
			return
		end_turn_armed = false
		restart_armed = false
		selected = {}
		reachable = {}
		targets = []
		current_skill = ""
		current_tool = ""
		_rebuild_menu()
		# 結束回合時未行動的混亂我方先自動行動（下回合攻擊最近單位），再進敵方回合
		var pending_confused: Array = []
		for u in units:
			if u["team"] == "ally" and int(u["hp"]) > 0 and not u["acted"] and not bool(u.get("ai_controlled", false)) and Rules.is_confused(u):
				pending_confused.append(u)
		if pending_confused.is_empty():
			_ally_ai_phase()
		else:
			state = "enemy" # 鎖輸入，混亂自動行動中
			for u in pending_confused:
				if int(u["hp"]) > 0 and not u["acted"] and Rules.is_confused(u) and state != "over":
					await _confused_activation(u)
			if state != "over":
				_ally_ai_phase()


## 玩家可操作且未行動的我方人數（友軍 AI 不計）
func _player_units_remaining() -> int:
	var n := 0
	for u in units:
		if u["team"] == "ally" and int(u["hp"]) > 0 and not u["acted"] and not bool(u.get("ai_controlled", false)):
			n += 1
	return n

## 友軍 AI 階段（分支戰第一場特殊人才）：玩家單位全行動後、敵方回合前自動行動，
## 決策共用敵方 AI（team-agnostic，目標為敵方）；無友軍 AI 時直接進敵方回合。
func _ally_ai_phase() -> void:
	var ai_units: Array = []
	for u in units:
		if u["team"] == "ally" and int(u["hp"]) > 0 and not u["acted"] and bool(u.get("ai_controlled", false)) and not bool(u.get("protect_npc", false)):
			ai_units.append(u)
	if ai_units.is_empty() or state == "over":
		if state != "over":
			_enemy_phase()
		return
	state = "enemy" # 鎖輸入（比照敵方回合）
	_rebuild_menu()
	_update_status("友軍行動…")
	queue_redraw()
	await get_tree().create_timer(0.4).timeout
	for u in ai_units:
		if int(u["hp"]) <= 0 or u["acted"] or state == "over":
			continue
		if String(u.get("ai_mode", "")) == "support":
			await _support_ai_activation(u) # 艾莉絲：只治療／祝福，不攻擊
			continue
		var activations := 0
		while activations < 2 and int(u["hp"]) > 0 and state != "over":
			activations += 1
			var outcome: Dictionary = await _enemy_activation(u)
			var extra: Dictionary = outcome.get("react_target", {})
			if not extra.is_empty() and int(extra.get("hp", 0)) > 0 and state != "over":
				if bool(extra.get("ai_controlled", false)):
					await _enemy_activation(extra)
				else:
					extra["acted"] = false # 再行動給玩家單位：等下回合玩家操作（本回合已過）
			if not bool(outcome.get("react", false)):
				break
	if state != "over":
		_enemy_phase()

## 支援型友軍 AI（艾莉絲戰1）：只治療／祝福、不攻擊。
## 優先治療射程內 HP 比例最低的受傷隊友（含保護 NPC）；無人受傷則鼓舞攻擊最高且無攻增益者；
## 都搆不到就朝最需要治療者（或保護 NPC）靠近後再試一次，仍無事可做就待機。
func _support_ai_activation(u: Dictionary) -> void:
	u["acted"] = true
	if Rules.is_confused(u) or Rules.is_silenced(u):
		_update_status("%s 待機" % u["name"])
		queue_redraw()
		await get_tree().create_timer(0.35).timeout
		_check_end()
		return
	for attempt in range(2):
		var decision := _support_ai_decide(u)
		if not decision.is_empty():
			var sres := Rules.apply_skill(map_rows, u, decision["target"], units, String(decision["skill"]), rng, -1, decision["target"]["pos"], walls, burning, muddy, frozen, traps, holy_zones, decay_zones, scorched)
			for e in sres["effects"]:
				_add_floater(e["unit"]["pos"], e["text"], Color(0.2, 0.8, 0.3) if e["kind"] == "heal" else Color(0.95, 0.75, 0.2))
			_update_status(sres["message"])
			queue_redraw()
			await get_tree().create_timer(0.55).timeout
			_check_end()
			return
		if attempt == 0:
			# 朝最需要照顧的隊友靠近（受傷比例最低者，其次保護 NPC）
			var anchor: Dictionary = {}
			var worst := 101
			for a in units:
				if a["team"] == "ally" and int(a["hp"]) > 0 and a != u:
					var ratio := int(a["hp"]) * 100 / maxi(1, int(a["max_hp"]))
					if ratio < worst:
						worst = ratio
						anchor = a
			if anchor.is_empty():
				break
			var reach := Rules.move_range(map_rows, u, units, walls, muddy, frozen)
			var best_pos: Vector2i = u["pos"]
			var best_score := -9999
			for pos in reach.keys():
				var score := -Rules.manhattan(pos, anchor["pos"]) * 10 - int(reach[pos])
				if score > best_score:
					best_score = score
					best_pos = pos
			if best_pos == u["pos"]:
				break
			u["pos"] = best_pos
			_check_trap_landing(u)
			_check_holy_entry(u)
			queue_redraw()
			await get_tree().create_timer(0.35).timeout
			if state == "over" or int(u["hp"]) <= 0:
				_check_end()
				return
	_update_status("%s 待機" % u["name"])
	queue_redraw()
	await get_tree().create_timer(0.35).timeout
	_check_end()

## 支援型決策（原地）：治療優先，其次鼓舞；回傳 {skill, target} 或空
func _support_ai_decide(u: Dictionary) -> Dictionary:
	var heal_id := ""
	for sid in ["heal", "minor_heal"]:
		if sid in u.get("skills", []) and Rules.can_afford(u, sid):
			heal_id = sid
			break
	if heal_id != "":
		var best: Dictionary = {}
		var worst := 101
		for t in Rules.skill_targets(map_rows, u, units, heal_id, walls, frozen, traps):
			var ratio := int(t["hp"]) * 100 / maxi(1, int(t["max_hp"]))
			if ratio < worst:
				worst = ratio
				best = t
		if not best.is_empty():
			return {"skill": heal_id, "target": best}
	if "inspire" in u.get("skills", []) and Rules.can_afford(u, "inspire"):
		var best2: Dictionary = {}
		var best_atk := -1
		for t in Rules.skill_targets(map_rows, u, units, "inspire", walls, frozen, traps):
			if t == u or bool(t.get("protect_npc", false)) or Rules.buff_amount(t, "atk") > 0:
				continue
			if int(t["atk"]) > best_atk:
				best_atk = int(t["atk"])
				best2 = t
		if not best2.is_empty():
			return {"skill": "inspire", "target": best2}
	return {}

func _enemy_phase() -> void:
	Rules.expire_confusion(units, "ally") # 我方回合結束：混亂遞減
	Rules.expire_self_buff_end_turn(units, "ally") # 我方回合結束：疾走／瞄準／側步消失（怒吼保留）
	Rules.tick_rooted(units, "ally") # 我方回合結束：定身遞減（剛踩上的 fresh 不遞減）
	# 我方回合結束：中毒扣血、弱化／緩速／中毒遞減（以目標行動回合計）
	for e in Rules.tick_debuffs(units, "ally"):
		_add_floater(e["unit"]["pos"], e["text"], Color(0.55, 0.85, 0.25) if e["kind"] == "damage" else Color(0.95, 0.75, 0.2))
	if _check_end():
		_rebuild_menu()
		return
	Rules.clear_root_fresh(units, "enemy") # 敵方回合開始：定身生效
	Rules.clear_debuff_fresh(units, "enemy") # 敵方回合開始：減益生效
	Rules.reset_self_buff_turn(units, "enemy") # 敵方回合開始：自 buff 額度重置、怒吼到期
	for e in Rules.item_turn_start(units, "enemy"): # 敵方回合開始：道具每回合回復（泉水／魔力石／生命之杖）
		_add_floater(e["unit"]["pos"], e["text"], Color(0.2, 0.8, 0.3) if e["kind"] == "heal" else Color(0.4, 0.7, 1.0))
	for e in Rules.totem_heal_team(units, walls, "enemy"): # 敵方回合開始：治療圖騰回復
		_add_floater(e["unit"]["pos"], e["text"], Color(0.2, 0.8, 0.3))
	for u in units: # 敵方回合開始：站在聖光領域內的敵方回復＋解除負面
		if u["team"] == "enemy":
			_check_holy_entry(u)
	state = "enemy"
	_rebuild_menu()
	_update_status("敵方回合…")
	queue_redraw()
	await get_tree().create_timer(0.5).timeout
	for u in units:
		if u["team"] != "enemy" or u["hp"] <= 0 or u["acted"]:
			continue # acted：本回合剛被蘇生復活者不可行動（蘇生設計）
		if state == "over":
			return
		# 無想劍擊殺再行動：同一敵人多一次完整啟動（技能或移動＋攻擊，觸發每場一次不連鎖）；
		# 祝福者再行動：已啟動過的隊友多一次完整啟動（同回合不可連續，規則層標記擋接力）
		var activations := 0
		while activations < 2 and int(u["hp"]) > 0 and state != "over":
			activations += 1
			var outcome: Dictionary = await _enemy_activation(u)
			var extra: Dictionary = outcome.get("react_target", {})
			if not extra.is_empty() and int(extra.get("hp", 0)) > 0 and state != "over":
				await _enemy_activation(extra)
			if not bool(outcome.get("react", false)):
				break

	Rules.expire_confusion(units, "enemy") # 敵方回合結束：混亂遞減
	Rules.expire_self_buff_end_turn(units, "enemy") # 敵方回合結束：疾走／瞄準／側步消失（怒吼保留）
	turn += 1
	Rules.tick_statuses(units)
	Rules.tick_walls(walls)
	Rules.tick_muddy(muddy) # 泥濘持續遞減（同城牆節奏）
	Rules.tick_frozen(frozen) # 冰面持續遞減、歸零融化（站在上面的人不掉水）
	Rules.tick_traps(traps) # 陷阱持續遞減（同泥濘節奏）
	Rules.tick_holy_zones(holy_zones) # 聖光領域持續遞減（同城牆節奏）
	Rules.tick_decay_zones(decay_zones) # 衰弱領域持續遞減（同聖光領域節奏）
	Rules.tick_fog_zones(fog_zones) # 濃霧持續遞減（同衰弱領域節奏）
	Rules.tick_scorched(scorched) # 焦土持續遞減（同泥濘節奏）
	Rules.tick_rooted(units, "enemy") # 敵方回合結束：定身遞減
	# 敵方回合結束：中毒扣血、弱化／緩速／中毒遞減（以目標行動回合計）
	for e in Rules.tick_debuffs(units, "enemy"):
		_add_floater(e["unit"]["pos"], e["text"], Color(0.55, 0.85, 0.25) if e["kind"] == "damage" else Color(0.95, 0.75, 0.2))
	Rules.clear_root_fresh(units, "ally") # 我方回合開始：定身生效
	Rules.clear_debuff_fresh(units, "ally") # 我方回合開始：減益生效
	Rules.reset_self_buff_turn(units, "ally") # 我方回合開始：自 buff 額度重置、怒吼到期
	if _check_end():
		return
	# 燃燒地形回合結算：站在燃燒格受傷、持續遞減（爆裂箭等點燃來源）
	if not burning.is_empty():
		var btick := Rules.tick_burning(units, burning)
		burning = btick["burning"]
		for e in btick["effects"]:
			_add_floater(e["unit"]["pos"], e["text"], Color(1.0, 0.45, 0.10))
		if _check_end():
			return
	for u in units:
		u["acted"] = false
		if u["hp"] > 0:
			Rules.regen_mp(u)
	for e in Rules.item_turn_start(units, "ally"): # 我方回合開始：道具每回合回復（泉水／魔力石／生命之杖）
		_add_floater(e["unit"]["pos"], e["text"], Color(0.2, 0.8, 0.3) if e["kind"] == "heal" else Color(0.4, 0.7, 1.0))
	for e in Rules.totem_heal_team(units, walls, "ally"): # 我方回合開始：治療圖騰回復
		_add_floater(e["unit"]["pos"], e["text"], Color(0.2, 0.8, 0.3))
	for u in units: # 我方回合開始：站在聖光領域內的我方回復＋解除負面
		if u["team"] == "ally":
			_check_holy_entry(u)
	state = "select"
	var confused_names: Array = []
	for u in units:
		if u["team"] == "ally" and int(u["hp"]) > 0 and Rules.is_confused(u):
			confused_names.append(u["name"])
	if confused_names.is_empty():
		_update_status("我方回合：點選我方單位")
	else:
		_update_status("我方回合：%s混亂中，點它自動攻擊最近單位（可先淨化）" % "、".join(confused_names))
	queue_redraw()

## 混亂我方自動行動（點選觸發／結束回合時未行動者）：鎖輸入執行後回我方回合
func _run_confused_ally(u: Dictionary) -> void:
	selected = {}
	reachable = {}
	targets = []
	current_skill = ""
	current_tool = ""
	state = "enemy" # 鎖輸入（比照敵方回合），避免自動行動中誤點
	_rebuild_menu()
	await _confused_activation(u)
	if state == "over":
		return
	selected = {}
	state = "select"
	var remaining := _player_units_remaining()
	if remaining == 0:
		_ally_ai_phase()
	else:
		_update_status("我方回合：還有 %d 人可行動" % remaining)
		_rebuild_menu()
		queue_redraw()

## 混亂啟動（敵我共用）：朝最近單位（不分敵我）移動後只用普通攻擊，
## 不用技能／工具／自 buff，Boss 大招不觸發，治療師打傷害不治療。
## 落點陷阱／聖光照常；聖光解除混亂後不再攻擊（已移動、行動消耗）。
func _confused_activation(u: Dictionary) -> void:
	u["acted"] = true
	var decision := Rules.confused_decide(map_rows, u, units, walls, muddy, frozen, decay_zones, scorched, fog_zones, rng)
	var target: Variant = decision["target"]
	_update_status("%s 混亂中，朝最近單位行動！" % u["name"])
	_add_floater(u["pos"], "混亂！", Color(0.75, 0.35, 0.95))
	u["pos"] = decision["move_to"]
	_check_trap_landing(u)
	_check_holy_entry(u)
	queue_redraw()
	await get_tree().create_timer(0.35).timeout
	if state == "over" or int(u["hp"]) <= 0:
		_check_end()
		return
	if target != null and int(target["hp"]) > 0 and Rules.is_confused(u):
		var dmg := Rules.damage(map_rows, u, target, walls, decay_zones, scorched)
		var crit := Rules.roll_crit(rng, u)
		if crit:
			dmg = Rules.crit_damage(dmg)
		for e in Rules.resolve_attack(map_rows, u, target, dmg, rng, crit, walls, decay_zones, scorched, burning):
			_add_floater(e["unit"]["pos"], e["text"], Color(0.95, 0.75, 0.2) if e["kind"] == "counter" else (Color(1.0, 0.5, 0.1) if e["kind"] == "crit" else Color(0.9, 0.2, 0.2)))
		u["struck"] = true
		if int(target["hp"]) <= 0 and int(u["hp"]) > 0 and "passive_kill_mp" in u.get("passives", []):
			u["mp"] = mini(int(u["max_mp"]), int(u["mp"]) + maxi(1, int(u["max_mp"]) / 10))
			_add_floater(u["pos"], "MP回復", Color(0.4, 0.7, 1.0))
		_update_status("%s 混亂攻擊 %s，%s造成 %d 傷害" % [u["name"], target["name"], "暴擊！" if crit else "", dmg])
		queue_redraw()
		await get_tree().create_timer(0.45).timeout
	_check_end()

## 敵方單次啟動：原地技能決策優先，否則移動＋普通攻擊。
## 回傳 {react: 無想劍自再行動, react_target: 祝福者再行動目標}。
func _enemy_activation(u: Dictionary) -> Dictionary:
	u["acted"] = true # 標記已啟動（再行動只給已行動隊友；回合末統一重置）
	if Rules.is_confused(u):
		await _confused_activation(u) # 混亂：朝最近單位移動＋普通攻擊，不用技能／工具／自 buff
		return {}
	# 自 buff（不佔行動）：先判斷施放，用完照常移動＋攻擊／傷害技能；
	# 疾走／側步是為了移動攻擊而開，跳過原地技能決策避免浪費；
	# 怒吼／瞄準只接受傷害技能決策，否則改移動＋普通攻擊
	var self_buff_id := ""
	var sb_decision := Rules.enemy_self_buff_decide(map_rows, u, units, walls, frozen, muddy, fog_zones)
	if not sb_decision.is_empty():
		self_buff_id = String(sb_decision["skill"])
		var sb_res := Rules.apply_skill(map_rows, u, u, units, self_buff_id, rng, -1, u["pos"], walls, burning, muddy, frozen, traps, holy_zones, decay_zones, scorched)
		for e in sb_res["effects"]:
			_add_floater(e["unit"]["pos"], e["text"], Color(0.95, 0.75, 0.2))
		_update_status(sb_res["message"])
		queue_redraw()
		await get_tree().create_timer(0.35).timeout
		if _check_end() or int(u["hp"]) <= 0:
			return {}
	var skill_decision: Dictionary = {}
	if self_buff_id not in ["sprint", "sidestep"]:
		skill_decision = Rules.enemy_skill_decide(map_rows, u, units, walls, frozen, traps, decay_zones, scorched)
		if self_buff_id in ["roar", "aim"] and not skill_decision.is_empty() and not Rules.is_damage_skill(String(skill_decision["skill"])):
			skill_decision = {}
	if not skill_decision.is_empty():
		var sres := Rules.apply_skill(map_rows, u, skill_decision["target"], units, skill_decision["skill"], rng, -1, skill_decision["target_pos"], walls, burning, muddy, frozen, traps, holy_zones, decay_zones, scorched)
		if sres.has("burning"):
			burning = sres["burning"]
		if sres.has("muddy"):
			muddy = sres["muddy"]
		if sres.has("frozen"):
			frozen = sres["frozen"]
		if sres.has("traps"):
			traps = sres["traps"]
		if sres.has("holy_zones"):
			holy_zones = sres["holy_zones"]
		if sres.has("decay_zones"):
			decay_zones = sres["decay_zones"]
		if sres.has("scorched"):
			scorched = sres["scorched"]
		for e in sres["effects"]:
			_add_floater(e["unit"]["pos"], e["text"], Color(0.95, 0.75, 0.2) if e["kind"] in ["status", "counter"] else (Color(1.0, 0.5, 0.1) if e["kind"] == "crit" else Color(0.9, 0.2, 0.2)))
		_update_status(sres["message"])
		queue_redraw()
		await get_tree().create_timer(0.55).timeout
		if _check_end():
			return {}
		if Rules.sidestep_pending(u) and Rules.is_damage_skill(String(skill_decision["skill"])) and not bool(sres.get("react", false)):
			_enemy_sidestep_retreat(u)
			await get_tree().create_timer(0.35).timeout
			_check_end()
		elif Rules.hourglass_available(u) and Rules.is_damage_skill(String(skill_decision["skill"])) and not bool(sres.get("react", false)) and state != "over":
			_enemy_hourglass_retreat(u) # 時之沙漏：攻擊後再移動退開（每場一次）
			await get_tree().create_timer(0.35).timeout
			_check_end()
		else:
			u["sidestep_pending"] = false
		return {"react": bool(sres.get("react", false)), "react_target": sres.get("react_target", {})}
	# 工具決策（技能之後、移動攻擊之前；敵方目前不帶工具，實戰不觸發；已開自 buff 者改移動攻擊不浪費）
	var tool_decision: Dictionary = {} if self_buff_id != "" else Rules.enemy_tool_decide(map_rows, u, units, walls, frozen, traps, fog_zones)
	if not tool_decision.is_empty():
		var tres := Rules.apply_tool(map_rows, u, units, tool_decision["tool"], tool_decision["target_pos"], walls, frozen, traps, decay_zones, scorched, holy_zones, burning, fog_zones)
		traps = tres["traps"]
		walls = tres["walls"]
		burning = tres["burning"]
		frozen = tres["frozen"]
		fog_zones = tres["fog_zones"]
		for e in tres["effects"]:
			_add_floater(e["unit"]["pos"], e["text"], Color(0.9, 0.2, 0.2) if e["kind"] == "damage" else (Color(0.2, 0.8, 0.3) if e["kind"] == "heal" else Color(0.95, 0.75, 0.2)))
		_update_status(tres["message"])
		queue_redraw()
		await get_tree().create_timer(0.55).timeout
		_check_end()
		return {}
	var decision := Rules.enemy_decide(map_rows, u, units, walls, muddy, frozen, decay_zones, scorched, fog_zones)
	u["pos"] = decision["move_to"]
	_check_trap_landing(u) # 敵方 AI 不迴避我方陷阱（解讀待確認），踩上照常觸發＋定身
	_check_holy_entry(u) # 站入聖光領域回復
	queue_redraw()
	await get_tree().create_timer(0.35).timeout
	if state == "over" or int(u["hp"]) <= 0:
		_check_end()
		return {}
	var target: Variant = decision["target"]
	if target != null and target["hp"] > 0:
		var dmg := Rules.damage(map_rows, u, target, walls, decay_zones, scorched)
		var crit := false
		if bool(u.get("boss", false)) and not bool(u.get("boss_used", false)):
			u["boss_used"] = true
			dmg = int(dmg * 1.5) + 2 # Boss 大招已含倍率，不再暴擊
			await _boss_presentation(u, target, dmg)
			if state == "over":
				return {}
		else:
			crit = Rules.roll_crit(rng, u)
			if crit:
				dmg = Rules.crit_damage(dmg)
		for e in Rules.resolve_attack(map_rows, u, target, dmg, rng, crit, walls, decay_zones, scorched, burning):
			_add_floater(e["unit"]["pos"], e["text"], Color(0.95, 0.75, 0.2) if e["kind"] == "counter" else (Color(1.0, 0.5, 0.1) if e["kind"] == "crit" else Color(0.9, 0.2, 0.2)))
		_update_status("%s 攻擊 %s，%s造成 %d 傷害" % [u["name"], target["name"], "暴擊！" if crit else "", dmg])
		queue_redraw()
		await get_tree().create_timer(0.45).timeout
		if Rules.sidestep_pending(u) and int(u["hp"]) > 0 and state != "over":
			_enemy_sidestep_retreat(u)
			await get_tree().create_timer(0.35).timeout
		elif Rules.hourglass_available(u) and state != "over":
			_enemy_hourglass_retreat(u) # 時之沙漏：攻擊後再移動退開（每場一次）
			await get_tree().create_timer(0.35).timeout
	else:
		u["sidestep_pending"] = false # 沒攻擊到：側步本回合消失
	_check_end()
	return {}

## 敵AI時之沙漏：攻擊後用完整移動力朝安全方向退開（每場一次；無更遠落點不消耗）
func _enemy_hourglass_retreat(u: Dictionary) -> void:
	var dest := Rules.hourglass_retreat_tile(map_rows, u, units, walls, muddy, frozen)
	if dest == u["pos"]:
		return
	Rules.consume_hourglass(u)
	u["pos"] = dest
	_check_trap_landing(u)
	_check_holy_entry(u)
	_update_status("%s 時之沙漏再移動退開" % u["name"])
	queue_redraw()

## 敵AI側步：攻擊後朝安全方向（離最近敵人最遠）退2格，落點陷阱／聖光照常
func _enemy_sidestep_retreat(u: Dictionary) -> void:
	u["sidestep_pending"] = false
	var dest := Rules.sidestep_retreat_tile(map_rows, u, units, walls, muddy, frozen)
	if dest != u["pos"]:
		u["pos"] = dest
		_check_trap_landing(u)
		_check_holy_entry(u)
		_update_status("%s 側步退開" % u["name"])
		queue_redraw()


func _check_end() -> bool:
	var result := Rules.check_victory(units)
	if result == "":
		return false
	state = "over"
	var protect_down := false
	for u in units:
		if bool(u.get("protect_npc", false)) and int(u["hp"]) <= 0:
			protect_down = true
	_update_status("勝利！" if result == "win" else ("保護對象倒下了…敗北" if protect_down else "敗北…"))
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


## 圖磚版地形繪製（整圖試驗關閉時走這裡）
func _draw_tiles(s: Vector2i) -> void:
	for y in range(s.y):
		for x in range(s.x):
			var ch := String(map_rows[y])[x]
			var rect := Rect2(ORIGIN + Vector2(x, y) * TILE, Vector2(TILE, TILE))
			var tile_tex := _tile_texture(_map_theme(), ch, x, y, s)
			if tile_tex != null:
				draw_texture_rect(tile_tex, rect, false)
				draw_rect(rect, Color(0, 0, 0, 0.18), false, 1.0)
				continue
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

## 場景背景（美術第15批：公會櫃台／城鎮／酒館／洞窟）；沒有對應背景的畫面維持深藍底
const BG_PATHS := {
	"guild": "res://assets/backgrounds/guild-counter-v1.webp",
	"town": "res://assets/backgrounds/town-v1.webp",
	"tavern": "res://assets/backgrounds/tavern-v1.webp",
	"cave": "res://assets/backgrounds/cave-v1.webp",
	"inn": "res://assets/backgrounds/inn-v1.webp",
}
## 背景壓暗倍率：原圖越亮壓越多，文字與面板才站得住（洞窟原圖已暗，少壓）
const BG_DIM := {"guild": 0.62, "town": 0.52, "tavern": 0.68, "cave": 0.85, "inn": 0.60}
var bg_tex_cache: Dictionary = {}

## 目前畫面要用哪張背景：城鎮選單＝城鎮、轉職／取名＝公會櫃台、
## 對話依場景標題地點、地點拜訪邀請依人才（奧蘭多酒館／薇爾丹蒂洞窟，艾莉絲旅店）
func _screen_bg_key() -> String:
	match screen:
		"town":
			return "town"
		"tavern":
			return "tavern"
		"class_change", "party_name":
			return "guild"
		"side":
			if side_talent_id == "alice":
				return "inn"
			if side_talent_id == "orlando":
				return "tavern"
			if side_talent_id == "verdandi":
				return "cave"
		"dialogue":
			var title := String(DialogueData.get_scene(dialogue_current_id).get("title", ""))
			if "酒館" in title:
				return "tavern"
			if "旅店" in title:
				return "inn"
			if "洞窟" in title:
				return "cave"
			if "櫃台" in title or "名冊" in title:
				return "guild"
			# 城鎮桌邊／房間等室內場景不用城鎮街道圖，避免地點對不上，維持深藍底
	return ""

func _bg_texture(key: String) -> Texture2D:
	if key not in BG_PATHS:
		return null
	if key not in bg_tex_cache:
		var path := String(BG_PATHS[key])
		bg_tex_cache[key] = load(path) if ResourceLoader.exists(path) else null
	return bg_tex_cache[key]

func _draw() -> void:
	if screen != "battle":
		var bg_key := _screen_bg_key()
		var bg := _bg_texture(bg_key)
		if bg != null:
			var dim := float(BG_DIM.get(bg_key, 0.65))
			draw_texture_rect(bg, Rect2(0, 0, 1280, 720), false, Color(dim, dim, dim * 1.08))
			# 下半部再壓一層漸層，對話／選單區文字更穩
			for i in range(12):
				draw_rect(Rect2(0, 420 + i * 25, 1280, 25), Color(0.02, 0.04, 0.10, 0.04 + float(i) * 0.03))
		else:
			# 深藍底（介面皮膚第11批）
			for i in range(24):
				var t := float(i) / 23.0
				draw_rect(Rect2(0, i * 30, 1280, 30), Color(0.05, 0.10, 0.26).lerp(Color(0.02, 0.05, 0.15), t))
		draw_rect(Rect2(10, 10, 1260, 700), Color(0.79, 0.64, 0.15, 0.32), false, 1.0)
		return
	var s := Rules.map_size(map_rows)
	var map_bg := _map_bg_texture()
	if map_bg != null:
		draw_texture_rect(map_bg, Rect2(ORIGIN, Vector2(s) * TILE), false)
		for gy in range(s.y):
			for gx in range(s.x):
				draw_rect(Rect2(ORIGIN + Vector2(gx, gy) * TILE, Vector2(TILE, TILE)), Color(0, 0, 0, 0.18), false, 1.0)
	else:
		_draw_tiles(s)
	for p in burning.keys():
		var brect := Rect2(ORIGIN + Vector2(p) * TILE, Vector2(TILE, TILE))
		draw_rect(brect, Color(1.0, 0.45, 0.10, 0.45))
		draw_string(font, brect.position + Vector2(4, 18), "燃%d" % int(burning[p]["turns"]), HORIZONTAL_ALIGNMENT_LEFT, 56, 14, Color(0.45, 0.12, 0.0))
	for p in frozen.keys():
		var frect := Rect2(ORIGIN + Vector2(p) * TILE, Vector2(TILE, TILE))
		draw_rect(frect, Color(0.75, 0.90, 1.0, 0.75))
		draw_line(frect.position + Vector2(8, 44), frect.position + Vector2(30, 20), Color(1, 1, 1, 0.8), 2.0)
		draw_line(frect.position + Vector2(30, 52), frect.position + Vector2(52, 30), Color(1, 1, 1, 0.8), 2.0)
		draw_string(font, frect.position + Vector2(4, 18), "冰%d" % int(frozen[p]["turns"]), HORIZONTAL_ALIGNMENT_LEFT, 56, 14, Color(0.10, 0.30, 0.55))
	var attack_tiles: Array = []
	if state == "skill" and not selected.is_empty():
		attack_tiles = skill_tiles_arr
	elif state in ["move", "action"] and not selected.is_empty():
		attack_tiles = Rules.range_tiles(map_rows, selected["pos"], Rules.effective_min_range(selected), Rules.effective_max_range(selected)) # 瞄準紅格射程+1
	for p in reachable.keys():
		var col := Color(0.15, 0.80, 0.40, 0.55) if state == "sidestep" else (Color(0.55, 0.3, 0.9, 0.55) if p in attack_tiles else Color(0.3, 0.5, 1.0, 0.45))
		draw_rect(Rect2(ORIGIN + Vector2(p) * TILE, Vector2(TILE, TILE)), col)
	for p in attack_tiles:
		if not reachable.has(p):
			draw_rect(Rect2(ORIGIN + Vector2(p) * TILE, Vector2(TILE, TILE)), Color(1.0, 0.3, 0.3, 0.30))
	for p in muddy.keys():
		var mrect := Rect2(ORIGIN + Vector2(p) * TILE, Vector2(TILE, TILE))
		draw_rect(mrect, Color(0.42, 0.30, 0.16, 0.50))
		draw_circle(mrect.position + Vector2(16, 46), 7, Color(0.35, 0.24, 0.12, 0.7))
		draw_circle(mrect.position + Vector2(42, 50), 9, Color(0.35, 0.24, 0.12, 0.7))
		draw_string(font, mrect.position + Vector2(4, 60), "泥%d" % int(muddy[p]["turns"]), HORIZONTAL_ALIGNMENT_LEFT, 56, 14, Color(1.0, 0.92, 0.75))
	for p in scorched.keys():
		var srect2 := Rect2(ORIGIN + Vector2(p) * TILE, Vector2(TILE, TILE))
		draw_rect(srect2, Color(0.16, 0.12, 0.10, 0.55))
		draw_circle(srect2.position + Vector2(18, 44), 8, Color(0.10, 0.08, 0.07, 0.8))
		draw_circle(srect2.position + Vector2(44, 38), 6, Color(0.85, 0.35, 0.10, 0.8))
		draw_string(font, srect2.position + Vector2(4, 60), "焦%d" % int(scorched[p]["turns"]), HORIZONTAL_ALIGNMENT_LEFT, 56, 14, Color(1.0, 0.80, 0.60))
	for p in walls.keys():
		var wrect := Rect2(ORIGIN + Vector2(p) * TILE + Vector2(3, 3), Vector2(TILE - 6, TILE - 6))
		var wkind := String(walls[p].get("kind", "city"))
		var is_earth: bool = wkind == "earth"
		if wkind == "totem":
			# 治療圖騰：木柱＋綠十字＋圖N（3×3回復範圍淡綠底）
			for c in Rules.totem_area_tiles(map_rows, p):
				draw_rect(Rect2(ORIGIN + Vector2(c) * TILE, Vector2(TILE, TILE)), Color(0.25, 0.85, 0.35, 0.13))
			draw_rect(Rect2(wrect.position + Vector2(16, 4), Vector2(26, 50)), Color(0.55, 0.38, 0.20))
			draw_rect(Rect2(wrect.position + Vector2(16, 4), Vector2(26, 50)), Color(0.35, 0.70, 1.0) if String(walls[p]["team"]) == "ally" else Color(0.95, 0.40, 0.35), false, 3.0)
			var tc := wrect.get_center() + Vector2(0, -6)
			draw_rect(Rect2(tc + Vector2(-4, -14), Vector2(8, 28)), Color(0.25, 0.90, 0.35))
			draw_rect(Rect2(tc + Vector2(-14, -4), Vector2(28, 8)), Color(0.25, 0.90, 0.35))
			draw_string(font, wrect.position + Vector2(4, 16), "圖%d" % int(walls[p]["turns"]), HORIZONTAL_ALIGNMENT_LEFT, 56, 14, Color(0.10, 0.45, 0.15))
			continue
		draw_rect(wrect, Color(0.62, 0.48, 0.28) if wkind == "barricade" else (Color(0.55, 0.40, 0.24) if is_earth else Color(0.42, 0.38, 0.34)))
		draw_rect(wrect, Color(0.35, 0.70, 1.0) if String(walls[p]["team"]) == "ally" else Color(0.95, 0.40, 0.35), false, 3.0)
		draw_line(wrect.position + Vector2(0, 19), wrect.position + Vector2(wrect.size.x, 19), Color(0.25, 0.22, 0.20), 2.0)
		draw_line(wrect.position + Vector2(0, 38), wrect.position + Vector2(wrect.size.x, 38), Color(0.25, 0.22, 0.20), 2.0)
		draw_string(font, wrect.position + Vector2(4, 16), ("障%d" if wkind == "barricade" else ("土%d" if is_earth else "牆%d")) % int(walls[p]["turns"]), HORIZONTAL_ALIGNMENT_LEFT, 56, 14, Color(1, 0.95, 0.85))
	for p in traps.keys():
		if String(traps[p]["team"]) != "ally":
			continue # 敵方陷阱對玩家隱藏（不繪製，踩上照常觸發；解讀待確認）
		var trect := Rect2(ORIGIN + Vector2(p) * TILE, Vector2(TILE, TILE))
		var tcol := Color(0.65, 0.15, 0.10) if bool(traps[p].get("heavy", false)) else (Color(0.10, 0.45, 0.45) if String(traps[p].get("kind", "skill")) == "tool" else Color(0.55, 0.30, 0.10))
		draw_line(trect.position + Vector2(14, 14), trect.position + Vector2(50, 50), tcol, 4.0)
		draw_line(trect.position + Vector2(50, 14), trect.position + Vector2(14, 50), tcol, 4.0)
		draw_arc(trect.get_center(), 16, 0, TAU, 24, tcol, 3.0)
		draw_string(font, trect.position + Vector2(4, 60), ("重陷%d" if bool(traps[p].get("heavy", false)) else "陷%d") % int(traps[p]["turns"]), HORIZONTAL_ALIGNMENT_LEFT, 56, 14, tcol.darkened(0.3))
	for p in holy_zones.keys():
		var hrect := Rect2(ORIGIN + Vector2(p) * TILE, Vector2(TILE, TILE))
		draw_rect(hrect, Color(1.0, 0.90, 0.45, 0.35))
		for team in holy_zones[p].keys():
			var hcol := Color(0.95, 0.75, 0.15) if team == "ally" else Color(0.85, 0.35, 0.75)
			draw_rect(Rect2(hrect.position + Vector2(2, 2), hrect.size - Vector2(4, 4)), hcol, false, 2.0)
			draw_string(font, hrect.position + Vector2(4, 60), "光%d" % int(holy_zones[p][team]["turns"]), HORIZONTAL_ALIGNMENT_LEFT, 56, 14, Color(0.55, 0.40, 0.0))
	for p in decay_zones.keys():
		var drect := Rect2(ORIGIN + Vector2(p) * TILE, Vector2(TILE, TILE))
		draw_rect(drect, Color(0.55, 0.30, 0.80, 0.30))
		for team in decay_zones[p].keys():
			var dcol := Color(0.70, 0.40, 0.95) if team == "ally" else Color(0.95, 0.35, 0.55)
			draw_rect(Rect2(drect.position + Vector2(2, 2), drect.size - Vector2(4, 4)), dcol, false, 2.0)
			draw_string(font, drect.position + Vector2(4, 60), "衰%d" % int(decay_zones[p][team]["turns"]), HORIZONTAL_ALIGNMENT_LEFT, 56, 14, Color(0.35, 0.15, 0.55))
	for p in fog_zones.keys():
		var fogrect := Rect2(ORIGIN + Vector2(p) * TILE, Vector2(TILE, TILE))
		draw_rect(fogrect, Color(0.82, 0.85, 0.90, 0.78))
		draw_circle(fogrect.position + Vector2(20, 38), 14, Color(0.97, 0.97, 0.99, 0.85))
		draw_circle(fogrect.position + Vector2(42, 30), 11, Color(0.92, 0.94, 0.97, 0.85))
		draw_string(font, fogrect.position + Vector2(4, 60), "霧%d" % int(fog_zones[p]["turns"]), HORIZONTAL_ALIGNMENT_LEFT, 56, 14, Color(0.30, 0.35, 0.45))
	if state == "skill" and current_skill == "city_wall" and not selected.is_empty():
		for center in skill_tiles_arr:
			for c in Rules.wall_cells(selected, center):
				draw_rect(Rect2(ORIGIN + Vector2(c) * TILE + Vector2(3, 3), Vector2(TILE - 6, TILE - 6)), Color(0.45, 0.42, 0.38, 0.45))
	if state == "skill" and current_skill == "blast_arrow" and hover_tile in skill_tiles_arr:
		# 爆裂箭十字預覽：滑鼠停在可選命中格時，十字範圍加重顯示
		for c in Rules.blast_cross_tiles(map_rows, hover_tile):
			var crect := Rect2(ORIGIN + Vector2(c) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
			draw_rect(crect, Color(1.0, 0.45, 0.10, 0.35))
			draw_rect(crect, Color(1.0, 0.55, 0.15), false, 3.0)
	if state == "skill" and current_skill == "flame_cross" and hover_tile in skill_tiles_arr:
		# 烈焰十字預覽：十字加重顯示，草地擴散點燃格（不限十字）橘框標示，避免誤燒隊友腳下
		for c in Rules.flame_ignite_preview(map_rows, hover_tile):
			var srect := Rect2(ORIGIN + Vector2(c) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
			draw_rect(srect, Color(1.0, 0.55, 0.10), false, 2.0)
		for c in Rules.flame_cross_tiles(map_rows, hover_tile):
			var crect := Rect2(ORIGIN + Vector2(c) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
			draw_rect(crect, Color(1.0, 0.30, 0.05, 0.35))
			draw_rect(crect, Color(1.0, 0.45, 0.10), false, 3.0)
	if state == "skill" and current_skill == "rain_arrow" and hover_tile in skill_tiles_arr:
		# 天雨箭3×3預覽：滑鼠停在可選中心時，區域加重顯示；區域內單位紅框（隊友含自己加粗警示）
		var rain_area := Rules.rain_area_tiles(map_rows, hover_tile)
		for c in rain_area:
			var crect := Rect2(ORIGIN + Vector2(c) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
			draw_rect(crect, Color(0.55, 0.38, 0.18, 0.35))
			draw_rect(crect, Color(0.85, 0.55, 0.20), false, 3.0)
		for u in units:
			if u["hp"] > 0 and u["pos"] in rain_area:
				draw_rect(Rect2(ORIGIN + Vector2(u["pos"]) * TILE, Vector2(TILE, TILE)), Color(1, 0, 0), false, 6.0 if u["team"] == selected["team"] else 3.0)
	if state == "skill" and current_skill == "meteor" and hover_tile in skill_tiles_arr:
		# 隕石3×3預覽：區域加重顯示；區域內敵人紅框、隊友黃框標示（隊友不受傷）
		var meteor_area := Rules.meteor_area_tiles(map_rows, hover_tile)
		for c in meteor_area:
			var mrect2 := Rect2(ORIGIN + Vector2(c) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
			draw_rect(mrect2, Color(0.85, 0.30, 0.05, 0.40))
			draw_rect(mrect2, Color(1.0, 0.45, 0.10), false, 4.0)
		for u in units:
			if u["hp"] > 0 and u["pos"] in meteor_area:
				draw_rect(Rect2(ORIGIN + Vector2(u["pos"]) * TILE, Vector2(TILE, TILE)), Color(1, 0, 0) if u["team"] != selected["team"] else Color(1.0, 0.85, 0.2), false, 3.0)
	if state == "skill" and current_skill == "suppression_shot" and hover_tile in skill_tiles_arr:
		# 牽制射擊十字預覽：十字加重顯示；十字內敵人紅框、隊友黃框標示（隊友不受傷不緩速）
		var sup_cross := Rules.suppression_cross_tiles(map_rows, hover_tile)
		for c in sup_cross:
			var crect := Rect2(ORIGIN + Vector2(c) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
			draw_rect(crect, Color(0.15, 0.65, 0.60, 0.35))
			draw_rect(crect, Color(0.20, 0.85, 0.75), false, 3.0)
		for u in units:
			if u["hp"] > 0 and u["pos"] in sup_cross:
				draw_rect(Rect2(ORIGIN + Vector2(u["pos"]) * TILE, Vector2(TILE, TILE)), Color(1, 0, 0) if u["team"] != selected["team"] else Color(1.0, 0.85, 0.2), false, 3.0)
	if state == "skill" and current_skill == "poison_fog" and hover_tile in skill_tiles_arr:
		# 毒霧十字預覽：十字紫綠加重顯示；十字內敵人紅框、隊友黃框標示（隊友不中毒）
		var poison_cross := Rules.blast_cross_tiles(map_rows, hover_tile)
		for c in poison_cross:
			var prect := Rect2(ORIGIN + Vector2(c) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
			draw_rect(prect, Color(0.45, 0.75, 0.20, 0.35))
			draw_rect(prect, Color(0.55, 0.90, 0.25), false, 3.0)
		for u in units:
			if u["hp"] > 0 and u["pos"] in poison_cross:
				draw_rect(Rect2(ORIGIN + Vector2(u["pos"]) * TILE, Vector2(TILE, TILE)), Color(1, 0, 0) if u["team"] != selected["team"] else Color(1.0, 0.85, 0.2), false, 3.0)
	if state == "skill" and current_skill == "decay_field" and hover_tile in skill_tiles_arr:
		# 衰弱領域3×3預覽：區域紫色加重顯示；區域內敵人紅框、隊友黃框標示（隊友不受影響）
		var decay_area := Rules.decay_area_tiles(map_rows, hover_tile)
		for c in decay_area:
			var crect3 := Rect2(ORIGIN + Vector2(c) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
			draw_rect(crect3, Color(0.45, 0.15, 0.75, 0.50))
			draw_rect(crect3, Color(0.92, 0.65, 1.0), false, 4.0)
		for u in units:
			if u["hp"] > 0 and u["pos"] in decay_area:
				draw_rect(Rect2(ORIGIN + Vector2(u["pos"]) * TILE, Vector2(TILE, TILE)), Color(1, 0, 0) if u["team"] != selected["team"] else Color(1.0, 0.85, 0.2), false, 3.0)
	if state == "skill" and current_skill == "cross_heal" and hover_tile in skill_tiles_arr:
		for c in Rules.cross_heal_cross_tiles(map_rows, hover_tile):
			var crect := Rect2(ORIGIN + Vector2(c) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
			draw_rect(crect, Color(0.20, 0.85, 0.45, 0.35))
			draw_rect(crect, Color(0.30, 0.95, 0.55), false, 3.0)
		for u in Rules.cross_heal_units(map_rows, selected, units, hover_tile):
			draw_rect(Rect2(ORIGIN + Vector2(u["pos"]) * TILE, Vector2(TILE, TILE)), Color(0.30, 0.95, 0.55), false, 3.0)
	if state == "skill" and current_skill == "chain_blessing" and hover_tile in skill_tiles_arr:
		for c in Rules.blast_cross_tiles(map_rows, hover_tile):
			var crect2 := Rect2(ORIGIN + Vector2(c) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
			draw_rect(crect2, Color(0.95, 0.75, 0.25, 0.35))
			draw_rect(crect2, Color(1.0, 0.85, 0.35), false, 3.0)
		for u in Rules.chain_blessing_units(map_rows, selected, units, hover_tile):
			draw_rect(Rect2(ORIGIN + Vector2(u["pos"]) * TILE, Vector2(TILE, TILE)), Color(1.0, 0.85, 0.35), false, 5.0)
	# 祝福擴散預覽：hover 單體增益目標時，相鄰受惠隊友金框
	if state == "skill" and current_skill in ["inspire", "swift_blessing", "aegis_blessing"] and not selected.is_empty():
		var spread_hover := unit_at(hover_tile)
		if not spread_hover.is_empty() and spread_hover in targets:
			for u in Rules.bless_spread_units(selected, spread_hover, units):
				draw_rect(Rect2(ORIGIN + Vector2(u["pos"]) * TILE + Vector2(3, 3), Vector2(TILE - 6, TILE - 6)), Color(1.0, 0.85, 0.35), false, 4.0)
	# 治療餘韻預覽：hover 單體治療目標（技能或普通治療）時，溢出受惠者綠框
	if not selected.is_empty() and ((state == "skill" and current_skill in ["minor_heal", "heal"]) or (state in ["move", "action"] and bool(selected.get("healer", false)))):
		var echo_hover := unit_at(hover_tile)
		if not echo_hover.is_empty() and echo_hover in targets:
			var echo_recipient := Rules.heal_echo_target(selected, echo_hover, units)
			if not echo_recipient.is_empty():
				draw_rect(Rect2(ORIGIN + Vector2(echo_recipient["pos"]) * TILE + Vector2(3, 3), Vector2(TILE - 6, TILE - 6)), Color(0.30, 0.95, 0.55), false, 4.0)
	if state == "skill" and current_skill == "lightning_chain":
		var lc_hover := unit_at(hover_tile)
		if not lc_hover.is_empty() and lc_hover in targets:
			var lc_chain := Rules.lightning_chain_target(selected, lc_hover, units)
			if not lc_chain.is_empty():
				draw_line(tile_center(lc_hover["pos"]) + Vector2(30, 0), tile_center(lc_chain["pos"]) + Vector2(30, 0), Color(1.0, 0.9, 0.2), 4.0)
				draw_rect(Rect2(ORIGIN + Vector2(lc_chain["pos"]) * TILE + Vector2(3, 3), Vector2(TILE - 6, TILE - 6)), Color(1.0, 0.9, 0.2), false, 4.0)
	if state == "skill" and current_skill == "thrust" and hover_tile in skill_tiles_arr:
		for c in Rules.thrust_preview_tiles(map_rows, selected, hover_tile, walls):
			var trect2 := Rect2(ORIGIN + Vector2(c) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
			draw_rect(trect2, Color(1.0, 0.55, 0.10, 0.40))
			draw_rect(trect2, Color(1.0, 0.65, 0.15), false, 3.0)
		for u in Rules.thrust_units(map_rows, selected, units, hover_tile, walls):
			draw_rect(Rect2(ORIGIN + Vector2(u["pos"]) * TILE, Vector2(TILE, TILE)), Color(1, 0, 0), false, 3.0)
	if state == "skill" and current_skill == "retreat_shot" and not pending_retreat_target.is_empty():
		for p in skill_tiles_arr:
			var lrect := Rect2(ORIGIN + Vector2(p) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
			draw_rect(lrect, Color(0.15, 0.75, 0.35), false, 4.0)
	if state == "skill" and current_tool == "smoke_tool" and hover_tile in skill_tiles_arr:
		# 煙霧十字預覽：灰霧加重顯示；十字內敵人紅框、隊友黃框標示（隊友不受影響）
		var smoke_cross := Rules.blast_cross_tiles(map_rows, hover_tile)
		for c in smoke_cross:
			var srect3 := Rect2(ORIGIN + Vector2(c) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
			draw_rect(srect3, Color(0.78, 0.80, 0.84, 0.65))
			draw_rect(srect3, Color(0.95, 0.96, 0.98), false, 4.0)
		for u in units:
			if u["hp"] > 0 and u["pos"] in smoke_cross:
				draw_rect(Rect2(ORIGIN + Vector2(u["pos"]) * TILE, Vector2(TILE, TILE)), Color(1, 0, 0) if u["team"] != selected["team"] else Color(1.0, 0.85, 0.2), false, 3.0)
	if state == "skill" and current_tool == "dense_fog_device" and hover_tile in skill_tiles_arr:
		# 濃霧十字預覽：灰白霧加重顯示；十字內隊友綠框（受保護）、敵人黃框警示（站進霧裡同樣受保護）
		var fog_cross := Rules.blast_cross_tiles(map_rows, hover_tile)
		for c in fog_cross:
			var frect2 := Rect2(ORIGIN + Vector2(c) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
			draw_rect(frect2, Color(0.82, 0.85, 0.90, 0.70))
			draw_rect(frect2, Color(0.98, 0.98, 1.0), false, 4.0)
		for u in units:
			if u["hp"] > 0 and u["pos"] in fog_cross:
				draw_rect(Rect2(ORIGIN + Vector2(u["pos"]) * TILE, Vector2(TILE, TILE)), Color(0.25, 0.90, 0.35) if u["team"] == selected["team"] else Color(1.0, 0.85, 0.2), false, 4.0)
	if state == "skill" and current_tool in ["fire_oil", "freeze_device"] and hover_tile in skill_tiles_arr:
		# 火油瓶／冰凍裝置 hover：橘框／冰藍框加重目標格
		var hrect := Rect2(ORIGIN + Vector2(hover_tile) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
		var hcol := Color(1.0, 0.55, 0.10) if current_tool == "fire_oil" else Color(0.45, 0.80, 1.0)
		draw_rect(hrect, Color(hcol, 0.35))
		draw_rect(hrect, hcol, false, 4.0)
	if state == "skill" and current_tool == "heal_totem" and hover_tile in skill_tiles_arr:
		# 治療圖騰預覽：hover 放置格時3×3回復範圍綠框、範圍內受傷友軍標示
		for c in Rules.totem_area_tiles(map_rows, hover_tile):
			var trect2 := Rect2(ORIGIN + Vector2(c) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4))
			draw_rect(trect2, Color(0.25, 0.85, 0.35, 0.22))
			draw_rect(trect2, Color(0.25, 0.85, 0.35), false, 3.0)
		for u in units:
			if u["hp"] > 0 and u["team"] == selected["team"] and u["pos"] in Rules.totem_area_tiles(map_rows, hover_tile):
				draw_rect(Rect2(ORIGIN + Vector2(u["pos"]) * TILE, Vector2(TILE, TILE)), Color(0.25, 0.90, 0.35), false, 4.0 if u["hp"] < u["max_hp"] else 2.0)
	if state == "skill" and current_tool in ["rope", "grapple_hook"] and hover_tile in skill_tiles_arr:
		# 繩索／鉤索落點預覽：停在可拉敵人上時，綠框標拉近後落點
		var rope_hover := unit_at(hover_tile)
		if not rope_hover.is_empty():
			var landing: Vector2i = Rules.rope_pull_result(map_rows, selected, rope_hover, units, walls, frozen, Rules.HOOK_PULL if current_tool == "grapple_hook" else Rules.ROPE_PULL)["pos"]
			draw_rect(Rect2(ORIGIN + Vector2(landing) * TILE + Vector2(2, 2), Vector2(TILE - 4, TILE - 4)), Color(0.15, 0.75, 0.35), false, 4.0)
	for u in units: # 倒地單位：灰色扁圓＋「倒」標記（蘇生目標位置可見）
		if u["hp"] > 0:
			continue
		var dc := tile_center(u["pos"])
		var dcol: Color = u["color"]
		dcol = dcol.lerp(Color.GRAY, 0.75)
		dcol.a = 0.55
		var dtex := _unit_texture(String(u["name"]), String(u["team"]), String(u.get("job", "")))
		if dtex:
			# 有單位圖：灰化側倒顯示
			draw_set_transform(dc + Vector2(0, 12), -PI / 2.0, Vector2.ONE)
			var dsize := _unit_sprite_rect(Vector2.ZERO, dtex).size
			draw_texture_rect(dtex, Rect2(-dsize / 2.0, dsize), false, Color(0.78, 0.78, 0.78, 0.9))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_circle(dc + Vector2(0, 10), 21, Color(1, 1, 1, 0.85))
			draw_circle(dc + Vector2(0, 10), 18, dcol)
			draw_arc(dc + Vector2(0, 10), 21, 0, TAU, 24, Color(0.3, 0.3, 0.3, 0.8), 2.0)
		draw_string(font, dc + Vector2(-24, -30), "倒", HORIZONTAL_ALIGNMENT_CENTER, 48, 16, Color(0.25, 0.25, 0.25))
		draw_string(font, dc + Vector2(-48, 50), u["name"], HORIZONTAL_ALIGNMENT_CENTER, 96, 13, Color(0.35, 0.35, 0.35))
	for u in units:
		if u["hp"] <= 0:
			continue
		var c := tile_center(u["pos"])
		var col: Color = u["color"]
		if u["team"] == "ally" and u["acted"]:
			col = col.lerp(Color.GRAY, 0.65)
		if Rules.hidden_active(map_rows, u):
			col.a = 0.45 # 隱匿生效中半透明（仍看得見位置，但不可選為目標）
		var tex := _unit_texture(String(u["name"]), String(u["team"]), String(u.get("job", "")))
		if tex:
			# 腳下橢圓影子；選取中改金色橢圓框
			draw_set_transform(c + Vector2(0, 27), 0.0, Vector2(1.0, 0.32))
			draw_circle(Vector2.ZERO, 19, Color(0, 0, 0, 0.22))
			if u == selected:
				draw_arc(Vector2.ZERO, 21, 0, TAU, 32, Color(1.0, 0.85, 0.25), 4.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			var mod := Color.WHITE
			if u["team"] == "ally" and u["acted"]:
				mod = Color(0.58, 0.58, 0.58) # 已行動灰化
			if Rules.hidden_active(map_rows, u):
				mod.a = 0.45
			draw_texture_rect(tex, _unit_sprite_rect(c, tex), false, mod)
		else:
			# 無單位圖的一般敵人：白框描邊與單位圖一致（選取時金框）
			draw_circle(c, 27, Color.WHITE)
			draw_circle(c, 24, col)
			draw_arc(c, 27, 0, TAU, 32, Color(1.0, 0.85, 0.25) if u == selected else Color(0, 0, 0, 0.35), 2.0)
		if int(u.get("immovable_turns", 0)) > 0:
			draw_arc(c, 28, 0, TAU, 32, Color(0.95, 0.75, 0.2), 3.0)
		if Rules.is_def_down(u):
			draw_arc(c, 34, 0, TAU, 32, Color(0.75, 0.35, 0.95), 3.0)
		if not Rules.coverer_of(u).is_empty():
			draw_arc(c, 31, 0, TAU, 32, Color(0.35, 0.70, 1.0), 2.0)
		if Rules.is_marked(u):
			# 標記圖示（無迷霧系統，「位置可見」以準星標示）：橘圈準星＋「標」
			draw_arc(c, 30, 0, TAU, 32, Color(1.0, 0.45, 0.05), 3.0)
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				draw_line(c + d * 26, c + d * 38, Color(1.0, 0.45, 0.05), 3.0)
			draw_string(font, c + Vector2(20, -28), "標", HORIZONTAL_ALIGNMENT_LEFT, 24, 16, Color(0.85, 0.35, 0.0))
		if Rules.is_hidden(u):
			var hide_col := Color(0.15, 0.70, 0.55) if Rules.hidden_active(map_rows, u) else Color(0.55, 0.55, 0.55)
			draw_arc(c, 29, 0, TAU, 32, hide_col, 3.0)
			draw_string(font, c + Vector2(20, 34), "隱", HORIZONTAL_ALIGNMENT_LEFT, 24, 15, hide_col)
		if int(u.get("rooted_turns", 0)) > 0:
			draw_arc(c, 26, 0, TAU, 32, Color(0.45, 0.28, 0.10), 4.0)
			draw_string(font, c + Vector2(-30, 34), "定", HORIZONTAL_ALIGNMENT_LEFT, 24, 15, Color(0.40, 0.22, 0.05))
		if Rules.has_shield(u):
			# 護盾（庇護）：亮青雙圈＋「盾N」（剩餘回合），與掩護藍圈區分
			draw_arc(c, 27, 0, TAU, 32, Color(0.35, 0.95, 0.95), 3.0)
			draw_arc(c, 23, 0, TAU, 32, Color(0.35, 0.95, 0.95, 0.55), 2.0)
			draw_string(font, c + Vector2(25, -2), "盾%d" % int(u["shield_turns"]), HORIZONTAL_ALIGNMENT_LEFT, 32, 15, Color(0.05, 0.55, 0.60))
		var buff_parts: Array = []
		if Rules.buff_amount(u, "atk") > 0:
			buff_parts.append("攻+%d" % Rules.buff_amount(u, "atk"))
		if Rules.buff_amount(u, "move") > 0:
			buff_parts.append("速+%d" % Rules.buff_amount(u, "move"))
		if Rules.buff_amount(u, "def") > 0:
			buff_parts.append("防+%d" % Rules.buff_amount(u, "def"))
		if bool(u.get("roar_active", false)):
			buff_parts.append("怒吼攻+40防-30")
		if bool(u.get("sprint_active", false)):
			buff_parts.append("疾走+2")
		if Rules.aim_pending(u):
			buff_parts.append("瞄準+1")
		if Rules.sidestep_pending(u):
			buff_parts.append("側步待發")
		if not buff_parts.is_empty():
			draw_string(font, c + Vector2(-80, -54), " ".join(buff_parts), HORIZONTAL_ALIGNMENT_CENTER, 160, 15, Color(0.85, 0.45, 0.05))
		var debuff_parts: Array = []
		if Rules.is_weakened(u):
			debuff_parts.append("攻-%d" % Rules.atk_down_amount(u))
		if Rules.is_slowed(u):
			debuff_parts.append("速-%d" % Rules.slow_amount(u))
		if Rules.is_poisoned(u):
			debuff_parts.append("毒%d" % Rules.poison_amount(u))
		if Rules.is_confused(u):
			debuff_parts.append("混亂")
		if Rules.is_silenced(u):
			debuff_parts.append("封魔")
		if Rules.in_decay_zone(u, decay_zones):
			debuff_parts.append("衰防-%d" % Rules.decay_zone_amount(u, decay_zones))
		if not debuff_parts.is_empty():
			draw_string(font, c + Vector2(-48, 64), " ".join(debuff_parts), HORIZONTAL_ALIGNMENT_CENTER, 96, 14, Color(0.45, 0.20, 0.65))
		if not tex:
			draw_string(font, c + Vector2(-24, 6), String(u["name"]).substr(0, 1), HORIZONTAL_ALIGNMENT_CENTER, 48, 20, Color.WHITE)
		draw_string_outline(font, c + Vector2(-48, 50), u["name"], HORIZONTAL_ALIGNMENT_CENTER, 96, 13, 4, Color(1, 1, 1, 0.85))
		draw_string(font, c + Vector2(-48, 50), u["name"], HORIZONTAL_ALIGNMENT_CENTER, 96, 13, Color(0.1, 0.1, 0.1))
		if bool(u.get("protect_npc", false)):
			draw_arc(c, 30, 0, TAU, 32, Color(0.95, 0.75, 0.2), 3.0)
			draw_string_outline(font, c + Vector2(-32, -52), "保護", HORIZONTAL_ALIGNMENT_CENTER, 64, 15, 4, Color(1, 1, 1, 0.9))
			draw_string(font, c + Vector2(-32, -52), "保護", HORIZONTAL_ALIGNMENT_CENTER, 64, 15, Color(0.75, 0.45, 0.0))
		elif bool(u.get("guest", false)):
			# 客座與一般隊員區分：第一場友軍AI、第二場可操作客座
			var guest_tag := "友軍AI" if bool(u.get("ai_controlled", false)) else "客座"
			draw_arc(c, 30, 0, TAU, 32, Color(0.35, 0.75, 0.95), 3.0)
			draw_string_outline(font, c + Vector2(-40, -52), guest_tag, HORIZONTAL_ALIGNMENT_CENTER, 80, 15, 4, Color(1, 1, 1, 0.9))
			draw_string(font, c + Vector2(-40, -52), guest_tag, HORIZONTAL_ALIGNMENT_CENTER, 80, 15, Color(0.05, 0.40, 0.65))
		var bar := Rect2(c + Vector2(-24, -45), Vector2(48, 7))
		draw_rect(bar, Color(0.2, 0.2, 0.2))
		draw_rect(Rect2(bar.position, Vector2(48.0 * u["hp"] / u["max_hp"], 7)), Color(0.3, 0.85, 0.35))
		var mp_bar := Rect2(c + Vector2(-24, -37), Vector2(48, 5))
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

## 橫向演出特效（美術第16批：9 類特效覆蓋全部技能／普攻／工具＋擂台舞台背景；
## 攻擊姿勢依 DESIGN 用立繪切入＋前衝傾斜＋速度線，不做逐幀動畫）
const PRES_BG_PATH := "res://assets/backgrounds/presentation-arena-v1.webp"
const FX_PATHS := {
	"slash": "res://assets/fx/fx-slash-v1.webp",
	"arrow": "res://assets/fx/fx-arrow-v2.webp",  # 單支箭水平飛行（v1 三支斜箭像爪擊，已棄用）
	"fire": "res://assets/fx/fx-fire-v1.webp",
	"ice": "res://assets/fx/fx-ice-v1.webp",
	"lightning": "res://assets/fx/fx-lightning-v1.webp",
	"earth": "res://assets/fx/fx-earth-v1.webp",
	"heal": "res://assets/fx/fx-heal-v1.webp",
	"buff": "res://assets/fx/fx-buff-v1.webp",
	"curse": "res://assets/fx/fx-curse-v1.webp",
}
const SKILL_FX := {
	"shield_bash": "slash", "stance": "earth", "taunt": "buff", "cover": "earth",
	"iron_push": "earth", "immovable": "earth", "city_wall": "earth",
	"roar": "buff", "reckless_strike": "slash", "leap_strike": "slash",
	"whirlwind": "slash", "blood_rage": "buff", "grapple_throw": "slash", "asura_field": "slash",
	"thrust": "slash", "sidestep": "buff", "armor_break": "slash", "swallow_return": "slash",
	"gale_combo": "slash", "sword_wave": "slash", "musou_blade": "slash",
	"aim": "buff", "lob": "arrow", "pin_arrow": "arrow", "double_arrow": "arrow",
	"blast_arrow": "fire", "pierce_arrow": "arrow", "rain_arrow": "arrow",
	"fire_spark": "fire", "ice_cone": "ice", "lightning_chain": "lightning",
	"earth_wall": "earth", "flame_cross": "fire", "blizzard": "ice", "meteor": "fire",
	"sprint": "buff", "mark": "buff", "retreat_shot": "arrow", "trap": "earth",
	"forest_hide": "buff", "suppression_shot": "arrow", "hunting_ground": "earth",
	"minor_heal": "heal", "purify": "heal", "heal": "heal", "sanctuary": "heal",
	"cross_heal": "heal", "revive": "heal", "holy_field": "heal",
	"inspire": "buff", "swift_blessing": "buff", "aegis_blessing": "buff",
	"chain_blessing": "buff", "mana_song": "buff", "re_action": "buff", "hero_epic": "buff",
	"weaken": "curse", "slow_curse": "curse", "poison_fog": "curse", "silence": "curse",
	"confusion": "curse", "decay_field": "curse", "fate_reversal": "curse",
}
const TOOL_FX := {
	"trap_tool": "earth", "heavy_trap_tool": "earth", "barricade_tool": "earth",
	"smoke_tool": "curse", "dense_fog_device": "curse", "rope": "slash",
	"grapple_hook": "slash", "fire_oil": "fire", "freeze_device": "ice", "heal_totem": "heal",
	"first_aid_kit": "heal",
}
var fx_tex_cache: Dictionary = {}
var pres_bg_cache: Texture2D = null

func _fx_texture(key: String) -> Texture2D:
	if key not in FX_PATHS:
		return null
	if key not in fx_tex_cache:
		var path := String(FX_PATHS[key])
		fx_tex_cache[key] = load(path) if ResourceLoader.exists(path) else null
	return fx_tex_cache[key]

## 這次演出用哪類特效：技能／工具查表，普攻依職業系，Boss 招牌技能依名稱
func _pres_fx_key() -> String:
	var skill := String(pres.get("skill", ""))
	if skill in SKILL_FX:
		return String(SKILL_FX[skill])
	var tool := String(pres.get("tool", ""))
	if tool in TOOL_FX:
		return String(TOOL_FX[tool])
	var atk: Dictionary = pres["attacker"]
	var signature := String(atk.get("signature", ""))
	if state == "boss_pres" and signature != "":
		if "箭" in signature or "射" in signature:
			return "arrow"
		if "混亂" in signature or "霧" in signature:
			return "curse"
		if "鐵壁" in signature or "城牆" in signature:
			return "earth"
		return "slash"
	if bool(pres.get("heal", false)):
		return "heal"
	match String(atk.get("job", "")):
		"弓手", "遊俠":
			return "arrow"
		"元素法師", "大魔導":
			return "fire"
		"詛咒師":
			return "curse"
		"祝福者", "聖女":
			return "buff"
		"治療師":
			return "heal"
	return "slash"

## 演出人物：有立繪用金邊立繪切入（目標左右翻轉面對攻擊者），
## 只有單位圖用單位圖放大，都沒有（一般敵人）維持色塊占位。
## bottom_center 為腳底中心，tilt 為前衝傾斜（弧度，正值倒向右），flash 0..1 受擊閃紅。
func _draw_pres_figure(bottom_center: Vector2, unit: Dictionary, flip: bool, tilt: float, flash: float) -> void:
	var modulate := Color(1, 1, 1).lerp(Color(1.6, 0.45, 0.45), flash)
	# 腳下影子
	draw_circle(bottom_center + Vector2(0, 6), 120, Color(0, 0, 0, 0.30))
	var portrait := _portrait_texture(String(unit["name"]))
	if portrait != null:
		var size := Vector2(330, 440)
		draw_set_transform(bottom_center, tilt, Vector2(-1, 1) if flip else Vector2.ONE)
		draw_rect(Rect2(Vector2(-size.x / 2 - 5, -size.y - 5), size + Vector2(10, 10)), Color(0.10, 0.14, 0.30, 0.92))
		draw_rect(Rect2(Vector2(-size.x / 2 - 5, -size.y - 5), size + Vector2(10, 10)), Color(0.85, 0.68, 0.25), false, 3.0)
		draw_texture_rect(portrait, Rect2(Vector2(-size.x / 2, -size.y), size), false, modulate)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	elif _unit_texture(String(unit["name"]), String(unit.get("team", "")), String(unit.get("job", ""))) != null:
		var tex := _unit_texture(String(unit["name"]), String(unit.get("team", "")), String(unit.get("job", "")))
		var h := 420.0
		var w := h * float(tex.get_width()) / float(tex.get_height())
		draw_set_transform(bottom_center, tilt, Vector2(-1, 1) if flip else Vector2.ONE)
		draw_texture_rect(tex, Rect2(Vector2(-w / 2, -h), Vector2(w, h)), false, modulate)
		draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
	else:
		_draw_big_figure(bottom_center + Vector2(0, -210), unit["color"], "", flip)
	# 名牌
	var plate := Rect2(bottom_center + Vector2(-150, 18), Vector2(300, 40))
	draw_rect(plate, Color(0.05, 0.09, 0.22, 0.88))
	draw_rect(plate, Color(0.85, 0.68, 0.25, 0.9), false, 2.0)
	draw_string(font, plate.position + Vector2(0, 29), "%s（%s）" % [unit["name"], unit["job"]], HORIZONTAL_ALIGNMENT_CENTER, 300, 22, Color(0.97, 0.94, 0.86))

func _draw_presentation() -> void:
	var t: float = pres["t"]
	var atk: Dictionary = pres["attacker"]
	var tgt: Dictionary = pres["target"]
	if pres_bg_cache == null and ResourceLoader.exists(PRES_BG_PATH):
		pres_bg_cache = load(PRES_BG_PATH)
	if pres_bg_cache != null:
		draw_texture_rect(pres_bg_cache, Rect2(0, 0, 1280, 720), false, Color(0.88, 0.88, 0.94))
	else:
		draw_rect(Rect2(0, 0, 1280, 720), Color(0.12, 0.14, 0.25))
		draw_rect(Rect2(0, 520, 1280, 200), Color(0.30, 0.35, 0.28))
	var fx_key := _pres_fx_key()
	var slide := clampf(t / 0.5, 0.0, 1.0)
	var ease := 1.0 - pow(1.0 - slide, 3.0)
	# 前衝：近戰大幅、遠程小幅、治療／祝福不前衝改微微上浮
	var lunge := 0.0
	var tilt := 0.0
	var lift := 0.0
	if t > 0.7 and t < 1.1:
		var k := sin((t - 0.7) / 0.4 * PI)
		if fx_key in ["heal", "buff"]:
			lift = k * 14.0
		elif fx_key in ["arrow", "fire", "ice", "lightning", "curse"]:
			lunge = k * 36.0
			tilt = k * 0.03
		else:
			lunge = k * 110.0
			tilt = k * 0.055
	var ax := lerpf(-220.0, 300.0, ease) + lunge
	var shake := 0.0
	if t > 0.9 and t < 1.4 and not bool(pres.get("heal", false)):
		shake = sin(t * 60.0) * 8.0
	var tx := lerpf(1500.0, 980.0, ease) + shake
	var flash := 0.0
	if t >= 0.9 and t < 1.25 and int(pres.get("amount", 0)) > 0 and not bool(pres.get("heal", false)):
		flash = 1.0 - (t - 0.9) / 0.35
	# 速度線（前衝時）
	if lunge > 20.0:
		for i in range(7):
			var ly := 210.0 + float(i) * 52.0
			var lx := ax - 190.0 - float(i % 3) * 46.0
			draw_line(Vector2(lx, ly), Vector2(lx + 130.0 + lunge, ly), Color(1, 1, 1, 0.35), 3.0)
	_draw_pres_figure(Vector2(ax, 592 - lift), atk, false, tilt, 0.0)
	_draw_pres_figure(Vector2(tx, 592), tgt, true, 0.0, flash)
	# 特效：斬擊／箭矢自攻擊者飛向目標，其餘在目標（自 buff／治療自己時在攻擊者）身上爆開
	var fx := _fx_texture(fx_key)
	if fx != null and t >= 0.72:
		var self_fx: bool = tgt == atk
		var fx_center := Vector2(ax if self_fx else tx, 408.0 if fx_key in ["earth", "heal", "buff", "ice"] else 372.0)
		var alpha := 1.0
		var scale_k := 1.0
		if fx_key in ["slash", "arrow"] and not self_fx:
			var travel := clampf((t - 0.72) / 0.23, 0.0, 1.0)
			# 箭矢圖寬而薄：中心停在目標左側，讓箭頭命中身體、不穿出畫面右側
			fx_center.x = lerpf(ax + 190.0, tx - 170.0 if fx_key == "arrow" else tx, travel)
			scale_k = lerpf(0.62, 1.05, travel)
			if t > 1.55:
				alpha = clampf(1.0 - (t - 1.55) / 0.55, 0.0, 1.0)
		else:
			var pop := clampf((t - 0.85) / 0.18, 0.0, 1.0)
			if pop <= 0.0:
				alpha = 0.0
			scale_k = lerpf(0.55, 1.08, 1.0 - pow(1.0 - pop, 2.0))
			if t > 1.7:
				alpha = clampf(1.0 - (t - 1.7) / 0.55, 0.0, 1.0)
		if alpha > 0.0:
			var fx_size := (500.0 if fx_key == "arrow" else 380.0) * scale_k  # 箭矢內容薄，放大才看得清是一支箭
			draw_texture_rect(fx, Rect2(fx_center - Vector2(fx_size, fx_size) / 2, Vector2(fx_size, fx_size)), false, Color(1, 1, 1, alpha))
	if t > 0.9:
		var label: String = pres.get("label", "")
		if pres["amount"] > 0:
			label = (label + " " if label != "" else "") + (("+%d HP" % pres["amount"]) if pres["heal"] else ("%d 傷害！" % pres["amount"]))
		if label != "":
			var banner := Rect2(340, 42, 600, 64)
			draw_rect(banner, Color(0.05, 0.09, 0.24, 0.90))
			draw_rect(banner, Color(0.85, 0.68, 0.25), false, 2.5)
			draw_string(font, banner.position + Vector2(0, 45), label, HORIZONTAL_ALIGNMENT_CENTER, 600, 36, Color(0.45, 1.0, 0.55) if pres["heal"] else Color(1.0, 0.86, 0.35))
	draw_string_outline(font, Vector2(440, 700), "點擊或按空白鍵跳過", HORIZONTAL_ALIGNMENT_CENTER, 400, 18, 4, Color(0, 0, 0, 0.8))
	draw_string(font, Vector2(440, 700), "點擊或按空白鍵跳過", HORIZONTAL_ALIGNMENT_CENTER, 400, 18, Color(1, 1, 1, 0.85))

func _draw_big_figure(center: Vector2, color: Color, label: String, flip: bool) -> void:
	var dir := -1.0 if flip else 1.0
	draw_circle(center + Vector2(0, -110), 42, Color(0.96, 0.80, 0.65))
	draw_rect(Rect2(center + Vector2(-48, -68), Vector2(96, 150)), color)
	var weapon_x := center.x + dir * 40.0 + minf(0.0, dir * 90.0)
	draw_rect(Rect2(Vector2(weapon_x, center.y - 50), Vector2(90, 16)), Color(0.75, 0.75, 0.80))
	draw_rect(Rect2(center + Vector2(-44, 82), Vector2(34, 110)), color.darkened(0.3))
	draw_rect(Rect2(center + Vector2(10, 82), Vector2(34, 110)), color.darkened(0.3))
	if label != "":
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

# ===== 介面皮膚（美術第11批：深藍金邊面板／按鈕，九宮格素材；v3 只留細金邊線、無角落菱形裝飾）=====
const UI_PANEL_PATH := "res://assets/ui/panel-deepblue-gold-v3.webp"
const UI_BUTTON_PATHS := {
	"normal": "res://assets/ui/button-deepblue-gold-v3.webp",
	"hover": "res://assets/ui/button-deepblue-gold-hover-v3.webp",
	"pressed": "res://assets/ui/button-deepblue-gold-pressed-v3.webp",
	"disabled": "res://assets/ui/button-deepblue-gold-disabled-v3.webp",
}
const UI_CREST_PATH := "res://assets/ui/crest-gold-v3.webp"
var ui_style_cache: Dictionary = {}

func _ui_style(path: String, margin_x: int, margin_y: int) -> StyleBoxTexture:
	var key := "%s|%d|%d" % [path, margin_x, margin_y]
	if key not in ui_style_cache:
		var sb := StyleBoxTexture.new()
		sb.texture = load(path) if ResourceLoader.exists(path) else null
		sb.texture_margin_left = margin_x
		sb.texture_margin_right = margin_x
		sb.texture_margin_top = margin_y
		sb.texture_margin_bottom = margin_y
		sb.content_margin_left = margin_x
		sb.content_margin_right = margin_x
		sb.content_margin_top = margin_y / 2.0
		sb.content_margin_bottom = margin_y / 2.0
		sb.modulate_color = Color(0.90, 0.90, 0.94, 0.96)  # 金邊再收一點，不搶內容
		ui_style_cache[key] = sb
	return ui_style_cache[key]

func _skin_button(b: Button) -> void:
	for state in UI_BUTTON_PATHS:
		b.add_theme_stylebox_override(state, _ui_style(String(UI_BUTTON_PATHS[state]), 10, 10))
	b.add_theme_stylebox_override("focus", _ui_style(String(UI_BUTTON_PATHS["hover"]), 10, 10))
	b.add_theme_color_override("font_color", Color(0.97, 0.94, 0.86))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.90, 0.55))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.85, 0.40))
	b.add_theme_color_override("font_disabled_color", Color(0.62, 0.62, 0.60))
	b.add_theme_color_override("font_focus_color", Color(1.0, 0.90, 0.55))

## 小按鈕素色細邊（邊框分級：金邊只用在大面積面板／分頁／大按鈕；
## 整裝角色切換、戰鬥選單等小按鈕不用金邊，選中靠填充亮色）
func _plain_button(b: Button, selected: bool = false) -> void:
	var border := Color(0.62, 0.70, 0.86, 0.75) if selected else Color(0.36, 0.42, 0.55, 0.45)
	b.add_theme_stylebox_override("normal", _style_box(Color(0.22, 0.36, 0.58, 0.95) if selected else Color(0.13, 0.17, 0.28, 0.95), border, 1))
	b.add_theme_stylebox_override("hover", _style_box(Color(0.27, 0.42, 0.66, 0.95) if selected else Color(0.19, 0.25, 0.40, 0.95), Color(0.52, 0.59, 0.74, 0.70), 1))
	b.add_theme_stylebox_override("pressed", _style_box(Color(0.24, 0.34, 0.52, 0.95), Color(0.52, 0.59, 0.74, 0.70), 1))
	b.add_theme_stylebox_override("disabled", _style_box(Color(0.10, 0.11, 0.14, 0.95), Color(0.28, 0.30, 0.36, 0.40), 1))
	b.add_theme_stylebox_override("focus", _style_box(Color(0, 0, 0, 0), Color(0.68, 0.73, 0.84, 0.80), 1))
	b.add_theme_color_override("font_color", Color(0.97, 0.94, 0.86))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.65))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 0.88, 0.50))
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.55, 0.58))
	b.add_theme_color_override("font_focus_color", Color(1.0, 0.92, 0.65))

## 不佔行動技能按鈕青藍色（戰鬥選單）；用過／不可用走 disabled 灰色
func _free_action_button(b: Button) -> void:
	b.add_theme_stylebox_override("normal", _style_box(FREE_ACTION_BG, FREE_ACTION_BORDER, 1))
	b.add_theme_stylebox_override("hover", _style_box(FREE_ACTION_BG.lightened(0.18), FREE_ACTION_BORDER.lightened(0.15), 1))
	b.add_theme_stylebox_override("pressed", _style_box(FREE_ACTION_BG.darkened(0.12), FREE_ACTION_BORDER, 1))
	b.add_theme_color_override("icon_normal_color", FREE_ACTION_ICON_TINT)
	b.add_theme_color_override("icon_hover_color", FREE_ACTION_ICON_TINT)
	b.add_theme_color_override("icon_pressed_color", FREE_ACTION_ICON_TINT)

## 格子字級依字數分級、不換行：2–3 字正常、4 字縮一級、5 字以上再縮一級
func _cell_font_size(text: String, base: int) -> int:
	var n := text.replace("【被】", "").length()
	if n >= 5:
		return maxi(10, base - 4)
	if n == 4:
		return maxi(10, base - 2)
	return base

## 深藍金邊面板（加入 screen_nodes，呼叫端要在文字／按鈕之前呼叫才會在底層）
func _ui_panel(pos: Vector2, size: Vector2) -> Panel:
	var panel := Panel.new()
	panel.position = pos
	panel.size = size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _ui_style(UI_PANEL_PATH, 10, 10))
	add_child(panel)
	screen_nodes.append(panel)
	return panel

func _screen_label(text: String, pos: Vector2, size_px: int, width: float = 1000.0) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = Vector2(width, 400)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", Color.WHITE)
	# 場景背景上白字加深色影，避免亮部吃字（深藍底上同樣無害）
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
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
	_skin_button(b)
	b.pressed.connect(cb)
	add_child(b)
	screen_nodes.append(b)
	return b

# ===== 劇情對話 =====

## 對話立繪（美術第1批原團隊4人＋第3批佩菈、雷蒙與招募池近戰4人＋第4批招募池遠攻4人；其他角色之後小批補上，沒有立繪就維持純文字版面）
const PORTRAIT_PATHS := {
	"洛恩": "res://assets/portraits/lorn-v2.webp",
	"巴爾特": "res://assets/portraits/balt-v1.webp",
	"米菈": "res://assets/portraits/mira-v2.webp",
	"希雅": "res://assets/portraits/shia-v1.webp",
	"佩菈": "res://assets/portraits/perla-v1.webp",
	"雷蒙": "res://assets/portraits/raymond-v1.webp",
	"賽恩": "res://assets/portraits/sain-v1.webp",
	"葛倫": "res://assets/portraits/glenn-v1.webp",
	"塔妮亞": "res://assets/portraits/tania-v1.webp",
	"尤金": "res://assets/portraits/eugene-v1.webp",
	"諾亞": "res://assets/portraits/noah-v1.webp",
	"芙蕾": "res://assets/portraits/fray-v1.webp",
	"琳恩": "res://assets/portraits/lynn-v1.webp",
	"柯爾": "res://assets/portraits/cole-v1.webp",
	"奧托": "res://assets/portraits/otto-v1.webp",
	"維拉": "res://assets/portraits/vera-v1.webp",
	"莉瑟": "res://assets/portraits/lise-v1.webp",
	"馬可": "res://assets/portraits/marco-v1.webp",
	"艾莉絲": "res://assets/portraits/alice-v1.webp",
	"奧蘭多": "res://assets/portraits/orlando-v1.webp",
	"薇爾丹蒂": "res://assets/portraits/verdandi-v2.webp",
	"葛拉漢": "res://assets/portraits/graham-v1.webp",
	"賽拉斯": "res://assets/portraits/silas-v1.webp",
	"莫爾嘉娜": "res://assets/portraits/morgana-v1.webp",
	"凱伊": "res://assets/portraits/kai-v1.webp",
	"瑟琳娜": "res://assets/portraits/serena-v1.webp",
}
var portrait_cache: Dictionary = {}

func _portrait_texture(speaker: String) -> Texture2D:
	if speaker not in PORTRAIT_PATHS:
		return null
	if speaker not in portrait_cache:
		var path := String(PORTRAIT_PATHS[speaker])
		portrait_cache[speaker] = load(path) if ResourceLoader.exists(path) else null
	return portrait_cache[speaker]

## 招募頭像：立繪上半部一致裁切（512x682 取中央頭部區），加淡框；回傳節點供測試檢查
func _portrait_head(member_name: String, pos: Vector2, size: Vector2, selected: bool = false) -> TextureRect:
	var tex := _portrait_texture(member_name)
	if tex == null:
		return null
	var frame := Panel.new()
	frame.position = pos - Vector2(3, 3)
	frame.size = size + Vector2(6, 6)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", _style_box(Color(0.08, 0.10, 0.16, 0.9), Color(1, 0.88, 0.42, 0.95) if selected else Color(0.50, 0.55, 0.68, 0.45), 2 if selected else 1))
	add_child(frame)
	screen_nodes.append(frame)
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(66, 0, 380, 335)
	var pic := TextureRect.new()
	pic.texture = atlas
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.position = pos
	pic.size = size
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pic)
	screen_nodes.append(pic)
	return pic

func _mark_story_seen(scene_id: String) -> void:
	story_seen[scene_id] = true
	# 戰前快照同步已看旗標：主戰敗北回戰前、或讀自動存檔，都不重播賽前對話
	if not pre_battle.is_empty():
		pre_battle["story_seen"] = story_seen.duplicate()
		pre_battle["party_name"] = party_name

## 依序播場景（已看過自動跳過）；queue 可含 "__party_name__" 取名輸入。
func _play_dialogue(ids: Array, callback: Callable) -> void:
	dialogue_queue = []
	for scene_id in ids:
		var sid := String(scene_id)
		if sid == "__party_name__" or (DialogueData.has_scene(sid) and not bool(story_seen.get(sid, false))):
			dialogue_queue.append(sid)
	dialogue_callback = callback
	_next_dialogue_scene()

func _next_dialogue_scene() -> void:
	if dialogue_queue.is_empty():
		dialogue_current_id = ""
		var cb := dialogue_callback
		dialogue_callback = Callable()
		if cb.is_valid():
			cb.call()
		return
	var scene_id := String(dialogue_queue.pop_front())
	if scene_id == "__party_name__":
		_show_party_name_input()
		return
	dialogue_current_id = scene_id
	dialogue_line_idx = 0
	_mark_story_seen(scene_id)
	_render_dialogue_line()

func _render_dialogue_line() -> void:
	screen = "dialogue"
	_clear_screen()
	_set_battle_ui_visible(false)
	var scene_data := DialogueData.get_scene(dialogue_current_id)
	var lines: Array = scene_data.get("lines", [])
	if dialogue_line_idx >= lines.size():
		_next_dialogue_scene()
		return
	var line: Array = lines[dialogue_line_idx]
	var speaker := String(line[0])
	var body := DialogueData.render_text(String(line[1]), party_name)
	_screen_label(String(scene_data.get("title", "")), Vector2(140, 64), 28, 1000)
	_ui_panel(Vector2(140, 292), Vector2(1000, 264))
	# 立繪在面板左側、往上探出面板；文字右移避開，沒有立繪的說話者與旁白維持全寬
	var text_x := 180.0
	var text_w := 920.0
	var portrait := _portrait_texture(speaker)
	if portrait != null:
		_ui_panel(Vector2(164, 146), Vector2(260, 348))
		var pic := TextureRect.new()
		pic.texture = portrait
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.position = Vector2(168, 150)
		pic.size = Vector2(252, 340)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(pic)
		screen_nodes.append(pic)
		text_x = 456.0
		text_w = 644.0
	if speaker != "":
		var sp := _screen_label(speaker, Vector2(text_x, 322), 24, text_w)
		sp.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
		sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var txt := _screen_label(body, Vector2(text_x, 364 if speaker != "" else 336), 26, text_w)
	txt.size = Vector2(text_w, 168)
	txt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if speaker == "":
		txt.add_theme_color_override("font_color", Color(0.86, 0.88, 0.94))
	_screen_button("下一句", Vector2(740, 584), _advance_dialogue, false, 180)
	_screen_button("跳過", Vector2(940, 584), _skip_dialogue_scene, false, 180)
	queue_redraw()

func _advance_dialogue() -> void:
	if screen != "dialogue":
		return
	dialogue_line_idx += 1
	_render_dialogue_line()

func _skip_dialogue_scene() -> void:
	if screen != "dialogue":
		return
	_next_dialogue_scene()

func _show_party_name_input() -> void:
	screen = "party_name"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label("補登名冊・重新取名", Vector2(140, 64), 28, 1000)
	_ui_panel(Vector2(140, 292), Vector2(1000, 264))
	var name_hint := _screen_label("團名最多 4 個字，後面固定接「冒險團」。不填就沿用「無名冒險團」。", Vector2(300, 326), 18, 680)
	name_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	party_name_input = LineEdit.new()
	party_name_input.position = Vector2(300, 386)
	party_name_input.size = Vector2(360, 56)
	party_name_input.max_length = 4
	party_name_input.placeholder_text = "無名"
	party_name_input.add_theme_font_size_override("font_size", 30)
	party_name_input.text_submitted.connect(func(_t: String) -> void: _confirm_party_name())
	add_child(party_name_input)
	screen_nodes.append(party_name_input)
	_screen_label("冒險團", Vector2(676, 392), 30, 220)
	var name_preview := _screen_label("送出後：無名冒險團", Vector2(300, 462), 18, 680)
	name_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	party_name_input.text_changed.connect(func(t: String) -> void:
		var shown := t.strip_edges()
		name_preview.text = "送出後：%s冒險團" % (shown if shown != "" else "無名"))
	_screen_button("確認", Vector2(740, 584), _confirm_party_name, false, 180)
	party_name_input.grab_focus()
	queue_redraw()

func _confirm_party_name() -> void:
	if screen != "party_name" or party_name_input == null:
		return
	var normalized := DialogueData.normalize_party_name(party_name_input.text)
	if normalized == "":
		return
	party_name = normalized
	if not pre_battle.is_empty():
		pre_battle["party_name"] = party_name
	_next_dialogue_scene()

func _show_title() -> void:
	screen = "title"
	_clear_screen()
	_set_battle_ui_visible(false)
	_ui_panel(Vector2(220, 108), Vector2(840, 216))
	if ResourceLoader.exists(UI_CREST_PATH):
		var crest := TextureRect.new()
		crest.texture = load(UI_CREST_PATH)
		crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crest.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		crest.position = Vector2(596, 18)
		crest.size = Vector2(88, 88)
		crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(crest)
		screen_nodes.append(crest)
	var game_title := _screen_label("瑟蘭迪亞戰記：千年慶典", Vector2(220, 150), 56, 840)
	game_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game_title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.55))
	game_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	game_title.add_theme_constant_override("shadow_offset_x", 3)
	game_title.add_theme_constant_override("shadow_offset_y", 3)
	var game_sub := _screen_label("王國建國千年慶典\n原團隊 4 人，還缺 2 人才達參賽名額。", Vector2(340, 240), 22, 600)
	game_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	party_name = DialogueData.DEFAULT_PARTY_NAME
	story_seen = {}
	dialogue_queue = []
	pending_post_dialogue = []
	actions_left = 4
	recruit_done = false
	round_idx = 0
	side_done = false
	side_done_map = {}
	side_progress = {}
	branch_talent_id = ""
	branch_stage = 0
	deployed = []
	pre_battle = {}
	town_entered = false
	town_msg = ""
	candidates = Flow.draw_candidates(rng)
	_play_dialogue(["13_register"], _show_recruit)

func _show_recruit() -> void:
	screen = "recruit"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label("開頭招募", Vector2(180, 44), 34)
	var recruit_hint := "已選滿，可確認；再點已選者可取消" if chosen.size() >= 2 else "還差 %d 位；再點已選者可取消，換一批會清除已選" % (2 - chosen.size())
	_screen_label("選 2 位加入（已選 %d／2）　%s" % [chosen.size(), recruit_hint], Vector2(180, 92), 19)
	_screen_label("原團隊：洛恩（劍士）・巴爾特（重裝）・米菈（弓手）・希雅（治療師）。換一批不限次數；沒選上的人，之後進城鎮還能招募。", Vector2(180, 122), 16, 1000)
	var colors := [Color(0.30, 0.45, 0.85), Color(0.80, 0.45, 0.30), Color(0.35, 0.70, 0.45)]
	for i in range(candidates.size()):
		var c: Dictionary = candidates[i]
		var x := 110 + i * 370
		var is_chosen: bool = c["name"] in chosen
		var card := Button.new()
		card.position = Vector2(x, 170)
		card.size = Vector2(330, 340)
		var sb := StyleBoxFlat.new()
		sb.bg_color = colors[i].darkened(0.30) if is_chosen else colors[i].darkened(0.62)
		sb.set_corner_radius_all(12)
		sb.set_border_width_all(3 if is_chosen else 1)
		sb.border_color = Color(1, 0.88, 0.42, 0.95) if is_chosen else Color(0.55, 0.60, 0.72, 0.40)
		card.add_theme_stylebox_override("normal", sb)
		card.add_theme_stylebox_override("hover", sb)
		card.add_theme_stylebox_override("pressed", sb)
		card.pressed.connect(_toggle_candidate.bind(c["name"]))
		add_child(card)
		screen_nodes.append(card)
		_portrait_head(c["name"], Vector2(x + 75, 186), Vector2(180, 140), is_chosen)
		var name_l := _screen_label("%s%s" % ["✓ " if is_chosen else "", c["name"]], Vector2(x + 15, 330), 24, 300)
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var job_l := _screen_label("%s・%s" % [c["branch"], c["job"]], Vector2(x + 15, 362), 18, 300)
		job_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		job_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var role_l := _screen_label(String(Data.JOB_ROLE.get(c["job"], "")), Vector2(x + 15, 388), 15, 300)
		role_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		role_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var jd: Dictionary = Data.JOBS[c["job"]]
		var range_txt := "%d" % int(jd["rmin"]) if int(jd["rmin"]) == int(jd["rmax"]) else "%d-%d" % [int(jd["rmin"]), int(jd["rmax"])]
		var stat_l := _screen_label("HP%d　攻%d　防%d　移%d　射程%s" % [int(jd["hp"]), int(jd["atk"]), int(jd["def"]), int(jd["move"]), range_txt], Vector2(x + 15, 412), 16, 300)
		stat_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stat_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var acc := Data.item_by_id(Data.recruit_accessory(c["branch"]))
		var acc_l := _screen_label("自帶%s（%s）" % [acc["name"], Data.item_fx_text(acc)], Vector2(x + 15, 436), 15, 300)
		acc_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		acc_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var bg_l := _screen_label(c["bg"], Vector2(x + 25, 462), 15, 280)
		bg_l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		bg_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bg_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen_button("換一批", Vector2(180, 548), _refresh_recruit)
	_screen_button("確認", Vector2(740, 548), _confirm_recruit, not Flow.recruit_ready(chosen, candidates))
	queue_redraw()

## 換一批：整批換新三位，已選一併作廢清零，重新三選二（兩位限定同一批）。
func _refresh_recruit() -> void:
	candidates = Flow.draw_candidates(rng)
	chosen = []
	_show_recruit()

func _toggle_candidate(nm: String) -> void:
	chosen = Flow.toggle_recruit_choice(chosen, candidates, nm)
	_show_recruit()

func _confirm_recruit() -> void:
	if not Flow.recruit_ready(chosen, candidates):
		return
	for c in Flow.RECRUIT_POOL:
		if c["name"] in chosen:
			party.append(Data.make_member(c, true))
	deployed = []
	for m in party:
		deployed.append(m["name"])
	_show_guild_supply()

## 公會補給（方案A第三批）：開局招募完成後，8件弱特殊品／工具選4件，選滿才可確認。
## 確認後進 inventory 並自動裝給空格最多的隊員（教學戰前無整裝入口），之後整裝可調整；接著補登取名。
func _show_guild_supply() -> void:
	screen = "supply"
	_clear_screen()
	_set_battle_ui_visible(false)
	supply_choices = Data.GUILD_SUPPLY_ITEMS.duplicate()
	supply_selected = []
	_render_supply()

func _render_supply() -> void:
	_render_item_choices("公會補給", "選 %d 件，確認後自動裝給隊員，其餘空格以基礎飾品補滿（之後可在整裝調整）。沒選的之後戰鬥掉落還拿得到；工具使用時佔一次行動、不耗 MP。" % Data.GUILD_SUPPLY_PICKS,
		supply_choices, supply_selected, Data.GUILD_SUPPLY_PICKS, "supply", "確認領取", _confirm_supply, false)

func _toggle_supply(id: String) -> void:
	if id in supply_selected:
		supply_selected.erase(id)
	elif supply_selected.size() < Data.GUILD_SUPPLY_PICKS:
		supply_selected.append(id)
	_render_supply()

func _confirm_supply() -> void:
	if supply_selected.size() != Data.GUILD_SUPPLY_PICKS:
		return
	var assigned := Data.grant_guild_supply(party, inventory, supply_selected)
	Data.fill_basic_accessories(party, inventory, party)  # 其餘空格基礎飾品補滿，開局即滿格
	var parts: Array = []
	for iid in supply_selected:
		if iid not in seen_items:
			seen_items.append(iid)
		parts.append("%s→%s" % [Data.item_by_id(iid)["name"], assigned.get(iid, "未裝備")])
	town_msg = "公會補給：%s。" % "、".join(parts)
	supply_choices = []
	supply_selected = []
	_show_supply_result(parts)

## 補給分配結果：教學戰前先讓玩家看見誰拿到什麼（town_msg 要進城鎮才看得到，會被戰後訊息蓋掉）
func _show_supply_result(parts: Array) -> void:
	screen = "supply_result"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label("公會補給・分配結果", Vector2(180, 90), 30, 920)
	_screen_label("已自動裝給隊員，其餘空格以基礎飾品補滿。自動分配不挑人，下一頁先整裝調整，順便學怎麼換裝備。", Vector2(180, 140), 18, 920)
	var lines: Array = []
	for p in parts:
		lines.append("・%s" % p)
	_screen_label("\n".join(lines), Vector2(220, 200), 22, 840)
	# 2026-12-30 使用者拍板：教學戰前加裝備道具教學環節，補給分錯人當場改得了
	_screen_button("整裝教學：調整裝備", Vector2(460, 520), func() -> void:
		loadout_context = "tutorial"
		loadout_tab = "items"
		loadout_idx = 0
		loadout_picked = {}
		loadout_msg = ""
		_show_loadout())
	queue_redraw()

func _after_registration() -> void:
	if Data.should_skip_tutorial(ng_cycle, skip_tutorial_ng):
		_skip_tutorial()
	else:
		_show_battle_intro()

## 新周回跳過教學戰：不吃虧結算——上場6人經驗照教學戰勝利發放，
## 掉落照常8選4（領完由 _after_drops 進賽程公告，與打完教學戰相同）。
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
	pending_post_dialogue = []
	_mark_story_seen("14_after")
	_mark_story_seen("14_schedule")
	_show_drops()

func _party_lines() -> String:
	var names: Array = []
	for m in party:
		var st := Data.member_stats(m)
		var hp_txt := "HP %d/%d" % [int(st["hp"]) if int(m["cur_hp"]) < 0 else int(m["cur_hp"]), int(st["hp"])]
		names.append("%s%s（%s・%s）Lv%d（距下一級%d） %s" % ["●" if m["name"] in deployed else "　", m["name"], m["branch"], m["job"], m["level"], Data.exp_to_next(m), hp_txt])
	return "\n".join(names)

## 教學戰出戰前：此畫面不能換人換裝，只給對手與場地，版面置中簡潔
func _show_battle_intro() -> void:
	screen = "battle_intro"
	_clear_screen()
	_set_battle_ui_visible(false)
	_ui_panel(Vector2(340, 170), Vector2(600, 380))
	var title := _screen_label("教學戰", Vector2(340, 220), 44, 600)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var info := _screen_label("場地：擂台\n對手：新手教官隊（隊長雷蒙）\n勝利：擊倒全部教官隊；戰敗可重打\n每人每回合：移動＋一次行動，走錯可右鍵還原移動", Vector2(340, 300), 22, 600)
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_screen_button("開始戰鬥", Vector2(460, 462), func() -> void: _start_battle("tutorial"))
	queue_redraw()

## 分支招募戰入口：戰前全隊＋客座恢復（重打不卡血）；進度旗標已在 side_progress
func _start_branch_battle(talent_id: String, stage: int) -> void:
	branch_talent_id = talent_id
	branch_stage = stage
	_recover_party()
	var prog: Dictionary = side_progress.get(talent_id, {})
	if prog.has("guest"):
		prog["guest"]["cur_hp"] = -1
	_start_battle("branch")

func _start_battle(kind: String) -> void:
	battle_kind = kind
	if kind == "tutorial":
		map_rows = MAP_TUTORIAL
	elif kind == "branch":
		match String(Flow.branch_battle_def(branch_talent_id, branch_stage).get("map", "plains")):
			"forest":
				map_rows = MAP_FOREST
			"lake":
				map_rows = MAP_LAKE
			"cave":
				map_rows = MAP_CAVE
			"mountain":
				map_rows = MAP_MOUNTAIN
			_:
				map_rows = MAP_PLAINS
	elif kind == "outside_plains":
		map_rows = MAP_PLAINS
	elif kind == "main":
		map_rows = VENUE_MAPS[schedule[round_idx]["venue"]]
	else:
		map_rows = MAP_CAVE
	screen = "battle"
	burning = {}
	walls = {}
	muddy = {}
	frozen = {}
	traps = {}
	holy_zones = {}
	decay_zones = {}
	fog_zones = {}
	scorched = {}
	battle_resolved = false
	_clear_screen()
	_make_units()
	turn = 1
	state = "select"
	selected = {}
	reachable = {}
	targets = []
	_set_battle_ui_visible(true)
	_refresh_info({})
	_rebuild_menu()
	var title := "教學戰" if kind == "tutorial" else ("外出・平原" if kind == "outside_plains" else ("外出・洞窟" if kind == "outside_cave" else ("分支戰・%s" % String(Flow.branch_battle_def(branch_talent_id, branch_stage).get("title", "")) if kind == "branch" else "%s・%s（%s）" % [schedule[round_idx]["venue"], schedule[round_idx]["team"], schedule[round_idx]["style"]])))
	(ui_nodes[0] as Label).text = "最強冒險團決定賽 — " + title
	end_turn_armed = false
	restart_armed = false
	hover_tile = Vector2i(-999, -999)
	_update_hover_info(hover_tile)
	if kind == "branch":
		# 分支戰第一次遇到客座／友軍AI／保護條件，開場先講清勝負與誰能操作
		var bdef2 := Flow.branch_battle_def(branch_talent_id, branch_stage)
		var talent2 := Flow.talent_by_id(branch_talent_id)
		var branch_note := "分支戰 %d／2 場：擊倒全部敵人獲勝" % branch_stage
		if not bdef2.get("protect_npc", {}).is_empty():
			branch_note += "；保護%s（倒地敗北，可治療他）" % String(bdef2["protect_npc"]["name"])
		if bool(bdef2.get("guest_ai", false)):
			branch_note += "；%s友軍 AI（不可操作%s）" % [talent2["name"], "，只治療祝福" if String(bdef2.get("guest_ai_mode", "")) == "support" else "，我方後自動行動"]
		else:
			branch_note += "；%s客座，由你操作（不佔出戰 6 人）" % talent2["name"]
		_update_status(branch_note)
	else:
		_update_status("%s：點選我方單位（每人移動＋一次行動；右下「說明」看規則）" % title)
	queue_redraw()

func _restart_battle() -> void:
	if screen != "battle":
		return
	if battle_kind != "tutorial":
		_update_status("重新開始只用在教學戰")
		return
	if not restart_armed:
		restart_armed = true
		_update_status("再按一次「重新開始」才重打教學戰（目前進度不保留）")
		return
	restart_armed = false
	_start_battle("tutorial")

func _resolve_battle(won: bool) -> void:
	if battle_resolved:
		return
	battle_resolved = true
	var exp_gain := 0
	if won:
		exp_gain = Data.battle_exp(battle_kind, round_idx)
	var is_outside := battle_kind.begins_with("outside") or battle_kind == "branch" # 分支戰經驗比照外出（含追趕加成）
	if won:
		drop_kind = battle_kind
		drop_round = round_idx
	var catchup_names: Array = []
	var leveled: Array = []
	var injured_names: Array = []
	# 追趕門檻先快照結算前的出戰6人平均（2026-12-30拍板），逐人發經驗時不跟著變
	var avg_before := Data.deployed_avg_level(party, deployed)
	for u in units:
		if u["team"] != "ally":
			continue
		if bool(u.get("guest", false)):
			# 客座經驗比照出戰者結算，寫回進度資料，加入後保留
			var guest_member: Dictionary = side_progress.get(branch_talent_id, {}).get("guest", {})
			if not guest_member.is_empty():
				guest_member["cur_hp"] = maxi(1, int(u["hp"]))
				if exp_gain > 0:
					var guest_gain := int(round(float(exp_gain) * 1.5)) if Data.catchup_eligible(guest_member, avg_before) else exp_gain
					if guest_gain > exp_gain:
						catchup_names.append(guest_member["name"])
					if Data.gain_exp(guest_member, guest_gain):
						leveled.append(guest_member["name"])
			continue
		for m in party:
			if m["name"] == u["member_name"]:
				# 倒地戰後復活；外出傷害累積（至少留1），教學戰後進城鎮恢復
				m["cur_hp"] = maxi(1, int(u["hp"]))
				if battle_kind.begins_with("outside") and int(u["hp"]) < int(u["max_hp"]):
					injured_names.append("%s HP%d/%d" % [m["name"], int(m["cur_hp"]), int(u["max_hp"])])
				var member_gain := (int(round(float(exp_gain) * 1.5)) if Data.catchup_eligible(m, avg_before) else exp_gain) if is_outside else exp_gain
				if is_outside and member_gain > exp_gain:
					catchup_names.append(m["name"])
				if exp_gain > 0 and Data.gain_exp(m, member_gain):
					leveled.append(m["name"])
	if won:
		town_msg = "戰鬥勝利，出場者經驗 +%d。" % exp_gain
		if not catchup_names.is_empty():
			town_msg += "追趕加成×1.5：" + "、".join(catchup_names) + "。"
		if not leveled.is_empty():
			town_msg += "升級：" + "、".join(leveled) + "。"
		if not injured_names.is_empty():
			town_msg += "受傷保留（倒地者HP1）：%s；訓練恢復，或帶傷進主戰。" % "、".join(injured_names)
	elif battle_kind == "main":
		town_msg = "主戰鬥敗北，回到戰前狀態。"
	elif battle_kind == "branch":
		var protect_down2 := false
		for u in units:
			if bool(u.get("protect_npc", false)) and int(u["hp"]) <= 0:
				protect_down2 = true
		town_msg = "保護對象倒下了，分支戰敗北，可原地重打或回城鎮整裝後接續這一場（不扣行動）。" if protect_down2 else "分支戰敗北，可原地重打或回城鎮整裝後接續這一場（不扣行動）。"
	elif battle_kind != "tutorial":
		town_msg = "外出敗北，沒經驗沒掉落，行動已扣。"
		if not injured_names.is_empty():
			town_msg += "受傷保留（倒地者HP1）：%s；訓練恢復，或帶傷進主戰。" % "、".join(injured_names)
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
	var finished_kind := battle_kind
	var finished_round := round_idx
	var finished_captain := ""
	if finished_kind == "main" and finished_round >= 0 and finished_round < schedule.size():
		finished_captain = String(schedule[finished_round].get("captain", ""))
	_resolve_battle(won)
	for n in end_nodes:
		n.queue_free()
	end_nodes = []
	var b := Button.new()
	if not won:
		pending_post_dialogue = []
	if battle_kind == "branch" and not won:
		b.text = "重打這一場"
		var retry_talent := branch_talent_id
		var retry_stage := branch_stage
		b.pressed.connect(func() -> void: _start_branch_battle(retry_talent, retry_stage))
	elif battle_kind == "branch" and won:
		pending_post_dialogue = []
		b.text = "查看掉落"
		b.pressed.connect(_show_drops)
	elif battle_kind == "tutorial" and not won:
		b.text = "重打教學戰"
		b.pressed.connect(func() -> void: _start_battle("tutorial"))
	elif battle_kind == "main" and not won:
		b.text = "重新選人"
		b.pressed.connect(func() -> void:
			var seen_keep := story_seen.duplicate()
			var name_keep := party_name
			_apply_state(pre_battle)
			story_seen = seen_keep
			party_name = name_keep
			_show_deploy())
	elif won and finished_kind == "tutorial":
		# 順序：結算→先選掉落→戰後對話（14_after 接 14_schedule）→賽程公告
		pending_post_dialogue = ["14_after"]
		b.text = "查看掉落"
		b.pressed.connect(_show_drops)
	elif won and finished_kind == "main":
		pending_post_dialogue = DialogueData.post_battle_scenes(finished_round, finished_captain)
		b.text = "查看掉落"
		b.pressed.connect(_show_drops)
	elif won:
		pending_post_dialogue = []  # 外出無戰後對話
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
	if battle_kind == "branch" and not won:
		# 2026-12-30 定案：敗北可回城鎮整裝／訓練後接續同一場（進度旗標 stage 不變、
		# 不扣行動；已贏場次經驗掉落已結算領完，不會重打刷關）
		var b2 := Button.new()
		b2.text = "回城鎮（之後接續這一場）"
		b2.position = Vector2(460, 516)
		b2.size = Vector2(360, 56)
		b2.add_theme_font_size_override("font_size", 22)
		b2.pressed.connect(func() -> void:
			_recover_party()
			_save_slot(3)
			_show_town())
		add_child(b2)
		end_nodes.append(b2)
	if finished_kind == "branch":
		# 結算訊息原本只進 town_msg、分支戰流程中看不到；戰後畫面直接講清進度與下一步
		var end_note := Label.new()
		var talent_name := String(Flow.talent_by_id(branch_talent_id).get("name", ""))
		if won and branch_stage < 2:
			end_note.text = "%s\n領完掉落進第 2 場（由你操作%s）；進度已自動存檔，中途離開可從城鎮地點拜訪接續。" % [town_msg, talent_name]
		elif won:
			end_note.text = "%s\n領完掉落，%s正式加入隊伍。" % [town_msg, talent_name]
		else:
			end_note.text = "%s\n重打或回城鎮接續都全隊恢復、不扣行動，進度保留在第 %d 場；已贏場次的經驗掉落不會重領。" % [town_msg, branch_stage]
		end_note.position = Vector2(290, 580 if not won else 516)
		end_note.size = Vector2(700, 64)
		end_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		end_note.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		end_note.add_theme_font_size_override("font_size", 17)
		end_note.add_theme_color_override("font_color", Color.WHITE)
		end_note.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		end_note.add_theme_constant_override("shadow_offset_x", 2)
		end_note.add_theme_constant_override("shadow_offset_y", 2)
		add_child(end_note)
		end_nodes.append(end_note)

func _show_schedule(back: Callable = Callable()) -> void:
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
	if round_idx >= schedule.size():
		lines.append("")
		lines.append("賽程全部完成，奪冠！")
	_screen_label("賽程", Vector2(180, 60), 38)
	_screen_label("\n".join(lines), Vector2(180, 140), 22, 980)
	if back.is_valid():
		_screen_button("回設定", Vector2(400, 560), back, false, 480)
	else:
		_screen_button("前往城鎮" if not town_entered else "回城鎮", Vector2(400, 560), _show_town, false, 480)
	queue_redraw()

func _recover_party() -> void:
	for m in party:
		m["cur_hp"] = -1

func _party_names() -> Array:
	var names: Array = []
	for m in party:
		names.append(m["name"])
	return names

func _available_talents() -> Array:
	var out: Array = []
	for t in Flow.SPECIAL_TALENTS:
		# 分支戰進行中者隨時可回來接續（行動已扣、不再扣），不受輪次與剩餘行動限制
		if side_progress.has(String(t["id"])) and not bool(side_done_map.get(String(t["id"]), false)):
			out.append(t)
		elif round_idx < schedule.size() and Flow.talent_available(t, round_idx, side_done_map, _party_names()):
			out.append(t)
	return out

func _side_entry_disabled() -> bool:
	if actions_left > 0:
		return false
	for t in _available_talents():
		if side_progress.has(String(t["id"])):
			return false # 接續分支戰不扣行動，行動用完也能進
	return true

func _show_town() -> void:
	screen = "town"
	deploy_armed = false
	if not town_entered:
		town_entered = true
		_recover_party()
	_clear_screen()
	_set_battle_ui_visible(false)
	# 上方只留「城鎮」＋右上剩餘行動；下場資料與建議在小酒館，賽程／存讀檔／跳過教學在設定
	_ui_panel(Vector2(150, 16), Vector2(980, 72))
	_ui_panel(Vector2(150, 98), Vector2(480, 582))
	_ui_panel(Vector2(670, 98), Vector2(520, 582))
	_screen_label("城鎮", Vector2(180, 28), 38)
	# 第一次進城鎮先講清成本規則：只有標「行動 -1」的才扣，其餘免費；剩餘行動出發後不保留
	var legend := _screen_label("標「行動 -1」才扣行動，其餘不扣；出發後剩餘行動不保留", Vector2(360, 46), 15, 460)
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var act := _screen_label("剩餘行動：%d 次" % actions_left, Vector2(830, 38), 20, 270)
	act.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# 隊伍人多時縮小字級，特殊人才提示固定靠右欄底部，避免與隊伍名單重疊（14 人實測）
	var party_font := 18 if party.size() <= 8 else (16 if party.size() <= 11 else 14)
	_screen_label("隊伍 %d 人（●出戰）：\n%s" % [party.size(), _party_lines()], Vector2(695, 122), party_font, 485)
	var hints: Array = []
	for t in Flow.SPECIAL_TALENTS:
		if Flow.talent_available(t, round_idx, side_done_map, _party_names()):
			hints.append(t)
	var hint_y := 664 - hints.size() * 26
	for t in hints:
		_screen_label(t["hint"] + "（地點拜訪）", Vector2(700, hint_y), 15, 480)
		hint_y += 26
	if town_msg != "":
		_screen_label(town_msg, Vector2(695, 664 - hints.size() * 26 - 34), 16, 485)
	# 招募池全招完就直接標明，不要讓玩家點進去才發現沒人
	var recruit_left := 0
	for c in Flow.RECRUIT_POOL:
		if c["name"] not in _party_names():
			recruit_left += 1
	var recruit_label := "招募（已無可招募者）" if recruit_left == 0 else ("招募（本次停留已招募）" if recruit_done else "招募（本次停留一次）")
	var menu: Array = [
		["轉職", _show_class_change, false],
		["隊伍整裝", func() -> void:
			loadout_context = "town"
			_show_loadout(), false],
		[recruit_label, _show_town_recruit, recruit_done or recruit_left == 0],
		["神殿", _show_temple, false],
		["訓練（行動 -1）", _show_training, actions_left <= 0],
		["外出戰鬥（行動 -1）", _show_outside_select, actions_left <= 0],
	]
	if _available_talents().size() > 0:
		# 接續分支戰不扣行動，標籤要講清，不要行動用完還寫行動 -1 讓人以為不能進
		var any_resume := false
		var all_resume := true
		for t in _available_talents():
			if side_progress.has(String(t["id"])):
				any_resume = true
			else:
				all_resume = false
		var side_label := "地點拜訪（接續分支戰・不扣行動）" if all_resume else ("地點拜訪（有接續・不扣行動）" if any_resume else "地點拜訪（行動 -1）")
		menu.append([side_label, _show_side_places, _side_entry_disabled()])
	menu.append(["小酒館", _show_tavern, false])
	menu.append(["城鎮裡逛逛", _show_town_places, false])
	menu.append(["成就清單", _show_achievements, false])
	if round_idx >= schedule.size() and not schedule.is_empty():
		menu.append(["新周回（保留成就道具）", func() -> void: _start_new_game(ng_cycle + 1), false])
	else:
		menu.append(["出發", _show_deploy, false])
	menu.append(["設定", _show_settings, false])
	var menu_step := 56 if menu.size() <= 10 else 48
	for i in range(menu.size()):
		_screen_button(menu[i][0], Vector2(180, 110 + i * menu_step), menu[i][1], menu[i][2], 420)
	queue_redraw()

## 設定：跳過教學戰開關、存檔／讀檔、賽程收納於此（城鎮主畫面只留入口）
func _show_settings() -> void:
	screen = "settings"
	_clear_screen()
	_set_battle_ui_visible(false)
	_ui_panel(Vector2(340, 110), Vector2(600, 470))
	var title := _screen_label("設定", Vector2(340, 140), 38, 600)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_screen_button(_skip_tutorial_label(), Vector2(400, 220), func() -> void: _toggle_skip_tutorial(_show_settings), false, 480)
	_screen_label("第2周回起招募後跳過教學戰；經驗與掉落照常發放。", Vector2(400, 278), 15, 480)
	_screen_button("存檔／讀檔", Vector2(400, 320), func() -> void: _show_save_load(true, _show_settings), false, 480)
	_screen_button("賽程", Vector2(400, 388), func() -> void: _show_schedule(_show_settings), false, 480)
	_screen_button("回城鎮", Vector2(400, 456), _show_town, false, 480)
	queue_redraw()

## 小酒館：客人談論下場對手與場地（沿用既有建議資料，不扣行動）。
## 奧蘭多招募走地點拜訪；酒館內另給明確入口，不與談話混在一起。
func _show_tavern() -> void:
	screen = "tavern"
	_clear_screen()
	_set_battle_ui_visible(false)
	_ui_panel(Vector2(190, 70), Vector2(900, 570))
	_screen_label("小酒館", Vector2(230, 95), 36)
	_screen_label("不扣行動。客人會談下一場的場地、對手與準備建議。", Vector2(430, 113), 16, 560)
	var lines: Array = []
	if round_idx < schedule.size() and not schedule.is_empty():
		var next_m: Dictionary = schedule[round_idx]
		lines.append("客人甲：「下一場在%s，對手是%s，%s的打法，隊長%s。」" % [next_m["venue"], next_m["team"], next_m["style"], next_m["captain"]])
		lines.append("客人乙：「%s」" % String(Flow.VENUE_ADVICE[next_m["venue"]]).trim_prefix("前輩建議："))
		lines.append("客人丙：「%s」" % String(Flow.STYLE_ADVICE[next_m["style"]]).trim_prefix("建議準備："))
	else:
		lines.append("客人甲：「冠軍隊來了！今晚這杯我請。」")
		lines.append("客人乙：「千年慶典還沒結束，慢慢喝。」")
	_screen_label("\n\n".join(lines), Vector2(240, 155), 19, 800)
	# 傳聞（2026-12-30拍板）：特殊人才解鎖前小酒館先有線索，混幾條一般傳聞不那麼直白
	var rumors := _tavern_rumors()
	if not rumors.is_empty():
		_screen_label("—— 酒館裡的傳聞 ——\n" + "\n".join(rumors), Vector2(240, 300), 16, 800)
	var orlando_avail := false
	for t in _available_talents():
		if String(t["id"]) == "orlando":
			orlando_avail = true
	if orlando_avail:
		var orlando_label := "找老闆奧蘭多（接續分支戰・不扣行動）" if side_progress.has("orlando") else "找老闆奧蘭多（地點拜訪・行動 -1）"
		_screen_button(orlando_label, Vector2(240, 555), func() -> void: _show_side("orlando"), _side_entry_disabled(), 520)
	_screen_button("回城鎮", Vector2(790, 555), _show_town, false, 260)
	queue_redraw()

## 小酒館傳聞：真線索（特殊人才，解鎖前就聽得到、加入後消失）混一般傳聞（混淆去處）
func _tavern_rumors() -> Array:
	var out: Array = []
	var names := _party_names()
	if "奧蘭多" not in names and not bool(side_done_map.get("orlando", false)):
		out.append("客人丁：「這家店的湯，你們喝過沒？老闆年輕時好像很厲害，問他他只笑，說湯要趁熱喝。」")
	if "艾莉絲" not in names and not bool(side_done_map.get("alice", false)):
		out.append("客人戊：「旅店那位女僕，做事俐落得不像話。附近的人受傷，第一個想到的都是她。」")
	if "薇爾丹蒂" not in names and not bool(side_done_map.get("verdandi", false)):
		out.append("獵戶：「洞窟練習場深處住著人，蘑菇湯的味道飄得老遠。沒事別隨便靠近，人家喜歡安靜。」")
	out.append("客人己：「市場那位賣舊刀的老兵，說自己以前一刀劈開過城門——他賣的刀倒是真便宜。」")
	out.append("客人庚：「鐵匠鋪的學徒手藝不錯，就是話多，修一把劍能聊掉半個下午。」")
	return out

## 城鎮裡逛逛：一般去處對話（不扣行動、沒有獎勵），混在真線索旁邊讓城鎮像個城鎮
const TOWN_PLACES := [
	["市場", "市場・賣舊刀的攤子", [["賣刀老兵", "看看這把，陪我打過三場仗。……好啦，兩場。另一場是切西瓜。"], ["米菈", "切西瓜那場贏了嗎？"], ["賣刀老兵", "贏了。西瓜切得可漂亮了。"]]],
	["鐵匠鋪", "鐵匠鋪・爐火邊", [["鐵匠學徒", "修劍啊？放著吧。對了，你們聽說沒，隔壁隊伍的隊長昨天把盾牌坐扁了——"], ["巴爾特", "……盾牌，坐不扁。"], ["鐵匠學徒", "是嗎？那他坐的應該是鍋蓋。"]]],
	["公會佈告欄", "公會佈告欄前", [["希雅", "委託又多了。找貓的、修屋頂的、陪老爺爺下棋的……"], ["洛恩", "比賽期間先不接。記下來，賽後再說。"], ["米菈", "下棋那張我撕……啊，沒事，我就看看。"]]],
	["神殿前廣場", "神殿前廣場", [["掃地修士", "廣場的鴿子最近變多了，慶典的關係吧。"], ["希雅", "牠們不怕人了。"], ["掃地修士", "餵的人多，自然就不怕了。人也一樣。"]]],
	["旅店大廳", "旅店大廳", [["旅店老闆", "住得還習慣嗎？被子不夠就說，別跟我客氣。"], ["米菈", "老闆，你們這裡幫忙的人都這麼能幹嗎？"], ["旅店老闆", "能幹是能幹，就是太不愛休息，我唸都唸不聽。"]]],
	["洞窟練習場入口", "洞窟練習場入口", [["守衛", "進去練習可以，往深處走就自己小心，裡面岔路多。"], ["米菈", "深處真的有人住啊？"], ["守衛", "有時候聞得到湯味。聞到就別吵人家，繞過去就好。"]]],
]

func _show_town_places() -> void:
	screen = "town_places"
	_clear_screen()
	_set_battle_ui_visible(false)
	_ui_panel(Vector2(150, 60), Vector2(980, 560))
	_screen_label("城鎮裡逛逛", Vector2(190, 90), 34)
	_screen_label("不扣行動。聽聽城鎮裡的人在聊什麼。", Vector2(470, 108), 16, 560)
	for i in range(TOWN_PLACES.size()):
		_screen_button(("●" if i == town_place_idx else "") + String(TOWN_PLACES[i][0]), Vector2(190, 160 + i * 64), func() -> void:
			town_place_idx = i
			_show_town_places(), false, 280)
	var place: Array = TOWN_PLACES[clampi(town_place_idx, 0, TOWN_PLACES.size() - 1)]
	_screen_label(String(place[1]), Vector2(520, 160), 24, 560)
	var lines: Array = []
	for ln in place[2]:
		lines.append("%s：「%s」" % [ln[0], ln[1]])
	var body := _screen_label("\n\n".join(lines), Vector2(520, 215), 20, 560)
	body.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_screen_button("回城鎮", Vector2(790, 540), _show_town, false, 260)
	queue_redraw()

## 成就清單（2026-12-30拍板）：8件成就道具條件／進度／已取得一次看完，入口在城鎮選單
func _achievement_progress(aid: String) -> String:
	if aid in achievements_owned:
		return "已取得（跨周回保留，整裝道具表可裝）"
	var deployed_members := _deployed_members()
	match aid:
		"iron_wall_emblem", "eagle_eye_lens", "space_badge":
			var branch: String = {"iron_wall_emblem": "近戰", "eagle_eye_lens": "遠攻", "space_badge": "輔助"}[aid]
			var n := 0
			for m in deployed_members:
				if Data.JOBS[m["job"]]["branch"] == branch:
					n += 1
			return "目前出戰%s %d／6 人，差 %d 人（決賽這樣出戰通關達成）" % [branch, n, 6 - n]
		"dual_swordsman_proof", "strongest_firepower":
			var job := "劍士" if aid == "dual_swordsman_proof" else "元素法師"
			var n2 := 0
			for m in deployed_members:
				if m["job"] == job:
					n2 += 1
			return "目前出戰%s %d／6 人，差 %d 人（轉職湊齊，決賽通關達成）" % [job, n2, 6 - n2]
		"undefeated_banner":
			return "本輪已有人在主戰鬥倒地，資格已失去（下一輪再挑戰）" if bool(run_tracking.get("ally_downed_main", false)) else "進行中：本輪主戰鬥至今無人倒地（外出倒地不算）"
		"wanbao":
			return "本輪已收集 %d／%d 種，還差 %d 種" % [Data.collected_kinds(inventory), Data.collection_target(), maxi(0, Data.collection_target() - Data.collected_kinds(inventory))]
		"hunter_compass":
			if bool(run_tracking.get("all_outside_failed", false)):
				return "本輪已失去資格（有行動用在訓練／地點拜訪，或行動沒用完就出發）"
			return "進行中：本輪行動外出 %d／%d 次，全部外出才算" % [int(run_tracking.get("outside_actions", 0)), int(run_tracking.get("total_actions", 0))]
	return ""

func _show_achievements() -> void:
	screen = "achievements"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label("成就清單（%d／8 已取得）" % achievements_owned.size(), Vector2(70, 24), 30, 700)
	_screen_label("成就道具跨周回保留，每人最多裝1件、佔道具格。極致編成看目前出戰名單。", Vector2(70, 64), 16, 900)
	for i in range(Data.ACHIEVEMENT_ITEMS.size()):
		var aid: String = Data.ACHIEVEMENT_ITEMS[i]
		var def := Data.achievement_def(aid)
		var owned: bool = aid in achievements_owned
		var y := 100 + i * 68
		var panel := Panel.new()
		panel.position = Vector2(70, y)
		panel.size = Vector2(1140, 62)
		panel.add_theme_stylebox_override("panel", _style_box(Color(0.16, 0.24, 0.18, 0.95) if owned else Color(0.10, 0.10, 0.16, 0.95), Color(0.45, 0.65, 0.50, 0.8) if owned else Color(0.45, 0.48, 0.55, 0.6), 1))
		add_child(panel)
		screen_nodes.append(panel)
		var icon := _item_icon_texture(aid)
		if icon != null:
			var tr := TextureRect.new()
			tr.texture = icon
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.position = Vector2(82, y + 7)
			tr.size = Vector2(48, 48)
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(tr)
			screen_nodes.append(tr)
		_screen_label("%s「%s」→ %s" % ["●已取得" if owned else "○未取得", def["achievement"], def["name"]], Vector2(145, y + 6), 19, 420)
		_screen_label("條件：%s" % def["condition"], Vector2(145, y + 34), 15, 620)
		_screen_label("效果：%s" % def["desc"], Vector2(780, y + 6), 15, 410).autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		_screen_label(_achievement_progress(aid), Vector2(780, y + 34), 15, 410).autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_screen_button("回城鎮", Vector2(1020, 652), _show_town, false, 190)
	queue_redraw()


func _small_button(text: String, pos: Vector2, cb: Callable, disabled: bool = false, w: float = 220.0, h: float = 26.0, font_px: int = 14) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = Vector2(w, h)
	b.disabled = disabled
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", font_px)
	_plain_button(b, text.begins_with("●"))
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
func _icon_box(text: String, pos: Vector2, size: Vector2, bg: Color, border: Color, font_px: int, src: Dictionary, tip: String, badge: String = "", check: bool = false, register: bool = true, icon: Texture2D = null, dim: bool = false, icon_tint: Color = Color.WHITE) -> Panel:
	var p := Panel.new()
	p.position = pos
	p.size = size
	var big_card := size.x >= 200 and size.y >= 100  # 掉落大卡邊略粗，小格一律細邊
	var border_col := border
	border_col.a *= 0.85 if big_card else (0.95 if check else 0.50)  # 框多時邊框淡化，已裝備勾選仍清楚
	p.add_theme_stylebox_override("panel", _style_box(bg, border_col, (2 if check else 1) if big_card else 1))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p.set_meta("src", src)
	p.set_meta("tip", tip)
	var text_x := 4.0
	if icon != null:
		var icon_h: float = minf(size.y - 6.0, 72.0)
		var pic := TextureRect.new()
		pic.texture = icon
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.position = Vector2(3, 3)
		pic.size = Vector2(icon_h, icon_h)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.modulate = Color(0.42, 0.42, 0.45) if dim else icon_tint
		p.add_child(pic)
		text_x = icon_h + 7.0
	var l := Label.new()
	l.text = text
	l.position = Vector2(text_x, 2)
	l.size = size - Vector2(text_x + 4, 4)
	var small_cell := size.y <= 60 and "\n" not in text
	l.autowrap_mode = TextServer.AUTOWRAP_OFF if small_cell else TextServer.AUTOWRAP_WORD_SMART
	l.clip_text = small_cell
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if icon != null else HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", _cell_font_size(text, font_px) if small_cell else font_px)
	l.add_theme_color_override("font_color", Color(0.52, 0.52, 0.55) if dim else Color.WHITE)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	if badge != "":
		var b := Label.new()
		b.text = badge
		b.position = Vector2(size.x - 34, size.y - 20)
		b.size = Vector2(30, 18)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.add_theme_font_size_override("font_size", 14)
		b.add_theme_color_override("font_color", Color(0.55, 0.52, 0.42) if dim else Color(1, 0.9, 0.4))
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
	tooltip_panel.add_theme_stylebox_override("panel", _style_box(Color(0.08, 0.08, 0.12, 0.95), Color(0.55, 0.48, 0.30, 0.80), 1))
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
	if screen not in ["loadout", "drops", "supply"] or drag_src.is_empty():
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
		if screen in ["drops", "supply"]:
			if Rect2(src["rect"]).has_point(get_global_mouse_position()):
				if screen == "supply":
					_toggle_supply(src["id"])
				else:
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
	# 技能／被動：點選直接切換裝卸；格滿／被動上限時比照道具直接換（2026-12-30拍板）：
	# 先點新技能選取，再點要換下的已裝技能（表格或上方格子）直接替換
	if src["type"] in ["skill", "passive"]:
		if src["id"] in m["skills"]:
			if not loadout_picked.is_empty() and loadout_picked["type"] in ["skill", "passive"]:
				_try_equip(loadout_picked, {"slot_kind": "skill", "slot_idx": m["skills"].find(src["id"])})
			else:
				m["skills"].erase(src["id"])
				loadout_msg = "已卸下。"
				loadout_picked = {}
				_show_loadout()
		else:
			var r := _equip_reason(m, src)
			if r == "技能格已滿" or r.begins_with("被動已達上限"):
				if not loadout_picked.is_empty() and loadout_picked["type"] == src["type"] and loadout_picked["id"] == src["id"]:
					loadout_picked = {}
					loadout_msg = ""
				else:
					loadout_picked = {"type": src["type"], "id": src["id"]}
					loadout_msg = "已選取「%s」，點要換下的已裝技能直接替換。" % src["label"]
				_show_loadout()
			elif r != "":
				loadout_msg = "不能裝備：" + r
				loadout_picked = {}
				_show_loadout()
			else:
				m["skills"].append(src["id"])
				loadout_msg = "已裝備。"
				loadout_picked = {}
				_show_loadout()
		return
	# 道具圖示：已裝備提示卸下方式；不可裝提示原因；其餘點選待放入
	var reason := _equip_reason(m, src)
	if reason == "已裝備":
		loadout_msg = "已裝備。點格子卸下。"
		_show_loadout()
	elif reason != "" and not (reason == "道具格已滿" or reason.begins_with("已裝武器") or reason.begins_with("已裝防具") or reason.begins_with("已裝2件")):
		loadout_msg = "不能裝備：" + reason
		_show_loadout()
	elif not loadout_picked.is_empty() and loadout_picked["type"] == src["type"] and loadout_picked["id"] == src["id"]:
		loadout_picked = {}
		loadout_msg = ""
		_show_loadout()
	else:
		loadout_picked = {"type": src["type"], "id": src["id"]}
		loadout_msg = "已選取「%s」，點道具格放入（點已裝的格子換下它）。" % src["label"] if reason != "" else "已選取「%s」，點道具格放入。" % src["label"]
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
	# 技能格無序集合，顯示時自動被動在前、主動在後（位置不影響可裝性）
	m["skills"] = m["skills"].filter(func(sid: String) -> bool: return Data.is_passive(sid)) + m["skills"].filter(func(sid: String) -> bool: return not Data.is_passive(sid))
	var job: Dictionary = Data.JOBS[m["job"]]
	var in_tutorial := loadout_context == "tutorial"
	_screen_label("教學・隊伍整裝" if in_tutorial else "隊伍整裝", Vector2(40, 10), 24)
	if in_tutorial:
		_screen_button("完成整裝，回櫃台登記", Vector2(900, 6), func() -> void:
			loadout_context = "town"
			_play_dialogue(["13_name_before", "__party_name__", "13_name_after"], _after_registration), false, 340)
	else:
		_screen_button("回城鎮", Vector2(1060, 6), _show_town, false, 180)
	for i in range(party.size()):
		_small_button(("●" if i == loadout_idx else "") + party[i]["name"], Vector2(40 + i * 96, 44), func() -> void:
			loadout_idx = i
			loadout_picked = {}
			loadout_msg = ""
			_show_loadout(), false, 90)
	var st := Data.member_stats(m)
	_screen_label("%s（%s・%s%s）Lv%d　HP%d 攻%d 防%d 移%d 射程%d-%d MP%d 暴擊%d%%　技能 %d/%d（剩%d）・被動 %d/%d・道具 %d/%d（剩%d）" % [m["name"], m["branch"], m["job"], "・特殊職業12格" if Data.is_special_job(m["job"]) else "", m["level"], st["hp"], st["atk"], st["def"], st["move"], st["rmin"], st["rmax"], st["mp"], st["crit"], m["skills"].size(), job["skill_slots"], int(job["skill_slots"]) - m["skills"].size(), Data.passive_count(m), Data.passive_cap(m["job"]), m["items"].size(), Data.item_slots(m), Data.item_slots(m) - m["items"].size()], Vector2(40, 76), 15, 1200)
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
		var slot_border := Color(0.48, 0.54, 0.68)
		if idx < arr.size():
			var is_p: bool = kind == "skill" and Data.is_passive(arr[idx])
			var is_free: bool = kind == "skill" and not is_p and Rules.is_self_buff(String(Data.skill_by_id(arr[idx]).get("implemented", "")))
			var nm: String = (Data.passive_by_id(arr[idx])["name"] if is_p else Data.skill_by_id(arr[idx])["name"]) if kind == "skill" else Data.item_by_id(arr[idx])["name"]
			var tip: String = (_passive_tip(Data.passive_by_id(arr[idx])) if is_p else _skill_tip(Data.skill_by_id(arr[idx]))) if kind == "skill" else _item_tip(Data.item_by_id(arr[idx]))
			_icon_box(nm,  # 被動靠紫底＋圖示區分，不加【被】前綴避免名稱被擠掉
				 pos, Vector2(slot_w, 54), Color(0.32, 0.20, 0.48) if is_p else (FREE_ACTION_BG_EQUIPPED if is_free else bg.lightened(0.25)), Color(0.58, 0.45, 0.78) if is_p else (FREE_ACTION_BORDER if is_free else slot_border), 15,
				{"type": "slot", "slot_kind": kind, "slot_idx": idx, "label": nm}, tip + "\n點此卸下。", "", false, true,
				(_passive_icon_texture(arr[idx]) if is_p else _skill_icon_texture(String(Data.skill_by_id(arr[idx]).get("implemented", "")))) if kind == "skill" else _item_icon_texture(arr[idx]), false, FREE_ACTION_ICON_TINT if is_free else Color.WHITE)
		else:
			_icon_box("技能格" if kind == "skill" else "道具格", pos, Vector2(slot_w, 54), bg.darkened(0.35), Color(0.45, 0.47, 0.52), 13,
				{"type": "slot", "slot_kind": kind, "slot_idx": idx, "label": ""}, "點下方技能／被動直接裝卸。" if kind == "skill" else "點下方道具再點此格放入；點已裝格子卸下。")
	# 分頁
	_screen_button(("●" if loadout_tab == "skills" else "") + "技能表", Vector2(40, 166), func() -> void:
		loadout_tab = "skills"
		_show_loadout(), false, 200)
	_screen_button(("●" if loadout_tab == "items" else "") + "道具表", Vector2(260, 166), func() -> void:
		loadout_tab = "items"
		_show_loadout(), false, 200)
	var guide := "點技能／被動直接裝卸；1階全職業、2階限同系、3階起限本職業。\n被動佔技能格，上限為技能格一半進位；灰格停留看原因。技能格滿：點新技能，再點要換下的已裝技能。" if loadout_tab == "skills" else "點道具再點上方格子放入；格滿可點道具再點要換下的格子。\n武器／防具各1件；右下數字＝持有量，∞不限量，？？？尚未取得。"
	if in_tutorial:
		guide = "補給自動分配，分錯人就在這裡換：點隊員→點道具→點上方格子。\n點已裝格子可卸下；不想調整直接按右上完成。" if loadout_tab == "items" else "技能點一下就裝上、再點一次卸下；格滿時點新技能，再點要換下的已裝技能。\n教學戰用現在的技能就夠了，不想調整可直接按右上完成。"
	_screen_label(loadout_msg if loadout_msg != "" else guide, Vector2(490, 168), 14, 480)
	if loadout_tab == "skills":
		_render_skill_table(m)
		var swatch := Panel.new()  # 圖例：青藍＝不佔行動
		swatch.position = Vector2(40, 678)
		swatch.size = Vector2(20, 20)
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		swatch.add_theme_stylebox_override("panel", _style_box(FREE_ACTION_BG, FREE_ACTION_BORDER, 1))
		add_child(swatch)
		screen_nodes.append(swatch)
		_screen_label("青藍＝不佔行動（仍耗 MP、每回合限1招）　紫＝被動　綠✓＝已裝備", Vector2(66, 677), 15, 700)
	else:
		_render_item_table(m)
		_screen_button("一鍵裝備（數值最高）", Vector2(980, 166), func() -> void:
			var before: Array = m["items"].duplicate()
			var r := Data.auto_equip_numeric(m, inventory, party)
			var added: Array = []
			var removed: Array = []
			for iid in r["items"]:
				if iid not in before:
					added.append(Data.item_by_id(iid)["name"])
			for iid in before:
				if iid not in r["items"]:
					removed.append(Data.item_by_id(iid)["name"])
			loadout_msg = "%s 已是數值最高組合。" % m["name"] if not r["changed"] else "只作用%s。換上：%s\n卸下回道具庫：%s\n工具與特殊效果不自動裝，要用再手動換。" % [m["name"], "、".join(added) if not added.is_empty() else "無", "、".join(removed) if not removed.is_empty() else "無"]
			loadout_picked = {}
			_show_loadout(), false, 260)
	queue_redraw()

func _equipped_by(kind: String, id: String) -> String:
	var names: Array = []
	for m in party:
		if id in (m["skills"] if kind == "skill" else m["items"]):
			names.append(m["name"])
	return "、".join(names) if not names.is_empty() else "未裝備"

func _skill_tip(s: Dictionary) -> String:
	var limit := "1階（全職業可裝）" if int(s["tier"]) == 1 else ("2階（限%s職業）" % String(Data.JOBS[s["job"]]["branch"]) if int(s["tier"]) == 2 else "專精（限%s）" % s["job"])
	var free_note := "\n青藍：不佔行動（仍耗 MP、每回合限1招）" if Rules.is_self_buff(String(s.get("implemented", ""))) else ""
	return "%s（%s %d階）\nMP %d%s\n%s\n限制：%s；%d級解鎖\n已裝備：%s" % [s["name"], s["job"], s["tier"], s["mp"], free_note, Data.skill_description(s), limit, Data.tier_unlock_level(int(s["tier"])), _equipped_by("skill", s["id"])]

func _passive_tip(pv: Dictionary) -> String:
	var limit := "全職業可裝" if String(pv.get("branch", "")) == "通用" else "限%s職業" % String(pv.get("branch", ""))
	return "%s（被動・%s型）\n%s\n限制：%s，佔技能格；%d級解鎖\n已裝備：%s" % [pv["name"], pv["cat"], pv["desc"], limit, int(pv["unlock"]), _equipped_by("skill", pv["id"])]

func _item_tip(it: Dictionary) -> String:
	if it["kind"] == "achievement":
		return "%s（成就道具・%s）\n%s\n%s\n達成條件：%s\n限制：全職業，每人最多1件，佔道具格，跨周回保留；%s\n裝在：%s" % [it["name"], it["achievement"], it.get("flavor", ""), Data.item_description(it), it["condition"], "已取得" if it["id"] in achievements_owned else "尚未取得", _equipped_by("item", it["id"])]
	var owned := "基礎飾品（不限量）" if it.get("basic_accessory", false) else ("基礎裝備（不限量）" if it["basic"] else "持有 %d 件" % int(inventory.get(it["id"], 0)))
	var fx := Data.item_fx_text(it)
	return "%s\n%s\n%s%s\n限制：%s；%s\n裝在：%s" % [it["name"], it.get("flavor", ""), Data.item_description(it), ("\n實際影響：" + fx) if fx != "" and fx not in Data.item_description(it) else "", "不限職業" if it["limit"] == "全" else "限%s職業" % it["limit"], owned, _equipped_by("item", it["id"])]

func _render_skill_table(m: Dictionary) -> void:
	var jobs := Data.JOB_SKILLS.keys()
	for t in range(7):
		_screen_label("%d階" % (t + 1) if t < 2 else "%d階 Lv%d解鎖" % [t + 1, Data.tier_unlock_level(t + 1)], Vector2(190 + t * 152, 218), 13, 110)
	for r in range(jobs.size()):
		var jb: String = jobs[r]
		_screen_label(jb, Vector2(40, 244 + r * 38), 15, 95)
		for t in range(7):
			var s := Data.skill_by_id(Data.skill_id(jb, t + 1))
			var equipped: bool = s["id"] in m["skills"]
			var reason := "" if equipped else Data.can_equip_skill(m, s)
			var picked: bool = not loadout_picked.is_empty() and loadout_picked["type"] == "skill" and loadout_picked["id"] == s["id"]
			var is_free: bool = Rules.is_self_buff(String(s.get("implemented", "")))
			var bg := (FREE_ACTION_BG_EQUIPPED if is_free else Color(0.20, 0.42, 0.30)) if equipped else (Color(0.45, 0.38, 0.16) if picked else ((FREE_ACTION_BG.darkened(0.45) if is_free else Color(0.13, 0.13, 0.16)) if reason != "" else (FREE_ACTION_BG if is_free else Color(0.18, 0.30, 0.52))))
			var border := FREE_ACTION_BORDER if is_free else (Color(0.45, 0.65, 0.50) if equipped else (Color(0.75, 0.80, 0.90) if picked else Color(0.40, 0.43, 0.50)))
			_icon_box(s["name"], Vector2(140 + t * 152, 238 + r * 38), Vector2(144, 34), bg, border, 14,
				{"type": "skill", "id": s["id"], "label": s["name"]}, _skill_tip(s) + (("\n不可裝：" + reason) if reason != "" else ""), "", equipped, true,
				_skill_icon_texture(String(s.get("implemented", ""))), reason != "" and reason != "技能格已滿" and not equipped, FREE_ACTION_ICON_TINT if is_free else Color.WHITE)
	# 被動四區塊（通用6＋三系專用各4；2列×9欄，左通用3欄、右近戰/遠攻/輔助各2欄，區塊內解鎖低在左上）
	_screen_label("被動\n%d/%d 剩%d" % [Data.passive_count(m), Data.passive_cap(m["job"]), Data.passive_cap(m["job"]) - Data.passive_count(m)], Vector2(28, 598), 14, 110)
	var col0 := 0
	for grp in Data.passive_table_groups():
		_screen_label(String(grp["branch"]), Vector2(140 + col0 * 118, 578), 12, 110)
		for i in range(grp["ids"].size()):
			var pv := Data.passive_by_id(String(grp["ids"][i]))
			var equipped2: bool = pv["id"] in m["skills"]
			var reason2 := "" if equipped2 else Data.can_equip_passive(m, pv)
			var picked2: bool = not loadout_picked.is_empty() and loadout_picked["type"] == "passive" and loadout_picked["id"] == pv["id"]
			var bg2 := Color(0.20, 0.42, 0.30) if equipped2 else (Color(0.45, 0.38, 0.16) if picked2 else (Color(0.13, 0.13, 0.16) if reason2 != "" else Color(0.32, 0.20, 0.48)))
			var border2 := Color(0.45, 0.65, 0.50) if equipped2 else (Color(0.75, 0.80, 0.90) if picked2 else Color(0.50, 0.42, 0.66))
			_icon_box(pv["name"], Vector2(140 + (col0 + i % int(grp["cols"])) * 118, 594 + (i / int(grp["cols"])) * 38), Vector2(112, 34), bg2, border2, 13,
				{"type": "passive", "id": pv["id"], "label": pv["name"]}, _passive_tip(pv) + (("\n不可裝：" + reason2) if reason2 != "" else ""), "", equipped2, true,
				_passive_icon_texture(pv["id"]), reason2 != "" and reason2 != "技能格已滿" and not reason2.begins_with("被動已達上限") and not equipped2)
		col0 += int(grp["cols"])

func _render_item_table(m: Dictionary) -> void:
	# 補滿方案：武器三系各11一列；防具合併一區22件兩列；特殊品33三列；工具11一列；成就道具8件不補滿。
	# 排序【使用者要求】：各分區池階低在上列左邊、高在下列右邊（Data.item_table_ids）；
	# 防具合併區同階內照限制分群（全→近戰→遠攻→輔助），不能穿的灰格＋hover限制說明。共10列，格高40填滿縱向
	var sections := [
		["武器・近戰", "weapon", "近戰"], ["武器・遠攻", "weapon", "遠攻"], ["武器・輔助", "weapon", "輔助"],
		["防具", "armor", ""],
		["特殊品", "special", ""], ["工具", "tool", ""], ["成就道具", "achievement", ""],
	]
	var y := 238.0
	for sec in sections:
		var ids: Array = []
		if sec[1] == "achievement":
			ids = Data.ACHIEVEMENT_ITEMS.duplicate()
		else:
			ids = Data.item_table_ids(sec[1], sec[2])
		_screen_label(sec[0], Vector2(28, y + 9), 14, 108)
		for i in range(ids.size()):
			var it := Data.item_by_id(ids[i])
			var owned := int(inventory.get(it["id"], 0))
			var seen: bool = it["kind"] == "achievement" or it["basic"] or it["id"] in seen_items or owned > 0
			var equipped: bool = it["id"] in m["items"]
			var reason := "" if equipped else _equip_reason(m, {"type": "item", "id": it["id"]})
			var picked: bool = not loadout_picked.is_empty() and loadout_picked["type"] == "item" and loadout_picked["id"] == it["id"]
			var pos := Vector2(140 + (i % 11) * 102, y + (i / 11) * 46)
			if not seen:
				_icon_box("？？？", pos, Vector2(96, 40), Color(0.05, 0.05, 0.07), Color(0.3, 0.3, 0.35), 15,
					{"type": "item", "id": it["id"], "label": "？？？"}, "尚未取得。", "0")
			else:
				# 持有數全被裝備完（無剩餘可裝）：灰格＋圖示文字變暗，hover 仍看說明與裝在誰身上
				var equipped_count := 0
				for mm in party:
					if it["id"] in mm["items"]:
						equipped_count += 1
				var exhausted: bool = not equipped and not it["basic"] and it["kind"] != "achievement" and owned > 0 and equipped_count >= owned
				var bg := Color(0.20, 0.42, 0.30) if equipped else (Color(0.45, 0.38, 0.16) if picked else (Color(0.14, 0.14, 0.16) if exhausted or reason != "" else (Color(0.45, 0.36, 0.10) if it["kind"] == "achievement" else Color(0.50, 0.32, 0.14))))
				var border := Color(0.45, 0.65, 0.50) if equipped else (Color(0.75, 0.80, 0.90) if picked else (Color(0.55, 0.46, 0.27) if it["kind"] == "achievement" else Color(0.40, 0.43, 0.50)))
				_icon_box(it["name"], pos, Vector2(96, 40), bg, border, 13,
					{"type": "item", "id": it["id"], "label": it["name"]}, _item_tip(it) + (("\n不可裝：" + reason) if reason != "" else ""),
					"∞" if it["basic"] else (str(1 if it["id"] in achievements_owned else 0) if it["kind"] == "achievement" else str(owned)), equipped, true,
					_item_icon_texture(it["id"]), exhausted or (reason != "" and not (reason == "道具格已滿" or reason.begins_with("已裝武器") or reason.begins_with("已裝防具") or reason.begins_with("已裝2件"))))
		y += ceil(float(ids.size()) / 11.0) * 46 + 2

# ===== 轉職（城鎮獨立，不扣行動；對話框占位，劇情之後再做） =====
# Friday 總檢第6段：點職業先預覽（轉後數值／成長率／會卸下什麼），確認才真的轉；
# 成長率與已累積成長原本全遊戲看不到，第一次轉職只能看格數猜。

func _fmt_growth(v: float) -> String:
	return str(int(v)) if v == floor(v) else str(v)

func _growth_text(g: Dictionary) -> String:
	return "HP+%s、MP+%s、攻+%s、防+%s" % [_fmt_growth(float(g["hp"])), _fmt_growth(float(g["mp"])), _fmt_growth(float(g["atk"])), _fmt_growth(float(g["def"]))]

func _range_text(st: Dictionary) -> String:
	return "%d" % int(st["rmin"]) if int(st["rmin"]) == int(st["rmax"]) else "%d-%d" % [int(st["rmin"]), int(st["rmax"])]

func _show_class_change() -> void:
	screen = "class_change"
	_clear_screen()
	_set_battle_ui_visible(false)
	class_idx = clampi(class_idx, 0, party.size() - 1)
	var m: Dictionary = party[class_idx]
	var st: Dictionary = Data.member_stats(m)
	var growth: Dictionary = Data.ensure_growth(m)
	_screen_label("轉職", Vector2(140, 40), 34)
	# 隊員按鈕每列9人換行（隊伍壯大後原本會排到畫面外、選不到後面的人）
	for i in range(party.size()):
		_small_button(("●" if i == class_idx else "") + party[i]["name"], Vector2(140 + (i % 9) * 110, 96 + (i / 9) * 32), func() -> void:
			class_idx = i
			pending_job = ""
			_show_class_change(), false, 104)
	var panel_y := 138 + (maxi(1, int(ceil(float(party.size()) / 9.0))) - 1) * 32
	# 對話框占位（未來劇情：公會櫃台轉職儀式）
	var panel := Panel.new()
	panel.position = Vector2(140, panel_y)
	panel.size = Vector2(1000, 104)
	panel.add_theme_stylebox_override("panel", _style_box(Color(0.10, 0.10, 0.16, 0.95), Color(0.55, 0.48, 0.30, 0.80), 1))
	add_child(panel)
	screen_nodes.append(panel)
	var dlg := "公會櫃台：「%s 現在是%s（Lv%d）。點下面的職業先看轉職後的數值，不會馬上轉；轉職不扣行動，之後隨時可以再轉回來。」" % [m["name"], m["job"], int(m["level"])]
	if Data.is_special_job(m["job"]):
		dlg = "公會櫃台：「%s 是%s，特殊職業共12格（技能格%d／道具格%d），固定職業不用轉職。」" % [m["name"], m["job"], int(Data.JOBS[m["job"]]["skill_slots"]), int(Data.JOBS[m["job"]]["item_slots"])]
	if pending_job != "":
		dlg = "公會櫃台：「%s 從%s轉成%s，確定嗎？等級和已經累積的成長都保留，之後升級改用%s的成長率。」" % [m["name"], m["job"], pending_job, pending_job]
	var dlg_l := _screen_label(dlg, Vector2(170, panel_y + 16), 20, 940)
	dlg_l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	var jobs := Data.allowed_jobs(m)
	var jobs_y := panel_y + 118
	for i in range(jobs.size()):
		var jb: String = jobs[i]
		var j: Dictionary = Data.JOBS[jb]
		_screen_button("%s%s（技能格%d／道具格%d）" % ["●" if jb == m["job"] else "▶" if jb == pending_job else "", jb, j["skill_slots"], j["item_slots"]],
			Vector2(140 + (i % 3) * 350, jobs_y + (i / 3) * 60), func() -> void:
				pending_job = jb
				_show_class_change(), jb == m["job"], 330)
	# 預覽面板：沒選職業看現在的成長，選了看轉職後對照與代價
	var prev_y := jobs_y + int(ceil(float(jobs.size()) / 3.0)) * 60 + 4
	var prev_panel := Panel.new()
	prev_panel.position = Vector2(140, prev_y)
	prev_panel.size = Vector2(1000, 158)
	prev_panel.add_theme_stylebox_override("panel", _style_box(Color(0.10, 0.10, 0.16, 0.95), Color(0.55, 0.48, 0.30, 0.80), 1))
	add_child(prev_panel)
	screen_nodes.append(prev_panel)
	var prev_txt := ""
	if pending_job == "":
		var scope := ""
		if Data.is_special_job(m["job"]):
			scope = "特殊職業合計12格，比一般職業多2格。"
		elif m["name"] == "洛恩":
			scope = "洛恩可以轉三系九個職業，其他人只能在自己系內轉。技能格多、道具格就少（合計10格）：技能型靠技能、被動上限也較高，道具型靠裝備堆數值。"
		else:
			scope = "%s是%s，只能在%s三個職業之間轉。技能格多、道具格就少（合計10格）：技能型靠技能、被動上限也較高，道具型靠裝備堆數值。" % [m["name"], Data.JOBS[m["job"]]["branch"], Data.JOBS[m["job"]]["branch"]]
		prev_txt = "%s（%s・%s）Lv%d：%s\n現在數值（含裝備）：HP%d　攻%d　防%d　移%d　射程%s　MP%d　暴擊%d%%　技能格%d／道具格%d（被動上限%d）\n每升一級：%s。已經累積的成長：%s（轉職全部保留，等級不變）。\n%s" % [
			m["name"], Data.JOBS[m["job"]]["branch"], m["job"], int(m["level"]), String(Data.JOB_ROLE.get(m["job"], "")),
			int(st["hp"]), int(st["atk"]), int(st["def"]), int(st["move"]), _range_text(st), int(st["mp"]), int(st["crit"]),
			int(Data.JOBS[m["job"]]["skill_slots"]), Data.item_slots(m), Data.passive_cap(m["job"]),
			_growth_text(Data.GROWTH[m["job"]]), _growth_text(growth), scope]
	else:
		var pv: Dictionary = Data.job_change_preview(m, pending_job)
		var pst: Dictionary = pv["stats"]
		var removed: Array = []
		removed.append_array(pv["removed_skills"])
		removed.append_array(pv["removed_items"])
		var notes: Array = []
		if not removed.is_empty():
			notes.append("卸下的回道具庫、不會消失，空格記得去整裝補上（超格時從最後一格開始卸）。")
		if bool(Data.JOBS[m["job"]]["healer"]) and not bool(Data.JOBS[pending_job]["healer"]):
			notes.append("普通攻擊不再治療隊友。")
		if not bool(Data.JOBS[m["job"]]["healer"]) and bool(Data.JOBS[pending_job]["healer"]):
			notes.append("普通攻擊改為治療隊友。")
		if int(pst["rmin"]) >= 2 and int(st["rmin"]) < 2:
			notes.append("射程最小%d，貼身打不到人。" % int(pst["rmin"]))
		if int(m.get("cur_hp", -1)) >= 0:
			notes.append("目前HP不會回血（上限變低時目前HP跟著降到上限）。")
		prev_txt = "%s（%s）：%s\n轉職後（含還能裝的裝備）：HP%d→%d　攻%d→%d　防%d→%d　移%d→%d　射程%s→%s　MP%d→%d　暴擊%d%%→%d%%\n技能格%d→%d／道具格%d→%d（被動上限%d→%d）。每升一級：%s（%s：%s）。\n會卸下：%s。%s" % [
			pending_job, Data.JOBS[pending_job]["branch"], String(Data.JOB_ROLE.get(pending_job, "")),
			int(st["hp"]), int(pst["hp"]), int(st["atk"]), int(pst["atk"]), int(st["def"]), int(pst["def"]),
			int(st["move"]), int(pst["move"]), _range_text(st), _range_text(pst), int(st["mp"]), int(pst["mp"]), int(st["crit"]), int(pst["crit"]),
			int(Data.JOBS[m["job"]]["skill_slots"]), int(Data.JOBS[pending_job]["skill_slots"]), Data.item_slots(m), int(Data.JOBS[pending_job]["item_slots"]) + (3 if "space_badge" in pv["items"] else 0),
			Data.passive_cap(m["job"]), Data.passive_cap(pending_job),
			_growth_text(Data.GROWTH[pending_job]), m["job"], _growth_text(Data.GROWTH[m["job"]]),
			"、".join(removed) if not removed.is_empty() else "沒有，現在裝的都還能裝", " ".join(notes)]
	var prev_l := _screen_label(prev_txt, Vector2(170, prev_y + 12), 16, 940)
	prev_l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	var btn_y := prev_y + 170
	if pending_job != "":
		var target_job := pending_job
		_screen_button("確認轉職為%s" % target_job, Vector2(140, btn_y), func() -> void:
			var pv2: Dictionary = Data.job_change_preview(m, target_job)
			Data.change_job(m, target_job)
			var gone: Array = []
			gone.append_array(pv2["removed_skills"])
			gone.append_array(pv2["removed_items"])
			town_msg = "%s 轉職為%s（Lv%d不變，已累積成長保留）。" % [m["name"], target_job, int(m["level"])]
			if not gone.is_empty():
				town_msg += "卸下：%s，記得去整裝補空格。" % "、".join(gone)
			pending_job = ""
			_show_town(), false, 330)
		_screen_button("不轉了", Vector2(490, btn_y), func() -> void:
			pending_job = ""
			_show_class_change(), false, 200)
		_screen_button("回城鎮", Vector2(710, btn_y), _show_town, false, 330)
	else:
		_screen_button("回城鎮", Vector2(140, btn_y), _show_town, false, 330)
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
		# 不扣行動、每次停留一次；先列目前組成，第一次選才知道缺哪一系
		var comp: Array = []
		for br2 in Data.BRANCHES:
			var cnt := 0
			for m in party:
				if m["branch"] == br2:
					cnt += 1
			comp.append("%s %d 人" % [br2, cnt])
		_screen_label("招募不扣行動，每次停留一次。選一系，隨機來一位該系候選（出戰上限 6 人，新人先在隊伍裡待命）。\n目前隊伍 %d 人：%s。拒絕後本次停留不再刷新，下次停留還能再招募。" % [party.size(), "、".join(comp)], Vector2(180, 140), 20, 920).autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		if recruit_notice != "":
			_screen_label(recruit_notice, Vector2(180, 238), 18, 920)
		# 該系候選池已空就不顯示該系（2026-12-30拍板）；三系全空顯示已無可招募者
		var avail_branches: Array = []
		for br0 in Data.BRANCHES:
			for c0 in Flow.RECRUIT_POOL:
				if c0["branch"] == br0 and c0["name"] not in _party_names():
					avail_branches.append(br0)
					break
		if avail_branches.is_empty():
			_screen_label("已無可招募者，招募池的人都加入了。", Vector2(180, 292), 20, 920)
		for i in range(avail_branches.size()):
			var br: String = avail_branches[i]
			_screen_button(br, Vector2(180 + i * 300, 292), func() -> void:
				var names: Array = []
				for m in party:
					names.append(m["name"])
				town_candidate = Data.draw_recruit(rng, br, names)
				if town_candidate.is_empty():
					# 該系沒人不要吃掉本次招募，留在招募畫面改選別系
					recruit_notice = "%s已無可招募者，改選其他系（本次招募還沒用掉）。" % br
					_show_town_recruit()
				else:
					recruit_notice = ""
					_show_town_recruit(), false, 260)
	else:
		var c := town_candidate
		_portrait_head(c["name"], Vector2(180, 160), Vector2(240, 212), true)
		# 與開頭招募卡同樣的資訊：定位＋數值＋自帶飾品效果，不然接受／拒絕只能看名字
		var jd: Dictionary = Data.JOBS[c["job"]]
		var range_txt := "%d" % int(jd["rmin"]) if int(jd["rmin"]) == int(jd["rmax"]) else "%d-%d" % [int(jd["rmin"]), int(jd["rmax"])]
		var acc := Data.item_by_id(Data.recruit_accessory(c["branch"]))
		_screen_label("%s（%s・%s）Lv1\n%s\nHP%d　攻%d　防%d　移%d　射程%s\n自帶：基礎武器＋防具＋%s（%s）\n\n%s\n\n接受不扣行動；等級落後隊伍時，訓練／外出經驗有追趕加成×1.5。拒絕後本次停留不再刷新。" % [c["name"], c["branch"], c["job"], String(Data.JOB_ROLE.get(c["job"], "")), int(jd["hp"]), int(jd["atk"]), int(jd["def"]), int(jd["move"]), range_txt, acc["name"], Data.item_fx_text(acc), c["bg"]], Vector2(470, 170), 22, 620)
		_screen_button("接受", Vector2(180, 498), func() -> void:
			var joined_name := String(town_candidate["name"])
			party.append(Data.make_member(town_candidate, true))
			Data.fill_basic_accessories([party[party.size() - 1]], inventory, party)
			town_msg = "%s 加入隊伍（隊伍 %d 人，自帶%s）。" % [joined_name, party.size(), Data.item_by_id(Data.recruit_accessory(town_candidate["branch"]))["name"]]
			town_candidate = {}
			recruit_done = true
			var join_scene := DialogueData.recruit_scene(joined_name)
			if join_scene != "":
				_play_dialogue([join_scene], _show_town)
			else:
				_show_town())
		_screen_button("拒絕", Vector2(620, 498), func() -> void:
			town_msg = "拒絕了 %s。" % town_candidate["name"]
			town_candidate = {}
			recruit_done = true
			_show_town())
	_screen_button("回城鎮（稍後再決定）" if not town_candidate.is_empty() else "回城鎮", Vector2(180, 560), _show_town)
	queue_redraw()

# ===== 神殿 =====

func _show_temple() -> void:
	screen = "temple"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label("神殿・經驗轉移", Vector2(120, 40), 28)
	_screen_label("不扣行動、不限次數。把沒在上場的人的經驗轉給主力；來源回 Lv1、已累積成長歸零、超過 Lv1 解鎖的技能／被動卸下（道具不動）。\n目標得來源 80%，損失最多約來源一級需求（大額比例較低）；不能取消，轉回來再損失一次。", Vector2(400, 44), 16, 720).autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_screen_label("來源：", Vector2(120, 100), 19)
	_screen_label("目標：", Vector2(680, 100), 19)
	# 緊湊列高：隊伍最多約14人，舊列距34會壓到預覽與按鈕
	for i in range(party.size()):
		var m: Dictionary = party[i]
		var tag := "（出戰）" if m["name"] in deployed else ""
		_small_button("%s%s%s Lv%d 經驗%d（距下一級%d）" % ["●" if i == temple_src else "", m["name"], tag, m["level"], m["exp"], Data.exp_to_next(m)], Vector2(120, 132 + i * 24), func() -> void:
			temple_src = i
			temple_armed = false
			_show_temple(), false, 420, 22, 13)
		_small_button("%s%s%s Lv%d 經驗%d（距下一級%d）" % ["●" if i == temple_tgt else "", m["name"], tag, m["level"], m["exp"], Data.exp_to_next(m)], Vector2(680, 132 + i * 24), func() -> void:
			temple_tgt = i
			temple_armed = false
			_show_temple(), false, 420, 22, 13)
	var preview := "選來源與目標。"
	var can := temple_src >= 0 and temple_tgt >= 0 and temple_src != temple_tgt and int(party[temple_src]["exp"]) > 0
	if temple_src >= 0 and temple_src == temple_tgt:
		preview = "來源與目標不能是同一人。"
	elif temple_src >= 0 and temple_tgt >= 0 and int(party[temple_src]["exp"]) <= 0:
		preview = "%s 經驗 0，沒有可轉移的經驗。" % party[temple_src]["name"]
	elif can:
		var src: Dictionary = party[temple_src]
		var tgt: Dictionary = party[temple_tgt]
		var pv := Data.temple_preview(src, tgt)
		var sst: Dictionary = Data.member_stats(src)
		var tst: Dictionary = Data.member_stats(tgt)
		var tier_txt := "，%d階技能開放！" % int(pv["new_tier"]) if int(pv["new_tier"]) > 0 else ""
		preview = "%s 經驗 %d → 回初始 Lv1；%s 得到 %d，經驗 %d→%d（Lv%d→Lv%d%s）；損失 %d（%d%%）。\n%s 數值（含裝備）：HP%d→%d　MP%d→%d　攻%d→%d　防%d→%d；已累積成長（%s）歸零；超過 Lv1 解鎖的技能／被動卸下：%s（道具不動）。\n%s 數值：HP%d→%d　MP%d→%d　攻%d→%d　防%d→%d；升級成長依目前職業（%s）。" % [
			src["name"], src["exp"], tgt["name"], pv["gain"], tgt["exp"], pv["tgt_exp"], tgt["level"], pv["tgt_level"], tier_txt, pv["loss"],
			int(round(float(pv["loss"]) / float(maxi(1, int(src["exp"]))) * 100.0)),
			src["name"], sst["hp"], pv["src_stats"]["hp"], sst["mp"], pv["src_stats"]["mp"], sst["atk"], pv["src_stats"]["atk"], sst["def"], pv["src_stats"]["def"],
			_growth_text(pv["src_growth_cleared"]), "、".join(pv["src_removed_skills"]) if not pv["src_removed_skills"].is_empty() else "無",
			tgt["name"], tst["hp"], pv["tgt_stats"]["hp"], tst["mp"], pv["tgt_stats"]["mp"], tst["atk"], pv["tgt_stats"]["atk"], tst["def"], pv["tgt_stats"]["def"],
			_growth_text(pv["tgt_growth_gain"])]
	var preview_y := maxf(430.0, 140.0 + float(party.size()) * 24.0 + 8.0)
	var preview_l := _screen_label(preview, Vector2(120, preview_y), 17, 1040)
	preview_l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_screen_button("再按一次確認轉移（不能取消）" if temple_armed and can else "確認轉移", Vector2(120, preview_y + 124), func() -> void:
		if not temple_armed:
			temple_armed = true
			_show_temple()
			return
		var removed_skills: Array = []
		var gain := Data.temple_transfer(party[temple_src], party[temple_tgt], removed_skills)
		town_msg = "神殿轉移完成：%s 得到經驗 %d（Lv%d），%s 回 Lv1。" % [party[temple_tgt]["name"], gain, party[temple_tgt]["level"], party[temple_src]["name"]]
		if not removed_skills.is_empty():
			town_msg += "卸下超過 Lv1 解鎖的技能：%s。" % "、".join(removed_skills)
		temple_src = -1
		temple_tgt = -1
		temple_armed = false
		_show_town(), not can)
	_screen_button("回城鎮", Vector2(620, preview_y + 124), _show_town)
	queue_redraw()

# ===== 訓練 =====

func _show_training() -> void:
	screen = "training"
	_clear_screen()
	_set_battle_ui_visible(false)
	# 清掉失效索引；首次進入預選出戰6人（不是隨便前3人），可再點選增減
	train_selected = train_selected.filter(func(i): return int(i) >= 0 and int(i) < party.size())
	if train_selected.is_empty():
		for i in range(party.size()):
			if party[i]["name"] in deployed:
				train_selected.append(i)
		if train_selected.is_empty():
			for i in range(mini(6, party.size())):
				train_selected.append(i)
	var count := train_selected.size()
	var pool := Data.train_pool_exp(round_idx)
	var base := Data.train_exp(round_idx, count)
	_screen_label("訓練", Vector2(140, 40), 30)
	_screen_label("開始訓練扣 1 行動：不打架、保證拿到經驗、沒掉落、全隊恢復（沒選的人也恢復）；沒出戰的人也能練。\n選的人越多每人越少；訓練基準隨輪次增加（後期升級費用也增加）。外出每人經驗較多又有掉落，但要打架且受傷保留；專練1人則比外出多。", Vector2(300, 44), 16, 860).autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	# 「經驗池」不是總量上限：每人拿基準的比例，合計可超過基準；合計與追趕門檻直接寫出
	var catchup_avg := Data.deployed_avg_level(party, deployed)
	var total_actual := 0
	for i in train_selected:
		total_actual += Data.catchup_amount_avg(party[i], catchup_avg, base)
	var summary_l := _screen_label("已選 %d 人，每人 +%d（基準 %d 的 %d%%），合計 +%d。出戰6人平均 Lv%.1f，低於平均者追趕×1.5（板凳不拉低門檻）。" % [count, base, pool, int(round(Data.train_share(count) * 100.0)), total_actual, catchup_avg], Vector2(140, 95), 18, 1040)
	summary_l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	for i in range(party.size()):
		var m: Dictionary = party[i]
		var picked: bool = i in train_selected
		var amount := Data.catchup_amount_avg(m, catchup_avg, base) if picked else 0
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
	_screen_button("開始訓練（行動 -1）", Vector2(140, confirm_y), func() -> void:
		_spend_town_action("training")
		var amounts := {}
		for i in train_selected:
			amounts[i] = Data.catchup_amount_avg(party[i], catchup_avg, base)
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
		train_selected = []  # 下次進訓練重新預選出戰6人，不沿用舊勾選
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
	# payoff 與代價先講清：誰上場、贏拿什麼、輸虧什麼、傷會保留；平原／洞窟差別只在敵人與地形
	var roster_names: Array = []
	for m in party:
		if m["name"] in deployed:
			roster_names.append(m["name"])
	if roster_names.size() != 6:
		roster_names = []
		for m in party.slice(0, mini(6, party.size())):
			roster_names.append(m["name"])
	# 追趕名單、目前帶傷、最後1行動的後果先講清：這些都影響要不要現在外出
	var roster_members: Array = []
	for nm in roster_names:
		for m in party:
			if m["name"] == nm:
				roster_members.append(m)
	var catchup_avg := Data.deployed_avg_level(party, roster_names)
	var catchup_txt: Array = []
	var injured_txt: Array = []
	for m in roster_members:
		if Data.catchup_eligible(m, catchup_avg):
			catchup_txt.append("%s +%d" % [m["name"], Data.catchup_amount_avg(m, catchup_avg, Data.outside_exp(round_idx))])
		if int(m.get("cur_hp", -1)) >= 0 and int(m["cur_hp"]) < int(Data.member_stats(m)["hp"]):
			injured_txt.append("%s HP%d/%d" % [m["name"], int(m["cur_hp"]), int(Data.member_stats(m)["hp"])])
	var outside_txt := "扣 1 行動，出戰 6 人（%s）打 4 名敵人；沒上場的人沒經驗。\n贏：上場每人經驗 +%d、掉落 8 選 4；輸：沒經驗沒掉落，行動照扣。出戰6人平均 Lv%.1f，低於平均者追趕×1.5：%s。\n受傷保留、倒地者以 HP1 回來，下一場就以剩餘 HP 上場（訓練恢復，或帶傷進主戰；主戰勝利後恢復）。想換人先回城鎮「出發」選人。" % [
		"、".join(roster_names), Data.outside_exp(round_idx), catchup_avg,
		"、".join(catchup_txt) if not catchup_txt.is_empty() else "上場者無人符合"]
	if not injured_txt.is_empty():
		outside_txt += "\n目前帶傷：%s。" % "、".join(injured_txt)
	if actions_left == 1:
		outside_txt += "\n這是最後 1 行動：外出後沒行動可訓練恢復，受傷就帶進主戰。"
	_screen_label(outside_txt, Vector2(220, 278), 17, 880).autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_screen_button("平原（行動 -1）", Vector2(220, 462), func() -> void:
		_spend_town_action("outside")
		_start_battle("outside_plains"), actions_left <= 0, 360)
	_screen_button("洞窟（行動 -1）", Vector2(660, 462), func() -> void:
		_spend_town_action("outside")
		_start_battle("outside_cave"), actions_left <= 0, 360)
	_screen_label("野狼群首領＋盜匪弓手／法師／重裝\n開闊，有草地與森林", Vector2(220, 524), 16, 360)
	_screen_label("洞窟詛咒師／遊俠／重裝／狂戰\n岩石多，通道較窄", Vector2(660, 524), 16, 360)
	_screen_button("回城鎮", Vector2(220, 600), _show_town, false, 360)
	queue_redraw()

func _show_drops() -> void:
	screen = "drops"
	_clear_screen()
	_set_battle_ui_visible(false)
	var spec := Data.drop_spec(drop_kind, Data.party_has_wanbao(party))
	drop_picks = int(spec["picks"])
	drop_next = "schedule" if drop_kind == "tutorial" else ("branch" if drop_kind == "branch" else "town")
	# 無章節池鎖定：稀有度權重隨輪次提高；候選6未持有＋2已持有（萬寶囊7＋2），持有滿2件不掉、基礎不進池
	drop_choices = Data.draw_drops(rng, inventory, drop_round, int(spec["choices"]))
	drop_selected = []
	_render_drops()

func _render_drops() -> void:
	_render_item_choices("戰鬥掉落", "點卡片勾選，再點取消；選滿想換先取消一件，確認後不能改選。\n標「已持有1件」的是第2件，可給第二位隊員裝。沒選的之後還會掉；帶走的進道具庫，回城鎮整裝換上。",
		drop_choices, drop_selected, drop_picks, "drop", "確認帶走", _confirm_drops, true)

## 掉落／補給卡的比較行：武器／防具列能裝隊員目前同類現裝（不重複、最多2種），
## 讓第一次選的人看得出是升級還是換口味；特殊品／工具講佔格與要不要換下一件。
func _item_compare_line(it: Dictionary) -> String:
	var eligible: Array = []
	for m in party:
		if it["limit"] == "全" or String(Data.JOBS[m["job"]]["branch"]) == it["limit"]:
			eligible.append(m)
	if eligible.is_empty():
		return "目前隊伍沒人能裝"
	if it["kind"] in ["weapon", "armor"]:
		var seen: Array = []
		var parts: Array = []
		for m in eligible:
			for iid in m["items"]:
				var cur := Data.item_by_id(iid)
				if cur["kind"] == it["kind"] and iid not in seen:
					seen.append(iid)
					var cur_fx := Data.item_fx_text(cur)
					parts.append(cur["name"] + (cur_fx if cur_fx != "" else ""))
		if parts.is_empty():
			return "現裝：無"
		var shown := parts.slice(0, 2)
		return "現裝：" + "、".join(shown) + ("等" if parts.size() > 2 else "")
	for m in eligible:
		if m["items"].size() < Data.item_slots(m):
			return "佔1道具格"
	return "佔1道具格，裝時換下一件"

## 掉落（8選4／萬寶囊9選4）與公會補給（8選4）共用卡片版面：3欄×3列排得下9張，
## 框線低調（未選細淡邊、已選金邊＋勾），右上角標限制與已持有狀態（新道具／已持有N件）。
func _render_item_choices(title: String, subtitle: String, choices: Array, selected: Array, picks: int, src_type: String, confirm_text: String, confirm_cb: Callable, show_collected: bool) -> void:
	_clear_screen()
	var need := mini(picks, choices.size())
	_screen_label("%s：選擇 %d 件（目前 %d／%d）" % [title, need, selected.size(), need], Vector2(70, 34), 28, 760)
	var subtitle_lbl := _screen_label(subtitle, Vector2(70, 76), 17, 800 if show_collected else 1140)
	subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY  # 中文長句無空格，WORD_SMART 不會在寬度內斷行
	if show_collected:
		var collected := _screen_label("已收集 %d／%d 種\n集滿得萬寶囊（裝備後候選+1）" % [Data.collected_kinds(inventory), Data.collection_target()], Vector2(870, 34), 18, 340)
		collected.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if choices.is_empty():
		_screen_label("本次無掉落。", Vector2(180, 180), 22)
		_screen_button("繼續" if not pending_post_dialogue.is_empty() else ("查看賽程" if drop_next == "schedule" else "回城鎮"), Vector2(460, 360), _after_drops)
	else:
		for i in range(choices.size()):
			var it := Data.item_by_id(choices[i])
			var owned := int(inventory.get(it["id"], 0))
			var picked: bool = it["id"] in selected
			var limit_txt := "全職業" if it["limit"] == "全" else "限%s" % it["limit"]
			var kind_txt: String = {"weapon": "武器", "armor": "防具", "special": "特殊品", "tool": "工具"}.get(it["kind"], "道具")
			var fx := Data.item_fx_text(it)
			var desc := Data.item_description(it)
			# 卡面只放說明第一句（專精加強等完整文字在 hover），避免長說明被卡片裁掉
			if "。" in desc:
				desc = desc.split("。")[0] + "。"
			# 名稱下先風味句，再效果說明（數值接在同一行，不另起「實際影響」），最後現裝比較；
			# 類別／限制／持有狀態統一放右上。說明太長時省略風味句（hover 仍有），
			# 避免比較行被卡片裁掉（卡面最多約5行）
			var flavor_line := (String(it.get("flavor", "")) + "\n") if desc.length() <= 30 else ""
			var body := "%s\n%s%s%s\n%s" % [it["name"], flavor_line,
				desc, ("；" + fx) if fx != "" and fx not in desc else "", _item_compare_line(it)]
			var pos := Vector2(70 + (i % 3) * 390, 124 + (i / 3) * 142)
			var dicon := _item_icon_texture(it["id"])
			var card := _icon_box(body, pos, Vector2(370, 130),
				Color(0.48, 0.38, 0.14) if picked else Color(0.16, 0.18, 0.26),
				Color(1, 0.85, 0.2) if picked else Color(0.45, 0.48, 0.55, 0.55), 14,
				{"type": src_type, "id": it["id"], "label": it["name"]}, _item_tip(it), "", picked, true, dicon)
			var lbl: Label = card.get_child(1 if dicon != null else 0)
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
			lbl.position = Vector2(84 if dicon != null else 14, 6)
			lbl.size = Vector2(370 - (84 + 10) if dicon != null else 370 - 28, 130 - 12)
			lbl.add_theme_constant_override("line_spacing", -4)
			lbl.clip_text = true
			# 右上：類別＋限制＋持有狀態（新道具綠字、已持有黃字；選中打勾在最右，文字留邊避開）
			var corner := Label.new()
			if src_type == "supply":
				corner.text = "%s・%s" % [kind_txt, limit_txt]
			else:
				corner.text = "%s・%s・%s" % [kind_txt, limit_txt, "新道具" if owned == 0 else "已持有%d件・第2件" % owned]
			corner.position = Vector2(370 - 254, 8)
			corner.size = Vector2(220, 22)
			corner.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			corner.add_theme_font_size_override("font_size", 14)
			corner.add_theme_color_override("font_color", Color(0.55, 0.95, 0.60) if owned == 0 else Color(1, 0.9, 0.4))
			corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(corner)
		_screen_button("%s（%d／%d）" % [confirm_text, selected.size(), need], Vector2(460, 556), confirm_cb, selected.size() != need, 360)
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
	if Data.collection_achieved(inventory):
		var granted_nm := _grant_achievement("wanbao")
		if granted_nm != "":
			town_msg += "收集%d種達成！成就達成，取得成就道具：%s！" % [Data.collection_target(), granted_nm]
	drop_choices = []
	drop_selected = []
	_after_drops()

func _after_drops() -> void:
	# 領完掉落才播戰後對話；播前先清空 pending，避免重入或敗北重打時重播／重領
	var ids := pending_post_dialogue.duplicate()
	pending_post_dialogue = []
	if drop_next == "branch":
		_branch_after_drops()
		return
	if drop_next == "schedule":
		ids.append("14_schedule")
		_play_dialogue(ids, _show_schedule)
	elif not ids.is_empty():
		_play_dialogue(ids, _show_town)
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
	current_tool = ""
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

# ===== 地點拜訪：特殊人才（奧蘭多小酒館／艾莉絲旅店／薇爾丹蒂洞窟深處） =====

func _show_side_places() -> void:
	screen = "side_places"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label("地點拜訪", Vector2(140, 60), 30)
	_screen_label("剩餘行動：%d 次。每位扣 1 行動打兩場分支戰，打完加入；接續已開始的不扣行動。\n之後停留再去也可以，但決賽後就找不到了。%s" % [actions_left, "行動用完，未開始的要等下次停留。" if actions_left <= 0 else ""], Vector2(140, 120), 20, 980)
	var y := 200
	for t in _available_talents():
		var tid := String(t["id"])
		var in_progress := side_progress.has(tid)
		var stage := int(side_progress.get(tid, {}).get("stage", 1))
		_screen_button("%s：%s（%s・%s）" % [t["place"], t["name"], t["job"], "接續第 %d 場・不扣行動" % stage if in_progress else "行動 -1"], Vector2(140, y), func() -> void: _show_side(tid), actions_left <= 0 and not in_progress, 640)
		y += 64
	_screen_button("回城鎮", Vector2(140, y + 20), _show_town, false, 320)
	queue_redraw()

func _show_side(talent_id: String = "orlando") -> void:
	var t := Flow.talent_by_id(talent_id)
	if t.is_empty():
		_show_town()
		return
	if side_progress.has(talent_id):
		# 分支戰接續：行動已扣、不重播對話，直接進下一場（戰前對話已看過會自動跳過）
		var stage := int(side_progress[talent_id].get("stage", 1))
		var def := Flow.branch_battle_def(talent_id, stage)
		_play_dialogue([String(def.get("pre_scene", ""))], func() -> void: _start_branch_battle(talent_id, stage))
		return
	_play_dialogue([t["scene_a"]], func() -> void: _show_side_invite(talent_id))

func _show_side_invite(talent_id: String = "orlando") -> void:
	var t := Flow.talent_by_id(talent_id)
	side_talent_id = talent_id
	screen = "side"
	_clear_screen()
	_set_battle_ui_visible(false)
	_screen_label(t["place"], Vector2(140, 60), 30)
	_screen_label(t["intro"], Vector2(140, 120), 20, 980)
	var jd2: Dictionary = Data.JOBS[t["job"]]
	var acc2 := Data.item_by_id(Data.recruit_accessory(t["branch"]))
	# 數值要給加入等級的實際值（含成長與自帶裝備），不要給職業基礎值誤導判斷
	var preview := Data.make_member(t, true, party)
	var pst := Data.member_stats(preview)
	var range2 := "%d" % int(pst["rmin"]) if int(pst["rmin"]) == int(pst["rmax"]) else "%d-%d" % [int(pst["rmin"]), int(pst["rmax"])]
	var skill_names2: Array = []
	for sid in preview["skills"]:
		skill_names2.append(Data.skill_by_id(sid)["name"])
	var roster_names: Array = []
	if Flow.valid_deployment(deployed, _party_names()):
		roster_names = deployed.duplicate()
	else:
		roster_names = _party_names().slice(0, mini(6, party.size()))
	_screen_label("%s（%s・%s，特殊職業12格：技能%d＋道具%d，固定職業不可轉職）加入時 Lv%d\n%s\nHP%d　MP%d　攻%d　防%d　移%d　射程%s（含自帶裝備）\n起始技能：%s\n自帶：基礎武器＋防具＋%s（%s）\n%s\n出戰：%s（目前出戰 6 人＋%s客座）" % [t["name"], t["branch"], t["job"], int(jd2["skill_slots"]), int(jd2["item_slots"]), int(preview["level"]), String(Data.JOB_ROLE.get(t["job"], "")), int(pst["hp"]), int(pst["mp"]), int(pst["atk"]), int(pst["def"]), int(pst["move"]), range2, "／".join(skill_names2), acc2["name"], Data.item_fx_text(acc2), t["bg"], "、".join(roster_names), t["name"]], Vector2(140, 158), 20, 980)
	if Flow.has_branch_battles(talent_id):
		# 分支招募戰：扣一次行動，兩場戰鬥（友軍AI→可操作客座）後加入；先講清不是跑腿
		var ai_note := "第一場%s以友軍 AI 幫忙（你不能操作）" % t["name"]
		if talent_id == "alice":
			ai_note += "，只治療與祝福、不攻擊；還要保護送貨大哥，他倒地就敗北（可治療他）"
		elif talent_id == "orlando":
			ai_note += "，移動比平常少 1"
		_screen_label("扣 1 行動打兩場：%s。\n第二場由你操作%s（客座，不佔出戰 6 人）；\n每場贏了出場者經驗 +%d（落後者追趕×1.5，%s的經驗加入後保留）＋掉落 8 選 4，兩場打完加入。\n戰敗可原地重打、也可回城鎮整裝訓練後接續同一場（進度保留、不另扣行動、已領掉落不重領），全隊恢復。這次不去之後停留還能再來（決賽前）；拖延加入等級會跟上，但敵人也變強。%s" % [ai_note, t["name"], Data.battle_exp("branch", round_idx), t["name"], "剩餘行動 0 次，要等下次停留。" if actions_left <= 0 else ""], Vector2(140, 390), 17, 980).autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		_screen_button("一起處理（兩場戰鬥・行動 -1）", Vector2(140, 548), func() -> void: _begin_branch(talent_id), actions_left <= 0, 480)
	else:
		_screen_button("邀請加入", Vector2(140, 460), func() -> void:
			_spend_town_action("side")
			_join_talent(talent_id)
			_play_dialogue([t["scene_b"]], _show_town), actions_left <= 0, 480)
	_screen_button("回城鎮", Vector2(680, 548), _show_town, false, 320)
	queue_redraw()

## 特殊人才正式加入（一般流程與分支戰共用）：guest_member 非空時沿用客座資料（經驗保留）
func _join_talent(talent_id: String, guest_member: Dictionary = {}) -> void:
	var t := Flow.talent_by_id(talent_id)
	side_done_map[talent_id] = true
	if talent_id == "orlando":
		side_done = true
	side_progress.erase(talent_id)
	var member := guest_member if not guest_member.is_empty() else Data.make_member(t, true, party)
	party.append(member)
	Data.fill_basic_accessories([member], inventory, party)
	_recover_party()
	town_msg = "%s加入隊伍（隊伍 %d 人，自帶%s），全隊恢復。" % [t["name"], party.size(), Data.item_by_id(Data.recruit_accessory(t["branch"]))["name"]]

## 開始分支招募戰：扣一次行動、建立客座資料（加入等級含拖延補償）、存旗標、播戰前對話進第一場
func _begin_branch(talent_id: String) -> void:
	var t := Flow.talent_by_id(talent_id)
	_spend_town_action("side")
	side_progress[talent_id] = {"stage": 1, "guest": Data.make_member(t, true, party)}
	_save_slot(3) # 中途離開可從城鎮地點拜訪接續
	var def := Flow.branch_battle_def(talent_id, 1)
	_play_dialogue([String(def.get("pre_scene", ""))], func() -> void: _start_branch_battle(talent_id, 1))

## 分支戰掉落領完：推進旗標並自動存檔；第一場後播打烊後對話進第二場，
## 第二場後正式加入、播登記對話回城鎮。
func _branch_after_drops() -> void:
	var talent_id := branch_talent_id
	var stage := branch_stage
	var def := Flow.branch_battle_def(talent_id, stage)
	var total: int = Flow.BRANCH_BATTLES.get(talent_id, []).size()
	if stage < total:
		side_progress[talent_id]["stage"] = stage + 1
		_save_slot(3)
		var next_def := Flow.branch_battle_def(talent_id, stage + 1)
		_play_dialogue([String(def.get("post_scene", "")), String(next_def.get("pre_scene", ""))],
			func() -> void: _start_branch_battle(talent_id, stage + 1))
	else:
		var guest_member: Dictionary = side_progress.get(talent_id, {}).get("guest", {})
		_join_talent(talent_id, guest_member)
		_save_slot(3)
		_play_dialogue([String(def.get("post_scene", ""))], _show_town)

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
	# 出發會把本次停留剩下的東西作廢，先列出來並按兩次確認，不要第一次玩就浪費
	var waste: Array = []
	if actions_left > 0:
		waste.append("剩餘行動 %d 次" % actions_left)
	if not recruit_done:
		for c in Flow.RECRUIT_POOL:
			if c["name"] not in names:
				waste.append("本次招募還沒用")
				break
	if round_idx >= schedule.size() - 1 and _available_talents().size() > 0:
		waste.append("地點拜訪的人決賽後就找不到了")
	# 編成組成一眼看清；決賽湊滿極致編成（6同系／6劍士／6元素法師）時講明通關成就，
	# 成就條件原本只藏在整裝道具浮窗，湊滿了畫面沒反應玩家不會知道自己觸發了什麼
	var comp := {"近戰": 0, "遠攻": 0, "輔助": 0}
	for m in _deployed_members():
		comp[Data.JOBS[m["job"]]["branch"]] = int(comp[Data.JOBS[m["job"]]["branch"]]) + 1
	var comp_txt := "目前編成：近戰 %d・遠攻 %d・輔助 %d" % [comp["近戰"], comp["遠攻"], comp["輔助"]]
	if round_idx >= schedule.size() - 1 and deployed.size() == 6:
		var ach_names: Array = []
		for aid in Data.final_composition_achievements(_deployed_members()):
			if aid not in achievements_owned:
				ach_names.append("「%s」得%s" % [Data.achievement_def(aid)["achievement"], Data.achievement_def(aid)["name"]])
		if not ach_names.is_empty():
			comp_txt += "　決賽極致編成達成中：通關可完成成就%s（跨周回保留）。" % "、".join(ach_names)
	_screen_label(comp_txt, Vector2(140, 472), 18, 1000)
	if not waste.is_empty():
		_screen_label("注意：%s，出發後就沒了（回城鎮可先用完）。" % "、".join(waste), Vector2(140, 512), 18, 1000)
	_screen_button("再按一次出發（放棄剩餘）" if deploy_armed and not waste.is_empty() else "出發", Vector2(140, 560), func() -> void:
		if not waste.is_empty() and not deploy_armed:
			deploy_armed = true
			_show_deploy()
			return
		var depart_round := round_idx
		var depart_captain := String(schedule[depart_round].get("captain", ""))
		pre_battle = _state_dict()
		_save_slot(3)
		Data.track_depart(run_tracking, actions_left)
		_play_dialogue(DialogueData.pre_battle_scenes(depart_round, depart_captain), func() -> void: _start_battle("main")), not ok, 440)
	_screen_button("回城鎮", Vector2(640, 560), _show_town, false, 320)
	queue_redraw()

# ===== 存檔／讀檔（3 手動槽＋自動槽，不做戰鬥中存檔） =====

func _state_dict() -> Dictionary:
	return JSON.parse_string(JSON.stringify({
		"party": party, "inventory": inventory, "seen_items": seen_items, "schedule": schedule,
		"round_idx": round_idx, "actions_left": actions_left,
		"recruit_done": recruit_done, "side_done": side_done, "side_done_map": side_done_map, "side_progress": side_progress,
		"deployed": deployed, "town_entered": town_entered,
		"achievements_owned": achievements_owned, "run_tracking": run_tracking,
		"ng_cycle": ng_cycle, "compass_bonus_used": compass_bonus_used,
		"party_name": party_name, "story_seen": story_seen,
		"saved_at": Time.get_datetime_string_from_system(), "scale_version": 2, # 2=2026-12-27 尺度統一後；無此欄位為舊尺度存檔
	}))

func _apply_state(d: Dictionary) -> void:
	# 舊尺度存檔遷移（2026-12-27 尺度統一）：存檔只存 cur_hp 一個戰鬥數值
	# （隊員與分支戰客座；-1=滿血），舊版乘10；其餘數值即時計算無需遷移
	var hp_scale := 1 if int(d.get("scale_version", 1)) >= 2 else 10
	party = d.get("party", [])
	for m in party:
		m["level"] = int(m["level"])
		m["exp"] = int(m["exp"])
		m["cur_hp"] = int(m["cur_hp"]) * hp_scale if int(m["cur_hp"]) >= 0 else -1
		if Data.JOBS.has(m["job"]):
			m["branch"] = Data.JOBS[m["job"]]["branch"] # 舊存檔洛恩跨系後 branch 可能停在舊系
		Data.ensure_growth(m) # 舊存檔無 growth：以當前職業成長率×(等級-1)回推
	inventory = {}
	for k in d.get("inventory", {}).keys():
		if not Data.item_by_id(String(k)).is_empty(): # 已移除道具（如補滿方案去3工具）讀檔清掉防呆
			inventory[k] = int(d["inventory"][k])
	seen_items = []
	for iid in d.get("seen_items", []):
		if not Data.item_by_id(String(iid)).is_empty():
			seen_items.append(iid)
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
	side_done_map = {}
	for k in d.get("side_done_map", {}).keys():
		if bool(d["side_done_map"][k]):
			side_done_map[String(k)] = true
	if side_done:
		side_done_map["orlando"] = true
	side_progress = {}
	for k in d.get("side_progress", {}).keys():
		var prog: Dictionary = d["side_progress"][k]
		if prog.has("guest") and not bool(side_done_map.get(String(k), false)):
			prog["stage"] = int(prog.get("stage", 1))
			prog["guest"]["level"] = int(prog["guest"]["level"])
			prog["guest"]["exp"] = int(prog["guest"]["exp"])
			prog["guest"]["cur_hp"] = int(prog["guest"].get("cur_hp", -1)) * hp_scale if int(prog["guest"].get("cur_hp", -1)) >= 0 else -1
			Data.ensure_growth(prog["guest"])
			side_progress[String(k)] = prog
	for m in party:  # 已在隊伍的特殊人才視為已完成（舊存檔防重複招募）
		for t in Flow.SPECIAL_TALENTS:
			if m["name"] == t["name"]:
				side_done_map[t["id"]] = true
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
	party_name = String(d.get("party_name", DialogueData.DEFAULT_PARTY_NAME))
	if party_name.strip_edges() == "":
		party_name = DialogueData.DEFAULT_PARTY_NAME
	story_seen = {}
	var seen_data: Dictionary = d.get("story_seen", {})
	for k in seen_data.keys():
		if bool(seen_data[k]):
			story_seen[String(k)] = true
	for e in schedule:
		if bool(e.get("final", false)) and String(e.get("team", "")) == "全能強隊":
			e["team"] = Flow.FINAL_TEAM["team"]
			e["captain"] = Flow.FINAL_TEAM["captain"]
	town_candidate = {}
	temple_src = -1
	temple_tgt = -1
	temple_armed = false
	train_selected = []
	# 舊存檔相容：不合新規定的技能／被動自動卸下並提示，不卡存檔
	var removed_all: Array = []
	for m in party:
		for nm in Data.cleanup_loadout(m):
			removed_all.append("%s的%s" % [m["name"], nm])
	load_notice = "已自動卸下不合規技能：%s" % "、".join(removed_all) if not removed_all.is_empty() else ""
	# 舊存檔相容：收集目標88→60，已收集60種以上者讀檔補發萬寶囊（已持有不重複、判定不倒退）
	if Data.collection_achieved(inventory):
		var granted_nm := _grant_achievement("wanbao")
		if granted_nm != "":
			load_notice += ("\n" if load_notice != "" else "") + "收集%d種達成，取得成就道具：%s！" % [Data.collection_target(), granted_nm]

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

func _show_save_load(can_save: bool, back: Callable = Callable()) -> void:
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
				_show_save_load(true, back), false, 180)
		_screen_button("讀取", Vector2(960, 118 + slot * 90), func() -> void:
			var d := _load_slot_data(slot)
			if not d.is_empty():
				_apply_state(d)
				town_msg = "讀檔完成。" + ("\n" + load_notice if load_notice != "" else "")
				_show_town(), _load_slot_data(slot).is_empty(), 180)
	if back.is_valid():
		_screen_button("回設定", Vector2(120, 540), back, false, 320)
	else:
		_screen_button("回城鎮" if can_save else "回標題", Vector2(120, 540), _show_town if can_save else _show_title, false, 320)
	queue_redraw()
