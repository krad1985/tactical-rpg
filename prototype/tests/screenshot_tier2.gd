extends SceneTree
const Flow = preload("res://scripts/flow.gd")
const Data = preload("res://scripts/data.gd")
## 二級拍板截圖：xvfb-run godot --path . --script tests/screenshot_tier2.gd
## 教學整裝／技能直接換／招募空系不顯示／小酒館傳聞／城鎮去處／成就清單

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
			scene.candidates = [Flow.RECRUIT_POOL[0], Flow.RECRUIT_POOL[2], Flow.RECRUIT_POOL[4]]
			scene.chosen = [scene.candidates[0]["name"], scene.candidates[1]["name"]]
			scene._confirm_recruit()
			for i in range(4):
				scene._toggle_supply(scene.supply_choices[i * 2])
			scene._confirm_supply()
		2:
			_save("tier2-supply-result-v2.png")
			scene.loadout_context = "tutorial"
			scene.loadout_tab = "items"
			scene.loadout_idx = 0
			scene._show_loadout()
		3:
			_save("tier2-tutorial-loadout-v2.png")
			# 技能格滿直接換：洛恩技能格5，填滿後點新技能選取
			scene.loadout_context = "town"
			scene.loadout_tab = "skills"
			scene.party[0]["level"] = 7
			scene.party[0]["skills"] = ["劍士_1", "劍士_2", "劍士_3", "劍士_4", "passive_atk"]
			scene._handle_icon_click({"type": "skill", "id": "重裝_1", "label": Data.skill_by_id("重裝_1")["name"]})
		4:
			_save("tier2-skill-swap-picked-v2.png")
			scene._handle_icon_click({"type": "skill", "id": "劍士_2", "label": Data.skill_by_id("劍士_2")["name"]})
			print("TIER2 swap skills=", scene.party[0]["skills"])
		5:
			_save("tier2-skill-swap-done-v2.png")
			# 招募：近戰池全加入後只剩遠攻／輔助兩系按鈕
			for c in Flow.RECRUIT_POOL:
				if c["branch"] == "近戰":
					scene.party.append(Data.make_member(c, true))
			scene.recruit_done = false
			scene.town_candidate = {}
			scene._show_town_recruit()
		6:
			_save("tier2-recruit-empty-branch-v2.png")
			scene.round_idx = 0
			scene.schedule = Flow.make_schedule(scene.rng)
			scene._show_tavern()
		7:
			_save("tier2-tavern-rumors-v2.png")
			scene.town_place_idx = 0
			scene._show_town_places()
		8:
			_save("tier2-town-places-v2.png")
			scene.deployed = []
			for i in range(6):
				scene.deployed.append(scene.party[i]["name"])
			scene.achievements_owned = ["wanbao"]
			scene.run_tracking = {"ally_downed_main": false, "outside_actions": 3, "total_actions": 4, "all_outside_failed": false}
			scene._show_achievements()
		9:
			_save("tier2-achievements-v2.png")
			print("TIER2 SHOTS DONE")
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
