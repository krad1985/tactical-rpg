extends SceneTree
## 截圖驗證修羅場／破甲斬／燕返：xvfb-run godot --path . --script tests/screenshot_asura_swordsman.gd
## 產出 asura-field-v2.png（十字2範圍、敵我紅框）、armor-break-v2.png（射程1、破甲狀態）、
## swallow-return-v2.png（射程1、交換提示）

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
		var ber: Dictionary = scene.units[1]
		ber["name"] = "狂戰"
		ber["skills"] = ["asura_field"]
		ber["pos"] = Vector2i(3, 4)
		ber["mp"] = 500
		ber["max_mp"] = 500
		scene.units[0]["pos"] = Vector2i(1, 4) # 十字西2（隊友紅框警示）
		scene.units[2]["pos"] = Vector2i(3, 6) # 十字南2
		scene.units[3]["pos"] = Vector2i(7, 7)
		scene.units[4]["pos"] = Vector2i(4, 4) # 十字東1
		scene.units[5]["pos"] = Vector2i(3, 2) # 十字北2
		scene.units[6]["pos"] = Vector2i(4, 5) # 斜角不在範圍
		scene.units[7]["pos"] = Vector2i(7, 4) # 十字外
		scene._select(ber)
		scene._on_skill_chosen("asura_field")
	if frames == 20:
		_save("asura-field-v2.png")
		var swd: Dictionary = scene.units[0]
		swd["name"] = "劍士"
		swd["skills"] = ["armor_break", "swallow_return"]
		swd["pos"] = Vector2i(3, 4)
		swd["mp"] = 300
		swd["max_mp"] = 300
		scene.units[1]["pos"] = Vector2i(1, 4)
		var foe: Dictionary = scene.units[4]
		foe["pos"] = Vector2i(4, 4)
		foe["def_down_amount"] = 40
		foe["def_down_turns"] = 2
		scene._select(swd)
		scene._on_skill_chosen("armor_break")
		scene._refresh_info(foe)
	if frames == 30:
		_save("armor-break-v2.png")
		scene._on_skill_chosen("swallow_return")
		scene._refresh_info(scene.units[0])
	if frames == 40:
		_save("swallow-return-v2.png")
		print("SCREENSHOTS SAVED asura/armor/swallow")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
