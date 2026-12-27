extends SceneTree
## 截圖驗證疾風連斬／劍氣／連珠箭：xvfb-run godot --path . --script tests/screenshot_gale_wave_arrow.gd
## 產出 gale-combo-v1.png（兩段選擇第二擊提示）、sword-wave-v1.png（直線4範圍、敵我紅框）、
## double-arrow-v1.png（射程2-3、兩段選擇）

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
		var swd: Dictionary = scene.units[0]
		swd["name"] = "劍士"
		swd["skills"] = ["gale_combo", "sword_wave"]
		swd["pos"] = Vector2i(3, 4)
		swd["mp"] = 300
		swd["max_mp"] = 300
		scene.units[1]["pos"] = Vector2i(5, 4) # 劍氣東2（隊友紅框警示）
		scene.units[2]["pos"] = Vector2i(1, 1)
		scene.units[3]["pos"] = Vector2i(1, 7)
		scene.units[4]["pos"] = Vector2i(4, 4) # 相鄰敵人（疾風連斬第一擊）
		scene.units[5]["pos"] = Vector2i(3, 3) # 相鄰敵人（第二擊可換）
		scene.units[6]["pos"] = Vector2i(6, 4) # 劍氣東3
		scene.units[7]["pos"] = Vector2i(7, 4) # 劍氣東4
		scene._select(swd)
		scene._on_skill_chosen("gale_combo")
		# 模擬點第一目標，進入第二擊選擇
		scene.pending_combo_target = scene.units[4]
		scene._update_status("%s：疾風連斬 — 再點第二擊目標（可同目標、可換目標）；右鍵取消" % swd["name"])
		scene.queue_redraw()
	if frames == 20:
		_save("gale-combo-v1.png")
		scene._on_skill_chosen("sword_wave")
	if frames == 30:
		_save("sword-wave-v1.png")
		var arc: Dictionary = scene.units[2]
		arc["name"] = "弓手"
		arc["skills"] = ["double_arrow"]
		arc["pos"] = Vector2i(2, 4)
		arc["mp"] = 240
		arc["max_mp"] = 240
		arc["min_range"] = 2
		arc["max_range"] = 3
		scene.units[0]["pos"] = Vector2i(1, 1)
		scene.units[1]["pos"] = Vector2i(1, 7)
		scene.units[4]["pos"] = Vector2i(4, 4) # 射程2
		scene.units[5]["pos"] = Vector2i(2, 2) # 射程2
		scene.units[6]["pos"] = Vector2i(5, 4) # 射程3
		scene.units[7]["pos"] = Vector2i(3, 4) # 貼身不可選
		scene._select(arc)
		scene._on_skill_chosen("double_arrow")
	if frames == 40:
		_save("double-arrow-v1.png")
		print("SCREENSHOTS SAVED gale/wave/arrow")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
