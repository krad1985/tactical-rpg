extends SceneTree
## 美術第7批截圖：xvfb-run godot --path . --script tests/screenshot_batch7.gd
## 對手隊長5人（葛拉漢、賽拉斯、莫爾嘉娜、凱伊、瑟琳娜）立繪（對話）＋單位圖（戰鬥）

var frames := 0
var step := 0
var scene: Node
var failures := 0
var names := ["葛拉漢", "賽拉斯", "莫爾嘉娜", "凱伊", "瑟琳娜"]
var slugs := ["graham", "silas", "morgana", "kai", "serena"]

func check(cond: bool, label: String) -> void:
	if cond:
		print("PASS: ", label)
	else:
		failures += 1
		printerr("FAIL: ", label)

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _has_portrait() -> bool:
	for n in scene.screen_nodes:
		if n is TextureRect and n.texture != null:
			return true
	return false

func _show(scene_id: String, line_idx: int) -> void:
	scene.dialogue_current_id = scene_id
	scene.dialogue_line_idx = line_idx
	scene._render_dialogue_line()

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	if step == 1:
		scene._start_new_game()
		for n in names:
			check(scene._portrait_texture(n) != null, n + " 立繪載入")
			check(scene._unit_texture(n) != null, n + " 單位圖載入")
		_show("31_葛拉漢_pre", 0)
	elif step >= 2 and step <= 6:
		var i := step - 2
		check(_has_portrait(), names[i] + "對話立繪顯示")
		_save("dialogue-portrait-" + slugs[i] + "-v1.png")
		if i < 4:
			_show("31_" + names[i + 1] + "_pre", 0)
		else:
			scene._start_battle("tutorial")
			for j in range(5):
				scene.units[j]["name"] = names[j]
				scene.units[j]["pos"] = Vector2i(3 + j, 4)
			scene.queue_redraw()
	elif step == 7:
		_save("battle-units-rivals-v1.png")
		scene._select(scene.units[2]) # 莫爾嘉娜選取：移動藍格＋金色橢圓框
	elif step == 8:
		_save("battle-units-rivals-selected-v1.png")
		print("BATCH7 SHOTS DONE failures=", failures)
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
