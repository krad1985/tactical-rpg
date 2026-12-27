extends SceneTree
## 截圖驗證標記＋退射＋陷阱：xvfb-run godot --path . --script tests/screenshot_ranger.gd
## 產出 ranger-mark-retreat-v2.png（標記準星＋退射落點選擇）、ranger-trap-v2.png（我方陷阱＋定身敵人）

var frames := 0
var scene: Node

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 10:
		scene._start_new_game()
		scene._start_battle("tutorial")
		scene.rng.seed = 7
		scene.map_rows = [
			"............",
			"............",
			"..FF........",
			"............",
			".....GG.....",
			"............",
			"............",
			"............",
			"............",
		]
		var ranger: Dictionary = scene.units[1]
		ranger["name"] = "遊俠"
		ranger["job"] = "遊俠"
		ranger["skills"] = ["mark", "retreat_shot", "trap"]
		ranger["items"] = ["trap_tool"]
		ranger["pos"] = Vector2i(2, 3)
		ranger["atk"] = 100
		ranger["def"] = 30
		ranger["mp"] = 300
		ranger["max_mp"] = 300
		ranger["min_range"] = 2
		ranger["max_range"] = 3
		ranger["acted"] = false
		scene.units[0]["pos"] = Vector2i(1, 5)
		scene.units[2]["pos"] = Vector2i(0, 7)
		scene.units[3]["pos"] = Vector2i(0, 8)
		var foe: Dictionary = scene.units[4]
		foe["pos"] = Vector2i(5, 3)
		foe["hp"] = 200
		foe["max_hp"] = 200
		foe["def"] = 40
		for i in range(5, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(10, i - 4)
		# 先標記敵人，再進退射第二段選擇（落點紅格）
		scene._select(ranger)
		scene._ally_act(foe, "mark")
		scene._finish_presentation()
		print("MARK foe_marked=", Rules.is_marked(foe), " ranger_mp=", ranger["mp"])
		ranger["acted"] = false
		ranger["mp"] = 300
		foe["pos"] = Vector2i(4, 3)
		scene._select(ranger)
		scene._on_skill_chosen("retreat_shot")
		scene.pending_retreat_target = foe
		scene.skill_tiles_arr = Rules.retreat_landing_tiles(scene.map_rows, ranger, foe, scene.units, scene.walls, scene.frozen)
		scene.targets = [foe]
		scene._update_status("遊俠：退射 — 點空地為退的落點（更遠離目標）；右鍵取消")
		scene._refresh_info(foe)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("ranger-mark-retreat-v2.png")
		# 陷阱：遊俠相鄰放陷阱，敵人踩上定身；再放第二個陷阱看可見標示
		var ranger2: Dictionary = scene.units[1]
		ranger2["acted"] = false
		ranger2["mp"] = 300
		ranger2["pos"] = Vector2i(2, 3)
		scene._select(ranger2)
		scene._ally_act(ranger2, "trap", Vector2i(3, 3))
		scene._finish_presentation()
		print("TRAP placed=", scene.traps)
		var foe2: Dictionary = scene.units[4]
		foe2["pos"] = Vector2i(3, 3)
		foe2["hp"] = 200
		scene._check_trap_landing(foe2)
		Rules.clear_root_fresh(scene.units, "enemy")
		print("TRAP foe_hp=", foe2["hp"], " rooted=", foe2.get("rooted_turns", 0), " traps=", scene.traps)
		ranger2["acted"] = false
		ranger2["mp"] = 300
		scene._select(ranger2)
		scene._ally_act(ranger2, "trap", Vector2i(2, 4))
		scene._finish_presentation()
		scene._select(scene.units[0])
		scene._refresh_info(foe2)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 30:
		_save("ranger-trap-v2.png")
		print("SCREENSHOTS SAVED ranger")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
