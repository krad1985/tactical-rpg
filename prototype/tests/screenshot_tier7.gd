extends SceneTree
## 截圖驗證獵場／隕石／英雄史詩：xvfb-run godot --path . --script tests/screenshot_tier7.gd
## 產出 tier7-meteor-v2.png（隕石3×3預覽、敵紅框隊友黃框、已鋪焦土）、
## tier7-hunting-epic-v2.png（全場標記準星、我方增益標籤與地形自由資訊）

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
			".....FF.....",
			".....FF.....",
			".....GG.....",
			"............",
			"............",
			"............",
		]
		mage = scene.units[3]
		mage["name"] = "米菈"
		mage["job"] = "元素法師"
		mage["skills"] = ["meteor"]
		mage["items"] = []
		mage["pos"] = Vector2i(2, 3)
		mage["hp"] = 180
		mage["max_hp"] = 180
		mage["mp"] = 1000
		mage["max_mp"] = 1000
		mage["acted"] = false
		# 隕石中心 (5,3)：敵人在中心與上格（森林）、隊友在左格（不受傷）
		foe = scene.units[4]
		foe["name"] = "敵甲"
		foe["pos"] = Vector2i(5, 3)
		foe["hp"] = 240
		foe["max_hp"] = 300
		scene.units[5]["pos"] = Vector2i(5, 2)
		scene.units[0]["pos"] = Vector2i(4, 3)
		scene.units[1]["pos"] = Vector2i(1, 5)
		scene.units[2]["pos"] = Vector2i(0, 7)
		for i in range(6, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(10, i - 5)
		# 已鋪好的焦土（左下）
		scene.scorched = Rules.apply_scorched(scene.map_rows, Rules.meteor_area_tiles(scene.map_rows, Vector2i(2, 6)), {})
		scene._select(mage)
		scene._on_skill_chosen("meteor")
		scene.hover_tile = Vector2i(5, 3)
		print("METEOR centers=", scene.skill_tiles_arr.size(), " foes=", Rules.meteor_units(scene.map_rows, mage, scene.units, Vector2i(5, 3)).map(func(u: Dictionary) -> String: return u["name"]))
		scene._refresh_info(foe)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("tier7-meteor-v2.png")
	if frames == 25:
		# 獵場＋英雄史詩已施放：敵人全標記、我方增益標籤＋地形自由
		for u in scene.units:
			if u["team"] != mage["team"] and int(u["hp"]) > 0:
				Rules.apply_mark(u, "ally")
			elif int(u["hp"]) > 0:
				Rules.apply_buff(u, "atk", Rules.EPIC_ATK, 2)
				Rules.apply_buff(u, "def", Rules.EPIC_DEF, 2)
				Rules.apply_buff(u, "move", Rules.EPIC_MOVE, 2)
				u["terrain_free_turns"] = 1
		mage["job"] = "祝福者"
		mage["skills"] = ["hunting_ground", "hero_epic"]
		scene._select(mage)
		scene._on_skill_chosen("hero_epic")
		print("EPIC targets=", scene.targets.size(), " marked=", Rules.is_marked(foe), " terrain_free=", Rules.is_terrain_free(mage))
		scene._refresh_info(mage)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 35:
		_save("tier7-hunting-epic-v2.png")
		print("SCREENSHOTS SAVED tier7")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
