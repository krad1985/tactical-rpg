extends SceneTree
## 截圖驗證爆裂箭／貫穿箭：xvfb-run godot --path . --script tests/screenshot_blast_pierce.gd
## 產出 blast-arrow-v1.png（命中格範圍＋hover十字預覽）、pierce-arrow-v1.png（直線5、隊友紅框）、
## blast-burning-v1.png（點燃後燃燒格顯示）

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
		arc["skills"] = ["blast_arrow", "pierce_arrow"]
		arc["pos"] = Vector2i(2, 4)
		arc["mp"] = 240
		arc["max_mp"] = 240
		arc["min_range"] = 2
		arc["max_range"] = 3
		scene.units[1]["pos"] = Vector2i(3, 4) # 十字臂上的隊友（不受爆傷）
		scene.units[2]["pos"] = Vector2i(1, 1)
		scene.units[3]["pos"] = Vector2i(1, 7)
		scene.units[4]["pos"] = Vector2i(4, 4) # 命中格敵人
		scene.units[5]["pos"] = Vector2i(4, 3) # 十字臂敵人
		scene.units[6]["pos"] = Vector2i(6, 4)
		scene.units[7]["pos"] = Vector2i(7, 4)
		scene._select(arc)
		scene._on_skill_chosen("blast_arrow")
		scene.hover_tile = Vector2i(4, 4) # 模擬滑鼠停在命中格
		scene.queue_redraw()
	if frames == 20:
		_save("blast-arrow-v1.png")
		# 施放爆裂箭後顯示燃燒格（手動塞入燃燒狀態示意十字點燃）
		scene.burning = {
			Vector2i(4, 4): {"turns": 3, "stacks": 1},
			Vector2i(5, 4): {"turns": 3, "stacks": 1},
			Vector2i(4, 3): {"turns": 3, "stacks": 1},
			Vector2i(4, 5): {"turns": 3, "stacks": 1},
		}
		scene.hover_tile = Vector2i(-999, -999)
		scene.queue_redraw()
	if frames == 30:
		_save("blast-burning-v1.png")
		scene.burning = {}
		scene.units[0]["pos"] = Vector2i(1, 4)
		scene.units[1]["pos"] = Vector2i(3, 4) # 線上隊友紅框警示
		scene.units[4]["pos"] = Vector2i(4, 4)
		scene.units[5]["pos"] = Vector2i(5, 4)
		scene.units[6]["pos"] = Vector2i(6, 4) # 直線5末端
		scene.units[7]["pos"] = Vector2i(7, 4) # 6格外不打
		scene._select(scene.units[0])
		scene._on_skill_chosen("pierce_arrow")
	if frames == 40:
		_save("pierce-arrow-v1.png")
		print("SCREENSHOTS SAVED blast/pierce")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
