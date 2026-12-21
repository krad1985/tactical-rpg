extends SceneTree
## 特殊人才流程模擬＋截圖：xvfb-run godot --path . --script tests/screenshot_special_talents.gd

var frames := 0
var step := 0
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

func _press(text: String) -> bool:
	for n in scene.screen_nodes:
		if n is Button and n.text == text and not n.disabled:
			n.pressed.emit()
			return true
	return false

func _skip_dialogue() -> void:
	var guard := 0
	while scene.screen == "dialogue" and guard < 20:
		scene._skip_dialogue_scene()
		guard += 1

func _member(nm: String) -> Dictionary:
	for m in scene.party:
		if m["name"] == nm:
			return m
	return {}

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	match step:
		1:
			# 直接組一支城鎮中的隊伍（第2輪後：奧蘭多、艾莉絲可拜訪，薇爾丹蒂未解鎖）
			scene._start_new_game()
			_skip_dialogue()
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._toggle_candidate(scene.candidates[1]["name"])
			scene._confirm_recruit()
			_skip_dialogue()
			scene.party_name_input.text = "疾風"
			scene._confirm_party_name()
			_skip_dialogue()
			scene.schedule = Flow.make_schedule(scene.rng)
			scene.round_idx = 2
			scene.actions_left = 4
			scene.town_entered = true
			scene._show_town()
			var places: Array = []
			for t in scene._available_talents():
				places.append(t["place"])
			check(places == ["小酒館", "旅店"], "第2輪後可拜訪小酒館與旅店、洞窟未解鎖")
			check(_press("地點拜訪（行動 -1）"), "城鎮地點拜訪按鈕")
			check(scene.screen == "side_places", "地點拜訪選單")
		2:
			_save("special-places-v1.png")
			check(_press("旅店（行動 -1）"), "旅店按鈕")
			check(scene.screen == "dialogue" and scene.dialogue_current_id == "28_a", "艾莉絲支線先播後巷")
		3:
			_save("special-alice-dialogue-v1.png")
			_skip_dialogue()
			check(scene.screen == "side" and _press("邀請加入"), "艾莉絲邀請加入按鈕")
			check(scene.screen == "dialogue" and scene.dialogue_current_id == "28_b", "艾莉絲加入後播旅店桌邊")
			var alice := _member("艾莉絲")
			check(not alice.is_empty() and alice["job"] == "聖女" and int(alice["level"]) == 3, "艾莉絲以聖女加入隊伍")
			check(scene.actions_left == 3, "地點拜訪扣一次行動")
			_skip_dialogue()
			check(scene.screen == "town", "艾莉絲台詞後回城鎮")
			# 整裝畫面：聖女 12 格
			scene.loadout_idx = scene.party.size() - 1
			scene._show_loadout()
			check(scene.slot_rects.size() == 12, "聖女整裝顯示12格")
		4:
			_save("special-alice-loadout-v1.png")
			# 薇爾丹蒂：第3輪後解鎖
			scene.round_idx = 3
			scene._show_town()
			check(_press("地點拜訪（行動 -1）"), "再次地點拜訪")
			check(_press("洞窟深處（行動 -1）"), "洞窟深處按鈕")
			check(scene.screen == "dialogue" and scene.dialogue_current_id == "30_a", "薇爾丹蒂支線先播蘑菇湯邊")
			_skip_dialogue()
			check(scene.screen == "side" and _press("邀請加入"), "薇爾丹蒂邀請加入按鈕")
			check(scene.screen == "dialogue" and scene.dialogue_current_id == "30_b", "薇爾丹蒂加入後播湯好了")
			var verd := _member("薇爾丹蒂")
			check(not verd.is_empty() and verd["job"] == "大魔導" and "元素法師_3" in verd["skills"], "薇爾丹蒂以大魔導加入並自帶雷鏈")
			_skip_dialogue()
			# 奧蘭多照舊可招，職業改劍聖
			scene._show_side("orlando")
			check(scene.dialogue_current_id == "29_a", "奧蘭多支線照舊觸發")
			_skip_dialogue()
			check(_press("邀請加入"), "奧蘭多邀請加入")
			var orl := _member("奧蘭多")
			check(not orl.is_empty() and orl["job"] == "劍聖", "奧蘭多以劍聖加入")
			_skip_dialogue()
			check(scene._available_talents().is_empty(), "三位招滿後地點拜訪消失")
		5:
			# 存檔讀檔：特殊人才與12格不遺失、不重複招募
			var state: Dictionary = scene._state_dict()
			check(bool(state["side_done_map"].get("alice", false)) and bool(state["side_done_map"].get("verdandi", false)), "存檔含特殊人才完成旗標")
			scene._apply_state(state)
			check(not _member("艾莉絲").is_empty() and not _member("薇爾丹蒂").is_empty(), "讀檔後特殊人才仍在隊伍")
			check(scene._available_talents().is_empty(), "讀檔後不重複招募")
			# 舊存檔相容：只有 side_done、奧蘭多舊職業劍士
			var old_state: Dictionary = state.duplicate(true)
			old_state.erase("side_done_map")
			for m in old_state["party"]:
				if m["name"] == "奧蘭多":
					m["job"] = "劍士"
			scene._apply_state(old_state)
			check(bool(scene.side_done_map.get("alice", false)), "舊存檔由隊伍名單推回完成旗標")
			scene.loadout_idx = scene.party.size() - 1
			scene._show_loadout()
		6:
			_save("special-orlando-loadout-v1.png")
			print("SPECIAL TALENTS FLOW DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
