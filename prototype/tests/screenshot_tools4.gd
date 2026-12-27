extends SceneTree
## 截圖驗證治療圖騰基本效果：xvfb-run godot --path . --script tests/screenshot_tools4.gd
## 產出 tools-heal-totem-preview-v2.png（選格＋hover 3×3回復範圍預覽）、
## tools-heal-totem-placed-v2.png（圖騰實體、範圍淡綠底、放置當下回復）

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
		# 非專精劍士裝治療圖騰，隊友受傷站在預定圖騰3×3內
		var hero: Dictionary = scene.units[0]
		hero["name"] = "洛恩"
		hero["job"] = "劍士"
		hero["skills"] = ["thrust"]
		hero["items"] = ["heal_totem"]
		hero["pos"] = Vector2i(3, 4)
		hero["hp"] = 140
		hero["acted"] = false
		scene.units[1]["pos"] = Vector2i(2, 3)
		scene.units[1]["hp"] = 100
		scene.units[2]["pos"] = Vector2i(2, 5)
		scene.units[2]["hp"] = 120
		scene.units[3]["pos"] = Vector2i(0, 2)
		scene.units[4]["pos"] = Vector2i(6, 2)
		scene.units[5]["pos"] = Vector2i(7, 4)
		scene.units[6]["pos"] = Vector2i(8, 5)
		scene.units[7]["pos"] = Vector2i(9, 3)
		for i in range(8, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(10, i - 8)
		scene._select(hero)
		scene._on_tool_chosen("heal_totem")
		scene.hover_tile = Vector2i(3, 3)
		var menu_texts: Array = []
		for n in scene.menu_nodes:
			menu_texts.append(n.text)
		print("TOTEM usable=", Rules.usable_tools(hero), " tiles=", scene.skill_tiles_arr, " menu=", menu_texts)
		scene._refresh_info(hero)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("tools-heal-totem-preview-v2.png")
		var hero2: Dictionary = scene.units[0]
		var res := Rules.apply_tool(scene.map_rows, hero2, scene.units, "heal_totem", Vector2i(3, 3), scene.walls, scene.frozen, scene.traps, scene.decay_zones, scene.scorched, scene.holy_zones, scene.burning)
		print("TOTEM placed walls=", scene.walls, " effects=", res["effects"].size(), " hp=", hero2["hp"], "/", scene.units[1]["hp"], "/", scene.units[2]["hp"])
		scene._select(hero2)
		scene._refresh_info(scene.units[1])
		scene.floaters = []
		scene.queue_redraw()
	if frames == 30:
		_save("tools-heal-totem-placed-v2.png")
		print("SCREENSHOTS SAVED tools4")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
