extends SceneTree
## 三項試玩回饋修復檢查：版本提示按鈕／演出隱藏道具格／被動無序集合
## xvfb-run godot --path . --script tests/screenshot_fix3_v1.gd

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

func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("../screenshots/" + name)
	print("saved ", name)

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 10:
		scene._start_new_game()
		scene._toggle_candidate(scene.candidates[0]["name"])
		scene._toggle_candidate(scene.candidates[1]["name"])
		scene._confirm_recruit()
		scene._show_town()
		# 整裝：主動先佔格，再點被動直接裝（不需先移除主動）
		scene.loadout_tab = "skills"
		scene._show_loadout()
		var before: int = scene.party[0]["skills"].size()
		scene._handle_icon_click({"type": "passive", "id": "passive_atk", "label": "攻擊強化"})
		check("passive_atk" in scene.party[0]["skills"] and scene.party[0]["skills"].size() == before + 1, "主動已佔格時被動點選直接裝上")
		check(scene.party[0]["skills"][0] == "passive_atk", "顯示被動自動排前")
		scene._handle_icon_click({"type": "passive", "id": "passive_atk", "label": "攻擊強化"})
		check("passive_atk" not in scene.party[0]["skills"], "再點被動直接卸下")
		scene._handle_icon_click({"type": "passive", "id": "passive_atk", "label": "攻擊強化"})
		# 版本提示按鈕（模擬查到新版）
		var upd: Node = root.get_node_or_null("Updater")
		check(upd != null and upd.update_btn != null, "版本檢查按鈕存在")
		if upd != null:
			upd.update_btn.text = "新版 v9.9.9 點此下載"
			upd.update_btn.visible = true
			check(upd.release_url.begins_with("https://github.com/"), "下載連結指向 GitHub")
	if frames == 25:
		_save("fix3-loadout-passive-v1.png")
		# 進教學戰，選我方單位顯示道具格，再進演出應隱藏
		scene._start_battle("tutorial")
	if frames == 40:
		var ally: Dictionary = {}
		for u in scene.units:
			if u["team"] == "ally":
				ally = u
				break
		scene._select(ally)
		check(not scene.battle_item_nodes.is_empty() and scene.battle_item_nodes[0].visible, "戰鬥中道具格顯示")
		var foe: Dictionary = {}
		for u in scene.units:
			if u["team"] == "enemy":
				foe = u
				break
		scene._ally_act(foe, "")
		check(scene.state == "presentation", "進入橫向演出")
		var all_hidden := true
		for n in scene.battle_item_nodes:
			if n.visible:
				all_hidden = false
		check(all_hidden, "演出時道具格隱藏")
	if frames == 55:
		_save("fix3-presentation-noitems-v1.png")
		scene._finish_presentation()
		var any_visible := false
		for n in scene.battle_item_nodes:
			if n.visible:
				any_visible = true
		check(any_visible or scene.battle_item_nodes.is_empty(), "演出結束道具格恢復")
		print("failures=", failures)
		return true
	return false
