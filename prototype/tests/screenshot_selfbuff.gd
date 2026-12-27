extends SceneTree
## 截圖驗證自 buff 四招：xvfb-run godot --path . --script tests/screenshot_selfbuff.gd
## 產出 selfbuff-menu-v1.png（選單自 buff 按鈕不佔行動＋怒吼標示、已用變灰）、
## selfbuff-aim-v1.png（瞄準射程+1紅格擴大、距離4敵人紅框）、
## selfbuff-sidestep-v1.png（側步攻擊後額外移動綠格＋原地結束）

var frames := 0
var scene: Node
var hero: Dictionary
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
		hero = scene.units[0]
		hero["name"] = "洛恩"
		hero["job"] = "劍士"
		hero["skills"] = ["roar", "sidestep", "aim", "sprint"]
		hero["items"] = []
		hero["pos"] = Vector2i(3, 4)
		hero["hp"] = 260
		hero["max_hp"] = 260
		hero["mp"] = 300
		hero["max_mp"] = 300
		hero["move"] = 5
		hero["min_range"] = 1
		hero["max_range"] = 1
		hero["acted"] = false
		foe = scene.units[4]
		foe["name"] = "敵甲"
		foe["pos"] = Vector2i(5, 4)
		foe["hp"] = 260
		foe["max_hp"] = 300
		scene.units[1]["pos"] = Vector2i(1, 6)
		scene.units[2]["pos"] = Vector2i(1, 1)
		scene.units[3]["pos"] = Vector2i(2, 6)
		for i in range(5, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(10, i - 4)
		# 施放怒吼（不佔行動）：選單自 buff 變灰、頭上怒吼標示、資訊顯示
		Rules.apply_skill(scene.map_rows, hero, hero, scene.units, "roar", null, 0)
		scene._select(hero)
		scene._update_status("%s：怒吼（不佔行動）— 點藍格移動，或點紅框行動" % hero["name"])
		print("SELFBUFF roar atk=", Rules.attack_total(scene.map_rows, hero), " def=", Rules.defense_total(scene.map_rows, hero), " used=", Rules.self_buff_used(hero))
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("selfbuff-menu-v1.png")
	if frames == 25:
		# 瞄準：弓手射程2-3 -> 2-4，距離4敵人進紅框
		Rules.reset_self_buff_turn(scene.units, "ally")
		hero["job"] = "弓手"
		hero["min_range"] = 2
		hero["max_range"] = 3
		hero["pos"] = Vector2i(2, 4)
		foe["pos"] = Vector2i(6, 4)
		Rules.apply_skill(scene.map_rows, hero, hero, scene.units, "aim", null, 0)
		scene._select(hero)
		scene._update_status("%s：瞄準（不佔行動）— 紅格射程+1，距離4敵人可攻擊" % hero["name"])
		print("SELFBUFF aim max_range=", Rules.effective_max_range(hero), " targets=", scene.targets.map(func(u: Dictionary) -> String: return u["name"]))
		scene.floaters = []
		scene.queue_redraw()
	if frames == 35:
		_save("selfbuff-aim-v1.png")
	if frames == 40:
		# 側步：攻擊後額外移動階段（綠格落點、原地結束按鈕）
		Rules.reset_self_buff_turn(scene.units, "ally")
		hero["job"] = "劍士"
		hero["min_range"] = 1
		hero["max_range"] = 1
		hero["pos"] = Vector2i(4, 4)
		foe["pos"] = Vector2i(5, 4)
		Rules.apply_skill(scene.map_rows, hero, hero, scene.units, "sidestep", null, 0)
		scene._select(hero)
		hero["sidestep_pending"] = false
		scene.state = "sidestep"
		scene.targets = []
		scene.reachable = Rules.sidestep_tiles(scene.map_rows, hero, scene.units, scene.walls, scene.muddy, scene.frozen)
		scene._refresh_info(hero)
		scene._update_status("%s：側步 — 點綠格再移動2格，或點自身／原地結束" % hero["name"])
		scene._rebuild_menu()
		print("SELFBUFF sidestep tiles=", scene.reachable.size())
		scene.floaters = []
		scene.queue_redraw()
	if frames == 50:
		_save("selfbuff-sidestep-v1.png")
		print("SCREENSHOTS SAVED selfbuff")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
