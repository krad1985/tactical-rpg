extends SceneTree
## 截圖驗證城牆／跳劈：xvfb-run godot --path . --script tests/screenshot_wall_leap.gd
## 產出 city-wall-preview-v3.png（築牆預覽）與 city-wall-built-leap-v3.png（牆建成＋跳劈落點範圍）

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
		var bart: Dictionary = scene.units[1]
		bart["skills"] = ["city_wall", "reckless_strike", "leap_strike"]
		bart["pos"] = Vector2i(3, 4)
		bart["mp"] = 600
		bart["max_mp"] = 600
		scene.units[2]["pos"] = Vector2i(3, 3)
		scene.units[4]["pos"] = Vector2i(8, 4)
		scene._select(bart)
		scene._on_skill_chosen("city_wall")
	if frames == 20:
		_save("city-wall-preview-v3.png")
		var bart: Dictionary = scene.units[1]
		Rules.apply_skill(scene.map_rows, bart, bart, scene.units, "city_wall", null, -1, Vector2i(4, 4), scene.walls)
		scene._on_skill_chosen("leap_strike")
		scene.queue_redraw()
	if frames == 30:
		_save("city-wall-built-leap-v3.png")
		print("SCREENSHOTS SAVED walls=", scene.walls.size())
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
