extends SceneTree
## 美術第3批截圖：xvfb-run godot --path . --script tests/screenshot_batch3.gd
## 佩菈、雷蒙與招募池近戰4人立繪（對話）＋近戰4人單位圖（戰鬥）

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
	match step:
		1:
			scene._start_new_game()
			for n in ["佩菈", "雷蒙", "賽恩", "葛倫", "塔妮亞", "尤金"]:
				check(scene._portrait_texture(n) != null, n + " 立繪載入")
			for n in ["賽恩", "葛倫", "塔妮亞", "尤金"]:
				check(scene._unit_texture(n) != null, n + " 單位圖載入")
			_show("13_register", 1) # 佩菈
		2:
			check(_has_portrait(), "佩菈對話立繪顯示")
			_save("dialogue-portrait-perla-v1.png")
			_show("14_after", 1) # 雷蒙
		3:
			check(_has_portrait(), "雷蒙對話立繪顯示")
			_save("dialogue-portrait-raymond-v1.png")
			_show("26_recruit_賽恩", 0)
		4:
			check(_has_portrait(), "賽恩對話立繪顯示")
			_save("dialogue-portrait-sain-v1.png")
			_show("26_recruit_葛倫", 0)
		5:
			check(_has_portrait(), "葛倫對話立繪顯示")
			_save("dialogue-portrait-glenn-v1.png")
			_show("26_recruit_塔妮亞", 0)
		6:
			check(_has_portrait(), "塔妮亞對話立繪顯示")
			_save("dialogue-portrait-tania-v1.png")
			_show("26_recruit_尤金", 0)
		7:
			check(_has_portrait(), "尤金對話立繪顯示")
			_save("dialogue-portrait-eugene-v1.png")
			scene._start_battle("tutorial")
			var names := ["賽恩", "葛倫", "塔妮亞", "尤金"]
			for i in range(4):
				scene.units[i]["name"] = names[i]
				scene.units[i]["pos"] = Vector2i(3 + i, 4)
			scene.queue_redraw()
		8:
			_save("battle-units-melee-v1.png")
			scene._select(scene.units[1]) # 葛倫選取：移動藍格＋金色橢圓框
		9:
			_save("battle-units-melee-selected-v1.png")
			print("BATCH3 SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
