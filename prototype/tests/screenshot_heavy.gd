extends SceneTree
## 截圖驗證重裝4-6階：xvfb-run godot --path . --script tests/screenshot_heavy.gd
## 產出 heavy-immovable.png（不動如山範圍＋技能選單）與 heavy-iron-push.png（鐵壁推進直線範圍）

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
		# 巴爾特給本批三技能，米菈站相鄰、敵人站直線2格
		var bart: Dictionary = scene.units[1]
		bart["skills"] = ["cover", "iron_push", "immovable"]
		bart["pos"] = Vector2i(4, 4)
		bart["mp"] = bart["max_mp"]
		scene.units[2]["pos"] = Vector2i(4, 5)
		scene.units[4]["pos"] = Vector2i(6, 4)
		scene._select(bart)
		scene._on_skill_chosen("immovable")
	if frames == 20:
		_save("heavy-immovable-v1.png")
		scene._on_skill_chosen("iron_push")
	if frames == 30:
		_save("heavy-iron-push-v1.png")
		print("SCREENSHOTS SAVED")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
