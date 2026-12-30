extends SceneTree
const Flow = preload("res://scripts/flow.gd")
## Friday 總檢第9段截圖：xvfb-run ~/workspace/tools/godot/Godot_v4.3-stable_linux.x86_64 --path . --script tests/screenshot_audit09.gd
## 中後期數值：七階消耗與剩餘、成就道具條件、極致編成、友傷/泥濘/地形適應、支援脆皮、分支經驗膨脹

const PREFIX := "audit09b"
var frames := 0
var step := 0
var scene: Node

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("../screenshots/%s-%s.png" % [PREFIX, name])
	print("saved ", name)

func _texts() -> String:
	var out: Array = []
	for n in scene.screen_nodes:
		if n is Label or n is Button:
			out.append(n.text.replace("\n", " / "))
	return " || ".join(out)

func _setup(round_no: int, party_exp: int) -> void:
	scene._start_new_game()
	scene.party = []
	for base in Flow.ORIGINAL_TEAM:
		scene.party.append(Data.make_member(base))
	scene.party.append(Data.make_member(Flow.RECRUIT_POOL[0], true)) # 諾亞 法師
	scene.party.append(Data.make_member(Flow.RECRUIT_POOL[2], true)) # 奧托
	scene.supply_selected = Data.GUILD_SUPPLY_ITEMS.slice(0, 4)
	Data.grant_guild_supply(scene.party, scene.inventory, scene.supply_selected)
	Data.fill_basic_accessories(scene.party, scene.inventory, scene.party)
	for m in scene.party:
		Data.gain_exp(m, party_exp)
	scene.deployed = scene._party_names().slice(0, 6)
	scene.schedule = Flow.make_schedule(scene.rng)
	scene.round_idx = round_no
	scene.actions_left = 4
	scene.town_entered = true
	for sid in ["29_a", "29_pre1", "29_b", "29_pre2", "29_c", "28_a", "28_pre1", "28_b", "28_pre2", "28_c", "30_a", "30_pre1", "30_b", "30_pre2", "30_c"]:
		scene.story_seen[sid] = true

func _member(name: String) -> Dictionary:
	for m in scene.party:
		if m["name"] == name:
			return m
	return {}

func _report() -> void:
	# 七階：Lv16 裸值 MP（基礎+成長15級）vs 七階消耗、剩餘、回復、再放等待回合
	for job in Data.JOB_SKILLS.keys():
		var jd: Dictionary = Data.JOBS[job]
		var g := Data.growth_for_levels(job, 15)
		var mp16 := int(jd["mp"]) + int(g["mp"])
		var hp16 := int(jd["hp"]) + int(g["hp"])
		var def16 := int(jd["def"]) + int(g["def"])
		var t7: Array = Data.JOB_SKILLS[job][6]
		var cost := int(t7[1])
		var regen := maxi(1, mp16 / 10)
		var wait_turns := int(ceil(float(cost - (mp16 - cost)) / float(regen))) if mp16 - cost < cost else 0
		print("TIER7 ", job, " ", t7[0], " cost=", cost, " MP16裸=", mp16, " 剩=", mp16 - cost,
			" 佔池%=", int(round(100.0 * cost / mp16)), " 回復/回合=", regen, " 再放等回合=", wait_turns,
			" HP16裸=", hp16, " 防16裸=", def16)
	# 支援脆皮：決賽敵人攻擊（基礎-10+round_idx4*10=+30）打支援裸防/HP，幾下倒；含暴擊
	for job in ["治療師", "祝福者", "詛咒師", "元素法師", "重裝"]:
		var jd2: Dictionary = Data.JOBS[job]
		var g2 := Data.growth_for_levels(job, 15)
		var hp := int(jd2["hp"]) + int(g2["hp"])
		var df := int(jd2["def"]) + int(g2["def"])
		for foe in ["狂戰", "劍士", "元素法師", "弓手"]:
			var atk := int(Data.JOBS[foe]["atk"]) - 10 + 40
			var dmg := maxi(1, atk - df)
			print("FRAGILE ", job, " HP", hp, " 防", df, " vs決賽", foe, "攻", atk, " 每下", dmg, " 幾下倒=", int(ceil(float(hp) / dmg)), " 暴擊每下=", int(dmg * 1.5))
	# 分支經驗膨脹：各輪 branch 兩場 vs 主戰/外出/訓練6人；拖延到決賽前三人才全做
	for r in range(5):
		print("BRANCH_EXP round_idx=", r, " 每場=", Data.battle_exp("branch", r), " 兩場=", Data.battle_exp("branch", r) * 2,
			" 主戰=", Data.main_exp(r), " 外出1次=", Data.outside_exp(r), " 訓練6人每人=", Data.train_exp(r, 6), " 掉落=2次8選4 行動=1")
	print("BRANCH_DELAY 三人才全拖到round4: 每人合計=", Data.battle_exp("branch", 4) * 2 * 3, " vs 各自解鎖輪做: ",
		Data.battle_exp("branch", 1) * 2 + Data.battle_exp("branch", 2) * 2 + Data.battle_exp("branch", 3) * 2)
	# 經驗總量：正常路徑（教學+5主戰+每停留4行動全外出）vs 加三分支
	var normal := Data.EXP_TUTORIAL
	for r in range(5):
		normal += Data.main_exp(r)
	for r in range(4):
		normal += Data.outside_exp(r) * 4
	print("EXP_PATH 教學+5主戰+4停留全外出(16次)=", normal, " 等級=", Data.level_from_exp(normal),
		" 再加三分支(解鎖輪)=", normal + Data.battle_exp("branch", 1) * 2 + Data.battle_exp("branch", 2) * 2 + Data.battle_exp("branch", 3) * 2)
	# 成就條件與極致編成可行性：6同系需要幾人（原團隊+招募池系別分佈）
	var branch_count := {}
	for base in Flow.ORIGINAL_TEAM:
		branch_count[Data.JOBS[base["job"]]["branch"]] = int(branch_count.get(Data.JOBS[base["job"]]["branch"], 0)) + 1
	for c in Flow.RECRUIT_POOL:
		branch_count[Data.JOBS[c["job"]]["branch"]] = int(branch_count.get(Data.JOBS[c["job"]]["branch"], 0)) + 1
	print("POOL_BRANCH 原團隊+招募池系別總數=", branch_count, " 招募池人數=", Flow.RECRUIT_POOL.size())
	var job_count := {}
	for c in Flow.RECRUIT_POOL:
		job_count[c["job"]] = int(job_count.get(c["job"], 0)) + 1
	print("POOL_JOBS 招募池職業分佈=", job_count)
	for e in Data.ACHIEVEMENT_DEFS:
		print("ACH ", e[1], " / ", e[2], " / 條件:", e[3], " / 效果:", e[4])

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	match step:
		1:
			_report()
			_setup(3, 36000) # Lv16
			# 諾亞裝七階隕石＋魔力充盈＋地形適應，看整裝技能表
			var noah := _member("諾亞")
			noah["skills"] = ["passive_mp", "passive_terrain_free", "元素法師_7", "元素法師_5", "元素法師_3", "元素法師_1"]
			scene.loadout_idx = scene.party.find(noah)
			scene.loadout_tab = "skills"
			scene._show_loadout()
			print("LOADOUT_MAGE ", _texts())
		2:
			_save("loadout-mage-lv16-v1")
			scene.loadout_tab = "items"
			scene._show_loadout()
			print("LOADOUT_ITEMS ", _texts())
		3:
			_save("loadout-items-ach-v1")
			# 決賽選人：湊6近戰（極致編成）看畫面有沒有提示
			_setup(4, 36000)
			for i in range(6):
				scene.party[i]["job"] = ["重裝", "狂戰", "劍士", "重裝", "狂戰", "劍士"][i]
				scene.party[i]["branch"] = "近戰"
			scene.deployed = scene._party_names().slice(0, 6)
			scene.actions_left = 0
			scene.recruit_done = true
			scene._show_deploy()
			print("DEPLOY_FINAL_MELEE6 ", _texts(), " composition=", Data.final_composition_achievements(scene._deployed_members()))
		4:
			_save("deploy-final-melee6-v1")
			# 戰鬥：法師選隕石、弓手天雨箭友傷預覽、泥濘格 hover
			_setup(3, 36000)
			var noah2 := _member("諾亞")
			noah2["skills"] = ["元素法師_7", "元素法師_1"]
			scene.deployed = ["洛恩", "希雅", "巴爾特", "米菈", "諾亞", "奧托"]
			scene._start_battle("main")
			print("BATTLE units=", scene.units.size(), " status=", scene.status_label.text)
		5:
			_save("battle-late-v1")
			for u in scene.units:
				if u["name"] == "諾亞":
					scene._select(u)
			print("MAGE_MENU ", scene.menu_label.text)
			for n in scene.menu_nodes:
				if n is Button:
					print("MENU_BTN ", n.text, " disabled=", n.disabled, " tip=", n.tooltip_text)
		6:
			_save("battle-mage-menu-v1")
			# 放泥濘在平地格，hover 看地形標籤講不講泥濘
			var mud_pos := Vector2i(-1, -1)
			for y in range(Rules.map_size(scene.map_rows).y):
				for x in range(Rules.map_size(scene.map_rows).x):
					var t := Rules.terrain_at(scene.map_rows, Vector2i(x, y))
					if String(t.get("name", "")) == "平地" and scene.unit_at(Vector2i(x, y)).is_empty():
						mud_pos = Vector2i(x, y)
			scene.muddy[mud_pos] = {"turns": 2}
			scene._update_hover_info(mud_pos)
			print("MUD_HOVER pos=", mud_pos, " terrain_label=", scene.terrain_label.text, " visible=", scene.terrain_label.visible)
			scene.queue_redraw()
		7:
			_save("battle-mud-hover-v1")
			# 天雨箭友傷預估：米菈裝七階，停在隊友格（中心）看預估講不講友傷
			_setup(3, 36000)
			var mila := _member("米菈")
			mila["skills"] = ["弓手_7", "弓手_1"]
			scene.deployed = ["洛恩", "希雅", "巴爾特", "米菈", "諾亞", "奧托"]
			scene._start_battle("main")
			var mila_u := {}
			var ally_u := {}
			for u in scene.units:
				if u["name"] == "米菈":
					mila_u = u
				if u["name"] == "洛恩":
					ally_u = u
			ally_u["pos"] = mila_u["pos"] + Vector2i(2, 0)
			scene._select(mila_u)
			scene._on_skill_chosen("rain_arrow")
			scene.hover_tile = ally_u["pos"]
			scene._update_hover_info(ally_u["pos"])
			print("RAIN_FRIENDLY status=", scene.status_label.text, " forecast=", scene.forecast_label.text, " terrain=", scene.terrain_label.text)
			scene.queue_redraw()
		8:
			_save("battle-rain-friendly-v1")
			return true
	return false
