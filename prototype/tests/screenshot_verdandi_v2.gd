extends SceneTree
## 薇爾丹蒂 v2 截圖：xvfb-run godot --path . --script tests/screenshot_verdandi_v2.gd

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

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	match step:
		1:
			scene._start_new_game()
			check(scene._portrait_texture("薇爾丹蒂") != null, "薇爾丹蒂 v2 立繪載入")
			check(scene._unit_texture("薇爾丹蒂") != null, "薇爾丹蒂 v2 單位圖載入")
			scene.dialogue_current_id = "30_a"
			scene.dialogue_line_idx = 1
			scene._render_dialogue_line()
		2:
			check(_has_portrait(), "薇爾丹蒂對話立繪顯示")
			_save("dialogue-portrait-verdandi-v2.png")
			scene._start_battle("tutorial")
			var names := ["艾莉絲", "薇爾丹蒂", "奧蘭多"]
			for i in range(3):
				scene.units[i]["name"] = names[i]
				scene.units[i]["pos"] = Vector2i(4 + i, 4)
			scene.queue_redraw()
		3:
			_save("battle-units-verdandi-v2.png")
			scene._select(scene.units[1])
		4:
			_save("battle-units-verdandi-v2-selected.png")
			print("VERDANDI V2 SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
