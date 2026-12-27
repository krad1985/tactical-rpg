extends SceneTree
## 截圖驗證連鎖祝福／回魔之歌／再行動：xvfb-run godot --path . --script tests/screenshot_blesser2.gd
## 產出 blesser-chain-v2.png（十字預覽＋受惠隊友金框）、blesser-song-v2.png（回魔範圍）、
## blesser-reaction-v2.png（再行動只框已行動隊友）

var frames := 0
var scene: Node
var blesser: Dictionary
var ally_a: Dictionary
var ally_b: Dictionary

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
		]
		blesser = scene.units[3]
		blesser["name"] = "奧托"
		blesser["job"] = "祝福者"
		blesser["skills"] = ["chain_blessing", "mana_song", "re_action"]
		blesser["items"] = ["bless_talisman", "cloth"]
		blesser["pos"] = Vector2i(3, 3)
		blesser["hp"] = 200
		blesser["max_hp"] = 200
		blesser["mp"] = 360
		blesser["max_mp"] = 360
		blesser["acted"] = false
		ally_a = scene.units[0]
		ally_a["name"] = "洛恩"
		ally_a["pos"] = Vector2i(4, 3)
		ally_a["mp"] = 50
		ally_a["max_mp"] = 300
		ally_a["acted"] = true
		ally_b = scene.units[1]
		ally_b["name"] = "巴爾特"
		ally_b["pos"] = Vector2i(4, 2)
		ally_b["mp"] = 80
		ally_b["max_mp"] = 240
		ally_b["acted"] = false
		# 十字內敵人（不受惠）與遠處單位
		scene.units[4]["pos"] = Vector2i(5, 3)
		scene.units[2]["pos"] = Vector2i(0, 7)
		for i in range(5, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(10, i - 4)
		# 已受連鎖祝福的標籤（攻+2／防+2）
		Rules.apply_buff(ally_a, "atk", Rules.CHAIN_ATK)
		Rules.apply_buff(ally_a, "def", Rules.CHAIN_DEF)
		Rules.apply_buff(ally_b, "atk", Rules.CHAIN_ATK)
		Rules.apply_buff(ally_b, "def", Rules.CHAIN_DEF)
		scene._select(blesser)
		scene._on_skill_chosen("chain_blessing")
		scene.hover_tile = Vector2i(4, 3)
		print("CHAIN centers=", scene.skill_tiles_arr.size(), " cross_allies=", Rules.chain_blessing_units(scene.map_rows, blesser, scene.units, Vector2i(4, 3)).map(func(u: Dictionary) -> String: return u["name"]))
		scene._refresh_info(ally_a)
		scene.floaters = []
		scene.queue_redraw()
	if frames == 20:
		_save("blesser-chain-v2.png")
	if frames == 25:
		scene._on_skill_chosen("mana_song")
		print("SONG targets=", scene.targets.map(func(u: Dictionary) -> String: return u["name"]), " castable=", Rules.song_castable(blesser, scene.units))
		scene._refresh_info(blesser)
		scene.queue_redraw()
	if frames == 35:
		_save("blesser-song-v2.png")
	if frames == 40:
		scene._on_skill_chosen("re_action")
		print("REACT targets=", scene.targets.map(func(u: Dictionary) -> String: return u["name"]))
		scene._refresh_info(ally_a)
		scene.queue_redraw()
	if frames == 50:
		_save("blesser-reaction-v2.png")
		print("SCREENSHOTS SAVED blesser2")
		return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
