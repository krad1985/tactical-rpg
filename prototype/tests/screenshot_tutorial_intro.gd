extends SceneTree
## 教學戰出戰前畫面簡化驗證：xvfb-run godot --path . --script tests/screenshot_tutorial_intro.gd
## 只留場地／對手／開始戰鬥，不列本隊 6 人資訊。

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

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	match step:
		1:
			scene._start_new_game()
			scene._show_battle_intro()
			var texts: Array = []
			for n in scene.screen_nodes:
				if n is Label or n is Button:
					texts.append(n.text)
			var joined := "\n".join(texts)
			check("擂台" in joined, "顯示場地擂台")
			check("新手教官隊" in joined, "顯示對手新手教官隊")
			check("開始戰鬥" in joined, "有開始戰鬥按鈕")
			check("隊伍" not in joined and "HP" not in joined and "Lv" not in joined, "不列本隊資訊")
			for m in scene.party:
				check(m["name"] not in joined, "不列隊員 %s" % m["name"])
		2:
			_save("tutorial-intro-simple-v1.png")
			print("TUTORIAL INTRO SHOT DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
