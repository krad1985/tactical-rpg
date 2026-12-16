extends SceneTree
## 規則層 headless 測試：godot --headless --path . --script tests/run_tests.gd

var failures := 0

func check(cond: bool, label: String) -> void:
	if cond:
		print("PASS: ", label)
	else:
		failures += 1
		printerr("FAIL: ", label)

func _init() -> void:
	var map := [
		".....",
		".FF..",
		".F.R.",
		".....",
	]
	var hero := {"name": "洛恩", "team": "ally", "pos": Vector2i(0, 1), "hp": 26, "atk": 11, "def": 5, "move": 3, "min_range": 1, "max_range": 1}
	var foe := {"name": "敵", "team": "enemy", "pos": Vector2i(4, 1), "hp": 20, "atk": 10, "def": 4, "move": 3, "min_range": 1, "max_range": 1}
	var units := [hero, foe]

	var reach := Rules.move_range(map, hero, units)
	check(reach.has(Vector2i(0, 1)), "起點可停留")
	check(reach.has(Vector2i(1, 1)), "森林可進入（成本2）")
	check(not reach.has(Vector2i(3, 2)), "岩石不可進入")
	check(not reach.has(Vector2i(4, 1)), "移動力不足到不了遠處")

	var tiles := Rules.range_tiles(map, Vector2i(2, 2), 2, 3)
	check(not tiles.has(Vector2i(2, 2)) and not tiles.has(Vector2i(3, 2)), "弓手射程下限2：貼身不在範圍")
	check(tiles.has(Vector2i(4, 2)) and tiles.has(Vector2i(2, 0)), "射程2-3涵蓋正確")

	# 森林防禦 +2：11 - 4 - 2 = 5；平地：11 - 4 = 7
	var foe_forest := foe.duplicate()
	foe_forest["pos"] = Vector2i(1, 1)
	check(Rules.damage(map, hero, foe_forest) == 5, "森林防禦修正")
	check(Rules.damage(map, hero, foe) == 7, "平地傷害公式")

	var decision := Rules.enemy_decide(map, foe, units)
	check(decision["target"] == null, "打不到時不攻擊")
	check(Rules.manhattan(decision["move_to"], hero["pos"]) < Rules.manhattan(foe["pos"], hero["pos"]), "AI 朝最近我方靠近")

	var foe_near := foe.duplicate()
	foe_near["pos"] = Vector2i(1, 0)
	var units2 := [hero, foe_near]
	var d2 := Rules.enemy_decide(map, foe_near, units2)
	check(d2["target"] == hero, "AI 在射程內會攻擊")

	# 治療者可治療自己（射程含自身格），滿血時不列入目標
	var healer := {"name": "希雅", "team": "ally", "pos": Vector2i(0, 3), "hp": 12, "max_hp": 20, "atk": 8, "def": 3, "move": 5, "min_range": 1, "max_range": 2, "healer": true}
	var hurt_ally := {"name": "洛恩", "team": "ally", "pos": Vector2i(0, 1), "hp": 10, "max_hp": 26, "atk": 11, "def": 5, "move": 5, "min_range": 1, "max_range": 1, "healer": false}
	var heal_units := [healer, hurt_ally, foe]
	check(Rules.effective_min_range(healer) == 0, "治療有效射程下限為0")
	var heal_targets := Rules.action_targets(healer, heal_units)
	check(healer in heal_targets, "治療目標包含自己")
	check(hurt_ally in heal_targets, "治療目標包含射程內隊友")
	check(foe not in heal_targets, "治療目標不含敵方")
	healer["hp"] = 20
	check(healer not in Rules.action_targets(healer, heal_units), "滿血時自己不列入治療目標")
	check(Rules.range_tiles(map, healer["pos"], Rules.effective_min_range(healer), 2).has(healer["pos"]), "治療範圍顯示含自身格")

	check(Rules.check_victory(units) == "", "雙方存活未分勝負")
	foe["hp"] = 0
	check(Rules.check_victory(units) == "win", "敵全滅判定勝利")

	# ---- v3 技能測試 ----
	var smap := [
		".........",
		".........",
		"....R....",
		".........",
		".........",
	]
	var lorn := {"name": "洛恩", "team": "ally", "pos": Vector2i(2, 2), "hp": 15, "max_hp": 26, "mp": 30, "max_mp": 30, "atk": 11, "def": 5, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var e1 := {"name": "敵1", "team": "enemy", "pos": Vector2i(3, 2), "hp": 20, "max_hp": 20, "mp": 20, "max_mp": 20, "atk": 10, "def": 4, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var e2 := {"name": "敵2", "team": "enemy", "pos": Vector2i(4, 2), "hp": 20, "max_hp": 20, "mp": 20, "max_mp": 20, "atk": 10, "def": 4, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var e_diag := {"name": "敵斜", "team": "enemy", "pos": Vector2i(3, 3), "hp": 20, "max_hp": 20, "mp": 20, "max_mp": 20, "atk": 10, "def": 4, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var sunits := [lorn, e1, e2, e_diag]

	# 突刺：直線2格穿透，斜格不在範圍；施放同時打中直線兩敵、扣MP
	var thrust_tiles := Rules.skill_tiles(smap, lorn, "thrust")
	check(Vector2i(4, 2) in thrust_tiles and Vector2i(3, 3) not in thrust_tiles and Vector2i(5, 2) not in thrust_tiles, "突刺直線2格範圍")
	var thrust_targets := Rules.skill_targets(smap, lorn, sunits, "thrust")
	check(e1 in thrust_targets and e2 in thrust_targets and e_diag not in thrust_targets, "突刺穿透目標")
	Rules.apply_skill(smap, lorn, e1, sunits, "thrust")
	check(e1["hp"] < 20 and e2["hp"] < 20 and e_diag["hp"] == 20, "突刺同時傷害直線兩敵")
	check(lorn["mp"] == 26, "突刺扣 MP 4")

	# 初階治療：通用技能射程0-2含自己（洛恩武器射程1，技能射程以技能為準）
	check(lorn in Rules.skill_targets(smap, lorn, sunits, "minor_heal"), "初階治療可治療自己")
	Rules.apply_skill(smap, lorn, lorn, sunits, "minor_heal")
	check(lorn["hp"] > 15 and lorn["mp"] == 22, "初階治療回復並扣 MP")

	# MP 不足不可施放；回復不超過上限
	lorn["mp"] = 3
	check(not Rules.can_afford(lorn, "thrust"), "MP不足不可選技能")
	check(Rules.apply_skill(smap, lorn, e1, sunits, "thrust")["effects"].is_empty() and lorn["mp"] == 3, "MP不足施放無效果不扣MP")
	Rules.regen_mp(lorn)
	check(lorn["mp"] == 7, "每回合 MP 回復 +4")
	lorn["mp"] = 29
	Rules.regen_mp(lorn)
	check(lorn["mp"] == 30, "MP 回復不超過上限")

	# 盾擊擊退；撞牆追加傷害不移動
	var bart := {"name": "巴爾特", "team": "ally", "pos": Vector2i(1, 1), "hp": 34, "max_hp": 34, "mp": 24, "max_mp": 24, "atk": 9, "def": 9, "move": 4, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var e3 := {"name": "敵3", "team": "enemy", "pos": Vector2i(2, 1), "hp": 20, "max_hp": 20, "mp": 20, "max_mp": 20, "atk": 10, "def": 4, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var bunits := [bart, e3]
	Rules.apply_skill(smap, bart, e3, bunits, "shield_bash")
	check(e3["pos"] == Vector2i(3, 1) and e3["hp"] < 20, "盾擊擊退1格")
	var e_wall := {"name": "敵牆", "team": "enemy", "pos": Vector2i(3, 2), "hp": 20, "max_hp": 20, "mp": 20, "max_mp": 20, "atk": 10, "def": 4, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	bart["pos"] = Vector2i(2, 2)
	var hp_before: int = e_wall["hp"]
	Rules.apply_skill(smap, bart, e_wall, [bart, e_wall], "shield_bash")
	check(e_wall["pos"] == Vector2i(3, 2) and hp_before - e_wall["hp"] == Rules.skill_damage(smap, bart, e_wall, "shield_bash") + 3, "盾擊撞牆不移動且追加傷害")

	# 挑釁：周圍2格敵人被標記，AI 優先攻擊挑釁者而非更脆的目標
	bart["pos"] = Vector2i(4, 4)
	bart["mp"] = 24
	var e_near := {"name": "敵近", "team": "enemy", "pos": Vector2i(5, 4), "hp": 20, "max_hp": 20, "mp": 20, "max_mp": 20, "atk": 10, "def": 4, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var e_far := {"name": "敵遠", "team": "enemy", "pos": Vector2i(4, 1), "hp": 20, "max_hp": 20, "mp": 20, "max_mp": 20, "atk": 10, "def": 4, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var fragile := {"name": "米菈", "team": "ally", "pos": Vector2i(6, 4), "hp": 5, "max_hp": 20, "mp": 24, "max_mp": 24, "atk": 10, "def": 3, "move": 5, "min_range": 2, "max_range": 3, "healer": false, "slow": 0, "taunted_by": null}
	var tunits := [bart, fragile, e_near, e_far]
	Rules.apply_skill(smap, bart, bart, tunits, "taunt")
	check(e_near["taunted_by"] == bart and e_far["taunted_by"] == null, "挑釁只影響周圍2格敵人")
	var tdecision := Rules.enemy_decide(smap, e_near, tunits)
	check(tdecision["target"] == bart, "被挑釁敵人優先攻擊挑釁者")

	# 釘足箭：傷害＋下回合移動-2；拋射環形3-4
	var mira := {"name": "米菈", "team": "ally", "pos": Vector2i(0, 2), "hp": 20, "max_hp": 20, "mp": 24, "max_mp": 24, "atk": 10, "def": 3, "move": 5, "min_range": 2, "max_range": 3, "healer": false, "slow": 0, "taunted_by": null}
	var e4 := {"name": "敵4", "team": "enemy", "pos": Vector2i(3, 2), "hp": 20, "max_hp": 20, "mp": 20, "max_mp": 20, "atk": 10, "def": 4, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	Rules.apply_skill(smap, mira, e4, [mira, e4], "pin_arrow")
	check(e4["hp"] < 20 and e4["slow"] == 2, "釘足箭傷害並緩速")
	check(not Rules.move_range(smap, e4, [mira, e4]).has(Vector2i(3, 2) + Vector2i(0, 4)), "緩速後移動範圍縮小")
	Rules.tick_statuses([e4])
	check(e4["slow"] == 0, "狀態於敵方回合後清除")
	var lob_tiles := Rules.skill_tiles(smap, mira, "lob")
	check(Vector2i(3, 2) in lob_tiles and Vector2i(4, 2) in lob_tiles and Vector2i(2, 2) not in lob_tiles, "拋射環形3-4（2格內打不到）")

	# 範圍治療：十字2格，斜格隊友不在範圍；治療單體中回復
	var shia := {"name": "希雅", "team": "ally", "pos": Vector2i(4, 2), "hp": 12, "max_hp": 20, "mp": 40, "max_mp": 40, "atk": 8, "def": 3, "move": 5, "min_range": 1, "max_range": 2, "healer": true, "slow": 0, "taunted_by": null}
	var ally_cross := {"name": "隊友十字", "team": "ally", "pos": Vector2i(4, 4), "hp": 10, "max_hp": 26, "mp": 30, "max_mp": 30, "atk": 11, "def": 5, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var ally_diag := {"name": "隊友斜", "team": "ally", "pos": Vector2i(5, 3), "hp": 10, "max_hp": 26, "mp": 30, "max_mp": 30, "atk": 11, "def": 5, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var hunits := [shia, ally_cross, ally_diag]
	var cross_targets := Rules.skill_targets(smap, shia, hunits, "cross_heal")
	check(shia in cross_targets and ally_cross in cross_targets and ally_diag not in cross_targets, "範圍治療十字2格目標")
	Rules.apply_skill(smap, shia, shia, hunits, "cross_heal")
	check(shia["hp"] > 12 and ally_cross["hp"] > 10 and ally_diag["hp"] == 10 and shia["mp"] == 20, "範圍治療同時回復十字內我方並扣MP")
	check(Rules.skill_heal_amount(shia, "heal") > Rules.skill_heal_amount(shia, "minor_heal"), "治療回復量高於初階治療")

	# 小階段一流程：招募抽選與賽程生成
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var cand := Flow.draw_candidates(rng)
	check(cand.size() == 3, "開頭招募候選3位")
	var cand_names: Array = []
	for c in cand:
		cand_names.append(c["name"])
	check(cand_names[0] != cand_names[1] and cand_names[1] != cand_names[2] and cand_names[0] != cand_names[2], "候選不重複")
	check(Flow.RECRUIT_POOL.size() == 12, "招募池12人")
	var sched := Flow.make_schedule(rng)
	check(sched.size() == 5, "賽程5場")
	check(sched[4]["final"] == true, "決賽為全能強隊")
	var uniq := {}
	for m in sched.slice(0, 4):
		uniq[m["team"]] = true
	check(uniq.size() == 4, "風格隊不重複")
	var venues_ok := true
	for m in sched:
		if m["venue"] not in Flow.VENUES:
			venues_ok = false
	check(venues_ok, "賽程場地合法")

	if failures == 0:
		print("ALL TESTS PASSED")
	else:
		printerr("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
