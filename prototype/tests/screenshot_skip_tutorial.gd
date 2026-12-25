extends SceneTree
## 新周回跳過教學戰流程檢查：xvfb-run godot --path . --script tests/screenshot_skip_tutorial.gd

var frames := 0
var scene: Node
var failures := 0
var orig_setting := true

func check(cond: bool, label: String) -> void:
	if cond:
		print("PASS: ", label)
	else:
		failures += 1
		printerr("FAIL: ", label)

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _finish_dialogue() -> void:
	var guard := 0
	while scene.screen in ["dialogue", "party_name"] and guard < 20:
		if scene.screen == "party_name":
			scene.party_name_input.text = ""
			scene._confirm_party_name()
		else:
			scene._skip_dialogue_scene()
		guard += 1

func _recruit_two() -> void:
	_finish_dialogue()
	scene._toggle_candidate(scene.candidates[0]["name"])
	scene._toggle_candidate(scene.candidates[1]["name"])
	scene._confirm_recruit()
	# 公會補給8選4：選滿4件確認後才進取名對話
	for i in range(4):
		scene._toggle_supply(scene.supply_choices[i])
	scene._confirm_supply()
	_finish_dialogue()

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 10:
		orig_setting = scene.skip_tutorial_ng
		scene.skip_tutorial_ng = true
		scene._show_title()
	if frames == 20:
		_save("skip-tutorial-title-v2.png")
		# 第一周回：設定開也照常進教學戰介紹
		scene._start_new_game(0)
		_recruit_two()
		check(scene.screen == "battle_intro", "第一周回不跳過教學戰")
		check(int(scene.party[0]["exp"]) == 0, "第一周回未預發教學戰經驗")
		# 第2周回設定開：招募後跳過教學戰，經驗照發、進掉落選擇
		scene._start_new_game(1)
		_recruit_two()
		check(scene.screen == "drops", "新周回跳過教學戰進掉落選擇")
		check(scene.party.size() == 6, "跳過時隊伍6人")
		var all_exp := true
		for m in scene.party:
			if int(m["exp"]) != 1625 or int(m["level"]) != 2:
				all_exp = false
		check(all_exp, "跳過教學戰6人經驗+1625升2級")
		check(scene.drop_choices.size() == 8 and scene.drop_picks == 4, "跳過教學戰掉落8選4")
		check(scene.drop_next == "schedule", "領完掉落前往賽程公告")
	if frames == 35:
		_save("skip-tutorial-drops-v2.png")
		for i in range(4):
			scene._toggle_drop(scene.drop_choices[i])
		scene._confirm_drops()
		check(scene.screen == "schedule", "領完掉落進賽程公告")
		check(scene.inventory.size() >= 5, "掉落道具已入庫")
		# 第2周回設定關：照常打教學戰
		scene.skip_tutorial_ng = false
		scene._start_new_game(1)
		_recruit_two()
		check(scene.screen == "battle_intro", "新周回設定關照常教學戰")
		# 設定切換會存檔並可讀回
		scene._toggle_skip_tutorial(func() -> void: pass)
		check(scene.skip_tutorial_ng == true, "設定切換開")
		scene.skip_tutorial_ng = false
		scene._load_settings()
		check(scene.skip_tutorial_ng == true, "設定存檔讀回")
		# 還原使用者原本設定
		scene.skip_tutorial_ng = orig_setting
		scene._save_settings()
		print("SKIP TUTORIAL DONE failures=", failures)
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir.path_join(name))
	print("saved ", name)
