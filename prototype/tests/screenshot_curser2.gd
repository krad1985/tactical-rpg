extends SceneTree
## 截圖驗證封魔／衰弱領域：xvfb-run godot --path . --script tests/screenshot_curser2.gd
## 產出 curser-decay-v2.png（衰弱3×3預覽、敵紅框隊友黃框、已鋪領域與封魔標籤）、
## curser-silence-v2.png（被封魔我方技能選單變灰、資訊顯示封魔）

var frames := 0
var scene: Node
var curser: Dictionary
var foe: Dictionary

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
			"............",
			"............",
			".....GG.....",
			"............",
			"............",
			"............",
		]
		curser = scene.units[3]
		curser["name"] = "維拉"
		curser["job"] = "詛咒師"
		curser["skills"] = ["silence", "decay_field"]
		curser["items"] = ["curse_talisman", "cloth"]
		curser["pos"] = Vector2i(2, 3)
		curser["hp"] = 200
		curser["max_hp"] = 200
		curser["mp"] = 800
		curser["max_mp"] = 800
		curser["acted"] = false
		# 衰弱中心 (5,3)：敵人在中心與上格、隊友在左格（不受影響）
		foe = scene.units[4]
		foe["name"] = "敵治療"
		foe["pos"] = Vector2i(5, 3)
		foe["hp"] = 240
		foe["max_hp"] = 300
		scene.units[5]["pos"] = Vector2i(5, 2)
		scene.units[0]["pos"] = Vector2i(4, 3)
		scene.units[1]["pos"] = Vector2i(1, 5)
		scene.units[2]["pos"] = Vector2i(0, 7)
		for i in range(6, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(10, i - 5)
		# 已鋪好的衰弱領域（左下）＋敵治療被封魔標籤
		for p in Rules.decay_area_tiles(scene.map_rows, Vector2i(2, 6)):
			scene.decay_zones[p] = {"ally": {"turns": 2, "amount": 4}}
		Rules.apply_silence(foe)
		scene._select(curser)
		scene._on_skill_chosen("decay_field")
		scene.hover_tile = Vector2i(5, 3)
		print("DECAY centers=", scene.skill_tiles_arr.size(), " foes=", Rules.decay_field_units(scene.map_rows, curser, scene.units, Vector2i(5, 3)).map(func(u: Dictionary) -> String: return u["name"]))
		scene._refresh_info(foe)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("curser-decay-v2.png")
	if frames == 25:
		# 我方維拉被封魔：技能選單變灰、普通攻擊可用
		Rules.apply_silence(curser)
		scene._select(curser)
		print("SILENCE can_use=", Rules.can_use_skill(curser, "silence"), " menu_disabled=", scene.menu_nodes.map(func(n: Node) -> bool: return n.disabled if n is Button else false))
		scene._refresh_info(curser)
		scene.queue_redraw()
	if frames == 35:
		_save("curser-silence-v2.png")
		print("SCREENSHOTS SAVED curser2")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
