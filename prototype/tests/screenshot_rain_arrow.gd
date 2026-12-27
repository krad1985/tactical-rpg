extends SceneTree
## 截圖驗證天雨箭：xvfb-run godot --path . --script tests/screenshot_rain_arrow.gd
## 產出 rain-arrow-preview-v2.png（中心範圍＋hover 3×3預覽、隊友紅框加粗警示）、
## rain-muddy-v2.png（施放後泥濘格標示＋站在泥濘旁選取單位的移動範圍）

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
		var arc: Dictionary = scene.units[0]
		arc["name"] = "弓手"
		arc["skills"] = ["rain_arrow"]
		arc["pos"] = Vector2i(1, 4)
		arc["mp"] = 400
		arc["max_mp"] = 400
		arc["min_range"] = 2
		arc["max_range"] = 3
		scene.units[1]["pos"] = Vector2i(2, 4) # 3×3區域內的隊友（紅框加粗警示）
		scene.units[2]["pos"] = Vector2i(1, 1)
		scene.units[3]["pos"] = Vector2i(1, 7)
		scene.units[4]["pos"] = Vector2i(3, 4) # 區域中心敵人
		scene.units[5]["pos"] = Vector2i(4, 5) # 區域角落敵人
		scene.units[6]["pos"] = Vector2i(7, 4)
		scene.units[7]["pos"] = Vector2i(7, 6)
		scene._select(arc)
		scene._on_skill_chosen("rain_arrow")
		scene.hover_tile = Vector2i(3, 4) # 模擬滑鼠停在區域中心
		scene.queue_redraw()
	if frames == 20:
		_save("rain-arrow-preview-v2.png")
		# 實際施放天雨箭，顯示泥濘格（3×3、泥2標示）
		var arc2: Dictionary = scene.units[0]
		var result := Rules.apply_skill(scene.map_rows, arc2, arc2, scene.units, "rain_arrow", null, 0, Vector2i(3, 4), scene.walls, scene.burning, scene.muddy)
		scene.muddy = result["muddy"]
		scene.hover_tile = Vector2i(-999, -999)
		scene._select(scene.units[1]) # 選區域內隊友，看泥濘影響下的移動範圍
		scene.queue_redraw()
	if frames == 30:
		_save("rain-muddy-v2.png")
		print("SCREENSHOTS SAVED rain_arrow muddy=", scene.muddy.size())
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
