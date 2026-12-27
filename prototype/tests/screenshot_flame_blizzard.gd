extends SceneTree
## 截圖驗證烈焰十字＋暴風雪：xvfb-run godot --path . --script tests/screenshot_flame_blizzard.gd
## 產出 flame-cross-preview-v2.png（十字＋草地擴散預覽）、flame-cross-burning-v2.png（擴散點燃後）、
## blizzard-ring-v2.png（環形2-4範圍）、blizzard-frozen-v2.png（大片凍結＋緩速後）

var frames := 0
var scene: Node

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 10:
		Input.warp_mouse(Vector2(256, 240)) # 中心格(3,2)像素，避免motion事件蓋掉hover
		scene._start_new_game()
		scene._start_battle("tutorial")
		scene.rng.seed = 7
		scene.map_rows = [
			"............",
			"..GGG...WW..",
			"..GFG...WW..",
			"..GGG.......",
			"....G..W....",
			"............",
			".....W......",
			"............",
			"............",
		]
		var mage: Dictionary = scene.units[1]
		mage["name"] = "法師"
		mage["job"] = "元素法師"
		mage["skills"] = ["flame_cross", "blizzard"]
		mage["items"] = ["fire_oil", "freeze_device"]
		mage["pos"] = Vector2i(1, 2)
		mage["atk"] = 120
		mage["def"] = 20
		mage["mp"] = 400
		mage["max_mp"] = 400
		mage["min_range"] = 1
		mage["max_range"] = 2
		mage["acted"] = false
		scene.units[0]["pos"] = Vector2i(2, 2)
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
		scene._on_skill_chosen("flame_cross")
		scene.hover_tile = Vector2i(3, 2)
		scene.queue_redraw()
	if frames == 20:
		_save("flame-cross-preview-v2.png")
		scene._ally_act(scene.units[1], "flame_cross", Vector2i(3, 2))
		scene._finish_presentation()
		print("FLAME burning=", scene.burning, " mage_mp=", scene.units[1]["mp"], " foe_hp=", scene.units[4]["hp"])
		scene._select(scene.units[0])
		scene.queue_redraw()
	if frames == 30:
		_save("flame-cross-burning-v2.png")
		# 暴風雪：法師移到湖邊，環內兩名敵人＋兩格水面
		scene.burning = {}
		scene.floaters = []
		scene.units[1]["acted"] = false
		scene.units[1]["mp"] = 400
		scene.units[1]["pos"] = Vector2i(5, 4)
		scene.units[0]["pos"] = Vector2i(5, 3)
		scene.units[4]["pos"] = Vector2i(7, 5)
		scene.units[4]["hp"] = 200
		scene.units[5]["pos"] = Vector2i(3, 4)
		scene.units[5]["hp"] = 200
		scene.units[5]["def"] = 40
		scene._select(scene.units[1])
		scene._on_skill_chosen("blizzard")
		scene.queue_redraw()
	if frames == 40:
		_save("blizzard-ring-v2.png")
		scene._ally_act(scene.units[1], "blizzard")
		scene._finish_presentation()
		print("BLIZZARD frozen=", scene.frozen, " mage_mp=", scene.units[1]["mp"], " foe_hp=", scene.units[4]["hp"], " foe_slow=", scene.units[4].get("slow", 0))
		scene._select(scene.units[0])
		scene.queue_redraw()
	if frames == 50:
		_save("blizzard-frozen-v2.png")
		print("SCREENSHOTS SAVED flame_blizzard")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
