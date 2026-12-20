extends SceneTree
## 截圖驗證工具行動介面：xvfb-run godot --path . --script tests/screenshot_tools.gd
## 產出 tools-trap-barricade-v1.png（選單「工具：陷阱工具／路障工具」按鈕、
## 陷阱工具選格高亮、已放工具陷阱「陷2」與路障「障2」標示，
## 另放土牆／城牆對照區分）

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
			"..FF........",
			"..FF...GG...",
			".......GG...",
			"............",
			".F..........",
			".F....FF....",
			"......FF....",
			"............",
		]
		# 非專精劍士裝兩件工具：選單應多兩個工具行動
		var hero: Dictionary = scene.units[0]
		hero["name"] = "洛恩"
		hero["job"] = "劍士"
		hero["skills"] = ["thrust"]
		hero["items"] = ["trap_tool", "barricade_tool"]
		hero["pos"] = Vector2i(3, 4)
		hero["acted"] = false
		scene.units[1]["pos"] = Vector2i(1, 6)
		scene.units[2]["pos"] = Vector2i(0, 2)
		scene.units[3]["pos"] = Vector2i(1, 3)
		for i in range(4, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(9, i - 3)
		# 已放好的工具陷阱與路障（另放土牆／城牆對照標示）
		scene.traps = {Vector2i(5, 3): {"team": "ally", "turns": 2, "kind": "tool", "damage": 12, "slow": 2, "slow_turns": 1}}
		scene.walls = {
			Vector2i(6, 4): {"team": "ally", "turns": 2, "kind": "barricade"},
			Vector2i(5, 5): {"team": "ally", "turns": 2, "kind": "earth"},
			Vector2i(6, 2): {"team": "ally", "turns": 2, "kind": "city"},
		}
		scene._select(hero)
		scene._on_tool_chosen("trap_tool")
		var menu_texts: Array = []
		for n in scene.menu_nodes:
			menu_texts.append(n.text)
		print("TOOLS usable=", Rules.usable_tools(hero), " tiles=", scene.skill_tiles_arr, " menu=", menu_texts)
		scene._refresh_info(hero)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("tools-trap-barricade-v1.png")
		print("SCREENSHOTS SAVED tools")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
