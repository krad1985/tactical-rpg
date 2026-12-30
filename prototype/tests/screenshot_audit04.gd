extends SceneTree
const Flow = preload("res://scripts/flow.gd")
## Friday 總檢第4段截圖：xvfb-run godot --path . --script tests/screenshot_audit04.gd
## 城鎮行動：第一次進城鎮（教學戰後6人Lv2、行動4）逐一開每個選項＋第2次停留奧蘭多地點拜訪＋行動用完

const PREFIX := "audit04b"
var frames := 0
var step := 0
var scene: Node

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _buttons() -> String:
	var out: Array = []
	for n in scene.screen_nodes:
		if n is Button:
			out.append(n.text + ("[灰]" if n.disabled else ""))
	return " | ".join(out)

func _labels() -> String:
	var out: Array = []
	for n in scene.screen_nodes:
		if n is Label:
			out.append(n.text.replace("\n", " / "))
	return " || ".join(out)

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	match step:
		1:
			scene._start_new_game()
			scene.party.append(Data.make_member(Flow.RECRUIT_POOL[0], true)) # 諾亞
			scene.party.append(Data.make_member(Flow.RECRUIT_POOL[2], true)) # 奧托
			scene.supply_selected = Data.GUILD_SUPPLY_ITEMS.slice(0, 4)
			Data.grant_guild_supply(scene.party, scene.inventory, scene.supply_selected)
			Data.fill_basic_accessories(scene.party, scene.inventory, scene.party)
			for m in scene.party:
				Data.gain_exp(m, Data.EXP_TUTORIAL) # 教學戰經驗
			scene.rng.seed = 20261230
			scene.schedule = Flow.make_schedule(scene.rng)
			scene.deployed = []
			for m in scene.party:
				scene.deployed.append(m["name"])
			scene.town_msg = "戰鬥勝利，出場者經驗 +1625。升級：洛恩、巴爾特、米菈、希雅、諾亞、奧托"
			print("SCHEDULE ", scene.schedule)
			print("PAYOFF train pool=", Data.train_pool_exp(0), " per count: 1=", Data.train_exp(0, 1), " 2=", Data.train_exp(0, 2), " 3=", Data.train_exp(0, 3), " 4=", Data.train_exp(0, 4), " 5=", Data.train_exp(0, 5), " 6=", Data.train_exp(0, 6), " 7=", Data.train_exp(0, 7))
			print("PAYOFF outside exp=", Data.outside_exp(0), " main exp=", Data.main_exp(0), " drops 8choose4, temple gain from1625=", Data.temple_gain(1625))
			scene._show_town()
			print("TOWN1 buttons: ", _buttons())
			print("TOWN1 labels: ", _labels())
		2:
			_save(PREFIX + "-town1-v1.png")
			scene._show_town_recruit()
			print("RECRUIT buttons: ", _buttons(), " labels: ", _labels())
		3:
			_save(PREFIX + "-recruit-branch-v1.png")
			scene.town_candidate = Flow.RECRUIT_POOL[4] # 賽恩 近戰
			scene._show_town_recruit()
			print("CANDIDATE labels: ", _labels(), " buttons: ", _buttons())
		4:
			_save(PREFIX + "-recruit-candidate-v1.png")
			scene.town_candidate = {}
			scene._show_temple()
			print("TEMPLE empty labels: ", _labels())
		5:
			_save(PREFIX + "-temple-v1.png")
			scene.temple_src = 0
			scene.temple_tgt = 1
			scene._show_temple()
			print("TEMPLE preview labels: ", _labels(), " buttons: ", _buttons())
		6:
			_save(PREFIX + "-temple-preview-v1.png")
			scene.temple_src = -1
			scene.temple_tgt = -1
			scene._show_training()
			print("TRAINING labels: ", _labels(), " buttons: ", _buttons())
		7:
			_save(PREFIX + "-training-v1.png")
			scene._show_outside_select()
			print("OUTSIDE labels: ", _labels(), " buttons: ", _buttons())
		8:
			_save(PREFIX + "-outside-v1.png")
			scene._show_tavern()
			print("TAVERN labels: ", _labels(), " buttons: ", _buttons())
		9:
			_save(PREFIX + "-tavern-v1.png")
			scene._show_class_change()
			print("CLASS labels: ", _labels(), " buttons: ", _buttons())
		10:
			_save(PREFIX + "-classchange-v1.png")
			# 第2次停留（第1輪主戰後）：奧蘭多可拜訪
			scene.round_idx = 1
			scene.actions_left = 4
			scene.recruit_done = false
			scene.town_msg = "戰鬥勝利，出場者經驗 +3250。新一輪停留，行動重置。"
			scene._show_town()
			print("TOWN2 buttons: ", _buttons())
			print("TOWN2 labels: ", _labels())
		11:
			_save(PREFIX + "-town2-orlando-v1.png")
			scene._show_side_places()
			print("SIDEPLACES labels: ", _labels(), " buttons: ", _buttons())
		12:
			_save(PREFIX + "-sideplaces-v1.png")
			scene._show_side_invite("orlando")
			print("SIDEINVITE labels: ", _labels(), " buttons: ", _buttons())
		13:
			_save(PREFIX + "-sideinvite-v1.png")
			scene._show_tavern()
			print("TAVERN2 labels: ", _labels(), " buttons: ", _buttons())
		14:
			_save(PREFIX + "-tavern2-v1.png")
			# 行動用完＋已招募：還能做什麼、出發還在不在
			scene.actions_left = 0
			scene.recruit_done = true
			scene.town_msg = ""
			scene._show_town()
			print("TOWN0 buttons: ", _buttons())
		15:
			_save(PREFIX + "-town-actions0-v1.png")
			# 出發選人畫面（行動還剩4時誤按出發會看到什麼）
			scene.actions_left = 4
			scene.recruit_done = false
			scene._show_deploy()
			print("DEPLOY labels: ", _labels(), " buttons: ", _buttons())
		16:
			_save(PREFIX + "-deploy-v1.png")
			scene.deploy_armed = true
			scene._show_deploy()
			print("DEPLOY-ARMED buttons: ", _buttons())
		17:
			_save(PREFIX + "-deploy-armed-v1.png")
			print("AUDIT04 SHOTS DONE")
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
