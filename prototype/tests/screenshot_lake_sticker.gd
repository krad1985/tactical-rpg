extends SceneTree
## 湖邊整圖＋白框貼紙試驗截圖：xvfb-run godot --path . --script tests/screenshot_lake_sticker.gd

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
	# 我方相鄰兩人（檢查描邊不黏連）＋樹格一人；敵方改名隊長取得單位圖、相鄰兩人
	scene.units[0]["pos"] = Vector2i(2, 6)
	scene.units[1]["pos"] = Vector2i(3, 6)
	scene.units[2]["pos"] = Vector2i(3, 7)
	scene.units[3]["pos"] = Vector2i(1, 7)
	var foes := []
	for u in scene.units:
		if u["team"] == "enemy":
			foes.append(u)
	if foes.size() >= 2:
		foes[0]["name"] = "葛拉漢"
		foes[0]["pos"] = Vector2i(9, 2)
		foes[1]["name"] = "賽拉斯"
		foes[1]["pos"] = Vector2i(10, 2)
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
			scene.schedule = Flow.make_schedule(scene.rng)
			scene.schedule[0]["venue"] = "湖邊"
			scene.round_idx = 0
			scene._start_battle("main")
			check(scene._map_theme() == "lake", "正式戰湖邊場地主題")
			check(scene.use_fullimage_map == true, "預設開啟整圖")
			check(scene.unit_sticker_mode == 1, "預設純白框描邊")
			_place()
		2:
			_save("lake-tiles-compare-v1.png")
			scene.use_fullimage_map = true
			check(scene._map_bg_texture() != null, "湖邊整圖載入")
			scene.queue_redraw()
		3:
			_save("lake-fullimage-compare-v1.png")
			scene.unit_sticker_mode = 1
			check(scene._unit_texture("洛恩", "ally") != null, "白框素材載入")
			scene.queue_redraw()
		4:
			_save("lake-sticker-white-v1.png")
			scene.unit_sticker_mode = 2
			scene.queue_redraw()
		5:
			_save("lake-sticker-faction-v1.png")
			scene.schedule[0]["venue"] = "森林"
			scene._start_battle("main")
			check(scene._map_theme() == "forest", "森林場地主題")
			scene.unit_sticker_mode = 0
			_place()
		6:
			_save("forest-sticker-none-v1.png")
			scene.unit_sticker_mode = 1
			scene.queue_redraw()
		7:
			_save("forest-sticker-white-v1.png")
			scene.unit_sticker_mode = 2
			scene.queue_redraw()
		8:
			_save("forest-sticker-faction-v1.png")
			scene.unit_sticker_mode = 0
			scene.use_fullimage_map = false
			print("LAKE STICKER SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_texture().get_image().save_png(dir + "/" + name)
