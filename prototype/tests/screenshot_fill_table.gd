extends SceneTree
## 道具表補滿方案截圖：99種、每列11格全滿、格高40、防具合併分區
## xvfb-run godot --path . --script tests/screenshot_fill_table.gd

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

const NEW_ITEMS := ["knight_sword", "element_book", "prayer_book", "hunter_cloak", "priest_robe", "guardian_pendant"]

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
			var icons_ok := true
			for iid in NEW_ITEMS:
				if scene._item_icon_texture(iid) == null:
					icons_ok = false
					printerr("missing icon: ", iid)
			check(icons_ok, "補滿方案6件新圖示皆可載入")
			check(Data.ITEMS.size() == 99 and Data.collection_target() == 60, "道具池99種、收集目標60")
			scene._start_new_game()
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._toggle_candidate(scene.candidates[1]["name"])
			scene._confirm_recruit()
			scene.seen_items = []
			for e in Data.ITEMS:
				scene.seen_items.append(e[0])
				scene.inventory[e[0]] = 1
			# 選遠攻角色：獵手斗篷可裝、祭司長袍灰格（限輔助）
			for i in range(scene.party.size()):
				if String(Data.JOBS[scene.party[i]["job"]]["branch"]) == "遠攻":
					scene.loadout_idx = i
					break
			scene.party[scene.loadout_idx]["items"] = ["hawk_bow", "hunter_cloak", "guardian_pendant"]
			scene.loadout_tab = "items"
			scene._show_loadout()
		2:
			_save("fill-table-full-v1.png")
			var cloak_tip: String = scene._item_tip(Data.item_by_id("hunter_cloak"))
			check(cloak_tip.contains("限遠攻職業") and cloak_tip.contains("HP上限+110"), "獵手斗篷說明含限制與實際影響")
			var robe_reason: String = Data.can_equip_item(scene.party[scene.loadout_idx], Data.item_by_id("priest_robe"), scene.inventory, scene.party)
			check(robe_reason == "限輔助職業", "祭司長袍對遠攻灰格原因正確")
			print("FILL TABLE SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
