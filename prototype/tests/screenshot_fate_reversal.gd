extends SceneTree
## 截圖驗證命運逆轉：xvfb-run godot --path . --script tests/screenshot_fate_reversal.gd
## 產出 fate-reversal-range-v2.png（射程1-4紅格、有增益敵人紅框、無增益敵人不框）、
## fate-reversal-applied-v2.png（增益轉減益後資訊顯示攻-3／移動-2／防-4、護盾消失）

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
			".....FF.....",
			".....FF.....",
			".....GG.....",
			"............",
			"............",
			"............",
		]
		curser = scene.units[3]
		curser["name"] = "希雅"
		curser["job"] = "詛咒師"
		curser["skills"] = ["fate_reversal"]
		curser["items"] = []
		curser["pos"] = Vector2i(3, 4)
		curser["hp"] = 200
		curser["max_hp"] = 200
		curser["mp"] = 1000
		curser["max_mp"] = 1000
		curser["acted"] = false
		# 受英雄史詩全套增益＋護盾的敵人（射程內4格）
		foe = scene.units[4]
		foe["name"] = "敵甲"
		foe["pos"] = Vector2i(6, 4)
		foe["hp"] = 260
		foe["max_hp"] = 300
		Rules.apply_buff(foe, "atk", Rules.EPIC_ATK, 2)
		Rules.apply_buff(foe, "def", Rules.EPIC_DEF, 2)
		Rules.apply_buff(foe, "move", Rules.EPIC_MOVE, 2)
		foe["shield_turns"] = 2
		# 無增益敵人（射程內但不可選）、只有護盾的敵人（可選）
		scene.units[5]["pos"] = Vector2i(4, 2)
		scene.units[0]["pos"] = Vector2i(1, 5)
		scene.units[1]["pos"] = Vector2i(0, 7)
		scene.units[2]["pos"] = Vector2i(0, 1)
		for i in range(6, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(10, i - 5)
		scene.units[6]["shield_turns"] = 2
		scene._select(curser)
		scene._on_skill_chosen("fate_reversal")
		print("FATE tiles=", scene.skill_tiles_arr.size(), " targets=", scene.targets.map(func(u: Dictionary) -> String: return u["name"]))
		scene._refresh_info(foe)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("fate-reversal-range-v2.png")
	if frames == 25:
		# 施放後：增益轉減益、護盾消失，資訊顯示減益
		Rules.apply_skill(scene.map_rows, curser, foe, scene.units, "fate_reversal", null, 0)
		print("FATE applied atk_down=", Rules.atk_down_amount(foe), " def_down=", Rules.def_down_amount(foe), " slow=", Rules.slow_amount(foe), " shield=", Rules.has_shield(foe), " mp=", curser["mp"])
		scene._select(curser)
		scene._refresh_info(foe)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 35:
		_save("fate-reversal-applied-v2.png")
		print("SCREENSHOTS SAVED fate_reversal")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
