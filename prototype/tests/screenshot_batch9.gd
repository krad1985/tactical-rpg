extends SceneTree
## 美術第9批截圖：xvfb-run godot --path . --script tests/screenshot_batch9.gd
## 地形圖磚：湖邊＋山地（正式戰場地）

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
		for theme in ["lake", "mountain"]:
			for ch in scene.TILE_PATHS[theme]:
				for x in range(12):
					for y in range(9):
						if scene._tile_texture(theme, ch, x, y, Vector2i(12, 9)) == null:
							check(false, theme + " " + ch + " 圖磚載入")
		check(true, "湖邊＋山地全部圖磚變體載入")
		scene.schedule = Flow.make_schedule(scene.rng)
		scene.schedule[0]["venue"] = "湖邊"
		scene.round_idx = 0
		scene._start_battle("main")
		check(scene._map_theme() == "lake", "正式戰湖邊場地主題")
		scene.units[0]["pos"] = Vector2i(2, 2) # 站湖邊樹冠格
		scene.units[1]["pos"] = Vector2i(3, 4) # 水道旁
		scene.units[2]["pos"] = Vector2i(8, 4)
		scene.queue_redraw()
	elif step == 2:
		_save("battle-tiles-lake-v2.png")
		scene._select(scene.units[1]) # 移動藍格＋攻擊紅格壓在草地／水面上
	elif step == 3:
		_save("battle-tiles-lake-selected-v2.png")
		scene.schedule[0]["venue"] = "山地"
		scene.round_idx = 0
		scene._start_battle("main")
		check(scene._map_theme() == "mountain", "正式戰山地場地主題")
		scene.units[0]["pos"] = Vector2i(5, 4) # 岩石通道口
		scene.units[1]["pos"] = Vector2i(4, 4)
		scene.units[2]["pos"] = Vector2i(7, 4)
		scene.queue_redraw()
	elif step == 4:
		_save("battle-tiles-mountain-v2.png")
		scene._select(scene.units[0])
	elif step == 5:
		_save("battle-tiles-mountain-selected-v2.png")
		print("BATCH9 SHOTS DONE failures=", failures)
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
