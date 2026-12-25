extends SceneTree
## 道具方案A第二批整裝截圖：xvfb-run godot --path . --script tests/screenshot_items_b2.gd
## 99種道具表塞進720高（補滿方案後）、36件新圖示載入、hover說明（數值不重述）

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

const NEW_ITEMS := ["short_sword", "long_spear", "war_hammer", "tower_shield", "short_bow", "guardian_staff",
	"heavy_crossbow", "hawk_bow", "wooden_heal_staff", "guardian_emblem", "battle_tome", "far_heal_staff",
	"coarse_cloth", "padded_armor", "patrol_leather", "swift_leather", "mage_robe", "bronze_armor",
	"cavalry_armor", "heavy_plate", "power_bracer", "stamina_belt", "mana_earring", "defense_brooch",
	"focus_headband", "heal_gloves", "apprentice_badge", "old_talisman", "element_ring",
	"archer_finger_guard", "tough_necklace", "lucky_coin", "first_aid_kit"]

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
			check(icons_ok and NEW_ITEMS.size() == 33, "第二批33件圖示皆可載入（去3工具）")
			check(Data.ITEMS.size() == 99 and Data.collection_target() == 60, "道具池99種、收集目標60")
			scene._start_new_game()
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._toggle_candidate(scene.candidates[1]["name"])
			scene._confirm_recruit()
			scene.seen_items = []
			for e in Data.ITEMS:
				scene.seen_items.append(e[0])
				scene.inventory[e[0]] = 1
			scene.party[0]["items"] = ["long_spear", "swift_leather", "power_bracer", "first_aid_kit"]
			scene.loadout_idx = 0
			scene.loadout_tab = "items"
			scene._show_loadout()
		2:
			_save("items-b2-loadout-v1.png")
			# hover 說明檢查：新工具說明含效果、數值型飾品說明不重述數值（實際影響另列）
			var aid_tip: String = scene._item_tip(Data.item_by_id("first_aid_kit"))
			check(aid_tip.contains("急救包") and aid_tip.contains("回復"), "急救包說明含效果")
			var bracer_tip: String = scene._item_tip(Data.item_by_id("power_bracer"))
			check(bracer_tip.contains("基礎飾品（不限量）") and bracer_tip.contains("攻擊+10"), "力量護腕說明標基礎飾品＋實際影響")
			print("ITEMS B2 SHOTS DONE failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
