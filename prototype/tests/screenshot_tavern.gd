extends SceneTree
## 小酒館地點選項截圖檢查：教學後城鎮無小酒館、第1輪後有小酒館＋提示、酒館畫面
## xvfb-run godot --path . --script tests/screenshot_tavern.gd

var frames := 0
var scene: Node
var failures := 0

func check(cond: bool, label: String) -> void:
	if cond:
		print("PASS: ", label)
	else:
		failures += 1
		printerr("FAIL: ", label)

func _has_button(text: String) -> bool:
	for c in scene.get_children():
		if c is Button and c.text == text:
			return true
	return false

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 10:
		scene._start_new_game()
		scene._toggle_candidate(scene.candidates[0]["name"])
		scene._toggle_candidate(scene.candidates[1]["name"])
		scene._confirm_recruit()
		scene._start_battle("tutorial")
		scene._on_direct_victory()
		scene._show_town()
		check(scene.round_idx == 0, "教學後 round_idx=0")
		check(not _has_button("小酒館（行動 -1）"), "教學後城鎮無小酒館")
	if frames == 25:
		_save("tavern-town-before-v1.png")
		scene.round_idx = 1
		scene._show_town()
		check(_has_button("小酒館（行動 -1）"), "第1輪後城鎮有小酒館")
	if frames == 40:
		_save("tavern-town-after-v1.png")
		scene._show_side_invite()
	if frames == 55:
		_save("tavern-inside-v1.png")
		print("TAVERN DONE failures=", failures)
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
