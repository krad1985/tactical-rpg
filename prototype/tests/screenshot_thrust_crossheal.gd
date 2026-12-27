extends SceneTree
## 突刺單方向預覽／範圍治療中心十字／整裝剩餘格數截圖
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
		scene.map_rows = ["............","............","............","............","............","............","............","............","............"]
		var lorn: Dictionary = scene.units[0]
		lorn["pos"] = Vector2i(3, 4); lorn["skills"] = ["thrust"]; lorn["mp"] = 300; lorn["acted"] = false
		scene.units[1]["pos"] = Vector2i(0, 8)
		scene.units[2]["pos"] = Vector2i(1, 8)
		var healer: Dictionary = scene.units[3]
		healer["pos"] = Vector2i(3, 7); healer["hp"] = 100
		for i in range(4, scene.units.size()):
			scene.units[i]["pos"] = Vector2i(5 + i, 4) if i < 6 else Vector2i(3, 2)
		scene._select(lorn)
		scene._on_skill_chosen("thrust")
		scene.hover_tile = Vector2i(4, 4)
		scene.queue_redraw()
	if frames == 20:
		_save("thrust-single-dir-v1.png")
		var healer2: Dictionary = scene.units[3]
		healer2["skills"] = ["cross_heal"]; healer2["mp"] = 400; healer2["acted"] = false
		scene.units[0]["hp"] = 100
		scene._select(healer2)
		scene._on_skill_chosen("cross_heal")
		scene.hover_tile = Vector2i(3, 5)
		scene.queue_redraw()
	if frames == 30:
		_save("cross-heal-center-v1.png")
		scene._show_loadout()
	if frames == 40:
		_save("loadout-remaining-v1.png")
		print("SCREENSHOTS SAVED thrust-crossheal-loadout")
		return true
	return false
func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	root.get_texture().get_image().save_png(dir + "/" + name)
