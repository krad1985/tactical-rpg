extends SceneTree
## 美術第16批截圖：xvfb-run godot --path . --script tests/screenshot_batch16.gd
## 橫向演出：立繪切入前衝＋9類技能特效＋擂台舞台（斬擊／火焰／治療／Boss招牌）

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

func _set_pres(attacker_name: String, attacker_job: String, target_name: String, target_job: String, skill: String, label: String, amount: int, heal: bool, t: float) -> void:
	var atk: Dictionary = scene.units[0].duplicate()
	atk["name"] = attacker_name
	atk["job"] = attacker_job
	var tgt: Dictionary = scene.units[6].duplicate()
	tgt["name"] = target_name
	tgt["job"] = target_job
	scene.state = "presentation"
	scene.pres = {"attacker": atk, "target": tgt, "amount": amount, "heal": heal,
		"skill": skill, "label": label, "t": t, "cast_target": tgt, "crit": false}
	scene._set_battle_ui_visible(false)
	scene.queue_redraw()

func _process(_delta: float) -> bool:
	frames += 1
	if frames % 6 != 0:
		return false
	step += 1
	match step:
		1:
			check(scene.FX_PATHS.size() == 9, "特效9類")
			for key in scene.FX_PATHS:
				check(scene._fx_texture(key) != null, key + " 特效載入")
			check(ResourceLoader.exists(scene.PRES_BG_PATH), "演出舞台背景存在")
			var missing := 0
			for skill_id in scene.SKILL_ICON_PATHS:
				if skill_id not in scene.SKILL_FX:
					missing += 1
			check(missing == 0, "63招技能全有特效分類（缺 %d）" % missing)
			scene._start_new_game()
			scene._toggle_candidate(scene.candidates[0]["name"])
			scene._toggle_candidate(scene.candidates[1]["name"])
			scene._confirm_recruit()
			scene._start_battle("tutorial")
			_set_pres("洛恩", "劍士", "葛拉漢", "重裝", "thrust", "突刺", 128, false, 0.98)
			check(scene._pres_fx_key() == "slash", "突刺用斬擊特效")
		2:
			_save("presentation-slash-v2.png")
			_set_pres("芙蕾", "元素法師", "莫爾嘉娜", "詛咒師", "flame_cross", "烈焰十字", 96, false, 1.05)
			check(scene._pres_fx_key() == "fire", "烈焰十字用火焰特效")
		3:
			_save("presentation-fire-v2.png")
			_set_pres("希雅", "治療師", "洛恩", "劍士", "heal", "治療", 54, true, 1.1)
			check(scene._pres_fx_key() == "heal", "治療用治療特效")
		4:
			_save("presentation-heal-v2.png")
			_set_pres("葛拉漢", "重裝", "巴爾特", "重裝", "", "招牌技能「鐵壁推進」！", 88, false, 1.05)
			scene.pres["attacker"]["signature"] = "鐵壁推進"
			scene.state = "boss_pres"
			check(scene._pres_fx_key() == "earth", "Boss招牌鐵壁推進用大地特效")
			scene.queue_redraw()
		5:
			_save("presentation-boss-v2.png")
			print("BATCH16 SCREENSHOTS SAVED failures=", failures)
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
