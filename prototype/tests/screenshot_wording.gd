extends SceneTree
## 文字修正截圖檢查：掉落選道具（工具說明）與城鎮招募（職業類別）
## xvfb-run godot --path . --script tests/screenshot_wording.gd

var frames := 0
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
	if frames == 10:
		scene._start_new_game()
		scene._toggle_candidate(scene.candidates[0]["name"])
		scene._toggle_candidate(scene.candidates[1]["name"])
		scene._confirm_recruit()
		scene._start_battle("tutorial")
		scene._on_direct_victory()
		scene._show_drops()
		# 指定候選含工具，檢查說明文字
		scene.drop_choices = ["trap_tool", "fire_oil", "rope", "heal_totem", "smoke_tool", "barricade_tool"]
		scene.drop_selected = []
		scene._show_drops()
		var desc: String = Data.item_description(Data.item_by_id("trap_tool"))
		check("不另開行動" not in desc and "遊俠職業裝備時改為加強效果" in desc, "工具說明改加強效果說法")
	if frames == 25:
		_save("wording-drops-v1.png")
		scene._show_town()
		scene.recruit_done = false
		scene.town_candidate = {}
		scene._show_town_recruit()
	if frames == 40:
		_save("wording-recruit-v1.png")
		print("WORDING DONE failures=", failures)
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
