extends SceneTree
## 地圖單位圖截圖（美術第2批）：xvfb-run godot --path . --script tests/screenshot_units.gd

var frames := 0
var scene: Node
var failures := 0

func check(cond: bool, label: String) -> void:
	if cond:
		print("PASS: ", label)
	else:
		failures += 1
		printerr("FAIL: ", label)

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 5:
		scene._start_new_game()
		scene._start_battle("tutorial")
		for i in range(4):
			scene.units[i]["pos"] = Vector2i(3 + i, 4)
		check(scene.units.size() >= 8, "教學戰單位建立")
	if frames == 10:
		for n in ["洛恩", "巴爾特", "米菈", "希雅"]:
			check(scene._unit_texture(n) != null, n + " 單位圖載入")
		_save("battle-units-v4.png")
		scene._select(scene.units[0]) # 洛恩選取：移動藍格＋金色橢圓框
	if frames == 20:
		_save("battle-units-selected-v4.png")
		scene.units[1]["acted"] = true # 巴爾特已行動灰化
		scene.units[2]["hp"] = 0 # 米菈倒地側倒
		scene.queue_redraw()
	if frames == 30:
		_save("battle-units-acted-down-v4.png")
		print("UNIT SHOTS DONE failures=", failures)
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
