extends SceneTree
## 截圖驗證旋風斬／擒抱投擲：xvfb-run godot --path . --script tests/screenshot_berserker.gd
## 產出 berserker-whirlwind-v2.png（環形範圍）與 berserker-grapple-landing-v2.png（選敵後落點範圍）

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
		var ber: Dictionary = scene.units[1]
		ber["name"] = "狂戰"
		ber["skills"] = ["whirlwind", "blood_rage", "grapple_throw"]
		ber["pos"] = Vector2i(4, 4)
		ber["mp"] = 400
		ber["max_mp"] = 400
		ber["hp"] = 130
		ber["max_hp"] = 280
		ber["blood_rage_turns"] = 3
		scene.units[0]["pos"] = Vector2i(3, 4)
		scene.units[2]["pos"] = Vector2i(4, 6)
		scene.units[3]["pos"] = Vector2i(6, 6)
		scene.units[4]["pos"] = Vector2i(5, 4)
		scene.units[5]["pos"] = Vector2i(4, 3)
		scene._select(ber)
		scene._on_skill_chosen("whirlwind")
	if frames == 20:
		_save("berserker-whirlwind-v2.png")
		var ber: Dictionary = scene.units[1]
		scene._on_skill_chosen("grapple_throw")
		scene.pending_grapple_target = scene.units[4]
		scene.skill_tiles_arr = Rules.grapple_landing_tiles(scene.map_rows, ber, scene.units, scene.walls)
		scene.targets = [scene.units[4]]
		scene._update_status("狂戰：擒抱投擲 — 點3格內空地為落點（落點相鄰單位不分敵我受傷）；右鍵取消")
		scene.queue_redraw()
	if frames == 30:
		_save("berserker-grapple-landing-v2.png")
		print("SCREENSHOTS SAVED grapple_tiles=", scene.skill_tiles_arr.size())
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
