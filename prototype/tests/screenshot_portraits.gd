extends SceneTree
## 對話立繪截圖（美術第1批）：xvfb-run godot --path . --script tests/screenshot_portraits.gd
## 報名場台詞依序：旁白、佩菈、米菈、希雅、巴爾特、洛恩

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
			check(scene.screen == "dialogue", "新遊戲進對話")
		2:
			check(not _has_portrait(), "旁白無立繪")
			_save("dialogue-portrait-narration-v1.png")
			scene._advance_dialogue() # 佩菈（尚無立繪）
			check(not _has_portrait(), "無立繪說話者維持純文字")
			scene._advance_dialogue() # 米菈
		3:
			check(_has_portrait(), "米菈立繪顯示")
			_save("dialogue-portrait-mira-v2.png")
			scene._advance_dialogue() # 希雅
		4:
			check(_has_portrait(), "希雅立繪顯示")
			_save("dialogue-portrait-shia-v1.png")
			scene._advance_dialogue() # 巴爾特
		5:
			check(_has_portrait(), "巴爾特立繪顯示")
			_save("dialogue-portrait-balt-v1.png")
			scene._advance_dialogue() # 洛恩
		6:
			check(_has_portrait(), "洛恩立繪顯示")
			_save("dialogue-portrait-lorn-v2.png")
			print("PORTRAIT SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
