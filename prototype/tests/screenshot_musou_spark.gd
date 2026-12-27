extends SceneTree
## 截圖驗證無想劍＋火花：xvfb-run godot --path . --script tests/screenshot_musou_spark.gd
## 產出 musou-blade-range-v2.png（射程1紅格＋選單）、musou-react-v2.png（擊殺後再行動狀態）、
## fire-spark-range-v2.png（敵人格＋空草地格可選）、fire-spark-burning-v2.png（點燃後燃燒格標示）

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
		scene.map_rows = scene.MAP_PLAINS
		scene.rng.seed = 7
		var swd: Dictionary = scene.units[0]
		swd["name"] = "劍士"
		swd["job"] = "劍士"
		swd["skills"] = ["musou_blade"]
		swd["pos"] = Vector2i(1, 4)
		swd["atk"] = 110
		swd["def"] = 50
		swd["mp"] = 450
		swd["max_mp"] = 450
		scene.units[1]["pos"] = Vector2i(1, 7)
		scene.units[2]["pos"] = Vector2i(0, 7)
		scene.units[3]["pos"] = Vector2i(0, 8)
		var foe: Dictionary = scene.units[4]
		foe["pos"] = Vector2i(2, 4)
		foe["hp"] = 130
		foe["def"] = 40
		for i in range(5, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(10, i - 4)
		scene._select(swd)
		scene._on_skill_chosen("musou_blade")
		scene.queue_redraw()
	if frames == 20:
		_save("musou-blade-range-v2.png")
		# 實際施放無想劍擊殺，演出結算後應進入再行動（MP全回復、移動範圍重現）
		scene._ally_act(scene.units[4], "musou_blade", Vector2i(2, 4))
		scene._finish_presentation()
		print("MUSOU foe_hp=", scene.units[4]["hp"], " mp=", scene.units[0]["mp"], " state=", scene.state, " selected=", scene.selected.get("name", ""))
		scene.queue_redraw()
	if frames == 30:
		_save("musou-react-v2.png")
		# 火花：法師站草地旁，敵人站草地、相鄰空草地皆可選
		var mage: Dictionary = scene.units[1]
		mage["name"] = "法師"
		mage["job"] = "元素法師"
		mage["skills"] = ["fire_spark"]
		mage["items"] = ["fire_oil"]
		mage["pos"] = Vector2i(1, 2)
		mage["atk"] = 120
		mage["def"] = 20
		mage["mp"] = 400
		mage["max_mp"] = 400
		mage["min_range"] = 1
		mage["max_range"] = 2
		mage["acted"] = false
		var foe2: Dictionary = scene.units[5]
		foe2["pos"] = Vector2i(3, 2)
		foe2["hp"] = 200
		foe2["max_hp"] = 200
		foe2["def"] = 40
		scene.floaters = []
		scene._select(mage)
		scene._on_skill_chosen("fire_spark")
		scene.queue_redraw()
	if frames == 40:
		_save("fire-spark-range-v2.png")
		scene._ally_act(scene.units[1], "fire_spark", Vector2i(3, 2))
		scene._finish_presentation()
		print("SPARK foe_hp=", scene.units[5]["hp"], " burning=", scene.burning)
		scene._select(scene.units[0])
		scene.queue_redraw()
	if frames == 50:
		_save("fire-spark-burning-v2.png")
		print("SCREENSHOTS SAVED musou_spark")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
