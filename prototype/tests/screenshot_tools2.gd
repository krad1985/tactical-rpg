extends SceneTree
## 截圖驗證煙霧工具／繩索基本效果：xvfb-run godot --path . --script tests/screenshot_tools2.gd
## 產出 tools-smoke-v2.png（煙霧選中心十字灰霧預覽、敵人紅框、選單工具按鈕）、
## tools-rope-v2.png（繩索選目標紅框＋落點綠框、煙霧攻-2標籤）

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
			"............",
			"..FF...GG...",
			".......GG...",
			"............",
			".F..........",
			".F....FF....",
			"......FF....",
			"............",
		]
		# 非專精劍士裝煙霧工具＋繩索：選單應多兩個工具行動
		var hero: Dictionary = scene.units[0]
		hero["name"] = "洛恩"
		hero["job"] = "劍士"
		hero["skills"] = ["thrust"]
		hero["items"] = ["smoke_tool", "rope"]
		hero["pos"] = Vector2i(3, 4)
		hero["acted"] = false
		scene.units[1]["pos"] = Vector2i(1, 6)
		scene.units[2]["pos"] = Vector2i(0, 2)
		scene.units[3]["pos"] = Vector2i(1, 3)
		# 煙霧十字（中心5,4）內三名敵人；繩索目標在正上方距離3
		scene.units[4]["pos"] = Vector2i(5, 4)
		scene.units[5]["pos"] = Vector2i(6, 4)
		scene.units[6]["pos"] = Vector2i(5, 3)
		scene.units[7]["pos"] = Vector2i(3, 1)
		for i in range(8, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(10, i - 8)
		scene._select(hero)
		scene._on_tool_chosen("smoke_tool")
		scene.hover_tile = Vector2i(5, 4)
		var menu_texts: Array = []
		for n in scene.menu_nodes:
			menu_texts.append(n.text)
		print("SMOKE usable=", Rules.usable_tools(hero), " tiles=", scene.skill_tiles_arr, " menu=", menu_texts)
		scene._refresh_info(hero)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("tools-smoke-v2.png")
		# 實際施放煙霧（十字敵人攻-2），再切繩索選格看落點預覽
		var hero2: Dictionary = scene.units[0]
		var res := Rules.apply_tool(scene.map_rows, hero2, scene.units, "smoke_tool", Vector2i(5, 4), scene.walls, scene.frozen, scene.traps, scene.decay_zones, scene.scorched, scene.holy_zones)
		print("SMOKE applied effects=", res["effects"].size(), " atk_down=", Rules.atk_down_amount(scene.units[4]))
		scene._select(hero2)
		scene._on_tool_chosen("rope")
		scene.hover_tile = Vector2i(3, 1)
		print("ROPE tiles=", scene.skill_tiles_arr, " targets=", scene.targets.size(), " landing=", Rules.rope_pull_result(scene.map_rows, hero2, scene.units[7], scene.units, scene.walls, scene.frozen))
		scene._refresh_info(scene.units[4])
		scene.floaters = []
		scene.queue_redraw()
	if frames == 30:
		_save("tools-rope-v2.png")
		print("SCREENSHOTS SAVED tools2")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
