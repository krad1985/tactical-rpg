extends SceneTree
## 美術第6批截圖：xvfb-run godot --path . --script tests/screenshot_batch6.gd
## 特殊人才3人（艾莉絲、奧蘭多、薇爾丹蒂）立繪（對話）＋單位圖（戰鬥）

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
			for n in ["艾莉絲", "奧蘭多", "薇爾丹蒂"]:
				check(scene._portrait_texture(n) != null, n + " 立繪載入")
				check(scene._unit_texture(n) != null, n + " 單位圖載入")
			_show("28_a", 1)
		2:
			check(_has_portrait(), "艾莉絲對話立繪顯示")
			_save("dialogue-portrait-alice-v1.png")
			_show("29_a", 1)
		3:
			check(_has_portrait(), "奧蘭多對話立繪顯示")
			_save("dialogue-portrait-orlando-v1.png")
			_show("30_a", 1)
		4:
			check(_has_portrait(), "薇爾丹蒂對話立繪顯示")
			_save("dialogue-portrait-verdandi-v2.png")
			scene._start_battle("tutorial")
			var names := ["艾莉絲", "奧蘭多", "薇爾丹蒂"]
			for i in range(3):
				scene.units[i]["name"] = names[i]
				scene.units[i]["pos"] = Vector2i(4 + i, 4)
			scene.queue_redraw()
		5:
			_save("battle-units-special-v1.png")
			scene._select(scene.units[1]) # 奧蘭多選取：移動藍格＋金色橢圓框
		6:
			_save("battle-units-special-selected-v1.png")
			print("BATCH6 SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
