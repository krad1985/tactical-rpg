extends SceneTree
const Flow = preload("res://scripts/flow.gd")
const Data = preload("res://scripts/data.gd")
## 城鎮介面整理驗證：xvfb-run godot --path . --script tests/screenshot_town_rework.gd -- after
## 招募頭像／城鎮主畫面／小酒館／設定／整裝技能與道具格（框線＋裝備完灰格）。

var frames := 0
var step := 0
var scene: Node
var failures := 0
var prefix := "after"

func check(cond: bool, label: String) -> void:
	if cond:
		print("PASS: ", label)
	else:
		failures += 1
		printerr("FAIL: ", label)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		prefix = args[0]
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _texts() -> String:
	var out: Array = []
	for n in scene.screen_nodes:
		if n is Label or n is Button:
			out.append(n.text)
	return "\n".join(out)

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	match step:
		1:
			scene._start_new_game()
			scene.candidates = Flow.RECRUIT_POOL.slice(0, 3)
			scene.chosen = [scene.candidates[0]["name"]]
			scene._show_recruit()
		2:
			_save("recruit")
			# 組隊進城鎮：補兩位招募者、賽程、行動次數
			for c in Flow.RECRUIT_POOL.slice(0, 2):
				scene.party.append(Data.make_member(c))
			scene.deployed = scene._party_names()
			scene.schedule = Flow.make_schedule(scene.rng)
			scene.round_idx = 0
			scene.actions_left = 4
			scene.town_entered = true
			scene.town_msg = ""
			scene._show_town()
		3:
			_save("town")
			var t := _texts()
			check("城鎮" in t, "城鎮標題存在")
			if prefix == "after":
				check("下一場" not in t and "前輩建議" not in t, "城鎮主畫面不顯示下場資料與前輩建議")
				check("小酒館" in t and "設定" in t, "城鎮有小酒館與設定入口")
				check("賽程與建議" not in t and "存檔／讀檔" not in t, "賽程與存讀檔收進設定")
				scene._show_tavern()
		4:
			if prefix == "after":
				_save("tavern")
				var t2 := _texts()
				check("小酒館" in t2, "小酒館畫面")
				check(scene.actions_left == 4, "小酒館談話不扣行動")
				scene._show_settings()
		5:
			if prefix == "after":
				_save("settings")
				var t3 := _texts()
				check("存檔／讀檔" in t3 and "賽程" in t3 and "跳過教學戰" in t3, "設定收納存讀檔／賽程／跳過教學戰")
				# 城鎮招募候選頭像
				scene.town_candidate = Flow.RECRUIT_POOL[3]
				scene.recruit_done = false
				scene._show_town_recruit()
		6:
			if prefix == "after":
				_save("town-recruit")
				scene.town_candidate = {}
			# 整裝：洛恩技能表（2階跨系應灰）＋道具表（持有全被裝備應灰）
			scene.loadout_idx = 0
			scene.loadout_tab = "skills"
			scene._show_loadout()
		7:
			_save("loadout-skills")
			scene.loadout_tab = "items"
			scene._show_loadout()
		8:
			_save("loadout-items")
			print("TOWN REWORK SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/town-rework-" + prefix + "-" + name + "-v2.png")
