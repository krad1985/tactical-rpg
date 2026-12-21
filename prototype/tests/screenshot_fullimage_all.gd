extends SceneTree
## 六場地整圖＋白框描邊正式版截圖：xvfb-run godot --path . --script tests/screenshot_fullimage_all.gd

var frames := 0
var step := 0
var scene: Node
var failures := 0

func check(cond: bool, label: String) -> void:
	if cond:
		print("PASS: ", label)
	else:
		failures += 1
		printerr("FAIL: ", label)

func _place() -> void:
	scene.units[0]["pos"] = Vector2i(2, 6)
	scene.units[1]["pos"] = Vector2i(3, 6)
	scene.units[2]["pos"] = Vector2i(3, 7)
	scene.units[3]["pos"] = Vector2i(1, 7)
	var foes := []
	for u in scene.units:
		if u["team"] == "enemy":
			foes.append(u)
	if foes.size() >= 3:
		foes[0]["name"] = "葛拉漢"
		foes[0]["pos"] = Vector2i(9, 2)
		foes[1]["name"] = "賽拉斯"
		foes[1]["pos"] = Vector2i(10, 2)
		# 第三名敵人保留原名（無單位圖）驗證色圓白框
		foes[2]["pos"] = Vector2i(9, 3)
	scene.selected = scene.units[0]
	scene.queue_redraw()

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	match step:
		1:
			scene._start_new_game()
			check(scene.use_fullimage_map == true, "預設開啟整圖")
			check(scene.unit_sticker_mode == 1, "預設純白框描邊")
			scene._start_battle("tutorial")
			check(scene._map_theme() == "arena", "擂台主題")
			check(scene._map_bg_texture() != null, "擂台整圖載入")
			_place()
		2:
			_save("fullimage-arena-v1.png")
			scene.schedule = Flow.make_schedule(scene.rng)
			scene.schedule[0]["venue"] = "森林"
			scene.round_idx = 0
			scene._start_battle("main")
			check(scene._map_bg_texture() != null, "森林整圖載入")
			_place()
		3:
			_save("fullimage-forest-v1.png")
			scene.schedule[0]["venue"] = "湖邊"
			scene._start_battle("main")
			check(scene._map_bg_texture() != null, "湖邊整圖載入")
			_place()
		4:
			_save("fullimage-lake-v1.png")
			scene.schedule[0]["venue"] = "山地"
			scene._start_battle("main")
			check(scene._map_bg_texture() != null, "山地整圖載入")
			_place()
		5:
			_save("fullimage-mountain-v1.png")
			scene._start_battle("outside_plains")
			check(scene._map_theme() == "plains", "平原主題")
			check(scene._map_bg_texture() != null, "平原整圖載入")
			_place()
		6:
			_save("fullimage-plains-v1.png")
			scene._start_battle("outside_cave")
			check(scene._map_theme() == "cave", "洞窟主題")
			check(scene._map_bg_texture() != null, "洞窟整圖載入")
			_place()
		7:
			_save("fullimage-cave-v1.png")
			print("FULLIMAGE ALL SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_texture().get_image().save_png(dir + "/" + name)
