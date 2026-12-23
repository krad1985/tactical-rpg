extends SceneTree
const Flow = preload("res://scripts/flow.gd")
## 開頭招募 bug 修復驗證：xvfb-run godot --path . --script tests/screenshot_recruit_fix.gd
## 選一取消改選、換批清零重選、未滿確認無效、選滿確認入隊。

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
			scene.candidates = Flow.RECRUIT_POOL.slice(0, 3)
			scene.chosen = []
			scene._show_recruit()
		2:
			scene._toggle_candidate(scene.candidates[0]["name"])
			check(scene.chosen.size() == 1, "選一位後已選 1/2")
		3:
			_save("recruit-fix-selected1-v1.png")
			# 再點同一位取消，名額釋出改選另外兩位
			scene._toggle_candidate(scene.candidates[0]["name"])
			check(scene.chosen.is_empty(), "再點已選者取消")
			scene._toggle_candidate(scene.candidates[1]["name"])
			scene._toggle_candidate(scene.candidates[2]["name"])
			check(scene.chosen.size() == 2, "取消後改選並選滿")
			scene._toggle_candidate(scene.candidates[0]["name"])
			check(scene.chosen.size() == 2 and scene.candidates[0]["name"] not in scene.chosen, "選滿後第三位不加入")
		4:
			_save("recruit-fix-full-v1.png")
			# 換一批：已選清零，不殘留舊批名字佔名額
			scene._refresh_recruit()
			check(scene.chosen.is_empty(), "換一批已選清零")
			check(scene.candidates.size() == 3, "換一批新候選 3 位")
			# 未選滿確認無效（隊伍仍 4 人）
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._confirm_recruit()
			check(scene.party.size() == 4, "未選滿確認不入隊")
		5:
			_save("recruit-fix-refresh-v1.png")
			# 換批後可重新選滿兩位並確認入隊
			scene._toggle_candidate(scene.candidates[1]["name"])
			check(scene.chosen.size() == 2, "換批後重新選滿兩位")
			scene._confirm_recruit()
			check(scene.party.size() == 6, "選滿確認後隊伍 6 人")
			print("RECRUIT FIX SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
