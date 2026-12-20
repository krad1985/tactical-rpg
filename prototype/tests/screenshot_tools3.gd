extends SceneTree
## 截圖驗證火油瓶／冰凍裝置基本效果：xvfb-run godot --path . --script tests/screenshot_tools3.gd
## 產出 tools-fire-oil-v1.png（火油瓶選格紅格、敵人站草地、選單兩件工具）、
## tools-freeze-v1.png（冰凍裝置選格、hover 水面冰藍框、燃燒／凍結地面標籤）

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
		scene.rng.seed = 7
		scene.map_rows = [
			"............",
			"..FF...GG...",
			"..FG.GGG.W..",
			"..GGW.WW....",
			"...G.F......",
			"..GGF.......",
			".F....FF....",
			"............",
			"............",
		]
		# 非專精劍士裝火油瓶＋冰凍裝置：選單應多兩個工具行動
		var hero: Dictionary = scene.units[0]
		hero["name"] = "洛恩"
		hero["job"] = "劍士"
		hero["skills"] = ["thrust"]
		hero["items"] = ["fire_oil", "freeze_device"]
		hero["pos"] = Vector2i(3, 4)
		hero["acted"] = false
		scene.units[1]["pos"] = Vector2i(1, 6)
		scene.units[2]["pos"] = Vector2i(0, 2)
		scene.units[3]["pos"] = Vector2i(1, 3)
		# 敵人站在草地 (3,2)，火油瓶可點燃其腳下
		scene.units[4]["pos"] = Vector2i(3, 2)
		scene.units[5]["pos"] = Vector2i(6, 2)
		scene.units[6]["pos"] = Vector2i(7, 4)
		scene.units[7]["pos"] = Vector2i(8, 5)
		for i in range(8, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(10, i - 8)
		scene._select(hero)
		scene._on_tool_chosen("fire_oil")
		scene.hover_tile = Vector2i(3, 2)
		var menu_texts: Array = []
		for n in scene.menu_nodes:
			menu_texts.append(n.text)
		print("FIRE_OIL usable=", Rules.usable_tools(hero), " tiles=", scene.skill_tiles_arr, " menu=", menu_texts)
		scene._refresh_info(hero)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("tools-fire-oil-v1.png")
		# 實際點燃敵人腳下草地＋預先凍結一格地面，再切冰凍裝置選格 hover 水面
		var hero2: Dictionary = scene.units[0]
		var res := Rules.apply_tool(scene.map_rows, hero2, scene.units, "fire_oil", Vector2i(3, 2), scene.walls, scene.frozen, scene.traps, scene.decay_zones, scene.scorched, scene.holy_zones, scene.burning)
		scene.burning = res["burning"]
		var res2 := Rules.apply_tool(scene.map_rows, hero2, scene.units, "freeze_device", Vector2i(2, 4), scene.walls, scene.frozen, scene.traps, scene.decay_zones, scene.scorched, scene.holy_zones, scene.burning)
		scene.frozen = res2["frozen"]
		print("FIRE_OIL applied burning=", scene.burning, " FREEZE ground frozen=", scene.frozen)
		scene._select(hero2)
		scene._on_tool_chosen("freeze_device")
		scene.hover_tile = Vector2i(4, 3)
		print("FREEZE tiles=", scene.skill_tiles_arr)
		scene._refresh_info(hero2)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 30:
		_save("tools-freeze-v1.png")
		print("SCREENSHOTS SAVED tools3")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
