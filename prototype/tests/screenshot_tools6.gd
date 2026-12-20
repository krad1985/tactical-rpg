extends SceneTree
## 截圖驗證濃霧裝置基本效果：xvfb-run godot --path . --script tests/screenshot_tools6.gd
## 產出 tools-dense-fog-preview-v2.png（濃霧選格＋hover 十字預覽）、
## tools-dense-fog-placed-v2.png（濃霧實體標示＋霧內資訊）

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
		# 非專精劍士裝濃霧裝置，隊友相鄰、敵弓手在遠處
		var hero: Dictionary = scene.units[0]
		hero["name"] = "洛恩"
		hero["job"] = "劍士"
		hero["skills"] = ["thrust"]
		hero["items"] = ["dense_fog_device"]
		hero["pos"] = Vector2i(2, 4)
		hero["acted"] = false
		scene.units[1]["pos"] = Vector2i(3, 4)
		scene.units[2]["pos"] = Vector2i(2, 5)
		scene.units[3]["pos"] = Vector2i(1, 6)
		scene.units[4]["pos"] = Vector2i(7, 4)
		scene.units[4]["min_range"] = 2
		scene.units[4]["max_range"] = 3
		scene.units[5]["pos"] = Vector2i(8, 2)
		scene.units[6]["pos"] = Vector2i(9, 6)
		scene.units[7]["pos"] = Vector2i(10, 3)
		for i in range(8, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(11, i - 8)
		scene._select(hero)
		scene._on_tool_chosen("dense_fog_device")
		scene.hover_tile = Vector2i(2, 4)
		print("FOG usable=", Rules.usable_tools(hero), " tiles=", scene.skill_tiles_arr)
		scene._refresh_info(hero)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("tools-dense-fog-preview-v2.png")
		var hero2: Dictionary = scene.units[0]
		var res := Rules.apply_tool(scene.map_rows, hero2, scene.units, "dense_fog_device", Vector2i(2, 4), scene.walls, scene.frozen, scene.traps, scene.decay_zones, scene.scorched, scene.holy_zones, scene.burning, scene.fog_zones)
		scene.fog_zones = res["fog_zones"]
		print("FOG placed=", scene.fog_zones, " effects=", res["effects"].size(), " ally_in_fog=", Rules.in_dense_fog(scene.units[1], scene.fog_zones))
		scene._select(hero2)
		scene._refresh_info(scene.units[1])
		scene.floaters = []
		scene.queue_redraw()
	if frames == 30:
		_save("tools-dense-fog-placed-v2.png")
		print("SCREENSHOTS SAVED tools6")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
