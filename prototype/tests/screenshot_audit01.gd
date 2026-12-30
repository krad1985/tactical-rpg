extends SceneTree
const Flow = preload("res://scripts/flow.gd")
## Friday 總檢第1段截圖：xvfb-run godot --path . --script tests/screenshot_audit01.gd
## 開場招募（同職業兩位＋輔助）／公會補給／團名輸入，現況畫面。

var frames := 0
var step := 0
var scene: Node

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
			# 諾亞、芙蕾（同為元素法師）＋奧托（祝福者）：第一次玩最難分辨的組合
			scene.candidates = [Flow.RECRUIT_POOL[0], Flow.RECRUIT_POOL[1], Flow.RECRUIT_POOL[2]]
			scene.chosen = []
			scene._show_recruit()
		2:
			_save("audit01b-recruit-v1.png")
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._toggle_candidate(scene.candidates[2]["name"])
		3:
			_save("audit01b-recruit-chosen-v1.png")
			scene._confirm_recruit()
		4:
			_save("audit01b-supply-v1.png")
			scene._toggle_supply(scene.supply_choices[0])
			scene._toggle_supply(scene.supply_choices[2])
			scene._toggle_supply(scene.supply_choices[5])
			scene._toggle_supply(scene.supply_choices[7])
		5:
			_save("audit01b-supply-picked-v1.png")
			scene._confirm_supply()
		6:
			_save("audit01b-supply-result-v1.png")
			scene._show_party_name_input()
		7:
			_save("audit01b-party-name-v1.png")
			print("AUDIT01 SHOTS DONE party=", scene.party.size())
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
