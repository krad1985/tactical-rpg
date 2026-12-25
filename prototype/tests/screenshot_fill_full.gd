extends SceneTree
## 前期填滿截圖：最差編成（重裝+弓手）開局補給後全滿，整裝看弓手7格
var frames := 0
var step := 0
var scene: Node
var failures := 0
func check(cond: bool, label: String) -> void:
	if cond: print("PASS: ", label)
	else:
		failures += 1
		printerr("FAIL: ", label)
func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0: return false
	step += 1
	match step:
		1:
			scene._start_new_game()
			scene.candidates = [Flow.RECRUIT_POOL[6], Flow.RECRUIT_POOL[5], Flow.RECRUIT_POOL[0]]
			scene.chosen = []
			scene._toggle_candidate("葛倫")
			scene._toggle_candidate("琳恩")
			scene._confirm_recruit()
			for k in range(4):
				scene._toggle_supply(scene.supply_choices[k])
		2:
			_save("fill-full-supply-v1.png")
			scene._confirm_supply()
			var slots := 0
			var equipped := 0
			for m in scene.party:
				slots += Data.item_slots(m)
				equipped += m["items"].size()
			check(slots == 35 and equipped == 35, "最差編成35格開局補給後全滿（第1章主戰前空格0）")
			scene.loadout_idx = 5
			scene.loadout_tab = "items"
			scene._show_loadout()
		3:
			_save("fill-full-loadout-v1.png")
			print("FILL FULL SHOTS DONE failures=", failures)
			return true
	return false
func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_texture().get_image().save_png(dir + "/" + name)
