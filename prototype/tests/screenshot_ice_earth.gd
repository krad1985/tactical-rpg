extends SceneTree
## 截圖驗證冰錐＋土牆：xvfb-run godot --path . --script tests/screenshot_ice_earth.gd
## 產出 ice-cone-range-v2.png（敵人格＋空水面格可選）、ice-frozen-v2.png（冰面標示＋移動範圍踏冰）、
## earth-wall-range-v2.png（2格內空格可選）、earth-wall-built-v2.png（土牆標示）

var frames := 0
var scene: Node

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 10:
		Input.warp_mouse(Vector2(640, 40))
		scene._start_new_game()
		scene._start_battle("tutorial")
		scene.rng.seed = 7
		var mage: Dictionary = scene.units[1]
		mage["name"] = "法師"
		mage["job"] = "元素法師"
		mage["skills"] = ["ice_cone", "earth_wall"]
		mage["items"] = ["freeze_device", "barricade_tool"]
		mage["pos"] = Vector2i(4, 3)
		mage["atk"] = 120
		mage["def"] = 20
		mage["mp"] = 400
		mage["max_mp"] = 400
		mage["min_range"] = 1
		mage["max_range"] = 2
		mage["acted"] = false
		scene.units[0]["pos"] = Vector2i(3, 5)
		scene.units[2]["pos"] = Vector2i(0, 7)
		scene.units[3]["pos"] = Vector2i(0, 8)
		var foe: Dictionary = scene.units[4]
		foe["pos"] = Vector2i(4, 2)
		foe["hp"] = 200
		foe["max_hp"] = 200
		foe["def"] = 40
		for i in range(5, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(10, i - 4)
		scene._select(mage)
		scene._on_skill_chosen("ice_cone")
		scene.queue_redraw()
	if frames == 20:
		_save("ice-cone-range-v2.png")
		# 實際施放冰錐凍結水面格 (5,3)，結算後選相鄰隊友看移動範圍踏上冰面
		scene._ally_act(scene.units[1], "ice_cone", Vector2i(5, 3))
		scene._finish_presentation()
		print("ICE frozen=", scene.frozen, " mage_mp=", scene.units[1]["mp"])
		scene.units[0]["pos"] = Vector2i(4, 4)
		scene.units[0]["acted"] = false
		scene._select(scene.units[0])
		scene.queue_redraw()
	if frames == 30:
		_save("ice-frozen-v2.png")
		# 土牆：法師重置行動，選土牆看2格內空格範圍
		scene.units[1]["acted"] = false
		scene.units[0]["pos"] = Vector2i(3, 5)
		scene.floaters = []
		scene._select(scene.units[1])
		scene._on_skill_chosen("earth_wall")
		scene.queue_redraw()
	if frames == 40:
		_save("earth-wall-range-v2.png")
		scene._ally_act(scene.units[1], "earth_wall", Vector2i(3, 3))
		scene._finish_presentation()
		print("EARTH walls=", scene.walls, " mage_mp=", scene.units[1]["mp"])
		scene._select(scene.units[0])
		scene.queue_redraw()
	if frames == 50:
		_save("earth-wall-built-v2.png")
		print("SCREENSHOTS SAVED ice_earth")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
