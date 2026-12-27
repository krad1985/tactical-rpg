extends SceneTree
## 截圖驗證淨化＋庇護：xvfb-run godot --path . --script tests/screenshot_healer.gd
## 產出 healer-purify-shield-v2.png（淨化範圍紅格＋負面隊友紅框＋護盾青圈「盾2」＋資訊護盾狀態）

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
			"............",
			".....GG.....",
			"............",
			"............",
			"............",
			"............",
		]
		var healer: Dictionary = scene.units[3]
		healer["name"] = "希雅"
		healer["job"] = "治療師"
		healer["skills"] = ["purify", "sanctuary", "heal"]
		healer["items"] = ["purify_talisman", "cloth"]
		healer["pos"] = Vector2i(2, 3)
		healer["hp"] = 200
		healer["max_hp"] = 200
		healer["mp"] = 400
		healer["max_mp"] = 400
		healer["acted"] = false
		# 負面隊友：定身＋緩速＋標記（淨化目標紅框）
		var debuffed: Dictionary = scene.units[0]
		debuffed["name"] = "洛恩"
		debuffed["pos"] = Vector2i(3, 3)
		debuffed["hp"] = 140
		debuffed["rooted_turns"] = 1
		debuffed["rooted_fresh"] = false
		debuffed["slow"] = 2
		Rules.apply_mark(debuffed, "enemy")
		# 護盾隊友：庇護青圈＋盾2
		var shielded: Dictionary = scene.units[1]
		shielded["name"] = "巴爾特"
		shielded["pos"] = Vector2i(2, 5)
		shielded["hp"] = 120
		shielded["shield_turns"] = 2
		scene.units[2]["pos"] = Vector2i(0, 7)
		for i in range(4, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(10, i - 3)
		scene._select(healer)
		scene._on_skill_chosen("purify")
		print("PURIFY targets=", scene.targets.map(func(u: Dictionary) -> String: return u["name"]), " shield=", Rules.has_shield(shielded))
		scene._refresh_info(shielded)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("healer-purify-shield-v2.png")
		print("SCREENSHOTS SAVED healer")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
