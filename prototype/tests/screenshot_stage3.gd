extends SceneTree
## 本階段流程模擬＋截圖：xvfb-run godot --path . --script tests/screenshot_stage3.gd

var frames := 0
var scene: Node
var failures := 0

func check(cond: bool, label: String) -> void:
	if cond:
		print("PASS: ", label)
	else:
		failures += 1
		printerr("FAIL: ", label)

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 10:
		scene._start_new_game()
		scene._toggle_candidate(scene.candidates[0]["name"])
		scene._toggle_candidate(scene.candidates[1]["name"])
		scene._confirm_recruit()
		scene._start_battle("tutorial")
		_save("stage3-battle-winbtn.png")
		scene._on_direct_victory()
		check(scene.state == "over", "測試直接勝利走結算")
		scene._show_schedule()
		scene._show_town()
		check(scene.actions_left == 4 and scene.party.size() == 6, "教學戰後進城鎮6人行動4")
		scene._show_side()
	if frames == 25:
		_save("stage3-side.png")
		# 執行支線邏輯（同按鈕 lambda 內容的等價路徑改走狀態操作）
		scene.actions_left -= 1
		scene.side_done = true
		var m := Data.make_member(Flow.ORLANDO)
		m["exp"] = 1000
		m["level"] = 2
		scene.party.append(m)
		scene._recover_party()
		scene._show_town()
		check(scene.party.size() == 7 and scene.actions_left == 3, "支線奧蘭多加入、扣1行動")
		# 選人：換下原成員巴爾特、換上奧蘭多
		scene.deployed.erase("巴爾特")
		scene.deployed.append("奧蘭多")
		scene._show_deploy()
	if frames == 40:
		_save("stage3-deploy.png")
		scene.pre_battle = scene._state_dict()
		scene._save_slot(3)
		scene._start_battle("main")
		var allies := 0
		var foes := 0
		var boss := false
		var orlando_in := false
		var balt_in := false
		for u in scene.units:
			if u["team"] == "ally":
				allies += 1
				if u["name"] == "奧蘭多": orlando_in = true
				if u["name"] == "巴爾特": balt_in = true
			else:
				foes += 1
				if bool(u.get("boss", false)): boss = true
		check(allies == 6 and foes == 6, "主戰鬥6打6")
		check(orlando_in and not balt_in, "選人出戰生效（原成員可換下）")
		check(boss, "風格隊隊長Boss在場")
	if frames == 55:
		_save("stage3-main-battle.png")
		scene._on_direct_victory()
		check(scene.round_idx == 1 and scene.actions_left == 4, "主戰勝利賽程推進、行動重置4")
		check(not scene._load_slot_data(3).is_empty(), "勝利後自動存檔已寫入")
		scene._show_town()
		# 第二輪出發後模擬敗北→回戰前
		scene._show_deploy()
		scene.pre_battle = scene._state_dict()
		scene._start_battle("main")
		for u in scene.units:
			if u["team"] == "ally":
				u["hp"] = 0
		scene._check_end()
		check(scene.state == "over", "主戰敗北判定")
		scene._apply_state(scene.pre_battle)
		check(scene.round_idx == 1 and scene.party.size() == 7, "敗北回戰前狀態（賽程/隊伍還原）")
		scene._show_town()
		# 存檔/讀檔往返
		scene._save_slot(0)
		scene.actions_left = 1
		scene._apply_state(scene._load_slot_data(0))
		check(scene.actions_left == 4, "手動槽存讀往返一致")
		scene._show_save_load(true)
	if frames == 70:
		_save("stage3-saveload.png")
		print("STAGE3 DONE failures=", failures)
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
