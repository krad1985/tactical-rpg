extends SceneTree
## 美術第4批截圖：xvfb-run godot --path . --script tests/screenshot_batch4.gd
## 招募池遠攻4人（諾亞、芙蕾、琳恩、柯爾）立繪（對話）＋單位圖（戰鬥）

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
			for n in ["諾亞", "芙蕾", "琳恩", "柯爾"]:
				check(scene._portrait_texture(n) != null, n + " 立繪載入")
				check(scene._unit_texture(n) != null, n + " 單位圖載入")
			_show("26_recruit_諾亞", 0)
		2:
			check(_has_portrait(), "諾亞對話立繪顯示")
			_save("dialogue-portrait-noah-v1.png")
			_show("26_recruit_芙蕾", 0)
		3:
			check(_has_portrait(), "芙蕾對話立繪顯示")
			_save("dialogue-portrait-fray-v1.png")
			_show("27_recruit_琳恩", 0)
		4:
			check(_has_portrait(), "琳恩對話立繪顯示")
			_save("dialogue-portrait-lynn-v1.png")
			_show("27_recruit_柯爾", 0)
		5:
			check(_has_portrait(), "柯爾對話立繪顯示")
			_save("dialogue-portrait-cole-v1.png")
			scene._start_battle("tutorial")
			var names := ["諾亞", "芙蕾", "琳恩", "柯爾"]
			for i in range(4):
				scene.units[i]["name"] = names[i]
				scene.units[i]["pos"] = Vector2i(3 + i, 4)
			scene.queue_redraw()
		6:
			_save("battle-units-ranged-v1.png")
			scene._select(scene.units[2]) # 琳恩選取：移動藍格＋金色橢圓框
		7:
			_save("battle-units-ranged-selected-v1.png")
			print("BATCH4 SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
