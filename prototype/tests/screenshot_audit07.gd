extends SceneTree
const Flow = preload("res://scripts/flow.gd")
## Friday 總檢第7段截圖：xvfb-run ~/workspace/tools/godot/Godot_v4.3-stable_linux.x86_64 --path . --script tests/screenshot_audit07.gd
## 訓練／外出／神殿：第一次進城鎮6人Lv2、專練1人、新人追趕、外出受傷、神殿小額／大額／多人溢出

const PREFIX := "audit07b"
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

func _payoff_table() -> void:
	for r in range(5):
		var parts: Array = []
		for c in [1, 2, 3, 4, 6, 8, 10, 12]:
			parts.append("%d人:%d(總%d)" % [c, Data.train_exp(r, c), Data.train_exp(r, c) * c])
		print("PAYOFF round", r, " main=", Data.main_exp(r), " outside=", Data.outside_exp(r),
			" outside_catchup=", Data.catchup_amount({"level": 1}, [{"level": 9}], Data.outside_exp(r)),
			" train ", " ".join(parts))
	for e in [100, 500, 1000, 1625, 3250, 6500, 10000, 20000, 36000, 50000]:
		print("TEMPLE exp=", e, " Lv", Data.level_from_exp(e), " gain=", Data.temple_gain(e),
			" loss=", e - Data.temple_gain(e), " loss%=", snappedf(float(e - Data.temple_gain(e)) / float(e) * 100.0, 0.1))
	# 神殿洗經驗：6名Lv1替補訓練（追趕）後全轉給1名主力 vs 直接專練主力／直接練6人
	var bench_party: Array = []
	for i in range(6):
		bench_party.append({"name": "替補%d" % i, "level": 1, "exp": 0})
	bench_party.append({"name": "主力", "level": 8, "exp": 11200})
	var each := Data.catchup_amount(bench_party[0], bench_party, Data.train_exp(0, 6))
	print("LAUNDER round0 train6bench_catchup_each=", each, " temple_each=", Data.temple_gain(each),
		" total_to_main=", Data.temple_gain(each) * 6, " direct_train1=", Data.train_exp(0, 1),
		" direct_train6_total=", Data.train_exp(0, 6) * 6, " outside6_total=", Data.outside_exp(0) * 6)
	var solo := Data.catchup_amount(bench_party[0], bench_party, Data.train_exp(0, 1))
	print("LAUNDER solo_catchup=", solo, " temple_gain=", Data.temple_gain(solo))

func _setup_party() -> void:
	scene._start_new_game()
	scene.party.append(Data.make_member(Flow.RECRUIT_POOL[0], true)) # 諾亞
	scene.party.append(Data.make_member(Flow.RECRUIT_POOL[2], true)) # 奧托
	scene.supply_selected = Data.GUILD_SUPPLY_ITEMS.slice(0, 4)
	Data.grant_guild_supply(scene.party, scene.inventory, scene.supply_selected)
	Data.fill_basic_accessories(scene.party, scene.inventory, scene.party)
	for m in scene.party:
		Data.gain_exp(m, Data.EXP_TUTORIAL)
	scene.deployed = []
	for m in scene.party:
		scene.deployed.append(m["name"])
	scene.round_idx = 0
	scene.actions_left = 4
	scene.town_entered = true

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	match step:
		1:
			_payoff_table()
			_setup_party()
			scene.train_selected = []
			scene._show_training()
			print("TRAIN default6 texts: ", _texts())
		2:
			_save(PREFIX + "-training6-v1.png")
			scene.train_selected = [0] # 專練洛恩1人
			scene._show_training()
			print("TRAIN solo texts: ", _texts())
		3:
			_save(PREFIX + "-training1-v1.png")
			# 城鎮招募新人Lv1加入（隊伍平均被拉低、看追趕標示與為什麼）
			scene.party.append(Data.make_member(Flow.RECRUIT_POOL[1], true)) # 芙蕾 Lv1
			scene.train_selected = [0, 1, 2, 3, 4, 5, 6]
			scene._show_training()
			print("TRAIN newcomer avg=", Data.party_avg_level(scene.party), " texts: ", _texts())
			for m in scene.party:
				print("  catchup? ", m["name"], " Lv", m["level"], " ", Data.has_catchup(m, scene.party))
		4:
			_save(PREFIX + "-training-newcomer-v1.png")
			# 外出：出戰者帶傷（上次外出留下的）、剩最後1行動
			scene.party[0]["cur_hp"] = 120
			scene.party[1]["cur_hp"] = 1
			scene.actions_left = 1
			scene._show_outside_select()
			print("OUTSIDE injured last-action texts: ", _texts())
		5:
			_save(PREFIX + "-outside-v1.png")
			# 神殿小額：來源Lv2經驗1625轉給同隊
			scene.temple_src = 4
			scene.temple_tgt = 0
			scene._show_temple()
			print("TEMPLE small texts: ", _texts())
		6:
			_save(PREFIX + "-temple-small-v1.png")
			# 神殿大額＋高階技能來源：來源Lv16裝7階、轉給Lv2，看預覽講不講技能/成長去向
			var src: Dictionary = scene.party[4]
			Data.gain_exp(src, 36000 - int(src["exp"]))
			src["skills"] = ["元素法師_1", "元素法師_7", "passive_mp"]
			print("TEMPLE src before skills=", src["skills"], " growth=", src["growth"], " stats=", Data.member_stats(src))
			scene._show_temple()
			print("TEMPLE big texts: ", _texts())
		7:
			_save(PREFIX + "-temple-big-v1.png")
			# 實際轉移後來源技能還在不在、Lv1能不能帶進戰鬥
			var gain := Data.temple_transfer(scene.party[4], scene.party[0])
			print("TEMPLE after gain=", gain, " src Lv", scene.party[4]["level"], " skills=", scene.party[4]["skills"],
				" growth=", scene.party[4]["growth"], " stats=", Data.member_stats(scene.party[4]),
				" tgt Lv", scene.party[0]["level"], " growth=", scene.party[0]["growth"])
			# 多人隊伍神殿清單溢出：補到14人
			for cand in Flow.RECRUIT_POOL:
				if scene.party.size() >= 14:
					break
				var exists := false
				for m in scene.party:
					if m["name"] == cand["name"]:
						exists = true
				if not exists:
					scene.party.append(Data.make_member(cand, true))
			scene.temple_src = -1
			scene.temple_tgt = -1
			scene._show_temple()
			print("TEMPLE 14members texts: ", _texts())
		8:
			_save(PREFIX + "-temple-14-v1.png")
			scene.train_selected = []
			for i in range(scene.party.size()):
				scene.train_selected.append(i)
			scene._show_training()
			print("TRAIN 14members texts: ", _texts())
		9:
			_save(PREFIX + "-training14-v1.png")
			print("AUDIT07 SHOTS DONE")
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
