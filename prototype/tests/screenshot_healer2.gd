extends SceneTree
## 截圖驗證蘇生／聖光領域：xvfb-run godot --path . --script tests/screenshot_healer2.gd
## 產出 healer-revive-v1.png（倒地標記＋蘇生紅框目標）、healer-holy-v4.png（聖光3×3領域＋回復）

var frames := 0
var scene: Node
var healer: Dictionary
var downed: Dictionary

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
			"............",
			"............",
			".....GG.....",
			"............",
			"............",
			"............",
		]
		healer = scene.units[3]
		healer["name"] = "希雅"
		healer["job"] = "治療師"
		healer["skills"] = ["revive", "holy_field"]
		healer["items"] = ["heal_totem", "cloth"]
		healer["pos"] = Vector2i(2, 3)
		healer["hp"] = 120
		healer["max_hp"] = 200
		healer["mp"] = 800
		healer["max_mp"] = 800
		healer["acted"] = false
		# 相鄰倒地隊友（蘇生目標）＋受傷隊友（聖光受惠）＋倒地敵人（不可選）
		downed = scene.units[0]
		downed["pos"] = Vector2i(3, 3)
		downed["hp"] = 0
		scene.units[1]["pos"] = Vector2i(2, 4)
		scene.units[1]["hp"] = 100
		scene.units[2]["pos"] = Vector2i(1, 5)
		scene.units[4]["pos"] = Vector2i(5, 3)
		scene.units[4]["hp"] = 220
		scene.units[5]["pos"] = Vector2i(2, 2)
		scene.units[5]["hp"] = 0
		for i in range(6, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(10, i - 5)
		Rules.apply_poison(scene.units[1])
		scene._select(healer)
		scene._on_skill_chosen("revive")
		print("REVIVE targets=", scene.targets.map(func(u: Dictionary) -> String: return u["name"]))
		scene._refresh_info(downed)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("healer-revive-v1.png")
	if frames == 25:
		# 施放聖光領域（圖騰持續3回合）：3×3金色領域、我方回復＋解毒
		var res := Rules.apply_skill(scene.map_rows, healer, healer, scene.units, "holy_field", scene.rng, 0, Vector2i(-999, -999), scene.walls, scene.burning, scene.muddy, scene.frozen, scene.traps, scene.holy_zones)
		scene.holy_zones = res["holy_zones"]
		print("HOLY zones=", scene.holy_zones.size(), " healer_hp=", healer["hp"], " ally_hp=", scene.units[1]["hp"], " poisoned=", Rules.is_poisoned(scene.units[1]))
		healer["mp"] = 800 # 截圖用：補滿 MP 顯示聖光選取狀態
		scene._on_skill_chosen("holy_field")
		scene._refresh_info(healer)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 35:
		_save("healer-holy-v4.png")
		print("SCREENSHOTS SAVED healer2")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
