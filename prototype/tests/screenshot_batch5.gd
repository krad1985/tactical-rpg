extends SceneTree
## 美術第5批截圖：xvfb-run godot --path . --script tests/screenshot_batch5.gd
## 招募池輔助4人（奧托、維拉、莉瑟、馬可）立繪（對話）＋單位圖（戰鬥）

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
			for n in ["奧托", "維拉", "莉瑟", "馬可"]:
				check(scene._portrait_texture(n) != null, n + " 立繪載入")
				check(scene._unit_texture(n) != null, n + " 單位圖載入")
			_show("27_recruit_奧托", 0)
		2:
			check(_has_portrait(), "奧托對話立繪顯示")
			_save("dialogue-portrait-otto-v1.png")
			_show("27_recruit_維拉", 0)
		3:
			check(_has_portrait(), "維拉對話立繪顯示")
			_save("dialogue-portrait-vera-v1.png")
			_show("27_recruit_莉瑟", 0)
		4:
			check(_has_portrait(), "莉瑟對話立繪顯示")
			_save("dialogue-portrait-lise-v1.png")
			_show("27_recruit_馬可", 0)
		5:
			check(_has_portrait(), "馬可對話立繪顯示")
			_save("dialogue-portrait-marco-v1.png")
			scene._start_battle("tutorial")
			var names := ["奧托", "維拉", "莉瑟", "馬可"]
			for i in range(4):
				scene.units[i]["name"] = names[i]
				scene.units[i]["pos"] = Vector2i(3 + i, 4)
			scene.queue_redraw()
		6:
			_save("battle-units-support-v1.png")
			scene._select(scene.units[2]) # 莉瑟選取：移動藍格＋金色橢圓框
		7:
			_save("battle-units-support-selected-v1.png")
			print("BATCH5 SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
