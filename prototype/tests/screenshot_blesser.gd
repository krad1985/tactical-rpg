extends SceneTree
## 截圖驗證鼓舞／疾風祝福／鐵壁祝福：xvfb-run godot --path . --script tests/screenshot_blesser.gd
## 產出 blesser-buffs-v1.png（鼓舞範圍紅格＋隊友紅框＋增益標籤攻/速/防＋資訊增益狀態）

var frames := 0
var scene: Node

func _initialize() -> void:
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 10:
		scene._start_new_game()
		scene._start_battle("tutorial")
		scene.rng.seed = 7
		scene.map_rows = [
			"............",
			"............",
			"............",
			"............",
			".....GG.....",
			"............",
			"............",
			"............",
			"............",
		]
		var blesser: Dictionary = scene.units[3]
		blesser["name"] = "奧托"
		blesser["job"] = "祝福者"
		blesser["skills"] = ["inspire", "swift_blessing", "aegis_blessing"]
		blesser["items"] = ["bless_talisman", "cloth"]
		blesser["pos"] = Vector2i(2, 3)
		blesser["hp"] = 200
		blesser["max_hp"] = 200
		blesser["mp"] = 360
		blesser["max_mp"] = 360
		blesser["acted"] = false
		# 三種增益隊友：攻+3／速+2／防+4 標籤
		var inspired: Dictionary = scene.units[0]
		inspired["name"] = "洛恩"
		inspired["pos"] = Vector2i(3, 3)
		Rules.apply_buff(inspired, "atk", Rules.INSPIRE_ATK)
		var swifted: Dictionary = scene.units[1]
		swifted["name"] = "巴爾特"
		swifted["pos"] = Vector2i(2, 5)
		Rules.apply_buff(swifted, "move", Rules.SWIFT_MOVE)
		Rules.apply_buff(swifted, "def", Rules.AEGIS_DEF)
		scene.units[2]["pos"] = Vector2i(0, 7)
		for i in range(4, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(10, i - 3)
		scene._select(blesser)
		scene._on_skill_chosen("inspire")
		print("INSPIRE targets=", scene.targets.map(func(u: Dictionary) -> String: return u["name"]))
		scene._refresh_info(swifted)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("blesser-buffs-v1.png")
		print("SCREENSHOTS SAVED blesser")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
