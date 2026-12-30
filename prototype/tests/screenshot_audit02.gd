extends SceneTree
const Flow = preload("res://scripts/flow.gd")
const Rules = preload("res://scripts/rules.gd")
## Friday 總檢第2段截圖：xvfb-run godot --path . --script tests/screenshot_audit02.gd
## 教學戰：進場／選人／移動／還原／弓手與治療師範圍／技能／說明面板／敵方資訊／攻擊預覽缺口

const PREFIX := "audit02b"
var frames := 0
var step := 0
var scene: Node

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _unit(nm: String) -> Dictionary:
	for u in scene.units:
		if u["name"] == nm:
			return u
	return {}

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
			for m in scene.party:
				print("PARTY ", m["name"], " ", m["job"], " Lv", m["level"], " skills=", m["skills"], " items=", m["items"])
			scene._show_battle_intro()
		2:
			_save(PREFIX + "-intro-v1.png")
			scene._start_battle("tutorial")
			for u in scene.units:
				print("UNIT ", u["name"], " ", u["job"], " ", u["team"], " pos=", u["pos"], " HP=", u["hp"], "/", u["max_hp"], " MP=", u["mp"], "/", u["max_mp"], " atk=", u["atk"], " def=", u["def"], " move=", u["move"], " range=", u["min_range"], "-", u["max_range"], " skills=", u["skills"])
			print("MAP ", scene.map_rows)
		3:
			_save(PREFIX + "-start-v1.png")
			scene._select(_unit("洛恩"))
			print("LORN reachable=", scene.reachable.size(), " targets=", scene.targets.size(), " status=", scene.status_label.text)
		4:
			_save(PREFIX + "-select-lorn-v1.png")
			# 走到藍格邊緣（往敵方方向最遠可達格）
			var best := Vector2i(-1, -1)
			for p in scene.reachable.keys():
				if p.x > best.x:
					best = p
			print("LORN move to ", best, " terrain=", Rules.terrain_at(scene.map_rows, best))
			scene._move_selected(best)
			print("AFTER MOVE status=", scene.status_label.text, " targets=", scene.targets.size())
		5:
			_save(PREFIX + "-moved-v1.png")
			scene._cancel_or_undo()
			print("AFTER UNDO pos=", _unit("洛恩")["pos"], " status=", scene.status_label.text)
			scene._select(_unit("米菈"))
			print("MIRA reachable=", scene.reachable.size(), " targets=", scene.targets.size(), " status=", scene.status_label.text)
		6:
			_save(PREFIX + "-select-mira-v1.png")
			scene._select(_unit("希雅"))
			print("SHIA targets(full HP)=", scene.targets.size(), " status=", scene.status_label.text, " info=", scene.info_label.text.replace("\n", " | "))
		7:
			_save(PREFIX + "-select-shia-v1.png")
			scene._select(_unit("諾亞"))
			print("NOAH skills=", _unit("諾亞")["skills"], " MP=", _unit("諾亞")["mp"])
			if not _unit("諾亞")["skills"].is_empty():
				scene._on_skill_chosen(_unit("諾亞")["skills"][0])
			print("SKILL status=", scene.status_label.text)
		8:
			_save(PREFIX + "-skill-noah-v1.png")
			scene.help_panel.visible = true
			scene.help_btn.text = "收合"
		9:
			_save(PREFIX + "-help-v1.png")
			scene.help_panel.visible = false
			scene.help_btn.text = "說明"
			scene._cancel_or_undo()
			scene._deselect()
			scene._refresh_info(_unit("雷蒙"))
			print("RAYMOND info=", scene.info_label.text.replace("\n", " | "))
		10:
			_save(PREFIX + "-enemy-info-v1.png")
			# 攻擊預覽缺口：把洛恩放到雷蒙相鄰格、滑鼠停在雷蒙身上，看畫面有沒有預估傷害
			_unit("洛恩")["pos"] = Vector2i(9, 4)
			scene._select(_unit("洛恩"))
			scene.hover_tile = Vector2i(10, 4)
			scene._update_hover_info(scene.hover_tile)
			print("FORECAST ", scene.forecast_label.text, " | TERRAIN ", scene.terrain_label.text)
			scene.queue_redraw()
			print("ATTACK targets=", scene.targets.size(), " dmg_if_hit=", Rules.damage(scene.map_rows, _unit("洛恩"), _unit("雷蒙"), scene.walls, scene.decay_zones, scene.scorched), " raymond_hp=", _unit("雷蒙")["hp"], " crit=", Rules.crit_rate(_unit("洛恩")), "%")
			print("MP regen per turn Lorn=", int(_unit("洛恩")["max_mp"] * 0.1), " Noah=", int(_unit("諾亞")["max_mp"] * 0.1))
		11:
			_save(PREFIX + "-attack-hover-v1.png")
			scene._deselect()
			scene._on_end_turn()
			print("ENDTURN ARM status=", scene.status_label.text, " state=", scene.state)
			scene._restart_battle()
			print("RESTART ARM status=", scene.status_label.text)
			# 治療預估：希雅旁邊受傷隊友
			_unit("洛恩")["hp"] = 100
			_unit("洛恩")["pos"] = Vector2i(1, 3)
			scene._select(_unit("希雅"))
			scene.hover_tile = Vector2i(1, 3)
			scene._update_hover_info(scene.hover_tile)
			print("HEAL FORECAST ", scene.forecast_label.text)
			scene.hover_tile = Vector2i(2, 1)
			scene._update_hover_info(scene.hover_tile)
			print("FOREST TERRAIN ", scene.terrain_label.text)
			print("AUDIT02 SHOTS DONE")
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
