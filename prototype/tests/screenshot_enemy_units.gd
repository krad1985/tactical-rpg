extends SceneTree
## 對手單位圖補齊驗證：xvfb-run godot --path . --script tests/screenshot_enemy_units.gd
## 雷蒙專屬圖＋九職業通用敵人圖＋野狼；教學戰／主戰鬥／外出平原／外出洞窟截圖。

var frames := 0
var step := 0
var scene: Node
var failures := 0

func check(cond: bool, label: String) -> void:
	if cond:
		print("PASS: ", label)
	else:
		failures += 1
		printerr("FAIL: ", label)

func _check_foes(label: String) -> void:
	for u in scene.units:
		if u["team"] == "enemy":
			check(scene._unit_texture(String(u["name"]), "enemy", String(u["job"])) != null,
				"%s %s（%s）有單位圖" % [label, u["name"], u["job"]])

func _adjacent_foes() -> void:
	# 敵人排相鄰格，檢查白框不黏連
	var spots := [Vector2i(8, 3), Vector2i(9, 3), Vector2i(10, 3), Vector2i(8, 4), Vector2i(9, 4), Vector2i(10, 4)]
	var i := 0
	for u in scene.units:
		if u["team"] == "enemy" and i < spots.size():
			u["pos"] = spots[i]
			i += 1
	scene.selected = scene.units[0]
	scene.queue_redraw()

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	match step:
		1:
			scene._start_new_game()
			check(scene.unit_sticker_mode == 1, "預設純白框描邊")
			for job in ["重裝", "狂戰", "劍士", "弓手", "元素法師", "遊俠", "治療師", "祝福者", "詛咒師"]:
				check(scene._unit_texture("無名敵人", "enemy", job) != null, "通用圖 " + job)
			check(scene._unit_texture("雷蒙", "enemy", "劍士") != null, "雷蒙專屬圖")
			check(scene._unit_texture("野狼群首領", "enemy", "狂戰") != null, "野狼圖")
			scene._start_battle("tutorial")
			_check_foes("教學戰")
			_adjacent_foes()
		2:
			_save("enemy-units-tutorial-v1.png")
			scene.schedule = Flow.make_schedule(scene.rng)
			scene.schedule[0]["venue"] = "森林"
			scene.round_idx = 0
			scene._start_battle("main")
			# 主戰鬥雜兵改成未在教學戰出現的職業，涵蓋九職業通用圖
			var jobs := ["劍士", "狂戰", "遊俠", "祝福者", "詛咒師", "元素法師"]
			var i := 0
			for u in scene.units:
				if u["team"] == "enemy" and i < jobs.size():
					u["name"] = "對手" + jobs[i]
					u["job"] = jobs[i]
					i += 1
			_check_foes("主戰鬥")
			_adjacent_foes()
		3:
			_save("enemy-units-main-v1.png")
			scene._start_battle("outside_plains")
			_check_foes("外出平原")
			_adjacent_foes()
		4:
			_save("enemy-units-plains-v1.png")
			scene._start_battle("outside_cave")
			_check_foes("外出洞窟")
			# 一名敵人倒地，驗證灰化側倒顯示
			for u in scene.units:
				if u["team"] == "enemy":
					u["hp"] = 0
					break
			_adjacent_foes()
		5:
			_save("enemy-units-cave-v1.png")
			print("ENEMY UNITS SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_texture().get_image().save_png(dir + "/" + name)
