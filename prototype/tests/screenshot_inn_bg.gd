extends SceneTree
## 艾莉絲旅店背景驗證：xvfb-run godot --path . --script tests/screenshot_inn_bg.gd
## 地點拜訪邀請（旅店）＋對話 28_b（旅店桌邊）背景。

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

func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("../screenshots/%s.png" % name)
	print("saved ", name)

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	match step:
		1:
			scene._start_new_game()
			scene.actions_left = 4
			scene._show_side_invite("alice")
			check(scene._screen_bg_key() == "inn", "艾莉絲邀請畫面用旅店背景")
			check(scene._bg_texture("inn") != null, "旅店背景圖載入")
		2:
			_save("inn-bg-invite-v1")
			scene._play_dialogue(["28_b"], func() -> void: pass)
			check(scene._screen_bg_key() == "inn", "28_b 旅店桌邊用旅店背景")
		3:
			_save("inn-bg-dialogue-v1")
			print("failures=", failures)
			return true
	return false
