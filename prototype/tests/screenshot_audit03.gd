extends SceneTree
const Flow = preload("res://scripts/flow.gd")
## Friday 總檢第3段截圖：xvfb-run godot --path . --script tests/screenshot_audit03b.gd
## 戰後選道具8選4：教學戰後第一次掉落（招募諾亞＋奧托、補給選前4件後）

const PREFIX := "audit03b"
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
			scene.party.append(Data.make_member(Flow.RECRUIT_POOL[0], true)) # 諾亞 元素法師
			scene.party.append(Data.make_member(Flow.RECRUIT_POOL[2], true)) # 奧托 祝福者
			scene.supply_selected = Data.GUILD_SUPPLY_ITEMS.slice(0, 4)
			var assigned := Data.grant_guild_supply(scene.party, scene.inventory, scene.supply_selected)
			Data.fill_basic_accessories(scene.party, scene.inventory, scene.party)
			print("SUPPLY assigned=", assigned)
			for m in scene.party:
				var names: Array = []
				for iid in m["items"]:
					names.append(Data.item_by_id(iid)["name"] + "(" + Data.item_fx_text(Data.item_by_id(iid)) + ")")
				print("PARTY ", m["name"], " ", m["branch"], "/", m["job"], " slots=", Data.item_slots(m), " items=", names)
			print("INVENTORY ", scene.inventory)
			print("COLLECTED ", Data.collected_kinds(scene.inventory), "/", Data.collection_target())
			scene.rng.seed = 20261230
			scene.drop_kind = "tutorial"
			scene.drop_round = 0
			scene.pending_post_dialogue = ["14_after"]
			scene._show_drops()
			for cid in scene.drop_choices:
				var it := Data.item_by_id(cid)
				print("CHOICE ", cid, " ", it["name"], " kind=", it["kind"], " limit=", it["limit"], " pool=", it["pool"], " fx=", Data.item_fx_text(it), " desc=", Data.item_description(it), " owned=", int(scene.inventory.get(cid, 0)))
		2:
			_save(PREFIX + "-drops-v1.png")
			# hover 第一張卡看 tooltip 全文
			for n in scene.screen_nodes:
				if n is Panel and n.has_meta("tip"):
					scene._show_tooltip(n)
					print("TOOLTIP ", str(n.get_meta("tip")).replace("\n", " | "))
					break
		3:
			_save(PREFIX + "-hover-v1.png")
			scene._hide_tooltip()
			# 選滿4件、再點第5件（應無反應）、取消1件改選另一件
			for i in range(4):
				scene._toggle_drop(scene.drop_choices[i])
			print("SELECTED4 ", scene.drop_selected)
			scene._toggle_drop(scene.drop_choices[4])
			print("AFTER 5TH CLICK ", scene.drop_selected)
		4:
			_save(PREFIX + "-selected4-v1.png")
			scene._toggle_drop(scene.drop_choices[0])
			scene._toggle_drop(scene.drop_choices[4])
			print("AFTER SWAP ", scene.drop_selected)
			# 卡面文字逐張印出查截斷
			for n in scene.screen_nodes:
				if n is Panel and n.has_meta("tip"):
					for c in n.get_children():
						if c is Label and c.size.x > 200:
							print("CARD | ", c.text.replace("\n", " / "))
			# 長說明最壞情況：手動排一組說明最長的道具看裁切
			scene.drop_choices = ["fire_arrow", "hourglass", "heavy_trap_tool", "dense_fog_device", "scope", "wind_wings", "phoenix_feather", "lucky_dice"]
			scene.drop_selected = []
			scene._render_drops()
		5:
			_save(PREFIX + "-longdesc-v1.png")
			scene._show_guild_supply()
		6:
			_save(PREFIX + "-supply-v1.png")
			print("AUDIT03 SHOTS DONE")
			return true
	return false

func _save(name: String) -> void:
	var dir := ProjectSettings.globalize_path("res://../screenshots")
	DirAccess.make_dir_recursive_absolute(dir)
	var img := root.get_texture().get_image()
	img.save_png(dir + "/" + name)
