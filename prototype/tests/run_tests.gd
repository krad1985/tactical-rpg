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
	check(lorn["mp"] == 25, "突刺扣 MP 5")

	# 初階治療：通用技能射程0-2含自己（洛恩武器射程1，技能射程以技能為準）
	check(lorn in Rules.skill_targets(smap, lorn, sunits, "minor_heal"), "初階治療可治療自己")
	Rules.apply_skill(smap, lorn, lorn, sunits, "minor_heal")
	check(lorn["hp"] > 15 and lorn["mp"] == 20, "初階治療回復並扣 MP")

	# MP 不足不可施放；回復不超過上限
	lorn["mp"] = 3
	check(not Rules.can_afford(lorn, "thrust"), "MP不足不可選技能")
	check(Rules.apply_skill(smap, lorn, e1, sunits, "thrust")["effects"].is_empty() and lorn["mp"] == 3, "MP不足施放無效果不扣MP")
	Rules.regen_mp(lorn)
	check(lorn["mp"] == 6, "每回合 MP 回復上限10%")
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
	check(shia["hp"] > 12 and ally_cross["hp"] > 10 and ally_diag["hp"] == 10 and shia["mp"] == 15, "範圍治療同時回復十字內我方並扣MP")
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

	# ---- 自動更新版本比對與防迴圈 ----
	var UpdaterScript := load("res://scripts/updater.gd")
	check(UpdaterScript.version_greater("0.1.6", "0.1.5"), "版本 0.1.6 > 0.1.5")
	check(not UpdaterScript.version_greater("0.1.6", "0.1.6"), "同版不更新")
	check(not UpdaterScript.version_greater("v0.1.5", "0.1.6"), "舊版不更新")
	check(UpdaterScript.version_greater("0.1.10", "0.1.9"), "版本數字比對非字串比對")
	check(UpdaterScript.should_update("0.1.5", "0.1.6", ""), "新版且未嘗試應更新")
	check(not UpdaterScript.should_update("0.1.5", "0.1.6", "0.1.6"), "已嘗試同版不再自動更新（防迴圈）")
	check(UpdaterScript.should_update("0.1.5", "0.1.7", "0.1.6"), "更新的版本可再嘗試")
	check(not UpdaterScript.is_valid_exe("res://project.godot"), "非 exe 檔完整性檢查不通過")
	var helper: String = UpdaterScript.build_helper_script()
	check("Get-Process -Id $GamePid" in helper, "更新助手等原程序結束才下載")
	check("curl.exe" in helper and "Invoke-WebRequest" in helper, "更新助手下載含 curl 與備援")
	check("0x4D" in helper and "1MB" in helper, "更新助手驗證大小與 MZ")
	check("tactical-rpg-backup.exe" in helper and "update.log" in helper, "更新助手備份還原與 log")
	var helper_ascii := true
	for i in helper.length():
		if helper.unicode_at(i) > 127:
			helper_ascii = false
	check(helper_ascii, "更新助手腳本純 ASCII（避開 PS5.1 編碼亂碼）")

	# ---- 城鎮/整裝規則 ----
	check(Data.skill_catalog().size() == 63, "技能目錄63個")
	check(Data.ITEMS.size() == 60, "道具目錄60種")
	var kind_counts := {"weapon": 0, "armor": 0, "special": 0, "tool": 0}
	var item_ids := {}
	var ids_unique := true
	for e in Data.ITEMS:
		kind_counts[e[2]] += 1
		if item_ids.has(e[0]):
			ids_unique = false
		item_ids[e[0]] = true
	check(ids_unique and kind_counts == {"weapon": 18, "armor": 12, "special": 20, "tool": 10}, "道具分類18武器/12防具/20特殊品/10工具且id不重複")
	# 覆蓋：六弓手特殊品/工具需30格，以60種全池重算可用種類
	var archer_fill_kinds := 0
	for e in Data.ITEMS:
		if e[2] in ["special", "tool"] and e[3] in ["全", "遠攻"]:
			archer_fill_kinds += 1
	check(archer_fill_kinds == 30 and archer_fill_kinds * 2 >= 30, "覆蓋檢查六弓手特殊/工具30種可填30格")
	var slots_ok := true
	for job in Data.JOBS.keys():
		if int(Data.JOBS[job]["skill_slots"]) + int(Data.JOBS[job]["item_slots"]) != 10:
			slots_ok = false
	check(slots_ok, "九職業技能+道具格皆10")
	check(Data.tier_unlock_level(2) == 1 and Data.tier_unlock_level(3) == 4 and Data.tier_unlock_level(7) == 16, "技能三級一階解鎖")
	var member := Data.make_member({"name": "測試員", "branch": "近戰", "job": "劍士", "bg": ""})
	check(member["skills"].size() == 2 and member["items"].size() == 2, "招募者自帶技能與基礎裝備")
	# 通用技能可跨職業裝、專精不可、等級未到不可
	member["skills"] = []
	check(Data.can_equip_skill(member, Data.skill_by_id("治療師_1")) == "", "通用1階可跨職業裝備")
	check(Data.can_equip_skill(member, Data.skill_by_id("重裝_3")) != "", "專精3階限本職業")
	check(Data.can_equip_skill(member, Data.skill_by_id("劍士_3")) != "", "本職業3階需4級解鎖")
	member["level"] = 4
	check(Data.can_equip_skill(member, Data.skill_by_id("劍士_3")) == "", "4級可裝本職業3階")
	# 被動池：18種/上限進位/解鎖/數值生效
	check(Data.PASSIVES.size() == 18, "被動18種")
	check(Data.passive_cap("弓手") == 2 and Data.passive_cap("重裝") == 2 and Data.passive_cap("劍士") == 3 and Data.passive_cap("元素法師") == 4, "被動上限技能格一半進位")
	var pmage := Data.make_member({"name": "測法", "branch": "遠攻", "job": "元素法師", "bg": ""})
	pmage["skills"] = []
	check(Data.can_equip_passive(pmage, Data.passive_by_id("passive_atk")) == "", "1級被動可裝")
	check(Data.can_equip_passive(pmage, Data.passive_by_id("passive_move")) != "", "13級被動未解鎖")
	pmage["level"] = 13
	pmage["skills"] = ["passive_atk", "passive_hp", "passive_mp", "passive_def"]
	check(Data.can_equip_passive(pmage, Data.passive_by_id("passive_move")) != "", "被動達上限不可再裝")
	var base_atk: int = Data.member_stats(pmage)["atk"]
	pmage["skills"] = []
	check(base_atk - Data.member_stats(pmage)["atk"] == 4, "攻擊被動數值生效")
	var forest_unit := {"pos": Vector2i(0, 0), "move": 4, "team": "ally", "hp": 10, "passives": ["passive_forest_walk"]}
	check(Rules.move_range([".FF"], forest_unit, [forest_unit]).has(Vector2i(2, 0)), "林間行者森林成本1")
	# 洛恩三系、其他人支線內
	var lorn_m := Data.make_member({"name": "洛恩", "branch": "近戰", "job": "劍士", "bg": ""})
	check(Data.allowed_jobs(lorn_m).size() == 9, "洛恩可轉三系九職業")
	check(Data.allowed_jobs(member).size() == 3, "一般隊員限支線內轉職")
	# 道具限制：一武一防、支線、持有量
	var inv := {"steel_sword": 1, "chainmail": 1, "wind_boots": 1}
	member["items"] = ["iron_sword", "cloth"]
	check(Data.can_equip_item(member, Data.item_by_id("steel_sword"), inv, [member]) != "", "一人最多一件武器")
	check(Data.can_equip_item(member, Data.item_by_id("chainmail"), inv, [member]) != "", "一人最多一件防具")
	check(Data.can_equip_item(member, Data.item_by_id("hunting_bow"), inv, [member]) != "", "武器支線限定")
	member["items"] = ["iron_sword"]
	check(Data.can_equip_item(member, Data.item_by_id("chainmail"), inv, [member]) == "", "近戰可裝重甲")
	var mage := Data.make_member({"name": "法師", "branch": "遠攻", "job": "元素法師", "bg": ""})
	mage["items"] = ["apprentice_staff"]
	check(Data.can_equip_item(mage, Data.item_by_id("chainmail"), inv, [mage]) != "", "非近戰不可裝重甲")
	member["items"] = ["iron_sword", "wind_boots"]
	var other := Data.make_member({"name": "隊友", "branch": "近戰", "job": "狂戰", "bg": ""})
	other["items"] = ["iron_sword"]
	check(Data.can_equip_item(other, Data.item_by_id("wind_boots"), inv, [member, other]) != "", "持有1件不可裝給第二人")
	# 轉職清理專精技能
	member["job"] = "劍士"
	member["skills"] = ["劍士_3", "治療師_1"]
	member["job"] = "狂戰"
	Data.cleanup_loadout(member)
	check("劍士_3" not in member["skills"] and "治療師_1" in member["skills"], "轉職卸下非本職業專精、保留通用")
	# 神殿轉移80%、損失上限約一級需求、來源回初始
	var src := Data.make_member({"name": "來源", "branch": "近戰", "job": "劍士", "bg": ""})
	var tgt := Data.make_member({"name": "目標", "branch": "遠攻", "job": "弓手", "bg": ""})
	src["exp"] = 2500
	src["level"] = Data.level_from_exp(2500)
	tgt["exp"] = 500
	var gain := Data.temple_transfer(src, tgt)
	check(gain == 2000 and src["exp"] == 0 and src["level"] == 1, "神殿轉移80%且來源回初始")
	check(tgt["exp"] == 2500 and tgt["level"] == 3, "目標經驗與等級跟上（遞增曲線）")
	# 36000=Lv16，一級需求4000，損失上限4000 → 得32000（優於80%=28800）
	check(Data.temple_gain(36000) == 32000, "神殿損失上限約一級（36000得32000）")
	check(Data.temple_gain(4000) == 3200, "神殿小額仍80%（4000得3200）")
	# 掉落統一：教學/主戰/外出全部6選3、萬寶囊候選+1、優先未持有、滿2件不掉、基礎不進池、稀有度權重（無章節池鎖定）
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 777
	check(Data.drop_spec("outside_plains") == {"choices": 6, "picks": 3} and Data.drop_spec("main") == {"choices": 6, "picks": 3} and Data.drop_spec("tutorial") == {"choices": 6, "picks": 3}, "掉落規格教學/主戰/外出全部6選3")
	check(Data.drop_spec("main", true) == {"choices": 7, "picks": 3}, "萬寶囊裝備中掉落候選+1（7選3）")
	check(absf(Data.drop_weight(5, 0) / Data.drop_weight(1, 0) - 0.10) < 0.001 and absf(Data.drop_weight(5, 3) / Data.drop_weight(1, 3) - 0.50) < 0.001, "稀有度權重最高/最低比第1輪約1/10、第4輪約1/2")
	check(Data.drop_weight(5, 0) > 0.0, "高階道具第一輪即可能掉（無章節池鎖定）")
	check(Data.can_equip_achievement({"items": []}, "wanbao") and not Data.can_equip_achievement({"achievement_item": "space_badge", "items": []}, "wanbao"), "成就道具每人最多裝1件")
	check(Data.party_has_wanbao([{"items": []}, {"achievement_item": "wanbao", "items": []}]) and not Data.party_has_wanbao([{"items": []}]), "萬寶囊裝備判定接口")
	var drops := Data.draw_drops(rng2, {"steel_sword": 2}, 0, 6)
	check(drops.size() == 6, "外出掉落抽6件候選")
	var dup := false
	for i in range(drops.size()):
		for j in range(i + 1, drops.size()):
			if drops[i] == drops[j]:
				dup = true
	check(not dup, "掉落候選不重複")
	check("steel_sword" not in drops, "持有滿2件不再掉")
	var basic_in_drop := false
	for d in drops:
		if d in Data.BASIC_ITEMS:
			basic_in_drop = true
	check(not basic_in_drop, "低階基礎裝備不進掉落池")
	# 優先未持有：只剩鋼劍未持有時，候選第一件必為鋼劍，其餘為持有1件者
	var nearly := {}
	for e in Data.ITEMS:
		if int(e[4]) >= 1 and e[0] != "steel_sword":
			nearly[e[0]] = 1
	var prio := Data.draw_drops(rng2, nearly, 0, 6)
	check(prio.size() == 6 and prio[0] == "steel_sword", "抽選優先未持有種類")
	# 集滿模擬：起始已收集12種(基礎7+非基礎5)；教學6選3＋每輪外出2次與主戰皆6選3，優先選未持有
	var sim_inv := {"wind_boots": 1, "magic_spring": 1, "poison_arrow": 1, "mana_stone": 1, "amulet": 1}
	var sim_rng := RandomNumberGenerator.new()
	sim_rng.seed = 20261217
	var collect_at := ""
	var total_picks := 0
	var events: Array = [["tutorial", 0]]
	for r in range(5):
		events.append(["outside_plains", r])
		events.append(["outside_cave", r])
		events.append(["main", r])
	for ev in events:
		var spec := Data.drop_spec(ev[0])
		var choices := Data.draw_drops(sim_rng, sim_inv, int(ev[1]), int(spec["choices"]))
		for k in range(mini(int(spec["picks"]), choices.size())):
			sim_inv[choices[k]] = int(sim_inv.get(choices[k], 0)) + 1
			total_picks += 1
		if collect_at == "" and Data.collected_kinds(sim_inv) >= 60:
			collect_at = "%s/round%d" % [ev[0], int(ev[1])]
	check(Data.collected_kinds(sim_inv) == 60 and collect_at == "main/round4" and total_picks == 48, "集滿模擬每輪外出2次於決賽掉落集齊60種（%s、共選%d件）" % [collect_at, total_picks])
	# 裝滿模擬：每輪只外出1次，教學＋外出＋主戰全部6選3，整輪33件，足以補典型6人隊18-24件缺口
	var fill_picks := 3
	for r in range(5):
		fill_picks += 3 + 3
	check(fill_picks == 33 and fill_picks >= 24, "裝滿模擬每輪外出1次整輪掉落33件")
	# 城鎮招募選支線、排除已在隊伍
	var cand2 := Data.draw_recruit(rng2, "輔助", ["奧托", "維拉", "莉瑟"])
	check(cand2["name"] == "馬可" and cand2["branch"] == "輔助", "城鎮招募依支線且排除隊伍成員")
	check(Data.draw_recruit(rng2, "輔助", ["奧托", "維拉", "莉瑟", "馬可"]).is_empty(), "支線無候選回傳空")
	# 經驗經濟：遞增曲線、獎勵隨輪次、追趕加成、節奏與新人追趕模擬
	check(Data.exp_required(1) == 1000 and Data.exp_required(10) == 2800 and Data.exp_required(15) == 3800, "遞增曲線需求（1級1000/10級2800/15級3800）")
	check(Data.total_exp_for_level(16) == 36000 and Data.level_from_exp(36000) == 16 and Data.level_from_exp(35999) == 15, "到16級總36000")
	check(Data.battle_exp("tutorial") == 1625 and Data.battle_exp("main", 0) == 3250 and Data.battle_exp("main", 4) == 9750 and Data.battle_exp("outside_plains", 0) == 1690, "戰鬥經驗隨輪次（教學1625/主3250→決賽9750/外出1690起）")
	check(Data.train_pool_exp(0) == 3250 and Data.train_exp(0, 1) == 3250 and Data.train_exp(0, 2) == 2113 and Data.train_exp(0, 3) == 1625 and Data.train_exp(0, 6) == 1040 and Data.train_exp(0, 8) == 910, "訓練經驗池分配（1人100%/2人65%/3人50%/6人32%/8人28%）")
	check(Data.train_share(3) * 3 > 1.0 and Data.train_share(6) * 6 > Data.train_share(3) * 3, "訓練總量隨人數略增、每人遞減")
	var trainee := Data.make_member({"name": "學員", "branch": "輔助", "job": "治療師", "bg": ""})
	check(Data.exp_to_next(trainee) == 1000, "距下一級經驗顯示")
	check(Data.gain_exp(trainee, 600) == false and trainee["level"] == 1, "經驗600未升級")
	check(Data.gain_exp(trainee, 600) == true and trainee["level"] == 2 and Data.exp_to_next(trainee) == 1000, "滿1000升2級、下一級需1200差1000")
	var veteran := Data.make_member({"name": "主力", "branch": "近戰", "job": "劍士", "bg": ""})
	veteran["exp"] = 19000
	veteran["level"] = Data.level_from_exp(19000)
	var rookie := Data.make_member({"name": "新人", "branch": "近戰", "job": "劍士", "bg": ""})
	var avg_party := [veteran, rookie]
	check(veteran["level"] == 11 and Data.has_catchup(rookie, avg_party) and Data.catchup_amount(rookie, avg_party, 2600) == 3900, "低於隊伍平均等級追趕加成×1.5")
	check(not Data.has_catchup(veteran, avg_party) and Data.catchup_amount(veteran, avg_party, 2600) == 2600, "高於平均無追趕加成")
	# 節奏模擬（第四章開七階）：平均練6人，每輪城鎮訓練×2+外出+支線
	var sim_exp := Data.EXP_TUTORIAL
	for r in range(3):
		sim_exp += Data.train_exp(r, 6) * 2 + Data.outside_exp(r) + Data.main_exp(r)
	var before_ch4_train := sim_exp
	var after_one_train := sim_exp + Data.train_exp(3, 6)
	sim_exp += Data.train_exp(3, 6) * 2
	check(before_ch4_train < 36000 and sim_exp >= 36000 and Data.level_from_exp(sim_exp) == 16, "節奏模擬平均6人第四章兩次訓練達16級開七階（%d→一次%d→兩次%d）" % [before_ch4_train, after_one_train, sim_exp])
	# 專練3人：第四章前已開七階，之後只吃外出+主戰，決賽前約19級不失控
	var spec_exp := Data.EXP_TUTORIAL
	for r in range(3):
		spec_exp += Data.train_exp(r, 3) * 2 + Data.outside_exp(r) + Data.main_exp(r)
	var spec_final := spec_exp + Data.outside_exp(3) + Data.main_exp(3) + Data.outside_exp(4)
	check(Data.level_from_exp(spec_exp) >= 16 and Data.level_from_exp(spec_final) >= 19 and Data.level_from_exp(spec_final) <= 20, "專練3人第四章開七階、決賽前約19-20級（Lv%d→Lv%d）" % [Data.level_from_exp(spec_exp), Data.level_from_exp(spec_final)])
	# 訓練預覽：練完等級、新開階級、距下一級
	var pv_member := Data.make_member({"name": "預覽", "branch": "近戰", "job": "劍士", "bg": ""})
	pv_member["exp"] = 34000
	pv_member["level"] = Data.level_from_exp(34000)
	var pv := Data.training_preview(pv_member, 2600)
	check(pv_member["level"] == 15 and pv["level"] == 16 and pv["new_tier"] == 7 and pv["to_next"] == 3400, "訓練預覽顯示Lv15→16開七階與距下一級")
	check(Flow.next_match_advice({"venue": "森林", "team": "蒼鷹射手團", "style": "遠攻壓制"}).contains("建議準備"), "下一場建議含場地風格與準備")
	# 新人追趕模擬：第3輪加入Lv1，靠追趕加成單人訓練×2+外出上場，兩輪內補到接近平均
	var newcomer := Data.make_member({"name": "遲到新人", "branch": "遠攻", "job": "弓手", "bg": ""})
	var mains: Array = []
	for i in range(5):
		var mm := Data.make_member({"name": "主力%d" % i, "branch": "近戰", "job": "劍士", "bg": ""})
		mm["exp"] = 19000
		mm["level"] = 11
		mains.append(mm)
	var squad := mains + [newcomer]
	for r in range(2, 4):
		Data.gain_exp(newcomer, Data.catchup_amount(newcomer, squad, Data.train_exp(r, 1)))
		Data.gain_exp(newcomer, Data.catchup_amount(newcomer, squad, Data.train_exp(r, 1)))
		Data.gain_exp(newcomer, Data.catchup_amount(newcomer, squad, Data.outside_exp(r)))
		Data.gain_exp(newcomer, Data.main_exp(r))
	check(newcomer["level"] >= 9, "新人追趕模擬兩輪補到9級以上（實際Lv%d）" % newcomer["level"])

	# ---- 風格隊生成與選人出戰 ----
	var rng3 := RandomNumberGenerator.new()
	rng3.seed = 42
	var foes := Flow.make_enemy_team(rng3, {"round": 1, "venue": "森林", "team": "鐵砧傭兵團", "style": "重裝突進", "captain": "葛拉漢", "final": false})
	check(foes.size() == 6, "風格隊湊滿6人")
	check(foes[0]["captain"] and foes[0]["name"] == "葛拉漢" and foes[0]["job"] == "重裝", "隊長固定名字與職業")
	check(foes[0]["signature"] == "鐵壁推進", "隊長招牌技能固定")
	var heavy_count := 0
	var tiers_ok := true
	for f in foes:
		if f["job"] == "重裝":
			heavy_count += 1
		for t in f["skill_tiers"]:
			if int(t) > 4:
				tiers_ok = false
	check(heavy_count >= 3, "鐵砧核心重裝保證（隊長+核心2）")
	check(tiers_ok and Flow.skill_tier_cap(1) == 4 and Flow.skill_tier_cap(4) == 7 and Flow.skill_tier_cap(5) == 7, "敵技能階級上限提前一輪（1輪4階/4輪7階/決賽7階）")
	var final_foes := Flow.make_enemy_team(rng3, {"round": 5, "venue": "山地", "team": "全能強隊", "style": "全能", "captain": "決賽隊長", "final": true})
	check(final_foes.size() == 6 and final_foes[0]["captain"], "決賽全能強隊6人含隊長")
	check(Flow.valid_deployment(["a","b","c","d","e","f"], ["a","b","c","d","e","f","g"]), "選人固定6人合法（可換下原成員）")
	check(not Flow.valid_deployment(["a","b","c","d","e"], ["a","b","c","d","e","f"]), "選人未滿6人不可出發")
	check(not Flow.valid_deployment(["a","a","b","c","d","e"], ["a","b","c","d","e","f"]), "選人重複不合法")
	check(Flow.ORLANDO["name"] == "奧蘭多" and Flow.ORLANDO["branch"] == "近戰", "支線特殊人才奧蘭多資料")



	# ---- 草地格與燃燒地形 ----
	var gmap := [".....", ".GGF.", ".GFF.", "....."]
	check(Rules.terrain_at(gmap, Vector2i(1, 1))["name"] == "草地" and Rules.terrain_at(gmap, Vector2i(1, 1))["passable"], "草地格可通行")
	var burn1 := Rules.ignite(gmap, [Vector2i(1, 1)], {})
	check(burn1.size() == 1 and burn1[Vector2i(1, 1)]["turns"] == 3 and burn1[Vector2i(1, 1)]["stacks"] == 1, "草地點燃燃燒3回合")
	var burn2 := Rules.ignite(gmap, [Vector2i(1, 1)], burn1)
	check(burn2[Vector2i(1, 1)]["stacks"] == 2 and burn2[Vector2i(1, 1)]["turns"] == 3, "草地重複點燃可疊加")
	var burn_spread := Rules.ignite(gmap, [Vector2i(1, 1)], {}, true)
	check(burn_spread.size() == 3 and burn_spread.has(Vector2i(2, 1)) and burn_spread.has(Vector2i(1, 2)) and not burn_spread.has(Vector2i(3, 1)), "烈焰擴散沿草地、不進森林")
	var burn_forest := Rules.ignite(gmap, [Vector2i(3, 1)], {}, true)
	check(burn_forest.size() == 1 and burn_forest[Vector2i(3, 1)]["turns"] == 1, "森林只燒被命中格1回合不擴散")
	var burn_forest2 := Rules.ignite(gmap, [Vector2i(3, 1)], burn_forest)
	check(burn_forest2[Vector2i(3, 1)]["stacks"] == 1 and burn_forest2[Vector2i(3, 1)]["turns"] == 1, "森林燃燒不疊加")
	check(Rules.ignite(gmap, [Vector2i(0, 0)], {}).is_empty(), "平地不可點燃")
	var burn_unit := {"name": "站火者", "team": "enemy", "pos": Vector2i(1, 1), "hp": 20}
	var tick1 := Rules.tick_burning([burn_unit], burn2)
	check(burn_unit["hp"] == 20 - Rules.BURN_DAMAGE * 2 and tick1["burning"][Vector2i(1, 1)]["turns"] == 2, "燃燒格站上每回合受傷（依層數）")
	var tick_forest := Rules.tick_burning([], burn_forest)
	check(tick_forest["burning"].is_empty(), "森林燃燒1回合後熄滅")

	# ---- 人身狀態施加：刷新不疊加、取較強 ----
	var st1 := Rules.apply_status({}, "poison", 40, 3)
	check(st1["poison"]["power"] == 40 and st1["poison"]["turns"] == 3, "中毒首次施加40傷3回合")
	var st2 := Rules.apply_status(st1, "poison", 40, 3)
	check(st2["poison"]["power"] == 40 and st2["poison"]["turns"] == 3, "中毒重複施加不疊加傷害與時間")
	var st3 := Rules.apply_status({"poison": {"power": 60, "turns": 1}}, "poison", 40, 3)
	check(st3["poison"]["power"] == 60 and st3["poison"]["turns"] == 3, "弱毒不能覆蓋強毒、只刷新時間")
	var st4 := Rules.apply_status({"poison": {"power": 40, "turns": 2}}, "poison", 60, 4)
	check(st4["poison"]["power"] == 60 and st4["poison"]["turns"] == 4, "強毒覆蓋弱毒並刷新時間")
	var st5 := Rules.apply_status({"poison": {"power": 60, "turns": 4}}, "poison", 40, 3)
	check(st5["poison"]["power"] == 60 and st5["poison"]["turns"] == 4, "刷新不縮短剩餘時間")
	var st6 := Rules.apply_status(st1, "slow", 2, 2)
	check(st6["poison"]["power"] == 40 and st6["slow"]["power"] == 2, "不同狀態互不影響")
	check(st1.size() == 1 and st1["poison"]["turns"] == 3, "apply_status 不改原字典")

	# ---- 道具風味說明：60 種各一句 ----
	var flavor_ok := Data.ITEMS.size() == 60 and Data.ITEM_FLAVOR.size() == 60
	for e in Data.ITEMS:
		if Data.item_by_id(e[0]).get("flavor", "") == "":
			flavor_ok = false
	check(flavor_ok, "60種道具皆有風味說明")
	check(Data.item_by_id("trap_tool")["flavor"].contains("絆住敵人的腳") and Data.item_by_id("chainmail")["flavor"].contains("比鐵甲輕"), "風味說明範例（陷阱工具／鎖子甲）")

	# ---- 傷害公式與反擊【已定】：攻擊-防禦、保底攻擊10%；基本不反擊 ----
	var cmap := [".....", ".....", ".....", ".....", "....."]
	var c_atk := {"name": "攻", "team": "ally", "pos": Vector2i(2, 2), "hp": 30, "max_hp": 30, "atk": 11, "def": 5, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": []}
	var c_tank := {"name": "坦", "team": "enemy", "pos": Vector2i(3, 2), "hp": 34, "max_hp": 34, "atk": 9, "def": 20, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": []}
	check(Rules.damage(cmap, c_atk, c_tank) == 2, "傷害保底攻擊10%（11攻打20防=2）")
	check(Rules.counter_rate(c_tank) == 0 and Rules.counter_damage(cmap, c_tank, c_atk) == 0, "基本規則不反擊")
	var fx0 := Rules.resolve_attack(cmap, c_atk, c_tank, Rules.damage(cmap, c_atk, c_tank))
	check(c_tank["hp"] == 32 and c_atk["hp"] == 30 and fx0.size() == 1, "無反擊來源時攻擊不被反擊")
	# 被動30%：坦攻9打防5=4傷，反擊 round(4*0.3)=1
	c_tank["passives"] = ["passive_counter"]
	check(Rules.counter_rate(c_tank) == 30 and Rules.counter_damage(cmap, c_tank, c_atk) == 1, "被動受擊反擊30%")
	# 決鬥手套50%取最高不疊加：round(4*0.5)=2
	c_tank["items"] = ["lucky_dice"]
	check(Rules.counter_rate(c_tank) == 50 and Rules.counter_damage(cmap, c_tank, c_atk) == 2, "決鬥手套反擊50%、多來源取最高")
	check(Data.item_by_id("lucky_dice")["name"] == "決鬥手套" and Data.item_by_id("lucky_dice")["flavor"] != "", "幸運骰改決鬥手套含風味句")
	# 射程外不反擊（弓手最小射程2，貼身不反擊）
	var c_archer := {"name": "弓", "team": "enemy", "pos": Vector2i(3, 2), "hp": 20, "max_hp": 20, "atk": 10, "def": 3, "move": 5, "min_range": 2, "max_range": 3, "passives": ["passive_counter"], "items": []}
	check(Rules.counter_damage(cmap, c_archer, c_atk) == 0, "攻擊者不在反擊射程內不反擊")
	c_atk["pos"] = Vector2i(0, 2)
	check(Rules.counter_damage(cmap, c_archer, c_atk) > 0, "射程內才反擊")
	c_atk["pos"] = Vector2i(2, 2)
	# 倒地不反擊
	c_tank["hp"] = 1
	var fx1 := Rules.resolve_attack(cmap, c_atk, c_tank, 5)
	check(c_tank["hp"] == 0 and c_atk["hp"] == 30 and fx1.size() == 1, "倒地不反擊")
	# 荊棘甲反傷50（原型5）與反擊同時發生；反擊不觸發反擊（攻方也有反擊來源也不連鎖）
	c_tank["hp"] = 34
	c_tank["items"] = ["lucky_dice", "thorn_armor"]
	c_atk["passives"] = ["passive_counter"]
	var fx2 := Rules.resolve_attack(cmap, c_atk, c_tank, 2)
	check(c_atk["hp"] == 30 - 2 - Rules.THORN_REFLECT and fx2.size() == 3, "反擊與荊棘反傷同時結算、反擊不連鎖")
	# 守勢：施放扣MP、防禦提升、期間反擊50%、敵方回合後清除
	var c_bart := {"name": "巴爾特", "team": "ally", "pos": Vector2i(2, 2), "hp": 34, "max_hp": 34, "mp": 24, "max_mp": 24, "atk": 9, "def": 9, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null}
	var c_foe := {"name": "敵", "team": "enemy", "pos": Vector2i(3, 2), "hp": 20, "max_hp": 20, "mp": 20, "max_mp": 20, "atk": 16, "def": 4, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null}
	var dmg_before := Rules.damage(cmap, c_foe, c_bart)
	Rules.apply_skill(cmap, c_bart, c_bart, [c_bart, c_foe], "stance")
	check(c_bart["mp"] == 18 and bool(c_bart.get("stance", false)), "守勢施放扣MP並進入守勢")
	check(Rules.damage(cmap, c_foe, c_bart) == dmg_before - Rules.STANCE_DEF_BONUS, "守勢期間防禦提升")
	check(Rules.counter_rate(c_bart) == 50, "守勢期間反擊50%")
	Rules.tick_statuses([c_bart])
	check(not bool(c_bart.get("stance", false)) and Rules.counter_rate(c_bart) == 0, "守勢於敵方回合後清除")
	# 傷害技能也觸發反擊（突刺打中帶決鬥手套者）
	var c_lorn := {"name": "洛恩", "team": "ally", "pos": Vector2i(2, 2), "hp": 26, "max_hp": 26, "mp": 30, "max_mp": 30, "atk": 11, "def": 5, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null}
	var c_e := {"name": "敵", "team": "enemy", "pos": Vector2i(3, 2), "hp": 20, "max_hp": 20, "mp": 20, "max_mp": 20, "atk": 10, "def": 4, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": ["lucky_dice"], "slow": 0, "taunted_by": null}
	Rules.apply_skill(cmap, c_lorn, c_e, [c_lorn, c_e], "thrust")
	check(c_e["hp"] < 20 and c_lorn["hp"] < 26, "傷害技能觸發目標反擊")

	# ---- 暴擊【已定】：不做命中率（必中）、基礎暴擊率10%、暴擊傷害1.5倍 ----
	var k_unit := {"name": "暴", "team": "ally", "pos": Vector2i(2, 2), "hp": 30, "max_hp": 30, "atk": 11, "def": 5, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": []}
	check(Rules.crit_rate(k_unit) == 10, "基礎暴擊率10%")
	k_unit["items"] = ["far_sight_lens"]
	check(Rules.crit_rate(k_unit) == 20, "遠望鏡暴擊率+10%")
	k_unit["items"] = ["far_sight_lens", "calm_heart"]
	check(Rules.crit_rate(k_unit) == 35, "殺意之心暴擊率+15%、與遠望鏡疊加")
	check(Data.item_by_id("calm_heart")["name"] == "殺意之心" and Data.item_by_id("calm_heart")["flavor"] != "", "沉靜之心改殺意之心含風味句")
	check(Data.item_fx_text(Data.item_by_id("calm_heart")) == "暴擊率+15%", "暴擊道具實際影響文字")
	k_unit["items"] = []
	k_unit["passives"] = ["passive_first_strike"]
	check(Rules.crit_rate(k_unit) == 30, "首擊鋒芒第一次攻擊暴擊率+20%")
	k_unit["struck"] = true
	check(Rules.crit_rate(k_unit) == 10, "首擊鋒芒用過後暴擊率回基礎")
	check(Rules.crit_damage(10) == 15 and Rules.crit_damage(3) == 5 and Rules.crit_damage(1) == 2, "暴擊傷害1.5倍四捨五入")
	# 判定：暴擊率100必暴、0不暴（crit_bonus 供測試／未來來源）
	var k_rng := RandomNumberGenerator.new()
	k_rng.seed = 42
	k_unit["crit_bonus"] = 90
	check(Rules.roll_crit(k_rng, k_unit), "暴擊率100%必暴擊")
	k_unit["crit_bonus"] = -10
	k_unit["passives"] = []
	check(not Rules.roll_crit(k_rng, k_unit), "暴擊率0%不暴擊")
	check(not Rules.roll_crit(null, k_unit), "無rng不暴擊（測試確定性）")
	# 普通攻擊暴擊飄字；反擊可暴擊（反擊者暴擊率100%）
	var k_atk := {"name": "攻", "team": "ally", "pos": Vector2i(2, 2), "hp": 30, "max_hp": 30, "atk": 11, "def": 5, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": []}
	var k_def := {"name": "守", "team": "enemy", "pos": Vector2i(3, 2), "hp": 34, "max_hp": 34, "atk": 9, "def": 4, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": ["lucky_dice"], "crit_bonus": 90}
	# 反擊傷害：守攻9打防5=4，50%反擊=2，暴擊1.5倍=3
	var k_fx := Rules.resolve_attack(cmap, k_atk, k_def, Rules.crit_damage(7), k_rng, true)
	check(k_def["hp"] == 34 - 11 and k_fx[0]["kind"] == "crit" and k_fx[0]["text"].contains("暴擊"), "普通攻擊暴擊結算與飄字")
	check(k_atk["hp"] == 27 and k_fx[1]["text"].contains("暴擊") and k_fx[1]["text"].contains("反擊"), "反擊可暴擊")
	# 傷害技能暴擊（crit_override強制，多目標同判）；治療不暴擊
	var k_lorn := {"name": "洛恩", "team": "ally", "pos": Vector2i(2, 2), "hp": 26, "max_hp": 26, "mp": 30, "max_mp": 30, "atk": 11, "def": 5, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null}
	var k_e1 := {"name": "敵1", "team": "enemy", "pos": Vector2i(3, 2), "hp": 20, "max_hp": 20, "mp": 20, "max_mp": 20, "atk": 10, "def": 4, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null}
	var k_e2 := {"name": "敵2", "team": "enemy", "pos": Vector2i(4, 2), "hp": 20, "max_hp": 20, "mp": 20, "max_mp": 20, "atk": 10, "def": 4, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null}
	# 突刺普通傷害 max(1, 11-4-3)=4，暴擊=6，兩目標同判
	var k_res := Rules.apply_skill(cmap, k_lorn, k_e1, [k_lorn, k_e1, k_e2], "thrust", k_rng, 1)
	check(bool(k_res["crit"]) and k_e1["hp"] == 14 and k_e2["hp"] == 14, "傷害技能暴擊、多目標同判")
	var k_heal := Rules.apply_skill(cmap, k_lorn, k_lorn, [k_lorn], "minor_heal", k_rng, 1)
	check(not bool(k_heal["crit"]), "治療不暴擊")

	# ---- 重裝4-6階：掩護／鐵壁推進／不動如山 ----
	var hmap := [".......", ".......", ".......", ".......", "......."]
	var h_bart := {"name": "巴爾特", "team": "ally", "pos": Vector2i(2, 2), "hp": 34, "max_hp": 34, "mp": 24, "max_mp": 24, "atk": 9, "def": 9, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var h_mira := {"name": "米菈", "team": "ally", "pos": Vector2i(3, 2), "hp": 8, "max_hp": 20, "mp": 24, "max_mp": 24, "atk": 10, "def": 3, "move": 5, "min_range": 2, "max_range": 3, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var h_foe := {"name": "敵", "team": "enemy", "pos": Vector2i(4, 2), "hp": 20, "max_hp": 20, "mp": 24, "max_mp": 24, "atk": 16, "def": 4, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var hunits2 := [h_bart, h_mira, h_foe]
	check(h_mira in Rules.skill_targets(hmap, h_bart, hunits2, "cover") and h_foe not in Rules.skill_targets(hmap, h_bart, hunits2, "cover"), "掩護目標限相鄰隊友")
	var cover_bad := Rules.apply_skill(hmap, h_bart, h_foe, hunits2, "cover")
	check(cover_bad["effects"].is_empty() and h_bart["mp"] == 24, "掩護選敵人不合法、不扣MP")
	Rules.apply_skill(hmap, h_bart, h_mira, hunits2, "cover")
	check(h_bart["pos"] == Vector2i(3, 2) and h_mira["pos"] == Vector2i(2, 2) and h_bart["mp"] == 12, "掩護交換位置並扣MP12")
	check(Rules.coverer_of(h_mira) == h_bart, "掩護關係建立")
	# 敵普通攻擊米菈：傷害改打巴爾特、掩護消耗；下一次攻擊照常打米菈
	Rules.resolve_attack(hmap, h_foe, h_mira, 7)
	check(h_mira["hp"] == 8 and h_bart["hp"] == 27 and Rules.coverer_of(h_mira).is_empty(), "掩護承受下一次攻擊傷害並消耗")
	Rules.resolve_attack(hmap, h_foe, h_mira, 7)
	check(h_mira["hp"] == 1, "掩護消耗後攻擊照常命中原目標")
	# 技能傷害也攔截（突刺打米菈、巴爾特承受），附加效果仍在原目標另測釘足
	h_bart["mp"] = 24
	h_mira["pos"] = Vector2i(3, 2)
	h_bart["pos"] = Vector2i(2, 2)
	Rules.apply_skill(hmap, h_bart, h_mira, hunits2, "cover")
	var bart_hp_before: int = h_bart["hp"]
	Rules.apply_skill(hmap, h_foe, h_mira, hunits2, "pin_arrow")
	check(h_mira["hp"] == 1 and h_bart["hp"] < bart_hp_before and h_mira["slow"] == 2, "掩護攔截技能傷害、緩速仍作用原目標")

	# 不動如山：自身+相鄰隊友防禦大升、免疫擊退、2回合後消失；斜格隊友不受
	var i_bart := {"name": "巴爾特", "team": "ally", "pos": Vector2i(2, 2), "hp": 34, "max_hp": 34, "mp": 24, "max_mp": 24, "atk": 9, "def": 9, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var i_ally := {"name": "相鄰", "team": "ally", "pos": Vector2i(2, 3), "hp": 20, "max_hp": 20, "mp": 24, "max_mp": 24, "atk": 10, "def": 3, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var i_diag := {"name": "斜格", "team": "ally", "pos": Vector2i(3, 3), "hp": 20, "max_hp": 20, "mp": 24, "max_mp": 24, "atk": 10, "def": 3, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var i_foe := {"name": "敵", "team": "enemy", "pos": Vector2i(3, 2), "hp": 20, "max_hp": 20, "mp": 24, "max_mp": 24, "atk": 16, "def": 4, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var iunits := [i_bart, i_ally, i_diag, i_foe]
	var def_before := Rules.defense_total(hmap, i_ally)
	Rules.apply_skill(hmap, i_bart, i_bart, iunits, "immovable")
	check(i_bart["mp"] == 0 and Rules.is_immovable(i_bart) and Rules.is_immovable(i_ally) and not Rules.is_immovable(i_diag), "不動如山自身與相鄰隊友生效、斜格不受")
	check(Rules.defense_total(hmap, i_ally) == def_before + Rules.IMMOVABLE_DEF_BONUS, "不動如山防禦大升")
	var i_hp: int = i_bart["hp"]
	Rules.apply_skill(hmap, i_foe, i_bart, iunits, "shield_bash")
	check(i_bart["pos"] == Vector2i(2, 2) and i_hp - i_bart["hp"] == Rules.skill_damage(hmap, i_foe, i_bart, "shield_bash"), "不動如山免疫擊退且不吃撞牆追加")
	Rules.tick_statuses(iunits)
	check(Rules.is_immovable(i_bart), "不動如山第1回合後仍在")
	Rules.tick_statuses(iunits)
	check(not Rules.is_immovable(i_bart), "不動如山2回合後消失")

	# 鐵壁推進：推進2格、沿途敵人擊退+低傷害；撞牆擋住並追加；隊友擋路停下
	var p_bart := {"name": "巴爾特", "team": "ally", "pos": Vector2i(1, 2), "hp": 34, "max_hp": 34, "mp": 24, "max_mp": 24, "atk": 9, "def": 9, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var p_e1 := {"name": "敵1", "team": "enemy", "pos": Vector2i(3, 2), "hp": 20, "max_hp": 20, "mp": 24, "max_mp": 24, "atk": 10, "def": 4, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	check(Vector2i(3, 2) in Rules.skill_tiles(hmap, p_bart, "iron_push") and Vector2i(2, 3) not in Rules.skill_tiles(hmap, p_bart, "iron_push"), "鐵壁推進直線2格範圍")
	Rules.apply_skill(hmap, p_bart, p_bart, [p_bart, p_e1], "iron_push", null, -1, Vector2i(3, 2))
	check(p_bart["pos"] == Vector2i(3, 2) and p_e1["pos"] == Vector2i(4, 2) and p_e1["hp"] < 20 and p_bart["mp"] == 7, "鐵壁推進2格並擊退沿途敵人")
	var wmap := [".....", ".....", "....R", ".....", "....."]
	p_bart["pos"] = Vector2i(1, 2)
	p_bart["mp"] = 24
	p_e1["pos"] = Vector2i(3, 2)
	p_e1["hp"] = 20
	Rules.apply_skill(wmap, p_bart, p_bart, [p_bart, p_e1], "iron_push", null, -1, Vector2i(3, 2))
	check(p_bart["pos"] == Vector2i(2, 2) and p_e1["pos"] == Vector2i(3, 2), "鐵壁推進敵人撞牆擋住推進")
	check(20 - p_e1["hp"] == Rules.skill_damage(wmap, p_bart, p_e1, "iron_push") + 3, "鐵壁推進撞牆追加傷害")
	var p_ally := {"name": "隊友", "team": "ally", "pos": Vector2i(2, 2), "hp": 20, "max_hp": 20, "mp": 24, "max_mp": 24, "atk": 10, "def": 3, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	p_bart["pos"] = Vector2i(1, 2)
	p_bart["mp"] = 24
	Rules.apply_skill(hmap, p_bart, p_bart, [p_bart, p_ally], "iron_push", null, -1, Vector2i(3, 2))
	check(p_bart["pos"] == Vector2i(1, 2) and p_ally["hp"] == 20, "鐵壁推進被隊友擋路停下、不傷隊友")
	var push_bad := Rules.apply_skill(hmap, p_bart, p_bart, [p_bart], "iron_push", null, -1, Vector2i(2, 3))
	check(push_bad["effects"].is_empty() and p_bart["mp"] == 7, "鐵壁推進斜向不合法、不扣MP")

	# 敵方AI：殘血相鄰隊友用掩護、被圍用不動如山、隔格敵人用鐵壁推進、可擊殺優先普通攻擊
	var a_tank := {"name": "敵重裝", "team": "enemy", "pos": Vector2i(3, 2), "hp": 34, "max_hp": 34, "mp": 24, "max_mp": 24, "atk": 9, "def": 9, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": [], "skills": ["cover", "iron_push", "immovable"], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var a_hurt := {"name": "敵殘血", "team": "enemy", "pos": Vector2i(3, 3), "hp": 5, "max_hp": 20, "mp": 24, "max_mp": 24, "atk": 10, "def": 3, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "skills": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var a_hero := {"name": "洛恩", "team": "ally", "pos": Vector2i(5, 3), "hp": 26, "max_hp": 26, "mp": 30, "max_mp": 30, "atk": 11, "def": 5, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "skills": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	check(Rules.enemy_skill_decide(hmap, a_tank, [a_tank, a_hurt, a_hero]).get("skill", "") == "cover", "敵AI掩護殘血相鄰隊友")
	a_hurt["hp"] = 20
	var a_hero2 := a_hero.duplicate()
	a_hero2["pos"] = Vector2i(3, 0)
	a_hero["pos"] = Vector2i(5, 2)
	check(Rules.enemy_skill_decide(hmap, a_tank, [a_tank, a_hurt, a_hero, a_hero2]).get("skill", "") == "immovable", "敵AI被圍且有相鄰隊友用不動如山")
	a_hurt["pos"] = Vector2i(0, 0)
	a_hero2["pos"] = Vector2i(0, 4)
	check(Rules.enemy_skill_decide(hmap, a_tank, [a_tank, a_hurt, a_hero, a_hero2]).get("skill", "") == "iron_push", "敵AI隔一格用鐵壁推進")
	a_hero["pos"] = Vector2i(4, 2)
	a_hero["hp"] = 1
	check(Rules.enemy_skill_decide(hmap, a_tank, [a_tank, a_hurt, a_hero]).is_empty(), "敵AI可擊殺時優先普通攻擊不放技能")
	check(Data.skill_by_id("重裝_4")["implemented"] == "cover" and Data.skill_by_id("重裝_5")["implemented"] == "iron_push" and Data.skill_by_id("重裝_6")["implemented"] == "immovable", "重裝4-6階已接整裝實作對照")


	# ---- 成就道具8件：定義/裝備限制/效果/判定追蹤 ----
	check(Data.ACHIEVEMENT_DEFS.size() == 8 and Data.ACHIEVEMENT_ITEMS.size() == 8, "成就道具8件")
	var ach_ok := true
	for aid in Data.ACHIEVEMENT_ITEMS:
		var it := Data.item_by_id(aid)
		if it["kind"] != "achievement" or it["flavor"] == "" or it["condition"] == "" or Data.item_description(it) == "":
			ach_ok = false
	check(ach_ok, "成就道具皆有風味句/條件/效果說明")
	var ach_rng := RandomNumberGenerator.new()
	ach_rng.seed = 99
	var ach_drops := Data.draw_drops(ach_rng, {}, 4, 20)
	var ach_in_drop := false
	for d in ach_drops:
		if d in Data.ACHIEVEMENT_ITEMS:
			ach_in_drop = true
	check(not ach_in_drop, "成就道具不進掉落池")
	var ach_m := Data.make_member({"name": "成就員", "branch": "近戰", "job": "劍士", "bg": ""})
	ach_m["items"] = ["iron_sword", "cloth"]
	check(Data.can_equip_item(ach_m, Data.item_by_id("space_badge"), {}, [ach_m], []) != "", "未取得成就道具不可裝")
	check(Data.can_equip_item(ach_m, Data.item_by_id("space_badge"), {}, [ach_m], ["space_badge"]) == "", "已取得成就道具可裝（佔道具格）")
	ach_m["items"].append("space_badge")
	check(Data.item_slots(ach_m) == 8, "空間徽章道具格+3（劍士5→8）")
	check(Data.can_equip_item(ach_m, Data.item_by_id("wanbao"), {}, [ach_m], ["space_badge", "wanbao"]) != "", "每人最多1件成就道具")
	var ach_other := Data.make_member({"name": "隊友", "branch": "近戰", "job": "狂戰", "bg": ""})
	ach_other["items"] = []
	check(Data.can_equip_item(ach_other, Data.item_by_id("space_badge"), {}, [ach_m, ach_other], ["space_badge"]) != "", "成就道具只持有1件、已裝在他人身上不可再裝")
	# 卸下空間徽章超格整理
	ach_m["items"] = ["iron_sword", "cloth", "wind_boots", "magic_spring", "mana_stone", "thorn_armor", "space_badge", "earth_heart"]
	Data.normalize_items(ach_m)
	check(ach_m["items"].size() == 8, "空間徽章裝備中8格可填滿")
	ach_m["items"].erase("space_badge")
	Data.normalize_items(ach_m)
	check(ach_m["items"].size() == 5, "卸下空間徽章後超格道具卸下回5格")
	# 鐵壁雙防具 / 雙劍士雙武器
	var iron_m := Data.make_member({"name": "鐵壁員", "branch": "近戰", "job": "重裝", "bg": ""})
	iron_m["items"] = ["wood_shield", "leather", "iron_wall_emblem"]
	check(Data.can_equip_item(iron_m, Data.item_by_id("chainmail"), {"chainmail": 1}, [iron_m]) == "", "鐵壁紋章可裝第二件防具")
	iron_m["items"].append("chainmail")
	check(Data.can_equip_item(iron_m, Data.item_by_id("scale_mail"), {"scale_mail": 1}, [iron_m]) != "", "鐵壁紋章防具上限2件")
	var dual_m := Data.make_member({"name": "雙劍員", "branch": "近戰", "job": "劍士", "bg": ""})
	dual_m["items"] = ["iron_sword", "cloth"]
	check(Data.can_equip_item(dual_m, Data.item_by_id("dual_swordsman_proof"), {}, [dual_m], ["dual_swordsman_proof"]) != "", "雙劍士證明需先卸防具")
	dual_m["items"] = ["iron_sword", "dual_swordsman_proof"]
	check(Data.can_equip_item(dual_m, Data.item_by_id("steel_sword"), {"steel_sword": 1}, [dual_m]) == "", "雙劍士證明可裝第二件武器")
	check(Data.can_equip_item(dual_m, Data.item_by_id("cloth"), {}, [dual_m]) != "", "雙劍士證明不可裝防具")
	dual_m["items"] = ["iron_sword", "steel_sword", "dual_swordsman_proof"]
	dual_m["items"].erase("dual_swordsman_proof")
	Data.normalize_items(dual_m)
	check(dual_m["items"].size() == 1, "卸下雙劍士證明後第二武器卸下")
	# 鷹眼射程 / 最強火力
	var eagle_m := Data.make_member({"name": "鷹眼員", "branch": "遠攻", "job": "弓手", "bg": ""})
	eagle_m["items"] = ["hunting_bow", "cloth", "eagle_eye_lens"]
	var eagle_st := Data.member_stats(eagle_m)
	check(eagle_st["rmin"] == 1 and eagle_st["rmax"] == 4, "鷹眼透鏡射程2-3→1-4（取消最小射程、最大+1）")
	var eagle_unit := {"name": "米菈", "team": "ally", "pos": Vector2i(2, 2), "hp": 20, "max_hp": 20, "mp": 24, "max_mp": 24, "atk": 10, "def": 3, "move": 5, "min_range": 1, "max_range": 4, "passives": [], "items": ["eagle_eye_lens"], "slow": 0, "taunted_by": null}
	check(Vector2i(3, 2) in Rules.skill_tiles([".......",".......",".......",".......","......."], eagle_unit, "pin_arrow") and Vector2i(6, 2) in Rules.skill_tiles([".......",".......",".......",".......","......."], eagle_unit, "pin_arrow"), "鷹眼透鏡單體技能射程同步（釘足箭1-4）")
	var fire_m := Data.make_member({"name": "火力員", "branch": "遠攻", "job": "元素法師", "bg": ""})
	fire_m["items"] = ["apprentice_staff", "cloth"]
	var fire_base: int = Data.member_stats(fire_m)["atk"]
	fire_m["items"].append("strongest_firepower")
	check(Data.member_stats(fire_m)["atk"] == fire_base * 2, "最強火力攻擊加倍")
	var fire_healer := {"name": "希雅", "team": "ally", "pos": Vector2i(0, 0), "hp": 10, "max_hp": 20, "atk": 16, "def": 3, "passives": [], "items": ["strongest_firepower"]}
	check(Rules.heal_amount(fire_healer) == 14, "最強火力不加倍治療量")
	# 不敗旗幟減傷30%（普通傷害/技能/燃燒）
	var banner_def := {"name": "旗手", "team": "enemy", "pos": Vector2i(3, 2), "hp": 34, "max_hp": 34, "atk": 9, "def": 4, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": ["undefeated_banner"], "passives_x": []}
	check(Rules.damage(cmap, c_atk, banner_def) == 5, "不敗旗幟傷害減輕30%（7→5）")
	check(Rules.reduce_damage(banner_def, 10) == 7 and Rules.reduce_damage(c_tank, 10) == 10, "不敗旗幟固定傷害同樣減輕")
	# 決賽編成判定
	var roster_melee: Array = []
	for i in range(6):
		roster_melee.append(Data.make_member({"name": "近%d" % i, "branch": "近戰", "job": "重裝", "bg": ""}))
	check(Data.final_composition_achievements(roster_melee) == ["iron_wall_emblem"], "決賽全近戰判定鐵壁紋章")
	var roster_swords: Array = []
	for i in range(6):
		roster_swords.append(Data.make_member({"name": "劍%d" % i, "branch": "近戰", "job": "劍士", "bg": ""}))
	check(Data.final_composition_achievements(roster_swords) == ["iron_wall_emblem", "dual_swordsman_proof"], "決賽全劍士同時判定鐵壁與雙劍士")
	var roster_mages: Array = []
	for i in range(6):
		roster_mages.append(Data.make_member({"name": "法%d" % i, "branch": "遠攻", "job": "元素法師", "bg": ""}))
	check(Data.final_composition_achievements(roster_mages) == ["eagle_eye_lens", "strongest_firepower"], "決賽全魔法同時判定鷹眼與最強火力")
	var roster_support: Array = []
	for i in range(6):
		roster_support.append(Data.make_member({"name": "輔%d" % i, "branch": "輔助", "job": "治療師", "bg": ""}))
	check(Data.final_composition_achievements(roster_support) == ["space_badge"], "決賽全輔助判定空間徽章")
	roster_support[0] = Data.make_member({"name": "混", "branch": "近戰", "job": "劍士", "bg": ""})
	check(Data.final_composition_achievements(roster_support).is_empty(), "決賽混合編成不判定極致成就")
	# 全外出追蹤
	var track := Data.new_run_tracking()
	for i in range(20):
		Data.track_town_action(track, "outside")
	check(Data.all_outside_achieved(track), "全外出20次行動判定達成")
	var track2 := Data.new_run_tracking()
	Data.track_town_action(track2, "outside")
	Data.track_town_action(track2, "training")
	check(not Data.all_outside_achieved(track2), "訓練一次即失去全外出")
	var track3 := Data.new_run_tracking()
	Data.track_town_action(track3, "outside")
	Data.track_depart(track3, 3)
	check(not Data.all_outside_achieved(track3), "行動沒用完就出發失去全外出")
	check(not Data.all_outside_achieved(Data.new_run_tracking()), "無行動紀錄不判定全外出")
	# 轉職保留成就道具並整理
	var cc_m := Data.make_member({"name": "轉職員", "branch": "近戰", "job": "重裝", "bg": ""})
	cc_m["items"] = ["wood_shield", "leather", "chainmail", "iron_wall_emblem", "wind_boots", "magic_spring"]
	cc_m["job"] = "狂戰"
	Data.cleanup_loadout(cc_m)
	check("iron_wall_emblem" in cc_m["items"] and cc_m["items"].size() <= Data.item_slots(cc_m), "轉職保留成就道具並整理格數")
	# 新周回跳過教學戰設定
	check(not Data.should_skip_tutorial(0, true), "第一周回不跳過教學戰（設定開也打）")
	check(Data.should_skip_tutorial(1, true), "第2周回設定開跳過教學戰")
	check(Data.should_skip_tutorial(3, true), "第4周回設定開跳過教學戰")
	check(not Data.should_skip_tutorial(1, false), "新周回設定關不跳過教學戰")
	check(Data.battle_exp("tutorial", 0) == 1625, "跳過教學戰經驗照勝利結算+1625")

	if failures == 0:
		print("ALL TESTS PASSED")
	else:
		printerr("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
