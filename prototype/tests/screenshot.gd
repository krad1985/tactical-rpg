extends SceneTree
## 截圖驗證 v3：xvfb-run godot --path . --script tests/screenshot.gd
## 產出 skill-menu.png（技能選單、MP不足變灰）與 skill-range.png（突刺範圍＋重疊顯示）

var frames := 0
var scene: Node

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 10:
		# 巴爾特 MP 只剩 5：盾擊(4)可選、挑釁(8)變灰
		scene.units[1]["mp"] = 5
		scene._select(scene.units[1])
	if frames == 20:
		_save("skill-menu.png")
		# 洛恩突刺：直線兩敵穿透，藍移動/紅技能/紫重疊同時顯示
		scene.units[1]["mp"] = scene.units[1]["max_mp"]
		scene.units[0]["pos"] = Vector2i(7, 4)
		scene.units[4]["pos"] = Vector2i(8, 4)
		scene.units[5]["pos"] = Vector2i(9, 4)
		scene._select(scene.units[0])
		scene._on_skill_chosen("thrust")
	if frames == 30:
		_save("skill-range.png")
		print("SCREENSHOTS SAVED")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
