extends SceneTree
## 截圖驗證雷鏈／混亂：xvfb-run godot --path . --script tests/screenshot_lightning_confusion.gd
## 產出 lightning-chain-preview-v2.png（射程紅格、hover 主目標跳躍黃框連線、水面敵人）、
## confusion-applied-v2.png（混亂標籤＋資訊顯示、最近單位為其隊友）

var frames := 0
var scene: Node
var mage: Dictionary
var foe: Dictionary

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
			".....WW.....",
			"............",
			"............",
			"............",
			"............",
			"............",
		]
		mage = scene.units[3]
		mage["name"] = "法師"
		mage["job"] = "元素法師"
		mage["skills"] = ["lightning_chain", "confusion"]
		mage["items"] = []
		mage["pos"] = Vector2i(3, 4)
		mage["hp"] = 180
		mage["max_hp"] = 180
		mage["mp"] = 600
		mage["max_mp"] = 600
		mage["acted"] = false
		# 主目標（射程內）、相鄰跳躍目標（HP較低）、水面敵人
		foe = scene.units[4]
		foe["name"] = "敵甲"
		foe["pos"] = Vector2i(5, 4)
		foe["hp"] = 260
		foe["max_hp"] = 300
		scene.units[5]["name"] = "敵乙"
		scene.units[5]["pos"] = Vector2i(5, 3)
		scene.units[5]["hp"] = 120
		scene.units[6]["name"] = "敵丙"
		scene.units[6]["pos"] = Vector2i(5, 2)
		scene.units[6]["hp"] = 200
		scene.units[0]["pos"] = Vector2i(1, 6)
		scene.units[1]["pos"] = Vector2i(0, 7)
		scene.units[2]["pos"] = Vector2i(1, 1)
		for i in range(7, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(10, i - 6)
		scene._select(mage)
		scene._on_skill_chosen("lightning_chain")
		scene.hover_tile = foe["pos"]
		print("LIGHTNING tiles=", scene.skill_tiles_arr.size(), " targets=", scene.targets.map(func(u: Dictionary) -> String: return u["name"]), " chain=", Rules.lightning_chain_target(mage, foe, scene.units)["name"])
		scene._refresh_info(foe)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("lightning-chain-preview-v2.png")
	if frames == 25:
		# 施放混亂：敵甲下回合攻擊最近單位（敵乙，相鄰隊友）
		var res := Rules.apply_skill(scene.map_rows, mage, foe, scene.units, "confusion", null, 0)
		print("CONFUSION applied=", Rules.is_confused(foe), " mp=", mage["mp"], " msg=", res["message"], " nearest=", Rules.confused_target(scene.map_rows, foe, scene.units)["name"])
		scene.current_skill = ""
		scene.skill_tiles_arr = []
		scene.targets = []
		scene.state = "select"
		scene._select(mage)
		scene._refresh_info(foe)
		scene._update_status("敵甲混亂中：下回合攻擊最近單位（敵乙）")
		scene.floaters = []
		scene.queue_redraw()
	if frames == 35:
		_save("confusion-applied-v2.png")
		print("SCREENSHOTS SAVED lightning_confusion")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
