extends SceneTree
## 截圖驗證弱化／緩速咒／毒霧：xvfb-run godot --path . --script tests/screenshot_curser.gd
## 產出 curser-poison-v2.png（毒霧十字預覽、敵紅框隊友黃框、減益標籤）、
## curser-weaken-v2.png（弱化目標紅框＋資訊顯示攻擊下降／中毒／緩速）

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
		curser["skills"] = ["weaken", "slow_curse", "poison_fog"]
		curser["items"] = ["curse_talisman", "cloth"]
		curser["pos"] = Vector2i(2, 3)
		curser["hp"] = 200
		curser["max_hp"] = 200
		curser["mp"] = 360
		curser["max_mp"] = 360
		curser["acted"] = false
		# 十字中心 (4,3)：敵人在中心與上臂、隊友在左臂（不受影響）、斜格敵人不波及
		foe = scene.units[4]
		foe["name"] = "敵劍士"
		foe["pos"] = Vector2i(4, 3)
		foe["hp"] = 240
		foe["max_hp"] = 300
		scene.units[5]["pos"] = Vector2i(4, 2)
		scene.units[0]["pos"] = Vector2i(3, 3)
		scene.units[6]["pos"] = Vector2i(5, 2)
		scene.units[1]["pos"] = Vector2i(1, 5)
		scene.units[2]["pos"] = Vector2i(0, 7)
		for i in range(7, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(10, i - 6)
		# 已中減益的標籤（攻-3／速-2／毒3）
		Rules.apply_atk_down(foe)
		Rules.apply_slow(foe, 2, 2)
		Rules.apply_poison(foe)
		Rules.apply_poison(scene.units[5])
		scene._select(curser)
		scene._on_skill_chosen("poison_fog")
		scene.hover_tile = Vector2i(4, 3)
		print("POISON centers=", scene.skill_tiles_arr.size(), " cross_foes=", Rules.poison_fog_units(scene.map_rows, curser, scene.units, Vector2i(4, 3)).map(func(u: Dictionary) -> String: return u["name"]))
		scene._refresh_info(foe)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("curser-poison-v2.png")
	if frames == 25:
		scene._on_skill_chosen("weaken")
		print("WEAKEN targets=", scene.targets.map(func(u: Dictionary) -> String: return u["name"]))
		scene._refresh_info(foe)
		scene.queue_redraw()
	if frames == 35:
		_save("curser-weaken-v2.png")
		print("SCREENSHOTS SAVED curser")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
