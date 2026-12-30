extends SceneTree
const Flow = preload("res://scripts/flow.gd")
## Friday 總檢第6段截圖：xvfb-run godot --path . --script tests/screenshot_audit06.gd
## 轉職與成長：第一次進城鎮（6人Lv2）洛恩三系／一般人同系／待確認／特殊人才固定職業

const PREFIX := "audit06b"
var frames := 0
var step := 0
var scene: Node

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _texts() -> String:
	var out: Array = []
	for n in scene.screen_nodes:
		if n is Label or n is Button:
			out.append(n.text.replace("\n", " / "))
	return " || ".join(out)

func _preview(m: Dictionary) -> void:
	print("MEMBER ", m["name"], " branch=", m["branch"], " job=", m["job"], " Lv", m["level"], " growth=", m["growth"], " skills=", m["skills"], " items=", m["items"], " stats=", Data.member_stats(m))
	for jb in Data.allowed_jobs(m):
		var copy: Dictionary = m.duplicate(true)
		var before_items: Array = copy["items"].duplicate()
		copy["job"] = jb
		var removed: Array = Data.cleanup_loadout(copy)
		var removed_items: Array = []
		for iid in before_items:
			if iid not in copy["items"]:
				removed_items.append(Data.item_by_id(iid)["name"])
		# 若現在轉職、之後一路升到Lv16：保留已累積＋新職業成長×(16-目前等級)，裸值不含道具被動
		var g: Dictionary = Data.GROWTH[jb]
		var left := 16 - int(m["level"])
		var proj := {}
		for k in ["hp", "mp", "atk", "def"]:
			proj[k] = int(round(float(Data.JOBS[jb][k]) + float(m["growth"][k]) + float(g[k]) * float(left)))
		print("  -> ", jb, " ", Data.JOBS[jb]["branch"], " slots=", Data.JOBS[jb]["skill_slots"], "/", Data.JOBS[jb]["item_slots"],
			" growth/level=", g, " stats_now=", Data.member_stats(copy), " removed_skills=", removed,
			" removed_items=", removed_items, " kept_skills=", copy["skills"], " kept_items=", copy["items"],
			" naked_Lv16_if_switch_now=", proj)

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	match step:
		1:
			scene._start_new_game()
			scene.party.append(Data.make_member(Flow.RECRUIT_POOL[0], true)) # 諾亞 元素法師
			scene.party.append(Data.make_member(Flow.RECRUIT_POOL[2], true)) # 奧托 祝福者
			scene.supply_selected = Data.GUILD_SUPPLY_ITEMS.slice(0, 4)
			Data.grant_guild_supply(scene.party, scene.inventory, scene.supply_selected)
			Data.fill_basic_accessories(scene.party, scene.inventory, scene.party)
			for m in scene.party:
				Data.gain_exp(m, Data.EXP_TUTORIAL)
			for m in scene.party:
				_preview(m)
			scene.class_idx = 0 # 洛恩：三系九職業
			scene.pending_job = ""
			scene._show_class_change()
			print("CLASS 洛恩 texts: ", _texts())
		2:
			_save(PREFIX + "-luoen-v1.png")
			scene.pending_job = "元素法師" # 跨系：武器與2階技能會被卸下
			scene._show_class_change()
			print("CLASS 洛恩->元素法師 texts: ", _texts())
		3:
			_save(PREFIX + "-luoen-mage-v1.png")
			scene.class_idx = 1 # 巴爾特 重裝 -> 狂戰（技能格變多、道具格變少）
			scene.pending_job = "狂戰"
			scene._show_class_change()
			print("CLASS 巴爾特->狂戰 texts: ", _texts())
		4:
			_save(PREFIX + "-bart-berserker-v1.png")
			scene.class_idx = 2 # 米菈 弓手 -> 遊俠（技能3->7、道具7->3，超格卸下）
			scene.pending_job = "遊俠"
			scene._show_class_change()
			print("CLASS 米菈->遊俠 texts: ", _texts())
		5:
			_save(PREFIX + "-mila-ranger-v1.png")
			scene.class_idx = 3 # 希雅 治療師 -> 詛咒師（普通攻擊不再治療）
			scene.pending_job = "詛咒師"
			scene._show_class_change()
			print("CLASS 希雅->詛咒師 texts: ", _texts())
		6:
			_save(PREFIX + "-xiya-curser-v1.png")
			# 特殊人才固定職業：奧蘭多加入後看轉職畫面
			var orlando: Dictionary = {}
			for t in Flow.SPECIAL_TALENTS:
				if t["id"] == "orlando":
					orlando = t
			scene.party.append(Data.make_member(orlando, true, scene.party))
			_preview(scene.party[scene.party.size() - 1])
			scene.class_idx = scene.party.size() - 1
			scene.pending_job = ""
			scene._show_class_change()
			print("CLASS 奧蘭多 texts: ", _texts())
		7:
			_save(PREFIX + "-orlando-v1.png")
			# 實際轉職後 branch 欄位是否跟著變（整裝／出發／招募組成顯示用）
			var luoen: Dictionary = scene.party[0]
			Data.change_job(luoen, "元素法師")
			print("AFTER 洛恩轉元素法師 branch=", luoen["branch"], " job=", luoen["job"], " allowed=", Data.allowed_jobs(luoen))
			print("AUDIT06 SHOTS DONE")
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
