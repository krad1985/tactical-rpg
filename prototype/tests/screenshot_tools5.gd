extends SceneTree
## 截圖驗證強化陷阱工具／鉤索基本效果：xvfb-run godot --path . --script tests/screenshot_tools5.gd
## 產出 tools-hook-preview-v1.png（鉤索選格＋hover 落點預覽）、
## tools-heavy-trap-placed-v1.png（強化陷阱實體標示）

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
		# 非專精劍士同時裝強化陷阱工具＋鉤索，敵人在距離5可被鉤索拉近3格
		var hero: Dictionary = scene.units[0]
		hero["name"] = "洛恩"
		hero["job"] = "劍士"
		hero["skills"] = ["thrust"]
		hero["items"] = ["heavy_trap_tool", "grapple_hook"]
		hero["pos"] = Vector2i(2, 4)
		hero["acted"] = false
		scene.units[1]["pos"] = Vector2i(1, 6)
		scene.units[2]["pos"] = Vector2i(2, 7)
		scene.units[3]["pos"] = Vector2i(0, 2)
		scene.units[4]["pos"] = Vector2i(7, 4)
		scene.units[5]["pos"] = Vector2i(8, 2)
		scene.units[6]["pos"] = Vector2i(9, 6)
		scene.units[7]["pos"] = Vector2i(10, 3)
		for i in range(8, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(11, i - 8)
		scene._select(hero)
		scene._on_tool_chosen("grapple_hook")
		scene.hover_tile = Vector2i(7, 4)
		var menu_texts: Array = []
		for n in scene.menu_nodes:
			menu_texts.append(n.text)
		print("HOOK usable=", Rules.usable_tools(hero), " tiles=", scene.skill_tiles_arr, " landing=", Rules.rope_pull_result(scene.map_rows, hero, scene.units[4], scene.units, scene.walls, scene.frozen, Rules.HOOK_PULL), " menu=", menu_texts)
		scene._refresh_info(hero)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("tools-hook-preview-v1.png")
		var hero2: Dictionary = scene.units[0]
		var res := Rules.apply_tool(scene.map_rows, hero2, scene.units, "heavy_trap_tool", Vector2i(3, 4), scene.walls, scene.frozen, scene.traps, scene.decay_zones, scene.scorched, scene.holy_zones, scene.burning)
		print("HEAVY TRAP placed traps=", scene.traps, " effects=", res["effects"].size())
		scene._select(hero2)
		scene._refresh_info(hero2)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 30:
		_save("tools-heavy-trap-placed-v1.png")
		print("SCREENSHOTS SAVED tools5")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
