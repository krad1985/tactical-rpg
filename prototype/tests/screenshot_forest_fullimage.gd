extends SceneTree
## 森林整圖試驗截圖：xvfb-run godot --path . --script tests/screenshot_forest_fullimage.gd
## 同一場景圖磚版 vs 整圖版（use_fullimage_map 開關），含選取範圍格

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

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	if step == 1:
		scene._start_new_game()
		scene.schedule = Flow.make_schedule(scene.rng)
		scene.schedule[0]["venue"] = "森林"
		scene.round_idx = 0
		scene._start_battle("main")
		check(scene._map_theme() == "forest", "正式戰森林場地主題")
		check(scene.use_fullimage_map == true, "預設開啟整圖")
		check(scene._map_bg_texture() == null, "關閉時不載入整圖")
		scene.units[0]["pos"] = Vector2i(2, 1) # 站樹冠格
		scene.units[1]["pos"] = Vector2i(6, 2) # 站高草格
		scene.units[2]["pos"] = Vector2i(5, 4)
		scene.queue_redraw()
	elif step == 2:
		_save("forest-tiles-compare-v1.png")
		scene._select(scene.units[2])
	elif step == 3:
		_save("forest-tiles-compare-selected-v1.png")
		scene.use_fullimage_map = true
		check(scene._map_bg_texture() != null, "開啟時整圖載入")
		scene.queue_redraw()
	elif step == 4:
		_save("forest-fullimage-compare-selected-v1.png")
		scene._deselect()
		scene.queue_redraw()
	elif step == 5:
		_save("forest-fullimage-compare-v1.png")
		scene.use_fullimage_map = false
		print("FOREST FULLIMAGE SHOTS DONE failures=", failures)
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
