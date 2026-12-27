extends SceneTree
## 截圖驗證林間隱匿＋牽制射擊：xvfb-run godot --path . --script tests/screenshot_ranger2.gd
## 產出 ranger-hide-suppression-v2.png（隱匿半透明＋牽制十字預覽，隊友黃框）
## ranger-hidden-untargetable-v2.png（隱匿敵人無紅框、可見敵人紅框）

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
			"............",
			"..F..F......",
			"............",
			".....GG.....",
			"............",
			"............",
			"............",
		]
		var ranger: Dictionary = scene.units[1]
		ranger["name"] = "遊俠"
		ranger["job"] = "遊俠"
		ranger["skills"] = ["forest_hide", "suppression_shot"]
		ranger["items"] = ["dense_fog_device"]
		ranger["pos"] = Vector2i(2, 3)
		ranger["atk"] = 100
		ranger["def"] = 30
		ranger["mp"] = 300
		ranger["max_mp"] = 300
		ranger["min_range"] = 2
		ranger["max_range"] = 3
		ranger["acted"] = false
		scene.units[0]["pos"] = Vector2i(5, 4)
		scene.units[0]["name"] = "隊友"
		scene.units[2]["pos"] = Vector2i(0, 7)
		scene.units[3]["pos"] = Vector2i(0, 8)
		var foe: Dictionary = scene.units[4]
		foe["pos"] = Vector2i(5, 3)
		foe["hp"] = 200
		foe["max_hp"] = 200
		foe["def"] = 40
		var foe2: Dictionary = scene.units[5]
		foe2["pos"] = Vector2i(5, 2)
		foe2["hp"] = 200
		foe2["max_hp"] = 200
		for i in range(6, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(10, i - 5)
		# 先施放林間隱匿，再進牽制射擊 hover 十字預覽（中心 5,3，隊友在十字下臂）
		scene._select(ranger)
		scene._ally_act(ranger, "forest_hide")
		scene._finish_presentation()
		print("HIDE active=", Rules.hidden_active(scene.map_rows, ranger), " mp=", ranger["mp"])
		ranger["acted"] = false
		ranger["mp"] = 300
		scene._select(ranger)
		scene._on_skill_chosen("suppression_shot")
		scene.hover_tile = Vector2i(5, 3)
		scene._refresh_info(ranger)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("ranger-hide-suppression-v2.png")
		# 隱匿敵人不可選：我方弓手選取，隱匿敵遊俠（森林）無紅框、可見敵人紅框
		var archer: Dictionary = scene.units[1]
		archer["name"] = "弓手"
		archer["job"] = "弓手"
		archer["skills"] = ["pin_arrow"]
		archer["items"] = []
		archer["pos"] = Vector2i(2, 3)
		archer["hidden"] = false
		archer["acted"] = false
		archer["mp"] = 240
		archer["max_mp"] = 240
		var hidden_foe: Dictionary = scene.units[4]
		hidden_foe["name"] = "敵遊俠"
		hidden_foe["job"] = "遊俠"
		hidden_foe["pos"] = Vector2i(5, 3)
		hidden_foe["hp"] = 200
		hidden_foe["mp"] = 300
		hidden_foe["max_mp"] = 300
		Rules.apply_hidden(hidden_foe)
		var visible_foe: Dictionary = scene.units[5]
		visible_foe["name"] = "敵劍士"
		visible_foe["pos"] = Vector2i(3, 2)
		visible_foe["hp"] = 200
		scene.units[0]["pos"] = Vector2i(0, 6)
		scene._select(archer)
		print("TARGETS=", scene.targets.map(func(u: Dictionary) -> String: return u["name"]), " hidden_active=", Rules.hidden_active(scene.map_rows, hidden_foe))
		scene._refresh_info(hidden_foe)
		scene._update_status("弓手：點紅框攻擊（隱匿中的敵遊俠不可選為目標）")
		scene.floaters = []
		scene.queue_redraw()
	if frames == 30:
		_save("ranger-hidden-untargetable-v2.png")
		print("SCREENSHOTS SAVED ranger2")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
