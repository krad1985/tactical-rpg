extends SceneTree
## 規則層 headless 測試：godot --headless --path . --script tests/run_tests.gd

var failures := 0

func check(cond: bool, label: String) -> void:
	if cond:
		print("PASS: ", label)
	else:
		failures += 1
		printerr("FAIL: ", label)

## 道具測試用單位
func mk_unit(nm: String, team: String, pos: Vector2i, items: Array) -> Dictionary:
	return {"name": nm, "team": team, "pos": pos, "hp": 300, "max_hp": 400, "mp": 300, "max_mp": 600, "atk": 120, "def": 40, "move": 4, "min_range": 1, "max_range": 1, "healer": false, "job": "劍士", "skills": [], "passives": [], "items": items, "slow": 0, "taunted_by": null}

func _init() -> void:
	var map := [
		".....",
		".FF..",
		".F.R.",
		".....",
	]
	var hero := {"name": "洛恩", "team": "ally", "pos": Vector2i(0, 1), "hp": 260, "atk": 110, "def": 50, "move": 3, "min_range": 1, "max_range": 1}
	var foe := {"name": "敵", "team": "enemy", "pos": Vector2i(4, 1), "hp": 200, "atk": 100, "def": 40, "move": 3, "min_range": 1, "max_range": 1}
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
	check(Rules.damage(map, hero, foe_forest) == 50, "森林防禦修正")
	check(Rules.damage(map, hero, foe) == 70, "平地傷害公式")

	var decision := Rules.enemy_decide(map, foe, units)
	check(decision["target"] == null, "打不到時不攻擊")
	check(Rules.manhattan(decision["move_to"], hero["pos"]) < Rules.manhattan(foe["pos"], hero["pos"]), "AI 朝最近我方靠近")

	var foe_near := foe.duplicate()
	foe_near["pos"] = Vector2i(1, 0)
	var units2 := [hero, foe_near]
	var d2 := Rules.enemy_decide(map, foe_near, units2)
	check(d2["target"] == hero, "AI 在射程內會攻擊")

	# 治療者可治療自己（射程含自身格），滿血時不列入目標
	var healer := {"name": "希雅", "team": "ally", "pos": Vector2i(0, 3), "hp": 120, "max_hp": 200, "atk": 80, "def": 30, "move": 5, "min_range": 1, "max_range": 2, "healer": true}
	var hurt_ally := {"name": "洛恩", "team": "ally", "pos": Vector2i(0, 1), "hp": 100, "max_hp": 260, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false}
	var heal_units := [healer, hurt_ally, foe]
	check(Rules.effective_min_range(healer) == 0, "治療有效射程下限為0")
	var heal_targets := Rules.action_targets(healer, heal_units)
	check(healer in heal_targets, "治療目標包含自己")
	check(hurt_ally in heal_targets, "治療目標包含射程內隊友")
	check(foe not in heal_targets, "治療目標不含敵方")
	healer["hp"] = 200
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
	var lorn := {"name": "洛恩", "team": "ally", "pos": Vector2i(2, 2), "hp": 150, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var e1 := {"name": "敵1", "team": "enemy", "pos": Vector2i(3, 2), "hp": 200, "max_hp": 200, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var e2 := {"name": "敵2", "team": "enemy", "pos": Vector2i(4, 2), "hp": 200, "max_hp": 200, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var e_diag := {"name": "敵斜", "team": "enemy", "pos": Vector2i(3, 3), "hp": 200, "max_hp": 200, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var sunits := [lorn, e1, e2, e_diag]

	# 突刺：直線2格穿透，斜格不在範圍；施放同時打中直線兩敵、扣MP
	var thrust_tiles := Rules.skill_tiles(smap, lorn, "thrust")
	check(Vector2i(4, 2) in thrust_tiles and Vector2i(3, 3) not in thrust_tiles and Vector2i(5, 2) not in thrust_tiles, "突刺直線2格範圍")
	var thrust_targets := Rules.thrust_units(smap, lorn, sunits, Vector2i(3, 2))
	check(e1 in thrust_targets and e2 in thrust_targets and e_diag not in thrust_targets, "突刺單方向穿透目標")
	Rules.apply_skill(smap, lorn, e1, sunits, "thrust")
	check(e1["hp"] < 200 and e2["hp"] < 200 and e_diag["hp"] == 200, "突刺同時傷害直線兩敵")
	check(lorn["mp"] == 255, "突刺扣 MP 45")

	# 初階治療：通用技能射程0-2含自己（洛恩武器射程1，技能射程以技能為準）
	check(lorn in Rules.skill_targets(smap, lorn, sunits, "minor_heal"), "初階治療可治療自己")
	Rules.apply_skill(smap, lorn, lorn, sunits, "minor_heal")
	check(lorn["hp"] > 150 and lorn["mp"] == 205, "初階治療回復並扣 MP")

	# MP 不足不可施放；回復不超過上限
	lorn["mp"] = 30
	check(not Rules.can_afford(lorn, "thrust"), "MP不足不可選技能")
	check(Rules.apply_skill(smap, lorn, e1, sunits, "thrust")["effects"].is_empty() and lorn["mp"] == 30, "MP不足施放無效果不扣MP")
	Rules.regen_mp(lorn)
	check(lorn["mp"] == 60, "每回合 MP 回復上限10%")
	lorn["mp"] = 290
	Rules.regen_mp(lorn)
	check(lorn["mp"] == 300, "MP 回復不超過上限")

	# 盾擊擊退；撞牆追加傷害不移動
	var bart := {"name": "巴爾特", "team": "ally", "pos": Vector2i(1, 1), "hp": 340, "max_hp": 340, "mp": 240, "max_mp": 240, "atk": 90, "def": 90, "move": 4, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var e3 := {"name": "敵3", "team": "enemy", "pos": Vector2i(2, 1), "hp": 200, "max_hp": 200, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var bunits := [bart, e3]
	Rules.apply_skill(smap, bart, e3, bunits, "shield_bash")
	check(e3["pos"] == Vector2i(3, 1) and e3["hp"] < 200, "盾擊擊退1格")
	var e_wall := {"name": "敵牆", "team": "enemy", "pos": Vector2i(3, 2), "hp": 200, "max_hp": 200, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	bart["pos"] = Vector2i(2, 2)
	var hp_before: int = e_wall["hp"]
	Rules.apply_skill(smap, bart, e_wall, [bart, e_wall], "shield_bash")
	check(e_wall["pos"] == Vector2i(3, 2) and hp_before - e_wall["hp"] == Rules.skill_damage(smap, bart, e_wall, "shield_bash") + 30, "盾擊撞牆不移動且追加傷害")

	# 挑釁：周圍2格敵人被標記，AI 優先攻擊挑釁者而非更脆的目標
	bart["pos"] = Vector2i(4, 4)
	bart["mp"] = 240
	var e_near := {"name": "敵近", "team": "enemy", "pos": Vector2i(5, 4), "hp": 200, "max_hp": 200, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var e_far := {"name": "敵遠", "team": "enemy", "pos": Vector2i(4, 1), "hp": 200, "max_hp": 200, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var fragile := {"name": "米菈", "team": "ally", "pos": Vector2i(6, 4), "hp": 50, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 30, "move": 5, "min_range": 2, "max_range": 3, "healer": false, "slow": 0, "taunted_by": null}
	var tunits := [bart, fragile, e_near, e_far]
	Rules.apply_skill(smap, bart, bart, tunits, "taunt")
	check(e_near["taunted_by"] == bart and e_far["taunted_by"] == null, "挑釁只影響周圍2格敵人")
	var tdecision := Rules.enemy_decide(smap, e_near, tunits)
	check(tdecision["target"] == bart, "被挑釁敵人優先攻擊挑釁者")

	# 釘足箭：傷害＋下回合移動-2；拋射環形3-4
	var mira := {"name": "米菈", "team": "ally", "pos": Vector2i(0, 2), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 30, "move": 5, "min_range": 2, "max_range": 3, "healer": false, "slow": 0, "taunted_by": null}
	var e4 := {"name": "敵4", "team": "enemy", "pos": Vector2i(3, 2), "hp": 200, "max_hp": 200, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	Rules.apply_skill(smap, mira, e4, [mira, e4], "pin_arrow")
	check(e4["hp"] < 200 and e4["slow"] == 2, "釘足箭傷害並緩速")
	check(not Rules.move_range(smap, e4, [mira, e4]).has(Vector2i(3, 2) + Vector2i(0, 4)), "緩速後移動範圍縮小")
	Rules.clear_debuff_fresh([e4], "enemy")
	Rules.tick_debuffs([e4], "enemy")
	check(e4["slow"] == 0, "釘足箭緩速於目標回合結束後清除")
	var lob_tiles := Rules.skill_tiles(smap, mira, "lob")
	check(Vector2i(3, 2) in lob_tiles and Vector2i(4, 2) in lob_tiles and Vector2i(2, 2) not in lob_tiles, "拋射環形3-4（2格內打不到）")

	# 範圍治療：射程0-2選中心、十字內友軍回復，十字外斜格不在範圍
	var shia := {"name": "希雅", "team": "ally", "pos": Vector2i(4, 2), "hp": 120, "max_hp": 200, "mp": 400, "max_mp": 400, "atk": 80, "def": 30, "move": 5, "min_range": 1, "max_range": 2, "healer": true, "slow": 0, "taunted_by": null}
	var ally_cross := {"name": "隊友十字", "team": "ally", "pos": Vector2i(4, 4), "hp": 100, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var ally_diag := {"name": "隊友斜", "team": "ally", "pos": Vector2i(5, 4), "hp": 100, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "slow": 0, "taunted_by": null}
	var hunits := [shia, ally_cross, ally_diag]
	check(Vector2i(4, 3) in Rules.cross_heal_center_tiles(smap, shia, hunits), "範圍治療射程0-2可選中心格")
	var cross_targets := Rules.cross_heal_units(smap, shia, hunits, Vector2i(4, 3))
	check(shia in cross_targets and ally_cross in cross_targets and ally_diag not in cross_targets, "範圍治療中心十字目標")
	Rules.apply_skill(smap, shia, shia, hunits, "cross_heal", null, -1, Vector2i(4, 3))
	check(shia["hp"] > 120 and ally_cross["hp"] > 100 and ally_diag["hp"] == 100 and shia["mp"] == 150, "範圍治療同時回復中心十字內我方並扣MP")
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
	# 開頭招募選取：選一取消改選、滿額拒第三人、換批清零、確認條件（2026-12-21 使用者實測 bug）
	var batch: Array = Flow.RECRUIT_POOL.slice(0, 3)
	var pick: Array = Flow.toggle_recruit_choice([], batch, batch[0]["name"])
	check(pick == [batch[0]["name"]], "招募選一位")
	pick = Flow.toggle_recruit_choice(pick, batch, batch[0]["name"])
	check(pick.is_empty(), "招募再點已選者取消、名額釋出")
	pick = Flow.toggle_recruit_choice(pick, batch, batch[1]["name"])
	pick = Flow.toggle_recruit_choice(pick, batch, batch[2]["name"])
	check(pick.size() == 2 and Flow.recruit_ready(pick, batch), "招募取消後改選他人並選滿可確認")
	check(Flow.toggle_recruit_choice(pick, batch, batch[0]["name"]).size() == 2, "招募選滿後第三位不加入")
	check(not Flow.recruit_ready([batch[0]["name"]], batch), "招募未選滿不可確認")
	check(not Flow.recruit_ready([], batch), "招募未選不可確認")
	# 換一批：已選清零重選，舊批名字不在新批時不可選、也不可確認
	var pick_after_refresh: Array = []
	check(pick_after_refresh.is_empty() and not Flow.recruit_ready(pick_after_refresh, batch), "招募換批後已選清零")
	var other_batch: Array = Flow.RECRUIT_POOL.slice(3, 6)
	check(Flow.toggle_recruit_choice([], other_batch, batch[0]["name"]).is_empty(), "招募舊批候選不在新批不可選")
	check(not Flow.recruit_ready([batch[0]["name"], other_batch[0]["name"]], other_batch), "招募跨批湊兩位不可確認")
	var sched := Flow.make_schedule(rng)
	check(sched.size() == 5, "賽程5場")
	check(sched[4]["final"] == true and sched[4]["team"] == "輝煌冒險團" and sched[4]["captain"] == "瑟琳娜", "決賽為輝煌冒險團（瑟琳娜）")
	var uniq := {}
	for m in sched.slice(0, 4):
		uniq[m["team"]] = true
	check(uniq.size() == 4, "風格隊不重複")
	var venues_ok := true
	for m in sched:
		if m["venue"] not in Flow.VENUES:
			venues_ok = false
	check(venues_ok, "賽程場地合法")

	# ---- 版本檢查（只提示下載，不自動更新） ----
	var UpdaterScript := load("res://scripts/updater.gd")
	check(UpdaterScript.version_greater("0.1.6", "0.1.5"), "版本 0.1.6 > 0.1.5")
	check(not UpdaterScript.version_greater("0.1.6", "0.1.6"), "同版無新版")
	check(not UpdaterScript.version_greater("v0.1.5", "0.1.6"), "舊版不提示")
	check(UpdaterScript.version_greater("0.1.10", "0.1.9"), "版本數字比對非字串比對")
	check(UpdaterScript.has_new_version("0.1.9", "v0.1.10"), "有新版提示下載")
	check(not UpdaterScript.has_new_version("0.1.10", "0.1.10"), "已是最新不提示")
	check(UpdaterScript.RELEASES_URL.begins_with("https://github.com/"), "下載連結指向 GitHub Releases")

	# ---- 城鎮/整裝規則 ----
	check(Data.skill_catalog().size() == 63, "技能目錄63個")
	check(Data.ITEMS.size() == 99, "道具目錄99種（原60＋方案A第二批36＋補滿加6去3）")
	var kind_counts := {"weapon": 0, "armor": 0, "special": 0, "tool": 0}
	var item_ids := {}
	var ids_unique := true
	for e in Data.ITEMS:
		kind_counts[e[2]] += 1
		if item_ids.has(e[0]):
			ids_unique = false
		item_ids[e[0]] = true
	check(ids_unique and kind_counts == {"weapon": 33, "armor": 22, "special": 33, "tool": 11}, "道具分類33武器/22防具/33特殊品/11工具且id不重複（補滿方案每列11格全滿）")
	# 覆蓋：六弓手特殊品/工具需30格，以99種全池重算可用種類
	var archer_fill_kinds := 0
	for e in Data.ITEMS:
		if e[2] in ["special", "tool"] and e[3] in ["全", "遠攻"]:
			archer_fill_kinds += 1
	check(archer_fill_kinds == 44 and archer_fill_kinds * 2 >= 30, "覆蓋檢查六弓手特殊/工具44種可填30格")
	var slots_ok := true
	for job in Data.JOBS.keys():
		var want := 12 if Data.is_special_job(job) else 10
		if Data.total_slots(job) != want:
			slots_ok = false
	check(slots_ok, "一般九職業共10格、特殊三職業共12格")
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
	# 技能裝備限制【2026-12-24】：1階全職業、2階同系、3階以上本職業；被動四類【2026-12-25】通用6＋三系專用各4
	member["skills"] = []
	check(Data.can_equip_skill(member, Data.skill_by_id("治療師_2")) != "", "2階跨系不可裝（劍士裝淨化）")
	check(Data.can_equip_skill(member, Data.skill_by_id("重裝_2")) == "", "2階同系可裝（劍士裝守勢）")
	check(Data.can_equip_skill(member, Data.skill_by_id("元素法師_1")) == "", "1階全職業可裝（劍士裝火花）")
	check(Data.can_equip_passive(member, Data.passive_by_id("passive_heal_up")) == "限輔助職業", "被動專用跨系不可裝（劍士裝治療增幅）")
	check(Data.can_equip_passive(member, Data.passive_by_id("passive_def")) == "", "被動同系專用可裝（劍士裝堅韌意志，解鎖降1級）")
	check(Data.can_equip_passive(member, Data.passive_by_id("passive_hp")) == "", "通用被動可裝（劍士裝體魄鍛鍊）")
	var branch_counts := {"通用": 0, "近戰": 0, "遠攻": 0, "輔助": 0}
	for pv in Data.PASSIVES:
		branch_counts[pv["branch"]] += 1
	check(branch_counts == {"通用": 6, "近戰": 4, "遠攻": 4, "輔助": 4}, "被動四類通用6＋三系各4")
	# 通用被動三系皆可裝（等級拉滿排除解鎖因素）
	for job_name in ["劍士", "弓手", "治療師", "劍聖", "大魔導", "聖女"]:
		var gm := Data.make_member({"name": "測", "branch": String(Data.JOBS[job_name]["branch"]), "job": job_name, "bg": ""})
		gm["level"] = 16
		gm["skills"] = []
		var all_general_ok := true
		for pv in Data.PASSIVES:
			if pv["branch"] == "通用" and Data.can_equip_passive(gm, pv) != "":
				all_general_ok = false
		check(all_general_ok, "通用被動%s可裝" % job_name)
	# 特殊職業專用照 branch：劍聖近戰／大魔導遠攻／聖女輔助
	var saint_m := Data.make_member({"name": "測聖", "branch": "近戰", "job": "劍聖", "bg": ""})
	saint_m["level"] = 16; saint_m["skills"] = []
	check(Data.can_equip_passive(saint_m, Data.passive_by_id("passive_counter")) == "" and Data.can_equip_passive(saint_m, Data.passive_by_id("passive_water")) == "限遠攻職業", "劍聖專用照近戰")
	var arch_m := Data.make_member({"name": "測魔", "branch": "遠攻", "job": "大魔導", "bg": ""})
	arch_m["level"] = 16; arch_m["skills"] = []
	check(Data.can_equip_passive(arch_m, Data.passive_by_id("passive_water")) == "" and Data.can_equip_passive(arch_m, Data.passive_by_id("passive_counter")) == "限近戰職業", "大魔導專用照遠攻")
	var holy_m := Data.make_member({"name": "測女", "branch": "輔助", "job": "聖女", "bg": ""})
	holy_m["level"] = 16; holy_m["skills"] = []
	check(Data.can_equip_passive(holy_m, Data.passive_by_id("passive_heal_up")) == "" and Data.can_equip_passive(holy_m, Data.passive_by_id("passive_counter")) == "限近戰職業", "聖女專用照輔助")
	# 解鎖只降：堅韌意志/祝福擴散1級、全能修練/詛咒汲取7級（輔助替換沿用原ID、解鎖不變）
	check(int(Data.passive_by_id("passive_def")["unlock"]) == 1 and int(Data.passive_by_id("passive_rock")["unlock"]) == 1, "堅韌意志/祝福擴散解鎖1級")
	check(int(Data.passive_by_id("passive_allround")["unlock"]) == 7 and int(Data.passive_by_id("passive_regen")["unlock"]) == 7, "全能修練/詛咒汲取解鎖7級")
	check(Data.passive_by_id("passive_rock")["name"] == "祝福擴散" and Data.passive_by_id("passive_regen")["name"] == "詛咒汲取" and Data.passive_by_id("passive_burn_resist")["name"] == "治療餘韻" and int(Data.passive_by_id("passive_burn_resist")["unlock"]) == 13, "輔助被動替換名稱/解鎖（沿用原ID）")
	# 整裝表四區塊：通用3欄＋三系各2欄=9欄，區塊內解鎖低在左上
	var pgroups := Data.passive_table_groups()
	check(pgroups.size() == 4 and int(pgroups[0]["cols"]) == 3 and int(pgroups[1]["cols"]) == 2 and int(pgroups[2]["cols"]) == 2 and int(pgroups[3]["cols"]) == 2, "被動表四區塊欄數3+2+2+2")
	var groups_sorted := true
	for grp in pgroups:
		var prev_unlock := 0
		for pid in grp["ids"]:
			var u := int(Data.passive_by_id(pid)["unlock"])
			if u < prev_unlock:
				groups_sorted = false
			prev_unlock = u
	check(groups_sorted, "被動區塊內解鎖低在左上")
	# 洛恩依當前職業系別判定
	var lorn_rule := Data.make_member({"name": "洛恩", "branch": "近戰", "job": "劍士", "bg": ""})
	lorn_rule["skills"] = []
	check(Data.can_equip_skill(lorn_rule, Data.skill_by_id("治療師_2")) != "", "洛恩劍士時2階輔助不可裝")
	lorn_rule["job"] = "治療師"
	check(Data.can_equip_skill(lorn_rule, Data.skill_by_id("治療師_2")) == "", "洛恩轉治療師後2階輔助可裝")
	check(Data.can_equip_passive(lorn_rule, Data.passive_by_id("passive_counter")) == "限近戰職業", "洛恩轉治療師後近戰專用被動不可裝")
	lorn_rule["level"] = 16
	check(Data.can_equip_passive(lorn_rule, Data.passive_by_id("passive_hp")) == "", "洛恩轉治療師後通用被動仍可裝")
	# 舊存檔清理：不合規自動卸下並回報名稱，合規保留
	var old_save_m := Data.make_member({"name": "舊檔員", "branch": "近戰", "job": "劍士", "bg": ""})
	old_save_m["level"] = 16
	old_save_m["skills"] = ["劍士_1", "治療師_1", "治療師_2", "重裝_2", "重裝_3", "passive_heal_up", "passive_hp"]
	var removed_names: Array = Data.cleanup_loadout(old_save_m)
	check(old_save_m["skills"] == ["劍士_1", "治療師_1", "重裝_2", "passive_hp"], "舊存檔清理保留合規技能")
	check(removed_names.size() == 3 and "淨化" in removed_names and "挑釁" in removed_names and "治療增幅" in removed_names, "舊存檔清理回報卸下名稱")
	# 舊存檔零卸下：改版前各系合法被動（原三系各6）改版後不是留原系就是變通用，cleanup 不得卸下任何被動
	var legacy_by_branch := {"近戰": ["passive_hp", "passive_def", "passive_counter", "passive_lowhp", "passive_move", "passive_first_strike"], "遠攻": ["passive_atk", "passive_forest_walk", "passive_grass_wind", "passive_kill_mp", "passive_water", "passive_terrain_free"], "輔助": ["passive_heal_up", "passive_mp", "passive_rock", "passive_allround", "passive_burn_resist", "passive_regen"]}
	for legacy_job in ["劍士", "元素法師", "祝福者"]:
		var legacy_m := Data.make_member({"name": "舊檔", "branch": String(Data.JOBS[legacy_job]["branch"]), "job": legacy_job, "bg": ""})
		legacy_m["level"] = 16
		# 被動上限內取原系合法被動（劍士3/法師祝福4），含變通用與留原系兩種
		legacy_m["skills"] = legacy_by_branch[String(Data.JOBS[legacy_job]["branch"])].slice(0, Data.passive_cap(legacy_job))
		var legacy_before: Array = legacy_m["skills"].duplicate()
		var legacy_removed: Array = Data.cleanup_loadout(legacy_m)
		check(legacy_m["skills"] == legacy_before and legacy_removed.is_empty(), "舊存檔被動零卸下（%s）" % legacy_job)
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
	check(base_atk - Data.member_stats(pmage)["atk"] == 40, "攻擊被動數值生效")
	# 技能格無序集合：主動佔滿時被動不可裝；卸一主動後被動可直接裝（不需位置調整）
	pmage["skills"] = ["元素法師_1", "元素法師_2", "元素法師_3", "元素法師_4", "元素法師_5", "元素法師_6", "元素法師_7"]
	check(Data.can_equip_passive(pmage, Data.passive_by_id("passive_atk")) == "技能格已滿", "主動佔滿技能格被動不可裝")
	pmage["skills"].erase("元素法師_1")
	check(Data.can_equip_passive(pmage, Data.passive_by_id("passive_atk")) == "", "卸一主動後被動直接可裝（無序集合）")
	var forest_unit := {"pos": Vector2i(0, 0), "move": 4, "team": "ally", "hp": 100, "passives": ["passive_forest_walk"]}
	check(Rules.move_range([".FF"], forest_unit, [forest_unit]).has(Vector2i(2, 0)), "林間行者森林成本1")
	# 洛恩三系、其他人支線內
	var lorn_m := Data.make_member({"name": "洛恩", "branch": "近戰", "job": "劍士", "bg": ""})
	check(Data.allowed_jobs(lorn_m).size() == 9, "洛恩可轉三系九職業")
	check(Data.allowed_jobs(member).size() == 3, "一般隊員限支線內轉職")
	# 特殊人才：12格、專精技能樹、固定特殊職業、加入等級
	var alice_m := Data.make_member(Flow.ALICE)
	var verd_m := Data.make_member(Flow.VERDANDI)
	var orl_m := Data.make_member(Flow.ORLANDO)
	check(alice_m["job"] == "聖女" and verd_m["job"] == "大魔導" and orl_m["job"] == "劍聖", "特殊人才特殊職業")
	check(Data.total_slots("聖女") == 12 and Data.total_slots("大魔導") == 12 and Data.total_slots("劍聖") == 12, "特殊職業12格")
	check(int(Data.JOBS["聖女"]["skill_slots"]) == 8 and Data.item_slots(alice_m) == 4, "聖女技能8道具4")
	check(alice_m["skills"] == ["治療師_1", "祝福者_1"], "艾莉絲治療＋祝福起手")
	check(int(alice_m["level"]) == 3 and int(verd_m["level"]) == 5 and int(orl_m["level"]) == 2, "特殊人才加入等級依解鎖輪次")
	check("元素法師_3" in verd_m["skills"], "薇爾丹蒂加入自帶雷鏈")
	alice_m["level"] = 16
	alice_m["skills"] = []
	check(Data.can_equip_skill(alice_m, Data.skill_by_id("治療師_7")) == "" and Data.can_equip_skill(alice_m, Data.skill_by_id("祝福者_7")) == "", "聖女可裝治療＋祝福專精")
	check(Data.can_equip_skill(alice_m, Data.skill_by_id("詛咒師_3")) != "", "聖女不可裝詛咒專精")
	verd_m["level"] = 16
	verd_m["skills"] = []
	check(Data.can_equip_skill(verd_m, Data.skill_by_id("元素法師_7")) == "" and Data.can_equip_skill(verd_m, Data.skill_by_id("遊俠_3")) != "", "大魔導沿用元素法師專精")
	orl_m["level"] = 16
	orl_m["skills"] = []
	check(Data.can_equip_skill(orl_m, Data.skill_by_id("劍士_7")) == "" and Data.can_equip_skill(orl_m, Data.skill_by_id("狂戰_3")) != "", "劍聖沿用劍士專精")
	check(Data.allowed_jobs(alice_m) == ["聖女"], "特殊人才固定特殊職業不可轉職")
	check("聖女" not in Data.allowed_jobs(lorn_m) and Data.allowed_jobs(lorn_m).size() == 9, "一般人不可轉入特殊職業")
	check(Data.passive_cap("劍聖") == 3 and Data.passive_cap("聖女") == 4 and Data.passive_cap("大魔導") == 4, "特殊職業被動上限")
	alice_m["skills"] = ["治療師_3", "祝福者_3", "詛咒師_3"]
	Data.cleanup_loadout(alice_m)
	check(alice_m["skills"] == ["治療師_3", "祝福者_3"], "整裝清理保留聖女雙專精")
	check(Rules.job_matches({"job": "聖女"}, "治療師") and Rules.job_matches({"job": "大魔導"}, "元素法師") and not Rules.job_matches({"job": "聖女"}, "詛咒師"), "工具專精加強特殊職業視同對應職業")
	check(Flow.talent_available(Flow.ORLANDO, 1, {}, []) and not Flow.talent_available(Flow.ALICE, 1, {}, []), "奧蘭多第1輪後、艾莉絲第2輪後解鎖")
	check(Flow.talent_available(Flow.ALICE, 2, {}, []) and not Flow.talent_available(Flow.VERDANDI, 2, {}, []), "薇爾丹蒂第3輪後解鎖")
	check(Flow.talent_available(Flow.VERDANDI, 4, {}, []) and not Flow.talent_available(Flow.VERDANDI, 5, {}, []), "特殊人才開放至決賽前城鎮、決賽後不觸發")
	check(not Flow.talent_available(Flow.ALICE, 3, {"alice": true}, []) and not Flow.talent_available(Flow.ALICE, 3, {}, ["艾莉絲"]), "已完成或已在隊伍不重複招募")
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
	# 掉落統一（方案A第三批）：教學/主戰/外出全部8選4、萬寶囊9選4、優先未持有、滿2件不掉、基礎不進池、稀有度權重
	var rng2 := RandomNumberGenerator.new()
	rng2.seed = 777
	check(Data.drop_spec("outside_plains") == {"choices": 8, "picks": 4} and Data.drop_spec("main") == {"choices": 8, "picks": 4} and Data.drop_spec("tutorial") == {"choices": 8, "picks": 4}, "掉落規格教學/主戰/外出全部8選4")
	check(Data.drop_spec("main", true) == {"choices": 9, "picks": 4}, "萬寶囊裝備中掉落候選+1（9選4）")
	check(absf(Data.drop_weight(5, 0) / Data.drop_weight(1, 0) - 0.10) < 0.001 and absf(Data.drop_weight(5, 3) / Data.drop_weight(1, 3) - 0.50) < 0.001, "稀有度權重最高/最低比第1輪約1/10、第4輪約1/2")
	check(Data.drop_weight(5, 0) > 0.0, "高階道具第一輪即可能掉（無章節池鎖定）")
	check(Data.can_equip_achievement({"items": []}, "wanbao") and not Data.can_equip_achievement({"achievement_item": "space_badge", "items": []}, "wanbao"), "成就道具每人最多裝1件")
	check(Data.party_has_wanbao([{"items": []}, {"achievement_item": "wanbao", "items": []}]) and not Data.party_has_wanbao([{"items": []}]), "萬寶囊裝備判定接口")
	var drops := Data.draw_drops(rng2, {"steel_sword": 2}, 0, 8)
	check(drops.size() == 8, "外出掉落抽8件候選")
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
	# 混入已持有：只剩鋼劍未持有時，鋼劍必在候選內，其餘由已持有補齊
	var nearly := {}
	for e in Data.ITEMS:
		if int(e[4]) >= 1 and e[0] != "steel_sword":
			nearly[e[0]] = 1
	var prio := Data.draw_drops(rng2, nearly, 0, 8)
	check(prio.size() == 8 and "steel_sword" in prio, "抽選未持有不足時已持有補齊、未持有必入候選")
	# 收集模擬（方案A第三批）：起始已收集16種（基礎7＋原團隊非基礎5＋公會補給4，招募基礎飾品不計）；
	# 掉落8選4候選6未持有＋2已持有，想集種類的玩家4件全選新道具（未持有6件夠選），收集數可精確驗算。
	# 正常路徑每章外出1次：教學＋5章×（外出＋主戰）＝11場×4件＝44件，16＋44＝60，決賽掉落領取當下達成收集60種。
	var sim_start := {"wind_boots": 1, "magic_spring": 1, "poison_arrow": 1, "mana_stone": 1, "amulet": 1}
	for k in range(Data.GUILD_SUPPLY_PICKS):
		sim_start[Data.GUILD_SUPPLY_ITEMS[k]] = 1
	check(Data.collected_kinds(sim_start) == 16, "起始已收集16種（基礎7＋原團隊5＋補給4）")
	var sim_paths := {}
	for path_name in ["normal", "outside2", "branch"]:
		var sim_events: Array = [["tutorial", 0]]
		for r in range(5):
			sim_events.append(["outside_plains", r])
			if path_name == "outside2":
				sim_events.append(["outside_cave", r])
			sim_events.append(["main", r])
			if path_name == "branch" and r < 3:
				# 分支劇情戰鬥（未來）：特殊人才每位兩場招募戰，解鎖後該章城鎮打，合計扣一次行動（本批不實作，僅驗算）
				sim_events.append(["branch", r])
				sim_events.append(["branch", r])
		var sim_inv := sim_start.duplicate()
		var srng := RandomNumberGenerator.new()
		srng.seed = 20261225
		var collect_at := ""
		var picks := 0
		for ev in sim_events:
			var spec := Data.drop_spec(ev[0])
			var choices := Data.draw_drops(srng, sim_inv, int(ev[1]), int(spec["choices"]))
			var ordered := choices.filter(func(cid): return int(sim_inv.get(cid, 0)) == 0) + choices.filter(func(cid): return int(sim_inv.get(cid, 0)) > 0)
			for k in range(mini(int(spec["picks"]), ordered.size())):
				sim_inv[ordered[k]] = int(sim_inv.get(ordered[k], 0)) + 1
				picks += 1
			if collect_at == "" and Data.collection_achieved(sim_inv):
				collect_at = "%s/round%d" % [ev[0], int(ev[1])]
		sim_paths[path_name] = {"kinds": Data.collected_kinds(sim_inv), "picks": picks, "at": collect_at, "events": sim_events.size()}
	check(Data.collection_target() == 60, "收集成就目標60種（99種池中收集60種，使用者拍板）")
	check(sim_paths["normal"]["events"] == 11 and sim_paths["normal"]["picks"] == 44 and sim_paths["normal"]["kinds"] == 60 and sim_paths["normal"]["at"] == "main/round4", "正常路徑每章外出1次整輪收集60種（11場44件，決賽掉落達成）")
	check(sim_paths["outside2"]["events"] == 16 and sim_paths["outside2"]["picks"] == 64 and sim_paths["outside2"]["kinds"] == 80, "每章外出2次整輪收集80種（16場64件）")
	check(sim_paths["branch"]["events"] == 17 and sim_paths["branch"]["picks"] == 68 and sim_paths["branch"]["kinds"] == 84 and sim_paths["branch"]["at"] == "main/round2", "正常路徑加分支戰鬥6場收集84種（+24種，提前至第3章主戰後達成）")
	# 填滿保證（使用者要求第1章主戰開打前就要可滿）：補給確認後基礎飾品自動補滿空格，
	# 不靠掉落運氣。最差編成＝原團隊22格＋重裝6＋弓手7＝35格，開局即滿；
	# 一般編成（法師3＋狂戰4＝29格）同樣開局滿。第1章主戰前空格保證0。
	var fill_worst: Array = []
	for base in Flow.ORIGINAL_TEAM:
		fill_worst.append(Data.make_member(base))
	fill_worst[0]["items"].append("wind_boots")
	fill_worst[1]["items"].append("magic_spring")
	fill_worst[2]["items"].append("poison_arrow")
	fill_worst[3]["items"] = ["apprentice_heal_staff", "amulet", "mana_stone"]
	fill_worst.append(Data.make_member({"name": "葛倫", "branch": "近戰", "job": "重裝", "bg": ""}, true))
	fill_worst.append(Data.make_member({"name": "琳恩", "branch": "遠攻", "job": "弓手", "bg": ""}, true))
	var fill_inv := {"wind_boots": 1, "magic_spring": 1, "poison_arrow": 1, "mana_stone": 1, "amulet": 1}
	Data.grant_guild_supply(fill_worst, fill_inv, Data.GUILD_SUPPLY_ITEMS.slice(0, 4))
	var fill_n := Data.fill_basic_accessories(fill_worst, fill_inv, fill_worst)
	var fill_slots_total := 0
	var fill_equipped_total := 0
	var fill_distinct_ok := true
	for m in fill_worst:
		fill_slots_total += Data.item_slots(m)
		fill_equipped_total += m["items"].size()
		var seen_i := {}
		for iid in m["items"]:
			if iid in seen_i:
				fill_distinct_ok = false
			seen_i[iid] = true
	check(fill_slots_total == 35 and fill_equipped_total == 35 and fill_distinct_ok, "最差編成35格開局補給後全滿（基礎飾品補%d格，同種一人一件）" % fill_n)
	check(Data.fill_basic_accessories(fill_worst, fill_inv, fill_worst) == 0, "已滿格再補滿為0件（不超格）")
	check(Data.collected_kinds(fill_inv) == 16, "基礎飾品補滿不計收集（仍16種）")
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
	check(before_ch4_train < 36000 and after_one_train >= 36000 and sim_exp >= 36000 and Data.level_from_exp(after_one_train) == 16, "節奏模擬平均6人第四章一次訓練達16級開七階（訓練基準隨輪次加7pct後）（%d→一次%d→兩次%d）" % [before_ch4_train, after_one_train, sim_exp])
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
	var final_foes := Flow.make_enemy_team(rng3, {"round": 5, "venue": "山地", "team": "輝煌冒險團", "style": "全能", "captain": "瑟琳娜", "final": true})
	check(final_foes.size() == 6 and final_foes[0]["captain"] and final_foes[0]["name"] == "瑟琳娜", "決賽輝煌冒險團6人含隊長瑟琳娜")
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
	var burn_unit := {"name": "站火者", "team": "enemy", "pos": Vector2i(1, 1), "hp": 200}
	var tick1 := Rules.tick_burning([burn_unit], burn2)
	check(burn_unit["hp"] == 200 - Rules.BURN_DAMAGE * 2 and tick1["burning"][Vector2i(1, 1)]["turns"] == 2, "燃燒格站上每回合受傷（依層數）")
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

	# ---- 道具風味說明：99 種各一句 ----
	var flavor_ok := Data.ITEMS.size() == 99 and Data.ITEM_FLAVOR.size() == 99
	for e in Data.ITEMS:
		if Data.item_by_id(e[0]).get("flavor", "") == "":
			flavor_ok = false
	check(flavor_ok, "99種道具皆有風味說明")
	check(Data.item_by_id("trap_tool")["flavor"].contains("絆住敵人腳步") and Data.item_by_id("chainmail")["flavor"].contains("比鐵甲輕"), "風味說明範例（陷阱工具／鎖子甲）")

	# ---- 傷害公式與反擊【已定】：攻擊-防禦、保底攻擊10%；基本不反擊 ----
	var cmap := [".....", ".....", ".....", ".....", "....."]
	var c_atk := {"name": "攻", "team": "ally", "pos": Vector2i(2, 2), "hp": 300, "max_hp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": []}
	var c_tank := {"name": "坦", "team": "enemy", "pos": Vector2i(3, 2), "hp": 340, "max_hp": 340, "atk": 90, "def": 200, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": []}
	check(Rules.damage(cmap, c_atk, c_tank) == 11, "傷害保底攻擊10%（110攻打200防=11）")
	check(Rules.counter_rate(c_tank) == 0 and Rules.counter_damage(cmap, c_tank, c_atk) == 0, "基本規則不反擊")
	var fx0 := Rules.resolve_attack(cmap, c_atk, c_tank, Rules.damage(cmap, c_atk, c_tank))
	check(c_tank["hp"] == 329 and c_atk["hp"] == 300 and fx0.size() == 1, "無反擊來源時攻擊不被反擊")
	# 被動30%：坦攻9打防5=4傷，反擊 round(4*0.3)=1
	c_tank["passives"] = ["passive_counter"]
	check(Rules.counter_rate(c_tank) == 30 and Rules.counter_damage(cmap, c_tank, c_atk) == 12, "被動受擊反擊30%")
	# 決鬥手套50%取最高不疊加：round(4*0.5)=2
	c_tank["items"] = ["lucky_dice"]
	check(Rules.counter_rate(c_tank) == 50 and Rules.counter_damage(cmap, c_tank, c_atk) == 20, "決鬥手套反擊50%、多來源取最高")
	check(Data.item_by_id("lucky_dice")["name"] == "決鬥手套" and Data.item_by_id("lucky_dice")["flavor"] != "", "幸運骰改決鬥手套含風味句")
	# 射程外不反擊（弓手最小射程2，貼身不反擊）
	var c_archer := {"name": "弓", "team": "enemy", "pos": Vector2i(3, 2), "hp": 200, "max_hp": 200, "atk": 100, "def": 30, "move": 5, "min_range": 2, "max_range": 3, "passives": ["passive_counter"], "items": []}
	check(Rules.counter_damage(cmap, c_archer, c_atk) == 0, "攻擊者不在反擊射程內不反擊")
	c_atk["pos"] = Vector2i(0, 2)
	check(Rules.counter_damage(cmap, c_archer, c_atk) > 0, "射程內才反擊")
	c_atk["pos"] = Vector2i(2, 2)
	# 倒地不反擊
	c_tank["hp"] = 10
	var fx1 := Rules.resolve_attack(cmap, c_atk, c_tank, 50)
	check(c_tank["hp"] == 0 and c_atk["hp"] == 300 and fx1.size() == 1, "倒地不反擊")
	# 荊棘甲反傷50與反擊同時發生；反擊不觸發反擊（攻方也有反擊來源也不連鎖）
	c_tank["hp"] = 340
	c_tank["items"] = ["lucky_dice", "thorn_armor"]
	c_atk["passives"] = ["passive_counter"]
	var fx2 := Rules.resolve_attack(cmap, c_atk, c_tank, 20)
	check(c_atk["hp"] == 300 - 20 - Rules.THORN_REFLECT and fx2.size() == 3, "反擊與荊棘反傷同時結算、反擊不連鎖")
	# 守勢：施放扣MP、防禦提升、期間反擊50%、敵方回合後清除
	var c_bart := {"name": "巴爾特", "team": "ally", "pos": Vector2i(2, 2), "hp": 340, "max_hp": 340, "mp": 240, "max_mp": 240, "atk": 90, "def": 90, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null}
	var c_foe := {"name": "敵", "team": "enemy", "pos": Vector2i(3, 2), "hp": 200, "max_hp": 200, "mp": 200, "max_mp": 200, "atk": 160, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null}
	var dmg_before := Rules.damage(cmap, c_foe, c_bart)
	Rules.apply_skill(cmap, c_bart, c_bart, [c_bart, c_foe], "stance")
	check(c_bart["mp"] == 180 and bool(c_bart.get("stance", false)), "守勢施放扣MP並進入守勢")
	check(Rules.damage(cmap, c_foe, c_bart) == dmg_before - Rules.STANCE_DEF_BONUS, "守勢期間防禦提升")
	check(Rules.counter_rate(c_bart) == 50, "守勢期間反擊50%")
	Rules.tick_statuses([c_bart])
	check(not bool(c_bart.get("stance", false)) and Rules.counter_rate(c_bart) == 0, "守勢於敵方回合後清除")
	# 傷害技能也觸發反擊（突刺打中帶決鬥手套者）
	var c_lorn := {"name": "洛恩", "team": "ally", "pos": Vector2i(2, 2), "hp": 260, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null}
	var c_e := {"name": "敵", "team": "enemy", "pos": Vector2i(3, 2), "hp": 200, "max_hp": 200, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": ["lucky_dice"], "slow": 0, "taunted_by": null}
	Rules.apply_skill(cmap, c_lorn, c_e, [c_lorn, c_e], "thrust")
	check(c_e["hp"] < 200 and c_lorn["hp"] < 260, "傷害技能觸發目標反擊")

	# ---- 暴擊【已定】：不做命中率（必中）、基礎暴擊率10%、暴擊傷害1.5倍 ----
	var k_unit := {"name": "暴", "team": "ally", "pos": Vector2i(2, 2), "hp": 300, "max_hp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": []}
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
	check(Rules.crit_damage(100) == 150 and Rules.crit_damage(30) == 45 and Rules.crit_damage(10) == 15, "暴擊傷害1.5倍四捨五入")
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
	var k_atk := {"name": "攻", "team": "ally", "pos": Vector2i(2, 2), "hp": 300, "max_hp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": []}
	var k_def := {"name": "守", "team": "enemy", "pos": Vector2i(3, 2), "hp": 340, "max_hp": 340, "atk": 90, "def": 40, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": ["lucky_dice"], "crit_bonus": 90}
	# 反擊傷害：守攻9打防5=4，50%反擊=2，暴擊1.5倍=3
	var k_fx := Rules.resolve_attack(cmap, k_atk, k_def, Rules.crit_damage(7), k_rng, true)
	check(k_def["hp"] == 340 - 11 and k_fx[0]["kind"] == "crit" and k_fx[0]["text"].contains("暴擊"), "普通攻擊暴擊結算與飄字")
	check(k_atk["hp"] == 270 and k_fx[1]["text"].contains("暴擊") and k_fx[1]["text"].contains("反擊"), "反擊可暴擊")
	# 傷害技能暴擊（crit_override強制，多目標同判）；治療不暴擊
	var k_lorn := {"name": "洛恩", "team": "ally", "pos": Vector2i(2, 2), "hp": 260, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null}
	var k_e1 := {"name": "敵1", "team": "enemy", "pos": Vector2i(3, 2), "hp": 200, "max_hp": 200, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null}
	var k_e2 := {"name": "敵2", "team": "enemy", "pos": Vector2i(4, 2), "hp": 200, "max_hp": 200, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null}
	# 突刺普通傷害 max(1, 11-4-3)=4，暴擊=6，兩目標同判
	var k_res := Rules.apply_skill(cmap, k_lorn, k_e1, [k_lorn, k_e1, k_e2], "thrust", k_rng, 1)
	check(bool(k_res["crit"]) and k_e1["hp"] == 140 and k_e2["hp"] == 140, "傷害技能暴擊、多目標同判")
	var k_heal := Rules.apply_skill(cmap, k_lorn, k_lorn, [k_lorn], "minor_heal", k_rng, 1)
	check(not bool(k_heal["crit"]), "治療不暴擊")

	# ---- 重裝4-6階：掩護／鐵壁推進／不動如山 ----
	var hmap := [".......", ".......", ".......", ".......", "......."]
	var h_bart := {"name": "巴爾特", "team": "ally", "pos": Vector2i(2, 2), "hp": 340, "max_hp": 340, "mp": 240, "max_mp": 240, "atk": 90, "def": 90, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var h_mira := {"name": "米菈", "team": "ally", "pos": Vector2i(3, 2), "hp": 80, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 30, "move": 5, "min_range": 2, "max_range": 3, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var h_foe := {"name": "敵", "team": "enemy", "pos": Vector2i(4, 2), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 160, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var hunits2 := [h_bart, h_mira, h_foe]
	check(h_mira in Rules.skill_targets(hmap, h_bart, hunits2, "cover") and h_foe not in Rules.skill_targets(hmap, h_bart, hunits2, "cover"), "掩護目標限相鄰隊友")
	var cover_bad := Rules.apply_skill(hmap, h_bart, h_foe, hunits2, "cover")
	check(cover_bad["effects"].is_empty() and h_bart["mp"] == 240, "掩護選敵人不合法、不扣MP")
	Rules.apply_skill(hmap, h_bart, h_mira, hunits2, "cover")
	check(h_bart["pos"] == Vector2i(3, 2) and h_mira["pos"] == Vector2i(2, 2) and h_bart["mp"] == 120, "掩護交換位置並扣MP120")
	check(Rules.coverer_of(h_mira) == h_bart, "掩護關係建立")
	# 敵普通攻擊米菈：傷害改打巴爾特、掩護消耗；下一次攻擊照常打米菈
	Rules.resolve_attack(hmap, h_foe, h_mira, 70)
	check(h_mira["hp"] == 80 and h_bart["hp"] == 270 and Rules.coverer_of(h_mira).is_empty(), "掩護承受下一次攻擊傷害並消耗")
	Rules.resolve_attack(hmap, h_foe, h_mira, 70)
	check(h_mira["hp"] == 10, "掩護消耗後攻擊照常命中原目標")
	# 技能傷害也攔截（突刺打米菈、巴爾特承受），附加效果仍在原目標另測釘足
	h_bart["mp"] = 240
	h_mira["pos"] = Vector2i(3, 2)
	h_bart["pos"] = Vector2i(2, 2)
	Rules.apply_skill(hmap, h_bart, h_mira, hunits2, "cover")
	var bart_hp_before: int = h_bart["hp"]
	Rules.apply_skill(hmap, h_foe, h_mira, hunits2, "pin_arrow")
	check(h_mira["hp"] == 10 and h_bart["hp"] < bart_hp_before and h_mira["slow"] == 2, "掩護攔截技能傷害、緩速仍作用原目標")

	# 不動如山：自身+相鄰隊友防禦大升、免疫擊退、2回合後消失；斜格隊友不受
	var i_bart := {"name": "巴爾特", "team": "ally", "pos": Vector2i(2, 2), "hp": 340, "max_hp": 340, "mp": 240, "max_mp": 240, "atk": 90, "def": 90, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var i_ally := {"name": "相鄰", "team": "ally", "pos": Vector2i(2, 3), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 30, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var i_diag := {"name": "斜格", "team": "ally", "pos": Vector2i(3, 3), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 30, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var i_foe := {"name": "敵", "team": "enemy", "pos": Vector2i(3, 2), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 160, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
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
	var p_bart := {"name": "巴爾特", "team": "ally", "pos": Vector2i(1, 2), "hp": 340, "max_hp": 340, "mp": 240, "max_mp": 240, "atk": 90, "def": 90, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var p_e1 := {"name": "敵1", "team": "enemy", "pos": Vector2i(3, 2), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	check(Vector2i(3, 2) in Rules.skill_tiles(hmap, p_bart, "iron_push") and Vector2i(2, 3) not in Rules.skill_tiles(hmap, p_bart, "iron_push"), "鐵壁推進直線2格範圍")
	Rules.apply_skill(hmap, p_bart, p_bart, [p_bart, p_e1], "iron_push", null, -1, Vector2i(3, 2))
	check(p_bart["pos"] == Vector2i(3, 2) and p_e1["pos"] == Vector2i(4, 2) and p_e1["hp"] < 200 and p_bart["mp"] == 70, "鐵壁推進2格並擊退沿途敵人")
	var wmap := [".....", ".....", "....R", ".....", "....."]
	p_bart["pos"] = Vector2i(1, 2)
	p_bart["mp"] = 240
	p_e1["pos"] = Vector2i(3, 2)
	p_e1["hp"] = 200
	Rules.apply_skill(wmap, p_bart, p_bart, [p_bart, p_e1], "iron_push", null, -1, Vector2i(3, 2))
	check(p_bart["pos"] == Vector2i(2, 2) and p_e1["pos"] == Vector2i(3, 2), "鐵壁推進敵人撞牆擋住推進")
	check(200 - p_e1["hp"] == Rules.skill_damage(wmap, p_bart, p_e1, "iron_push") + 30, "鐵壁推進撞牆追加傷害")
	var p_ally := {"name": "隊友", "team": "ally", "pos": Vector2i(2, 2), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 30, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	p_bart["pos"] = Vector2i(1, 2)
	p_bart["mp"] = 240
	Rules.apply_skill(hmap, p_bart, p_bart, [p_bart, p_ally], "iron_push", null, -1, Vector2i(3, 2))
	check(p_bart["pos"] == Vector2i(1, 2) and p_ally["hp"] == 200, "鐵壁推進被隊友擋路停下、不傷隊友")
	var push_bad := Rules.apply_skill(hmap, p_bart, p_bart, [p_bart], "iron_push", null, -1, Vector2i(2, 3))
	check(push_bad["effects"].is_empty() and p_bart["mp"] == 70, "鐵壁推進斜向不合法、不扣MP")

	# 敵方AI：殘血相鄰隊友用掩護、被圍用不動如山、隔格敵人用鐵壁推進、可擊殺優先普通攻擊
	var a_tank := {"name": "敵重裝", "team": "enemy", "pos": Vector2i(3, 2), "hp": 340, "max_hp": 340, "mp": 240, "max_mp": 240, "atk": 90, "def": 90, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": [], "skills": ["cover", "iron_push", "immovable"], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var a_hurt := {"name": "敵殘血", "team": "enemy", "pos": Vector2i(3, 3), "hp": 50, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 30, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "skills": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var a_hero := {"name": "洛恩", "team": "ally", "pos": Vector2i(5, 3), "hp": 260, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "skills": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	check(Rules.enemy_skill_decide(hmap, a_tank, [a_tank, a_hurt, a_hero]).get("skill", "") == "cover", "敵AI掩護殘血相鄰隊友")
	a_hurt["hp"] = 200
	var a_hero2 := a_hero.duplicate()
	a_hero2["pos"] = Vector2i(3, 0)
	a_hero["pos"] = Vector2i(5, 2)
	check(Rules.enemy_skill_decide(hmap, a_tank, [a_tank, a_hurt, a_hero, a_hero2]).get("skill", "") == "immovable", "敵AI被圍且有相鄰隊友用不動如山")
	a_hurt["pos"] = Vector2i(0, 0)
	a_hero2["pos"] = Vector2i(0, 4)
	check(Rules.enemy_skill_decide(hmap, a_tank, [a_tank, a_hurt, a_hero, a_hero2]).get("skill", "") == "iron_push", "敵AI隔一格用鐵壁推進")
	a_hero["pos"] = Vector2i(4, 2)
	a_hero["hp"] = 10
	check(Rules.enemy_skill_decide(hmap, a_tank, [a_tank, a_hurt, a_hero]).is_empty(), "敵AI可擊殺時優先普通攻擊不放技能")
	check(Data.skill_by_id("重裝_4")["implemented"] == "cover" and Data.skill_by_id("重裝_5")["implemented"] == "iron_push" and Data.skill_by_id("重裝_6")["implemented"] == "immovable", "重裝4-6階已接整裝實作對照")

	# ---- 城牆（重裝7）／捨身擊（狂戰2）／跳劈（狂戰3）----
	var wmap2 := [".........", ".........", ".........", ".........", ".........", ".........", "........."]
	var w_bart := {"name": "巴爾特", "team": "ally", "pos": Vector2i(2, 3), "hp": 340, "max_hp": 340, "mp": 600, "max_mp": 600, "atk": 90, "def": 90, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var w_mira := {"name": "米菈", "team": "ally", "pos": Vector2i(2, 2), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 30, "move": 5, "min_range": 2, "max_range": 3, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var w_foe := {"name": "敵", "team": "enemy", "pos": Vector2i(6, 3), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 160, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var wunits := [w_bart, w_mira, w_foe]
	var walls: Dictionary = {}
	check(Vector2i(3, 3) in Rules.skill_tiles(wmap2, w_bart, "city_wall", wunits, walls) and Vector2i(4, 3) not in Rules.skill_tiles(wmap2, w_bart, "city_wall", wunits, walls), "城牆可點相鄰中心格")
	var wall_bad := Rules.apply_skill(wmap2, w_bart, w_bart, wunits, "city_wall", null, -1, Vector2i(4, 3), walls)
	check(wall_bad["effects"].is_empty() and w_bart["mp"] == 600 and walls.is_empty(), "城牆選非相鄰格不合法、不扣MP")
	w_foe["pos"] = Vector2i(3, 2)
	check(not Rules.wall_placement_valid(wmap2, w_bart, Vector2i(3, 3), wunits, walls), "城牆牆身有單位不可築")
	w_foe["pos"] = Vector2i(6, 3)
	Rules.apply_skill(wmap2, w_bart, w_bart, wunits, "city_wall", null, -1, Vector2i(3, 3), walls)
	check(walls.size() == 3 and walls.has(Vector2i(3, 2)) and walls.has(Vector2i(3, 4)) and int(walls[Vector2i(3, 3)]["turns"]) == 2 and w_bart["mp"] == 330, "城牆生成直向3格2回合、扣MP270")
	check(not Rules.move_range(wmap2, w_foe, wunits, walls).has(Vector2i(3, 3)) and Rules.move_range(wmap2, w_foe, wunits, walls).has(Vector2i(4, 3)), "城牆阻擋移動")
	check(Rules.line_blocked_by_wall(Vector2i(6, 3), Vector2i(2, 3), walls) and not Rules.line_blocked_by_wall(Vector2i(6, 1), Vector2i(2, 3), walls), "城牆阻擋直線射擊、斜線不擋")
	var w_shooter := {"name": "敵弓", "team": "enemy", "pos": Vector2i(5, 3), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 140, "def": 30, "move": 0, "min_range": 2, "max_range": 3, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var w_ally_shooter := w_shooter.duplicate()
	w_ally_shooter["team"] = "ally"
	var w_behind := w_foe.duplicate()
	w_behind["pos"] = Vector2i(2, 3)
	check(w_behind not in Rules.action_targets(w_ally_shooter, [w_ally_shooter, w_behind], walls) and w_behind in Rules.action_targets(w_ally_shooter, [w_ally_shooter, w_behind]), "城牆後直線目標不可選為普通攻擊目標")
	check(Rules.enemy_decide(wmap2, w_shooter, [w_shooter, w_bart], walls)["target"] == null, "敵AI不隔牆直線射擊")
	# 掩護：米菈(2,2)相鄰牆格(3,2)，斜射手(5,0)攻13打防3=10，掩護減半=5；近戰與敵方牆不減半
	var w_diag := {"name": "斜射手", "team": "enemy", "pos": Vector2i(5, 0), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 130, "def": 30, "move": 5, "min_range": 2, "max_range": 4, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	check(Rules.damage(wmap2, w_diag, w_mira) == 100 and Rules.damage(wmap2, w_diag, w_mira, walls) == 50, "城牆後方友軍遠程傷害減半")
	var w_melee := w_diag.duplicate()
	w_melee["pos"] = Vector2i(2, 1)
	check(Rules.damage(wmap2, w_melee, w_mira, walls) == 100, "城牆掩護不減近戰傷害")
	var enemy_walls := {Vector2i(3, 2): {"team": "enemy", "turns": 2}}
	check(Rules.damage(wmap2, w_diag, w_mira, enemy_walls) == 100, "敵方城牆不掩護我方")
	check(Rules.skill_damage(wmap2, w_diag, w_mira, "pin_arrow", walls) == 20 and Rules.skill_damage(wmap2, w_diag, w_mira, "lob", walls) == 70, "釘足箭吃城牆掩護、拋射越過障礙不吃")
	var w_pin := w_diag.duplicate()
	w_pin["pos"] = Vector2i(5, 2)
	check(w_mira not in Rules.skill_targets(wmap2, w_pin, [w_pin, w_mira], "pin_arrow", walls), "釘足箭直線被城牆阻擋")
	var w_lob := w_diag.duplicate()
	w_lob["pos"] = Vector2i(6, 2)
	check(w_mira in Rules.skill_targets(wmap2, w_lob, [w_lob, w_mira], "lob", walls), "拋射可越牆攻擊")
	check(bool(Rules.knockback_result(wmap2, Vector2i(1, 2), w_mira, wunits, walls)["blocked"]), "擊退撞城牆被擋（追加傷害）")
	var w_thrust := {"name": "劍士", "team": "ally", "pos": Vector2i(4, 2), "hp": 260, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null}
	check(Vector2i(2, 2) not in Rules.skill_tiles(wmap2, w_thrust, "thrust", [], walls) and Vector2i(3, 2) not in Rules.skill_tiles(wmap2, w_thrust, "thrust", [], walls), "突刺直線被城牆阻擋")
	var w_counter := {"name": "反擊弓", "team": "enemy", "pos": Vector2i(5, 2), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 140, "def": 30, "move": 5, "min_range": 2, "max_range": 3, "passives": ["passive_counter"], "items": [], "slow": 0, "taunted_by": null}
	check(Rules.counter_damage(wmap2, w_counter, w_mira, walls) == 0 and Rules.counter_damage(wmap2, w_counter, w_mira) > 0, "遠程反擊直線被城牆阻擋")
	Rules.tick_walls(walls)
	check(walls.size() == 3 and int(walls[Vector2i(3, 3)]["turns"]) == 1, "城牆第1回合後仍在")
	Rules.tick_walls(walls)
	check(walls.is_empty(), "城牆2回合後消失")
	# 路障工具專精加強：寬度3→5、持續2→3
	var w_tool := w_bart.duplicate()
	w_tool["items"] = ["barricade_tool"]
	w_tool["mp"] = 600
	var walls5: Dictionary = {}
	Rules.apply_skill(wmap2, w_tool, w_tool, [w_tool], "city_wall", null, -1, Vector2i(3, 3), walls5)
	check(walls5.size() == 5 and int(walls5[Vector2i(3, 3)]["turns"]) == 3, "路障工具加強城牆5格3回合")
	# 捨身擊：中傷害=普通+3、反傷3、扣MP70
	var r_ber := {"name": "賽恩", "team": "ally", "pos": Vector2i(2, 2), "hp": 280, "max_hp": 280, "mp": 240, "max_mp": 240, "atk": 130, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var r_foe := {"name": "敵", "team": "enemy", "pos": Vector2i(3, 2), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var r_ally := r_foe.duplicate()
	r_ally["team"] = "ally"
	r_ally["pos"] = Vector2i(2, 3)
	var reckless_bad := Rules.apply_skill(wmap2, r_ber, r_ally, [r_ber, r_foe, r_ally], "reckless_strike")
	check(reckless_bad["effects"].is_empty() and r_ber["mp"] == 240, "捨身擊選隊友不合法、不扣MP")
	Rules.apply_skill(wmap2, r_ber, r_foe, [r_ber, r_foe, r_ally], "reckless_strike")
	check(r_foe["hp"] == 80 and r_ber["hp"] == 250 and r_ber["mp"] == 170, "捨身擊中傷害12、反傷3、扣MP70")
	r_ber["hp"] = 30
	r_ber["mp"] = 240
	r_foe["hp"] = 200
	Rules.apply_skill(wmap2, r_ber, r_foe, [r_ber, r_foe], "reckless_strike")
	check(r_ber["hp"] == 0, "捨身擊反傷可致死")
	# 跳劈：落點相鄰敵人低傷害、隊友不受、扣MP110；可越牆、不可落佔據格
	var l_ber := {"name": "尤金", "team": "ally", "pos": Vector2i(2, 2), "hp": 280, "max_hp": 280, "mp": 240, "max_mp": 240, "atk": 130, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var l_e1 := {"name": "敵1", "team": "enemy", "pos": Vector2i(4, 1), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var l_e2 := l_e1.duplicate()
	l_e2["pos"] = Vector2i(4, 3)
	var l_ally := l_e1.duplicate()
	l_ally["team"] = "ally"
	l_ally["pos"] = Vector2i(3, 2)
	var lunits := [l_ber, l_e1, l_e2, l_ally]
	var leap_tiles := Rules.skill_tiles(wmap2, l_ber, "leap_strike", lunits, {Vector2i(3, 2): {"team": "enemy", "turns": 2}})
	check(Vector2i(4, 2) in leap_tiles and Vector2i(3, 2) not in leap_tiles and Vector2i(5, 2) not in leap_tiles and Vector2i(2, 2) not in leap_tiles, "跳劈落點2格內空地、可越牆")
	var leap_bad := Rules.apply_skill(wmap2, l_ber, l_ber, lunits, "leap_strike", null, -1, Vector2i(3, 2))
	check(leap_bad["effects"].is_empty() and l_ber["mp"] == 240 and l_ber["pos"] == Vector2i(2, 2), "跳劈落佔據格不合法、不扣MP")
	Rules.apply_skill(wmap2, l_ber, l_ber, lunits, "leap_strike", null, -1, Vector2i(4, 2))
	check(l_ber["pos"] == Vector2i(4, 2) and l_e1["hp"] == 140 and l_e2["hp"] == 140 and l_ally["hp"] == 200 and l_ber["mp"] == 130, "跳劈落點相鄰敵人低傷害、隊友不受、扣MP110")
	# 敵AI：捨身擊斬殺、跳劈打兩名、城牆擋前方（MP足夠時）
	var ai_ber := {"name": "敵狂戰", "team": "enemy", "pos": Vector2i(2, 2), "hp": 280, "max_hp": 280, "mp": 240, "max_mp": 240, "atk": 130, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "skills": ["reckless_strike", "leap_strike"], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var ai_hero := {"name": "洛恩", "team": "ally", "pos": Vector2i(3, 2), "hp": 110, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "skills": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	check(Rules.enemy_skill_decide(wmap2, ai_ber, [ai_ber, ai_hero]).get("skill", "") == "reckless_strike", "敵AI捨身擊斬殺普通攻擊殺不掉的目標")
	ai_ber["hp"] = 30
	check(Rules.enemy_skill_decide(wmap2, ai_ber, [ai_ber, ai_hero]).get("skill", "") != "reckless_strike", "敵AI殘血不捨身擊自殺")
	ai_ber["hp"] = 280
	var ai_h1 := ai_hero.duplicate()
	ai_h1["pos"] = Vector2i(4, 1)
	ai_h1["hp"] = 200
	var ai_h2 := ai_hero.duplicate()
	ai_h2["pos"] = Vector2i(4, 3)
	ai_h2["hp"] = 200
	var leap_decision := Rules.enemy_skill_decide(wmap2, ai_ber, [ai_ber, ai_h1, ai_h2])
	check(leap_decision.get("skill", "") == "leap_strike" and leap_decision.get("target_pos", Vector2i.ZERO) == Vector2i(4, 2), "敵AI跳劈打落點相鄰兩名敵人")
	var ai_tank := {"name": "敵重裝", "team": "enemy", "pos": Vector2i(4, 3), "hp": 340, "max_hp": 340, "mp": 600, "max_mp": 600, "atk": 90, "def": 90, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": [], "skills": ["city_wall"], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0}
	var ai_a1 := ai_hero.duplicate()
	ai_a1["pos"] = Vector2i(1, 2)
	ai_a1["hp"] = 200
	var ai_a2 := ai_hero.duplicate()
	ai_a2["pos"] = Vector2i(1, 4)
	ai_a2["hp"] = 200
	var wall_decision := Rules.enemy_skill_decide(wmap2, ai_tank, [ai_tank, ai_a1, ai_a2])
	check(wall_decision.get("skill", "") == "city_wall" and wall_decision.get("target_pos", Vector2i.ZERO) == Vector2i(3, 3), "敵AI朝敵人方向築城牆")
	ai_tank["mp"] = 240
	check(Rules.enemy_skill_decide(wmap2, ai_tank, [ai_tank, ai_a1, ai_a2]).is_empty(), "敵AI MP不足不築城牆（基礎MP240<270）")
	check(Data.skill_by_id("重裝_7")["implemented"] == "city_wall" and Data.skill_by_id("狂戰_2")["implemented"] == "reckless_strike" and Data.skill_by_id("狂戰_3")["implemented"] == "leap_strike", "城牆／捨身擊／跳劈已接整裝實作對照")


	# ---- 旋風斬（狂戰4）／血怒（狂戰5）／擒抱投擲（狂戰6）----
	var b_ber := {"name": "狂戰", "team": "ally", "pos": Vector2i(3, 3), "hp": 280, "max_hp": 280, "mp": 400, "max_mp": 400, "atk": 130, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0, "blood_rage_turns": 0}
	var b_e1 := {"name": "敵1", "team": "enemy", "pos": Vector2i(4, 3), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0, "blood_rage_turns": 0}
	var b_e2 := b_e1.duplicate(); b_e2["pos"] = Vector2i(3, 2)
	var b_ally := b_e1.duplicate(); b_ally["team"] = "ally"; b_ally["pos"] = Vector2i(2, 3); b_ally["def"] = 50
	var b_diag := b_e1.duplicate(); b_diag["pos"] = Vector2i(4, 4)
	var ber_units := [b_ber, b_e1, b_e2, b_ally, b_diag]
	check(Rules.skill_targets(wmap2, b_ber, ber_units, "whirlwind").size() == 3, "旋風斬目標含相鄰敵我、不含斜角")
	Rules.apply_skill(wmap2, b_ber, b_ber, ber_units, "whirlwind")
	check(b_e1["hp"] == 110 and b_e2["hp"] == 110 and b_ally["hp"] == 120 and b_diag["hp"] == 200 and b_ber["hp"] == 280 and b_ber["mp"] == 250, "旋風斬不分敵我中傷害、扣MP150")
	var whirl_bad := Rules.apply_skill(wmap2, b_ber, b_ber, [b_ber], "whirlwind")
	check(whirl_bad["effects"].is_empty() and b_ber["mp"] == 250, "旋風斬周圍無單位不合法、不扣MP")
	# 血怒：分段加成、3回合、治療減半
	b_ber["hp"] = 210; b_ber["blood_rage_turns"] = 3
	check(Rules.blood_rage_bonus(b_ber) == 0, "血怒75%HP加成+0")
	b_ber["hp"] = 140
	check(Rules.blood_rage_bonus(b_ber) == 20, "血怒50%HP加成+2")
	b_ber["hp"] = 130
	check(Rules.blood_rage_bonus(b_ber) == 40 and Rules.damage(wmap2, b_ber, b_e1) == 130, "血怒低於50%HP加成+4並計入傷害")
	b_ber["hp"] = 60
	check(Rules.blood_rage_bonus(b_ber) == 60, "血怒低於25%HP加成+6")
	b_ber["blood_rage_turns"] = 0; b_ber["hp"] = 130; b_ber["mp"] = 400
	Rules.apply_skill(wmap2, b_ber, b_ber, ber_units, "blood_rage")
	check(int(b_ber["blood_rage_turns"]) == 3 and b_ber["mp"] == 200, "血怒持續3回合、扣MP200")
	var b_healer := {"name": "希雅", "team": "ally", "pos": Vector2i(3, 4), "hp": 200, "max_hp": 200, "mp": 400, "max_mp": 400, "atk": 80, "def": 30, "move": 5, "min_range": 1, "max_range": 2, "healer": true, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0, "blood_rage_turns": 0}
	check(Rules.heal_received(b_ber, 140) == 70 and Rules.heal_received(b_ally, 140) == 140, "血怒期間治療減半")
	Rules.apply_skill(wmap2, b_healer, b_ber, [b_healer, b_ber], "heal")
	check(b_ber["hp"] == 200, "治療技能套血怒減半（14→7）")
	b_ber["hp"] = 130
	Rules.apply_skill(wmap2, b_healer, b_healer, [b_healer, b_ber], "cross_heal", null, -1, b_ber["pos"])
	check(b_ber["hp"] == 163, "範圍治療套血怒減半（66→33）")
	for i in range(3):
		Rules.tick_statuses([b_ber])
	check(int(b_ber["blood_rage_turns"]) == 0 and Rules.blood_rage_bonus(b_ber) == 0, "血怒3回合後結束")
	# 擒抱投擲：落點＋相鄰不分敵我、落點驗證、不動如山免疫
	var g_ber := b_ber.duplicate(); g_ber["pos"] = Vector2i(2, 3); g_ber["hp"] = 280; g_ber["mp"] = 400; g_ber["blood_rage_turns"] = 0
	var g_tgt := b_e1.duplicate(); g_tgt["pos"] = Vector2i(3, 3); g_tgt["hp"] = 200
	var g_e2 := b_e1.duplicate(); g_e2["pos"] = Vector2i(5, 2); g_e2["hp"] = 200
	var g_ally := b_ally.duplicate(); g_ally["pos"] = Vector2i(5, 4); g_ally["hp"] = 200; g_ally["def"] = 40
	var grap_units := [g_ber, g_tgt, g_e2, g_ally]
	check(Vector2i(5, 3) in Rules.grapple_landing_tiles(wmap2, g_ber, grap_units) and Vector2i(6, 3) not in Rules.grapple_landing_tiles(wmap2, g_ber, grap_units) and Vector2i(5, 2) not in Rules.grapple_landing_tiles(wmap2, g_ber, grap_units), "擒抱落點3格內空地")
	var grapple_bad := Rules.apply_skill(wmap2, g_ber, g_tgt, grap_units, "grapple_throw", null, -1, Vector2i(6, 3))
	check(grapple_bad["effects"].is_empty() and g_ber["mp"] == 400 and g_tgt["pos"] == Vector2i(3, 3), "擒抱落點超出3格不合法、不扣MP")
	g_tgt["immovable_turns"] = 2
	check(g_tgt not in Rules.skill_targets(wmap2, g_ber, grap_units, "grapple_throw"), "不動如山不可選為擒抱目標")
	var grapple_immune := Rules.apply_skill(wmap2, g_ber, g_tgt, grap_units, "grapple_throw", null, -1, Vector2i(5, 3))
	check(grapple_immune["effects"].is_empty() and g_ber["mp"] == 400, "擒抱投擲被不動如山免疫、不扣MP")
	g_tgt["immovable_turns"] = 0
	Rules.apply_skill(wmap2, g_ber, g_tgt, grap_units, "grapple_throw", null, -1, Vector2i(5, 3))
	check(g_tgt["pos"] == Vector2i(5, 3) and g_tgt["hp"] == 110 and g_e2["hp"] == 110 and g_ally["hp"] == 110 and g_ber["hp"] == 280 and g_ber["mp"] == 140, "擒抱落點與相鄰單位不分敵我中傷害、扣MP260")
	# 落點相鄰施放者時施放者也受波及
	g_tgt["pos"] = Vector2i(3, 3); g_tgt["hp"] = 200; g_ber["mp"] = 400
	Rules.apply_skill(wmap2, g_ber, g_tgt, [g_ber, g_tgt], "grapple_throw", null, -1, Vector2i(2, 2))
	check(g_tgt["pos"] == Vector2i(2, 2) and g_ber["hp"] == 190, "擒抱落點相鄰施放者、施放者受波及")
	# 繩索／鉤索專精加強：距離與傷害
	g_ber["hp"] = 280; g_ber["mp"] = 400; g_ber["items"] = ["rope"]
	g_tgt["pos"] = Vector2i(3, 3); g_tgt["hp"] = 300; g_tgt["max_hp"] = 300
	check(Rules.grapple_range(g_ber) == 4 and Rules.skill_damage(wmap2, g_ber, g_tgt, "grapple_throw") == 135, "繩索加強擒抱距離4、傷害+50%")
	Rules.apply_skill(wmap2, g_ber, g_tgt, [g_ber, g_tgt], "grapple_throw", null, -1, Vector2i(6, 3))
	check(g_tgt["pos"] == Vector2i(6, 3) and g_tgt["hp"] == 165, "繩索擒抱可投4格")
	g_ber["items"] = ["rope", "grapple_hook"]; g_ber["mp"] = 400
	g_tgt["pos"] = Vector2i(3, 3); g_tgt["hp"] = 300
	check(Rules.grapple_range(g_ber) == 5 and Rules.skill_damage(wmap2, g_ber, g_tgt, "grapple_throw") == 180, "鉤索加強擒抱距離5、傷害+100%（取較強）")
	# 敵AI：旋風斬打兩名不誤殺隊友、擒抱波及兩名、血怒殘血先開
	var ai_ber2 := {"name": "敵狂戰", "team": "enemy", "pos": Vector2i(3, 3), "hp": 280, "max_hp": 280, "mp": 400, "max_mp": 400, "atk": 130, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "skills": ["whirlwind"], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0, "blood_rage_turns": 0}
	var ai_h3 := b_e1.duplicate(); ai_h3["team"] = "ally"; ai_h3["pos"] = Vector2i(4, 3); ai_h3["hp"] = 200
	var ai_h4 := ai_h3.duplicate(); ai_h4["pos"] = Vector2i(3, 2)
	var ai_mate := b_e1.duplicate(); ai_mate["pos"] = Vector2i(2, 3); ai_mate["hp"] = 200
	check(Rules.enemy_skill_decide(wmap2, ai_ber2, [ai_ber2, ai_h3, ai_h4, ai_mate]).get("skill", "") == "whirlwind", "敵AI旋風斬打相鄰兩名敵人")
	ai_mate["hp"] = 50
	check(Rules.enemy_skill_decide(wmap2, ai_ber2, [ai_ber2, ai_h3, ai_h4, ai_mate]).is_empty(), "敵AI旋風斬會打死隊友時不用")
	ai_ber2["skills"] = ["grapple_throw"]; ai_ber2["pos"] = Vector2i(2, 3)
	ai_h3["pos"] = Vector2i(3, 3); ai_h4["pos"] = Vector2i(5, 2)
	check(Rules.enemy_skill_decide(wmap2, ai_ber2, [ai_ber2, ai_h3, ai_h4]).get("skill", "") == "grapple_throw", "敵AI擒抱投擲波及兩名敵人")
	ai_ber2["skills"] = ["blood_rage"]; ai_ber2["hp"] = 140; ai_ber2["pos"] = Vector2i(2, 3)
	ai_h3["pos"] = Vector2i(5, 3)
	check(Rules.enemy_skill_decide(wmap2, ai_ber2, [ai_ber2, ai_h3]).get("skill", "") == "blood_rage", "敵AI殘血且打不到人時先開血怒")
	ai_h3["pos"] = Vector2i(3, 3)
	check(Rules.enemy_skill_decide(wmap2, ai_ber2, [ai_ber2, ai_h3]).is_empty(), "敵AI打得到人時不浪費行動開血怒")
	check(Data.skill_by_id("狂戰_4")["implemented"] == "whirlwind" and Data.skill_by_id("狂戰_5")["implemented"] == "blood_rage" and Data.skill_by_id("狂戰_6")["implemented"] == "grapple_throw", "旋風斬／血怒／擒抱投擲已接整裝實作對照")

	# ---- 修羅場（狂戰7）／破甲斬（劍士3）／燕返（劍士4）----
	var a_ber := {"name": "狂戰", "team": "ally", "pos": Vector2i(4, 3), "hp": 280, "max_hp": 280, "mp": 500, "max_mp": 500, "atk": 130, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0, "blood_rage_turns": 0}
	var a_e1 := {"name": "敵1", "team": "enemy", "pos": Vector2i(5, 3), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0, "blood_rage_turns": 0}
	var a_e2 := a_e1.duplicate(); a_e2["pos"] = Vector2i(4, 1)
	var a_ally := a_e1.duplicate(); a_ally["team"] = "ally"; a_ally["pos"] = Vector2i(2, 3); a_ally["def"] = 50
	var a_diag := a_e1.duplicate(); a_diag["pos"] = Vector2i(5, 4)
	var a_far := a_e1.duplicate(); a_far["pos"] = Vector2i(7, 3)
	var asura_units := [a_ber, a_e1, a_e2, a_ally, a_diag, a_far]
	var asura_tiles := Rules.skill_tiles(wmap2, a_ber, "asura_field", asura_units)
	check(asura_tiles.size() == 8 and Vector2i(6, 3) in asura_tiles and Vector2i(4, 1) in asura_tiles and Vector2i(5, 4) not in asura_tiles and Vector2i(4, 3) not in asura_tiles, "修羅場十字2四方向各1-2格、不含斜角與自身")
	check(Rules.skill_targets(wmap2, a_ber, asura_units, "asura_field").size() == 3, "修羅場目標含十字內敵我、不含斜角與3格外")
	Rules.apply_skill(wmap2, a_ber, a_ber, asura_units, "asura_field")
	check(a_e1["hp"] == 50 and a_e2["hp"] == 50 and a_ally["hp"] == 60 and a_diag["hp"] == 200 and a_far["hp"] == 200, "修羅場十字內不分敵我高傷害（普通+6）")
	check(a_ber["hp"] == 1 and a_ber["mp"] == 220, "修羅場自己HP降至1、扣MP280")
	var asura_bad := Rules.apply_skill(wmap2, a_ber, a_ber, [a_ber], "asura_field")
	check(asura_bad["effects"].is_empty() and a_ber["mp"] == 220, "修羅場十字內無單位不合法、不扣MP")
	# 已是1HP不變；不敗旗幟不減輕「降至1」（狀態結果非傷害）
	a_ber["mp"] = 500; a_e1["hp"] = 200
	Rules.apply_skill(wmap2, a_ber, a_ber, [a_ber, a_e1], "asura_field")
	check(a_ber["hp"] == 1 and a_e1["hp"] == 50, "修羅場已是1HP維持1")
	a_ber["hp"] = 200; a_ber["mp"] = 500; a_ber["items"] = ["undefeated_banner"]; a_e1["hp"] = 200
	Rules.apply_skill(wmap2, a_ber, a_ber, [a_ber, a_e1], "asura_field")
	check(a_ber["hp"] == 1, "修羅場降至1不套不敗旗幟減輕")
	a_ber["items"] = []
	# 掩護攔截：十字內隊友被十字外掩護者替承受
	var a_mate := a_e1.duplicate(); a_mate["team"] = "ally"; a_mate["pos"] = Vector2i(5, 3); a_mate["hp"] = 200
	var a_coverer := a_e1.duplicate(); a_coverer["team"] = "ally"; a_coverer["pos"] = Vector2i(5, 2); a_coverer["hp"] = 200
	a_mate["covered_by"] = a_coverer
	a_ber["hp"] = 280; a_ber["mp"] = 500
	Rules.apply_skill(wmap2, a_ber, a_ber, [a_ber, a_mate, a_coverer], "asura_field")
	check(a_coverer["hp"] == 50 and a_mate["hp"] == 200 and a_mate["covered_by"] == null and a_ber["hp"] == 1, "修羅場掩護攔截傷害、掩護消耗")
	# 結算順序傷害→降至1→反擊：反擊可打死只剩1HP的施放者
	a_ber["hp"] = 280; a_ber["mp"] = 500; a_e1["hp"] = 200; a_e1["pos"] = Vector2i(5, 3); a_e1["passives"] = ["passive_counter"]
	Rules.apply_skill(wmap2, a_ber, a_ber, [a_ber, a_e1], "asura_field")
	check(a_e1["hp"] == 50 and a_ber["hp"] == 0, "修羅場降至1後被反擊打死（不特例保護）")
	a_e1["passives"] = []
	# 破甲斬：中傷害+3、防禦-4持續2回合、刷新不疊加、到期恢復
	var s_swd := {"name": "劍士", "team": "ally", "pos": Vector2i(3, 3), "hp": 260, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0, "blood_rage_turns": 0}
	var s_tank := a_e1.duplicate(); s_tank["pos"] = Vector2i(4, 3); s_tank["hp"] = 340; s_tank["max_hp"] = 340; s_tank["def"] = 90
	Rules.apply_skill(wmap2, s_swd, s_tank, [s_swd, s_tank], "armor_break")
	check(s_tank["hp"] == 290 and s_swd["mp"] == 200, "破甲斬中傷害（普通+3）、扣MP100")
	check(Rules.def_down_amount(s_tank) == 40 and int(s_tank["def_down_turns"]) == 2 and Rules.defense_total(wmap2, s_tank) == 50 and Rules.damage(wmap2, s_swd, s_tank) == 60, "破甲防禦-4計入防禦總值")
	Rules.tick_statuses([s_tank])
	check(int(s_tank["def_down_turns"]) == 1 and Rules.defense_total(wmap2, s_tank) == 50, "破甲持續遞減、剩1回合仍生效")
	Rules.apply_skill(wmap2, s_swd, s_tank, [s_swd, s_tank], "armor_break")
	check(Rules.def_down_amount(s_tank) == 40 and int(s_tank["def_down_turns"]) == 2, "破甲重複施加只刷新持續、不疊加")
	Rules.tick_statuses([s_tank]); Rules.tick_statuses([s_tank])
	check(int(s_tank["def_down_turns"]) == 0 and Rules.def_down_amount(s_tank) == 0 and Rules.defense_total(wmap2, s_tank) == 90, "破甲2回合後結束、防禦恢復")
	var s_low := a_e1.duplicate(); s_low["def"] = 20
	Rules.apply_def_down(s_low)
	check(Rules.defense_total(wmap2, s_low) == 0, "破甲後防禦總值不低於0")
	var armor_bad := Rules.apply_skill(wmap2, s_swd, a_ally, [s_swd, a_ally], "armor_break")
	check(armor_bad["effects"].is_empty() and s_swd["mp"] == 100, "破甲斬選隊友不合法、不扣MP")
	# 掩護攔截：傷害由掩護者承受，破甲仍在原目標
	var s_coverer := a_e1.duplicate(); s_coverer["pos"] = Vector2i(4, 2); s_coverer["hp"] = 200
	s_tank["hp"] = 340; s_tank["covered_by"] = s_coverer
	Rules.apply_skill(wmap2, s_swd, s_tank, [s_swd, s_tank, s_coverer], "armor_break")
	check(s_coverer["hp"] == 150 and s_tank["hp"] == 340 and Rules.is_def_down(s_tank), "破甲斬掩護攔截傷害、破甲仍作用於原目標")
	# 燕返：中傷害+3、交換位置；打死不交換、不動如山免疫交換、掩護仍與原目標交換
	var y_swd := s_swd.duplicate(); y_swd["mp"] = 300
	var y_foe := a_e1.duplicate(); y_foe["pos"] = Vector2i(4, 3); y_foe["hp"] = 200
	Rules.apply_skill(wmap2, y_swd, y_foe, [y_swd, y_foe], "swallow_return")
	check(y_foe["hp"] == 100 and y_swd["pos"] == Vector2i(4, 3) and y_foe["pos"] == Vector2i(3, 3) and y_swd["mp"] == 160, "燕返中傷害（普通+3）並與目標交換位置、扣MP140")
	y_swd["pos"] = Vector2i(3, 3); y_foe["pos"] = Vector2i(4, 3); y_foe["hp"] = 100; y_swd["mp"] = 300
	Rules.apply_skill(wmap2, y_swd, y_foe, [y_swd, y_foe], "swallow_return")
	check(y_foe["hp"] == 0 and y_swd["pos"] == Vector2i(3, 3), "燕返打死目標不交換（避免免費位移）")
	y_foe["hp"] = 200; y_foe["immovable_turns"] = 2; y_swd["mp"] = 300
	Rules.apply_skill(wmap2, y_swd, y_foe, [y_swd, y_foe], "swallow_return")
	check(y_foe["hp"] == 159 and y_swd["pos"] == Vector2i(3, 3) and y_foe["pos"] == Vector2i(4, 3), "燕返不動如山免疫交換、只吃傷害（防禦+6後傷害5，含保底）")
	y_foe["immovable_turns"] = 0
	var swallow_bad := Rules.apply_skill(wmap2, y_swd, a_ally, [y_swd, a_ally], "swallow_return")
	check(swallow_bad["effects"].is_empty() and y_swd["mp"] == 160, "燕返選隊友不合法、不扣MP")
	var y_coverer := a_e1.duplicate(); y_coverer["pos"] = Vector2i(4, 2); y_coverer["hp"] = 200
	y_foe["hp"] = 200; y_foe["covered_by"] = y_coverer; y_swd["mp"] = 300
	Rules.apply_skill(wmap2, y_swd, y_foe, [y_swd, y_foe, y_coverer], "swallow_return")
	check(y_coverer["hp"] == 100 and y_foe["hp"] == 200 and y_swd["pos"] == Vector2i(4, 3) and y_foe["pos"] == Vector2i(3, 3) and y_coverer["pos"] == Vector2i(4, 2), "燕返掩護攔截傷害、仍與原目標交換")
	# 交換後反擊：仍相鄰，反擊照常結算
	y_swd["pos"] = Vector2i(3, 3); y_swd["hp"] = 260; y_swd["mp"] = 300
	y_foe["pos"] = Vector2i(4, 3); y_foe["hp"] = 200; y_foe["covered_by"] = null; y_foe["passives"] = ["passive_counter"]
	Rules.apply_skill(wmap2, y_swd, y_foe, [y_swd, y_foe], "swallow_return")
	check(y_swd["pos"] == Vector2i(4, 3) and y_swd["hp"] == 245, "燕返交換後目標反擊照常結算")
	y_foe["passives"] = []
	# 敵AI：修羅場淨收益／破甲高防與斬殺／燕返斬殺與拉後排
	var ai_ber3 := {"name": "敵狂戰", "team": "enemy", "pos": Vector2i(4, 3), "hp": 140, "max_hp": 280, "mp": 500, "max_mp": 500, "atk": 130, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "skills": ["asura_field"], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0, "blood_rage_turns": 0}
	var ai_h5 := a_e1.duplicate(); ai_h5["team"] = "ally"; ai_h5["pos"] = Vector2i(5, 3); ai_h5["hp"] = 200
	var ai_h6 := ai_h5.duplicate(); ai_h6["pos"] = Vector2i(4, 2)
	check(Rules.enemy_skill_decide(wmap2, ai_ber3, [ai_ber3, ai_h5, ai_h6]).get("skill", "") == "asura_field", "敵AI修羅場十字內兩名敵人且淨收益明顯時使用")
	ai_ber3["hp"] = 280
	check(Rules.enemy_skill_decide(wmap2, ai_ber3, [ai_ber3, ai_h5, ai_h6]).is_empty(), "敵AI滿血修羅場代價過高不用")
	ai_ber3["hp"] = 140
	var ai_mate2 := a_e1.duplicate(); ai_mate2["pos"] = Vector2i(2, 3); ai_mate2["hp"] = 100
	check(Rules.enemy_skill_decide(wmap2, ai_ber3, [ai_ber3, ai_h5, ai_h6, ai_mate2]).is_empty(), "敵AI修羅場會打死隊友時不用")
	ai_h5["passives"] = ["passive_counter"]
	check(Rules.enemy_skill_decide(wmap2, ai_ber3, [ai_ber3, ai_h5, ai_h6]).is_empty(), "敵AI修羅場降至1會被反擊打死時不用")
	ai_h5["passives"] = []; ai_h5["hp"] = 100
	check(Rules.enemy_skill_decide(wmap2, ai_ber3, [ai_ber3, ai_h5]).get("skill", "") == "asura_field", "敵AI修羅場能擊殺且淨收益明顯時使用")
	var ai_swd := {"name": "敵劍士", "team": "enemy", "pos": Vector2i(3, 3), "hp": 260, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "skills": ["armor_break"], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0, "blood_rage_turns": 0}
	var ai_tank2 := ai_h5.duplicate(); ai_tank2["pos"] = Vector2i(4, 3); ai_tank2["hp"] = 340; ai_tank2["max_hp"] = 340; ai_tank2["def"] = 90
	check(Rules.enemy_skill_decide(wmap2, ai_swd, [ai_swd, ai_tank2]).get("skill", "") == "armor_break", "敵AI破甲斬打相鄰高防敵人")
	Rules.apply_def_down(ai_tank2)
	check(Rules.enemy_skill_decide(wmap2, ai_swd, [ai_swd, ai_tank2]).is_empty(), "敵AI目標已破甲不重複施放")
	ai_tank2["def_down_turns"] = 0; ai_tank2["def_down_amount"] = 0; ai_tank2["def"] = 30; ai_tank2["hp"] = 200
	check(Rules.enemy_skill_decide(wmap2, ai_swd, [ai_swd, ai_tank2]).is_empty(), "敵AI破甲斬不打低防敵人（留MP普通攻擊）")
	ai_tank2["hp"] = 100
	check(Rules.enemy_skill_decide(wmap2, ai_swd, [ai_swd, ai_tank2]).get("skill", "") == "armor_break", "敵AI破甲斬能斬殺普通攻擊殺不掉的目標")
	ai_swd["skills"] = ["swallow_return"]; ai_tank2["def"] = 40; ai_tank2["hp"] = 90
	check(Rules.enemy_skill_decide(wmap2, ai_swd, [ai_swd, ai_tank2]).get("skill", "") == "swallow_return", "敵AI燕返能斬殺普通攻擊殺不掉的目標")
	ai_tank2["hp"] = 200
	check(Rules.enemy_skill_decide(wmap2, ai_swd, [ai_swd, ai_tank2]).is_empty(), "敵AI燕返不亂換位打近戰敵人")
	ai_tank2["healer"] = true; ai_tank2["max_range"] = 2; ai_tank2["def"] = 30
	check(Rules.enemy_skill_decide(wmap2, ai_swd, [ai_swd, ai_tank2]).get("skill", "") == "swallow_return", "敵AI燕返拉治療／遠攻目標換位")
	var ai_guard1 := ai_h5.duplicate(); ai_guard1["pos"] = Vector2i(5, 3); ai_guard1["hp"] = 200
	var ai_guard2 := ai_h5.duplicate(); ai_guard2["pos"] = Vector2i(4, 2); ai_guard2["hp"] = 200
	check(Rules.enemy_skill_decide(wmap2, ai_swd, [ai_swd, ai_tank2, ai_guard1, ai_guard2]).is_empty(), "敵AI燕返換位後被圍不用（不送死）")
	check(Data.skill_by_id("狂戰_7")["implemented"] == "asura_field" and Data.skill_by_id("劍士_3")["implemented"] == "armor_break" and Data.skill_by_id("劍士_4")["implemented"] == "swallow_return", "修羅場／破甲斬／燕返已接整裝實作對照")

	# ---- 疾風連斬（劍士5）／劍氣（劍士6）／連珠箭（弓手4）----
	var gc_swd := { "name": "劍士", "team": "ally", "pos": Vector2i(3, 3), "hp": 260, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0, "blood_rage_turns": 0 }
	var gc_e1 := a_e1.duplicate(); gc_e1["pos"] = Vector2i(4, 3); gc_e1["hp"] = 200
	var gc_e2 := a_e1.duplicate(); gc_e2["pos"] = Vector2i(3, 2); gc_e2["hp"] = 200
	# 疾風連斬同目標兩擊：各低傷害（普通7-3=4）
	Rules.apply_skill(wmap2, gc_swd, gc_e1, [gc_swd, gc_e1, gc_e2], "gale_combo", null, -1, gc_e1["pos"])
	check(gc_e1["hp"] == 120 and gc_e2["hp"] == 200 and gc_swd["mp"] == 110, "疾風連斬同目標兩擊各低傷害、扣MP190")
	# 第二擊換相鄰目標
	gc_swd["mp"] = 300; gc_e1["hp"] = 200
	Rules.apply_skill(wmap2, gc_swd, gc_e1, [gc_swd, gc_e1, gc_e2], "gale_combo", null, -1, gc_e2["pos"])
	check(gc_e1["hp"] == 160 and gc_e2["hp"] == 160, "疾風連斬第二擊可換相鄰目標")
	# 第一擊打死同目標，第二擊落空不改打別人
	gc_swd["mp"] = 300; gc_e1["hp"] = 40; gc_e2["hp"] = 200
	Rules.apply_skill(wmap2, gc_swd, gc_e1, [gc_swd, gc_e1, gc_e2], "gale_combo", null, -1, gc_e1["pos"])
	check(gc_e1["hp"] == 0 and gc_e2["hp"] == 200, "疾風連斬第一擊打死同目標、第二擊落空")
	# 掩護逐擊消耗：第一擊掩護者承受，第二擊打回原目標
	gc_swd["mp"] = 300; gc_e1["hp"] = 200
	var gc_coverer := a_e1.duplicate(); gc_coverer["pos"] = Vector2i(4, 2); gc_coverer["hp"] = 200
	gc_e1["covered_by"] = gc_coverer
	Rules.apply_skill(wmap2, gc_swd, gc_e1, [gc_swd, gc_e1, gc_coverer], "gale_combo", null, -1, gc_e1["pos"])
	check(gc_coverer["hp"] == 160 and gc_e1["hp"] == 160 and gc_e1["covered_by"] == null, "疾風連斬掩護只攔第一擊、第二擊打回原目標")
	# 不合法第二目標（隊友／射程外／未選）不扣MP
	var gc_far := a_e1.duplicate(); gc_far["pos"] = Vector2i(5, 3); gc_far["hp"] = 200
	var gale_bad := Rules.apply_skill(wmap2, gc_swd, gc_e1, [gc_swd, gc_e1, a_ally], "gale_combo", null, -1, a_ally["pos"])
	check(gale_bad["effects"].is_empty() and gc_swd["mp"] == 110, "疾風連斬第二擊選隊友不合法、不扣MP")
	gale_bad = Rules.apply_skill(wmap2, gc_swd, gc_e1, [gc_swd, gc_e1, gc_far], "gale_combo", null, -1, gc_far["pos"])
	check(gale_bad["effects"].is_empty() and gc_swd["mp"] == 110, "疾風連斬第二擊射程外不合法、不扣MP")
	gale_bad = Rules.apply_skill(wmap2, gc_swd, gc_e1, [gc_swd, gc_e1], "gale_combo")
	check(gale_bad["effects"].is_empty() and gc_swd["mp"] == 110, "疾風連斬未選第二目標不合法、不扣MP")
	# 暴擊一次判定兩擊同判；反擊只結算一次
	gc_swd["mp"] = 300; gc_swd["hp"] = 260; gc_e1["hp"] = 200; gc_e1["passives"] = ["passive_counter"]
	Rules.apply_skill(wmap2, gc_swd, gc_e1, [gc_swd, gc_e1], "gale_combo", null, 1, gc_e1["pos"])
	check(gc_e1["hp"] == 80 and gc_swd["hp"] == 245, "疾風連斬暴擊兩擊同判（4→6）、反擊只結算一次")
	gc_e1["passives"] = []
	# 劍氣：直線4穿透不分敵我、距離遞減（d1普通7、每遠1格-2）
	var wv_swd := gc_swd.duplicate(); wv_swd["pos"] = Vector2i(1, 3); wv_swd["mp"] = 300; wv_swd["hp"] = 260
	var wv_e1 := a_e1.duplicate(); wv_e1["pos"] = Vector2i(2, 3); wv_e1["hp"] = 200
	var wv_ally := a_e1.duplicate(); wv_ally["team"] = "ally"; wv_ally["pos"] = Vector2i(3, 3); wv_ally["hp"] = 200; wv_ally["def"] = 50
	var wv_e2 := a_e1.duplicate(); wv_e2["pos"] = Vector2i(4, 3); wv_e2["hp"] = 200
	var wv_e3 := a_e1.duplicate(); wv_e3["pos"] = Vector2i(5, 3); wv_e3["hp"] = 200
	var wv_e4 := a_e1.duplicate(); wv_e4["pos"] = Vector2i(6, 3); wv_e4["hp"] = 200
	var wv_north := a_e1.duplicate(); wv_north["pos"] = Vector2i(1, 2); wv_north["hp"] = 200
	var wave_units := [wv_swd, wv_e1, wv_ally, wv_e2, wv_e3, wv_e4, wv_north]
	var wave_tiles := Rules.skill_tiles(wmap2, wv_swd, "sword_wave", wave_units)
	check(Vector2i(5, 3) in wave_tiles and Vector2i(6, 3) not in wave_tiles and Vector2i(2, 2) not in wave_tiles, "劍氣直線4格、不含斜角與5格外")
	check(wv_ally in Rules.skill_targets(wmap2, wv_swd, wave_units, "sword_wave"), "劍氣隊友列入紅框警示（不分敵我）")
	Rules.apply_skill(wmap2, wv_swd, wv_swd, wave_units, "sword_wave", null, -1, Vector2i(4, 3))
	check(wv_e1["hp"] == 130 and wv_ally["hp"] == 160 and wv_e2["hp"] == 170 and wv_e3["hp"] == 190 and wv_e4["hp"] == 200 and wv_north["hp"] == 200 and wv_swd["mp"] == 40, "劍氣穿透不分敵我、距離越遠傷害越低、扣MP260")
	# 城牆阻擋劍氣：牆後單位不打、牆格不在範圍
	var wave_walls := {Vector2i(3, 3): {"team": "enemy", "turns": 2}}
	wv_e1["hp"] = 200; wv_e2["hp"] = 200; wv_swd["mp"] = 300
	check(Vector2i(3, 3) not in Rules.skill_tiles(wmap2, wv_swd, "sword_wave", wave_units, wave_walls) and Vector2i(4, 3) not in Rules.skill_tiles(wmap2, wv_swd, "sword_wave", wave_units, wave_walls), "劍氣範圍被城牆截斷")
	Rules.apply_skill(wmap2, wv_swd, wv_swd, [wv_swd, wv_e1, wv_e2], "sword_wave", null, -1, Vector2i(2, 3), wave_walls)
	check(wv_e1["hp"] == 130 and wv_e2["hp"] == 200, "劍氣被城牆阻擋、牆後不打")
	# 方向不合法（斜向／線上無單位）不扣MP
	var wave_bad := Rules.apply_skill(wmap2, wv_swd, wv_swd, wave_units, "sword_wave", null, -1, Vector2i(2, 2))
	check(wave_bad["effects"].is_empty() and wv_swd["mp"] == 40, "劍氣斜向不合法、不扣MP")
	wave_bad = Rules.apply_skill(wmap2, wv_swd, wv_swd, [wv_swd, wv_e1], "sword_wave", null, -1, Vector2i(1, 0))
	check(wave_bad["effects"].is_empty() and wv_swd["mp"] == 40, "劍氣線上無單位不合法、不扣MP")
	# 線上掩護：第一位被掩護、掩護者在線上第二位，兩擊都打在掩護者
	wv_swd["mp"] = 300; wv_e1["hp"] = 200
	var wv_coverer := a_e1.duplicate(); wv_coverer["pos"] = Vector2i(3, 3); wv_coverer["hp"] = 200
	wv_e1["covered_by"] = wv_coverer
	Rules.apply_skill(wmap2, wv_swd, wv_swd, [wv_swd, wv_e1, wv_coverer], "sword_wave", null, -1, Vector2i(3, 3))
	check(wv_e1["hp"] == 200 and wv_coverer["hp"] == 80, "劍氣掩護攔截第一擊、掩護者線上再吃第二擊")
	wv_e1["covered_by"] = null
	# 連珠箭：同目標兩箭／分射、射程2-3、鷹眼透鏡、城牆阻擋
	var d_arc := { "name": "弓手", "team": "ally", "pos": Vector2i(1, 3), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 30, "move": 5, "min_range": 2, "max_range": 3, "passives": [], "items": [], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0, "blood_rage_turns": 0 }
	var d_e1 := a_e1.duplicate(); d_e1["pos"] = Vector2i(3, 3); d_e1["hp"] = 200
	var d_e2 := a_e1.duplicate(); d_e2["pos"] = Vector2i(1, 1); d_e2["hp"] = 200
	Rules.apply_skill(wmap2, d_arc, d_e1, [d_arc, d_e1, d_e2], "double_arrow", null, -1, d_e1["pos"])
	check(d_e1["hp"] == 140 and d_e2["hp"] == 200 and d_arc["mp"] == 130, "連珠箭同目標兩箭各低傷害、扣MP110")
	d_arc["mp"] = 240; d_e1["hp"] = 200
	Rules.apply_skill(wmap2, d_arc, d_e1, [d_arc, d_e1, d_e2], "double_arrow", null, -1, d_e2["pos"])
	check(d_e1["hp"] == 170 and d_e2["hp"] == 170, "連珠箭可分射兩個目標")
	var d_near := a_e1.duplicate(); d_near["pos"] = Vector2i(2, 3); d_near["hp"] = 200
	var d_far := a_e1.duplicate(); d_far["pos"] = Vector2i(5, 3); d_far["hp"] = 200
	var d_targets := Rules.skill_targets(wmap2, d_arc, [d_arc, d_e1, d_near, d_far], "double_arrow")
	check(d_e1 in d_targets and d_near not in d_targets and d_far not in d_targets, "連珠箭射程2-3、貼身與4格外不可選")
	d_arc["items"] = ["eagle_eye_lens"]
	d_targets = Rules.skill_targets(wmap2, d_arc, [d_arc, d_e1, d_near, d_far], "double_arrow")
	check(d_near in d_targets and d_far in d_targets, "鷹眼透鏡連珠箭射程1-4")
	d_arc["items"] = []
	var d_walls := {Vector2i(2, 3): {"team": "enemy", "turns": 2}}
	var d_diag := a_e1.duplicate(); d_diag["pos"] = Vector2i(2, 2); d_diag["hp"] = 200
	d_targets = Rules.skill_targets(wmap2, d_arc, [d_arc, d_e1, d_diag], "double_arrow", d_walls)
	check(d_e1 not in d_targets and d_diag in d_targets, "連珠箭直線被城牆阻擋、斜向不受影響")
	var double_bad := Rules.apply_skill(wmap2, d_arc, d_e1, [d_arc, d_e1, d_far], "double_arrow", null, -1, d_far["pos"])
	check(double_bad["effects"].is_empty() and d_arc["mp"] == 130, "連珠箭第二箭射程外不合法、不扣MP")
	# 敵AI：疾風連斬分打兩名／兩擊斬殺、單目標殺不掉不用；劍氣直線兩名／遠距斬殺／不誤殺隊友；連珠箭分射
	var ai_gale := ai_swd.duplicate(); ai_gale["skills"] = ["gale_combo"]; ai_gale["mp"] = 300
	var ai_h7 := ai_h5.duplicate(); ai_h7["pos"] = Vector2i(4, 3); ai_h7["hp"] = 200; ai_h7["def"] = 40
	var ai_h8 := ai_h5.duplicate(); ai_h8["pos"] = Vector2i(3, 2); ai_h8["hp"] = 200; ai_h8["def"] = 40
	check(Rules.enemy_skill_decide(wmap2, ai_gale, [ai_gale, ai_h7, ai_h8]).get("skill", "") == "gale_combo", "敵AI疾風連斬分打兩名相鄰敵人")
	check(Rules.enemy_skill_decide(wmap2, ai_gale, [ai_gale, ai_h7]).is_empty(), "敵AI疾風連斬單目標兩擊殺不掉不用（留MP）")
	ai_h7["hp"] = 80
	check(Rules.enemy_skill_decide(wmap2, ai_gale, [ai_gale, ai_h7]).get("skill", "") == "gale_combo", "敵AI疾風連斬兩擊能斬殺普通攻擊殺不掉的目標")
	var ai_wave := ai_swd.duplicate(); ai_wave["pos"] = Vector2i(1, 3); ai_wave["skills"] = ["sword_wave"]; ai_wave["mp"] = 300
	var ai_h9 := ai_h5.duplicate(); ai_h9["pos"] = Vector2i(3, 3); ai_h9["hp"] = 200; ai_h9["def"] = 40
	var ai_h10 := ai_h5.duplicate(); ai_h10["pos"] = Vector2i(4, 3); ai_h10["hp"] = 200; ai_h10["def"] = 40
	var wave_decide := Rules.enemy_skill_decide(wmap2, ai_wave, [ai_wave, ai_h9, ai_h10])
	check(wave_decide.get("skill", "") == "sword_wave" and wave_decide.get("target_pos", Vector2i.ZERO) == Vector2i(2, 3), "敵AI劍氣朝直線兩名敵人施放")
	var ai_mate3 := a_e1.duplicate(); ai_mate3["pos"] = Vector2i(2, 3); ai_mate3["hp"] = 30
	check(Rules.enemy_skill_decide(wmap2, ai_wave, [ai_wave, ai_h9, ai_h10, ai_mate3]).is_empty(), "敵AI劍氣會打死線上隊友時不用")
	ai_h9["pos"] = Vector2i(4, 3); ai_h9["hp"] = 30
	check(Rules.enemy_skill_decide(wmap2, ai_wave, [ai_wave, ai_h9]).get("skill", "") == "sword_wave", "敵AI劍氣遠距斬殺")
	var ai_arc := { "name": "敵弓手", "team": "enemy", "pos": Vector2i(1, 3), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 30, "move": 5, "min_range": 2, "max_range": 3, "passives": [], "items": [], "skills": ["double_arrow"], "slow": 0, "taunted_by": null, "covered_by": null, "immovable_turns": 0, "blood_rage_turns": 0 }
	ai_h9["pos"] = Vector2i(3, 3); ai_h9["hp"] = 200
	var ai_h11 := ai_h5.duplicate(); ai_h11["pos"] = Vector2i(1, 1); ai_h11["hp"] = 200; ai_h11["def"] = 40
	check(Rules.enemy_skill_decide(wmap2, ai_arc, [ai_arc, ai_h9, ai_h11]).get("skill", "") == "double_arrow", "敵AI連珠箭分射兩名敵人")
	check(Rules.enemy_skill_decide(wmap2, ai_arc, [ai_arc, ai_h9]).is_empty(), "敵AI連珠箭單目標兩箭殺不掉不用（留MP）")
	check(Data.skill_by_id("劍士_5")["implemented"] == "gale_combo" and Data.skill_by_id("劍士_6")["implemented"] == "sword_wave" and Data.skill_by_id("弓手_4")["implemented"] == "double_arrow", "疾風連斬／劍氣／連珠箭已接整裝實作對照")

	# ---- 爆裂箭（弓手5）／貫穿箭（弓手6）----
	var bl_arc := d_arc.duplicate(); bl_arc["mp"] = 240; bl_arc["hp"] = 200
	var bl_tiles := Rules.skill_tiles(wmap2, bl_arc, "blast_arrow")
	check(Vector2i(3, 3) in bl_tiles and Vector2i(4, 3) in bl_tiles and Vector2i(1, 1) in bl_tiles and Vector2i(2, 3) not in bl_tiles and Vector2i(5, 3) not in bl_tiles and Vector2i(1, 3) not in bl_tiles, "爆裂箭命中格射程2-3、貼身與4格外不可選")
	var bl_e1 := a_e1.duplicate(); bl_e1["pos"] = Vector2i(3, 3); bl_e1["hp"] = 200
	var bl_e2 := a_e1.duplicate(); bl_e2["pos"] = Vector2i(4, 3); bl_e2["hp"] = 200
	var bl_diag := a_e1.duplicate(); bl_diag["pos"] = Vector2i(4, 4); bl_diag["hp"] = 200
	var bl_ally := a_e1.duplicate(); bl_ally["team"] = "ally"; bl_ally["pos"] = Vector2i(2, 3); bl_ally["hp"] = 200
	Rules.apply_skill(wmap2, bl_arc, bl_arc, [bl_arc, bl_e1, bl_e2, bl_diag, bl_ally], "blast_arrow", null, -1, Vector2i(3, 3))
	check(bl_e1["hp"] == 170 and bl_e2["hp"] == 170 and bl_diag["hp"] == 200 and bl_ally["hp"] == 200 and bl_arc["mp"] == 90, "爆裂箭十字敵人低傷害、斜角與十字內隊友不受爆傷、扣MP150")
	var blast_bad := Rules.apply_skill(wmap2, bl_arc, bl_arc, [bl_arc, bl_e1], "blast_arrow", null, -1, Vector2i(2, 3))
	check(blast_bad["effects"].is_empty() and bl_arc["mp"] == 90, "爆裂箭命中格貼身不合法、不扣MP")
	blast_bad = Rules.apply_skill(wmap2, bl_arc, bl_arc, [bl_arc, bl_e1], "blast_arrow", null, -1, Vector2i(5, 3))
	check(blast_bad["effects"].is_empty() and bl_arc["mp"] == 90, "爆裂箭命中格4格外不合法、不扣MP")
	var bl_walls := {Vector2i(2, 3): {"team": "enemy", "turns": 2}}
	bl_tiles = Rules.skill_tiles(wmap2, bl_arc, "blast_arrow", [], bl_walls)
	check(Vector2i(3, 3) not in bl_tiles and Vector2i(2, 3) not in bl_tiles and Vector2i(3, 2) in bl_tiles, "爆裂箭直線命中格被城牆阻擋、斜向命中格不受影響")
	# 掩護攔截十字內一擊
	bl_arc["mp"] = 240; bl_e1["hp"] = 200
	var bl_coverer := a_e1.duplicate(); bl_coverer["pos"] = Vector2i(3, 1); bl_coverer["hp"] = 200
	bl_e1["covered_by"] = bl_coverer
	Rules.apply_skill(wmap2, bl_arc, bl_arc, [bl_arc, bl_e1, bl_coverer], "blast_arrow", null, -1, Vector2i(3, 3))
	check(bl_e1["hp"] == 200 and bl_coverer["hp"] == 170 and bl_e1["covered_by"] == null, "爆裂箭十字內掩護攔截、掩護者承受")
	bl_e1["covered_by"] = null
	# 暴擊一次判定十字全體同判
	bl_arc["mp"] = 240; bl_e1["hp"] = 200; bl_e2["hp"] = 200
	Rules.apply_skill(wmap2, bl_arc, bl_arc, [bl_arc, bl_e1, bl_e2], "blast_arrow", null, 1, Vector2i(3, 3))
	check(bl_e1["hp"] == 155 and bl_e2["hp"] == 155, "爆裂箭暴擊十字全體同判（低傷害3→5）")
	# 點燃：十字草地燃3回合、森林命中格燃1回合、森林十字臂不燒
	var bl_map := [".........", "..GGG....", "..GFG....", "..GGG....", ".........", ".........", "........."]
	var bl_arc2 := d_arc.duplicate(); bl_arc2["pos"] = Vector2i(0, 2); bl_arc2["mp"] = 240; bl_arc2["hp"] = 200
	var blast_res := Rules.apply_skill(bl_map, bl_arc2, bl_arc2, [bl_arc2], "blast_arrow", null, -1, Vector2i(3, 2))
	var bl_burn: Dictionary = blast_res["burning"]
	check(bl_burn.size() == 5 and int(bl_burn[Vector2i(3, 2)]["turns"]) == 1 and int(bl_burn[Vector2i(2, 2)]["turns"]) == 3 and int(bl_burn[Vector2i(4, 2)]["turns"]) == 3 and int(bl_burn[Vector2i(3, 1)]["turns"]) == 3 and int(bl_burn[Vector2i(3, 3)]["turns"]) == 3, "爆裂箭點燃十字草地3回合、森林命中格1回合")
	bl_arc2["mp"] = 240
	blast_res = Rules.apply_skill(bl_map, bl_arc2, bl_arc2, [bl_arc2], "blast_arrow", null, -1, Vector2i(3, 2), {}, bl_burn)
	bl_burn = blast_res["burning"]
	check(int(bl_burn[Vector2i(2, 2)]["stacks"]) == 2 and int(bl_burn[Vector2i(3, 2)]["stacks"]) == 1 and int(bl_burn[Vector2i(3, 2)]["turns"]) == 1, "爆裂箭重複點燃草地疊層、森林不疊加")
	bl_arc2["mp"] = 240
	blast_res = Rules.apply_skill(bl_map, bl_arc2, bl_arc2, [bl_arc2], "blast_arrow", null, -1, Vector2i(2, 2))
	bl_burn = blast_res["burning"]
	check(not bl_burn.has(Vector2i(3, 2)) and bl_burn.has(Vector2i(2, 2)) and bl_burn.has(Vector2i(2, 1)) and bl_burn.has(Vector2i(2, 3)), "爆裂箭森林十字臂不燒、草地中心與臂點燃")
	# 貫穿箭：直線5穿透不分敵我、距離遞減（d1普通6、每遠1格-2、最少1）
	var pa_arc := d_arc.duplicate(); pa_arc["mp"] = 240; pa_arc["hp"] = 200
	var pa_e1 := a_e1.duplicate(); pa_e1["pos"] = Vector2i(2, 3); pa_e1["hp"] = 200
	var pa_e2 := a_e1.duplicate(); pa_e2["pos"] = Vector2i(3, 3); pa_e2["hp"] = 200
	var pa_ally := a_e1.duplicate(); pa_ally["team"] = "ally"; pa_ally["pos"] = Vector2i(4, 3); pa_ally["hp"] = 200; pa_ally["def"] = 50
	var pa_e3 := a_e1.duplicate(); pa_e3["pos"] = Vector2i(5, 3); pa_e3["hp"] = 200
	var pa_e4 := a_e1.duplicate(); pa_e4["pos"] = Vector2i(6, 3); pa_e4["hp"] = 200
	var pa_e5 := a_e1.duplicate(); pa_e5["pos"] = Vector2i(7, 3); pa_e5["hp"] = 200
	var pierce_units := [pa_arc, pa_e1, pa_e2, pa_ally, pa_e3, pa_e4, pa_e5]
	var pa_tiles := Rules.skill_tiles(wmap2, pa_arc, "pierce_arrow", pierce_units)
	check(Vector2i(6, 3) in pa_tiles and Vector2i(7, 3) not in pa_tiles and Vector2i(2, 2) not in pa_tiles, "貫穿箭直線5格、不含斜角與6格外")
	check(pa_ally in Rules.skill_targets(wmap2, pa_arc, pierce_units, "pierce_arrow"), "貫穿箭隊友列入紅框警示（不分敵我）")
	Rules.apply_skill(wmap2, pa_arc, pa_arc, pierce_units, "pierce_arrow", null, -1, Vector2i(3, 3))
	check(pa_e1["hp"] == 140 and pa_e2["hp"] == 160 and pa_ally["hp"] == 190 and pa_e3["hp"] == 190 and pa_e4["hp"] == 190 and pa_e5["hp"] == 200 and pa_arc["mp"] == 30, "貫穿箭穿透不分敵我、傷害遞減至最少1、6格外不打、扣MP210")
	var pa_walls := {Vector2i(3, 3): {"team": "enemy", "turns": 2}}
	pa_arc["mp"] = 240; pa_e1["hp"] = 200; pa_e3["hp"] = 200
	pa_tiles = Rules.skill_tiles(wmap2, pa_arc, "pierce_arrow", pierce_units, pa_walls)
	check(Vector2i(2, 3) in pa_tiles and Vector2i(3, 3) not in pa_tiles and Vector2i(4, 3) not in pa_tiles, "貫穿箭範圍被城牆截斷")
	Rules.apply_skill(wmap2, pa_arc, pa_arc, [pa_arc, pa_e1, pa_e3], "pierce_arrow", null, -1, Vector2i(2, 3), pa_walls)
	check(pa_e1["hp"] == 140 and pa_e3["hp"] == 200, "貫穿箭牆後單位不打")
	var pierce_bad := Rules.apply_skill(wmap2, pa_arc, pa_arc, [pa_arc, pa_e1], "pierce_arrow", null, -1, Vector2i(2, 2))
	check(pierce_bad["effects"].is_empty() and pa_arc["mp"] == 30, "貫穿箭斜方向不合法、不扣MP")
	pierce_bad = Rules.apply_skill(wmap2, pa_arc, pa_arc, [pa_arc, pa_e1], "pierce_arrow", null, -1, Vector2i(1, 1))
	check(pierce_bad["effects"].is_empty() and pa_arc["mp"] == 30, "貫穿箭線上無單位不合法、不扣MP")
	# 敵AI：爆裂箭十字兩名／單名殺不掉不用／十字邊緣斬殺；貫穿箭直線兩名／不誤殺隊友／遠距斬殺
	var ai_barc := ai_arc.duplicate(); ai_barc["skills"] = ["blast_arrow"]; ai_barc["mp"] = 240
	ai_h9["pos"] = Vector2i(3, 3); ai_h9["hp"] = 200
	ai_h10["pos"] = Vector2i(4, 3); ai_h10["hp"] = 200
	check(Rules.enemy_skill_decide(wmap2, ai_barc, [ai_barc, ai_h9, ai_h10]).get("skill", "") == "blast_arrow", "敵AI爆裂箭十字波及兩名敵人")
	check(Rules.enemy_skill_decide(wmap2, ai_barc, [ai_barc, ai_h9]).is_empty(), "敵AI爆裂箭單名殺不掉不用（留MP）")
	ai_h9["pos"] = Vector2i(5, 3); ai_h9["hp"] = 30
	check(Rules.enemy_skill_decide(wmap2, ai_barc, [ai_barc, ai_h9]).get("target_pos", Vector2i.ZERO) == Vector2i(4, 3), "敵AI爆裂箭十字邊緣斬殺普通射程外目標")
	var ai_parc := ai_arc.duplicate(); ai_parc["skills"] = ["pierce_arrow"]; ai_parc["mp"] = 240
	ai_h9["pos"] = Vector2i(3, 3); ai_h9["hp"] = 200
	ai_h10["pos"] = Vector2i(4, 3); ai_h10["hp"] = 200
	check(Rules.enemy_skill_decide(wmap2, ai_parc, [ai_parc, ai_h9, ai_h10]).get("skill", "") == "pierce_arrow", "敵AI貫穿箭朝直線兩名敵人施放")
	var ai_mate4 := a_e1.duplicate(); ai_mate4["pos"] = Vector2i(2, 3); ai_mate4["hp"] = 20
	check(Rules.enemy_skill_decide(wmap2, ai_parc, [ai_parc, ai_h9, ai_h10, ai_mate4]).is_empty(), "敵AI貫穿箭會打死線上隊友時不用")
	ai_h9["pos"] = Vector2i(5, 3); ai_h9["hp"] = 10
	check(Rules.enemy_skill_decide(wmap2, ai_parc, [ai_parc, ai_h9]).get("skill", "") == "pierce_arrow", "敵AI貫穿箭遠距斬殺")
	check(Data.skill_by_id("弓手_5")["implemented"] == "blast_arrow" and Data.skill_by_id("弓手_6")["implemented"] == "pierce_arrow", "爆裂箭／貫穿箭已接整裝實作對照")

	# ---- 天雨箭（弓手7）：3×3不分敵我中傷害＋泥濘地形（移動成本+1、2回合）----
	var r_arc := d_arc.duplicate(); r_arc["mp"] = 400; r_arc["max_mp"] = 400; r_arc["hp"] = 200
	var r_tiles := Rules.skill_tiles(wmap2, r_arc, "rain_arrow")
	check(Vector2i(5, 3) in r_tiles and Vector2i(6, 3) not in r_tiles and Vector2i(1, 3) in r_tiles and Vector2i(2, 3) in r_tiles, "天雨箭中心射程4（曼哈頓0-4）、5格外不可選")
	check(Rules.rain_area_tiles(wmap2, Vector2i(0, 0)).size() == 4 and Rules.rain_area_tiles(wmap2, Vector2i(3, 3)).size() == 9, "天雨箭3×3區域、地圖邊緣裁切")
	var r_e1 := a_e1.duplicate(); r_e1["pos"] = Vector2i(3, 3); r_e1["hp"] = 200
	var r_e2 := a_e1.duplicate(); r_e2["pos"] = Vector2i(4, 4); r_e2["hp"] = 200
	var r_mate := a_e1.duplicate(); r_mate["team"] = "ally"; r_mate["pos"] = Vector2i(2, 2); r_mate["hp"] = 200
	var r_far := a_e1.duplicate(); r_far["pos"] = Vector2i(5, 3); r_far["hp"] = 200
	check(Rules.skill_damage(wmap2, r_arc, r_e1, "rain_arrow") == Rules.damage(wmap2, r_arc, r_e1), "天雨箭中傷害＝普通傷害（同旋風斬）")
	var rain_res := Rules.apply_skill(wmap2, r_arc, r_arc, [r_arc, r_e1, r_e2, r_mate, r_far], "rain_arrow", null, -1, Vector2i(3, 3))
	var r_mud: Dictionary = rain_res["muddy"]
	check(r_e1["hp"] == 140 and r_e2["hp"] == 140 and r_mate["hp"] == 140 and r_far["hp"] == 200 and r_arc["hp"] == 200 and r_arc["mp"] == 140, "天雨箭3×3不分敵我中傷害、區域外不打、扣MP260")
	check(r_mud.size() == 9 and int(r_mud[Vector2i(3, 3)]["turns"]) == 2 and int(r_mud[Vector2i(2, 2)]["turns"]) == 2, "天雨箭區域9格變泥濘2回合")
	# 施放者自己站在區域內也受傷（中心貼身）
	r_arc["mp"] = 400; r_e1["hp"] = 200
	Rules.apply_skill(wmap2, r_arc, r_arc, [r_arc, r_e1], "rain_arrow", null, -1, Vector2i(2, 3))
	check(r_arc["hp"] == 130 and r_e1["hp"] == 140, "天雨箭施放者在區域內也受傷（以自己防禦計）")
	var rain_bad := Rules.apply_skill(wmap2, r_arc, r_arc, [r_arc, r_e1], "rain_arrow", null, -1, Vector2i(6, 3))
	check(rain_bad["effects"].is_empty() and r_arc["mp"] == 140, "天雨箭中心5格外不合法、不扣MP")
	# 泥濘只上可通行非牆格；與燃燒並存；重複施放只刷新不疊加；tick到期清除
	var r_map := [".......", ".......", "..GFR..", "..W.G..", "..F....", ".......", "......."]
	var r_arc2 := d_arc.duplicate(); r_arc2["pos"] = Vector2i(0, 3); r_arc2["mp"] = 800; r_arc2["max_mp"] = 800; r_arc2["hp"] = 200
	var r_walls := {Vector2i(3, 3): {"team": "enemy", "turns": 2}}
	var r_burn := {Vector2i(2, 2): {"turns": 3, "stacks": 1}}
	rain_res = Rules.apply_skill(r_map, r_arc2, r_arc2, [r_arc2], "rain_arrow", null, -1, Vector2i(3, 3), r_walls, r_burn)
	r_mud = rain_res["muddy"]
	check(r_mud.size() == 4 and r_mud.has(Vector2i(2, 2)) and r_mud.has(Vector2i(4, 3)) and not r_mud.has(Vector2i(3, 2)) and not r_mud.has(Vector2i(2, 4)) and not r_mud.has(Vector2i(4, 2)) and not r_mud.has(Vector2i(2, 3)) and not r_mud.has(Vector2i(3, 3)), "泥濘只上平地／草地，不上森林／岩石／水域／城牆格")
	check(rain_res["burning"].has(Vector2i(2, 2)) and r_mud.has(Vector2i(2, 2)), "泥濘與燃燒並存、互不消除")
	Rules.tick_muddy(r_mud)
	check(int(r_mud[Vector2i(2, 2)]["turns"]) == 1, "泥濘tick持續遞減")
	rain_res = Rules.apply_skill(r_map, r_arc2, r_arc2, [r_arc2], "rain_arrow", null, -1, Vector2i(3, 3), r_walls, {}, r_mud)
	r_mud = rain_res["muddy"]
	check(r_mud.size() == 4 and int(r_mud[Vector2i(2, 2)]["turns"]) == 2, "泥濘重複施放只刷新持續、不疊加")
	Rules.tick_muddy(r_mud); Rules.tick_muddy(r_mud)
	check(r_mud.is_empty(), "泥濘2回合後到期清除")
	# 移動成本+1實際影響reachable（敵我皆然）；地形適應抵銷、林間行者不抵泥濘
	var r_mover := d_arc.duplicate(); r_mover["pos"] = Vector2i(1, 3); r_mover["move"] = 3; r_mover["hp"] = 200
	var r_mud2 := {Vector2i(2, 3): {"turns": 2}, Vector2i(3, 3): {"turns": 2}}
	var r_reach := Rules.move_range(wmap2, r_mover, [r_mover], {}, r_mud2)
	check(int(r_reach[Vector2i(2, 3)]) == 2 and not r_reach.has(Vector2i(4, 3)) and Rules.move_range(wmap2, r_mover, [r_mover]).has(Vector2i(4, 3)), "泥濘移動成本+1、原本到得了的格變到不了")
	r_mover["team"] = "enemy"
	check(int(Rules.move_range(wmap2, r_mover, [r_mover], {}, r_mud2)[Vector2i(2, 3)]) == 2, "泥濘對敵方移動同樣+1")
	r_mover["team"] = "ally"; r_mover["passives"] = ["passive_terrain_free"]
	r_reach = Rules.move_range(wmap2, r_mover, [r_mover], {}, r_mud2)
	check(int(r_reach[Vector2i(2, 3)]) == 1 and r_reach.has(Vector2i(4, 3)), "地形適應抵銷泥濘+1")
	var r_fmap := [".......", ".......", ".......", "..F....", ".......", ".......", "......."]
	r_mover["passives"] = ["passive_forest_walk"]
	check(int(Rules.move_range(r_fmap, r_mover, [r_mover], {}, {Vector2i(2, 3): {"turns": 2}})[Vector2i(2, 3)]) == 2, "林間行者抵森林成本、不抵泥濘（1+1）")
	r_mover["passives"] = ["passive_terrain_free"]
	check(int(Rules.move_range(r_fmap, r_mover, [r_mover], {}, {Vector2i(2, 3): {"turns": 2}})[Vector2i(2, 3)]) == 1, "地形適應森林＋泥濘成本視為1")
	r_mover["passives"] = []
	check(int(Rules.move_range(r_fmap, r_mover, [r_mover], {}, {Vector2i(2, 3): {"turns": 2}})[Vector2i(2, 3)]) == 3, "森林＋泥濘成本2+1")
	# 掩護攔截／暴擊全體同判／反擊
	r_arc["mp"] = 400; r_arc["hp"] = 200; r_e1["hp"] = 200; r_e2["hp"] = 200
	var r_coverer := a_e1.duplicate(); r_coverer["pos"] = Vector2i(3, 1); r_coverer["hp"] = 200
	r_e1["covered_by"] = r_coverer
	Rules.apply_skill(wmap2, r_arc, r_arc, [r_arc, r_e1, r_coverer], "rain_arrow", null, -1, Vector2i(3, 3))
	check(r_e1["hp"] == 200 and r_coverer["hp"] == 140 and r_e1["covered_by"] == null, "天雨箭區域內掩護攔截、掩護者承受")
	r_e1["covered_by"] = null; r_arc["mp"] = 400
	Rules.apply_skill(wmap2, r_arc, r_arc, [r_arc, r_e1, r_e2], "rain_arrow", null, 1, Vector2i(3, 3))
	check(r_e1["hp"] == 110 and r_e2["hp"] == 110, "天雨箭暴擊區域全體同判（中傷害6→9）")
	r_arc["mp"] = 400; r_arc["hp"] = 200
	var r_counter := a_e1.duplicate(); r_counter["pos"] = Vector2i(2, 3); r_counter["hp"] = 200; r_counter["passives"] = ["passive_counter"]
	Rules.apply_skill(wmap2, r_arc, r_arc, [r_arc, r_counter], "rain_arrow", null, -1, Vector2i(3, 3))
	check(r_counter["hp"] == 140 and r_arc["hp"] == 179, "天雨箭受擊者依反擊來源反擊（30%）")
	# 敵AI：3×3波及兩名／遠距斬殺／會打死隊友不用／MP不足（弓手基礎24<32）不用
	var ai_rarc := ai_arc.duplicate(); ai_rarc["skills"] = ["rain_arrow"]; ai_rarc["mp"] = 400; ai_rarc["max_mp"] = 400
	ai_h9["pos"] = Vector2i(3, 3); ai_h9["hp"] = 200
	ai_h10["pos"] = Vector2i(4, 4); ai_h10["hp"] = 200
	check(Rules.enemy_skill_decide(wmap2, ai_rarc, [ai_rarc, ai_h9, ai_h10]).get("skill", "") == "rain_arrow", "敵AI天雨箭3×3波及兩名敵人")
	check(Rules.enemy_skill_decide(wmap2, ai_rarc, [ai_rarc, ai_h9]).is_empty(), "敵AI天雨箭單名殺不掉不用（留MP）")
	ai_h9["pos"] = Vector2i(5, 3); ai_h9["hp"] = 60
	check(Rules.enemy_skill_decide(wmap2, ai_rarc, [ai_rarc, ai_h9]).get("skill", "") == "rain_arrow", "敵AI天雨箭遠距斬殺普通射程外目標")
	ai_h9["pos"] = Vector2i(3, 3); ai_h9["hp"] = 200
	ai_h10["pos"] = Vector2i(3, 5); ai_h10["hp"] = 200
	var ai_mate5 := a_e1.duplicate(); ai_mate5["pos"] = Vector2i(3, 4); ai_mate5["hp"] = 30
	check(Rules.enemy_skill_decide(wmap2, ai_rarc, [ai_rarc, ai_h9, ai_h10, ai_mate5]).is_empty(), "敵AI天雨箭會打死區域內隊友時不用")
	ai_rarc["mp"] = 240
	ai_h10["pos"] = Vector2i(4, 4)
	check(Rules.enemy_skill_decide(wmap2, ai_rarc, [ai_rarc, ai_h9, ai_h10]).is_empty(), "敵AI天雨箭MP26高於弓手基礎24、放不出不用")
	check(Data.skill_by_id("弓手_7")["implemented"] == "rain_arrow", "天雨箭已接整裝實作對照")


	# ---- 無想劍（劍士7）：高傷害、擊殺回滿MP＋再行動（每場觸發一次）----
	var mu_swd := {"name": "劍士", "job": "劍士", "team": "ally", "pos": Vector2i(2, 3), "hp": 260, "max_hp": 260, "mp": 450, "max_mp": 450, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "skills": ["musou_blade"], "slow": 0, "taunted_by": null, "covered_by": null}
	var mu_e1 := a_e1.duplicate(); mu_e1["pos"] = Vector2i(3, 3); mu_e1["hp"] = 130
	check(Rules.skill_damage(wmap2, mu_swd, mu_e1, "musou_blade") == Rules.damage(wmap2, mu_swd, mu_e1) + 60, "無想劍高傷害＝普通傷害+6（同修羅場）")
	check(mu_e1 in Rules.skill_targets(wmap2, mu_swd, [mu_swd, mu_e1], "musou_blade"), "無想劍射程1目標")
	var mu_res := Rules.apply_skill(wmap2, mu_swd, mu_e1, [mu_swd, mu_e1], "musou_blade", null, 0)
	check(mu_e1["hp"] == 0 and bool(mu_res.get("react", false)) and mu_swd["mp"] == 450 and bool(mu_swd.get("musou_used", false)), "無想劍擊殺回滿MP並觸發再行動")
	# 觸發後再擊殺：不再回MP／再行動（防連鎖），MP照扣30
	var mu_e2 := a_e1.duplicate(); mu_e2["pos"] = Vector2i(2, 2); mu_e2["hp"] = 130
	mu_res = Rules.apply_skill(wmap2, mu_swd, mu_e2, [mu_swd, mu_e2], "musou_blade", null, 0)
	check(mu_e2["hp"] == 0 and not bool(mu_res.get("react", false)) and mu_swd["mp"] == 150, "無想劍每場觸發一次、第二次擊殺不回MP不再行動")
	# 未擊殺不消耗觸發：之後擊殺仍觸發
	var mu_swd2 := mu_swd.duplicate(); mu_swd2["mp"] = 450; mu_swd2["musou_used"] = false
	var mu_e3 := a_e1.duplicate(); mu_e3["pos"] = Vector2i(3, 3); mu_e3["hp"] = 200
	mu_res = Rules.apply_skill(wmap2, mu_swd2, mu_e3, [mu_swd2, mu_e3], "musou_blade", null, 0)
	check(mu_e3["hp"] == 70 and not bool(mu_res.get("react", false)) and mu_swd2["mp"] == 150 and not bool(mu_swd2.get("musou_used", false)), "無想劍未擊殺不觸發、不消耗每場一次")
	mu_swd2["mp"] = 450
	mu_res = Rules.apply_skill(wmap2, mu_swd2, mu_e3, [mu_swd2, mu_e3], "musou_blade", null, 0)
	check(mu_e3["hp"] == 0 and bool(mu_res.get("react", false)) and mu_swd2["mp"] == 450, "無想劍未擊殺後再擊殺仍觸發")
	# 掩護攔截打死掩護者、目標存活不觸發
	var mu_swd3 := mu_swd.duplicate(); mu_swd3["mp"] = 450; mu_swd3["musou_used"] = false
	var mu_e4 := a_e1.duplicate(); mu_e4["pos"] = Vector2i(3, 3); mu_e4["hp"] = 50
	var mu_coverer := a_e1.duplicate(); mu_coverer["pos"] = Vector2i(3, 2); mu_coverer["hp"] = 130
	mu_e4["covered_by"] = mu_coverer
	mu_res = Rules.apply_skill(wmap2, mu_swd3, mu_e4, [mu_swd3, mu_e4, mu_coverer], "musou_blade", null, 0)
	check(mu_coverer["hp"] == 0 and mu_e4["hp"] == 50 and not bool(mu_res.get("react", false)) and mu_swd3["mp"] == 150, "無想劍掩護攔截目標未死不觸發")
	# 暴擊擊殺照常觸發；未擊殺受反擊
	var mu_swd4 := mu_swd.duplicate(); mu_swd4["mp"] = 450; mu_swd4["musou_used"] = false; mu_swd4["hp"] = 260
	var mu_e5 := a_e1.duplicate(); mu_e5["pos"] = Vector2i(3, 3); mu_e5["hp"] = 190
	mu_res = Rules.apply_skill(wmap2, mu_swd4, mu_e5, [mu_swd4, mu_e5], "musou_blade", null, 1)
	check(mu_e5["hp"] == 0 and bool(mu_res.get("react", false)), "無想劍暴擊擊殺觸發再行動")
	var mu_swd5 := mu_swd.duplicate(); mu_swd5["mp"] = 450; mu_swd5["musou_used"] = false; mu_swd5["hp"] = 260
	var mu_e6 := a_e1.duplicate(); mu_e6["pos"] = Vector2i(3, 3); mu_e6["hp"] = 200; mu_e6["passives"] = ["passive_counter"]
	Rules.apply_skill(wmap2, mu_swd5, mu_e6, [mu_swd5, mu_e6], "musou_blade", null, 0)
	check(mu_e6["hp"] == 70 and mu_swd5["hp"] == 245, "無想劍未擊殺受反擊（30%）")
	# 不合法目標不扣MP
	var mu_far := a_e1.duplicate(); mu_far["pos"] = Vector2i(4, 3); mu_far["hp"] = 200
	var mu_bad := Rules.apply_skill(wmap2, mu_swd5, mu_far, [mu_swd5, mu_far], "musou_blade", null, 0)
	check(mu_bad["effects"].is_empty() and mu_swd5["mp"] == 150, "無想劍非相鄰目標不合法、不扣MP")
	# 敵AI：能擊殺（普通殺不掉）才用；殺不掉／普通能殺／MP不足（29<30）不用；被掩護目標不用
	var ai_mu := mu_swd.duplicate(); ai_mu["team"] = "enemy"; ai_mu["mp"] = 450; ai_mu["musou_used"] = false
	var ai_mu_hero := a_e1.duplicate(); ai_mu_hero["team"] = "ally"; ai_mu_hero["pos"] = Vector2i(3, 3); ai_mu_hero["hp"] = 130
	check(Rules.enemy_skill_decide(wmap2, ai_mu, [ai_mu, ai_mu_hero]).get("skill", "") == "musou_blade", "敵AI無想劍斬殺普通攻擊殺不掉的目標")
	ai_mu_hero["hp"] = 200
	check(Rules.enemy_skill_decide(wmap2, ai_mu, [ai_mu, ai_mu_hero]).is_empty(), "敵AI無想劍殺不掉不用（留MP）")
	ai_mu_hero["hp"] = 70
	check(Rules.enemy_skill_decide(wmap2, ai_mu, [ai_mu, ai_mu_hero]).is_empty(), "敵AI普通攻擊能擊殺時不用無想劍")
	ai_mu_hero["hp"] = 130; ai_mu["mp"] = 290
	check(Rules.enemy_skill_decide(wmap2, ai_mu, [ai_mu, ai_mu_hero]).is_empty(), "敵AI無想劍MP不足（29<30）放不出不用")
	ai_mu["mp"] = 450
	var ai_mu_coverer := a_e1.duplicate(); ai_mu_coverer["team"] = "ally"; ai_mu_coverer["pos"] = Vector2i(3, 2); ai_mu_coverer["hp"] = 200
	ai_mu_hero["covered_by"] = ai_mu_coverer
	check(Rules.enemy_skill_decide(wmap2, ai_mu, [ai_mu, ai_mu_hero, ai_mu_coverer]).is_empty(), "敵AI無想劍目標被掩護不觸發、不用")
	check(Data.skill_by_id("劍士_7")["implemented"] == "musou_blade", "無想劍已接整裝實作對照")

	# ---- 火花（元素法師1）：射程1-2低火傷害＋點燃目標格；火油瓶專精加強 ----
	var fs_map := [".......", ".......", "..GF...", "...G...", ".......", ".......", "......."]
	var fs_mage := {"name": "法師", "job": "元素法師", "team": "ally", "pos": Vector2i(1, 3), "hp": 180, "max_hp": 180, "mp": 400, "max_mp": 400, "atk": 120, "def": 20, "move": 4, "min_range": 1, "max_range": 2, "passives": [], "items": [], "skills": ["fire_spark"], "slow": 0, "taunted_by": null, "covered_by": null}
	var fs_e1 := a_e1.duplicate(); fs_e1["pos"] = Vector2i(3, 3); fs_e1["hp"] = 200
	var fs_tiles := Rules.skill_tiles(fs_map, fs_mage, "fire_spark", [fs_mage, fs_e1])
	check(Vector2i(3, 3) in fs_tiles and Vector2i(2, 2) in fs_tiles and Vector2i(2, 3) not in fs_tiles and Vector2i(3, 2) not in fs_tiles, "火花可選射程1-2敵人格與空草地格、空平地與3格外森林不可選")
	check(fs_e1 in Rules.skill_targets(fs_map, fs_mage, [fs_mage, fs_e1], "fire_spark"), "火花敵人列入紅框目標")
	check(Rules.skill_damage(fs_map, fs_mage, fs_e1, "fire_spark") == 50, "火花低火傷害＝普通傷害-3")
	var fs_res := Rules.apply_skill(fs_map, fs_mage, fs_mage, [fs_mage, fs_e1], "fire_spark", null, 0, Vector2i(3, 3))
	var fs_burn: Dictionary = fs_res["burning"]
	check(fs_e1["hp"] == 150 and fs_mage["mp"] == 350 and int(fs_burn[Vector2i(3, 3)]["turns"]) == 3 and int(fs_burn[Vector2i(3, 3)]["stacks"]) == 1, "火花傷害敵人並點燃其草地格3回合、扣MP50")
	# 純點燃空草地：無傷害、不判暴擊；重複點燃疊層
	fs_res = Rules.apply_skill(fs_map, fs_mage, fs_mage, [fs_mage, fs_e1], "fire_spark", null, 1, Vector2i(2, 2), {}, fs_burn)
	fs_burn = fs_res["burning"]
	check(not bool(fs_res.get("crit", false)) and int(fs_burn[Vector2i(2, 2)]["stacks"]) == 1 and fs_e1["hp"] == 150, "火花純點燃空草地不判暴擊")
	fs_res = Rules.apply_skill(fs_map, fs_mage, fs_mage, [fs_mage, fs_e1], "fire_spark", null, 0, Vector2i(2, 2), {}, fs_burn)
	fs_burn = fs_res["burning"]
	check(int(fs_burn[Vector2i(2, 2)]["stacks"]) == 2 and int(fs_burn[Vector2i(2, 2)]["turns"]) == 3, "火花重複點燃草地疊層、持續刷新")
	# 森林只燒命中格1回合不疊加
	var fs_mage2 := fs_mage.duplicate(); fs_mage2["pos"] = Vector2i(2, 3); fs_mage2["mp"] = 400
	fs_res = Rules.apply_skill(fs_map, fs_mage2, fs_mage2, [fs_mage2], "fire_spark", null, 0, Vector2i(3, 2))
	fs_burn = fs_res["burning"]
	check(fs_burn.size() == 1 and int(fs_burn[Vector2i(3, 2)]["turns"]) == 1, "火花點燃森林只燒命中格1回合")
	# 隊友站的草地格不可選；空平地／射程外不合法不扣MP；城牆阻擋直線
	var fs_ally := a_e1.duplicate(); fs_ally["team"] = "ally"; fs_ally["pos"] = Vector2i(2, 2); fs_ally["hp"] = 200
	check(Vector2i(2, 2) not in Rules.skill_tiles(fs_map, fs_mage, "fire_spark", [fs_mage, fs_ally]), "火花隊友站的格不可選（不燒隊友腳下）")
	var fs_bad := Rules.apply_skill(fs_map, fs_mage, fs_mage, [fs_mage, fs_e1], "fire_spark", null, 0, Vector2i(2, 3))
	check(fs_bad["effects"].is_empty() and fs_mage["mp"] == 250, "火花空平地不合法、不扣MP")
	fs_bad = Rules.apply_skill(fs_map, fs_mage, fs_mage, [fs_mage, fs_e1], "fire_spark", null, 0, Vector2i(4, 3))
	check(fs_bad["effects"].is_empty() and fs_mage["mp"] == 250, "火花射程3格外不合法、不扣MP")
	var fs_walls := {Vector2i(2, 3): {"team": "enemy", "turns": 2}}
	check(Vector2i(3, 3) not in Rules.skill_tiles(fs_map, fs_mage, "fire_spark", [fs_mage, fs_e1], fs_walls), "火花直線被城牆阻擋不可選")
	# 火油瓶專精加強：法師傷害+30%、燃燒持續+1（草地4／森林2）；非專精不加強
	var fs_oil := fs_mage.duplicate(); fs_oil["items"] = ["fire_oil"]; fs_oil["mp"] = 400
	check(Rules.skill_damage(fs_map, fs_oil, fs_e1, "fire_spark") == 65, "火油瓶法師火花傷害+30%（5→7）")
	fs_e1["hp"] = 200
	fs_res = Rules.apply_skill(fs_map, fs_oil, fs_oil, [fs_oil, fs_e1], "fire_spark", null, 0, Vector2i(3, 3))
	check(fs_e1["hp"] == 135 and int(fs_res["burning"][Vector2i(3, 3)]["turns"]) == 4, "火油瓶法師火花草地燃燒4回合")
	var fs_oil2 := fs_oil.duplicate(); fs_oil2["pos"] = Vector2i(2, 3)
	fs_res = Rules.apply_skill(fs_map, fs_oil2, fs_oil2, [fs_oil2], "fire_spark", null, 0, Vector2i(3, 2))
	check(int(fs_res["burning"][Vector2i(3, 2)]["turns"]) == 2, "火油瓶法師火花森林燃燒2回合")
	var fs_non := fs_mage.duplicate(); fs_non["job"] = "劍士"; fs_non["items"] = ["fire_oil"]; fs_non["mp"] = 400
	check(Rules.skill_damage(fs_map, fs_non, fs_e1, "fire_spark") == 50, "非專精裝火油瓶不加強火花傷害")
	fs_res = Rules.apply_skill(fs_map, fs_non, fs_non, [fs_non], "fire_spark", null, 0, Vector2i(2, 2))
	check(int(fs_res["burning"][Vector2i(2, 2)]["turns"]) == 3, "非專精裝火油瓶不加強燃燒持續")
	# 掩護攔截傷害、點燃仍在原目標格；暴擊；反擊
	var fs_mage3 := fs_mage.duplicate(); fs_mage3["mp"] = 400; fs_mage3["hp"] = 180
	var fs_e2 := a_e1.duplicate(); fs_e2["pos"] = Vector2i(3, 3); fs_e2["hp"] = 200
	var fs_coverer := a_e1.duplicate(); fs_coverer["pos"] = Vector2i(3, 2); fs_coverer["hp"] = 200
	fs_e2["covered_by"] = fs_coverer
	fs_res = Rules.apply_skill(fs_map, fs_mage3, fs_mage3, [fs_mage3, fs_e2, fs_coverer], "fire_spark", null, 0, Vector2i(3, 3))
	check(fs_e2["hp"] == 200 and fs_coverer["hp"] == 150 and fs_res["burning"].has(Vector2i(3, 3)), "火花掩護攔截傷害、點燃仍在原目標格")
	fs_e2["covered_by"] = null
	Rules.apply_skill(fs_map, fs_mage3, fs_mage3, [fs_mage3, fs_e2], "fire_spark", null, 1, Vector2i(3, 3))
	check(fs_e2["hp"] == 125, "火花暴擊傷害1.5倍（5→8）")
	var fs_e3 := a_e1.duplicate(); fs_e3["pos"] = Vector2i(3, 3); fs_e3["hp"] = 200; fs_e3["passives"] = ["passive_counter"]; fs_e3["max_range"] = 2
	Rules.apply_skill(fs_map, fs_mage3, fs_mage3, [fs_mage3, fs_e3], "fire_spark", null, 0, Vector2i(3, 3))
	check(fs_e3["hp"] == 150 and fs_mage3["hp"] == 156, "火花受擊者依反擊來源反擊（30%）")
	# 敵AI：敵人站草地才用；站平地不用（普通攻擊較痛）；普通能擊殺不用；不點空地
	var ai_mage := fs_mage.duplicate(); ai_mage["team"] = "enemy"; ai_mage["mp"] = 400
	var ai_hero2 := a_e1.duplicate(); ai_hero2["team"] = "ally"; ai_hero2["pos"] = Vector2i(3, 3); ai_hero2["hp"] = 200
	var ai_fs := Rules.enemy_skill_decide(fs_map, ai_mage, [ai_mage, ai_hero2])
	check(ai_fs.get("skill", "") == "fire_spark" and ai_fs.get("target_pos", Vector2i.ZERO) == Vector2i(3, 3), "敵AI火花打站草地的敵人並點燃其格")
	ai_hero2["pos"] = Vector2i(2, 3)
	check(Rules.enemy_skill_decide(fs_map, ai_mage, [ai_mage, ai_hero2]).is_empty(), "敵AI火花敵人站平地不用")
	ai_hero2["pos"] = Vector2i(3, 3); ai_hero2["hp"] = 80
	check(Rules.enemy_skill_decide(fs_map, ai_mage, [ai_mage, ai_hero2]).is_empty(), "敵AI普通攻擊能擊殺時不用火花")
	check(Data.skill_by_id("元素法師_1")["implemented"] == "fire_spark", "火花已接整裝實作對照")

	# ---- 冰錐（元素法師2）：射程1-2低冰傷害＋緩速；水面凍結成可走冰面；冰凍裝置專精加強 ----
	var ic_map := [".......", ".......", "..W....", "...WG..", ".......", ".......", "......."]
	var ic_mage := {"name": "法師", "job": "元素法師", "team": "ally", "pos": Vector2i(1, 3), "hp": 180, "max_hp": 180, "mp": 400, "max_mp": 400, "atk": 120, "def": 20, "move": 4, "min_range": 1, "max_range": 2, "passives": [], "items": [], "skills": ["ice_cone"], "slow": 0, "taunted_by": null, "covered_by": null}
	var ic_e1 := a_e1.duplicate(); ic_e1["pos"] = Vector2i(2, 3); ic_e1["hp"] = 200
	var ic_tiles := Rules.skill_tiles(ic_map, ic_mage, "ice_cone", [ic_mage, ic_e1])
	check(Vector2i(2, 3) in ic_tiles and Vector2i(3, 3) in ic_tiles and Vector2i(2, 2) in ic_tiles and Vector2i(1, 2) not in ic_tiles and Vector2i(4, 3) not in ic_tiles, "冰錐可選射程1-2敵人格與空水面格、空平地與3格外草地不可選")
	check(ic_e1 in Rules.skill_targets(ic_map, ic_mage, [ic_mage, ic_e1], "ice_cone"), "冰錐敵人列入紅框目標")
	check(Rules.skill_damage(ic_map, ic_mage, ic_e1, "ice_cone") == 50, "冰錐低冰傷害＝普通傷害-3")
	var ic_res := Rules.apply_skill(ic_map, ic_mage, ic_mage, [ic_mage, ic_e1], "ice_cone", null, 0, Vector2i(2, 3))
	check(ic_e1["hp"] == 150 and ic_e1["slow"] == 2 and ic_mage["mp"] == 320 and ic_res["frozen"].is_empty(), "冰錐傷害敵人＋移動-2、陸地不凍結、扣MP80")
	# 純凍結空水面：無傷害、不判暴擊、冰面3回合；冰面可通行成本1
	ic_res = Rules.apply_skill(ic_map, ic_mage, ic_mage, [ic_mage, ic_e1], "ice_cone", null, 1, Vector2i(3, 3))
	var ic_frozen: Dictionary = ic_res["frozen"]
	check(not bool(ic_res.get("crit", false)) and int(ic_frozen[Vector2i(3, 3)]["turns"]) == 3, "冰錐純凍結水面不判暴擊、冰面3回合")
	var ic_mover := a_e1.duplicate(); ic_mover["pos"] = Vector2i(2, 3); ic_mover["move"] = 2; ic_mover["slow"] = 0
	check(int(Rules.move_range(ic_map, ic_mover, [ic_mover], {}, {}, ic_frozen)[Vector2i(4, 3)]) == 2 and not Rules.move_range(ic_map, ic_mover, [ic_mover]).has(Vector2i(4, 3)), "冰面可通行成本1、無冰水面擋路")
	var ic_far_hero := a_e1.duplicate(); ic_far_hero["team"] = "ally"; ic_far_hero["pos"] = Vector2i(5, 3); ic_far_hero["hp"] = 200
	check(Rules.enemy_decide(ic_map, ic_mover, [ic_mover, ic_far_hero], {}, {}, ic_frozen)["move_to"] == Vector2i(4, 3), "敵AI移動範圍含冰面（踏冰靠近）")
	# 重複凍結只刷新不疊加；tick融化；融化時站在上面不掉水、可走離開
	ic_frozen[Vector2i(3, 3)]["turns"] = 1
	ic_res = Rules.apply_skill(ic_map, ic_mage, ic_mage, [ic_mage], "ice_cone", null, 0, Vector2i(3, 3), {}, {}, {}, ic_frozen)
	ic_frozen = ic_res["frozen"]
	check(int(ic_frozen[Vector2i(3, 3)]["turns"]) == 3, "冰錐重複凍結刷新3回合不疊加")
	var ic_stander := a_e1.duplicate(); ic_stander["pos"] = Vector2i(3, 3); ic_stander["move"] = 2; ic_stander["slow"] = 0
	Rules.tick_frozen(ic_frozen); Rules.tick_frozen(ic_frozen)
	check(ic_frozen.has(Vector2i(3, 3)) and int(ic_frozen[Vector2i(3, 3)]["turns"]) == 1, "冰面tick遞減")
	Rules.tick_frozen(ic_frozen)
	check(ic_frozen.is_empty() and Rules.move_range(ic_map, ic_stander, [ic_stander]).has(Vector2i(2, 3)), "冰面融化後站在上面的人可走離開（不掉水）")
	# 敵人站在冰面：傷害＋緩速並刷新凍結
	ic_frozen = {Vector2i(3, 3): {"turns": 1}}
	var ic_e_ice := a_e1.duplicate(); ic_e_ice["pos"] = Vector2i(3, 3); ic_e_ice["hp"] = 200; ic_e_ice["slow"] = 0
	ic_res = Rules.apply_skill(ic_map, ic_mage, ic_mage, [ic_mage, ic_e_ice], "ice_cone", null, 0, Vector2i(3, 3), {}, {}, {}, ic_frozen)
	check(ic_e_ice["hp"] == 150 and ic_e_ice["slow"] == 2 and int(ic_res["frozen"][Vector2i(3, 3)]["turns"]) == 3, "冰錐打冰面上的敵人緩速並刷新凍結")
	# 隊友格／空平地不合法不扣MP；城牆阻擋直線、土牆不擋
	var ic_ally := a_e1.duplicate(); ic_ally["team"] = "ally"; ic_ally["pos"] = Vector2i(2, 3); ic_ally["hp"] = 200
	check(Vector2i(2, 3) not in Rules.skill_tiles(ic_map, ic_mage, "ice_cone", [ic_mage, ic_ally]), "冰錐隊友站的格不可選")
	var ic_mp_before: int = ic_mage["mp"]
	var ic_bad := Rules.apply_skill(ic_map, ic_mage, ic_mage, [ic_mage, ic_e1], "ice_cone", null, 0, Vector2i(1, 2))
	check(ic_bad["effects"].is_empty() and ic_mage["mp"] == ic_mp_before, "冰錐空平地不合法、不扣MP")
	var ic_e2 := a_e1.duplicate(); ic_e2["pos"] = Vector2i(3, 2); ic_e2["hp"] = 200
	var ic_city := {Vector2i(2, 3): {"team": "enemy", "turns": 2, "kind": "city"}}
	var ic_earth := {Vector2i(2, 3): {"team": "enemy", "turns": 2, "kind": "earth"}}
	var ic_mage2 := ic_mage.duplicate(); ic_mage2["pos"] = Vector2i(1, 2)
	check(Vector2i(3, 2) not in Rules.skill_tiles(ic_map, ic_mage2, "ice_cone", [ic_mage2, ic_e2], {Vector2i(2, 2): {"team": "enemy", "turns": 2, "kind": "city"}}), "冰錐直線被城牆阻擋不可選")
	check(Vector2i(3, 2) in Rules.skill_tiles(ic_map, ic_mage2, "ice_cone", [ic_mage2, ic_e2], {Vector2i(2, 2): {"team": "enemy", "turns": 2, "kind": "earth"}}), "冰錐可越過土牆（土牆不擋射擊）")
	# 冰凍裝置專精加強：法師傷害+30%、凍結+1（4回合）；非專精不加強
	var ic_dev := ic_mage.duplicate(); ic_dev["items"] = ["freeze_device"]; ic_dev["mp"] = 400
	check(Rules.skill_damage(ic_map, ic_dev, ic_e1, "ice_cone") == 65, "冰凍裝置法師冰錐傷害+30%（5→7）")
	ic_res = Rules.apply_skill(ic_map, ic_dev, ic_dev, [ic_dev], "ice_cone", null, 0, Vector2i(3, 3))
	check(int(ic_res["frozen"][Vector2i(3, 3)]["turns"]) == 4, "冰凍裝置法師凍結4回合")
	var ic_non := ic_mage.duplicate(); ic_non["job"] = "劍士"; ic_non["items"] = ["freeze_device"]; ic_non["mp"] = 400
	check(Rules.skill_damage(ic_map, ic_non, ic_e1, "ice_cone") == 50, "非專精裝冰凍裝置不加強冰錐傷害")
	ic_res = Rules.apply_skill(ic_map, ic_non, ic_non, [ic_non], "ice_cone", null, 0, Vector2i(3, 3))
	check(int(ic_res["frozen"][Vector2i(3, 3)]["turns"]) == 3, "非專精裝冰凍裝置不加強凍結持續")
	# 掩護攔截傷害、緩速仍作用原目標；暴擊；反擊
	var ic_mage3 := ic_mage.duplicate(); ic_mage3["mp"] = 400; ic_mage3["hp"] = 180
	var ic_e3 := a_e1.duplicate(); ic_e3["pos"] = Vector2i(2, 3); ic_e3["hp"] = 200; ic_e3["slow"] = 0
	var ic_coverer := a_e1.duplicate(); ic_coverer["pos"] = Vector2i(2, 2); ic_coverer["hp"] = 200
	ic_e3["covered_by"] = ic_coverer
	Rules.apply_skill(ic_map, ic_mage3, ic_mage3, [ic_mage3, ic_e3, ic_coverer], "ice_cone", null, 0, Vector2i(2, 3))
	check(ic_e3["hp"] == 200 and ic_coverer["hp"] == 150 and ic_e3["slow"] == 2, "冰錐掩護攔截傷害、緩速仍作用原目標")
	ic_e3["covered_by"] = null; ic_e3["slow"] = 0
	Rules.apply_skill(ic_map, ic_mage3, ic_mage3, [ic_mage3, ic_e3], "ice_cone", null, 1, Vector2i(2, 3))
	check(ic_e3["hp"] == 125 and ic_e3["slow"] == 2, "冰錐暴擊傷害1.5倍（5→8）＋緩速")
	var ic_e4 := a_e1.duplicate(); ic_e4["pos"] = Vector2i(2, 3); ic_e4["hp"] = 200; ic_e4["passives"] = ["passive_counter"]; ic_e4["max_range"] = 2
	Rules.apply_skill(ic_map, ic_mage3, ic_mage3, [ic_mage3, ic_e4], "ice_cone", null, 0, Vector2i(2, 3))
	check(ic_e4["hp"] == 150 and ic_mage3["hp"] == 156, "冰錐受擊者依反擊來源反擊（30%）")
	# 冰面與位移互動：擊退上冰面／跳劈落冰面／擒抱落冰面／鐵壁推進踏冰面
	var ic_ice := {Vector2i(3, 3): {"turns": 3}}
	check(not bool(Rules.knockback_result(ic_map, Vector2i(1, 3), ic_e1, [ic_e1], {}, ic_ice)["blocked"]) and bool(Rules.knockback_result(ic_map, Vector2i(1, 3), ic_e1, [ic_e1])["blocked"]), "擊退可退上冰面、退入水面被擋")
	check(Vector2i(3, 3) in Rules.skill_tiles(ic_map, ic_mage, "leap_strike", [ic_mage], {}, ic_ice) and Vector2i(3, 3) not in Rules.skill_tiles(ic_map, ic_mage, "leap_strike", [ic_mage]), "跳劈可落冰面、不可落水面")
	check(Vector2i(3, 3) in Rules.grapple_landing_tiles(ic_map, ic_mage, [ic_mage], {}, ic_ice), "擒抱投擲可落冰面")
	var ic_pusher := {"name": "重裝", "job": "重裝", "team": "ally", "pos": Vector2i(1, 3), "hp": 340, "max_hp": 340, "mp": 240, "max_mp": 240, "atk": 90, "def": 90, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": [], "skills": ["iron_push"], "slow": 0, "taunted_by": null, "covered_by": null}
	Rules.apply_skill(ic_map, ic_pusher, ic_pusher, [ic_pusher], "iron_push", null, 0, Vector2i(3, 3), {}, {}, {}, ic_ice)
	check(ic_pusher["pos"] == Vector2i(3, 3), "鐵壁推進可踏上冰面")
	# 敵AI：距離2近戰敵人緩速；已緩速／遠攻／貼身不用；普通能擊殺不用
	var ai_ic_mage := ic_mage.duplicate(); ai_ic_mage["team"] = "enemy"; ai_ic_mage["mp"] = 400
	var ai_ic_hero := a_e1.duplicate(); ai_ic_hero["team"] = "ally"; ai_ic_hero["pos"] = Vector2i(3, 3); ai_ic_hero["hp"] = 200; ai_ic_hero["slow"] = 0; ai_ic_hero["max_range"] = 1
	var ai_ic := Rules.enemy_skill_decide(wmap2, ai_ic_mage, [ai_ic_mage, ai_ic_hero])
	check(ai_ic.get("skill", "") == "ice_cone" and ai_ic.get("target_pos", Vector2i.ZERO) == Vector2i(3, 3), "敵AI冰錐緩速距離2近戰敵人")
	ai_ic_hero["slow"] = 2
	check(Rules.enemy_skill_decide(wmap2, ai_ic_mage, [ai_ic_mage, ai_ic_hero]).is_empty(), "敵AI冰錐已緩速目標不用")
	ai_ic_hero["slow"] = 0; ai_ic_hero["max_range"] = 3
	check(Rules.enemy_skill_decide(wmap2, ai_ic_mage, [ai_ic_mage, ai_ic_hero]).is_empty(), "敵AI冰錐遠攻敵人不用（緩速不影響射擊）")
	ai_ic_hero["max_range"] = 1; ai_ic_hero["pos"] = Vector2i(2, 3)
	check(Rules.enemy_skill_decide(wmap2, ai_ic_mage, [ai_ic_mage, ai_ic_hero]).is_empty(), "敵AI冰錐貼身敵人不用")
	check(Data.skill_by_id("元素法師_2")["implemented"] == "ice_cone", "冰錐已接整裝實作對照")

	# ---- 土牆（元素法師4）：2格內空格築1格牆2回合，只擋移動不擋射擊、無掩護；路障工具持續+1 ----
	var ew_map := [".......", ".......", "..R....", "...W...", ".......", ".......", "......."]
	var ew_mage := ic_mage.duplicate(); ew_mage["skills"] = ["earth_wall"]; ew_mage["mp"] = 400
	var ew_e1 := a_e1.duplicate(); ew_e1["pos"] = Vector2i(2, 3); ew_e1["hp"] = 200
	var ew_tiles := Rules.skill_tiles(ew_map, ew_mage, "earth_wall", [ew_mage, ew_e1])
	check(Vector2i(1, 2) in ew_tiles and Vector2i(3, 3) not in ew_tiles and Vector2i(2, 2) not in ew_tiles and Vector2i(2, 3) not in ew_tiles and Vector2i(4, 3) not in ew_tiles, "土牆可選2格內空格、水面／岩石／有單位格／3格外不可選")
	var ew_walls: Dictionary = {}
	Rules.apply_skill(ew_map, ew_mage, ew_mage, [ew_mage, ew_e1], "earth_wall", null, 0, Vector2i(1, 2), ew_walls)
	check(ew_walls.size() == 1 and String(ew_walls[Vector2i(1, 2)]["kind"]) == "earth" and int(ew_walls[Vector2i(1, 2)]["turns"]) == 2 and ew_mage["mp"] == 220, "土牆生成1格2回合、扣MP180")
	check(not Rules.move_range(ew_map, ew_e1, [ew_e1], ew_walls).has(Vector2i(1, 2)), "土牆阻擋移動")
	var ew_bad := Rules.apply_skill(ew_map, ew_mage, ew_mage, [ew_mage, ew_e1], "earth_wall", null, 0, Vector2i(2, 3), ew_walls)
	check(ew_bad["effects"].is_empty() and ew_mage["mp"] == 220 and ew_walls.size() == 1, "土牆選有單位格不合法、不扣MP")
	# 不擋直線射擊、無掩護（對照城牆）
	var ew_shooter := a_e1.duplicate(); ew_shooter["team"] = "ally"; ew_shooter["pos"] = Vector2i(5, 3); ew_shooter["min_range"] = 2; ew_shooter["max_range"] = 3
	var ew_target := a_e1.duplicate(); ew_target["pos"] = Vector2i(2, 3); ew_target["hp"] = 200
	var ew_mid := {Vector2i(3, 3): {"team": "ally", "turns": 2, "kind": "earth"}}
	var ew_mid_city := {Vector2i(3, 3): {"team": "ally", "turns": 2, "kind": "city"}}
	check(ew_target in Rules.action_targets(ew_shooter, [ew_shooter, ew_target], ew_mid) and ew_target not in Rules.action_targets(ew_shooter, [ew_shooter, ew_target], ew_mid_city), "土牆不擋直線射擊、城牆擋")
	check(not Rules.wall_cover(ew_shooter, ew_target, {Vector2i(3, 3): {"team": "enemy", "turns": 2, "kind": "earth"}}) and Rules.wall_cover(ew_shooter, ew_target, {Vector2i(3, 3): {"team": "enemy", "turns": 2, "kind": "city"}}), "土牆無掩護減半、城牆有")
	# 突刺可穿土牆打牆後敵人；擊退撞土牆被擋追加傷害
	var ew_swd := {"name": "劍士", "job": "劍士", "team": "ally", "pos": Vector2i(1, 3), "hp": 260, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "skills": ["thrust"], "slow": 0, "taunted_by": null, "covered_by": null}
	var ew_e2 := a_e1.duplicate(); ew_e2["pos"] = Vector2i(3, 3); ew_e2["hp"] = 200
	var ew_wall2 := {Vector2i(2, 3): {"team": "enemy", "turns": 2, "kind": "earth"}}
	check(Vector2i(3, 3) in Rules.skill_tiles(wmap2, ew_swd, "thrust", [ew_swd, ew_e2], ew_wall2), "突刺範圍穿過土牆")
	Rules.apply_skill(wmap2, ew_swd, ew_swd, [ew_swd, ew_e2], "thrust", null, 0, Vector2i(2, 3), ew_wall2)
	check(ew_e2["hp"] < 200, "突刺可打土牆後敵人")
	check(bool(Rules.knockback_result(wmap2, Vector2i(1, 3), ew_e2, [ew_e2], {Vector2i(4, 3): {"team": "ally", "turns": 2, "kind": "earth"}})["blocked"]), "擊退撞土牆被擋（追加傷害）")
	# 路障工具專精加強持續+1；tick消失
	var ew_tool := ew_mage.duplicate(); ew_tool["items"] = ["barricade_tool"]; ew_tool["mp"] = 400
	var ew_walls3: Dictionary = {}
	Rules.apply_skill(ew_map, ew_tool, ew_tool, [ew_tool], "earth_wall", null, 0, Vector2i(2, 3), ew_walls3)
	check(int(ew_walls3[Vector2i(2, 3)]["turns"]) == 3, "路障工具加強土牆持續3回合")
	Rules.tick_walls(ew_walls); Rules.tick_walls(ew_walls)
	check(ew_walls.is_empty(), "土牆2回合後消失")
	# 敵AI：低HP法師朝近戰敵人築牆；滿血／遠攻敵人不用
	var ai_ew_mage := ew_mage.duplicate(); ai_ew_mage["team"] = "enemy"; ai_ew_mage["hp"] = 70; ai_ew_mage["mp"] = 400
	var ai_ew_hero := a_e1.duplicate(); ai_ew_hero["team"] = "ally"; ai_ew_hero["pos"] = Vector2i(4, 3); ai_ew_hero["hp"] = 200; ai_ew_hero["max_range"] = 1
	var ai_ew := Rules.enemy_skill_decide(wmap2, ai_ew_mage, [ai_ew_mage, ai_ew_hero])
	check(ai_ew.get("skill", "") == "earth_wall" and ai_ew.get("target_pos", Vector2i.ZERO) == Vector2i(2, 3), "敵AI低HP法師朝近戰敵人築土牆")
	ai_ew_mage["hp"] = 180
	check(Rules.enemy_skill_decide(wmap2, ai_ew_mage, [ai_ew_mage, ai_ew_hero]).is_empty(), "敵AI滿血法師不用土牆")
	ai_ew_mage["hp"] = 70; ai_ew_hero["max_range"] = 3
	check(Rules.enemy_skill_decide(wmap2, ai_ew_mage, [ai_ew_mage, ai_ew_hero]).is_empty(), "敵AI土牆對遠攻敵人不用（擋不住射擊）")
	check(Data.skill_by_id("元素法師_4")["implemented"] == "earth_wall", "土牆已接整裝實作對照")

	# ---- 烈焰十字（元素法師5）：射程1-3十字中火傷敵，草地點燃沿草地擴散、森林只燒十字內1回合；火油瓶加強 ----
	var fc_map := [".........", "..GGG....", "..GFG....", "..GGG....", "....G....", ".........", ".....G..."]
	var fc_mage := ic_mage.duplicate(); fc_mage["skills"] = ["flame_cross"]; fc_mage["mp"] = 400
	var fc_tiles := Rules.skill_tiles(fc_map, fc_mage, "flame_cross", [fc_mage])
	check(Vector2i(3, 3) in fc_tiles and Vector2i(4, 3) in fc_tiles and Vector2i(1, 3) not in fc_tiles and Vector2i(5, 3) not in fc_tiles, "烈焰十字中心射程1-3、自身格與4格外不可選")
	check(Vector2i(3, 3) not in Rules.skill_tiles(fc_map, fc_mage, "flame_cross", [fc_mage], {Vector2i(2, 3): {"team": "enemy", "turns": 2, "kind": "city"}}) and Vector2i(3, 3) in Rules.skill_tiles(fc_map, fc_mage, "flame_cross", [fc_mage], {Vector2i(2, 3): {"team": "enemy", "turns": 2, "kind": "earth"}}), "烈焰十字中心直線被城牆阻擋不可選、土牆不擋")
	var fc_e1 := a_e1.duplicate(); fc_e1["pos"] = Vector2i(4, 3); fc_e1["hp"] = 200
	var fc_e2 := a_e1.duplicate(); fc_e2["pos"] = Vector2i(2, 1); fc_e2["hp"] = 200
	var fc_ally := a_e1.duplicate(); fc_ally["team"] = "ally"; fc_ally["pos"] = Vector2i(2, 3); fc_ally["hp"] = 200
	check(Rules.skill_damage(fc_map, fc_mage, fc_e1, "flame_cross") == 80, "烈焰十字中火傷害＝普通傷害")
	var fc_res := Rules.apply_skill(fc_map, fc_mage, fc_mage, [fc_mage, fc_e1, fc_e2, fc_ally], "flame_cross", null, 0, Vector2i(3, 3))
	check(fc_e1["hp"] == 120 and fc_ally["hp"] == 200 and fc_e2["hp"] == 200 and fc_mage["mp"] == 140, "烈焰十字十字傷敵、隊友與十字外敵人不受傷、扣MP260")
	var fc_burn: Dictionary = fc_res["burning"]
	check(fc_burn.has(Vector2i(2, 1)) and fc_burn.has(Vector2i(4, 4)) and int(fc_burn[Vector2i(2, 1)]["turns"]) == 3 and int(fc_burn[Vector2i(3, 2)]["turns"]) == 1 and not fc_burn.has(Vector2i(5, 6)), "烈焰十字草地沿相鄰草地擴散不限十字、森林只燒十字內1回合、孤立草地不燒")
	check(Vector2i(2, 1) in Rules.flame_ignite_preview(fc_map, Vector2i(3, 3)) and Vector2i(5, 6) not in Rules.flame_ignite_preview(fc_map, Vector2i(3, 3)), "烈焰十字點燃預覽含擴散格（hover警示）")
	# 重複施放草地疊層；射程外不合法不扣MP；純點燃不判暴擊
	fc_mage["mp"] = 400
	fc_res = Rules.apply_skill(fc_map, fc_mage, fc_mage, [fc_mage], "flame_cross", null, 1, Vector2i(3, 3), {}, fc_burn)
	check(int(fc_res["burning"][Vector2i(3, 3)]["stacks"]) == 2 and not bool(fc_res["crit"]), "烈焰十字重複施放草地燃燒疊層、純點燃不判暴擊")
	var fc_bad := Rules.apply_skill(fc_map, fc_mage, fc_mage, [fc_mage], "flame_cross", null, 0, Vector2i(5, 3))
	check(fc_bad["effects"].is_empty() and fc_mage["mp"] == 140, "烈焰十字中心射程外不合法、不扣MP")
	# 火油瓶專精加強：傷害+30%、燃燒+1（草地4／森林2）；非專精不加強
	var fc_oil := fc_mage.duplicate(); fc_oil["items"] = ["fire_oil"]; fc_oil["mp"] = 400
	check(Rules.skill_damage(fc_map, fc_oil, fc_e1, "flame_cross") == 104, "火油瓶法師烈焰十字傷害+30%（8→10）")
	fc_res = Rules.apply_skill(fc_map, fc_oil, fc_oil, [fc_oil], "flame_cross", null, 0, Vector2i(3, 3))
	check(int(fc_res["burning"][Vector2i(3, 3)]["turns"]) == 4 and int(fc_res["burning"][Vector2i(3, 2)]["turns"]) == 2, "火油瓶法師烈焰十字燃燒持續+1（草地4／森林2）")
	var fc_non := fc_mage.duplicate(); fc_non["job"] = "劍士"; fc_non["items"] = ["fire_oil"]
	check(Rules.skill_damage(fc_map, fc_non, fc_e1, "flame_cross") == 80, "非專精裝火油瓶不加強烈焰十字")
	# 暴擊；掩護攔截；反擊
	var fc_mage2 := fc_mage.duplicate(); fc_mage2["mp"] = 400; fc_mage2["hp"] = 180
	var fc_e3 := a_e1.duplicate(); fc_e3["pos"] = Vector2i(4, 3); fc_e3["hp"] = 200
	Rules.apply_skill(fc_map, fc_mage2, fc_mage2, [fc_mage2, fc_e3], "flame_cross", null, 1, Vector2i(3, 3))
	check(fc_e3["hp"] == 80, "烈焰十字暴擊傷害1.5倍（8→12）")
	var fc_coverer := a_e1.duplicate(); fc_coverer["pos"] = Vector2i(4, 2); fc_coverer["hp"] = 200
	fc_e3["hp"] = 200; fc_e3["covered_by"] = fc_coverer; fc_mage2["mp"] = 400
	Rules.apply_skill(fc_map, fc_mage2, fc_mage2, [fc_mage2, fc_e3, fc_coverer], "flame_cross", null, 0, Vector2i(3, 3))
	check(fc_e3["hp"] == 200 and fc_coverer["hp"] == 120, "烈焰十字掩護攔截傷害")
	fc_e3["covered_by"] = null; fc_e3["hp"] = 200; fc_mage2["mp"] = 400; fc_e3["passives"] = ["passive_counter"]; fc_e3["max_range"] = 3
	Rules.apply_skill(fc_map, fc_mage2, fc_mage2, [fc_mage2, fc_e3], "flame_cross", null, 0, Vector2i(3, 3))
	check(fc_e3["hp"] == 120 and fc_mage2["hp"] == 156, "烈焰十字受擊者依反擊來源反擊（30%）")
	# 敵AI：十字波及兩名才用；擴散會燒隊友腳下草地時不用；單名不斬殺不用
	var ai_fc_mage := fc_mage.duplicate(); ai_fc_mage["team"] = "enemy"; ai_fc_mage["mp"] = 400
	var ai_fc_h1 := a_e1.duplicate(); ai_fc_h1["team"] = "ally"; ai_fc_h1["pos"] = Vector2i(4, 3); ai_fc_h1["hp"] = 200
	var ai_fc_h2 := a_e1.duplicate(); ai_fc_h2["team"] = "ally"; ai_fc_h2["pos"] = Vector2i(3, 4); ai_fc_h2["hp"] = 200
	var ai_fc := Rules.enemy_skill_decide(fc_map, ai_fc_mage, [ai_fc_mage, ai_fc_h1, ai_fc_h2])
	check(ai_fc.get("skill", "") == "flame_cross" and ai_fc.get("target_pos", Vector2i.ZERO) == Vector2i(3, 3), "敵AI烈焰十字選十字波及兩名的中心")
	var ai_fc_ally := a_e1.duplicate(); ai_fc_ally["pos"] = Vector2i(2, 1); ai_fc_ally["hp"] = 200
	check(Rules.enemy_skill_decide(fc_map, ai_fc_mage, [ai_fc_mage, ai_fc_h1, ai_fc_h2, ai_fc_ally]).is_empty(), "敵AI烈焰十字擴散會燒隊友腳下草地時不用")
	check(Rules.enemy_skill_decide(fc_map, ai_fc_mage, [ai_fc_mage, ai_fc_h1]).is_empty(), "敵AI烈焰十字只波及一名且不斬殺不用")
	check(Data.skill_by_id("元素法師_5")["implemented"] == "flame_cross", "烈焰十字已接整裝實作對照")

	# ---- 暴風雪（元素法師6）：環形2-4低冰傷敵＋緩速，環內水面大片凍結；冰凍裝置加強 ----
	var bz_map := ["....W....", "....W....", "....W....", "W.....W.W", ".........", ".........", "....W...."]
	var bz_mage := ic_mage.duplicate(); bz_mage["pos"] = Vector2i(4, 3); bz_mage["skills"] = ["blizzard"]; bz_mage["mp"] = 400
	var bz_tiles := Rules.skill_tiles(bz_map, bz_mage, "blizzard", [bz_mage])
	check(Vector2i(4, 3) not in bz_tiles and Vector2i(4, 4) not in bz_tiles and Vector2i(4, 5) in bz_tiles and Vector2i(0, 3) in bz_tiles and Vector2i(8, 3) in bz_tiles and Vector2i(0, 0) not in bz_tiles, "暴風雪環形2-4、自身與貼身格不在範圍")
	var bz_e1 := a_e1.duplicate(); bz_e1["pos"] = Vector2i(6, 4); bz_e1["hp"] = 200; bz_e1["slow"] = 0
	var bz_e2 := a_e1.duplicate(); bz_e2["pos"] = Vector2i(2, 3); bz_e2["hp"] = 200; bz_e2["slow"] = 0
	var bz_adj := a_e1.duplicate(); bz_adj["pos"] = Vector2i(4, 4); bz_adj["hp"] = 200; bz_adj["slow"] = 0
	var bz_ally := a_e1.duplicate(); bz_ally["team"] = "ally"; bz_ally["pos"] = Vector2i(4, 5); bz_ally["hp"] = 200; bz_ally["slow"] = 0
	check(bz_e1 in Rules.skill_targets(bz_map, bz_mage, [bz_mage, bz_e1, bz_ally], "blizzard") and bz_ally not in Rules.skill_targets(bz_map, bz_mage, [bz_mage, bz_e1, bz_ally], "blizzard"), "暴風雪紅框只列環內敵人")
	check(Rules.skill_damage(bz_map, bz_mage, bz_e1, "blizzard") == 50, "暴風雪低冰傷害＝普通傷害-3")
	var bz_res := Rules.apply_skill(bz_map, bz_mage, bz_mage, [bz_mage, bz_e1, bz_e2, bz_adj, bz_ally], "blizzard", null, 0)
	check(bz_e1["hp"] == 150 and bz_e2["hp"] == 150 and bz_e1["slow"] == 2 and bz_adj["hp"] == 200 and bz_ally["hp"] == 200 and bz_ally["slow"] == 0 and bz_mage["mp"] == 80, "暴風雪環內敵人傷害＋移動-2、貼身敵人與環內隊友不受影響、扣MP320")
	var bz_frozen: Dictionary = bz_res["frozen"]
	check(bz_frozen.size() == 6 and int(bz_frozen[Vector2i(6, 3)]["turns"]) == 3 and not bz_frozen.has(Vector2i(4, 2)), "暴風雪環內水面大片凍結3回合、環外貼身水面不凍")
	bz_e2["slow"] = 0
	check(Rules.move_range(bz_map, bz_e2, [bz_e2], {}, {}, bz_frozen).has(Vector2i(6, 3)), "暴風雪凍結水面可通行（冰面）")
	# 純凍結可施放不判暴擊；環內無敵人無水面不合法不扣MP
	var bz_mage2 := bz_mage.duplicate(); bz_mage2["mp"] = 400
	bz_res = Rules.apply_skill(bz_map, bz_mage2, bz_mage2, [bz_mage2], "blizzard", null, 1)
	check(bz_res["frozen"].size() == 6 and not bool(bz_res["crit"]), "暴風雪純凍結水面可施放、不判暴擊")
	var bz_bad := Rules.apply_skill(wmap2, bz_mage2, bz_mage2, [bz_mage2], "blizzard", null, 0)
	check(bz_bad["effects"].is_empty() and bz_mage2["mp"] == 80, "暴風雪環內無敵人無水面不合法、不扣MP")
	# 冰凍裝置專精加強：傷害+30%、凍結4回合；非專精不加強
	var bz_dev := bz_mage.duplicate(); bz_dev["items"] = ["freeze_device"]; bz_dev["mp"] = 400
	check(Rules.skill_damage(bz_map, bz_dev, bz_e1, "blizzard") == 65, "冰凍裝置法師暴風雪傷害+30%（5→7）")
	bz_res = Rules.apply_skill(bz_map, bz_dev, bz_dev, [bz_dev], "blizzard", null, 0)
	check(int(bz_res["frozen"][Vector2i(6, 3)]["turns"]) == 4, "冰凍裝置法師暴風雪凍結4回合")
	var bz_non := bz_mage.duplicate(); bz_non["job"] = "劍士"; bz_non["items"] = ["freeze_device"]; bz_non["mp"] = 400
	check(Rules.skill_damage(bz_map, bz_non, bz_e1, "blizzard") == 50, "非專精裝冰凍裝置不加強暴風雪")
	# 掩護攔截傷害、緩速仍作用原目標；暴擊；反擊
	var bz_mage3 := bz_mage.duplicate(); bz_mage3["mp"] = 400; bz_mage3["hp"] = 180
	var bz_e3 := a_e1.duplicate(); bz_e3["pos"] = Vector2i(6, 3); bz_e3["hp"] = 200; bz_e3["slow"] = 0
	var bz_coverer := a_e1.duplicate(); bz_coverer["pos"] = Vector2i(5, 3); bz_coverer["hp"] = 200
	bz_e3["covered_by"] = bz_coverer
	Rules.apply_skill(bz_map, bz_mage3, bz_mage3, [bz_mage3, bz_e3, bz_coverer], "blizzard", null, 0)
	check(bz_e3["hp"] == 200 and bz_coverer["hp"] == 150 and bz_e3["slow"] == 2, "暴風雪掩護攔截傷害、緩速仍作用原目標")
	bz_e3["covered_by"] = null; bz_e3["slow"] = 0; bz_mage3["mp"] = 400
	Rules.apply_skill(bz_map, bz_mage3, bz_mage3, [bz_mage3, bz_e3], "blizzard", null, 1)
	check(bz_e3["hp"] == 125 and bz_e3["slow"] == 2, "暴風雪暴擊傷害1.5倍（5→8）＋緩速")
	bz_e3["hp"] = 200; bz_e3["slow"] = 0; bz_e3["passives"] = ["passive_counter"]; bz_e3["max_range"] = 3; bz_mage3["mp"] = 400
	Rules.apply_skill(bz_map, bz_mage3, bz_mage3, [bz_mage3, bz_e3], "blizzard", null, 0)
	check(bz_e3["hp"] == 150 and bz_mage3["hp"] == 156, "暴風雪受擊者依反擊來源反擊（30%）")
	# 敵AI：環內兩名才用；單名不斬殺不用；環外殘血能斬殺用
	var ai_bz_mage := bz_mage.duplicate(); ai_bz_mage["team"] = "enemy"; ai_bz_mage["mp"] = 400
	var ai_bz_h1 := a_e1.duplicate(); ai_bz_h1["team"] = "ally"; ai_bz_h1["pos"] = Vector2i(6, 3); ai_bz_h1["hp"] = 200; ai_bz_h1["slow"] = 0
	var ai_bz_h2 := a_e1.duplicate(); ai_bz_h2["team"] = "ally"; ai_bz_h2["pos"] = Vector2i(2, 3); ai_bz_h2["hp"] = 200; ai_bz_h2["slow"] = 0
	check(Rules.enemy_skill_decide(bz_map, ai_bz_mage, [ai_bz_mage, ai_bz_h1, ai_bz_h2]).get("skill", "") == "blizzard", "敵AI暴風雪環內兩名敵人時使用")
	check(Rules.enemy_skill_decide(bz_map, ai_bz_mage, [ai_bz_mage, ai_bz_h1]).is_empty(), "敵AI暴風雪只波及一名且不斬殺不用（不為凍水面單獨施放）")
	ai_bz_h1["pos"] = Vector2i(7, 3); ai_bz_h1["hp"] = 50
	check(Rules.enemy_skill_decide(bz_map, ai_bz_mage, [ai_bz_mage, ai_bz_h1]).get("skill", "") == "blizzard", "敵AI暴風雪斬殺普通攻擊打不到的殘血敵人")
	check(Data.skill_by_id("元素法師_6")["implemented"] == "blizzard", "暴風雪已接整裝實作對照")

	# ---- 標記（遊俠2）：射程2-4無傷害，標記者一方對其傷害+3持續2回合，刷新不疊加 ----
	var rg_ranger := {"name": "遊俠", "job": "遊俠", "team": "ally", "pos": Vector2i(1, 3), "hp": 200, "max_hp": 200, "mp": 300, "max_mp": 300, "atk": 100, "def": 30, "move": 6, "min_range": 2, "max_range": 3, "passives": [], "items": [], "skills": ["mark", "retreat_shot", "trap"], "slow": 0, "taunted_by": null, "covered_by": null}
	var rg_foe := a_e1.duplicate(); rg_foe["pos"] = Vector2i(5, 3); rg_foe["hp"] = 200
	var rg_tiles := Rules.skill_tiles(wmap2, rg_ranger, "mark", [rg_ranger, rg_foe])
	check(Vector2i(2, 3) not in rg_tiles and Vector2i(3, 3) in rg_tiles and Vector2i(5, 3) in rg_tiles and Vector2i(6, 3) not in rg_tiles, "標記射程2-4、貼身與5格外不可選")
	var rg_eagle := rg_ranger.duplicate(); rg_eagle["items"] = ["eagle_eye_lens"]
	check(Vector2i(2, 3) in Rules.skill_tiles(wmap2, rg_eagle, "mark") and Vector2i(6, 3) in Rules.skill_tiles(wmap2, rg_eagle, "mark"), "鷹眼透鏡標記射程1-5（單體技能）")
	check(rg_foe in Rules.skill_targets(wmap2, rg_ranger, [rg_ranger, rg_foe], "mark") and rg_foe not in Rules.skill_targets(wmap2, rg_ranger, [rg_ranger, rg_foe], "mark", {Vector2i(3, 3): {"team": "enemy", "turns": 2, "kind": "city"}}), "標記目標直線被城牆阻擋不可選")
	Rules.apply_skill(wmap2, rg_ranger, rg_foe, [rg_ranger, rg_foe], "mark", null, 0)
	check(rg_foe["hp"] == 200 and Rules.is_marked(rg_foe) and int(rg_foe["marked_turns"]) == 2 and rg_ranger["mp"] == 240, "標記無傷害、持續2回合、扣MP60")
	Rules.resolve_attack(wmap2, rg_ranger, rg_foe, Rules.damage(wmap2, rg_ranger, rg_foe))
	check(rg_foe["hp"] == 110, "標記後我方普通攻擊傷害+3（6+3）")
	# 掩護攔截：傷害打在掩護者身上不吃標記加成
	var rg_coverer := a_e1.duplicate(); rg_coverer["pos"] = Vector2i(5, 2); rg_coverer["hp"] = 200
	rg_foe["covered_by"] = rg_coverer
	Rules.resolve_attack(wmap2, rg_ranger, rg_foe, Rules.damage(wmap2, rg_ranger, rg_foe))
	check(rg_foe["hp"] == 110 and rg_coverer["hp"] == 140, "標記掩護攔截傷害不吃加成（掩護者只受6）")
	# 刷新不疊加、過期；非標記者一方無加成
	Rules.tick_statuses([rg_foe])
	rg_ranger["mp"] = 300
	Rules.apply_skill(wmap2, rg_ranger, rg_foe, [rg_ranger, rg_foe], "mark", null, 0)
	check(int(rg_foe["marked_turns"]) == 2 and int(rg_foe["marked_amount"]) == 30, "標記刷新持續不疊加幅度")
	Rules.tick_statuses([rg_foe]); Rules.tick_statuses([rg_foe])
	check(not Rules.is_marked(rg_foe), "標記2回合後過期")
	var rg_ally_victim := rg_ranger.duplicate(); Rules.apply_mark(rg_ally_victim, "enemy")
	check(Rules.marked_bonus(rg_ranger, rg_ally_victim) == 0 and Rules.marked_bonus(rg_foe, rg_ally_victim) == 30, "標記加成只給標記者一方")
	var rg_bad := Rules.apply_skill(wmap2, rg_ranger, rg_ranger, [rg_ranger], "mark", null, 0)
	check(rg_bad["effects"].is_empty() and rg_ranger["mp"] == 240, "標記選非敵人不合法、不扣MP")

	# ---- 退射（遊俠3）：射程2-3低傷害，兩段選擇退的落點（2格內空地且更遠離目標）----
	var rt_foe := a_e1.duplicate(); rt_foe["pos"] = Vector2i(3, 3); rt_foe["hp"] = 200
	var rt_close := a_e1.duplicate(); rt_close["pos"] = Vector2i(2, 3)
	var rt_far := a_e1.duplicate(); rt_far["pos"] = Vector2i(5, 3)
	check(rt_foe in Rules.skill_targets(wmap2, rg_ranger, [rg_ranger, rt_foe], "retreat_shot") and rt_close not in Rules.skill_targets(wmap2, rg_ranger, [rg_ranger, rt_close], "retreat_shot") and rt_far not in Rules.skill_targets(wmap2, rg_ranger, [rg_ranger, rt_far], "retreat_shot"), "退射射程2-3、貼身與4格外不可選")
	check(rt_far in Rules.skill_targets(wmap2, rg_eagle, [rg_eagle, rt_far], "retreat_shot") and rt_close in Rules.skill_targets(wmap2, rg_eagle, [rg_eagle, rt_close], "retreat_shot"), "鷹眼透鏡退射射程1-4（單體射擊比照連珠箭）")
	var rt_landings := Rules.retreat_landing_tiles(wmap2, rg_ranger, rt_foe, [rg_ranger, rt_foe])
	check(Vector2i(0, 3) in rt_landings and Vector2i(1, 2) in rt_landings and Vector2i(2, 2) not in rt_landings and Vector2i(2, 3) not in rt_landings and Vector2i(1, 3) not in rt_landings, "退射落點須更遠離目標（等距／更近／原地不可選）")
	var rt_blocker := rg_ranger.duplicate(); rt_blocker["pos"] = Vector2i(0, 3)
	check(Vector2i(0, 3) not in Rules.retreat_landing_tiles(wmap2, rg_ranger, rt_foe, [rg_ranger, rt_foe, rt_blocker]) and Vector2i(0, 2) not in Rules.retreat_landing_tiles(wmap2, rg_ranger, rt_foe, [rg_ranger, rt_foe], {Vector2i(0, 2): {"team": "enemy", "turns": 2, "kind": "earth"}}), "退射落點有單位／牆不可選")
	var rt_ice_map := [".........", ".........", ".........", "W........", ".........", ".........", "........."]
	check(Vector2i(0, 3) in Rules.retreat_landing_tiles(rt_ice_map, rg_ranger, rt_foe, [rg_ranger, rt_foe], {}, {Vector2i(0, 3): {"turns": 3}}) and Vector2i(0, 3) not in Rules.retreat_landing_tiles(rt_ice_map, rg_ranger, rt_foe, [rg_ranger, rt_foe]), "退射落點認冰面、水面不可選")
	rg_ranger["mp"] = 300; rg_ranger["pos"] = Vector2i(1, 3)
	Rules.apply_skill(wmap2, rg_ranger, rt_foe, [rg_ranger, rt_foe], "retreat_shot", null, 0, Vector2i(0, 3))
	check(rt_foe["hp"] == 170 and rg_ranger["pos"] == Vector2i(0, 3) and rg_ranger["mp"] == 210, "退射低傷害（普通-3）後退到落點、扣MP90")
	rg_ranger["pos"] = Vector2i(1, 3); rt_foe["hp"] = 200
	var rt_bad := Rules.apply_skill(wmap2, rg_ranger, rt_foe, [rg_ranger, rt_foe], "retreat_shot", null, 0, Vector2i(2, 2))
	check(rt_bad["effects"].is_empty() and rg_ranger["mp"] == 210 and rt_foe["hp"] == 200, "退射落點未更遠離目標不合法、不扣MP")
	# 掩護／暴擊／擊殺照常退；反擊以退後位置判定（退遠避開、退近仍吃）
	var rt_coverer := a_e1.duplicate(); rt_coverer["pos"] = Vector2i(3, 2); rt_coverer["hp"] = 200
	rt_foe["covered_by"] = rt_coverer; rg_ranger["mp"] = 300
	Rules.apply_skill(wmap2, rg_ranger, rt_foe, [rg_ranger, rt_foe, rt_coverer], "retreat_shot", null, 0, Vector2i(0, 3))
	check(rt_foe["hp"] == 200 and rt_coverer["hp"] == 170 and rg_ranger["pos"] == Vector2i(0, 3), "退射掩護攔截傷害、施放者照常退")
	rt_foe["covered_by"] = null; rg_ranger["pos"] = Vector2i(1, 3); rg_ranger["mp"] = 300
	Rules.apply_skill(wmap2, rg_ranger, rt_foe, [rg_ranger, rt_foe], "retreat_shot", null, 1, Vector2i(0, 3))
	check(rt_foe["hp"] == 155, "退射暴擊傷害1.5倍（3→5）")
	rt_foe["hp"] = 30; rg_ranger["pos"] = Vector2i(1, 3); rg_ranger["mp"] = 300
	Rules.apply_skill(wmap2, rg_ranger, rt_foe, [rg_ranger, rt_foe], "retreat_shot", null, 0, Vector2i(0, 3))
	check(rt_foe["hp"] == 0 and rg_ranger["pos"] == Vector2i(0, 3), "退射擊殺目標照常退")
	var rt_counter := a_e1.duplicate(); rt_counter["pos"] = Vector2i(4, 3); rt_counter["hp"] = 200; rt_counter["passives"] = ["passive_counter"]; rt_counter["min_range"] = 1; rt_counter["max_range"] = 3
	rg_ranger["pos"] = Vector2i(2, 3); rg_ranger["hp"] = 200; rg_ranger["mp"] = 300
	Rules.apply_skill(wmap2, rg_ranger, rt_counter, [rg_ranger, rt_counter], "retreat_shot", null, 0, Vector2i(0, 3))
	check(rg_ranger["hp"] == 200, "退射退到反擊射程外避開反擊（反擊在退移動後結算）")
	rg_ranger["pos"] = Vector2i(2, 3); rg_ranger["mp"] = 300; rt_counter["hp"] = 200
	Rules.apply_skill(wmap2, rg_ranger, rt_counter, [rg_ranger, rt_counter], "retreat_shot", null, 0, Vector2i(1, 3))
	check(rg_ranger["hp"] == 179, "退射落點仍在反擊射程內照常吃反擊")

	# ---- 陷阱（遊俠4）：相鄰空格放置2回合，敵人踩上中傷害＋定身1回合；專精加強 ----
	rg_ranger["pos"] = Vector2i(1, 3); rg_ranger["hp"] = 200; rg_ranger["mp"] = 300; rg_ranger["items"] = []
	var tr_foe := a_e1.duplicate(); tr_foe["pos"] = Vector2i(2, 3); tr_foe["hp"] = 200
	var tr_tiles := Rules.trap_tiles(wmap2, rg_ranger, [rg_ranger, tr_foe], {Vector2i(1, 2): {"team": "enemy", "turns": 2, "kind": "earth"}})
	check(Vector2i(0, 3) in tr_tiles and Vector2i(1, 4) in tr_tiles and Vector2i(2, 3) not in tr_tiles and Vector2i(1, 2) not in tr_tiles and Vector2i(3, 3) not in tr_tiles, "陷阱只放相鄰空格（有單位／牆／非相鄰不可放）")
	var tr_traps: Dictionary = {}
	var tr_res := Rules.apply_skill(wmap2, rg_ranger, rg_ranger, [rg_ranger], "trap", null, 0, Vector2i(2, 3), {}, {}, {}, {}, tr_traps)
	check(tr_traps.has(Vector2i(2, 3)) and int(tr_traps[Vector2i(2, 3)]["turns"]) == 2 and int(tr_traps[Vector2i(2, 3)]["root_turns"]) == 1 and rg_ranger["mp"] == 170, "陷阱放置2回合定身1回合、扣MP130")
	check(Vector2i(2, 3) not in Rules.trap_tiles(wmap2, rg_ranger, [rg_ranger], {}, {}, tr_traps), "已有陷阱格不可重複放置")
	var tr_ally := rg_ranger.duplicate(); tr_ally["pos"] = Vector2i(2, 3); tr_ally["hp"] = 200
	check(Rules.check_trap(wmap2, tr_ally, tr_traps).is_empty() and tr_ally["hp"] == 200 and tr_traps.has(Vector2i(2, 3)), "己方踩陷阱不觸發不消耗")
	tr_foe["pos"] = Vector2i(2, 3)
	var tr_fx := Rules.check_trap(wmap2, tr_foe, tr_traps)
	check(not tr_fx.is_empty() and tr_foe["hp"] == 110 and tr_traps.is_empty() and int(tr_foe["rooted_turns"]) == 1, "敵人踩陷阱受中傷害（普通+3=9）＋定身、陷阱消耗")
	Rules.clear_root_fresh([tr_foe], "enemy")
	check(Rules.is_rooted(tr_foe) and Rules.move_range(wmap2, tr_foe, [tr_foe]).size() == 1, "定身回合移動力歸零")
	Rules.tick_rooted([tr_foe], "enemy")
	check(int(tr_foe["rooted_turns"]) == 0 and Rules.move_range(wmap2, tr_foe, [tr_foe]).size() > 1, "定身1回合後解除")
	# 專精加強：陷阱工具傷害+50%定身2；強化版+100%定身2持續3；非遊俠不加強
	var tr_tool := rg_ranger.duplicate(); tr_tool["items"] = ["trap_tool"]; tr_tool["mp"] = 300
	var tr_traps2: Dictionary = {}
	Rules.apply_skill(wmap2, tr_tool, tr_tool, [tr_tool], "trap", null, 0, Vector2i(2, 3), {}, {}, {}, {}, tr_traps2)
	var tr_victim := a_e1.duplicate(); tr_victim["pos"] = Vector2i(2, 3); tr_victim["hp"] = 300; tr_victim["max_hp"] = 300
	Rules.check_trap(wmap2, tr_victim, tr_traps2)
	check(tr_victim["hp"] == 165 and int(tr_victim["rooted_turns"]) == 2, "陷阱工具遊俠傷害+50%（9→14）、定身2回合")
	var tr_heavy := rg_ranger.duplicate(); tr_heavy["items"] = ["heavy_trap_tool"]; tr_heavy["mp"] = 300
	var tr_traps3: Dictionary = {}
	Rules.apply_skill(wmap2, tr_heavy, tr_heavy, [tr_heavy], "trap", null, 0, Vector2i(2, 3), {}, {}, {}, {}, tr_traps3)
	check(int(tr_traps3[Vector2i(2, 3)]["turns"]) == 3, "強化陷阱工具持續+1回合（3回合）")
	tr_victim["hp"] = 300; tr_victim["rooted_turns"] = 0
	Rules.check_trap(wmap2, tr_victim, tr_traps3)
	check(tr_victim["hp"] == 120 and int(tr_victim["rooted_turns"]) == 2, "強化陷阱工具傷害+100%（9→18）、定身2回合")
	var tr_non := rg_ranger.duplicate(); tr_non["job"] = "劍士"; tr_non["items"] = ["trap_tool"]
	check(Rules.trap_damage_mult(tr_non) == 1.0 and Rules.trap_root_turns(tr_non) == 1, "非專精裝陷阱工具不加強陷阱")
	var tr_traps4: Dictionary = {Vector2i(2, 3): {"team": "ally", "turns": 2, "atk": 100, "mult": 1.0, "root_turns": 1}}
	Rules.tick_traps(tr_traps4); Rules.tick_traps(tr_traps4)
	check(tr_traps4.is_empty(), "陷阱2回合後消失")
	# 位移落點觸發：擒抱投擲落上陷阱、退射落上敵方陷阱
	var tr_grappler := {"name": "狂戰", "job": "狂戰", "team": "ally", "pos": Vector2i(2, 3), "hp": 280, "max_hp": 280, "mp": 300, "max_mp": 300, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "skills": ["grapple_throw"], "slow": 0, "taunted_by": null, "covered_by": null}
	var tr_thrown := a_e1.duplicate(); tr_thrown["pos"] = Vector2i(3, 3); tr_thrown["hp"] = 300; tr_thrown["max_hp"] = 300
	var tr_traps5: Dictionary = {Vector2i(4, 3): {"team": "ally", "turns": 2, "atk": 100, "mult": 1.0, "root_turns": 1}}
	Rules.apply_skill(wmap2, tr_grappler, tr_thrown, [tr_grappler, tr_thrown], "grapple_throw", null, 0, Vector2i(4, 3), {}, {}, {}, {}, tr_traps5)
	check(tr_thrown["hp"] == 150 and tr_traps5.is_empty() and int(tr_thrown["rooted_turns"]) == 1, "擒抱投擲落點踩陷阱觸發（擒抱6＋陷阱9）")
	rg_ranger["pos"] = Vector2i(1, 3); rg_ranger["hp"] = 200; rg_ranger["mp"] = 300
	var rt_foe2 := a_e1.duplicate(); rt_foe2["pos"] = Vector2i(3, 3); rt_foe2["hp"] = 200
	var tr_traps6: Dictionary = {Vector2i(0, 3): {"team": "enemy", "turns": 2, "atk": 100, "mult": 1.0, "root_turns": 1}}
	Rules.apply_skill(wmap2, rg_ranger, rt_foe2, [rg_ranger, rt_foe2], "retreat_shot", null, 0, Vector2i(0, 3), {}, {}, {}, {}, tr_traps6)
	check(rg_ranger["hp"] == 100 and tr_traps6.is_empty() and int(rg_ranger["rooted_turns"]) == 1, "退射落點踩敵方陷阱觸發（中傷害10）")

	# 敵AI三招：標記打不到的高血目標／退射被逼近／陷阱敵人接近中打不到人
	var ai_rg := rg_ranger.duplicate(); ai_rg["team"] = "enemy"; ai_rg["pos"] = Vector2i(1, 3); ai_rg["mp"] = 300; ai_rg["skills"] = ["mark"]
	var ai_rg_mate := a_e1.duplicate(); ai_rg_mate["pos"] = Vector2i(0, 0); ai_rg_mate["hp"] = 200
	var ai_rg_hero := a_e1.duplicate(); ai_rg_hero["team"] = "ally"; ai_rg_hero["pos"] = Vector2i(5, 3); ai_rg_hero["hp"] = 200
	check(Rules.enemy_skill_decide(wmap2, ai_rg, [ai_rg, ai_rg_mate, ai_rg_hero]).get("skill", "") == "mark", "敵AI標記普通射程外的高血目標")
	ai_rg_hero["hp"] = 50
	check(Rules.enemy_skill_decide(wmap2, ai_rg, [ai_rg, ai_rg_mate, ai_rg_hero]).is_empty(), "敵AI不標記殘血可斬殺目標")
	ai_rg["skills"] = ["retreat_shot"]; ai_rg["pos"] = Vector2i(2, 3); ai_rg["hp"] = 200
	ai_rg_hero["pos"] = Vector2i(4, 3); ai_rg_hero["hp"] = 200
	var ai_rt := Rules.enemy_skill_decide(wmap2, ai_rg, [ai_rg, ai_rg_hero])
	check(ai_rt.get("skill", "") == "retreat_shot" and Rules.manhattan(ai_rt.get("target_pos", Vector2i.ZERO), ai_rg_hero["pos"]) > 2, "敵AI被近戰逼近時退射拉開距離")
	ai_rg_hero["pos"] = Vector2i(5, 3)
	check(Rules.enemy_skill_decide(wmap2, ai_rg, [ai_rg, ai_rg_hero]).is_empty(), "敵AI未被逼近不用退射")
	ai_rg["skills"] = ["trap"]; ai_rg["pos"] = Vector2i(1, 3)
	ai_rg_hero["pos"] = Vector2i(6, 3); ai_rg_hero["hp"] = 200
	var ai_tr := Rules.enemy_skill_decide(wmap2, ai_rg, [ai_rg, ai_rg_hero])
	check(ai_tr.get("skill", "") == "trap" and ai_tr.get("target_pos", Vector2i.ZERO) == Vector2i(2, 3), "敵AI打不到人、敵人接近中朝敵方向放陷阱")
	ai_rg_hero["pos"] = Vector2i(3, 3)
	check(Rules.enemy_skill_decide(wmap2, ai_rg, [ai_rg, ai_rg_hero]).is_empty(), "敵AI打得到人時不用陷阱")
	check(Data.skill_by_id("遊俠_2")["implemented"] == "mark" and Data.skill_by_id("遊俠_3")["implemented"] == "retreat_shot" and Data.skill_by_id("遊俠_4")["implemented"] == "trap", "標記／退射／陷阱已接整裝實作對照")

	# ---- 林間隱匿（遊俠5）／牽制射擊（遊俠6）----
	var fh_map := [".........", ".........", ".........", "...F.....", ".........", ".........", "........."]
	var fh_ranger := {"name": "遊俠", "job": "遊俠", "team": "ally", "pos": Vector2i(3, 3), "hp": 150, "max_hp": 200, "mp": 300, "max_mp": 300, "atk": 100, "def": 30, "move": 6, "min_range": 2, "max_range": 3, "healer": false, "passives": [], "items": [], "skills": ["forest_hide", "suppression_shot"], "slow": 0, "taunted_by": null, "covered_by": null}
	var fh_shooter := {"name": "敵射手", "job": "弓手", "team": "enemy", "pos": Vector2i(6, 3), "hp": 200, "max_hp": 200, "mp": 300, "max_mp": 300, "atk": 100, "def": 40, "move": 5, "min_range": 2, "max_range": 3, "healer": false, "passives": [], "items": [], "skills": ["mark", "pin_arrow"], "slow": 0, "taunted_by": null, "covered_by": null}
	Rules.apply_skill(fh_map, fh_ranger, fh_ranger, [fh_ranger, fh_shooter], "forest_hide", null, 0)
	check(Rules.hidden_active(fh_map, fh_ranger) and fh_ranger["mp"] == 120, "林間隱匿森林格生效、扣MP180")
	var fh_ally_shooter := fh_shooter.duplicate(); fh_ally_shooter["team"] = "ally"; fh_ally_shooter["pos"] = Vector2i(6, 3)
	var fh_enemy_hidden := fh_ranger.duplicate(); fh_enemy_hidden["team"] = "enemy"
	check(fh_enemy_hidden not in Rules.action_targets(fh_ally_shooter, [fh_ally_shooter, fh_enemy_hidden], {}, fh_map) and not Rules.can_be_targeted_by(fh_map, fh_shooter, fh_ranger), "隱匿中不可被選為普通攻擊目標")
	check(fh_ranger not in Rules.skill_targets(fh_map, fh_shooter, [fh_shooter, fh_ranger], "mark") and fh_ranger not in Rules.skill_targets(fh_map, fh_shooter, [fh_shooter, fh_ranger], "pin_arrow"), "隱匿中不可被選為單體技能目標（標記／釘足箭）")
	check(Vector2i(3, 3) not in Rules.fire_spark_tiles(fh_map, fh_shooter, [fh_shooter, fh_ranger]), "隱匿中不可點其格施放火花")
	var fh_far := fh_shooter.duplicate(); fh_far["items"] = ["far_sight_lens"]
	check(Rules.can_be_targeted_by(fh_map, fh_far, fh_ranger) and fh_ranger in Rules.skill_targets(fh_map, fh_far, [fh_far, fh_ranger], "mark"), "遠望鏡看穿隱匿可選為目標")
	var fh_healer := {"name": "治療師", "job": "治療師", "team": "ally", "pos": Vector2i(3, 1), "hp": 200, "max_hp": 200, "mp": 400, "max_mp": 400, "atk": 80, "def": 30, "move": 5, "min_range": 1, "max_range": 2, "healer": true, "passives": [], "items": [], "skills": ["minor_heal"], "slow": 0, "taunted_by": null, "covered_by": null}
	check(fh_ranger in Rules.skill_targets(fh_map, fh_healer, [fh_healer, fh_ranger], "minor_heal"), "隱匿不擋同隊治療選目標")
	# 離開森林暫時失效、回到森林恢復（解讀待確認）
	fh_ranger["pos"] = Vector2i(2, 3)
	check(Rules.is_hidden(fh_ranger) and not Rules.hidden_active(fh_map, fh_ranger) and Rules.can_be_targeted_by(fh_map, fh_shooter, fh_ranger), "離開森林隱匿暫時失效可被選")
	fh_ranger["pos"] = Vector2i(3, 3)
	check(Rules.hidden_active(fh_map, fh_ranger), "回到森林隱匿恢復生效")
	# 非傷害行動不解除；傷害技能／普通攻擊解除
	fh_ranger["mp"] = 300
	Rules.apply_skill(fh_map, fh_ranger, fh_shooter, [fh_ranger, fh_shooter], "mark", null, 0)
	check(Rules.is_hidden(fh_ranger), "標記（非傷害）不解除隱匿")
	Rules.apply_skill(fh_map, fh_ranger, fh_shooter, [fh_ranger, fh_shooter], "retreat_shot", null, 0, Vector2i(2, 3))
	check(not Rules.is_hidden(fh_ranger) and fh_ranger["pos"] == Vector2i(2, 3), "傷害技能解除隱匿（退射）")
	fh_ranger["pos"] = Vector2i(3, 3); fh_ranger["mp"] = 300; fh_shooter["hp"] = 200
	Rules.apply_skill(fh_map, fh_ranger, fh_ranger, [fh_ranger, fh_shooter], "forest_hide", null, 0)
	Rules.resolve_attack(fh_map, fh_ranger, fh_shooter, Rules.damage(fh_map, fh_ranger, fh_shooter))
	check(not Rules.is_hidden(fh_ranger), "普通攻擊解除隱匿")
	# 範圍技能仍波及＋受傷打破（爆裂箭十字）
	fh_ranger["mp"] = 300; fh_ranger["hp"] = 150
	Rules.apply_skill(fh_map, fh_ranger, fh_ranger, [fh_ranger, fh_shooter], "forest_hide", null, 0)
	var fh_blaster := fh_shooter.duplicate(); fh_blaster["pos"] = Vector2i(1, 3); fh_blaster["mp"] = 240; fh_blaster["items"] = []
	Rules.apply_skill(fh_map, fh_blaster, fh_blaster, [fh_blaster, fh_ranger], "blast_arrow", null, 0, Vector2i(3, 3))
	check(fh_ranger["hp"] < 150 and not Rules.is_hidden(fh_ranger), "範圍技能十字波及隱匿者、受傷打破隱匿")
	# 煙霧工具專精加強不限森林；非遊俠不加強
	var fh_smoke := fh_ranger.duplicate(); fh_smoke["pos"] = Vector2i(2, 3); fh_smoke["mp"] = 300; fh_smoke["hp"] = 200; fh_smoke["items"] = ["smoke_tool"]
	Rules.apply_skill(fh_map, fh_smoke, fh_smoke, [fh_smoke], "forest_hide", null, 0)
	check(Rules.hidden_active(fh_map, fh_smoke), "煙霧工具遊俠隱匿不限森林格")
	var fh_non := fh_smoke.duplicate(); fh_non["job"] = "劍士"; fh_non["mp"] = 300
	Rules.apply_skill(fh_map, fh_non, fh_non, [fh_non], "forest_hide", null, 0)
	check(Rules.is_hidden(fh_non) and not Rules.hidden_active(fh_map, fh_non), "非遊俠裝煙霧工具不加強隱匿（平地未生效）")
	# 濃霧裝置：不限森林＋被打破再觸發一次，第二次受傷正式解除
	var fh_dense := fh_ranger.duplicate(); fh_dense["pos"] = Vector2i(2, 3); fh_dense["mp"] = 300; fh_dense["hp"] = 200; fh_dense["items"] = ["dense_fog_device"]
	Rules.apply_skill(fh_map, fh_dense, fh_dense, [fh_dense], "forest_hide", null, 0)
	check(Rules.hidden_active(fh_map, fh_dense) and bool(fh_dense["hidden_retrigger"]), "濃霧裝置隱匿不限森林且可再觸發一次")
	fh_blaster["mp"] = 240; fh_blaster["pos"] = Vector2i(0, 3)
	Rules.apply_skill(fh_map, fh_blaster, fh_blaster, [fh_blaster, fh_dense], "blast_arrow", null, 0, Vector2i(2, 3))
	check(fh_dense["hp"] < 200 and Rules.is_hidden(fh_dense) and not bool(fh_dense["hidden_retrigger"]), "濃霧隱匿被波及打破後自動再隱匿一次")
	var fh_dense_hp: int = fh_dense["hp"]
	fh_blaster["mp"] = 240
	Rules.apply_skill(fh_map, fh_blaster, fh_blaster, [fh_blaster, fh_dense], "blast_arrow", null, 0, Vector2i(2, 3))
	check(fh_dense["hp"] < fh_dense_hp and not Rules.is_hidden(fh_dense), "濃霧再觸發後第二次受傷正式解除隱匿")
	# 敵AI選目標遵守隱匿：有可見目標打可見的，只剩隱匿者不攻擊
	var fh_melee := {"name": "敵近戰", "job": "劍士", "team": "enemy", "pos": Vector2i(4, 3), "hp": 200, "max_hp": 200, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "passives": [], "items": [], "skills": [], "slow": 0, "taunted_by": null, "covered_by": null}
	fh_ranger["pos"] = Vector2i(3, 3); fh_ranger["mp"] = 300; fh_ranger["hp"] = 150; fh_ranger["items"] = []
	Rules.apply_skill(fh_map, fh_ranger, fh_ranger, [fh_ranger], "forest_hide", null, 0)
	var fh_visible := fh_ranger.duplicate(); fh_visible["name"] = "可見隊友"; fh_visible["pos"] = Vector2i(5, 3); fh_visible["hidden"] = false
	check(Rules.enemy_decide(fh_map, fh_melee, [fh_melee, fh_ranger, fh_visible])["target"] == fh_visible, "敵AI普通攻擊不選隱匿目標、改打可見目標")
	check(Rules.enemy_decide(fh_map, fh_melee, [fh_melee, fh_ranger])["target"] == null, "敵AI只剩隱匿目標時不攻擊")
	# 敵AI施放隱匿：森林殘血敵接近時用；平地無專精不用；煙霧平地可用；滿血打得到人不用；已隱匿不重複
	var ai_hide := fh_ranger.duplicate(); ai_hide["team"] = "enemy"; ai_hide["pos"] = Vector2i(3, 3); ai_hide["hp"] = 100; ai_hide["mp"] = 300; ai_hide["skills"] = ["forest_hide"]; ai_hide["hidden"] = false; ai_hide["items"] = []
	var ai_hide_foe := fh_visible.duplicate(); ai_hide_foe["pos"] = Vector2i(6, 3); ai_hide_foe["hp"] = 200
	check(Rules.enemy_skill_decide(fh_map, ai_hide, [ai_hide, ai_hide_foe]).get("skill", "") == "forest_hide", "敵AI森林殘血、敵人接近時施放林間隱匿")
	ai_hide["pos"] = Vector2i(2, 3)
	check(Rules.enemy_skill_decide(fh_map, ai_hide, [ai_hide, ai_hide_foe]).is_empty(), "敵AI平地無專精加強不用林間隱匿")
	ai_hide["items"] = ["smoke_tool"]
	check(Rules.enemy_skill_decide(fh_map, ai_hide, [ai_hide, ai_hide_foe]).get("skill", "") == "forest_hide", "敵AI煙霧工具平地可用林間隱匿")
	ai_hide["pos"] = Vector2i(3, 3); ai_hide["items"] = []; ai_hide["hp"] = 200; ai_hide_foe["min_range"] = 1; ai_hide_foe["max_range"] = 1
	check(Rules.enemy_skill_decide(fh_map, ai_hide, [ai_hide, ai_hide_foe]).is_empty(), "敵AI滿血打得到人不用林間隱匿")
	ai_hide["hp"] = 100; ai_hide["hidden"] = true; ai_hide["hidden_anywhere"] = false
	check(Rules.enemy_skill_decide(fh_map, ai_hide, [ai_hide, ai_hide_foe]).is_empty(), "敵AI已隱匿不重複施放")
	# 牽制射擊：射程2-4點中心、十字低傷害＋移動-2、只傷敵人
	var sup_ranger := fh_ranger.duplicate(); sup_ranger["pos"] = Vector2i(1, 3); sup_ranger["mp"] = 300; sup_ranger["hp"] = 200; sup_ranger["hidden"] = false; sup_ranger["items"] = []
	var sup_e1 := fh_shooter.duplicate(); sup_e1["pos"] = Vector2i(4, 3); sup_e1["hp"] = 200; sup_e1["slow"] = 0; sup_e1["marked_turns"] = 0; sup_e1["marked_amount"] = 0; sup_e1["items"] = []
	var sup_e2 := fh_shooter.duplicate(); sup_e2["pos"] = Vector2i(4, 2); sup_e2["hp"] = 200; sup_e2["slow"] = 0; sup_e2["marked_turns"] = 0; sup_e2["marked_amount"] = 0
	var sup_diag := fh_shooter.duplicate(); sup_diag["pos"] = Vector2i(5, 2); sup_diag["hp"] = 200; sup_diag["slow"] = 0; sup_diag["marked_turns"] = 0; sup_diag["marked_amount"] = 0
	var sup_ally := fh_ranger.duplicate(); sup_ally["pos"] = Vector2i(4, 4); sup_ally["hp"] = 200; sup_ally["slow"] = 0; sup_ally["hidden"] = false
	var sup_tiles := Rules.skill_tiles(fh_map, sup_ranger, "suppression_shot", [sup_ranger, sup_e1, sup_e2, sup_diag, sup_ally])
	check(Vector2i(4, 3) in sup_tiles and Vector2i(2, 3) not in sup_tiles, "牽制射擊中心射程2-4、貼身1格不可選")
	check(Vector2i(1, 1) not in sup_tiles, "牽制射擊十字內無敵人的中心不可選")
	Rules.apply_skill(fh_map, sup_ranger, sup_ranger, [sup_ranger, sup_e1, sup_e2, sup_diag, sup_ally], "suppression_shot", null, 0, Vector2i(4, 3))
	check(sup_e1["hp"] == 170 and sup_e2["hp"] == 170 and int(sup_e1["slow"]) == 2 and int(sup_e2["slow"]) == 2 and sup_ranger["mp"] == 40, "牽制射擊十字低傷害（普通-3）＋移動-2、扣MP260")
	check(sup_diag["hp"] == 200 and sup_ally["hp"] == 200 and int(sup_ally["slow"]) == 0, "牽制射擊斜格不波及、隊友十字內不受傷不緩速")
	# 中心可空格；城牆阻擋中心直線、土牆不擋；鷹眼不適用
	var sup_e3 := fh_shooter.duplicate(); sup_e3["pos"] = Vector2i(5, 3); sup_e3["hp"] = 200; sup_e3["slow"] = 0; sup_e3["marked_turns"] = 0; sup_e3["marked_amount"] = 0
	sup_ranger["mp"] = 300
	check(Vector2i(4, 3) in Rules.skill_tiles(fh_map, sup_ranger, "suppression_shot", [sup_ranger, sup_e2, sup_e3]), "牽制射擊中心可為空格（十字波及敵人）")
	Rules.apply_skill(fh_map, sup_ranger, sup_ranger, [sup_ranger, sup_e2, sup_e3], "suppression_shot", null, 0, Vector2i(4, 3))
	check(sup_e3["hp"] == 170 and int(sup_e3["slow"]) == 2, "牽制射擊空格中心十字波及結算")
	var sup_city := {Vector2i(3, 3): {"team": "enemy", "turns": 2, "kind": "city"}}
	var sup_earth := {Vector2i(3, 3): {"team": "enemy", "turns": 2, "kind": "earth"}}
	check(Vector2i(4, 3) not in Rules.skill_tiles(fh_map, sup_ranger, "suppression_shot", [sup_ranger, sup_e1], sup_city) and Vector2i(4, 3) in Rules.skill_tiles(fh_map, sup_ranger, "suppression_shot", [sup_ranger, sup_e1], sup_earth), "牽制射擊中心直線被城牆阻擋不可選、土牆不擋")
	var sup_eagle := sup_ranger.duplicate(); sup_eagle["items"] = ["eagle_eye_lens"]
	var sup_far := fh_shooter.duplicate(); sup_far["pos"] = Vector2i(6, 3); sup_far["hp"] = 200
	check(Vector2i(6, 3) not in Rules.skill_tiles(fh_map, sup_eagle, "suppression_shot", [sup_eagle, sup_far]) and Vector2i(2, 3) not in Rules.skill_tiles(fh_map, sup_eagle, "suppression_shot", [sup_eagle, sup_e1]), "鷹眼透鏡不適用牽制射擊（非單體，射程仍2-4）")
	sup_ranger["mp"] = 300
	var sup_bad := Rules.apply_skill(fh_map, sup_ranger, sup_ranger, [sup_ranger, sup_e1], "suppression_shot", null, 0, Vector2i(2, 3))
	check(sup_bad["effects"].is_empty() and sup_ranger["mp"] == 300, "牽制射擊射程下限外中心不合法、不扣MP")
	# 掩護攔截：傷害在掩護者、緩速在原目標
	var sup_coverer := fh_shooter.duplicate(); sup_coverer["pos"] = Vector2i(4, 2); sup_coverer["hp"] = 200; sup_coverer["slow"] = 0; sup_coverer["marked_turns"] = 0; sup_coverer["marked_amount"] = 0
	var sup_covered := fh_shooter.duplicate(); sup_covered["pos"] = Vector2i(4, 3); sup_covered["hp"] = 200; sup_covered["slow"] = 0; sup_covered["marked_turns"] = 0; sup_covered["marked_amount"] = 0; sup_covered["covered_by"] = sup_coverer
	sup_ranger["mp"] = 300
	Rules.apply_skill(fh_map, sup_ranger, sup_ranger, [sup_ranger, sup_covered, sup_coverer], "suppression_shot", null, 0, Vector2i(4, 3))
	check(sup_covered["hp"] == 200 and int(sup_covered["slow"]) == 2 and sup_coverer["hp"] == 140, "牽制射擊掩護攔截傷害、緩速仍作用原目標")
	# 牽制十字波及隱匿者並打破
	var sup_hidden := fh_ranger.duplicate(); sup_hidden["team"] = "enemy"; sup_hidden["pos"] = Vector2i(3, 3); sup_hidden["hp"] = 200; sup_hidden["slow"] = 0; sup_hidden["mp"] = 300; sup_hidden["items"] = []
	Rules.apply_skill(fh_map, sup_hidden, sup_hidden, [sup_hidden], "forest_hide", null, 0)
	sup_ranger["mp"] = 300
	Rules.apply_skill(fh_map, sup_ranger, sup_ranger, [sup_ranger, sup_hidden], "suppression_shot", null, 0, Vector2i(3, 3))
	check(sup_hidden["hp"] < 200 and int(sup_hidden["slow"]) == 2 and not Rules.is_hidden(sup_hidden), "牽制射擊十字波及隱匿者、緩速並打破隱匿")
	# 敵AI牽制：十字波及兩名選最高收益中心；單名不斬殺不用；射程外斬殺用
	var ai_sup := sup_ranger.duplicate(); ai_sup["team"] = "enemy"; ai_sup["pos"] = Vector2i(1, 3); ai_sup["mp"] = 300; ai_sup["skills"] = ["suppression_shot"]; ai_sup["items"] = []
	var ai_sup_h1 := fh_visible.duplicate(); ai_sup_h1["pos"] = Vector2i(4, 3); ai_sup_h1["hp"] = 200; ai_sup_h1["slow"] = 0; ai_sup_h1["hidden"] = false
	var ai_sup_h2 := fh_visible.duplicate(); ai_sup_h2["pos"] = Vector2i(4, 4); ai_sup_h2["hp"] = 200; ai_sup_h2["slow"] = 0; ai_sup_h2["hidden"] = false
	var ai_sup_decide := Rules.enemy_skill_decide(fh_map, ai_sup, [ai_sup, ai_sup_h1, ai_sup_h2])
	check(ai_sup_decide.get("skill", "") == "suppression_shot" and ai_sup_decide.get("target_pos", Vector2i.ZERO) == Vector2i(4, 3), "敵AI牽制射擊選十字波及兩名的中心")
	check(Rules.enemy_skill_decide(fh_map, ai_sup, [ai_sup, ai_sup_h1]).is_empty(), "敵AI牽制射擊只波及一名且不斬殺不用")
	ai_sup_h1["pos"] = Vector2i(5, 3); ai_sup_h1["hp"] = 30
	check(Rules.enemy_skill_decide(fh_map, ai_sup, [ai_sup, ai_sup_h1]).get("skill", "") == "suppression_shot", "敵AI牽制射擊斬殺普通射程外殘血敵人")
	check(Data.skill_by_id("遊俠_5")["implemented"] == "forest_hide" and Data.skill_by_id("遊俠_6")["implemented"] == "suppression_shot", "林間隱匿／牽制射擊已接整裝實作對照")

	# ---- 淨化（治療師2）／庇護（治療師4）----
	var ps_map := [".........", ".........", ".........", ".........", ".........", ".........", "........."]
	var ps_healer := {"name": "希雅", "job": "治療師", "team": "ally", "pos": Vector2i(2, 3), "hp": 200, "max_hp": 200, "mp": 400, "max_mp": 400, "atk": 80, "def": 30, "move": 5, "min_range": 1, "max_range": 2, "healer": true, "passives": [], "items": [], "skills": ["purify", "sanctuary", "heal", "cross_heal"], "slow": 0, "taunted_by": null, "covered_by": null}
	var ps_ally := {"name": "隊友", "job": "劍士", "team": "ally", "pos": Vector2i(3, 3), "hp": 200, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "passives": [], "items": [], "skills": [], "slow": 0, "taunted_by": null, "covered_by": null}
	var ps_foe := {"name": "敵", "job": "劍士", "team": "enemy", "pos": Vector2i(4, 3), "hp": 200, "max_hp": 200, "mp": 300, "max_mp": 300, "atk": 110, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "passives": [], "items": [], "skills": [], "slow": 0, "taunted_by": null, "covered_by": null}
	# 淨化範圍0-2含自己；目標須有負面狀態、只選隊友
	var ps_tiles := Rules.skill_tiles(ps_map, ps_healer, "purify")
	check(Vector2i(2, 3) in ps_tiles and Vector2i(4, 3) in ps_tiles and Vector2i(5, 3) not in ps_tiles, "淨化射程0-2含自身格")
	ps_ally["slow"] = 2
	ps_foe["slow"] = 2
	var ps_far := ps_ally.duplicate(); ps_far["pos"] = Vector2i(6, 3)
	check(ps_ally in Rules.skill_targets(ps_map, ps_healer, [ps_healer, ps_ally, ps_foe, ps_far], "purify") and ps_healer not in Rules.skill_targets(ps_map, ps_healer, [ps_healer, ps_ally], "purify") and ps_foe not in Rules.skill_targets(ps_map, ps_healer, [ps_healer, ps_foe], "purify") and ps_far not in Rules.skill_targets(ps_map, ps_healer, [ps_healer, ps_far], "purify"), "淨化只選射程內有負面狀態的隊友（無負面／敵方／射程外不可選）")
	ps_healer["slow"] = 2
	check(ps_healer in Rules.skill_targets(ps_map, ps_healer, [ps_healer, ps_ally], "purify"), "淨化可對自己施放")
	ps_healer["slow"] = 0
	# 解除順序：定身＞緩速＞破甲＞標記＞挑釁，一次一個
	ps_ally["rooted_turns"] = 1; ps_ally["rooted_fresh"] = true
	Rules.apply_def_down(ps_ally)
	Rules.apply_mark(ps_ally, "enemy")
	ps_ally["taunted_by"] = ps_foe
	Rules.apply_skill(ps_map, ps_healer, ps_ally, [ps_healer, ps_ally, ps_foe], "purify", null, 0)
	check(int(ps_ally["rooted_turns"]) == 0 and int(ps_ally["slow"]) == 2 and Rules.is_def_down(ps_ally) and Rules.is_marked(ps_ally) and ps_ally["taunted_by"] == ps_foe and ps_healer["mp"] == 330, "淨化先解除定身、其餘負面保留、扣MP70")
	check(Rules.cleanse_negative(ps_ally, 1) == ["緩速"] and Rules.cleanse_negative(ps_ally, 1) == ["破甲"] and Rules.cleanse_negative(ps_ally, 1) == ["標記"] and Rules.cleanse_negative(ps_ally, 1) == ["挑釁"] and not Rules.has_negative(ps_ally), "淨化順序緩速＞破甲＞標記＞挑釁")
	# 正面狀態不解除
	ps_ally["slow"] = 2; ps_ally["immovable_turns"] = 2; ps_ally["blood_rage_turns"] = 2; ps_ally["stance"] = true; ps_ally["hidden"] = true; ps_ally["shield_turns"] = 2; ps_ally["covered_by"] = ps_healer
	Rules.apply_skill(ps_map, ps_healer, ps_ally, [ps_healer, ps_ally], "purify", null, 0)
	check(int(ps_ally["slow"]) == 0 and int(ps_ally["immovable_turns"]) == 2 and int(ps_ally["blood_rage_turns"]) == 2 and bool(ps_ally["stance"]) and bool(ps_ally["hidden"]) and int(ps_ally["shield_turns"]) == 2 and ps_ally["covered_by"] == ps_healer, "淨化不解除不動如山／血怒／守勢／隱匿／護盾／被掩護")
	ps_ally["immovable_turns"] = 0; ps_ally["blood_rage_turns"] = 0; ps_ally["stance"] = false; ps_ally["hidden"] = false; ps_ally["shield_turns"] = 0; ps_ally["covered_by"] = null
	var ps_mp_before: int = ps_healer["mp"]
	check(Rules.apply_skill(ps_map, ps_healer, ps_ally, [ps_healer, ps_ally], "purify", null, 0)["effects"].is_empty() and ps_healer["mp"] == ps_mp_before, "淨化無負面目標不合法、不扣MP")
	# 淨化符：淨化額外解除一個；治療／範圍治療附加解除一個
	ps_healer["items"] = ["purify_talisman"]
	ps_ally["slow"] = 2; ps_ally["rooted_turns"] = 1
	Rules.apply_skill(ps_map, ps_healer, ps_ally, [ps_healer, ps_ally], "purify", null, 0)
	check(int(ps_ally["rooted_turns"]) == 0 and int(ps_ally["slow"]) == 0, "淨化符使淨化額外解除一個負面狀態")
	ps_ally["hp"] = 100; ps_ally["slow"] = 2
	Rules.apply_skill(ps_map, ps_healer, ps_ally, [ps_healer, ps_ally], "heal", null, 0)
	check(ps_ally["hp"] > 100 and int(ps_ally["slow"]) == 0, "淨化符治療時附加解除一個負面狀態")
	ps_healer["pos"] = Vector2i(3, 3); ps_healer["mp"] = 400; ps_ally["pos"] = Vector2i(4, 3); ps_ally["hp"] = 100; ps_ally["slow"] = 2
	var ps_ally2 := ps_ally.duplicate(); ps_ally2["pos"] = Vector2i(3, 4); ps_ally2["hp"] = 100; ps_ally2["slow"] = 0; ps_ally2["rooted_turns"] = 1
	Rules.apply_skill(ps_map, ps_healer, ps_healer, [ps_healer, ps_ally, ps_ally2], "cross_heal", null, 0, ps_healer["pos"])
	check(int(ps_ally["slow"]) == 0 and int(ps_ally2["rooted_turns"]) == 0, "淨化符範圍治療每名受治療者附加解除一個")
	ps_healer["items"] = []; ps_healer["pos"] = Vector2i(2, 3); ps_ally["pos"] = Vector2i(3, 3); ps_ally["hp"] = 100; ps_ally["slow"] = 2
	Rules.apply_skill(ps_map, ps_healer, ps_ally, [ps_healer, ps_ally], "heal", null, 0)
	check(int(ps_ally["slow"]) == 2, "無淨化符治療不解除負面狀態")
	ps_ally["slow"] = 0; ps_ally["hp"] = 200
	# 庇護：射程0-2含自己、已有護盾不可重複、扣MP170、2回合到期
	ps_healer["mp"] = 400
	check(ps_ally in Rules.skill_targets(ps_map, ps_healer, [ps_healer, ps_ally, ps_foe], "sanctuary") and ps_healer in Rules.skill_targets(ps_map, ps_healer, [ps_healer, ps_ally], "sanctuary") and ps_foe not in Rules.skill_targets(ps_map, ps_healer, [ps_healer, ps_foe], "sanctuary"), "庇護選射程內隊友含自己、不選敵方")
	Rules.apply_skill(ps_map, ps_healer, ps_ally, [ps_healer, ps_ally], "sanctuary", null, 0)
	check(Rules.has_shield(ps_ally) and int(ps_ally["shield_turns"]) == 2 and ps_healer["mp"] == 230, "庇護給護盾2回合、扣MP170")
	check(ps_ally not in Rules.skill_targets(ps_map, ps_healer, [ps_healer, ps_ally], "sanctuary") and Rules.apply_skill(ps_map, ps_healer, ps_ally, [ps_healer, ps_ally], "sanctuary", null, 0)["effects"].is_empty() and ps_healer["mp"] == 230, "已有護盾不可重複庇護、不扣MP")
	Rules.tick_statuses([ps_ally])
	check(Rules.has_shield(ps_ally) and int(ps_ally["shield_turns"]) == 1, "護盾剩1回合仍在")
	Rules.tick_statuses([ps_ally])
	check(not Rules.has_shield(ps_ally), "護盾2回合到期消失")
	# 普通攻擊＋暴擊整次吸收；吸收後下一擊照常傷害
	ps_ally["shield_turns"] = 2; ps_ally["hp"] = 200
	Rules.resolve_attack(ps_map, ps_foe, ps_ally, 150, null, true)
	check(ps_ally["hp"] == 200 and not Rules.has_shield(ps_ally), "護盾吸收暴擊整次傷害")
	Rules.resolve_attack(ps_map, ps_foe, ps_ally, 50, null, false)
	check(ps_ally["hp"] == 150, "護盾吸收後消失、下一擊照常傷害")
	# 掩護攔截先轉移：吃掩護者護盾、原目標護盾保留
	var ps_coverer := ps_ally.duplicate(); ps_coverer["pos"] = Vector2i(3, 2); ps_coverer["hp"] = 200; ps_coverer["shield_turns"] = 2
	ps_ally["hp"] = 200; ps_ally["shield_turns"] = 2; ps_ally["covered_by"] = ps_coverer
	Rules.resolve_attack(ps_map, ps_foe, ps_ally, 9, null, false)
	check(ps_coverer["hp"] == 200 and not Rules.has_shield(ps_coverer) and Rules.has_shield(ps_ally) and ps_ally["covered_by"] == null, "掩護攔截傷害吃掩護者護盾、原目標護盾保留")
	ps_ally["shield_turns"] = 0
	# 標記加成／不敗旗幟先結算、護盾吸收最終傷害
	Rules.apply_mark(ps_ally, "enemy"); ps_ally["items"] = ["undefeated_banner"]; ps_ally["shield_turns"] = 2; ps_ally["hp"] = 200
	var ps_banner_dmg := Rules.damage(ps_map, ps_foe, ps_ally)
	Rules.resolve_attack(ps_map, ps_foe, ps_ally, ps_banner_dmg, null, false)
	check(ps_ally["hp"] == 200 and not Rules.has_shield(ps_ally), "護盾吸收標記加成與不敗旗幟結算後的最終傷害")
	ps_ally["items"] = []; ps_ally["marked_turns"] = 0; ps_ally["marked_amount"] = 0
	# 被吸收仍反擊＋荊棘；反擊被攻擊者護盾吸收、荊棘為另一次傷害照常打
	ps_ally["stance"] = true; ps_ally["items"] = ["thorn_armor"]; ps_ally["shield_turns"] = 2; ps_ally["hp"] = 200
	ps_foe["hp"] = 200; ps_foe["shield_turns"] = 2
	Rules.resolve_attack(ps_map, ps_foe, ps_ally, 8, null, false)
	check(ps_ally["hp"] == 200 and not Rules.has_shield(ps_ally) and not Rules.has_shield(ps_foe) and ps_foe["hp"] == 150, "護盾吸收後仍反擊（被攻擊者護盾吸收）＋荊棘反傷照常")
	ps_ally["stance"] = false; ps_ally["items"] = []
	# 技能範圍：護盾者吸收、其他人照常；連擊第一擊吸收第二擊傷害
	var ps_ber := ps_foe.duplicate(); ps_ber["pos"] = Vector2i(4, 3); ps_ber["hp"] = 280; ps_ber["max_hp"] = 280; ps_ber["mp"] = 240; ps_ber["shield_turns"] = 0
	ps_ally["pos"] = Vector2i(3, 3); ps_ally["hp"] = 200; ps_ally["shield_turns"] = 2
	var ps_foe2 := ps_foe.duplicate(); ps_foe2["pos"] = Vector2i(5, 3); ps_foe2["hp"] = 200; ps_foe2["shield_turns"] = 0
	Rules.apply_skill(ps_map, ps_ber, ps_ber, [ps_ber, ps_ally, ps_foe2], "whirlwind", null, 0)
	check(ps_ally["hp"] == 200 and ps_foe2["hp"] < 200, "旋風斬護盾者吸收、其他單位照常受傷")
	ps_ally["team"] = "enemy"; ps_ally["shield_turns"] = 2; ps_ally["hp"] = 200
	var ps_sword := ps_foe.duplicate(); ps_sword["team"] = "ally"; ps_sword["pos"] = Vector2i(4, 3); ps_sword["hp"] = 260; ps_sword["max_hp"] = 260; ps_sword["mp"] = 300; ps_sword["shield_turns"] = 0
	Rules.apply_skill(ps_map, ps_sword, ps_ally, [ps_sword, ps_ally], "gale_combo", null, 0, ps_ally["pos"])
	check(ps_ally["hp"] == 200 - Rules.skill_damage(ps_map, ps_sword, ps_ally, "gale_combo"), "疾風連斬第一擊被護盾吸收、第二擊照常傷害")
	ps_ally["team"] = "ally"
	# 附加效果照常：釘足箭緩速、盾擊擊退（傷害被吸收）
	ps_ally["team"] = "enemy"; ps_ally["pos"] = Vector2i(5, 3); ps_ally["hp"] = 200; ps_ally["slow"] = 0; ps_ally["shield_turns"] = 2
	var ps_archer := ps_foe.duplicate(); ps_archer["team"] = "ally"; ps_archer["pos"] = Vector2i(2, 3); ps_archer["mp"] = 240; ps_archer["min_range"] = 2; ps_archer["max_range"] = 3; ps_archer["shield_turns"] = 0
	Rules.apply_skill(ps_map, ps_archer, ps_ally, [ps_archer, ps_ally], "pin_arrow", null, 0)
	check(ps_ally["hp"] == 200 and int(ps_ally["slow"]) == 2, "釘足箭傷害被護盾吸收、緩速照常作用")
	ps_ally["slow"] = 0; ps_ally["pos"] = Vector2i(3, 3); ps_ally["shield_turns"] = 2
	var ps_tank := ps_foe.duplicate(); ps_tank["team"] = "ally"; ps_tank["pos"] = Vector2i(2, 3); ps_tank["mp"] = 240; ps_tank["shield_turns"] = 0
	Rules.apply_skill(ps_map, ps_tank, ps_ally, [ps_tank, ps_ally], "shield_bash", null, 0)
	check(ps_ally["hp"] == 200 and ps_ally["pos"] == Vector2i(4, 3), "盾擊傷害被護盾吸收、擊退照常")
	ps_ally["team"] = "ally"; ps_ally["pos"] = Vector2i(3, 3)
	# 陷阱：傷害吸收、定身照常
	ps_ally["hp"] = 200; ps_ally["shield_turns"] = 2; ps_ally["rooted_turns"] = 0
	var ps_traps := {Vector2i(3, 3): {"team": "enemy", "turns": 2, "atk": 100, "mult": 1.0, "root_turns": 1}}
	Rules.check_trap(ps_map, ps_ally, ps_traps)
	check(ps_ally["hp"] == 200 and int(ps_ally["rooted_turns"]) == 1 and ps_traps.is_empty(), "陷阱傷害被護盾吸收、定身照常、陷阱消耗")
	ps_ally["rooted_turns"] = 0
	# 燃燒 tick：吸收該回合、下一回合照常燒
	ps_ally["shield_turns"] = 2; ps_ally["hp"] = 200
	var ps_burn := Rules.tick_burning([ps_ally], {Vector2i(3, 3): {"turns": 3, "stacks": 1}})
	check(ps_ally["hp"] == 200 and not Rules.has_shield(ps_ally), "護盾吸收燃燒 tick 傷害")
	Rules.tick_burning([ps_ally], ps_burn["burning"])
	check(ps_ally["hp"] == 170, "燃燒下一回合照常傷害")
	# 捨身反傷被自己護盾吸收
	ps_ber["team"] = "ally"; ps_ber["pos"] = Vector2i(2, 3); ps_ber["hp"] = 280; ps_ber["mp"] = 240; ps_ber["shield_turns"] = 2
	ps_foe["pos"] = Vector2i(3, 3); ps_foe["hp"] = 200; ps_foe["shield_turns"] = 0
	Rules.apply_skill(ps_map, ps_ber, ps_foe, [ps_ber, ps_foe], "reckless_strike", null, 0)
	check(ps_ber["hp"] == 280 and not Rules.has_shield(ps_ber) and ps_foe["hp"] < 200, "捨身擊反傷被自己護盾吸收")
	# 修羅場 HP降至1非傷害：自己護盾不消耗；十字內護盾者吸收
	ps_ber["hp"] = 280; ps_ber["mp"] = 400; ps_ber["shield_turns"] = 2
	ps_foe["pos"] = Vector2i(4, 3); ps_foe["hp"] = 200; ps_foe["shield_turns"] = 2
	Rules.apply_skill(ps_map, ps_ber, ps_ber, [ps_ber, ps_foe], "asura_field", null, 0)
	check(ps_ber["hp"] == 1 and Rules.has_shield(ps_ber) and ps_foe["hp"] == 200 and not Rules.has_shield(ps_foe), "修羅場降至1不消耗自己護盾、十字內護盾吸收傷害")
	# 隱匿被範圍波及但傷害吸收：隱匿不打破（緩速照常）
	var ps_hidden := ps_ally.duplicate(); ps_hidden["team"] = "enemy"; ps_hidden["pos"] = Vector2i(5, 3); ps_hidden["hp"] = 200; ps_hidden["slow"] = 0; ps_hidden["shield_turns"] = 2; ps_hidden["hidden"] = true; ps_hidden["hidden_anywhere"] = true; ps_hidden["hidden_retrigger"] = false
	var ps_ranger := ps_foe.duplicate(); ps_ranger["team"] = "ally"; ps_ranger["pos"] = Vector2i(2, 3); ps_ranger["mp"] = 300; ps_ranger["shield_turns"] = 0
	Rules.apply_skill(ps_map, ps_ranger, ps_ranger, [ps_ranger, ps_hidden], "suppression_shot", null, 0, Vector2i(5, 3))
	check(ps_hidden["hp"] == 200 and Rules.is_hidden(ps_hidden) and int(ps_hidden["slow"]) == 2, "牽制波及隱匿者傷害被護盾吸收、隱匿不打破、緩速照常")
	# 敵AI：淨化有負面隊友（定身優先）、無負面不用
	var ps_ai_healer := ps_healer.duplicate(); ps_ai_healer["team"] = "enemy"; ps_ai_healer["pos"] = Vector2i(6, 3); ps_ai_healer["mp"] = 400; ps_ai_healer["items"] = []; ps_ai_healer["skills"] = ["purify", "sanctuary"]; ps_ai_healer["shield_turns"] = 0
	var ps_ai_ally := ps_ally.duplicate(); ps_ai_ally["team"] = "enemy"; ps_ai_ally["pos"] = Vector2i(5, 3); ps_ai_ally["hp"] = 200; ps_ai_ally["max_hp"] = 260; ps_ai_ally["slow"] = 2; ps_ai_ally["rooted_turns"] = 0; ps_ai_ally["shield_turns"] = 0
	var ps_ai_ally2 := ps_ally.duplicate(); ps_ai_ally2["team"] = "enemy"; ps_ai_ally2["pos"] = Vector2i(6, 4); ps_ai_ally2["hp"] = 260; ps_ai_ally2["slow"] = 0; ps_ai_ally2["rooted_turns"] = 1; ps_ai_ally2["shield_turns"] = 0
	var ps_ai_foe := ps_foe.duplicate(); ps_ai_foe["team"] = "ally"; ps_ai_foe["pos"] = Vector2i(0, 3); ps_ai_foe["hp"] = 200; ps_ai_foe["shield_turns"] = 0
	var ps_ai_decide := Rules.enemy_skill_decide(ps_map, ps_ai_healer, [ps_ai_healer, ps_ai_ally, ps_ai_ally2, ps_ai_foe])
	check(ps_ai_decide.get("skill", "") == "purify" and ps_ai_decide.get("target", {}) == ps_ai_ally2, "敵AI治療師優先淨化定身隊友")
	ps_ai_ally["slow"] = 0; ps_ai_ally2["rooted_turns"] = 0
	check(Rules.enemy_skill_decide(ps_map, ps_ai_healer, [ps_ai_healer, ps_ai_ally, ps_ai_ally2, ps_ai_foe]).is_empty(), "敵AI隊友無負面且滿血不用淨化／庇護")
	# 敵AI庇護：殘血隊友敵人接近時上護盾；已有護盾不重複
	ps_ai_ally["hp"] = 80; ps_ai_foe["pos"] = Vector2i(2, 3)
	ps_ai_decide = Rules.enemy_skill_decide(ps_map, ps_ai_healer, [ps_ai_healer, ps_ai_ally, ps_ai_ally2, ps_ai_foe])
	check(ps_ai_decide.get("skill", "") == "sanctuary" and ps_ai_decide.get("target", {}) == ps_ai_ally, "敵AI治療師對殘血被逼近隊友上庇護")
	ps_ai_ally["shield_turns"] = 2
	check(Rules.enemy_skill_decide(ps_map, ps_ai_healer, [ps_ai_healer, ps_ai_ally, ps_ai_ally2, ps_ai_foe]).is_empty(), "敵AI不對已有護盾隊友重複庇護")
	# 敵AI無想劍不對護盾目標浪費斬殺
	var ps_ai_sword := ps_foe.duplicate(); ps_ai_sword["team"] = "enemy"; ps_ai_sword["pos"] = Vector2i(4, 3); ps_ai_sword["mp"] = 400; ps_ai_sword["skills"] = ["musou_blade"]; ps_ai_sword["shield_turns"] = 0
	var ps_ai_victim := ps_ally.duplicate(); ps_ai_victim["team"] = "ally"; ps_ai_victim["pos"] = Vector2i(3, 3); ps_ai_victim["hp"] = 100; ps_ai_victim["shield_turns"] = 2; ps_ai_victim["covered_by"] = null
	check(Rules.enemy_skill_decide(ps_map, ps_ai_sword, [ps_ai_sword, ps_ai_victim]).is_empty(), "敵AI無想劍不對護盾目標施放（吸收斬殺）")
	ps_ai_victim["shield_turns"] = 0
	check(Rules.enemy_skill_decide(ps_map, ps_ai_sword, [ps_ai_sword, ps_ai_victim]).get("skill", "") == "musou_blade", "敵AI無想劍對無護盾斬殺目標施放")
	check(Data.skill_by_id("治療師_2")["implemented"] == "purify" and Data.skill_by_id("治療師_4")["implemented"] == "sanctuary", "淨化／庇護已接整裝實作對照")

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
	var eagle_unit := {"name": "米菈", "team": "ally", "pos": Vector2i(2, 2), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 30, "move": 5, "min_range": 1, "max_range": 4, "passives": [], "items": ["eagle_eye_lens"], "slow": 0, "taunted_by": null}
	check(Vector2i(3, 2) in Rules.skill_tiles([".......",".......",".......",".......","......."], eagle_unit, "pin_arrow") and Vector2i(6, 2) in Rules.skill_tiles([".......",".......",".......",".......","......."], eagle_unit, "pin_arrow"), "鷹眼透鏡單體技能射程同步（釘足箭1-4）")
	var fire_m := Data.make_member({"name": "火力員", "branch": "遠攻", "job": "元素法師", "bg": ""})
	fire_m["items"] = ["apprentice_staff", "cloth"]
	var fire_base: int = Data.member_stats(fire_m)["atk"]
	fire_m["items"].append("strongest_firepower")
	check(Data.member_stats(fire_m)["atk"] == fire_base * 2, "最強火力攻擊加倍")
	var fire_healer := {"name": "希雅", "team": "ally", "pos": Vector2i(0, 0), "hp": 100, "max_hp": 200, "atk": 160, "def": 30, "passives": [], "items": ["strongest_firepower"]}
	check(Rules.heal_amount(fire_healer) == 140, "最強火力不加倍治療量")
	# 不敗旗幟減傷30%（普通傷害/技能/燃燒）
	var banner_def := {"name": "旗手", "team": "enemy", "pos": Vector2i(3, 2), "hp": 340, "max_hp": 340, "atk": 90, "def": 40, "move": 4, "min_range": 1, "max_range": 1, "passives": [], "items": ["undefeated_banner"], "passives_x": []}
	check(Rules.damage(cmap, c_atk, banner_def) == 49, "不敗旗幟傷害減輕30%（7→5）")
	check(Rules.reduce_damage(banner_def, 100) == 70 and Rules.reduce_damage(c_tank, 100) == 100, "不敗旗幟固定傷害同樣減輕")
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

	# 突刺只打選定方向（舊實作四方向全打已修正）；範圍治療中心驗證與AI
	var fx_map := [".......", ".......", ".......", ".......", "......."]
	var fx_caster := {"name": "劍", "team": "ally", "pos": Vector2i(3, 2), "hp": 260, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "passives": [], "items": [], "skills": ["thrust"], "slow": 0, "taunted_by": null, "covered_by": null}
	var fx_east := fx_caster.duplicate(); fx_east["name"] = "東敵"; fx_east["team"] = "enemy"; fx_east["pos"] = Vector2i(4, 2); fx_east["hp"] = 200; fx_east["max_hp"] = 200
	var fx_north := fx_caster.duplicate(); fx_north["name"] = "北敵"; fx_north["team"] = "enemy"; fx_north["pos"] = Vector2i(3, 1); fx_north["hp"] = 200; fx_north["max_hp"] = 200
	var fx_units := [fx_caster, fx_east, fx_north]
	check(Rules.thrust_preview_tiles(fx_map, fx_caster, Vector2i(4, 2)) == [Vector2i(4, 2), Vector2i(5, 2)], "突刺hover預覽只亮該方向2格")
	Rules.apply_skill(fx_map, fx_caster, fx_caster, fx_units, "thrust", null, 0, Vector2i(4, 2))
	check(fx_east["hp"] < 200 and fx_north["hp"] == 200, "突刺只打選定方向、不打其他方向")
	var fx_healer := {"name": "治", "team": "enemy", "pos": Vector2i(1, 2), "hp": 200, "max_hp": 200, "mp": 400, "max_mp": 400, "atk": 80, "def": 30, "move": 5, "min_range": 1, "max_range": 2, "healer": true, "passives": [], "items": [], "skills": ["cross_heal"], "slow": 0, "taunted_by": null, "covered_by": null}
	var fx_a1 := fx_healer.duplicate(); fx_a1["name"] = "傷1"; fx_a1["pos"] = Vector2i(3, 2); fx_a1["hp"] = 80; fx_a1["skills"] = []
	var fx_a2 := fx_healer.duplicate(); fx_a2["name"] = "傷2"; fx_a2["pos"] = Vector2i(3, 3); fx_a2["hp"] = 90; fx_a2["skills"] = []
	var fx_decision := Rules.enemy_skill_decide(fx_map, fx_healer, [fx_healer, fx_a1, fx_a2])
	check(String(fx_decision.get("skill", "")) == "cross_heal" and fx_decision.get("target_pos", Vector2i(-1, -1)) == Vector2i(3, 2), "敵AI範圍治療選十字回復最高中心")
	check(Rules.apply_skill(fx_map, fx_healer, fx_healer, [fx_healer, fx_a1, fx_a2], "cross_heal", null, 0, Vector2i(6, 4))["effects"].is_empty() and fx_healer["mp"] == 400, "範圍治療中心超出射程不合法、不扣MP")

	# ---- 鼓舞（祝福者1）／疾風祝福（祝福者2）／鐵壁祝福（祝福者3）----
	var bf_map := [".........", ".........", ".........", ".........", "........."]
	var bf_caster := {"name": "奧托", "job": "祝福者", "team": "ally", "pos": Vector2i(2, 2), "hp": 200, "max_hp": 200, "mp": 360, "max_mp": 360, "atk": 70, "def": 30, "move": 5, "min_range": 1, "max_range": 2, "healer": false, "passives": [], "items": [], "skills": ["inspire", "swift_blessing", "aegis_blessing"], "slow": 0, "taunted_by": null, "covered_by": null}
	var bf_ally := {"name": "洛恩", "job": "劍士", "team": "ally", "pos": Vector2i(3, 2), "hp": 260, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 4, "min_range": 1, "max_range": 1, "healer": false, "passives": [], "items": [], "skills": [], "slow": 0, "taunted_by": null, "covered_by": null}
	var bf_foe := {"name": "敵", "job": "劍士", "team": "enemy", "pos": Vector2i(4, 2), "hp": 300, "max_hp": 300, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "passives": [], "items": [], "skills": [], "slow": 0, "taunted_by": null, "covered_by": null}
	var bf_far := bf_ally.duplicate(); bf_far["name"] = "遠隊友"; bf_far["pos"] = Vector2i(6, 2)
	var bf_units := [bf_caster, bf_ally, bf_foe, bf_far]
	# 射程0-2含自己、只選隊友
	check(bf_ally in Rules.skill_targets(bf_map, bf_caster, bf_units, "inspire") and bf_caster in Rules.skill_targets(bf_map, bf_caster, bf_units, "inspire") and bf_foe not in Rules.skill_targets(bf_map, bf_caster, bf_units, "inspire") and bf_far not in Rules.skill_targets(bf_map, bf_caster, bf_units, "inspire"), "鼓舞射程0-2只選隊友（含自己）")
	check(Vector2i(2, 2) in Rules.skill_tiles(bf_map, bf_caster, "swift_blessing") and Vector2i(4, 2) in Rules.skill_tiles(bf_map, bf_caster, "aegis_blessing") and Vector2i(5, 2) not in Rules.skill_tiles(bf_map, bf_caster, "inspire"), "祝福三招範圍格0-2")
	# 鼓舞：攻擊+3（普通傷害11-5=6→9）、扣MP50、2回合
	check(Rules.damage(bf_map, bf_ally, bf_foe) == 60, "鼓舞前普通傷害6")
	Rules.apply_skill(bf_map, bf_caster, bf_ally, bf_units, "inspire", null, 0)
	check(Rules.buff_amount(bf_ally, "atk") == 30 and int(bf_ally["atk_up_turns"]) == 2 and bf_caster["mp"] == 315, "鼓舞攻擊+30持續2回合、扣MP45")
	check(Rules.damage(bf_map, bf_ally, bf_foe) == 90 and Rules.attack_total(bf_map, bf_ally) == 140, "鼓舞後傷害+3")
	# 重複施加只刷新不疊加；祝福符持續+1
	bf_ally["atk_up_turns"] = 1
	bf_caster["items"] = ["bless_talisman"]
	Rules.apply_skill(bf_map, bf_caster, bf_ally, bf_units, "inspire", null, 0)
	check(Rules.buff_amount(bf_ally, "atk") == 30 and int(bf_ally["atk_up_turns"]) == 3, "鼓舞重複不疊加、祝福符持續+1（2→3）")
	bf_caster["items"] = []
	# 疾風祝福：移動+2進move_range；與緩速相抵；定身歸零優先
	var bf_reach_before := Rules.move_range(bf_map, bf_ally, [bf_ally])
	Rules.apply_skill(bf_map, bf_caster, bf_ally, bf_units, "swift_blessing", null, 0)
	check(Rules.buff_amount(bf_ally, "move") == 2 and bf_caster["mp"] == 200, "疾風祝福移動+2、扣MP70")
	check(Rules.move_range(bf_map, bf_ally, [bf_ally]).size() > bf_reach_before.size() and Rules.move_range(bf_map, bf_ally, [bf_ally]).has(Vector2i(8, 2)), "疾風祝福移動範圍擴大（4→6格）")
	bf_ally["slow"] = 2
	check(not Rules.move_range(bf_map, bf_ally, [bf_ally]).has(Vector2i(8, 2)) and Rules.move_range(bf_map, bf_ally, [bf_ally]).has(Vector2i(7, 2)), "疾風+2與緩速-2相抵")
	bf_ally["slow"] = 0
	Rules.apply_root(bf_ally, 1); Rules.clear_root_fresh([bf_ally], "ally")
	check(Rules.move_range(bf_map, bf_ally, [bf_ally]).size() == 1, "定身移動歸零優先於疾風祝福")
	bf_ally["rooted_turns"] = 0
	# 鐵壁祝福：防禦+4（受傷11-(5+4)=2）、與破甲相抵
	Rules.apply_skill(bf_map, bf_caster, bf_ally, bf_units, "aegis_blessing", null, 0)
	check(Rules.buff_amount(bf_ally, "def") == 40 and Rules.defense_total(bf_map, bf_ally) == 90 and Rules.damage(bf_map, bf_foe, bf_ally) == 20, "鐵壁祝福防禦+4、受傷減少")
	Rules.apply_def_down(bf_ally)
	check(Rules.defense_total(bf_map, bf_ally) == 50, "鐵壁+4與破甲-4相抵")
	bf_ally["def_down_turns"] = 0; bf_ally["def_down_amount"] = 0
	# 不合法目標（敵方／射程外）不扣MP
	var bf_mp_before: int = bf_caster["mp"]
	check(Rules.apply_skill(bf_map, bf_caster, bf_foe, bf_units, "inspire", null, 0)["effects"].is_empty() and bf_caster["mp"] == bf_mp_before, "鼓舞對敵人不合法、不扣MP")
	check(Rules.apply_skill(bf_map, bf_caster, bf_far, bf_units, "aegis_blessing", null, 0)["effects"].is_empty() and bf_caster["mp"] == bf_mp_before, "鐵壁祝福射程外不合法、不扣MP")
	# 淨化不解除增益
	bf_ally["slow"] = 2
	check(Rules.cleanse_negative(bf_ally, 1) == ["緩速"] and Rules.buff_amount(bf_ally, "atk") == 30 and Rules.buff_amount(bf_ally, "def") == 40, "淨化不解除祝福增益")
	# tick遞減：2回合後消失（鼓舞經祝福符剩3回合，tick兩次剩1）
	Rules.tick_statuses([bf_ally])
	check(int(bf_ally["move_up_turns"]) == 1 and int(bf_ally["def_up_turns"]) == 1 and int(bf_ally["atk_up_turns"]) == 2, "祝福增益tick遞減")
	Rules.tick_statuses([bf_ally])
	check(Rules.buff_amount(bf_ally, "move") == 0 and Rules.buff_amount(bf_ally, "def") == 0 and Rules.buff_amount(bf_ally, "atk") == 30, "疾風／鐵壁2回合到期、祝福符鼓舞仍在")
	Rules.tick_statuses([bf_ally])
	check(Rules.buff_amount(bf_ally, "atk") == 0 and int(bf_ally["atk_up_amount"]) == 0, "鼓舞到期清零")
	# 目錄接通：祝福者1-3階implemented
	check(Data.skill_by_id("祝福者_1")["implemented"] == "inspire" and Data.skill_by_id("祝福者_2")["implemented"] == "swift_blessing" and Data.skill_by_id("祝福者_3")["implemented"] == "aegis_blessing", "祝福者1-3階目錄接通戰鬥效果")
	# 敵AI鐵壁：殘血隊友敵人接近時上防禦
	var bf_e_caster := {"name": "敵祝福", "job": "祝福者", "team": "enemy", "pos": Vector2i(2, 2), "hp": 200, "max_hp": 200, "mp": 360, "max_mp": 360, "atk": 60, "def": 30, "move": 5, "min_range": 1, "max_range": 2, "healer": false, "passives": [], "items": [], "skills": ["aegis_blessing"], "slow": 0, "taunted_by": null, "covered_by": null}
	var bf_e_ally := bf_ally.duplicate(); bf_e_ally["team"] = "enemy"; bf_e_ally["pos"] = Vector2i(3, 2); bf_e_ally["hp"] = 100
	var bf_p_foe := bf_foe.duplicate(); bf_p_foe["team"] = "ally"; bf_p_foe["pos"] = Vector2i(5, 2)
	var bf_dec := Rules.enemy_skill_decide(bf_map, bf_e_caster, [bf_e_caster, bf_e_ally, bf_p_foe])
	check(String(bf_dec.get("skill", "")) == "aegis_blessing" and bf_dec.get("target", {}) == bf_e_ally, "敵AI鐵壁祝福給殘血近敵隊友")
	# 敵AI鼓舞：給即將交戰的攻擊最高隊友、不給自己
	bf_e_caster["skills"] = ["inspire"]
	bf_e_ally["hp"] = 260
	bf_dec = Rules.enemy_skill_decide(bf_map, bf_e_caster, [bf_e_caster, bf_e_ally, bf_p_foe])
	check(String(bf_dec.get("skill", "")) == "inspire" and bf_dec.get("target", {}) == bf_e_ally, "敵AI鼓舞給交戰隊友")
	# 敵AI疾風：隊友差2格搆得到敵人時給移動
	bf_e_caster["skills"] = ["swift_blessing"]
	bf_e_ally["pos"] = Vector2i(2, 4); bf_e_ally["move"] = 4
	bf_p_foe["pos"] = Vector2i(8, 4)
	bf_dec = Rules.enemy_skill_decide(bf_map, bf_e_caster, [bf_e_caster, bf_e_ally, bf_p_foe])
	check(String(bf_dec.get("skill", "")) == "swift_blessing" and bf_dec.get("target", {}) == bf_e_ally, "敵AI疾風祝福補足搆敵距離")
	bf_p_foe["pos"] = Vector2i(8, 0)
	check(Rules.enemy_skill_decide(bf_map, bf_e_caster, [bf_e_caster, bf_e_ally, bf_p_foe]).is_empty(), "敵AI疾風祝福搆不到也不亂放")

	# ---- 連鎖祝福（祝福者4）／回魔之歌（祝福者5）／再行動（祝福者6）----
	var cb_caster := bf_caster.duplicate(); cb_caster["pos"] = Vector2i(2, 2); cb_caster["mp"] = 360; cb_caster["items"] = []; cb_caster["skills"] = ["chain_blessing", "mana_song", "re_action"]
	var cb_a := bf_ally.duplicate(); cb_a["name"] = "甲"; cb_a["pos"] = Vector2i(3, 2); cb_a["atk_up_amount"] = 0; cb_a["atk_up_turns"] = 0; cb_a["def_up_amount"] = 0; cb_a["def_up_turns"] = 0; cb_a["mp"] = 100; cb_a["max_mp"] = 400; cb_a["acted"] = true; cb_a["reaction_blessed"] = false
	var cb_b := bf_ally.duplicate(); cb_b["name"] = "乙"; cb_b["pos"] = Vector2i(4, 2); cb_b["atk_up_amount"] = 0; cb_b["atk_up_turns"] = 0; cb_b["def_up_amount"] = 0; cb_b["def_up_turns"] = 0; cb_b["mp"] = 290; cb_b["max_mp"] = 300; cb_b["acted"] = false; cb_b["reaction_blessed"] = false
	var cb_foe := bf_foe.duplicate(); cb_foe["pos"] = Vector2i(4, 1); cb_foe["mp"] = 0; cb_foe["acted"] = true
	var cb_far := bf_ally.duplicate(); cb_far["name"] = "遠"; cb_far["pos"] = Vector2i(7, 2); cb_far["mp"] = 0; cb_far["max_mp"] = 300; cb_far["acted"] = true; cb_far["reaction_blessed"] = false
	var cb_units := [cb_caster, cb_a, cb_b, cb_foe, cb_far]
	# 連鎖祝福：中心射程0-3、十字內須有我方；十字內敵人不受惠
	check(Vector2i(4, 2) in Rules.chain_blessing_center_tiles(bf_map, cb_caster, cb_units) and Vector2i(2, 4) not in Rules.chain_blessing_center_tiles(bf_map, cb_caster, cb_units) and Vector2i(6, 2) not in Rules.chain_blessing_center_tiles(bf_map, cb_caster, cb_units), "連鎖祝福中心0-3且十字須有我方")
	Rules.apply_skill(bf_map, cb_caster, cb_caster, cb_units, "chain_blessing", null, 0, Vector2i(4, 2))
	check(Rules.buff_amount(cb_a, "atk") == 20 and Rules.buff_amount(cb_a, "def") == 20 and Rules.buff_amount(cb_b, "atk") == 20 and int(cb_b["def_up_turns"]) == 2 and cb_caster["mp"] == 190, "連鎖祝福十字我方攻+2防+2持續2回合、扣MP170")
	check(Rules.buff_amount(cb_foe, "atk") == 0 and Rules.buff_amount(cb_far, "atk") == 0, "連鎖祝福不給十字內敵人與十字外隊友")
	# 已有較強鼓舞不被連鎖蓋弱；祝福符持續+1、只刷新不疊加
	cb_a["atk_up_amount"] = 30; cb_a["atk_up_turns"] = 1
	cb_caster["items"] = ["bless_talisman"]; cb_caster["mp"] = 360
	Rules.apply_skill(bf_map, cb_caster, cb_caster, cb_units, "chain_blessing", null, 0, Vector2i(4, 2))
	check(Rules.buff_amount(cb_a, "atk") == 30 and int(cb_a["atk_up_turns"]) == 3 and Rules.buff_amount(cb_b, "def") == 20 and int(cb_b["def_up_turns"]) == 3, "連鎖祝福不蓋弱鼓舞、祝福符持續+1")
	cb_caster["items"] = []
	var cb_mp_before: int = cb_caster["mp"]
	check(Rules.apply_skill(bf_map, cb_caster, cb_caster, cb_units, "chain_blessing", null, 0, Vector2i(2, 4))["effects"].is_empty() and cb_caster["mp"] == cb_mp_before, "連鎖祝福十字無我方不合法、不扣MP")
	# 回魔之歌：周圍2格我方回上限15%（含自己）、不超過上限、敵人與遠處不回
	check(Rules.song_mp_amount({"max_mp": 400}) == 60 and Rules.song_mp_amount({"max_mp": 240}) == 36, "回魔之歌回復量上限15%四捨五入")
	cb_caster["mp"] = 300; cb_a["mp"] = 100; cb_b["mp"] = 290; cb_b["pos"] = Vector2i(2, 4)
	check(cb_a in Rules.skill_targets(bf_map, cb_caster, cb_units, "mana_song") and cb_far not in Rules.skill_targets(bf_map, cb_caster, cb_units, "mana_song") and cb_foe not in Rules.skill_targets(bf_map, cb_caster, cb_units, "mana_song"), "回魔之歌受益者周圍2格缺MP我方")
	Rules.apply_skill(bf_map, cb_caster, cb_caster, cb_units, "mana_song", null, 0)
	check(cb_a["mp"] == 160 and cb_b["mp"] == 300 and cb_caster["mp"] == 134 and cb_far["mp"] == 0, "回魔之歌回復15%含自己、不超過上限、扣MP220")
	# 只有自己缺MP不可放（淨虧不浪費）
	cb_a["mp"] = 400; cb_b["mp"] = 300; cb_caster["mp"] = 300
	check(not Rules.song_castable(cb_caster, cb_units) and Rules.apply_skill(bf_map, cb_caster, cb_caster, cb_units, "mana_song", null, 0)["effects"].is_empty() and cb_caster["mp"] == 300, "回魔之歌只有自己缺MP不合法、不扣MP")
	# 再行動：只選射程0-2已行動隊友，未行動／自己／敵人／射程外不可選
	cb_b["pos"] = Vector2i(4, 2); cb_caster["mp"] = 360
	var cb_react_targets := Rules.skill_targets(bf_map, cb_caster, cb_units, "re_action")
	check(cb_a in cb_react_targets and cb_b not in cb_react_targets and cb_caster not in cb_react_targets and cb_foe not in cb_react_targets and cb_far not in cb_react_targets, "再行動只選已行動隊友")
	var cb_res := Rules.apply_skill(bf_map, cb_caster, cb_a, cb_units, "re_action", null, 0)
	check(cb_res.get("react_target", {}) == cb_a and cb_caster["mp"] == 60 and bool(cb_a["reaction_blessed"]), "再行動回傳目標、扣MP300、標記同回合限制")
	# 同回合不可對同一人連續使用（另一名祝福者也不行），回合末解除
	var cb_caster2 := cb_caster.duplicate(); cb_caster2["name"] = "奧托二"; cb_caster2["mp"] = 360
	check(Rules.apply_skill(bf_map, cb_caster2, cb_a, cb_units, "re_action", null, 0)["effects"].is_empty() and cb_caster2["mp"] == 360, "再行動同回合不可連續對同一人、不扣MP")
	Rules.tick_statuses([cb_a])
	check(not bool(cb_a["reaction_blessed"]) and cb_a in Rules.skill_targets(bf_map, cb_caster2, cb_units, "re_action"), "再行動限制回合末解除")
	check(Rules.apply_skill(bf_map, cb_caster2, cb_b, cb_units, "re_action", null, 0)["effects"].is_empty() and cb_caster2["mp"] == 360, "再行動對未行動隊友不合法、不扣MP")
	check(Data.skill_by_id("祝福者_4")["implemented"] == "chain_blessing" and Data.skill_by_id("祝福者_5")["implemented"] == "mana_song" and Data.skill_by_id("祝福者_6")["implemented"] == "re_action", "祝福者4-6階目錄接通戰鬥效果")
	# 敵AI連鎖：十字2人受惠且敵人接近才放；只有1人受惠不放
	var cb_e_caster := bf_e_caster.duplicate(); cb_e_caster["pos"] = Vector2i(2, 2); cb_e_caster["mp"] = 360; cb_e_caster["skills"] = ["chain_blessing"]
	var cb_e_a := cb_a.duplicate(); cb_e_a["team"] = "enemy"; cb_e_a["pos"] = Vector2i(3, 2); cb_e_a["atk_up_amount"] = 0; cb_e_a["atk_up_turns"] = 0; cb_e_a["def_up_amount"] = 0; cb_e_a["def_up_turns"] = 0
	var cb_e_b := cb_b.duplicate(); cb_e_b["team"] = "enemy"; cb_e_b["pos"] = Vector2i(4, 2); cb_e_b["atk_up_amount"] = 0; cb_e_b["atk_up_turns"] = 0; cb_e_b["def_up_amount"] = 0; cb_e_b["def_up_turns"] = 0
	var cb_p_foe := cb_foe.duplicate(); cb_p_foe["team"] = "ally"; cb_p_foe["pos"] = Vector2i(6, 2); cb_p_foe["hp"] = 300
	var cb_dec := Rules.enemy_skill_decide(bf_map, cb_e_caster, [cb_e_caster, cb_e_a, cb_e_b, cb_p_foe])
	check(String(cb_dec.get("skill", "")) == "chain_blessing" and Rules.chain_blessing_units(bf_map, cb_e_caster, [cb_e_caster, cb_e_a, cb_e_b, cb_p_foe], cb_dec.get("target_pos", Vector2i(-9, -9))).size() >= 2, "敵AI連鎖祝福十字多人受惠")
	check(Rules.enemy_skill_decide(bf_map, cb_e_caster, [cb_e_caster, cb_e_a, cb_p_foe]).is_empty(), "敵AI連鎖祝福只有1人受惠不放")
	# 敵AI回魔：2名隊友缺MP且回復總量夠才唱；1人不唱
	cb_e_caster["skills"] = ["mana_song"]; cb_e_a["mp"] = 100; cb_e_a["max_mp"] = 400; cb_e_b["mp"] = 100; cb_e_b["max_mp"] = 360
	cb_dec = Rules.enemy_skill_decide(bf_map, cb_e_caster, [cb_e_caster, cb_e_a, cb_e_b, cb_p_foe])
	check(String(cb_dec.get("skill", "")) == "mana_song", "敵AI回魔之歌多人缺MP")
	check(Rules.enemy_skill_decide(bf_map, cb_e_caster, [cb_e_caster, cb_e_a, cb_p_foe]).is_empty(), "敵AI回魔之歌只有1人缺MP不唱")
	# 敵AI再行動：已行動隊友搆得到敵人才給；搆不到或未行動不給
	cb_e_caster["skills"] = ["re_action"]; cb_e_a["acted"] = true; cb_e_a["reaction_blessed"] = false; cb_e_a["move"] = 4; cb_e_a["max_range"] = 1
	cb_dec = Rules.enemy_skill_decide(bf_map, cb_e_caster, [cb_e_caster, cb_e_a, cb_p_foe])
	check(String(cb_dec.get("skill", "")) == "re_action" and cb_dec.get("target", {}) == cb_e_a, "敵AI再行動給已行動且搆得到敵人的隊友")
	cb_p_foe["pos"] = Vector2i(8, 4)
	check(Rules.enemy_skill_decide(bf_map, cb_e_caster, [cb_e_caster, cb_e_a, cb_p_foe]).is_empty(), "敵AI再行動隊友搆不到敵人不給")
	cb_p_foe["pos"] = Vector2i(6, 2); cb_e_a["acted"] = false
	check(Rules.enemy_skill_decide(bf_map, cb_e_caster, [cb_e_caster, cb_e_a, cb_p_foe]).is_empty(), "敵AI再行動不給未行動隊友")

	# ---- 弱化（詛咒師1）／緩速咒（詛咒師2）／毒霧（詛咒師3）----
	var cu_caster := {"name": "維拉", "job": "詛咒師", "team": "ally", "pos": Vector2i(2, 2), "hp": 200, "max_hp": 200, "mp": 360, "max_mp": 360, "atk": 90, "def": 30, "move": 5, "min_range": 1, "max_range": 3, "healer": false, "passives": [], "items": [], "skills": ["weaken", "slow_curse", "poison_fog"], "slow": 0, "taunted_by": null, "covered_by": null}
	var cu_foe := {"name": "敵劍士", "job": "劍士", "team": "enemy", "pos": Vector2i(4, 2), "hp": 300, "max_hp": 300, "mp": 300, "max_mp": 300, "atk": 130, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "passives": [], "items": [], "skills": [], "slow": 0, "taunted_by": null, "covered_by": null}
	var cu_foe2 := cu_foe.duplicate(); cu_foe2["name"] = "敵二"; cu_foe2["pos"] = Vector2i(4, 1)
	var cu_diag := cu_foe.duplicate(); cu_diag["name"] = "敵斜"; cu_diag["pos"] = Vector2i(5, 1)
	var cu_ally := bf_ally.duplicate(); cu_ally["pos"] = Vector2i(3, 2); cu_ally["slow"] = 0; cu_ally["slow_turns"] = 0
	var cu_units := [cu_caster, cu_ally, cu_foe, cu_foe2, cu_diag]
	# 射程1-3、鷹眼透鏡單體+1；城牆阻擋直線不可選
	check(Vector2i(5, 2) in Rules.skill_tiles(bf_map, cu_caster, "weaken", cu_units) and Vector2i(6, 2) not in Rules.skill_tiles(bf_map, cu_caster, "weaken", cu_units), "弱化射程1-3")
	cu_caster["items"] = ["eagle_eye_lens"]
	check(Vector2i(6, 2) in Rules.skill_tiles(bf_map, cu_caster, "slow_curse", cu_units), "鷹眼透鏡緩速咒射程1-4（單體技能）")
	cu_caster["items"] = []
	check(cu_foe in Rules.skill_targets(bf_map, cu_caster, cu_units, "weaken") and cu_ally not in Rules.skill_targets(bf_map, cu_caster, cu_units, "weaken"), "弱化只選敵人")
	check(cu_foe not in Rules.skill_targets(bf_map, cu_caster, cu_units, "weaken", {Vector2i(3, 2): {"team": "enemy", "turns": 2, "kind": "city"}}), "弱化直線被城牆阻擋不可選")
	# 弱化：攻擊-3（傷害13-3=10→7）、扣MP50、持續2個目標回合；鼓舞+3相抵、治療量不吃
	check(Rules.damage(bf_map, cu_foe, cu_caster) == 100, "弱化前敵人傷害10")
	var cu_heal_before := Rules.heal_amount(cu_foe)
	Rules.apply_skill(bf_map, cu_caster, cu_foe, cu_units, "weaken", null, 0)
	check(cu_caster["mp"] == 310 and Rules.atk_down_amount(cu_foe) == 30 and int(cu_foe["atk_down_turns"]) == 2 and Rules.damage(bf_map, cu_foe, cu_caster) == 70, "弱化攻擊-3持續2回合、扣MP50、傷害下降")
	Rules.apply_buff(cu_foe, "atk", 30)
	check(Rules.damage(bf_map, cu_foe, cu_caster) == 100 and Rules.heal_amount(cu_foe) == cu_heal_before, "弱化與鼓舞相抵、治療量不受弱化影響")
	cu_foe["atk_up_amount"] = 0; cu_foe["atk_up_turns"] = 0
	# 掩護／護盾不擋無傷害減益（比照標記），刷新不疊加
	cu_foe["covered_by"] = cu_foe2; cu_foe["shield_turns"] = 2; cu_caster["mp"] = 360
	Rules.apply_skill(bf_map, cu_caster, cu_foe, cu_units, "weaken", null, 0)
	check(Rules.atk_down_amount(cu_foe) == 30 and cu_foe["covered_by"] == cu_foe2 and Rules.has_shield(cu_foe), "掩護與護盾不擋弱化、刷新不疊加")
	cu_foe["covered_by"] = null; cu_foe["shield_turns"] = 0
	Rules.clear_debuff_fresh(cu_units, "enemy")
	Rules.tick_debuffs(cu_units, "enemy")
	check(Rules.is_weakened(cu_foe) and int(cu_foe["atk_down_turns"]) == 1, "弱化第1個目標回合後仍在")
	Rules.tick_debuffs(cu_units, "enemy")
	check(not Rules.is_weakened(cu_foe), "弱化2個目標回合後消失")
	# 緩速咒＋詛咒符：移動-2持續3回合（2+1）、扣MP80；疾風祝福+2相抵
	cu_caster["items"] = ["curse_talisman"]; cu_caster["mp"] = 360
	Rules.apply_skill(bf_map, cu_caster, cu_foe, cu_units, "slow_curse", null, 0)
	check(cu_caster["mp"] == 285 and Rules.slow_amount(cu_foe) == 2 and int(cu_foe["slow_turns"]) == 3, "緩速咒移動-2、詛咒符持續+1共3回合、扣MP80")
	check(Vector2i(7, 2) in Rules.move_range(bf_map, cu_foe, [cu_caster, cu_foe]) and Vector2i(8, 2) not in Rules.move_range(bf_map, cu_foe, [cu_caster, cu_foe]), "緩速咒後移動範圍縮小")
	Rules.apply_buff(cu_foe, "move", 2)
	check(Vector2i(8, 2) in Rules.move_range(bf_map, cu_foe, [cu_caster, cu_foe]), "緩速咒與疾風祝福相抵")
	cu_foe["move_up_amount"] = 0; cu_foe["move_up_turns"] = 0
	Rules.clear_debuff_fresh(cu_units, "enemy")
	Rules.tick_debuffs(cu_units, "enemy"); Rules.tick_debuffs(cu_units, "enemy")
	check(Rules.is_slowed(cu_foe) and int(cu_foe["slow_turns"]) == 1, "緩速咒詛咒符第2個目標回合後仍在")
	Rules.tick_debuffs(cu_units, "enemy")
	check(not Rules.is_slowed(cu_foe), "緩速咒3個目標回合後消失")
	cu_caster["items"] = []
	# 舊緩速（釘足箭等1回合）改目標回合計：敵方施放在我方身上，不會在玩家移動前被清掉
	Rules.apply_slow(cu_ally, 2, 1)
	Rules.tick_debuffs(cu_units, "enemy")
	check(Rules.is_slowed(cu_ally), "敵方施放緩速不在敵方回合末被清掉")
	Rules.clear_debuff_fresh(cu_units, "ally")
	Rules.tick_debuffs(cu_units, "ally")
	check(not Rules.is_slowed(cu_ally), "緩速於目標回合結束後清除")
	# 毒霧：中心1-3、十字須有敵人；只毒十字內敵人，隊友與斜格敵人不受影響、無立即傷害
	check(Vector2i(4, 2) in Rules.poison_fog_center_tiles(bf_map, cu_caster, cu_units) and Vector2i(2, 4) not in Rules.poison_fog_center_tiles(bf_map, cu_caster, cu_units) and Vector2i(6, 2) not in Rules.poison_fog_center_tiles(bf_map, cu_caster, cu_units), "毒霧中心射程1-3且十字須有敵人")
	cu_caster["mp"] = 360
	Rules.apply_skill(bf_map, cu_caster, cu_caster, cu_units, "poison_fog", null, 0, Vector2i(4, 2))
	check(cu_caster["mp"] == 230 and Rules.is_poisoned(cu_foe) and Rules.is_poisoned(cu_foe2) and not Rules.is_poisoned(cu_ally) and not Rules.is_poisoned(cu_diag) and cu_foe["hp"] == 300, "毒霧十字敵人中毒、隊友斜格不受、無立即傷害、扣MP130")
	# 中毒 tick：目標回合結束扣3傷；護盾吸收第一下；共3回合
	cu_foe["shield_turns"] = 2
	Rules.clear_debuff_fresh(cu_units, "enemy")
	Rules.tick_debuffs(cu_units, "enemy")
	check(cu_foe["hp"] == 300 and not Rules.has_shield(cu_foe) and cu_foe2["hp"] == 270 and int(cu_foe["poison_turns"]) == 2, "中毒第一下被護盾吸收、另一人扣3傷")
	Rules.tick_debuffs(cu_units, "enemy"); Rules.tick_debuffs(cu_units, "enemy")
	check(cu_foe["hp"] == 240 and cu_foe2["hp"] == 210 and not Rules.is_poisoned(cu_foe), "中毒3回合結算後消失")
	# 中毒刷新取較強：弱毒不蓋強毒、只刷新時間
	Rules.apply_poison(cu_foe, 50, 1)
	Rules.apply_poison(cu_foe, 20, 3)
	check(Rules.poison_amount(cu_foe) == 50 and int(cu_foe["poison_turns"]) == 3, "中毒刷新取較強不疊加")
	cu_foe["poison_amount"] = 0; cu_foe["poison_turns"] = 0
	# 淨化順序：定身＞緩速＞中毒＞攻擊下降＞破甲＞標記＞挑釁
	cu_ally["rooted_turns"] = 1; Rules.apply_slow(cu_ally, 2, 2); Rules.apply_poison(cu_ally, 30, 3); Rules.apply_atk_down(cu_ally, 30, 2); Rules.apply_def_down(cu_ally); Rules.apply_mark(cu_ally, "enemy"); cu_ally["taunted_by"] = cu_foe
	check(Rules.negative_statuses(cu_ally) == ["rooted", "slow", "poison", "atk_down", "def_down", "marked", "taunt"], "負面清單含中毒與攻擊下降、順序正確")
	check(Rules.cleanse_negative(cu_ally, 4) == ["定身", "緩速", "中毒", "攻擊下降"], "淨化依序解除定身緩速中毒攻擊下降")
	Rules.cleanse_negative(cu_ally, 3)
	# 不合法不扣MP：弱化隊友／毒霧十字無敵人中心
	cu_caster["mp"] = 360
	check(Rules.apply_skill(bf_map, cu_caster, cu_ally, cu_units, "weaken", null, 0)["effects"].is_empty() and cu_caster["mp"] == 360, "弱化對隊友不合法、不扣MP")
	check(Rules.apply_skill(bf_map, cu_caster, cu_caster, cu_units, "poison_fog", null, 0, Vector2i(2, 4))["effects"].is_empty() and cu_caster["mp"] == 360, "毒霧十字無敵人不合法、不扣MP")
	# 隱匿：單體弱化不可選，毒霧範圍仍波及（中毒 tick 受傷才打破隱匿）
	cu_foe["hidden"] = true; cu_foe["hidden_anywhere"] = true; cu_foe["hp"] = 300
	check(cu_foe not in Rules.skill_targets(bf_map, cu_caster, cu_units, "weaken"), "弱化不可選隱匿敵人")
	Rules.apply_skill(bf_map, cu_caster, cu_caster, cu_units, "poison_fog", null, 0, Vector2i(4, 2))
	check(Rules.is_poisoned(cu_foe) and Rules.is_hidden(cu_foe), "毒霧波及隱匿敵人、施放當下不打破隱匿")
	Rules.clear_debuff_fresh(cu_units, "enemy")
	Rules.tick_debuffs(cu_units, "enemy")
	check(cu_foe["hp"] == 270 and not Rules.is_hidden(cu_foe), "中毒tick受傷打破隱匿")
	cu_foe["poison_amount"] = 0; cu_foe["poison_turns"] = 0; cu_foe2["poison_amount"] = 0; cu_foe2["poison_turns"] = 0
	check(Data.skill_by_id("詛咒師_1")["implemented"] == "weaken" and Data.skill_by_id("詛咒師_2")["implemented"] == "slow_curse" and Data.skill_by_id("詛咒師_3")["implemented"] == "poison_fog", "詛咒師1-3階目錄接通戰鬥效果")
	# 敵AI毒霧：十字2名才放；單名無護盾不放、有護盾放
	var cu_e_caster := cu_caster.duplicate(); cu_e_caster["team"] = "enemy"; cu_e_caster["pos"] = Vector2i(2, 2); cu_e_caster["mp"] = 360; cu_e_caster["items"] = []; cu_e_caster["skills"] = ["poison_fog"]
	var cu_p_a := cu_foe.duplicate(); cu_p_a["team"] = "ally"; cu_p_a["pos"] = Vector2i(4, 2); cu_p_a["hp"] = 300; cu_p_a["shield_turns"] = 0
	var cu_p_b := cu_foe2.duplicate(); cu_p_b["team"] = "ally"; cu_p_b["pos"] = Vector2i(4, 1); cu_p_b["hp"] = 300
	var cu_dec := Rules.enemy_skill_decide(bf_map, cu_e_caster, [cu_e_caster, cu_p_a, cu_p_b])
	check(String(cu_dec.get("skill", "")) == "poison_fog", "敵AI毒霧十字2名敵人")
	check(Rules.enemy_skill_decide(bf_map, cu_e_caster, [cu_e_caster, cu_p_a]).is_empty(), "敵AI毒霧單名無護盾不放")
	cu_p_a["shield_turns"] = 2
	check(String(Rules.enemy_skill_decide(bf_map, cu_e_caster, [cu_e_caster, cu_p_a]).get("skill", "")) == "poison_fog", "敵AI毒霧對護盾目標單名也放")
	cu_p_a["shield_turns"] = 0
	# 敵AI緩速咒：近戰下回合搆得到、緩速後搆不到才放；已貼身搆得到不放
	cu_e_caster["skills"] = ["slow_curse"]; cu_e_caster["pos"] = Vector2i(0, 2)
	cu_p_a["pos"] = Vector2i(3, 2); cu_p_a["move"] = 5; cu_p_a["max_range"] = 1
	var cu_e_ally := cu_foe.duplicate(); cu_e_ally["team"] = "enemy"; cu_e_ally["pos"] = Vector2i(8, 2); cu_e_ally["hp"] = 300
	cu_dec = Rules.enemy_skill_decide(bf_map, cu_e_caster, [cu_e_caster, cu_e_ally, cu_p_a])
	check(String(cu_dec.get("skill", "")) == "slow_curse" and cu_dec.get("target", {}) == cu_p_a, "敵AI緩速咒擋住近戰下回合進攻")
	cu_p_a["pos"] = Vector2i(4, 2)
	check(Rules.enemy_skill_decide(bf_map, cu_e_caster, [cu_e_caster, cu_e_ally, cu_p_a]).is_empty(), "敵AI緩速咒擋不住已貼身近戰不放")
	# 敵AI弱化：高攻目標才放、已弱化不重複、低攻不放
	cu_e_caster["skills"] = ["weaken"]; cu_e_caster["pos"] = Vector2i(2, 2)
	cu_p_a["pos"] = Vector2i(4, 2); cu_p_a["atk"] = 130; cu_p_a["atk_down_amount"] = 0; cu_p_a["atk_down_turns"] = 0
	cu_dec = Rules.enemy_skill_decide(bf_map, cu_e_caster, [cu_e_caster, cu_p_a])
	check(String(cu_dec.get("skill", "")) == "weaken" and cu_dec.get("target", {}) == cu_p_a, "敵AI弱化高攻目標")
	Rules.apply_atk_down(cu_p_a, 30, 2)
	check(Rules.enemy_skill_decide(bf_map, cu_e_caster, [cu_e_caster, cu_p_a]).is_empty(), "敵AI弱化已弱化不重複")
	cu_p_a["atk_down_amount"] = 0; cu_p_a["atk_down_turns"] = 0; cu_p_a["atk"] = 70
	check(Rules.enemy_skill_decide(bf_map, cu_e_caster, [cu_e_caster, cu_p_a]).is_empty(), "敵AI弱化低攻目標不放")


	# ---- 蘇生／聖光領域（治療師6／7）----
	var hv_map := [".........", ".........", ".........", ".........", "........."]
	var hv_healer := {"name": "希雅", "job": "治療師", "team": "ally", "pos": Vector2i(2, 2), "hp": 120, "max_hp": 200, "mp": 800, "max_mp": 800, "atk": 80, "def": 30, "move": 5, "min_range": 1, "max_range": 2, "healer": true, "passives": [], "items": [], "skills": ["revive", "holy_field"], "slow": 0, "taunted_by": null, "covered_by": null, "acted": false}
	var hv_down := {"name": "洛恩", "job": "劍士", "team": "ally", "pos": Vector2i(3, 2), "hp": 0, "max_hp": 280, "mp": 100, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "passives": [], "items": [], "skills": [], "slow": 0, "taunted_by": null, "covered_by": null, "acted": false}
	var hv_ally := {"name": "巴爾特", "job": "重裝", "team": "ally", "pos": Vector2i(2, 3), "hp": 100, "max_hp": 340, "mp": 240, "max_mp": 240, "atk": 90, "def": 90, "move": 4, "min_range": 1, "max_range": 1, "healer": false, "passives": [], "items": [], "skills": [], "slow": 0, "taunted_by": null, "covered_by": null, "acted": false}
	var hv_foe_down := hv_down.duplicate(); hv_foe_down["name"] = "倒敵"; hv_foe_down["team"] = "enemy"; hv_foe_down["pos"] = Vector2i(2, 1)
	var hv_far_down := hv_down.duplicate(); hv_far_down["name"] = "遠倒"; hv_far_down["pos"] = Vector2i(5, 2)
	var hv_units := [hv_healer, hv_down, hv_ally, hv_foe_down, hv_far_down]
	# 蘇生目標：只選相鄰倒地隊友（活人／倒地敵人／遠處倒地不選）
	check(hv_down in Rules.skill_targets(hv_map, hv_healer, hv_units, "revive") and hv_ally not in Rules.skill_targets(hv_map, hv_healer, hv_units, "revive") and hv_foe_down not in Rules.skill_targets(hv_map, hv_healer, hv_units, "revive") and hv_far_down not in Rules.skill_targets(hv_map, hv_healer, hv_units, "revive"), "蘇生只選相鄰倒地隊友")
	# 倒地格被活人佔著／有牆不可復活
	hv_ally["pos"] = Vector2i(3, 2)
	check(hv_down not in Rules.skill_targets(hv_map, hv_healer, hv_units, "revive"), "蘇生倒地格被佔不可選")
	hv_ally["pos"] = Vector2i(2, 3)
	check(hv_down not in Rules.skill_targets(hv_map, hv_healer, hv_units, "revive", {Vector2i(3, 2): {"team": "ally", "turns": 2, "kind": "earth"}}), "蘇生倒地格有牆不可選")
	# 蘇生：25%HP復活（28/4=7）、本回合不可行動、負面全清、護盾/掩護解除、增益保留、扣MP320
	Rules.apply_poison(hv_down); Rules.apply_atk_down(hv_down); hv_down["shield_turns"] = 2; hv_down["covered_by"] = hv_ally; hv_ally["covered_by"] = hv_down; Rules.apply_buff(hv_down, "atk", 30)
	Rules.apply_skill(hv_map, hv_healer, hv_down, hv_units, "revive", null, 0)
	check(hv_down["hp"] == 70 and bool(hv_down["acted"]) and hv_healer["mp"] == 480, "蘇生25%HP復活、本回合不可行動、扣MP320")
	check(not Rules.has_negative(hv_down) and not Rules.has_shield(hv_down) and hv_down["covered_by"] == null and hv_ally["covered_by"] == null and Rules.buff_amount(hv_down, "atk") == 30, "蘇生負面全清、護盾掩護解除、增益保留")
	# 不合法不扣MP：對活人／倒地敵人蘇生
	check(Rules.apply_skill(hv_map, hv_healer, hv_ally, hv_units, "revive", null, 0)["effects"].is_empty() and hv_healer["mp"] == 480, "蘇生對活人不合法、不扣MP")
	check(Rules.apply_skill(hv_map, hv_healer, hv_foe_down, hv_units, "revive", null, 0)["effects"].is_empty() and hv_healer["mp"] == 480, "蘇生對倒地敵人不合法、不扣MP")
	# 復活在敵方陷阱格照常踩陷阱（中傷害：atk10-防5+3=8，7HP被踩倒）
	hv_down["hp"] = 0; hv_down["acted"] = false; hv_healer["mp"] = 800
	var hv_traps := {Vector2i(3, 2): {"team": "enemy", "turns": 2, "atk": 100, "mult": 1.0, "root_turns": 1}}
	Rules.apply_skill(hv_map, hv_healer, hv_down, hv_units, "revive", null, 0, Vector2i(-999, -999), {}, {}, {}, {}, hv_traps)
	check(hv_down["hp"] == 0 and hv_traps.is_empty(), "蘇生在敵方陷阱格照常踩陷阱")
	hv_down["hp"] = 70
	# 聖光領域：自身3×3、施放當下我方中回復（治療量8+6=14）＋解除全部負面、敵人不受惠、扣MP380
	Rules.apply_poison(hv_ally); Rules.apply_slow(hv_ally, 20, 2)
	hv_healer["mp"] = 800
	var hv_zones := {}
	var hv_res := Rules.apply_skill(hv_map, hv_healer, hv_healer, hv_units, "holy_field", null, 0, Vector2i(-999, -999), {}, {}, {}, {}, {}, hv_zones)
	check(hv_healer["mp"] == 420 and hv_healer["hp"] == 200 and hv_ally["hp"] == 240 and not Rules.has_negative(hv_ally), "聖光領域施放回復14＋解除全部負面、扣MP380")
	check(hv_zones.size() == 9 and int(Rules.holy_zone_at(hv_zones, Vector2i(3, 3), "ally")["turns"]) == 2 and Rules.holy_zone_at(hv_zones, Vector2i(3, 3), "enemy").is_empty(), "聖光領域3×3持續2回合、只惠我方")
	check(hv_res["holy_zones"] == hv_zones, "聖光領域回傳 holy_zones 供畫面層持有")
	# 每人每回合只觸發一次；回合末重置後可再觸發（回合開始站領域）
	hv_ally["hp"] = 100
	check(Rules.holy_field_heal(hv_ally, hv_zones).is_empty() and hv_ally["hp"] == 100, "聖光領域同回合不重複觸發")
	Rules.tick_statuses(hv_units)
	check(not Rules.holy_field_heal(hv_ally, hv_zones).is_empty() and hv_ally["hp"] == 240, "聖光領域回合重置後再觸發")
	# 滿血無負面不消耗額度；之後受傷站入仍可觸發
	Rules.tick_statuses(hv_units); hv_ally["hp"] = 340
	check(Rules.holy_field_heal(hv_ally, hv_zones).is_empty() and not bool(hv_ally.get("holy_healed", false)), "聖光領域滿血不觸發不耗額度")
	hv_ally["hp"] = 200
	check(not Rules.holy_field_heal(hv_ally, hv_zones).is_empty() and hv_ally["hp"] == 340, "聖光領域受傷後觸發回復")
	# 持續遞減：2回合後消失
	Rules.tick_holy_zones(hv_zones)
	check(int(Rules.holy_zone_at(hv_zones, Vector2i(2, 2), "ally")["turns"]) == 1, "聖光領域第1回合後剩1回合")
	Rules.tick_holy_zones(hv_zones)
	check(hv_zones.is_empty(), "聖光領域2回合後消失")
	# 治療圖騰專精：聖光持續+1、範圍治療+60%；非治療師不加強
	hv_healer["items"] = ["heal_totem"]; hv_healer["mp"] = 800; hv_healer["hp"] = 120; hv_ally["hp"] = 100
	var hv_cross_plain := Rules.skill_heal_amount(hv_healer, "cross_heal")
	hv_zones = {}
	Rules.apply_skill(hv_map, hv_healer, hv_healer, hv_units, "holy_field", null, 0, Vector2i(-999, -999), {}, {}, {}, {}, {}, hv_zones)
	check(int(Rules.holy_zone_at(hv_zones, Vector2i(2, 2), "ally")["turns"]) == 3, "治療圖騰聖光領域持續+1共3回合")
	check(hv_cross_plain == 106, "治療圖騰範圍治療+60%（6→10）")
	var hv_nonhealer := hv_healer.duplicate(); hv_nonhealer["job"] = "祝福者"
	check(Rules.skill_heal_amount(hv_nonhealer, "cross_heal") == 66 and Rules.holy_turns(hv_nonhealer) == 2, "非治療師裝治療圖騰不加強")
	hv_healer["items"] = []
	# 兩隊領域重疊同格互不覆蓋、各惠自己隊伍
	var hv_e_healer := hv_healer.duplicate(); hv_e_healer["name"] = "敵治"; hv_e_healer["team"] = "enemy"; hv_e_healer["pos"] = Vector2i(3, 2); hv_e_healer["mp"] = 800; hv_e_healer["hp"] = 100; hv_e_healer["holy_healed"] = false
	var hv_e_units := [hv_e_healer, hv_ally]
	Rules.apply_skill(hv_map, hv_e_healer, hv_e_healer, hv_e_units, "holy_field", null, 0, Vector2i(-999, -999), {}, {}, {}, {}, {}, hv_zones)
	check(not Rules.holy_zone_at(hv_zones, Vector2i(2, 2), "ally").is_empty() and not Rules.holy_zone_at(hv_zones, Vector2i(2, 2), "enemy").is_empty(), "兩隊聖光領域重疊互不覆蓋")
	check(hv_e_healer["hp"] == 200, "敵方聖光領域回復敵方自己")
	# 位移落入領域觸發：擊退落入（盾擊把隊友…用敵人盾擊我方進領域）
	var hv_pusher := {"name": "敵重裝", "job": "重裝", "team": "enemy", "pos": Vector2i(5, 2), "hp": 300, "max_hp": 340, "mp": 240, "max_mp": 240, "atk": 90, "def": 90, "move": 4, "min_range": 1, "max_range": 1, "healer": false, "passives": [], "items": [], "skills": ["shield_bash"], "slow": 0, "taunted_by": null, "covered_by": null}
	hv_ally["pos"] = Vector2i(4, 2); hv_ally["hp"] = 100; hv_ally["holy_healed"] = false
	# 領域在 (2,2)3×3 含 x=1..3；巴爾特在(4,2)被向西擊退到(3,2)落入領域
	var hv_push_units := [hv_pusher, hv_ally]
	Rules.apply_skill(hv_map, hv_pusher, hv_ally, hv_push_units, "shield_bash", null, 0, Vector2i(-999, -999), {}, {}, {}, {}, {}, hv_zones)
	check(hv_ally["pos"] == Vector2i(3, 2) and hv_ally["hp"] > 100, "擊退落入聖光領域觸發回復（傷害後回復）")
	# 復活在領域內觸發回復：7HP復活＋聖光14
	hv_down["pos"] = Vector2i(3, 2); hv_down["hp"] = 0; hv_down["acted"] = false; hv_down["holy_healed"] = false
	hv_healer["pos"] = Vector2i(2, 2); hv_healer["mp"] = 800; hv_ally["pos"] = Vector2i(2, 4)
	Rules.apply_skill(hv_map, hv_healer, hv_down, [hv_healer, hv_down, hv_ally], "revive", null, 0, Vector2i(-999, -999), {}, {}, {}, {}, {}, hv_zones)
	check(hv_down["hp"] == 210 and bool(hv_down["acted"]), "蘇生在聖光領域內復活後觸發回復")
	# 血怒期間聖光回復減半
	Rules.tick_statuses([hv_ally]); hv_ally["pos"] = Vector2i(2, 3); hv_ally["hp"] = 100; hv_ally["blood_rage_turns"] = 3
	Rules.holy_field_heal(hv_ally, hv_zones)
	check(hv_ally["hp"] == 170, "血怒期間聖光回復減半（14→7）")
	hv_ally["blood_rage_turns"] = 0
	check(Data.skill_by_id("治療師_6")["implemented"] == "revive" and Data.skill_by_id("治療師_7")["implemented"] == "holy_field", "治療師6-7階目錄接通戰鬥效果")
	# 敵AI蘇生：相鄰倒地隊友優先；敵AI聖光：3×3受惠>=2才放、1人不放
	var hv_ai_healer := hv_healer.duplicate(); hv_ai_healer["team"] = "enemy"; hv_ai_healer["pos"] = Vector2i(2, 2); hv_ai_healer["mp"] = 800; hv_ai_healer["hp"] = 200
	var hv_ai_down := hv_down.duplicate(); hv_ai_down["team"] = "enemy"; hv_ai_down["pos"] = Vector2i(3, 2); hv_ai_down["hp"] = 0
	var hv_ai_ally := hv_ally.duplicate(); hv_ai_ally["team"] = "enemy"; hv_ai_ally["pos"] = Vector2i(2, 3); hv_ai_ally["hp"] = 100; hv_ai_ally["blood_rage_turns"] = 0
	var hv_dec := Rules.enemy_skill_decide(hv_map, hv_ai_healer, [hv_ai_healer, hv_ai_down, hv_ai_ally])
	check(String(hv_dec.get("skill", "")) == "revive" and hv_dec.get("target", {}) == hv_ai_down, "敵AI蘇生相鄰倒地隊友優先")
	hv_ai_healer["skills"] = ["holy_field"]
	hv_dec = Rules.enemy_skill_decide(hv_map, hv_ai_healer, [hv_ai_healer, hv_ai_ally])
	check(hv_dec.is_empty(), "敵AI聖光受惠1人不放")
	hv_ai_healer["hp"] = 100
	hv_dec = Rules.enemy_skill_decide(hv_map, hv_ai_healer, [hv_ai_healer, hv_ai_ally])
	check(String(hv_dec.get("skill", "")) == "holy_field", "敵AI聖光受惠2人施放")

	# ---- 封魔／衰弱領域（詛咒師4／6）----
	var sd_map := [".........", ".........", ".........", ".........", "........."]
	var sd_caster := {"name": "維拉", "job": "詛咒師", "team": "ally", "pos": Vector2i(2, 2), "hp": 200, "max_hp": 200, "mp": 800, "max_mp": 800, "atk": 90, "def": 30, "move": 5, "min_range": 1, "max_range": 3, "healer": false, "passives": [], "items": [], "skills": ["silence", "decay_field"], "slow": 0, "taunted_by": null, "covered_by": null}
	var sd_foe := {"name": "敵治療", "job": "治療師", "team": "enemy", "pos": Vector2i(4, 2), "hp": 300, "max_hp": 300, "mp": 400, "max_mp": 400, "atk": 80, "def": 50, "move": 5, "min_range": 1, "max_range": 2, "healer": true, "passives": [], "items": [], "skills": ["heal"], "slow": 0, "taunted_by": null, "covered_by": null}
	var sd_foe2 := sd_foe.duplicate(); sd_foe2["name"] = "敵重裝"; sd_foe2["job"] = "重裝"; sd_foe2["pos"] = Vector2i(5, 1); sd_foe2["def"] = 90; sd_foe2["healer"] = false; sd_foe2["skills"] = ["shield_bash"]
	var sd_ally := sd_caster.duplicate(); sd_ally["name"] = "洛恩"; sd_ally["job"] = "劍士"; sd_ally["pos"] = Vector2i(3, 3); sd_ally["atk"] = 110; sd_ally["def"] = 50; sd_ally["skills"] = ["thrust"]
	var sd_units := [sd_caster, sd_foe, sd_foe2, sd_ally]
	# 封魔目標：射程1-3敵人；城牆阻擋直線、鷹眼透鏡1-4
	check(sd_foe in Rules.skill_targets(sd_map, sd_caster, sd_units, "silence") and sd_ally not in Rules.skill_targets(sd_map, sd_caster, sd_units, "silence"), "封魔只選射程1-3敵人")
	check(sd_foe not in Rules.skill_targets(sd_map, sd_caster, sd_units, "silence", {Vector2i(3, 2): {"team": "enemy", "turns": 2, "kind": "city"}}), "封魔被城牆阻擋直線")
	sd_foe["pos"] = Vector2i(6, 2)
	check(sd_foe not in Rules.skill_targets(sd_map, sd_caster, sd_units, "silence"), "封魔射程外不可選")
	sd_caster["items"] = ["eagle_eye_lens"]
	check(sd_foe in Rules.skill_targets(sd_map, sd_caster, sd_units, "silence"), "封魔鷹眼透鏡射程1-4")
	sd_caster["items"] = []; sd_foe["pos"] = Vector2i(4, 2)
	# 封魔施放：扣MP180、2回合不可用技能（apply_skill擋下不扣MP、敵AI不放技能），普通攻擊照常
	Rules.apply_skill(sd_map, sd_caster, sd_foe, sd_units, "silence", null, 0)
	check(sd_caster["mp"] == 620 and Rules.is_silenced(sd_foe) and int(sd_foe["silence_turns"]) == 2, "封魔扣MP180、持續2回合")
	check(not Rules.can_use_skill(sd_foe, "heal") and Rules.can_afford(sd_foe, "heal"), "封魔中MP足夠也不可用技能")
	check(Rules.apply_skill(sd_map, sd_foe, sd_foe, sd_units, "heal", null, 0)["effects"].is_empty() and sd_foe["mp"] == 400, "封魔中施放技能被擋、不扣MP")
	check(Rules.enemy_skill_decide(sd_map, sd_foe, sd_units).is_empty(), "封魔中敵AI不放技能")
	check(Rules.damage(sd_map, sd_foe, sd_ally) == 30, "封魔中普通攻擊照常（攻8-防5）")
	# 封魔持續以目標行動回合計：2個目標回合後消失
	Rules.clear_debuff_fresh(sd_units, "enemy"); Rules.tick_debuffs(sd_units, "enemy")
	check(Rules.is_silenced(sd_foe) and int(sd_foe["silence_turns"]) == 1, "封魔第1個目標回合後剩1回合")
	Rules.tick_debuffs(sd_units, "enemy")
	check(not Rules.is_silenced(sd_foe), "封魔2個目標回合後消失")
	# 詛咒符封魔持續+1；護盾／掩護不擋封魔、掩護不消耗
	sd_caster["items"] = ["curse_talisman"]; sd_foe["shield_turns"] = 2; sd_foe["covered_by"] = sd_foe2
	Rules.apply_skill(sd_map, sd_caster, sd_foe, sd_units, "silence", null, 0)
	check(int(sd_foe["silence_turns"]) == 3 and Rules.has_shield(sd_foe) and sd_foe["covered_by"] == sd_foe2, "詛咒符封魔3回合、護盾掩護不擋不消耗")
	sd_caster["items"] = []; sd_foe["shield_turns"] = 0; sd_foe["covered_by"] = null
	# 淨化順序：定身＞封魔＞緩速；聖光全解含封魔
	sd_ally["rooted_turns"] = 1; Rules.apply_silence(sd_ally); Rules.apply_slow(sd_ally, 2, 2)
	check(Rules.negative_statuses(sd_ally) == ["rooted", "silence", "slow"], "負面清單含封魔、順序定身＞封魔＞緩速")
	check(Rules.cleanse_negative(sd_ally, 2) == ["定身", "封魔"] and Rules.is_slowed(sd_ally), "淨化依序解除定身封魔")
	Rules.cleanse_negative(sd_ally, 99)
	# 隱匿不可選封魔；不合法不扣MP
	sd_foe["silence_turns"] = 0; sd_foe["hidden"] = true; sd_foe["hidden_anywhere"] = true
	check(sd_foe not in Rules.skill_targets(sd_map, sd_caster, sd_units, "silence"), "封魔不可選隱匿敵人")
	sd_foe["hidden"] = false; sd_foe["hidden_anywhere"] = false; sd_caster["mp"] = 800
	check(Rules.apply_skill(sd_map, sd_caster, sd_ally, sd_units, "silence", null, 0)["effects"].is_empty() and sd_caster["mp"] == 800, "封魔對隊友不合法、不扣MP")
	# 衰弱領域中心：射程0-3含自身、中心非牆格、城牆後不可選、區域無敵人也可預先鋪
	var sd_centers := Rules.decay_center_tiles(sd_map, sd_caster)
	check(Vector2i(2, 2) in sd_centers and Vector2i(5, 2) in sd_centers and Vector2i(6, 2) not in sd_centers, "衰弱領域中心射程0-3含自身")
	check(Vector2i(3, 2) not in Rules.decay_center_tiles(sd_map, sd_caster, {Vector2i(3, 2): {"team": "enemy", "turns": 2, "kind": "city"}}), "衰弱領域中心不可選牆格")
	check(Vector2i(4, 2) not in Rules.decay_center_tiles(sd_map, sd_caster, {Vector2i(3, 2): {"team": "enemy", "turns": 2, "kind": "city"}}), "衰弱領域中心被城牆阻擋直線")
	# 施放：扣MP300、3×3持續2回合、區域內敵人防-4、隊友與區域外不受影響
	var sd_zones := {}
	var sd_res := Rules.apply_skill(sd_map, sd_caster, sd_caster, sd_units, "decay_field", null, 0, Vector2i(4, 2), {}, {}, {}, {}, {}, {}, sd_zones)
	check(sd_caster["mp"] == 500 and sd_zones.size() == 9 and sd_res["decay_zones"] == sd_zones, "衰弱領域扣MP300、3×3格、回傳decay_zones")
	check(Rules.defense_total(sd_map, sd_foe, sd_zones) == 10 and Rules.defense_total(sd_map, sd_foe2, sd_zones) == 50, "衰弱領域內敵人防禦-4")
	check(Rules.defense_total(sd_map, sd_ally, sd_zones) == 50 and Rules.defense_total(sd_map, sd_caster, sd_zones) == 30, "衰弱領域隊友與區域外不受影響")
	check(Rules.damage(sd_map, sd_ally, sd_foe, {}, sd_zones) == 100 and Rules.damage(sd_map, sd_ally, sd_foe) == 60, "衰弱領域普通攻擊傷害反映防-4")
	check(Rules.skill_damage(sd_map, sd_ally, sd_foe, "thrust", {}, sd_zones) == 70, "衰弱領域技能傷害反映防-4")
	# 離開失效、站入生效（以當下位置判定）
	sd_foe["pos"] = Vector2i(7, 2)
	check(Rules.defense_total(sd_map, sd_foe, sd_zones) == 50, "離開衰弱領域防禦恢復")
	sd_foe["pos"] = Vector2i(3, 1)
	check(Rules.defense_total(sd_map, sd_foe, sd_zones) == 10, "站入衰弱領域防禦下降")
	sd_foe["pos"] = Vector2i(4, 2)
	# 與破甲取較強不疊加；鐵壁增益相抵
	Rules.apply_def_down(sd_foe)
	check(Rules.defense_total(sd_map, sd_foe, sd_zones) == 10, "衰弱領域與破甲不疊加（防5-4）")
	Rules.apply_buff(sd_foe, "def", 40)
	check(Rules.defense_total(sd_map, sd_foe, sd_zones) == 50, "鐵壁防+4與衰弱領域相抵")
	sd_foe["def_down_turns"] = 0; sd_foe["def_down_amount"] = 0; sd_foe["def_up_turns"] = 0; sd_foe["def_up_amount"] = 0
	# 淨化不解除領域（非人身狀態）
	Rules.cleanse_negative(sd_foe, 99)
	check(Rules.in_decay_zone(sd_foe, sd_zones), "淨化不解除衰弱領域")
	# 陷阱／反擊傷害吃領域防-4
	var sd_trap := {"team": "ally", "turns": 2, "atk": 100, "mult": 1.0, "root_turns": 1}
	check(Rules.trap_damage(sd_map, sd_trap, sd_foe, sd_zones) == 120 and Rules.trap_damage(sd_map, sd_trap, sd_foe) == 80, "陷阱傷害吃衰弱領域防-4")
	sd_foe2["stance"] = true; sd_ally["pos"] = Vector2i(4, 1)
	var sd_foe_zones := {Vector2i(4, 1): {"enemy": {"turns": 2, "amount": 40}}}
	check(Rules.counter_damage(sd_map, sd_foe2, sd_ally, {}, sd_foe_zones) == 35 and Rules.counter_damage(sd_map, sd_foe2, sd_ally) == 15, "反擊傷害吃衰弱領域防-4")
	sd_foe2["stance"] = false; sd_ally["pos"] = Vector2i(3, 3)
	# 持續遞減2回合消失；詛咒符+1；重複施放刷新不疊加幅度
	Rules.tick_decay_zones(sd_zones)
	check(int(sd_zones[Vector2i(4, 2)]["ally"]["turns"]) == 1, "衰弱領域第1回合後剩1回合")
	Rules.tick_decay_zones(sd_zones)
	check(sd_zones.is_empty() and Rules.defense_total(sd_map, sd_foe, sd_zones) == 50, "衰弱領域2回合後消失")
	sd_caster["items"] = ["curse_talisman"]; sd_caster["mp"] = 800
	Rules.apply_skill(sd_map, sd_caster, sd_caster, sd_units, "decay_field", null, 0, Vector2i(4, 2), {}, {}, {}, {}, {}, {}, sd_zones)
	check(int(sd_zones[Vector2i(4, 2)]["ally"]["turns"]) == 3, "詛咒符衰弱領域持續+1共3回合")
	Rules.apply_skill(sd_map, sd_caster, sd_caster, sd_units, "decay_field", null, 0, Vector2i(4, 2), {}, {}, {}, {}, {}, {}, sd_zones)
	check(Rules.decay_zone_amount(sd_foe, sd_zones) == 40, "衰弱領域重複施放幅度不疊加")
	sd_caster["items"] = []
	# 兩隊領域重疊互不覆蓋、各傷對方
	var sd_e_caster := sd_caster.duplicate(); sd_e_caster["team"] = "enemy"; sd_e_caster["pos"] = Vector2i(6, 2); sd_e_caster["mp"] = 800
	Rules.apply_skill(sd_map, sd_e_caster, sd_e_caster, [sd_e_caster, sd_ally], "decay_field", null, 0, Vector2i(4, 2), {}, {}, {}, {}, {}, {}, sd_zones)
	check(sd_zones[Vector2i(4, 2)].has("ally") and sd_zones[Vector2i(4, 2)].has("enemy"), "兩隊衰弱領域重疊互不覆蓋")
	check(Rules.in_decay_zone(sd_foe, sd_zones) and Rules.in_decay_zone(sd_ally, sd_zones), "重疊領域各傷對方單位")
	# 不合法不扣MP：中心射程外
	sd_caster["mp"] = 800
	check(Rules.apply_skill(sd_map, sd_caster, sd_caster, sd_units, "decay_field", null, 0, Vector2i(7, 2), {}, {}, {}, {}, {}, {}, sd_zones)["effects"].is_empty() and sd_caster["mp"] == 800, "衰弱領域中心射程外不合法、不扣MP")
	check(Data.skill_by_id("詛咒師_4")["implemented"] == "silence" and Data.skill_by_id("詛咒師_6")["implemented"] == "decay_field", "詛咒師4／6階目錄接通戰鬥效果")
	# 敵AI封魔：治療師優先；目標沒技能／放不起不封；已封魔不重複
	var sd_ai := sd_caster.duplicate(); sd_ai["team"] = "enemy"; sd_ai["pos"] = Vector2i(2, 2); sd_ai["mp"] = 800; sd_ai["skills"] = ["silence"]
	var sd_p_healer := sd_foe.duplicate(); sd_p_healer["team"] = "ally"; sd_p_healer["pos"] = Vector2i(4, 2); sd_p_healer["silence_turns"] = 0
	var sd_p_sword := sd_ally.duplicate(); sd_p_sword["pos"] = Vector2i(3, 2); sd_p_sword["mp"] = 300; sd_p_sword["max_mp"] = 300
	var sd_dec := Rules.enemy_skill_decide(sd_map, sd_ai, [sd_ai, sd_p_healer, sd_p_sword])
	check(String(sd_dec.get("skill", "")) == "silence" and sd_dec.get("target", {}) == sd_p_healer, "敵AI封魔優先治療師")
	sd_p_healer["skills"] = []; sd_p_sword["skills"] = []
	check(Rules.enemy_skill_decide(sd_map, sd_ai, [sd_ai, sd_p_healer, sd_p_sword]).is_empty(), "敵AI封魔目標沒技能不封")
	sd_p_healer["skills"] = ["heal"]; sd_p_healer["mp"] = 0
	check(Rules.enemy_skill_decide(sd_map, sd_ai, [sd_ai, sd_p_healer]).is_empty(), "敵AI封魔目標放不起技能不封")
	sd_p_healer["mp"] = 400; sd_p_healer["silence_turns"] = 2
	check(Rules.enemy_skill_decide(sd_map, sd_ai, [sd_ai, sd_p_healer]).is_empty(), "敵AI封魔已封魔不重複")
	sd_p_healer["silence_turns"] = 0
	# 敵AI衰弱領域：3×3內2名才放、1名不放、已在領域內不重複
	sd_ai["skills"] = ["decay_field"]
	sd_p_sword["pos"] = Vector2i(5, 1); sd_p_sword["hp"] = 300
	sd_dec = Rules.enemy_skill_decide(sd_map, sd_ai, [sd_ai, sd_p_healer, sd_p_sword])
	check(String(sd_dec.get("skill", "")) == "decay_field", "敵AI衰弱領域3×3內2名敵人")
	check(Rules.enemy_skill_decide(sd_map, sd_ai, [sd_ai, sd_p_healer]).is_empty(), "敵AI衰弱領域單名不放")
	var sd_ai_zones := {}
	for p in Rules.decay_area_tiles(sd_map, Vector2i(4, 2)):
		sd_ai_zones[p] = {"enemy": {"turns": 2, "amount": 40}}
	check(Rules.enemy_skill_decide(sd_map, sd_ai, [sd_ai, sd_p_healer, sd_p_sword], {}, {}, {}, sd_ai_zones).is_empty(), "敵AI衰弱領域已覆蓋不重複")

	# ---- 獵場（遊俠7）／隕石（法師7）／英雄史詩（祝福者7）----
	var t7_map := [
		".........",
		".FF......",
		".F..W.R..",
		".........",
		".........",
	]
	check(Rules.skill_def("hunting_ground")["mp"] == 300 and Rules.skill_def("meteor")["mp"] == 380 and Rules.skill_def("hero_epic")["mp"] == 350, "七階三招MP30／38／35")
	check(Data.skill_by_id("遊俠_7")["implemented"] == "hunting_ground" and Data.skill_by_id("元素法師_7")["implemented"] == "meteor" and Data.skill_by_id("祝福者_7")["implemented"] == "hero_epic", "遊俠7／法師7／祝福者7目錄接通戰鬥效果")
	# 獵場：全場標記所有存活敵人（含隱匿者、不含倒地），我方地形自由1回合
	var hg_ranger := {"name": "遊俠", "team": "ally", "pos": Vector2i(0, 2), "hp": 200, "max_hp": 200, "mp": 900, "max_mp": 900, "atk": 100, "def": 30, "move": 6, "min_range": 2, "max_range": 3, "healer": false, "skills": ["hunting_ground"], "items": []}
	var hg_ally := {"name": "隊友", "team": "ally", "pos": Vector2i(0, 1), "hp": 260, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 2, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": []}
	var hg_foe := {"name": "敵甲", "team": "enemy", "pos": Vector2i(6, 2), "hp": 300, "max_hp": 300, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": []}
	var hg_foe2 := {"name": "敵乙", "team": "enemy", "pos": Vector2i(8, 0), "hp": 300, "max_hp": 300, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": [], "hidden": true, "hidden_anywhere": true}
	var hg_down := {"name": "倒地敵", "team": "enemy", "pos": Vector2i(8, 4), "hp": 0, "max_hp": 300, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": []}
	var hg_units := [hg_ranger, hg_ally, hg_foe, hg_foe2, hg_down]
	var hg_targets := Rules.skill_targets(t7_map, hg_ranger, hg_units, "hunting_ground")
	check(hg_foe in hg_targets and hg_foe2 in hg_targets and hg_ally not in hg_targets and hg_down not in hg_targets, "獵場目標為全場存活敵人（含隱匿、不含倒地）")
	check(Rules.apply_skill(t7_map, hg_ranger, hg_foe, hg_units, "hunting_ground", null, 0)["effects"].is_empty() and hg_ranger["mp"] == 900, "獵場點敵人不合法、不扣MP（點自身施放）")
	Rules.apply_skill(t7_map, hg_ranger, hg_ranger, hg_units, "hunting_ground", null, 0)
	check(hg_ranger["mp"] == 600 and Rules.is_marked(hg_foe) and Rules.is_marked(hg_foe2) and int(hg_foe["marked_turns"]) == 2 and int(hg_foe["marked_amount"]) == 30, "獵場扣MP300、全場敵人標記+3持續2回合")
	check(Rules.is_terrain_free(hg_ranger) and Rules.is_terrain_free(hg_ally) and not Rules.is_terrain_free(hg_foe), "獵場我方全體地形自由、敵方不受惠")
	check(Rules.marked_bonus(hg_ally, hg_foe) == 30 and Rules.marked_bonus(hg_foe2, hg_foe) == 0, "獵場標記加成只給標記者一方")
	# 地形自由：森林成本視為1（移動2可連進兩格森林）、泥濘+1抵銷
	check(Rules.move_range(t7_map, hg_ally, hg_units).has(Vector2i(2, 1)), "獵場地形自由森林成本1")
	var hg_mud := {Vector2i(1, 2): {"turns": 2}}
	hg_ally["pos"] = Vector2i(0, 2); hg_ally["move"] = 1
	check(Rules.move_range(t7_map, hg_ally, hg_units, {}, hg_mud).has(Vector2i(1, 2)), "獵場地形自由泥濘成本抵銷")
	Rules.tick_statuses(hg_units)
	check(not Rules.is_terrain_free(hg_ally) and int(hg_foe["marked_turns"]) == 1, "獵場地形自由1回合到期、標記剩1回合")
	check(not Rules.move_range(t7_map, hg_ally, hg_units, {}, hg_mud).has(Vector2i(1, 2)), "地形自由到期後泥濘成本恢復")
	# 重複施放標記刷新不疊加；無敵人不可放
	Rules.apply_skill(t7_map, hg_ranger, hg_ranger, hg_units, "hunting_ground", null, 0)
	check(int(hg_foe["marked_amount"]) == 30 and int(hg_foe["marked_turns"]) == 2, "獵場重複施放標記刷新不疊加")
	hg_ranger["mp"] = 900
	check(Rules.apply_skill(t7_map, hg_ranger, hg_ranger, [hg_ranger, hg_ally], "hunting_ground", null, 0)["effects"].is_empty() and hg_ranger["mp"] == 900, "獵場無敵人不可放、不扣MP")
	# 敵AI獵場：未標記敵人>=2且我方>=2才放、已標記不重複、單名敵人不放
	var hg_ai := hg_ranger.duplicate(); hg_ai["team"] = "enemy"; hg_ai["pos"] = Vector2i(8, 2); hg_ai["mp"] = 900
	var hg_ai_mate := hg_foe.duplicate(); hg_ai_mate["pos"] = Vector2i(7, 2); hg_ai_mate["marked_turns"] = 0; hg_ai_mate["marked_amount"] = 0
	var hg_p1 := hg_ally.duplicate(); hg_p1["pos"] = Vector2i(0, 1)
	var hg_p2 := hg_ally.duplicate(); hg_p2["name"] = "隊友2"; hg_p2["pos"] = Vector2i(0, 3)
	check(String(Rules.enemy_skill_decide(t7_map, hg_ai, [hg_ai, hg_ai_mate, hg_p1, hg_p2]).get("skill", "")) == "hunting_ground", "敵AI獵場未標記敵人2名")
	check(Rules.enemy_skill_decide(t7_map, hg_ai, [hg_ai, hg_ai_mate, hg_p1]).is_empty(), "敵AI獵場單名敵人不放")
	Rules.apply_mark(hg_p1, "enemy"); Rules.apply_mark(hg_p2, "enemy")
	check(Rules.enemy_skill_decide(t7_map, hg_ai, [hg_ai, hg_ai_mate, hg_p1, hg_p2]).is_empty(), "敵AI獵場已標記不重複")
	# 隕石：3×3高傷害只傷敵人、區域變焦土3回合（森林防禦加成消失）
	var mt_mage := {"name": "法師", "team": "ally", "pos": Vector2i(0, 3), "hp": 180, "max_hp": 180, "mp": 1000, "max_mp": 1000, "atk": 120, "def": 20, "move": 4, "min_range": 1, "max_range": 2, "healer": false, "skills": ["meteor"], "items": []}
	var mt_foe := {"name": "林中敵", "team": "enemy", "pos": Vector2i(1, 1), "hp": 300, "max_hp": 300, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": []}
	var mt_ally := {"name": "區內隊友", "team": "ally", "pos": Vector2i(3, 1), "hp": 260, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": []}
	var mt_units := [mt_mage, mt_foe, mt_ally]
	check(Vector2i(4, 3) in Rules.meteor_center_tiles(t7_map, mt_mage) and Vector2i(5, 3) not in Rules.meteor_center_tiles(t7_map, mt_mage), "隕石中心射程0-4")
	check(Rules.skill_damage(t7_map, mt_mage, mt_foe, "meteor") == 120, "隕石高傷害＝普通+6（攻12-防4-森林2+6）")
	check(Rules.apply_skill(t7_map, mt_mage, mt_mage, mt_units, "meteor", null, 0, Vector2i(8, 0))["effects"].is_empty() and mt_mage["mp"] == 1000, "隕石中心射程外不合法、不扣MP")
	var mt_scorched := {}
	var mt_res := Rules.apply_skill(t7_map, mt_mage, mt_mage, mt_units, "meteor", null, 0, Vector2i(2, 1), {}, {}, {}, {}, {}, {}, {}, mt_scorched)
	check(mt_mage["mp"] == 620 and mt_foe["hp"] == 180 and mt_ally["hp"] == 260, "隕石扣MP380、高傷害傷敵、隊友不受傷")
	mt_scorched = mt_res["scorched"]
	check(mt_scorched.has(Vector2i(1, 1)) and int(mt_scorched[Vector2i(1, 1)]["turns"]) == 3, "隕石區域變焦土3回合並回傳scorched")
	check(Rules.defense_total(t7_map, mt_foe, {}, mt_scorched) == 40 and Rules.defense_total(t7_map, mt_foe) == 60, "焦土格森林防禦加成消失")
	check(Rules.damage(t7_map, mt_ally, mt_foe, {}, {}, mt_scorched) == 70 and Rules.damage(t7_map, mt_ally, mt_foe) == 50, "焦土普通攻擊傷害反映防禦加成消失")
	# 焦土不上水域／岩石／牆格；與泥濘並存；持續遞減3回合消失
	var mt_sc2 := Rules.apply_scorched(t7_map, [Vector2i(4, 2), Vector2i(6, 2), Vector2i(0, 0)], {}, {Vector2i(0, 0): {"team": "ally", "turns": 2, "kind": "city"}})
	check(mt_sc2.is_empty(), "焦土不上水域岩石牆格")
	Rules.tick_scorched(mt_scorched); Rules.tick_scorched(mt_scorched)
	check(int(mt_scorched[Vector2i(1, 1)]["turns"]) == 1, "焦土第2回合後剩1回合")
	Rules.tick_scorched(mt_scorched)
	check(mt_scorched.is_empty() and Rules.defense_total(t7_map, mt_foe, {}, mt_scorched) == 60, "焦土3回合後消失、森林防禦恢復")
	# 純鋪焦土可施放不暴擊；護盾吸收隕石整次
	mt_mage["mp"] = 1000
	var mt_pure := Rules.apply_skill(t7_map, mt_mage, mt_mage, mt_units, "meteor", null, -1, Vector2i(0, 4), {}, {}, {}, {}, {}, {}, {}, {})
	check(not mt_pure["effects"].is_empty() and not bool(mt_pure["crit"]), "隕石純鋪焦土可施放、不暴擊")
	mt_foe["shield_turns"] = 2; mt_mage["mp"] = 1000
	Rules.apply_skill(t7_map, mt_mage, mt_mage, mt_units, "meteor", null, 0, Vector2i(2, 1), {}, {}, {}, {}, {}, {}, {}, {})
	check(mt_foe["hp"] == 180 and not Rules.has_shield(mt_foe), "護盾吸收隕石整次傷害")
	# 敵AI隕石：3×3內2名才放、單名殺不掉不放
	var mt_ai := mt_mage.duplicate(); mt_ai["team"] = "enemy"; mt_ai["pos"] = Vector2i(8, 4); mt_ai["mp"] = 1000
	var mt_p1 := mt_ally.duplicate(); mt_p1["pos"] = Vector2i(6, 3); mt_p1["hp"] = 260
	var mt_p2 := mt_ally.duplicate(); mt_p2["name"] = "隊友2"; mt_p2["pos"] = Vector2i(7, 3); mt_p2["hp"] = 260
	check(String(Rules.enemy_skill_decide(t7_map, mt_ai, [mt_ai, mt_p1, mt_p2]).get("skill", "")) == "meteor", "敵AI隕石3×3內2名敵人")
	check(Rules.enemy_skill_decide(t7_map, mt_ai, [mt_ai, mt_p1]).is_empty(), "敵AI隕石單名殺不掉不放")
	# 英雄史詩：全場我方攻+3防+4移動+2、2回合＋解除全部負面，敵方不受惠
	var ep_blesser := {"name": "祝福者", "team": "ally", "pos": Vector2i(0, 4), "hp": 200, "max_hp": 200, "mp": 1000, "max_mp": 1000, "atk": 70, "def": 30, "move": 5, "min_range": 1, "max_range": 2, "healer": false, "skills": ["hero_epic"], "items": []}
	var ep_ally := {"name": "隊友", "team": "ally", "pos": Vector2i(8, 0), "hp": 260, "max_hp": 260, "mp": 300, "max_mp": 300, "atk": 110, "def": 50, "move": 3, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": []}
	var ep_foe := {"name": "敵", "team": "enemy", "pos": Vector2i(8, 4), "hp": 300, "max_hp": 300, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": []}
	var ep_units := [ep_blesser, ep_ally, ep_foe]
	Rules.apply_poison(ep_ally); Rules.apply_slow(ep_ally, 20, 2); Rules.apply_silence(ep_ally); ep_ally["rooted_turns"] = 1
	check(Rules.apply_skill(t7_map, ep_blesser, ep_foe, ep_units, "hero_epic", null, 0)["effects"].is_empty() and ep_blesser["mp"] == 1000, "英雄史詩點敵人不合法、不扣MP（點自身施放）")
	Rules.apply_skill(t7_map, ep_blesser, ep_blesser, ep_units, "hero_epic", null, 0)
	check(ep_blesser["mp"] == 650 and Rules.buff_amount(ep_ally, "atk") == 30 and Rules.buff_amount(ep_ally, "def") == 40 and Rules.buff_amount(ep_ally, "move") == 2 and int(ep_ally["atk_up_turns"]) == 2, "英雄史詩扣MP350、全場我方攻+3防+4移動+2持續2回合")
	check(not Rules.has_negative(ep_ally), "英雄史詩解除全部負面（中毒緩速封魔定身）")
	check(Rules.buff_amount(ep_foe, "atk") == 0 and Rules.attack_total(t7_map, ep_ally) == 140 and Rules.defense_total(t7_map, ep_ally) == 90, "英雄史詩敵方不受惠、攻防總值反映增益")
	check(Rules.move_range(t7_map, ep_ally, ep_units).has(Vector2i(3, 0)), "英雄史詩移動+2擴大移動範圍")
	# 已有較強增益不蓋弱；祝福符持續+1；到期消失
	Rules.apply_buff(ep_ally, "atk", 50, 2)
	ep_blesser["items"] = ["bless_talisman"]; ep_blesser["mp"] = 1000
	Rules.apply_skill(t7_map, ep_blesser, ep_blesser, ep_units, "hero_epic", null, 0)
	check(Rules.buff_amount(ep_ally, "atk") == 50 and int(ep_ally["def_up_turns"]) == 3, "英雄史詩不蓋較強增益、祝福符持續+1")
	ep_blesser["items"] = []
	Rules.tick_statuses(ep_units); Rules.tick_statuses(ep_units); Rules.tick_statuses(ep_units)
	check(Rules.buff_amount(ep_ally, "def") == 0 and Rules.buff_amount(ep_ally, "move") == 0, "英雄史詩增益到期消失")
	# 敵AI英雄史詩：受惠隊友>=2且敵接近才放、單名隊友不放
	var ep_ai := ep_blesser.duplicate(); ep_ai["team"] = "enemy"; ep_ai["pos"] = Vector2i(8, 2); ep_ai["mp"] = 1000
	var ep_m1 := ep_foe.duplicate(); ep_m1["pos"] = Vector2i(7, 2)
	var ep_m2 := ep_foe.duplicate(); ep_m2["name"] = "敵2"; ep_m2["pos"] = Vector2i(8, 3)
	var ep_p := ep_ally.duplicate(); ep_p["pos"] = Vector2i(5, 2)
	check(String(Rules.enemy_skill_decide(t7_map, ep_ai, [ep_ai, ep_m1, ep_m2, ep_p]).get("skill", "")) == "hero_epic", "敵AI英雄史詩受惠隊友2名")
	check(Rules.enemy_skill_decide(t7_map, ep_ai, [ep_ai, ep_m1, ep_p]).is_empty(), "敵AI英雄史詩單名隊友不放")

	# ---- 命運逆轉（詛咒師7）----
	check(Rules.skill_def("fate_reversal")["mp"] == 350 and Data.skill_by_id("詛咒師_7")["implemented"] == "fate_reversal", "命運逆轉MP35、目錄接通戰鬥效果")
	var fr_curser := {"name": "詛咒師", "team": "ally", "pos": Vector2i(0, 2), "hp": 200, "max_hp": 200, "mp": 1000, "max_mp": 1000, "atk": 80, "def": 30, "move": 5, "min_range": 1, "max_range": 2, "healer": false, "skills": ["fate_reversal"], "items": []}
	var fr_foe := {"name": "受祝福敵", "team": "enemy", "pos": Vector2i(4, 2), "hp": 300, "max_hp": 300, "mp": 200, "max_mp": 200, "atk": 110, "def": 50, "move": 4, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": []}
	var fr_plain := {"name": "無增益敵", "team": "enemy", "pos": Vector2i(2, 2), "hp": 300, "max_hp": 300, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": []}
	var fr_far := {"name": "遠敵", "team": "enemy", "pos": Vector2i(6, 2), "hp": 300, "max_hp": 300, "mp": 200, "max_mp": 200, "atk": 100, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": []}
	Rules.apply_buff(fr_foe, "atk", 30, 2); Rules.apply_buff(fr_foe, "def", 40, 3); Rules.apply_buff(fr_foe, "move", 2, 1)
	fr_foe["shield_turns"] = 2; fr_far["shield_turns"] = 2
	var fr_units := [fr_curser, fr_foe, fr_plain, fr_far]
	var fr_targets := Rules.skill_targets(t7_map, fr_curser, fr_units, "fate_reversal")
	check(fr_foe in fr_targets and fr_plain not in fr_targets and fr_far not in fr_targets, "命運逆轉射程1-4、只選有增益或護盾的敵人")
	check(Vector2i(4, 2) in Rules.skill_tiles(t7_map, fr_curser, "fate_reversal") and Vector2i(5, 2) not in Rules.skill_tiles(t7_map, fr_curser, "fate_reversal"), "命運逆轉顯示範圍1-4")
	fr_curser["items"] = ["eagle_eye_lens"]
	check(fr_far not in Rules.skill_targets(t7_map, fr_curser, fr_units, "fate_reversal"), "命運逆轉鷹眼射程1-5仍搆不到6格")
	fr_far["pos"] = Vector2i(5, 2)
	check(fr_far in Rules.skill_targets(t7_map, fr_curser, fr_units, "fate_reversal"), "命運逆轉鷹眼透鏡射程+1")
	fr_curser["items"] = []
	check(Rules.apply_skill(t7_map, fr_curser, fr_plain, fr_units, "fate_reversal", null, 0)["effects"].is_empty() and fr_curser["mp"] == 1000, "命運逆轉無增益目標不合法、不扣MP")
	var fr_atk_before := Rules.attack_total(t7_map, fr_foe)
	var fr_def_before := Rules.defense_total(t7_map, fr_foe)
	Rules.apply_skill(t7_map, fr_curser, fr_foe, fr_units, "fate_reversal", null, 0)
	check(fr_curser["mp"] == 650 and Rules.buff_amount(fr_foe, "atk") == 0 and Rules.buff_amount(fr_foe, "def") == 0 and Rules.buff_amount(fr_foe, "move") == 0 and not Rules.has_shield(fr_foe), "命運逆轉扣MP350、增益全清、護盾消除")
	check(Rules.atk_down_amount(fr_foe) == 30 and Rules.def_down_amount(fr_foe) == 40 and Rules.slow_amount(fr_foe) == 2, "命運逆轉等量轉減益（攻-3防-4移動-2）")
	check(int(fr_foe["atk_down_turns"]) == 2 and int(fr_foe["def_down_turns"]) == 3 and int(fr_foe["slow_turns"]) == 1, "命運逆轉減益持續＝原增益剩餘回合")
	check(Rules.attack_total(t7_map, fr_foe) == fr_atk_before - 60 and Rules.defense_total(t7_map, fr_foe) == fr_def_before - 80, "命運逆轉攻防總值由+轉-（擺盪兩倍幅度）")
	check(not Rules.has_reversible_buff(fr_foe) and fr_foe not in Rules.skill_targets(t7_map, fr_curser, fr_units, "fate_reversal"), "命運逆轉後無增益不可再選")
	# 詛咒符：轉換出的減益持續+1；與既有較強減益取較強
	var fr_foe2 := fr_plain.duplicate(); fr_foe2["pos"] = Vector2i(3, 2)
	Rules.apply_buff(fr_foe2, "atk", 20, 2); Rules.apply_atk_down(fr_foe2, 30, 1); fr_foe2["shield_turns"] = 1
	fr_curser["items"] = ["curse_talisman"]; fr_curser["mp"] = 1000
	Rules.apply_skill(t7_map, fr_curser, fr_foe2, [fr_curser, fr_foe2], "fate_reversal", null, 0)
	check(Rules.atk_down_amount(fr_foe2) == 30 and int(fr_foe2["atk_down_turns"]) == 3 and not Rules.has_shield(fr_foe2), "命運逆轉詛咒符減益+1回合、既有較強減益不被蓋弱")
	fr_curser["items"] = []
	# 只有護盾也可選；狀態型正面效果（不動如山／血怒）不轉不消除、單獨存在不可選
	var fr_foe3 := fr_plain.duplicate(); fr_foe3["pos"] = Vector2i(3, 3); fr_foe3["shield_turns"] = 2
	check(fr_foe3 in Rules.skill_targets(t7_map, fr_curser, [fr_curser, fr_foe3], "fate_reversal"), "命運逆轉只有護盾也可選")
	fr_foe3["shield_turns"] = 0; fr_foe3["immovable_turns"] = 2; fr_foe3["blood_rage_turns"] = 2
	check(fr_foe3 not in Rules.skill_targets(t7_map, fr_curser, [fr_curser, fr_foe3], "fate_reversal"), "命運逆轉不動如山／血怒不算可逆轉增益")
	Rules.apply_buff(fr_foe3, "def", 40, 2); fr_curser["mp"] = 1000
	Rules.apply_skill(t7_map, fr_curser, fr_foe3, [fr_curser, fr_foe3], "fate_reversal", null, 0)
	check(Rules.def_down_amount(fr_foe3) == 40 and Rules.is_immovable(fr_foe3) and Rules.is_blood_raging(fr_foe3), "命運逆轉只轉數值增益、狀態型正面效果保留")
	# 城牆阻擋直線、隱匿不可選、封魔不可施放
	var fr_foe4 := fr_plain.duplicate(); fr_foe4["pos"] = Vector2i(4, 2); fr_foe4["shield_turns"] = 2
	var fr_walls := {Vector2i(2, 2): {"team": "enemy", "turns": 2, "kind": "city"}}
	check(fr_foe4 not in Rules.skill_targets(t7_map, fr_curser, [fr_curser, fr_foe4], "fate_reversal", fr_walls), "命運逆轉城牆阻擋直線")
	fr_walls[Vector2i(2, 2)]["kind"] = "earth"
	check(fr_foe4 in Rules.skill_targets(t7_map, fr_curser, [fr_curser, fr_foe4], "fate_reversal", fr_walls), "命運逆轉土牆不擋射擊")
	fr_foe4["hidden"] = true; fr_foe4["hidden_anywhere"] = true
	check(fr_foe4 not in Rules.skill_targets(t7_map, fr_curser, [fr_curser, fr_foe4], "fate_reversal"), "命運逆轉隱匿者不可選")
	fr_curser["mp"] = 1000
	check(Rules.apply_skill(t7_map, fr_curser, fr_foe4, [fr_curser, fr_foe4], "fate_reversal", null, 0)["effects"].is_empty() and fr_curser["mp"] == 1000, "命運逆轉直接施放隱匿目標被擋、不扣MP")
	fr_foe4["hidden"] = false; fr_foe4["hidden_anywhere"] = false
	Rules.apply_silence(fr_curser)
	check(Rules.apply_skill(t7_map, fr_curser, fr_foe4, [fr_curser, fr_foe4], "fate_reversal", null, 0)["effects"].is_empty() and fr_curser["mp"] == 1000, "命運逆轉封魔中不可施放")
	fr_curser["silence_turns"] = 0
	# 淨化可解轉換出的減益（攻下降／緩速／破甲皆在負面清單）
	check("攻擊下降" in Rules.cleanse_negative(fr_foe, 99) or Rules.atk_down_amount(fr_foe) == 0, "命運逆轉減益可被淨化解除")
	# 敵AI：增益總值>=6才放（英雄史詩全套／護盾+增益）、單一小增益不放、選最高值
	var fr_ai := fr_curser.duplicate(); fr_ai["team"] = "enemy"; fr_ai["pos"] = Vector2i(8, 2); fr_ai["mp"] = 1000
	var fr_p1 := fr_plain.duplicate(); fr_p1["team"] = "ally"; fr_p1["pos"] = Vector2i(5, 2)
	Rules.apply_buff(fr_p1, "atk", 30, 2); Rules.apply_buff(fr_p1, "def", 40, 2); Rules.apply_buff(fr_p1, "move", 2, 2)
	check(String(Rules.enemy_skill_decide(t7_map, fr_ai, [fr_ai, fr_p1]).get("skill", "")) == "fate_reversal", "敵AI命運逆轉英雄史詩全套增益")
	var fr_p2 := fr_plain.duplicate(); fr_p2["team"] = "ally"; fr_p2["pos"] = Vector2i(5, 3)
	Rules.apply_buff(fr_p2, "atk", 30, 2)
	check(Rules.enemy_skill_decide(t7_map, fr_ai, [fr_ai, fr_p2]).is_empty(), "敵AI命運逆轉單一小增益不放")
	fr_p2["shield_turns"] = 2
	check(String(Rules.enemy_skill_decide(t7_map, fr_ai, [fr_ai, fr_p2]).get("skill", "")) == "fate_reversal", "敵AI命運逆轉護盾+增益值得放")
	var fr_decide := Rules.enemy_skill_decide(t7_map, fr_ai, [fr_ai, fr_p1, fr_p2])
	check(fr_decide.get("target", {}) == fr_p1, "敵AI命運逆轉選增益總值最高者")


	# ---- 工具行動介面＋陷阱工具／路障工具基本效果（工具 2/10）----
	var tool_map := [
		".........",
		".FF..W...",
		".....W.R.",
		".........",
		".........",
	]
	var tl_sword := {"name": "劍士", "team": "ally", "job": "劍士", "pos": Vector2i(4, 2), "hp": 260, "max_hp": 260, "mp": 100, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": ["trap_tool", "barricade_tool"]}
	var tl_ranger := tl_sword.duplicate(); tl_ranger["job"] = "遊俠"; tl_ranger["skills"] = ["trap"]; tl_ranger["items"] = ["trap_tool"]
	check(Rules.usable_tools(tl_ranger).is_empty(), "工具專精遊俠已裝陷阱技能不另開工具行動")
	tl_ranger["skills"] = []
	check("trap_tool" in Rules.usable_tools(tl_ranger), "工具專精遊俠未裝陷阱技能給基本效果")
	check(Rules.usable_tools(tl_sword) == ["trap_tool", "barricade_tool"], "工具非專精裝備給工具行動（陷阱／路障）")
	var tl_mage := tl_sword.duplicate(); tl_mage["job"] = "元素法師"; tl_mage["skills"] = ["earth_wall"]; tl_mage["items"] = ["barricade_tool"]
	check(Rules.usable_tools(tl_mage).is_empty(), "工具專精法師已裝土牆不另開路障行動")
	tl_mage["skills"] = []
	check("barricade_tool" in Rules.usable_tools(tl_mage), "工具專精法師未裝土牆給路障基本效果")
	var tl_heavy := tl_sword.duplicate(); tl_heavy["job"] = "重裝"; tl_heavy["skills"] = ["city_wall"]; tl_heavy["items"] = ["barricade_tool"]
	check(Rules.usable_tools(tl_heavy).is_empty(), "工具專精重裝已裝城牆不另開路障行動")
	tl_heavy["skills"] = []
	check("barricade_tool" in Rules.usable_tools(tl_heavy), "工具專精重裝未裝城牆給路障基本效果")
	var tl_bare := tl_sword.duplicate(); tl_bare["items"] = []
	check(Rules.usable_tools(tl_bare).is_empty() and not Rules.can_use_tool(tl_bare, "trap_tool"), "工具未裝備不可用")
	# 封魔不擋工具、不扣 MP（封魔只擋技能）
	var tl_traps := {}
	var tl_walls := {}
	Rules.apply_silence(tl_sword)
	check(Rules.is_silenced(tl_sword) and Rules.can_use_tool(tl_sword, "trap_tool") and not Rules.can_use_skill(tl_sword, "thrust"), "封魔中可用工具、不可用技能")
	var tl_res := Rules.apply_tool(tool_map, tl_sword, [tl_sword], "trap_tool", Vector2i(3, 2), tl_walls, {}, tl_traps)
	check(not tl_res["effects"].is_empty() and tl_sword["mp"] == 100 and String(tl_traps[Vector2i(3, 2)]["kind"]) == "tool" and int(tl_traps[Vector2i(3, 2)]["turns"]) == 2, "封魔中陷阱工具放置成功、不扣MP、持續2回合")
	tl_sword["silence_turns"] = 0
	# 陷阱工具可放格：相鄰空格含冰面；水域（未凍）／有單位／牆／已有陷阱／2格外不可放
	var tl_foe := {"name": "敵", "team": "enemy", "job": "劍士", "pos": Vector2i(4, 1), "hp": 300, "max_hp": 300, "mp": 200, "max_mp": 200, "atk": 100, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": []}
	var tl_tiles := Rules.tool_tiles(tool_map, tl_sword, "trap_tool", [tl_sword, tl_foe], {Vector2i(4, 3): {"team": "ally", "turns": 2, "kind": "earth"}}, {Vector2i(5, 2): {"turns": 3}}, tl_traps)
	check(Vector2i(5, 2) in tl_tiles and Vector2i(4, 1) not in tl_tiles and Vector2i(4, 3) not in tl_tiles and Vector2i(3, 2) not in tl_tiles and Vector2i(2, 2) not in tl_tiles, "陷阱工具可放格：冰面可放，單位／牆／已有陷阱／2格外不可放")
	check(Vector2i(5, 2) not in Rules.tool_tiles(tool_map, tl_sword, "trap_tool", [tl_sword], {}, {}, {}), "陷阱工具未凍水域不可放")
	var tl_bad := Rules.apply_tool(tool_map, tl_sword, [tl_sword, tl_foe], "trap_tool", Vector2i(4, 1), {}, {}, tl_traps)
	check(tl_bad["effects"].is_empty() and tl_traps.size() == 1 and tl_sword["mp"] == 100, "陷阱工具放有單位格不合法、不生效不扣MP")
	tl_ranger["skills"] = ["trap"]
	check(Rules.apply_tool(tool_map, tl_ranger, [tl_ranger], "trap_tool", Vector2i(3, 2), {}, {}, {}).get("effects", [1]).is_empty(), "陷阱工具專精已裝技能直接呼叫也被擋（只加強原技能）")
	# 踩工具陷阱：固定12減防禦總值（防5→7傷）＋緩速移動-2（1回合）、非定身、陷阱消耗
	tl_foe["pos"] = Vector2i(3, 2)
	var tl_hit := Rules.check_trap(tool_map, tl_foe, tl_traps)
	check(not tl_hit.is_empty() and tl_foe["hp"] == 230 and Rules.slow_amount(tl_foe) == 2 and int(tl_foe.get("slow_turns", 0)) == 1 and int(tl_foe.get("rooted_turns", 0)) == 0 and tl_traps.is_empty(), "工具陷阱踩上12-防5=7傷＋緩速-2一回合、非定身、消耗")
	# 高防最少1傷；標記加成；不敗旗幟減輕；護盾吸收整次但緩速照常
	var tl_trap1 := {Vector2i(3, 2): {"team": "ally", "turns": 2, "kind": "tool", "damage": 120, "slow": 2, "slow_turns": 1}}
	var tl_tank := tl_foe.duplicate(); tl_tank["def"] = 200; tl_tank["hp"] = 300; tl_tank["slow"] = 0
	Rules.check_trap(tool_map, tl_tank, tl_trap1)
	check(tl_tank["hp"] == 290, "工具陷阱高防最少1傷")
	var tl_marked := tl_foe.duplicate(); tl_marked["hp"] = 300; tl_marked["slow"] = 0; tl_marked["items"] = []
	Rules.apply_mark(tl_marked, "ally")
	tl_trap1[Vector2i(3, 2)] = {"team": "ally", "turns": 2, "kind": "tool", "damage": 120, "slow": 2, "slow_turns": 1}
	Rules.check_trap(tool_map, tl_marked, tl_trap1)
	check(tl_marked["hp"] == 200, "工具陷阱吃標記加成（7+3=10傷）")
	var tl_banner := tl_foe.duplicate(); tl_banner["hp"] = 300; tl_banner["slow"] = 0; tl_banner["items"] = ["undefeated_banner"]; tl_banner["marked_turns"] = 0
	tl_trap1[Vector2i(3, 2)] = {"team": "ally", "turns": 2, "kind": "tool", "damage": 120, "slow": 2, "slow_turns": 1}
	Rules.check_trap(tool_map, tl_banner, tl_trap1)
	check(tl_banner["hp"] == 251, "工具陷阱不敗旗幟減輕（7傷→5傷）")
	var tl_shield := tl_foe.duplicate(); tl_shield["hp"] = 300; tl_shield["slow"] = 0; tl_shield["items"] = []; tl_shield["shield_turns"] = 2
	tl_trap1[Vector2i(3, 2)] = {"team": "ally", "turns": 2, "kind": "tool", "damage": 120, "slow": 2, "slow_turns": 1}
	Rules.check_trap(tool_map, tl_shield, tl_trap1)
	check(tl_shield["hp"] == 300 and not Rules.has_shield(tl_shield) and Rules.slow_amount(tl_shield) == 2, "工具陷阱護盾吸收整次、緩速照常")
	# 己方踩不觸發不消耗；舊技能陷阱字典（無 kind）行為不變；持續到期
	var tl_own := {Vector2i(4, 2): {"team": "ally", "turns": 2, "kind": "tool", "damage": 120, "slow": 2, "slow_turns": 1}}
	check(Rules.check_trap(tool_map, tl_sword, tl_own).is_empty() and tl_own.size() == 1, "工具陷阱己方踩不觸發不消耗")
	var tl_old := {Vector2i(3, 2): {"team": "ally", "turns": 2, "atk": 110, "mult": 1.0, "root_turns": 1}}
	var tl_victim := tl_foe.duplicate(); tl_victim["hp"] = 300; tl_victim["slow"] = 0; tl_victim["items"] = []; tl_victim["marked_turns"] = 0
	Rules.check_trap(tool_map, tl_victim, tl_old)
	check(tl_victim["hp"] == 210 and int(tl_victim.get("rooted_turns", 0)) == 1 and Rules.slow_amount(tl_victim) == 0, "舊技能陷阱字典無kind行為不變（中傷害9＋定身）")
	Rules.tick_traps(tl_own)
	check(int(tl_own[Vector2i(4, 2)]["turns"]) == 1, "工具陷阱持續遞減")
	Rules.tick_traps(tl_own)
	check(tl_own.is_empty(), "工具陷阱2回合到期消失")
	# 路障工具：相鄰1格（弱於土牆2格內）；冰面水域／岩石／單位／牆不可放
	tl_foe["pos"] = Vector2i(4, 1)
	var tl_btiles := Rules.tool_tiles(tool_map, tl_sword, "barricade_tool", [tl_sword, tl_foe], {Vector2i(4, 3): {"team": "ally", "turns": 2, "kind": "earth"}}, {Vector2i(5, 2): {"turns": 3}}, {})
	check(Vector2i(3, 2) in tl_btiles and Vector2i(5, 2) not in tl_btiles and Vector2i(4, 1) not in tl_btiles and Vector2i(4, 3) not in tl_btiles and Vector2i(2, 2) not in tl_btiles, "路障工具可放格：相鄰空格，冰面／單位／牆／2格外不可放（比照土牆地形、射程弱於土牆）")
	var tl_rock := tl_sword.duplicate(); tl_rock["pos"] = Vector2i(6, 2)
	check(Vector2i(7, 2) not in Rules.tool_tiles(tool_map, tl_rock, "barricade_tool", [tl_rock], {}, {}, {}), "路障工具岩石格不可放")
	var tl_bwalls := {}
	var tl_bres := Rules.apply_tool(tool_map, tl_sword, [tl_sword], "barricade_tool", Vector2i(3, 2), tl_bwalls, {}, {})
	check(not tl_bres["effects"].is_empty() and tl_sword["mp"] == 100 and String(tl_bwalls[Vector2i(3, 2)]["kind"]) == "barricade" and int(tl_bwalls[Vector2i(3, 2)]["turns"]) == 2, "路障工具放置成功、不扣MP、持續2回合")
	check(Rules.apply_tool(tool_map, tl_sword, [tl_sword], "barricade_tool", Vector2i(2, 2), tl_bwalls, {}, {})["effects"].is_empty() and tl_bwalls.size() == 1, "路障工具放2格外不合法、不生效")
	# 路障擋移動／擊退撞上比照牆格；不擋直線射擊、無掩護
	check(not Rules.move_range(tool_map, tl_sword, [tl_sword], tl_bwalls).has(Vector2i(3, 2)), "路障阻擋移動不可進入")
	tl_foe["pos"] = Vector2i(3, 2)
	check(Rules.knockback_result(tool_map, Vector2i(4, 2), tl_foe, [tl_foe], {Vector2i(2, 2): {"team": "ally", "turns": 2, "kind": "barricade"}})["blocked"], "擊退撞路障比照牆格擋住")
	var tl_line_walls := {Vector2i(5, 2): {"team": "ally", "turns": 2, "kind": "barricade"}}
	check(not Rules.line_blocked_by_wall(Vector2i(6, 2), Vector2i(4, 2), tl_line_walls), "路障不擋直線射擊")
	tl_line_walls[Vector2i(5, 2)]["kind"] = "city"
	check(Rules.line_blocked_by_wall(Vector2i(6, 2), Vector2i(4, 2), tl_line_walls), "對照城牆擋直線射擊")
	var tl_defender := tl_sword.duplicate(); tl_defender["pos"] = Vector2i(4, 2)
	var tl_attacker := tl_foe.duplicate(); tl_attacker["pos"] = Vector2i(6, 2)
	check(not Rules.wall_cover(tl_attacker, tl_defender, {Vector2i(5, 2): {"team": "ally", "turns": 2, "kind": "barricade"}}), "路障無掩護減半")
	Rules.tick_walls(tl_bwalls); Rules.tick_walls(tl_bwalls)
	check(tl_bwalls.is_empty(), "路障2回合到期消失")
	# 敵AI工具決策：陷阱打不到人敵接近中朝敵放；能打／已有己方陷阱／太遠不放
	var tl_ai := {"name": "敵劍士", "team": "enemy", "job": "劍士", "pos": Vector2i(6, 3), "hp": 260, "max_hp": 260, "mp": 200, "max_mp": 200, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": ["trap_tool"]}
	var tl_prey := tl_sword.duplicate(); tl_prey["pos"] = Vector2i(2, 3); tl_prey["items"] = []
	var tl_decide := Rules.enemy_tool_decide(tool_map, tl_ai, [tl_ai, tl_prey], {}, {}, {})
	check(String(tl_decide.get("tool", "")) == "trap_tool" and tl_decide.get("target_pos", Vector2i.ZERO) == Vector2i(5, 3), "敵AI陷阱工具打不到人朝敵方向放")
	var tl_ai_traps := {}
	Rules.apply_tool(tool_map, tl_ai, [tl_ai, tl_prey], "trap_tool", tl_decide["target_pos"], {}, {}, tl_ai_traps)
	check(String(tl_ai_traps[Vector2i(5, 3)]["kind"]) == "tool", "敵AI工具決策可實際放置")
	check(Rules.enemy_tool_decide(tool_map, tl_ai, [tl_ai, tl_prey], {}, {}, tl_ai_traps).is_empty(), "敵AI已有己方陷阱不重複放")
	tl_prey["pos"] = Vector2i(5, 3)
	check(Rules.enemy_tool_decide(tool_map, tl_ai, [tl_ai, tl_prey], {}, {}, {}).is_empty(), "敵AI陷阱工具打得到人不放（優先攻擊）")
	tl_ai["pos"] = Vector2i(8, 3); tl_prey["pos"] = Vector2i(1, 3)
	check(Rules.enemy_tool_decide(tool_map, tl_ai, [tl_ai, tl_prey], {}, {}, {}).is_empty(), "敵AI陷阱工具敵人太遠不放")
	var tl_ai_ranger := tl_ai.duplicate(); tl_ai_ranger["job"] = "遊俠"; tl_ai_ranger["skills"] = ["trap"]; tl_ai_ranger["pos"] = Vector2i(6, 3); tl_prey["pos"] = Vector2i(2, 3)
	check(Rules.enemy_tool_decide(tool_map, tl_ai_ranger, [tl_ai_ranger, tl_prey], {}, {}, {}).is_empty(), "敵AI專精已裝技能不另用工具")
	# 敵AI路障：低HP、近戰敵接近中朝敵放；滿血／遠攻敵人不放
	var tl_ai_mage := tl_ai.duplicate(); tl_ai_mage["job"] = "元素法師"; tl_ai_mage["items"] = ["barricade_tool"]; tl_ai_mage["pos"] = Vector2i(6, 3); tl_ai_mage["hp"] = 80; tl_ai_mage["max_hp"] = 200; tl_ai_mage["max_range"] = 2
	tl_prey["pos"] = Vector2i(3, 3); tl_prey["max_range"] = 1
	var tl_bdecide := Rules.enemy_tool_decide(tool_map, tl_ai_mage, [tl_ai_mage, tl_prey], {}, {}, {})
	check(String(tl_bdecide.get("tool", "")) == "barricade_tool" and tl_bdecide.get("target_pos", Vector2i.ZERO) == Vector2i(5, 3), "敵AI路障工具低HP朝近戰敵方向放")
	tl_ai_mage["hp"] = 200
	check(Rules.enemy_tool_decide(tool_map, tl_ai_mage, [tl_ai_mage, tl_prey], {}, {}, {}).is_empty(), "敵AI路障工具滿血不放")
	tl_ai_mage["hp"] = 80; tl_prey["max_range"] = 3
	check(Rules.enemy_tool_decide(tool_map, tl_ai_mage, [tl_ai_mage, tl_prey], {}, {}, {}).is_empty(), "敵AI路障工具對遠攻敵人不放（擋不住射擊）")


	# ---- 煙霧工具／繩索基本效果（工具 4/10）----
	var sr_map := [
		"..........",
		"..........",
		"..........",
		"..........",
		"..........",
		"..........",
		"..........",
	]
	var sr_caster := {"name": "劍士", "team": "ally", "job": "劍士", "pos": Vector2i(2, 3), "hp": 260, "max_hp": 260, "mp": 100, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": ["smoke_tool", "rope"]}
	var sr_ranger := sr_caster.duplicate(); sr_ranger["job"] = "遊俠"; sr_ranger["skills"] = ["forest_hide"]; sr_ranger["items"] = ["smoke_tool"]
	check(Rules.usable_tools(sr_ranger).is_empty(), "煙霧工具專精遊俠已裝林間隱匿不另開工具行動")
	sr_ranger["skills"] = []
	check("smoke_tool" in Rules.usable_tools(sr_ranger), "煙霧工具專精遊俠未裝隱匿給基本效果")
	var sr_ber := sr_caster.duplicate(); sr_ber["job"] = "狂戰"; sr_ber["skills"] = ["grapple_throw"]; sr_ber["items"] = ["rope"]
	check(Rules.usable_tools(sr_ber).is_empty(), "繩索專精狂戰已裝擒抱投擲不另開工具行動")
	sr_ber["skills"] = []
	check("rope" in Rules.usable_tools(sr_ber), "繩索專精狂戰未裝擒抱給基本效果")
	check(Rules.usable_tools(sr_caster) == ["smoke_tool", "rope"], "煙霧／繩索非專精裝備給工具行動")
	# 煙霧可選中心：射程1-3、十字須有敵人；城牆擋中心直線、土牆不擋；牆格／射程外不可選
	var sr_e1 := {"name": "敵1", "team": "enemy", "job": "劍士", "pos": Vector2i(4, 3), "hp": 300, "max_hp": 300, "mp": 100, "max_mp": 100, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": []}
	var sr_e2 := sr_e1.duplicate(); sr_e2["name"] = "敵2"; sr_e2["pos"] = Vector2i(5, 3)
	var sr_hidden := sr_e1.duplicate(); sr_hidden["name"] = "隱匿敵"; sr_hidden["pos"] = Vector2i(4, 2); sr_hidden["hidden"] = true; sr_hidden["hidden_anywhere"] = true
	var sr_ally := sr_caster.duplicate(); sr_ally["name"] = "隊友"; sr_ally["pos"] = Vector2i(4, 4); sr_ally["items"] = []
	var sr_units := [sr_caster, sr_e1, sr_e2, sr_hidden, sr_ally]
	var sr_tiles := Rules.tool_tiles(sr_map, sr_caster, "smoke_tool", sr_units, {}, {}, {})
	check(Vector2i(4, 3) in sr_tiles and Vector2i(2, 0) not in sr_tiles and Vector2i(6, 3) not in sr_tiles, "煙霧可選中心：射程1-3十字有敵人，十字無敵人／射程外不可選")
	check(Vector2i(4, 3) not in Rules.tool_tiles(sr_map, sr_caster, "smoke_tool", sr_units, {Vector2i(3, 3): {"team": "enemy", "turns": 2, "kind": "city"}}, {}, {}), "煙霧中心直線被城牆阻擋不可選")
	check(Vector2i(4, 3) in Rules.tool_tiles(sr_map, sr_caster, "smoke_tool", sr_units, {Vector2i(3, 3): {"team": "enemy", "turns": 2, "kind": "earth"}}, {}, {}), "煙霧土牆不擋中心直線")
	# 煙霧結算：十字敵人（含隱匿）攻擊-2持續2回合、隊友不受影響、不扣MP、傷害下降
	sr_e1["covered_by"] = sr_e2; sr_e1["shield_turns"] = 2
	var sr_res := Rules.apply_tool(sr_map, sr_caster, sr_units, "smoke_tool", Vector2i(4, 3), {}, {}, {})
	check(not sr_res["effects"].is_empty() and sr_caster["mp"] == 100 and Rules.atk_down_amount(sr_e1) == 20 and int(sr_e1["atk_down_turns"]) == 2 and Rules.atk_down_amount(sr_e2) == 20 and Rules.atk_down_amount(sr_hidden) == 20, "煙霧十字敵人攻擊-2持續2回合（掩護／護盾不擋、隱匿波及）、不扣MP")
	check(Rules.atk_down_amount(sr_ally) == 0 and Rules.damage(sr_map, sr_e1, sr_caster) == 40, "煙霧隊友十字內不受影響、敵人傷害下降（11-2-5=4）")
	# 已有較強弱化不被蓋弱；詛咒符不加持續（工具非技能）；不合法中心不生效
	Rules.apply_atk_down(sr_e2, 30, 2)
	sr_caster["items"] = ["smoke_tool", "rope", "curse_talisman"]
	Rules.apply_tool(sr_map, sr_caster, sr_units, "smoke_tool", Vector2i(4, 3), {}, {}, {})
	check(Rules.atk_down_amount(sr_e2) == 30 and int(sr_e1["atk_down_turns"]) == 2, "煙霧不蓋弱既有弱化-3、詛咒符不加持續")
	check(Rules.apply_tool(sr_map, sr_caster, sr_units, "smoke_tool", Vector2i(2, 0), {}, {}, {})["effects"].is_empty(), "煙霧十字無敵人中心不合法、不生效")
	sr_caster["items"] = ["smoke_tool", "rope"]
	# 繩索可選目標：射程2-4、貼身／射程外／不動如山／隱匿不可選；城牆擋直線
	var rp_foe := sr_e1.duplicate(); rp_foe["pos"] = Vector2i(6, 3); rp_foe["covered_by"] = null; rp_foe["shield_turns"] = 0
	var rp_adj := sr_e1.duplicate(); rp_adj["pos"] = Vector2i(3, 3)
	var rp_far := sr_e1.duplicate(); rp_far["pos"] = Vector2i(7, 3)
	var rp_imm := sr_e1.duplicate(); rp_imm["pos"] = Vector2i(2, 6); rp_imm["immovable_turns"] = 2
	var rp_hidden := sr_e1.duplicate(); rp_hidden["pos"] = Vector2i(5, 5); rp_hidden["hidden"] = true; rp_hidden["hidden_anywhere"] = true
	var rp_units := [sr_caster, rp_foe, rp_adj, rp_far, rp_imm, rp_hidden]
	var rp_targets := Rules.tool_targets(sr_map, sr_caster, "rope", rp_units, {}, {})
	check(rp_foe in rp_targets and rp_adj not in rp_targets and rp_far not in rp_targets and rp_imm not in rp_targets and rp_hidden not in rp_targets, "繩索可選目標：射程2-4，貼身／射程外／不動如山／隱匿不可選")
	check(Vector2i(6, 3) in Rules.tool_tiles(sr_map, sr_caster, "rope", rp_units, {}, {}, {}), "繩索選格為目標敵人格")
	check(rp_foe not in Rules.tool_targets(sr_map, sr_caster, "rope", rp_units, {Vector2i(4, 3): {"team": "enemy", "turns": 2, "kind": "city"}}, {}), "繩索城牆擋直線不可選")
	# 繩索結算：拉近2格、不扣MP、無傷害；距離2只拉1格停在相鄰
	var rp_res := Rules.apply_tool(sr_map, sr_caster, rp_units, "rope", Vector2i(6, 3), {}, {}, {})
	check(not rp_res["effects"].is_empty() and rp_foe["pos"] == Vector2i(4, 3) and rp_foe["hp"] == 300 and sr_caster["mp"] == 100, "繩索拉近2格、無傷害、不扣MP")
	var rp_near := sr_e1.duplicate(); rp_near["pos"] = Vector2i(4, 3)
	Rules.apply_tool(sr_map, sr_caster, [sr_caster, rp_near], "rope", Vector2i(4, 3), {}, {}, {})
	check(rp_near["pos"] == Vector2i(3, 3), "繩索距離2只拉1格、停在相鄰不進施放者格")
	# 斜向拉近：逐步縮短距離（差距大軸優先）
	var rp_diag := sr_e1.duplicate(); rp_diag["pos"] = Vector2i(4, 5)
	check(Rules.rope_pull_result(sr_map, sr_caster, rp_diag, [sr_caster, rp_diag])["pos"] == Vector2i(3, 4), "繩索斜向逐步拉近落點正確")
	# 被擋住停在前一格（只拉1格仍可選）；落點全擋不可選
	var rp_blocker := sr_ally.duplicate(); rp_blocker["pos"] = Vector2i(4, 3)
	var rp_blocked := sr_e1.duplicate(); rp_blocked["pos"] = Vector2i(6, 3)
	check(rp_blocked in Rules.tool_targets(sr_map, sr_caster, "rope", [sr_caster, rp_blocked, rp_blocker], {}, {}), "繩索被擋只拉1格仍可選")
	Rules.apply_tool(sr_map, sr_caster, [sr_caster, rp_blocked, rp_blocker], "rope", Vector2i(6, 3), {}, {}, {})
	check(rp_blocked["pos"] == Vector2i(5, 3), "繩索拉近被單位擋住停在前一格")
	var rp_walled := sr_e1.duplicate(); rp_walled["pos"] = Vector2i(6, 3)
	check(rp_walled not in Rules.tool_targets(sr_map, sr_caster, "rope", [sr_caster, rp_walled], {Vector2i(5, 3): {"team": "enemy", "turns": 2, "kind": "earth"}}, {}), "繩索落點被土牆全擋不可選")
	# 落點踩陷阱／站入聖光領域照常結算
	var rp_trap_foe := sr_e1.duplicate(); rp_trap_foe["pos"] = Vector2i(6, 3); rp_trap_foe["covered_by"] = null; rp_trap_foe["shield_turns"] = 0
	var rp_traps := {Vector2i(4, 3): {"team": "ally", "turns": 2, "kind": "tool", "damage": 120, "slow": 2, "slow_turns": 1}}
	Rules.apply_tool(sr_map, sr_caster, [sr_caster, rp_trap_foe], "rope", Vector2i(6, 3), {}, {}, rp_traps)
	check(rp_trap_foe["pos"] == Vector2i(4, 3) and rp_trap_foe["hp"] == 230 and Rules.slow_amount(rp_trap_foe) == 2 and rp_traps.is_empty(), "繩索拉上工具陷阱照常觸發（12-防5=7傷＋緩速）")
	var rp_holy_foe := sr_e1.duplicate(); rp_holy_foe["pos"] = Vector2i(6, 3); rp_holy_foe["hp"] = 200
	var rp_holy := {Vector2i(4, 3): {"enemy": {"turns": 2, "heal": 60}}}
	Rules.apply_tool(sr_map, sr_caster, [sr_caster, rp_holy_foe], "rope", Vector2i(6, 3), {}, {}, {}, {}, {}, rp_holy)
	check(rp_holy_foe["pos"] == Vector2i(4, 3) and rp_holy_foe["hp"] == 260, "繩索拉入聖光領域照常回復")
	# 敵AI：煙霧十字≥2且打不到人時放、打得到人滿血不放；繩索拉遠攻敵人進距離2、近戰不拉
	var sr_ai := {"name": "敵劍士", "team": "enemy", "job": "劍士", "pos": Vector2i(5, 3), "hp": 260, "max_hp": 260, "mp": 200, "max_mp": 200, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": ["smoke_tool"]}
	var sr_prey1 := sr_caster.duplicate(); sr_prey1["pos"] = Vector2i(3, 3); sr_prey1["items"] = []
	var sr_prey2 := sr_caster.duplicate(); sr_prey2["pos"] = Vector2i(3, 4); sr_prey2["items"] = []
	var sr_decide := Rules.enemy_tool_decide(sr_map, sr_ai, [sr_ai, sr_prey1, sr_prey2], {}, {}, {})
	check(String(sr_decide.get("tool", "")) == "smoke_tool" and sr_decide.get("target_pos", Vector2i.ZERO) == Vector2i(3, 3), "敵AI煙霧十字覆蓋2人且打不到人時施放")
	sr_prey1["pos"] = Vector2i(4, 3)
	check(Rules.enemy_tool_decide(sr_map, sr_ai, [sr_ai, sr_prey1, sr_prey2], {}, {}, {}).is_empty(), "敵AI煙霧打得到人且滿血不放（優先攻擊）")
	var rp_ai := sr_ai.duplicate(); rp_ai["items"] = ["rope"]; rp_ai["pos"] = Vector2i(2, 3)
	var rp_archer := sr_caster.duplicate(); rp_archer["pos"] = Vector2i(6, 3); rp_archer["max_range"] = 3; rp_archer["items"] = []
	var rp_decide := Rules.enemy_tool_decide(sr_map, rp_ai, [rp_ai, rp_archer], {}, {}, {})
	check(String(rp_decide.get("tool", "")) == "rope" and rp_decide.get("target_pos", Vector2i.ZERO) == Vector2i(6, 3), "敵AI繩索拉遠攻敵人進距離2")
	rp_archer["max_range"] = 1
	check(Rules.enemy_tool_decide(sr_map, rp_ai, [rp_ai, rp_archer], {}, {}, {}).is_empty(), "敵AI繩索不拉近戰敵人")

	# ---- 火油瓶／冰凍裝置基本效果（工具 6/10）----
	var fo_map := [
		"..........",
		"..G.F.W...",
		".GG.F.WR..",
		"..G.F.....",
		"..GF......",
		"..........",
		"..........",
	]
	var fo_caster := {"name": "劍士", "team": "ally", "job": "劍士", "pos": Vector2i(2, 3), "hp": 260, "max_hp": 260, "mp": 100, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": ["fire_oil", "freeze_device"]}
	check(Rules.usable_tools(fo_caster) == ["fire_oil", "freeze_device"], "火油瓶／冰凍裝置非專精裝備給工具行動")
	var fo_mage := fo_caster.duplicate(); fo_mage["job"] = "元素法師"; fo_mage["skills"] = ["fire_spark"]
	check(Rules.usable_tools(fo_mage) == ["freeze_device"], "法師已裝火花不另開火油瓶、未裝冰系仍可用冰凍裝置")
	fo_mage["skills"] = ["blizzard"]
	check(Rules.usable_tools(fo_mage) == ["fire_oil"], "法師已裝暴風雪不另開冰凍裝置、未裝火系仍可用火油瓶")
	fo_mage["skills"] = ["flame_cross", "ice_cone"]
	check(Rules.usable_tools(fo_mage).is_empty(), "法師已裝火系＋冰系兩件皆不另開行動（只加強原技能）")
	fo_mage["skills"] = []
	check(Rules.usable_tools(fo_mage) == ["fire_oil", "freeze_device"], "法師未裝對應技能給基本效果")
	fo_caster["silence_turns"] = 2
	check(Rules.can_use_tool(fo_caster, "fire_oil") and Rules.can_use_tool(fo_caster, "freeze_device"), "火油瓶／冰凍裝置封魔不擋（工具非技能）")
	fo_caster["silence_turns"] = 0
	# 火油瓶可選格：射程1-2草地／森林（空地／敵人格），隊友格／平地／自身格不可選
	var fo_foe := {"name": "敵", "team": "enemy", "job": "劍士", "pos": Vector2i(2, 2), "hp": 300, "max_hp": 300, "mp": 100, "max_mp": 100, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": []}
	var fo_ally := fo_caster.duplicate(); fo_ally["name"] = "隊友"; fo_ally["pos"] = Vector2i(2, 4); fo_ally["items"] = []
	var fo_tiles := Rules.tool_tiles(fo_map, fo_caster, "fire_oil", [fo_caster, fo_foe, fo_ally], {}, {}, {})
	check(Vector2i(2, 2) in fo_tiles and Vector2i(1, 2) in fo_tiles and Vector2i(3, 4) in fo_tiles, "火油瓶可選敵人站的草地／空草地／空森林（射程1-2）")
	check(Vector2i(2, 4) not in fo_tiles and Vector2i(3, 3) not in fo_tiles and Vector2i(2, 3) not in fo_tiles and Vector2i(4, 1) not in fo_tiles, "火油瓶隊友格／平地／自身格／射程外不可選")
	var fo_hidden := fo_foe.duplicate(); fo_hidden["pos"] = Vector2i(3, 4); fo_hidden["hidden"] = true; fo_hidden["hidden_anywhere"] = true
	check(Vector2i(3, 4) not in Rules.tool_tiles(fo_map, fo_caster, "fire_oil", [fo_caster, fo_hidden], {}, {}, {}), "火油瓶隱匿敵人格不可選（比照火花）")
	fo_caster["items"] = ["fire_oil", "freeze_device", "far_sight_lens"]
	check(Vector2i(3, 4) in Rules.tool_tiles(fo_map, fo_caster, "fire_oil", [fo_caster, fo_hidden], {}, {}, {}), "火油瓶遠望鏡看穿隱匿可選")
	fo_caster["items"] = ["fire_oil", "freeze_device"]
	check(Vector2i(2, 1) not in Rules.tool_tiles(fo_map, fo_caster, "fire_oil", [fo_caster], {Vector2i(2, 2): {"team": "enemy", "turns": 2, "kind": "city"}}, {}, {}), "火油瓶直線被城牆阻擋不可選")
	check(Vector2i(2, 1) in Rules.tool_tiles(fo_map, fo_caster, "fire_oil", [fo_caster], {Vector2i(2, 2): {"team": "enemy", "turns": 2, "kind": "earth"}}, {}, {}), "火油瓶土牆不擋直線")
	# 火油瓶結算：點燃敵人腳下草地3回合、無立即傷害、不扣MP；重複點燃疊加
	var fo_burning := {}
	var fo_res := Rules.apply_tool(fo_map, fo_caster, [fo_caster, fo_foe], "fire_oil", Vector2i(2, 2), {}, {}, {}, {}, {}, {}, fo_burning)
	check(int(fo_res["burning"][Vector2i(2, 2)]["turns"]) == 3 and int(fo_res["burning"][Vector2i(2, 2)]["stacks"]) == 1 and fo_foe["hp"] == 300 and fo_caster["mp"] == 100 and fo_burning.is_empty(), "火油瓶點燃草地3回合、無立即傷害、不扣MP（回傳新burning）")
	fo_res = Rules.apply_tool(fo_map, fo_caster, [fo_caster, fo_foe], "fire_oil", Vector2i(2, 2), {}, {}, {}, {}, {}, {}, fo_res["burning"])
	check(int(fo_res["burning"][Vector2i(2, 2)]["stacks"]) == 2, "火油瓶草地重複點燃疊加層數")
	fo_res = Rules.apply_tool(fo_map, fo_caster, [fo_caster], "fire_oil", Vector2i(3, 4), {}, {}, {}, {}, {}, {}, {})
	check(int(fo_res["burning"][Vector2i(3, 4)]["turns"]) == 1 and fo_res["burning"].size() == 1, "火油瓶森林只燒命中格1回合、不擴散")
	check(Rules.apply_tool(fo_map, fo_caster, [fo_caster], "fire_oil", Vector2i(3, 3), {}, {}, {}).get("effects", [1]).is_empty(), "火油瓶點平地不合法、不生效")
	fo_mage["skills"] = ["fire_spark"]
	check(Rules.apply_tool(fo_map, fo_mage, [fo_mage], "fire_oil", Vector2i(2, 2), {}, {}, {}).get("effects", [1]).is_empty(), "火油瓶專精已裝火系直接呼叫也被擋")
	# 冰凍裝置可選格：射程1-2水面／地面（空地／敵人格），隊友格／岩石不可選
	var fz_caster := fo_caster.duplicate(); fz_caster["pos"] = Vector2i(6, 3)
	var fz_foe := fo_foe.duplicate(); fz_foe["pos"] = Vector2i(5, 3)
	var fz_ally := fo_ally.duplicate(); fz_ally["pos"] = Vector2i(6, 4)
	var fz_tiles := Rules.tool_tiles(fo_map, fz_caster, "freeze_device", [fz_caster, fz_foe, fz_ally], {}, {}, {})
	check(Vector2i(6, 2) in fz_tiles and Vector2i(5, 3) in fz_tiles and Vector2i(6, 4) not in fz_tiles and Vector2i(7, 2) not in fz_tiles, "冰凍裝置可選水面／敵人站的地面，隊友格／岩石不可選")
	check(Vector2i(6, 1) not in Rules.tool_tiles(fo_map, fz_caster, "freeze_device", [fz_caster], {Vector2i(6, 2): {"team": "enemy", "turns": 2, "kind": "city"}}, {}, {}), "冰凍裝置直線被城牆阻擋不可選")
	check(Vector2i(6, 1) in Rules.tool_tiles(fo_map, fz_caster, "freeze_device", [fz_caster], {Vector2i(6, 2): {"team": "enemy", "turns": 2, "kind": "barricade"}}, {}, {}), "冰凍裝置路障不擋直線")
	# 凍水面：可走冰面3回合；凍地面：移動成本+1、地形適應抵銷；刷新不疊加
	var fz_res := Rules.apply_tool(fo_map, fz_caster, [fz_caster], "freeze_device", Vector2i(6, 2), {}, {}, {})
	check(int(fz_res["frozen"][Vector2i(6, 2)]["turns"]) == 3 and Rules.move_range(fo_map, fz_caster, [fz_caster], {}, {}, fz_res["frozen"]).get(Vector2i(6, 2), -1) == 1, "冰凍裝置凍水面3回合、冰面可通行成本1")
	var fz_ground: Dictionary = Rules.apply_tool(fo_map, fz_caster, [fz_caster], "freeze_device", Vector2i(5, 3), {}, {}, {})["frozen"]
	check(int(fz_ground[Vector2i(5, 3)]["turns"]) == 3 and Rules.move_range(fo_map, fz_caster, [fz_caster], {}, {}, fz_ground).get(Vector2i(5, 3), -1) == 2, "冰凍裝置凍結地面3回合、移動成本+1（1→2）")
	var fz_free := fz_caster.duplicate(); fz_free["passives"] = ["passive_terrain_free"]
	check(Rules.move_range(fo_map, fz_free, [fz_free], {}, {}, fz_ground).get(Vector2i(5, 3), -1) == 1, "凍結地面成本+1被地形適應抵銷（比照泥濘）")
	fz_res = Rules.apply_tool(fo_map, fz_caster, [fz_caster], "freeze_device", Vector2i(5, 3), {}, {Vector2i(5, 3): {"turns": 1}}, {})
	check(int(fz_res["frozen"][Vector2i(5, 3)]["turns"]) == 3, "冰凍裝置已凍結重點只刷新3回合、不疊加")
	check(Rules.freeze_tiles(fo_map, [Vector2i(5, 3)], {}).is_empty() and Rules.freeze_tiles(fo_map, [Vector2i(5, 3)], {}, 0, true).has(Vector2i(5, 3)), "冰錐／暴風雪凍結只凍水面不變、工具才凍地面")
	check(Rules.apply_tool(fo_map, fz_caster, [fz_caster, fz_ally], "freeze_device", Vector2i(6, 4), {}, {}, {}).get("effects", [1]).is_empty(), "冰凍裝置點隊友格不合法、不生效")
	fo_mage["skills"] = ["ice_cone"]
	check(Rules.apply_tool(fo_map, fo_mage, [fo_mage], "freeze_device", Vector2i(2, 2), {}, {}, {}).get("effects", [1]).is_empty(), "冰凍裝置專精已裝冰系直接呼叫也被擋")
	# 與燃燒並存：凍結燃燒中的草地、點燃凍結中的草地，兩者互不消除
	var fo_both := Rules.apply_tool(fo_map, fo_caster, [fo_caster], "freeze_device", Vector2i(1, 2), {}, {}, {}, {}, {}, {}, {Vector2i(1, 2): {"turns": 3, "stacks": 1}})
	check(fo_both["burning"].has(Vector2i(1, 2)) and fo_both["frozen"].has(Vector2i(1, 2)), "凍結燃燒中的草地與燃燒並存、互不消除")
	fo_both = Rules.apply_tool(fo_map, fo_caster, [fo_caster], "fire_oil", Vector2i(1, 2), {}, fo_both["frozen"], {}, {}, {}, {}, {})
	check(fo_both["burning"].has(Vector2i(1, 2)) and fo_both["frozen"].has(Vector2i(1, 2)), "點燃凍結中的草地與凍結並存、互不消除")
	var fz_tick := {Vector2i(5, 3): {"turns": 1}}
	Rules.tick_frozen(fz_tick)
	check(fz_tick.is_empty(), "凍結地面持續歸零融化（tick_frozen）")
	# 敵AI：火油瓶打不到人點燃敵人腳下草地、打得到人不放、敵人站平地不放
	var fo_ai := {"name": "敵劍士", "team": "enemy", "job": "劍士", "pos": Vector2i(2, 4), "hp": 260, "max_hp": 260, "mp": 200, "max_mp": 200, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": ["fire_oil"]}
	var fo_prey := fo_caster.duplicate(); fo_prey["pos"] = Vector2i(2, 2); fo_prey["items"] = []
	var fo_decide := Rules.enemy_tool_decide(fo_map, fo_ai, [fo_ai, fo_prey], {}, {}, {})
	check(String(fo_decide.get("tool", "")) == "fire_oil" and fo_decide.get("target_pos", Vector2i.ZERO) == Vector2i(2, 2), "敵AI火油瓶打不到人點燃敵人腳下草地")
	fo_prey["pos"] = Vector2i(2, 3)
	check(Rules.enemy_tool_decide(fo_map, fo_ai, [fo_ai, fo_prey], {}, {}, {}).is_empty(), "敵AI火油瓶打得到人不放（優先攻擊）")
	fo_prey["pos"] = Vector2i(3, 3)
	check(Rules.enemy_tool_decide(fo_map, fo_ai, [fo_ai, fo_prey], {}, {}, {}).is_empty(), "敵AI火油瓶敵人站平地不放（不為點燃空地單獨用）")
	# 敵AI：冰凍裝置近戰敵接近中凍朝敵空地面、遠攻敵人不放、敵人太近不放
	var fz_ai := fo_ai.duplicate(); fz_ai["items"] = ["freeze_device"]; fz_ai["pos"] = Vector2i(6, 3)
	var fz_prey := fo_prey.duplicate(); fz_prey["pos"] = Vector2i(6, 6); fz_prey["max_range"] = 1
	# 敵人在正下方距離3：朝敵方向空地面 (6,5) 距敵1格（敵人下一步要踩）
	var fz_decide := Rules.enemy_tool_decide(fo_map, fz_ai, [fz_ai, fz_prey], {}, {}, {})
	check(String(fz_decide.get("tool", "")) == "freeze_device" and fz_decide.get("target_pos", Vector2i.ZERO) == Vector2i(6, 5), "敵AI冰凍裝置近戰敵接近中凍朝敵方向空地面")
	fz_prey["max_range"] = 3
	check(Rules.enemy_tool_decide(fo_map, fz_ai, [fz_ai, fz_prey], {}, {}, {}).is_empty(), "敵AI冰凍裝置對遠攻敵人不放")
	fz_prey["max_range"] = 1; fz_prey["pos"] = Vector2i(6, 5)
	check(Rules.enemy_tool_decide(fo_map, fz_ai, [fz_ai, fz_prey], {}, {}, {}).is_empty(), "敵AI冰凍裝置敵人太近（距離2）不放")


	# 治療圖騰基本效果：專精分工（治療師已裝範圍治療／聖光領域不另開、未裝給基本）
	var ht_map := [".........", ".........", ".....W.R.", ".........", "........."]
	var ht_caster := {"name": "劍士", "team": "ally", "job": "劍士", "pos": Vector2i(4, 2), "hp": 200, "max_hp": 260, "mp": 100, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": ["heal_totem"]}
	var ht_healer := ht_caster.duplicate(); ht_healer["job"] = "治療師"; ht_healer["skills"] = ["cross_heal"]
	check(Rules.usable_tools(ht_healer).is_empty(), "治療圖騰治療師已裝範圍治療不另開工具行動")
	ht_healer["skills"] = ["holy_field"]
	check(Rules.usable_tools(ht_healer).is_empty(), "治療圖騰治療師已裝聖光領域不另開工具行動")
	ht_healer["skills"] = []
	check("heal_totem" in Rules.usable_tools(ht_healer) and "heal_totem" in Rules.usable_tools(ht_caster), "治療圖騰治療師未裝對應技能／非專精給基本效果")
	check(Rules.apply_tool(ht_map, ht_healer, [ht_healer], "heal_totem", Vector2i(3, 2), {}, {}, {}).get("effects", [1]).is_empty() == false, "治療圖騰未裝技能治療師可實際放置")
	ht_healer["skills"] = ["cross_heal"]
	check(Rules.apply_tool(ht_map, ht_healer, [ht_healer], "heal_totem", Vector2i(3, 2), {}, {}, {}).get("effects", [1]).is_empty(), "治療圖騰專精已裝技能直接呼叫也被擋")
	# 可放格：相鄰空格；水域／岩石／單位／牆／2格外不可放
	var ht_foe := {"name": "敵", "team": "enemy", "job": "劍士", "pos": Vector2i(4, 1), "hp": 100, "max_hp": 300, "mp": 100, "max_mp": 100, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": []}
	var ht_tiles := Rules.tool_tiles(ht_map, ht_caster, "heal_totem", [ht_caster, ht_foe], {Vector2i(4, 3): {"team": "ally", "turns": 2, "kind": "earth"}}, {}, {})
	check(Vector2i(3, 2) in ht_tiles and Vector2i(5, 2) not in ht_tiles and Vector2i(4, 1) not in ht_tiles and Vector2i(4, 3) not in ht_tiles and Vector2i(2, 2) not in ht_tiles, "治療圖騰可放格：相鄰空格，水域／單位／牆／2格外不可放")
	var ht_rock := ht_caster.duplicate(); ht_rock["pos"] = Vector2i(6, 2)
	check(Vector2i(7, 2) not in Rules.tool_tiles(ht_map, ht_rock, "heal_totem", [ht_rock], {}, {}, {}), "治療圖騰岩石格不可放")
	# 放置當下回復：3×3內友軍+5（含斜角與施放者）、範圍外／敵人／倒地不回復、不超上限、不扣MP
	var ht_ally := ht_caster.duplicate(); ht_ally["name"] = "隊友"; ht_ally["pos"] = Vector2i(2, 1); ht_ally["hp"] = 100; ht_ally["items"] = []
	var ht_far := ht_caster.duplicate(); ht_far["name"] = "遠隊友"; ht_far["pos"] = Vector2i(1, 2); ht_far["hp"] = 100; ht_far["items"] = []
	var ht_full := ht_caster.duplicate(); ht_full["name"] = "滿血"; ht_full["pos"] = Vector2i(3, 3); ht_full["hp"] = 240; ht_full["items"] = []
	var ht_walls := {}
	var ht_res := Rules.apply_tool(ht_map, ht_caster, [ht_caster, ht_ally, ht_far, ht_full, ht_foe], "heal_totem", Vector2i(3, 2), ht_walls, {}, {})
	check(String(ht_walls[Vector2i(3, 2)]["kind"]) == "totem" and int(ht_walls[Vector2i(3, 2)]["turns"]) == 3 and ht_caster["mp"] == 100, "治療圖騰放置成功、不扣MP、持續3回合")
	check(ht_caster["hp"] == 250 and ht_ally["hp"] == 150 and ht_far["hp"] == 100 and ht_full["hp"] == 260 and ht_foe["hp"] == 100, "治療圖騰放置當下3×3友軍回復5（含斜角）、範圍外敵人不回復、不超上限")
	check(Rules.apply_tool(ht_map, ht_caster, [ht_caster], "heal_totem", Vector2i(3, 2), ht_walls, {}, {}).get("effects", [1]).is_empty(), "治療圖騰已有圖騰格不可重複放置")
	# 回合開始結算＋血怒減半＋多座重疊不疊加＋敵方圖騰只惠敵方
	ht_caster["hp"] = 100; ht_ally["hp"] = 100; ht_ally["blood_rage_turns"] = 2
	var ht_two := ht_walls.duplicate(true); ht_two[Vector2i(3, 1)] = {"team": "ally", "turns": 3, "kind": "totem", "heal": 50}
	Rules.totem_heal_team([ht_caster, ht_ally, ht_foe], ht_two, "ally")
	check(ht_caster["hp"] == 150 and ht_ally["hp"] == 125 and ht_foe["hp"] == 100, "治療圖騰回合開始回復5、多座重疊不疊加、血怒減半（+3）")
	ht_ally["blood_rage_turns"] = 0
	var ht_enemy_walls := {Vector2i(4, 2): {"team": "enemy", "turns": 3, "kind": "totem", "heal": 50}}
	Rules.totem_heal_team([ht_caster, ht_foe], ht_enemy_walls, "enemy")
	check(ht_foe["hp"] == 150 and ht_caster["hp"] == 150, "敵方治療圖騰只回復敵方")
	check(Rules.totem_heal_team([ht_caster], {}, "ally").is_empty(), "無圖騰不回復")
	# 圖騰擋移動／位移落點、不擋直線射擊、無掩護；3回合到期
	check(not Rules.move_range(ht_map, ht_caster, [ht_caster], ht_walls).has(Vector2i(3, 2)), "治療圖騰佔格阻擋移動")
	check(not Rules.line_blocked_by_wall(Vector2i(1, 2), Vector2i(5, 2), ht_walls), "治療圖騰不擋直線射擊")
	check(not Rules.wall_cover(ht_foe, ht_caster, ht_walls), "治療圖騰無掩護減半")
	Rules.tick_walls(ht_walls); Rules.tick_walls(ht_walls)
	check(int(ht_walls[Vector2i(3, 2)]["turns"]) == 1, "治療圖騰持續遞減")
	Rules.tick_walls(ht_walls)
	check(ht_walls.is_empty(), "治療圖騰3回合到期消失")
	# 敵AI：受惠≥2放、滿血不放、已有己方圖騰不重複、殘血單人也放
	var ht_ai := {"name": "敵劍士", "team": "enemy", "job": "劍士", "pos": Vector2i(4, 2), "hp": 150, "max_hp": 260, "mp": 100, "max_mp": 100, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": ["heal_totem"]}
	var ht_ai_ally := ht_ai.duplicate(); ht_ai_ally["name"] = "敵隊友"; ht_ai_ally["pos"] = Vector2i(3, 3); ht_ai_ally["hp"] = 120; ht_ai_ally["items"] = []
	var ht_prey := ht_caster.duplicate(); ht_prey["pos"] = Vector2i(0, 2); ht_prey["items"] = []
	var ht_decide := Rules.enemy_tool_decide(ht_map, ht_ai, [ht_ai, ht_ai_ally, ht_prey], {}, {}, {})
	check(String(ht_decide.get("tool", "")) == "heal_totem", "敵AI治療圖騰受惠隊友≥2時放置")
	check(Rules.enemy_tool_decide(ht_map, ht_ai, [ht_ai, ht_ai_ally, ht_prey], {Vector2i(3, 2): {"team": "enemy", "turns": 2, "kind": "totem"}}, {}, {}).is_empty(), "敵AI已有己方圖騰不重複放")
	ht_ai["hp"] = 260; ht_ai_ally["hp"] = 260
	check(Rules.enemy_tool_decide(ht_map, ht_ai, [ht_ai, ht_ai_ally, ht_prey], {}, {}, {}).is_empty(), "敵AI治療圖騰全滿血不放")
	ht_ai_ally["hp"] = 80
	check(String(Rules.enemy_tool_decide(ht_map, ht_ai, [ht_ai, ht_ai_ally, ht_prey], {}, {}, {}).get("tool", "")) == "heal_totem", "敵AI治療圖騰殘血隊友在範圍內放置")

	# ---- 強化陷阱工具／鉤索基本效果（工具 9/10）----
	var hh_map := ["...........", "...........", "...........", "...........", "...........", "...........", "..........."]
	var hh_caster := {"name": "劍士", "team": "ally", "job": "劍士", "pos": Vector2i(2, 3), "hp": 260, "max_hp": 260, "mp": 100, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": ["heavy_trap_tool", "grapple_hook"]}
	var hh_ranger := hh_caster.duplicate(); hh_ranger["job"] = "遊俠"; hh_ranger["skills"] = ["trap"]; hh_ranger["items"] = ["heavy_trap_tool"]
	check(Rules.usable_tools(hh_ranger).is_empty(), "強化陷阱工具遊俠已裝陷阱不另開工具行動")
	hh_ranger["skills"] = []
	check("heavy_trap_tool" in Rules.usable_tools(hh_ranger), "強化陷阱工具遊俠未裝陷阱給基本效果")
	var hh_ber := hh_caster.duplicate(); hh_ber["job"] = "狂戰"; hh_ber["skills"] = ["grapple_throw"]; hh_ber["items"] = ["grapple_hook"]
	check(Rules.usable_tools(hh_ber).is_empty(), "鉤索狂戰已裝擒抱投擲不另開工具行動")
	hh_ber["skills"] = []
	check("grapple_hook" in Rules.usable_tools(hh_ber), "鉤索狂戰未裝擒抱給基本效果")
	check(Rules.usable_tools(hh_caster) == ["heavy_trap_tool", "grapple_hook"], "強化陷阱／鉤索非專精裝備給工具行動")
	hh_caster["silence_turns"] = 2
	check(Rules.can_use_tool(hh_caster, "heavy_trap_tool") and Rules.can_use_tool(hh_caster, "grapple_hook"), "封魔中可用強化陷阱／鉤索")
	hh_caster["silence_turns"] = 0
	var hh_traps := {}
	var hh_res := Rules.apply_tool(hh_map, hh_caster, [hh_caster], "heavy_trap_tool", Vector2i(3, 3), {}, {}, hh_traps)
	check(not hh_res["effects"].is_empty() and hh_caster["mp"] == 100 and bool(hh_traps[Vector2i(3, 3)]["heavy"]) and int(hh_traps[Vector2i(3, 3)]["turns"]) == 2, "強化陷阱相鄰佈置2回合、不扣MP")
	check(Rules.apply_tool(hh_map, hh_caster, [hh_caster], "heavy_trap_tool", Vector2i(3, 3), {}, {}, hh_traps)["effects"].is_empty(), "強化陷阱已有陷阱格不可重複放置")
	check(Rules.apply_tool(hh_map, hh_caster, [hh_caster], "heavy_trap_tool", Vector2i(4, 3), {}, {}, hh_traps)["effects"].is_empty(), "強化陷阱放2格外不合法、不生效")
	hh_ranger["skills"] = ["trap"]
	check(Rules.apply_tool(hh_map, hh_ranger, [hh_ranger], "heavy_trap_tool", Vector2i(3, 3), {}, {}, {}).get("effects", [1]).is_empty(), "強化陷阱專精已裝技能直接呼叫也被擋")
	var hh_victim := {"name": "敵", "team": "enemy", "job": "劍士", "pos": Vector2i(3, 3), "hp": 300, "max_hp": 300, "mp": 100, "max_mp": 100, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": []}
	Rules.check_trap(hh_map, hh_victim, hh_traps)
	check(hh_victim["hp"] == 150 and int(hh_victim["rooted_turns"]) == 1 and Rules.slow_amount(hh_victim) == 0 and hh_traps.is_empty(), "強化陷阱踩上20-防5=15傷＋定身1回合（非緩速）")
	Rules.clear_root_fresh([hh_victim], "enemy")
	check(Rules.is_rooted(hh_victim) and Rules.move_range(hh_map, hh_victim, [hh_victim]).size() == 1, "強化陷阱定身下回合移動歸零")
	var hh_shield := hh_victim.duplicate(); hh_shield["hp"] = 300; hh_shield["rooted_turns"] = 0; hh_shield["rooted_fresh"] = false; hh_shield["shield_turns"] = 2
	var hh_shield_traps := {Vector2i(3, 3): {"team": "ally", "turns": 2, "kind": "tool", "heavy": true, "damage": 200, "root_turns": 1}}
	Rules.check_trap(hh_map, hh_shield, hh_shield_traps)
	check(hh_shield["hp"] == 300 and int(hh_shield["shield_turns"]) == 0 and int(hh_shield["rooted_turns"]) == 1, "強化陷阱護盾吸收傷害、定身照常")
	var hh_own := {Vector2i(3, 3): {"team": "ally", "turns": 2, "kind": "tool", "heavy": true, "damage": 200, "root_turns": 1}}
	check(Rules.check_trap(hh_map, hh_caster, hh_own).is_empty() and hh_own.size() == 1, "強化陷阱己方踩不觸發不消耗")
	Rules.tick_traps(hh_own); Rules.tick_traps(hh_own)
	check(hh_own.is_empty(), "強化陷阱2回合到期消失")
	# 鉤索可選目標：射程2-5，貼身／射程外／不動如山／隱匿不可選；城牆擋直線
	var hk_foe := hh_victim.duplicate(); hk_foe["pos"] = Vector2i(7, 3); hk_foe["hp"] = 300; hk_foe["rooted_turns"] = 0; hk_foe["rooted_fresh"] = false
	var hk_adj := hh_victim.duplicate(); hk_adj["pos"] = Vector2i(3, 3); hk_adj["rooted_turns"] = 0
	var hk_far := hh_victim.duplicate(); hk_far["pos"] = Vector2i(8, 3); hk_far["rooted_turns"] = 0
	var hk_imm := hh_victim.duplicate(); hk_imm["pos"] = Vector2i(2, 6); hk_imm["rooted_turns"] = 0; hk_imm["immovable_turns"] = 2
	var hk_hidden := hh_victim.duplicate(); hk_hidden["pos"] = Vector2i(5, 5); hk_hidden["rooted_turns"] = 0; hk_hidden["hidden"] = true; hk_hidden["hidden_anywhere"] = true
	var hk_units := [hh_caster, hk_foe, hk_adj, hk_far, hk_imm, hk_hidden]
	var hk_targets := Rules.tool_targets(hh_map, hh_caster, "grapple_hook", hk_units, {}, {})
	check(hk_foe in hk_targets and hk_adj not in hk_targets and hk_far not in hk_targets and hk_imm not in hk_targets and hk_hidden not in hk_targets, "鉤索可選目標：射程2-5，貼身／射程外／不動如山／隱匿不可選")
	check(Vector2i(7, 3) in Rules.tool_tiles(hh_map, hh_caster, "grapple_hook", hk_units, {}, {}, {}), "鉤索選格為目標敵人格")
	check(hk_foe not in Rules.tool_targets(hh_map, hh_caster, "grapple_hook", hk_units, {Vector2i(5, 3): {"team": "enemy", "turns": 2, "kind": "city"}}, {}), "鉤索城牆擋直線不可選")
	check(hk_foe in Rules.tool_targets(hh_map, hh_caster, "grapple_hook", hk_units, {Vector2i(5, 3): {"team": "enemy", "turns": 2, "kind": "earth"}}, {}), "鉤索土牆不擋直線（落點避開牆格）")
	var hk_res := Rules.apply_tool(hh_map, hh_caster, hk_units, "grapple_hook", Vector2i(7, 3), {}, {}, {})
	check(not hk_res["effects"].is_empty() and hk_foe["pos"] == Vector2i(4, 3) and hk_foe["hp"] == 300 and hh_caster["mp"] == 100, "鉤索拉近3格、無傷害、不扣MP")
	var hk_near := hh_victim.duplicate(); hk_near["pos"] = Vector2i(4, 3); hk_near["rooted_turns"] = 0
	Rules.apply_tool(hh_map, hh_caster, [hh_caster, hk_near], "grapple_hook", Vector2i(4, 3), {}, {}, {})
	check(hk_near["pos"] == Vector2i(3, 3), "鉤索距離2只拉1格、停在相鄰不進施放者格")
	var hk_diag := hh_victim.duplicate(); hk_diag["pos"] = Vector2i(5, 6); hk_diag["rooted_turns"] = 0
	check(Rules.rope_pull_result(hh_map, hh_caster, hk_diag, [hh_caster, hk_diag], {}, {}, Rules.HOOK_PULL)["pos"] == Vector2i(3, 5), "鉤索斜向逐步拉近3格落點正確")
	var hk_blocker := hh_caster.duplicate(); hk_blocker["pos"] = Vector2i(5, 3); hk_blocker["items"] = []
	var hk_blocked := hh_victim.duplicate(); hk_blocked["pos"] = Vector2i(7, 3); hk_blocked["rooted_turns"] = 0
	Rules.apply_tool(hh_map, hh_caster, [hh_caster, hk_blocked, hk_blocker], "grapple_hook", Vector2i(7, 3), {}, {}, {})
	check(hk_blocked["pos"] == Vector2i(6, 3), "鉤索拉近被單位擋住停在前一格")
	var hk_trap_foe := hh_victim.duplicate(); hk_trap_foe["pos"] = Vector2i(7, 3); hk_trap_foe["hp"] = 300; hk_trap_foe["rooted_turns"] = 0
	var hk_traps := {Vector2i(4, 3): {"team": "ally", "turns": 2, "kind": "tool", "heavy": true, "damage": 200, "root_turns": 1}}
	Rules.apply_tool(hh_map, hh_caster, [hh_caster, hk_trap_foe], "grapple_hook", Vector2i(7, 3), {}, {}, hk_traps)
	check(hk_trap_foe["pos"] == Vector2i(4, 3) and hk_trap_foe["hp"] == 150 and int(hk_trap_foe["rooted_turns"]) == 1 and hk_traps.is_empty(), "鉤索拉上強化陷阱照常觸發")
	var hk_holy_foe := hh_victim.duplicate(); hk_holy_foe["pos"] = Vector2i(7, 3); hk_holy_foe["hp"] = 200; hk_holy_foe["rooted_turns"] = 0
	var hk_holy := {Vector2i(4, 3): {"enemy": {"turns": 2, "heal": 60}}}
	Rules.apply_tool(hh_map, hh_caster, [hh_caster, hk_holy_foe], "grapple_hook", Vector2i(7, 3), {}, {}, {}, {}, {}, hk_holy)
	check(hk_holy_foe["pos"] == Vector2i(4, 3) and hk_holy_foe["hp"] == 260, "鉤索拉入聖光領域照常回復")
	hh_ber["skills"] = ["grapple_throw"]
	check(Rules.apply_tool(hh_map, hh_ber, [hh_ber, hk_near], "grapple_hook", Vector2i(3, 3), {}, {}, {}).get("effects", [1]).is_empty(), "鉤索專精已裝技能直接呼叫也被擋")
	# 敵AI：兩種陷阱工具優先強化版；鉤索拉距離5遠攻敵人進距離2、近戰不拉
	var hh_ai := {"name": "敵劍士", "team": "enemy", "job": "劍士", "pos": Vector2i(6, 3), "hp": 260, "max_hp": 260, "mp": 200, "max_mp": 200, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": ["trap_tool", "heavy_trap_tool"]}
	var hh_prey := hh_caster.duplicate(); hh_prey["pos"] = Vector2i(2, 3); hh_prey["items"] = []
	var hh_decide := Rules.enemy_tool_decide(hh_map, hh_ai, [hh_ai, hh_prey], {}, {}, {})
	check(String(hh_decide.get("tool", "")) == "heavy_trap_tool" and hh_decide.get("target_pos", Vector2i.ZERO) == Vector2i(5, 3), "敵AI陷阱工具優先用強化版朝敵方向放")
	var hk_ai := hh_ai.duplicate(); hk_ai["pos"] = Vector2i(2, 3); hk_ai["items"] = ["rope", "grapple_hook"]
	var hk_archer := hh_caster.duplicate(); hk_archer["pos"] = Vector2i(7, 3); hk_archer["max_range"] = 3; hk_archer["items"] = []
	var hk_decide := Rules.enemy_tool_decide(hh_map, hk_ai, [hk_ai, hk_archer], {}, {}, {})
	check(String(hk_decide.get("tool", "")) == "grapple_hook" and hk_decide.get("target_pos", Vector2i.ZERO) == Vector2i(7, 3), "敵AI鉤索優先繩索、拉距離5遠攻敵人進距離2")
	hk_archer["max_range"] = 1
	check(Rules.enemy_tool_decide(hh_map, hk_ai, [hk_ai, hk_archer], {}, {}, {}).is_empty(), "敵AI鉤索不拉近戰敵人")




	# ---- 濃霧裝置基本效果（工具 10/10）----
	var df_map := ["...........", "...........", "...........", "...........", "...........", "...........", "..........."]
	var df_caster := {"name": "劍士", "team": "ally", "job": "劍士", "pos": Vector2i(2, 3), "hp": 260, "max_hp": 260, "mp": 100, "max_mp": 300, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": ["dense_fog_device"]}
	var df_ranger := df_caster.duplicate(); df_ranger["job"] = "遊俠"; df_ranger["skills"] = ["forest_hide"]
	check(Rules.usable_tools(df_ranger).is_empty(), "濃霧裝置遊俠已裝林間隱匿不另開工具行動")
	df_ranger["skills"] = []
	check("dense_fog_device" in Rules.usable_tools(df_ranger), "濃霧裝置遊俠未裝隱匿給基本效果")
	check(Rules.usable_tools(df_caster) == ["dense_fog_device"], "濃霧裝置非專精裝備給工具行動")
	df_caster["silence_turns"] = 2
	check(Rules.can_use_tool(df_caster, "dense_fog_device"), "封魔中可用濃霧裝置")
	df_caster["silence_turns"] = 0
	var df_ally := df_caster.duplicate(); df_ally["name"] = "隊友"; df_ally["pos"] = Vector2i(3, 3); df_ally["items"] = []
	var df_foe := {"name": "敵弓手", "team": "enemy", "job": "弓手", "pos": Vector2i(6, 3), "hp": 200, "max_hp": 200, "mp": 100, "max_mp": 100, "atk": 110, "def": 30, "move": 4, "min_range": 2, "max_range": 3, "healer": false, "skills": [], "items": []}
	var df_ally2 := df_ally.duplicate(); df_ally2["name"] = "隊友2"; df_ally2["pos"] = Vector2i(4, 3)
	var df_units := [df_caster, df_ally, df_ally2, df_foe]
	var df_tiles := Rules.tool_tiles(df_map, df_caster, "dense_fog_device", df_units, {}, {}, {})
	check(Vector2i(2, 3) in df_tiles and Vector2i(5, 3) in df_tiles and Vector2i(6, 3) not in df_tiles, "濃霧中心射程0-3（含自身格）、射程外不可選")
	check(Vector2i(2, 0) not in df_tiles, "濃霧十字內無我方中心不可選")
	check(Vector2i(3, 3) not in Rules.tool_tiles(df_map, df_caster, "dense_fog_device", df_units, {Vector2i(3, 3): {"team": "enemy", "turns": 2, "kind": "city"}}, {}, {}), "濃霧中心牆格不可選")
	check(Vector2i(5, 3) not in Rules.tool_tiles(df_map, df_caster, "dense_fog_device", df_units, {Vector2i(4, 3): {"team": "enemy", "turns": 2, "kind": "city"}}, {}, {}), "濃霧中心直線被城牆阻擋不可選")
	check(Vector2i(5, 3) in Rules.tool_tiles(df_map, df_caster, "dense_fog_device", df_units, {Vector2i(4, 3): {"team": "enemy", "turns": 2, "kind": "earth"}}, {}, {}), "濃霧土牆不擋中心直線")
	var df_fog := {}
	var df_res := Rules.apply_tool(df_map, df_caster, df_units, "dense_fog_device", Vector2i(2, 3), {}, {}, {}, {}, {}, {}, {}, df_fog)
	check(not df_res["effects"].is_empty() and df_caster["mp"] == 100 and df_fog.size() == 5 and Rules.fog_turns_at(df_fog, Vector2i(3, 3)) == 2 and Rules.in_dense_fog(df_caster, df_fog) and Rules.in_dense_fog(df_ally, df_fog) and not Rules.in_dense_fog(df_foe, df_fog), "濃霧十字5格持續2回合、不扣MP、十字內我方受保護")
	check(Rules.apply_tool(df_map, df_caster, df_units, "dense_fog_device", Vector2i(2, 0), {}, {}, {}, {}, {}, {}, {}, df_fog)["effects"].is_empty(), "濃霧十字無我方不合法、不生效")
	df_ranger["skills"] = ["forest_hide"]
	check(Rules.apply_tool(df_map, df_ranger, [df_ranger], "dense_fog_device", Vector2i(2, 3), {}, {}, {}, {}, {}, {}, {}, {}).get("effects", [1]).is_empty(), "濃霧專精已裝技能直接呼叫也被擋")
	# 選目標判定：遠程普攻不可選霧內、距離1可、遠望鏡看穿、技能不受影響、敵人進霧同受保護
	var df_archer := df_foe.duplicate(); df_archer["pos"] = Vector2i(5, 3)
	check(not Rules.can_be_normal_attacked_by(df_archer, df_ally, df_fog), "霧內單位不可被距離2普通攻擊選為目標")
	var df_target_in_fog := df_foe.duplicate(); df_target_in_fog["pos"] = Vector2i(3, 3)
	var df_ally_archer2 := df_archer.duplicate(); df_ally_archer2["team"] = "ally"
	check(df_target_in_fog not in Rules.action_targets(df_ally_archer2, [df_ally_archer2, df_target_in_fog], {}, df_map, df_fog), "普通攻擊目標清單排除霧內遠程目標")
	var df_melee := df_foe.duplicate(); df_melee["pos"] = Vector2i(4, 3); df_melee["min_range"] = 1; df_melee["max_range"] = 1
	var df_ally_melee := df_melee.duplicate(); df_ally_melee["team"] = "ally"
	check(Rules.can_be_normal_attacked_by(df_melee, df_ally, df_fog) and df_target_in_fog in Rules.action_targets(df_ally_melee, [df_ally_melee, df_target_in_fog], {}, df_map, df_fog), "霧內單位距離1近戰普通攻擊照常可選")
	var df_lens := df_archer.duplicate(); df_lens["items"] = ["far_sight_lens"]
	var df_ally_lens := df_lens.duplicate(); df_ally_lens["team"] = "ally"
	check(Rules.can_be_normal_attacked_by(df_lens, df_ally, df_fog) and df_target_in_fog in Rules.action_targets(df_ally_lens, [df_ally_lens, df_target_in_fog], {}, df_map, df_fog), "遠望鏡看穿濃霧可選霧內目標")
	check(Rules.can_be_targeted_by(df_map, df_archer, df_ally), "濃霧不擋技能選目標（can_be_targeted_by 不受影響）")
	var df_foe_in_fog := df_foe.duplicate(); df_foe_in_fog["pos"] = Vector2i(1, 3)
	var df_ally_archer := df_archer.duplicate(); df_ally_archer["team"] = "ally"; df_ally_archer["pos"] = Vector2i(4, 3)
	check(not Rules.can_be_normal_attacked_by(df_ally_archer, df_foe_in_fog, df_fog), "敵人站進霧裡同樣受保護（不分敵我）")
	check(Rules.can_be_normal_attacked_by(df_caster, df_foe, df_fog), "霧外目標普通攻擊不受濃霧影響")
	# 離開失效／站入生效、重疊刷新不疊加、2回合到期、邊緣裁切
	var df_mover := df_ally.duplicate(); df_mover["pos"] = Vector2i(4, 4)
	check(not Rules.in_dense_fog(df_mover, df_fog), "離開霧格失去保護")
	df_mover["pos"] = Vector2i(2, 2)
	check(Rules.in_dense_fog(df_mover, df_fog), "站入霧格即受保護")
	Rules.tick_fog_zones(df_fog)
	check(Rules.fog_turns_at(df_fog, Vector2i(2, 3)) == 1, "濃霧持續遞減")
	Rules.apply_dense_fog(df_map, df_caster, Vector2i(2, 3), df_fog)
	check(Rules.fog_turns_at(df_fog, Vector2i(2, 3)) == 2, "濃霧重疊只刷新不疊加")
	Rules.tick_fog_zones(df_fog); Rules.tick_fog_zones(df_fog)
	check(df_fog.is_empty(), "濃霧2回合到期消失")
	var df_edge := {}
	var df_edge_caster := df_caster.duplicate(); df_edge_caster["pos"] = Vector2i(0, 0)
	Rules.apply_dense_fog(df_map, df_edge_caster, Vector2i(0, 0), df_edge)
	check(df_edge.size() == 3, "濃霧十字地圖邊緣裁切")
	# 敵AI普通攻擊遵守濃霧；遠望鏡／近戰照常
	var df_fog2 := {}
	Rules.apply_dense_fog(df_map, df_caster, Vector2i(2, 3), df_fog2)
	var df_ai_archer := df_foe.duplicate(); df_ai_archer["pos"] = Vector2i(5, 3); df_ai_archer["move"] = 0
	check(Rules.enemy_decide(df_map, df_ai_archer, [df_ai_archer, df_ally], {}, {}, {}, {}, {}, df_fog2)["target"] == null, "敵AI遠程不選霧內目標普通攻擊")
	var df_ai_lens := df_ai_archer.duplicate(); df_ai_lens["items"] = ["far_sight_lens"]
	check(Rules.enemy_decide(df_map, df_ai_lens, [df_ai_lens, df_ally], {}, {}, {}, {}, {}, df_fog2)["target"] == df_ally, "敵AI遠望鏡看穿濃霧照常攻擊")
	var df_ai_melee := df_melee.duplicate(); df_ai_melee["move"] = 0
	check(Rules.enemy_decide(df_map, df_ai_melee, [df_ai_melee, df_ally], {}, {}, {}, {}, {}, df_fog2)["target"] == df_ally, "敵AI近戰距離1照常攻擊霧內目標")
	# 敵AI工具：遠程敵人接近且罩得住2名隊友才放；無遠程敵人不放；已在霧內不重放
	var df_ai := {"name": "敵劍士", "team": "enemy", "job": "劍士", "pos": Vector2i(5, 3), "hp": 260, "max_hp": 260, "mp": 100, "max_mp": 100, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": ["dense_fog_device"]}
	var df_ai_ally := df_ai.duplicate(); df_ai_ally["name"] = "敵隊友"; df_ai_ally["pos"] = Vector2i(6, 3); df_ai_ally["items"] = []
	var df_prey_archer := df_foe.duplicate(); df_prey_archer["team"] = "ally"; df_prey_archer["pos"] = Vector2i(2, 3)
	check(String(Rules.enemy_tool_decide(df_map, df_ai, [df_ai, df_ai_ally, df_prey_archer], {}, {}, {}, {}).get("tool", "")) == "dense_fog_device", "敵AI濃霧遠程敵人接近且罩住2名隊友時施放")
	var df_prey_melee := df_prey_archer.duplicate(); df_prey_melee["min_range"] = 1; df_prey_melee["max_range"] = 1
	check(Rules.enemy_tool_decide(df_map, df_ai, [df_ai, df_ai_ally, df_prey_melee], {}, {}, {}, {}).is_empty(), "敵AI濃霧無遠程敵人不放")
	var df_ai_fog := {}
	Rules.apply_dense_fog(df_map, df_ai, Vector2i(5, 3), df_ai_fog)
	check(Rules.enemy_tool_decide(df_map, df_ai, [df_ai, df_ai_ally, df_prey_archer], {}, {}, {}, df_ai_fog).is_empty(), "敵AI濃霧隊友已在霧內不重放")
	df_ai["hp"] = 80; df_ai_ally["pos"] = Vector2i(9, 3)
	check(String(Rules.enemy_tool_decide(df_map, df_ai, [df_ai, df_ai_ally, df_prey_archer], {}, {}, {}, {}).get("tool", "")) == "dense_fog_device", "敵AI濃霧殘血罩自己也放")


	# ---- 自 buff 四招（怒吼／側步／瞄準／疾走，不佔行動、每回合限一招）----
	var sb_map := [".............", ".............", ".............", ".............", ".............", ".............", "............."]
	var sb_hero := {"name": "狂戰", "team": "ally", "job": "狂戰", "pos": Vector2i(2, 3), "hp": 280, "max_hp": 280, "mp": 240, "max_mp": 240, "atk": 130, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": ["roar", "sidestep", "aim", "sprint"], "items": []}
	var sb_foe := {"name": "敵", "team": "enemy", "job": "劍士", "pos": Vector2i(3, 3), "hp": 300, "max_hp": 300, "mp": 200, "max_mp": 200, "atk": 110, "def": 50, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": []}
	var sb_units := [sb_hero, sb_foe]
	check(Rules.skill_tiles(sb_map, sb_hero, "roar") == [sb_hero["pos"]] and sb_hero in Rules.skill_targets(sb_map, sb_hero, sb_units, "roar"), "自buff自身格可點、目標為自己")
	check(Rules.apply_skill(sb_map, sb_hero, sb_foe, sb_units, "roar")["effects"].is_empty() and sb_hero["mp"] == 240, "自buff目標非自己不生效不扣MP")
	var sb_base_atk := Rules.attack_total(sb_map, sb_hero)
	var sb_base_def := Rules.defense_total(sb_map, sb_hero)
	var sb_res := Rules.apply_skill(sb_map, sb_hero, sb_hero, sb_units, "roar", null, 0)
	check(not sb_res["effects"].is_empty() and sb_hero["mp"] == 200 and Rules.attack_total(sb_map, sb_hero) == sb_base_atk + 40 and Rules.defense_total(sb_map, sb_hero) == sb_base_def - 30, "怒吼攻+4防-3、扣MP40")
	check(Rules.apply_skill(sb_map, sb_hero, sb_hero, sb_units, "sprint", null, 0)["effects"].is_empty() and sb_hero["mp"] == 200, "本回合已用自buff不可再用（apply直接呼叫也擋）")
	check(not Rules.can_use_skill(sb_hero, "aim"), "已用自buff選單不可再選")
	# 鼓舞疊加取較強；破甲與怒吼防禦下降取較強
	Rules.apply_buff(sb_hero, "atk", 30, 2)
	check(Rules.attack_total(sb_map, sb_hero) == sb_base_atk + 40, "怒吼與鼓舞攻取較強不疊加")
	Rules.apply_def_down(sb_hero, 40, 2)
	check(Rules.defense_total(sb_map, sb_hero) == sb_base_def - 40, "怒吼防-3與破甲-4取較強不疊加")
	sb_hero["def_down_turns"] = 0; sb_hero["def_down_amount"] = 0
	# 淨化不解怒吼代價、命運逆轉不計怒吼（獨立欄位）
	sb_hero["slow"] = 2; sb_hero["slow_turns"] = 1
	var sb_cleansed := Rules.cleanse_negative(sb_hero, 5)
	check(bool(sb_hero["roar_active"]) and Rules.defense_total(sb_map, sb_hero) == sb_base_def - 30, "淨化不解除怒吼防禦下降代價")
	check(not Rules.has_reversible_buff(sb_hero) or Rules.buff_amount(sb_hero, "atk") == 30, "命運逆轉只計數值增益不計怒吼")
	Rules.apply_fate_reversal(sb_hero)
	check(bool(sb_hero["roar_active"]) and Rules.attack_total(sb_map, sb_hero) == sb_base_atk + 10, "命運逆轉後怒吼仍生效（轉出的攻擊-3相抵）")
	sb_hero["atk_down_turns"] = 0; sb_hero["atk_down_amount"] = 0; sb_hero["atk_up_turns"] = 0; sb_hero["atk_up_amount"] = 0
	# 怒吼持續到下一個行動回合開始前：敵方回合結束不消失、我方回合開始重置
	Rules.expire_self_buff_end_turn(sb_units, "ally")
	check(bool(sb_hero["roar_active"]) and Rules.self_buff_used(sb_hero), "怒吼我方回合結束不消失（涵蓋敵方回合）")
	Rules.reset_self_buff_turn(sb_units, "ally")
	check(not bool(sb_hero["roar_active"]) and not Rules.self_buff_used(sb_hero) and Rules.attack_total(sb_map, sb_hero) == sb_base_atk, "怒吼下回合開始到期、額度重置")
	# 封魔／MP不足
	sb_hero["silence_turns"] = 2
	check(Rules.apply_skill(sb_map, sb_hero, sb_hero, sb_units, "roar", null, 0)["effects"].is_empty() and not Rules.can_use_skill(sb_hero, "roar"), "封魔不可用自buff")
	sb_hero["silence_turns"] = 0; sb_hero["mp"] = 30
	check(Rules.apply_skill(sb_map, sb_hero, sb_hero, sb_units, "roar", null, 0)["effects"].is_empty() and sb_hero["mp"] == 30, "MP不足不可用自buff不扣MP")
	sb_hero["mp"] = 240
	# 疾走：移動範圍立即變大、與疾風取較強、定身優先、回合結束消失
	sb_foe["pos"] = Vector2i(12, 0)
	var sb_reach0 := Rules.move_range(sb_map, sb_hero, sb_units)
	check(not sb_reach0.has(Vector2i(9, 3)), "疾走前移動5到不了7格外")
	Rules.apply_skill(sb_map, sb_hero, sb_hero, sb_units, "sprint", null, 0)
	check(Rules.move_range(sb_map, sb_hero, sb_units).has(Vector2i(9, 3)), "疾走移動+2範圍立即變大")
	Rules.apply_buff(sb_hero, "move", 2, 2)
	check(not Rules.move_range(sb_map, sb_hero, sb_units).has(Vector2i(11, 3)), "疾走與疾風祝福取較強不疊加")
	sb_hero["move_up_turns"] = 0; sb_hero["move_up_amount"] = 0
	sb_hero["rooted_turns"] = 1; sb_hero["rooted_fresh"] = false
	check(Rules.move_range(sb_map, sb_hero, sb_units).size() == 1, "定身時疾走移動歸零優先")
	sb_hero["rooted_turns"] = 0
	Rules.expire_self_buff_end_turn(sb_units, "ally")
	check(not bool(sb_hero["sprint_active"]) and not Rules.move_range(sb_map, sb_hero, sb_units).has(Vector2i(9, 3)), "疾走本回合結束消失不變2回合")
	Rules.reset_self_buff_turn(sb_units, "ally")
	sb_foe["pos"] = Vector2i(3, 3)
	# 瞄準：普攻射程+1、最小不變、消耗、反擊不消耗、回合結束消失
	var sb_archer := {"name": "弓手", "team": "ally", "job": "弓手", "pos": Vector2i(2, 3), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 30, "move": 5, "min_range": 2, "max_range": 3, "healer": false, "skills": ["aim", "pin_arrow", "blast_arrow"], "items": []}
	var sb_far := sb_foe.duplicate(); sb_far["pos"] = Vector2i(6, 3); sb_far["hp"] = 300
	var sb_close := sb_foe.duplicate(); sb_close["pos"] = Vector2i(3, 3)
	check(sb_far not in Rules.action_targets(sb_archer, [sb_archer, sb_far]), "瞄準前射程3打不到距離4")
	Rules.apply_skill(sb_map, sb_archer, sb_archer, [sb_archer, sb_far], "aim", null, 0)
	check(sb_far in Rules.action_targets(sb_archer, [sb_archer, sb_far]) and Rules.effective_max_range(sb_archer) == 4, "瞄準普攻最大射程+1")
	check(sb_close not in Rules.action_targets(sb_archer, [sb_archer, sb_close]), "瞄準最小射程不變（貼身仍打不到）")
	check(Vector2i(6, 3) in Rules.skill_tiles(sb_map, sb_archer, "pin_arrow"), "瞄準單體技能釘足箭射程+1（2-4）")
	check(Vector2i(6, 3) not in Rules.skill_tiles(sb_map, sb_archer, "blast_arrow"), "瞄準範圍技能爆裂箭不吃射程+1")
	# 反擊不消耗瞄準：弓手被打、反擊（被動）後 aim 仍在
	sb_archer["passives"] = ["passive_counter"]; sb_archer["pos"] = Vector2i(5, 3)
	Rules.resolve_attack(sb_map, sb_far, sb_archer, 3, null, false)
	check(Rules.aim_pending(sb_archer), "反擊不消耗瞄準")
	sb_archer["passives"] = []; sb_archer["pos"] = Vector2i(2, 3); sb_archer["hp"] = 200
	Rules.resolve_attack(sb_map, sb_archer, sb_far, 5, null, false)
	check(not Rules.aim_pending(sb_archer) and sb_far["hp"] < 300, "瞄準下一次主動攻擊消耗")
	Rules.reset_self_buff_turn([sb_archer], "ally")
	Rules.apply_skill(sb_map, sb_archer, sb_archer, [sb_archer, sb_far], "aim", null, 0)
	Rules.expire_self_buff_end_turn([sb_archer], "ally")
	check(not Rules.aim_pending(sb_archer), "瞄準本回合沒攻擊回合結束消失")
	# 瞄準與鷹眼疊加（單體技能）、傷害技能消耗瞄準
	Rules.reset_self_buff_turn([sb_archer], "ally")
	sb_archer["items"] = ["eagle_eye_lens"]
	Rules.apply_skill(sb_map, sb_archer, sb_archer, [sb_archer, sb_far], "aim", null, 0)
	check(Vector2i(7, 3) in Rules.skill_tiles(sb_map, sb_archer, "pin_arrow") and Vector2i(3, 3) in Rules.skill_tiles(sb_map, sb_archer, "pin_arrow"), "瞄準與鷹眼疊加（釘足箭1-5）")
	sb_far["pos"] = Vector2i(5, 3); sb_far["hp"] = 300
	Rules.apply_skill(sb_map, sb_archer, sb_far, [sb_archer, sb_far], "pin_arrow", null, 0)
	check(not Rules.aim_pending(sb_archer) and sb_far["hp"] < 300, "瞄準單體傷害技能消耗")
	sb_archer["items"] = []
	# 側步：待發、攻擊後額外移動落點、沒攻擊消失
	Rules.reset_self_buff_turn(sb_units, "ally")
	sb_hero["mp"] = 240; sb_foe["hp"] = 300; sb_foe["pos"] = Vector2i(3, 3)
	var sb_ss := Rules.apply_skill(sb_map, sb_hero, sb_hero, sb_units, "sidestep", null, 0)
	check(Rules.sidestep_pending(sb_hero) and sb_hero["mp"] == 175, "側步待發、扣MP60（65/10四捨五入）")
	var sb_tiles := Rules.sidestep_tiles(sb_map, sb_hero, sb_units)
	check(sb_tiles.has(Vector2i(0, 3)) and sb_tiles.has(sb_hero["pos"]) and not sb_tiles.has(Vector2i(3, 3)) and not sb_tiles.has(Vector2i(5, 3)), "側步額外移動2格落點（不可停敵人格）")
	var sb_atk_res := Rules.apply_skill(sb_map, sb_hero, sb_foe, sb_units, "reckless_strike", null, 0)
	check(bool(sb_atk_res.get("sidestep_ready", false)) and Rules.sidestep_pending(sb_hero), "側步傷害技能後可額外移動（sidestep_ready）")
	Rules.expire_self_buff_end_turn(sb_units, "ally")
	check(not Rules.sidestep_pending(sb_hero), "側步回合結束消失")
	# 蘇生復活者本回合不可用自buff；再行動不重置額度（reset 才重置）
	Rules.reset_self_buff_turn(sb_units, "ally")
	sb_hero["revived_this_turn"] = true
	check(Rules.apply_skill(sb_map, sb_hero, sb_hero, sb_units, "roar", null, 0)["effects"].is_empty() and not Rules.can_use_skill(sb_hero, "roar"), "蘇生復活者本回合不可用自buff")
	Rules.reset_self_buff_turn(sb_units, "ally")
	check(Rules.can_use_skill(sb_hero, "roar"), "下回合開始復活標記清除可用自buff")
	Rules.apply_skill(sb_map, sb_hero, sb_hero, sb_units, "roar", null, 0)
	check(not Rules.can_use_skill(sb_hero, "sprint"), "再行動不重置自buff額度（同回合仍限一招）")
	Rules.reset_self_buff_turn(sb_units, "ally")
	# 目錄對照
	check(Data.IMPLEMENTED.get("狂戰_1", "") == "roar" and Data.IMPLEMENTED.get("劍士_2", "") == "sidestep" and Data.IMPLEMENTED.get("弓手_1", "") == "aim" and Data.IMPLEMENTED.get("遊俠_1", "") == "sprint", "自buff四招目錄已實作對照")
	# 敵AI：怒吼搆得到才用、搆不到不用
	var sb_ai := {"name": "敵狂戰", "team": "enemy", "job": "狂戰", "pos": Vector2i(8, 3), "hp": 280, "max_hp": 280, "mp": 240, "max_mp": 240, "atk": 130, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": ["roar"], "items": []}
	var sb_prey := sb_hero.duplicate(); sb_prey["pos"] = Vector2i(3, 3); sb_prey["skills"] = []
	check(String(Rules.enemy_self_buff_decide(sb_map, sb_ai, [sb_ai, sb_prey]).get("skill", "")) == "roar", "敵AI怒吼搆得到敵人時用")
	sb_prey["pos"] = Vector2i(0, 3)
	check(Rules.enemy_self_buff_decide(sb_map, sb_ai, [sb_ai, sb_prey]).is_empty(), "敵AI怒吼搆不到不用不浪費MP")
	# 敵AI疾走：差2格搆得到才用
	sb_ai["skills"] = ["sprint"]; sb_ai["move"] = 3; sb_prey["pos"] = Vector2i(3, 3)
	check(String(Rules.enemy_self_buff_decide(sb_map, sb_ai, [sb_ai, sb_prey]).get("skill", "")) == "sprint", "敵AI疾走+2後搆得到才用")
	sb_prey["pos"] = Vector2i(0, 3)
	check(Rules.enemy_self_buff_decide(sb_map, sb_ai, [sb_ai, sb_prey]).is_empty(), "敵AI疾走+2仍搆不到不用")
	sb_ai["move"] = 5; sb_prey["pos"] = Vector2i(6, 3)
	check(Rules.enemy_self_buff_decide(sb_map, sb_ai, [sb_ai, sb_prey]).is_empty(), "敵AI疾走本來就搆得到不用")
	# 敵AI瞄準：射程+1後搆得到才用
	var sb_ai_archer := {"name": "敵弓手", "team": "enemy", "job": "弓手", "pos": Vector2i(8, 3), "hp": 200, "max_hp": 200, "mp": 240, "max_mp": 240, "atk": 100, "def": 30, "move": 2, "min_range": 2, "max_range": 3, "healer": false, "skills": ["aim"], "items": []}
	sb_prey["pos"] = Vector2i(2, 3)
	check(String(Rules.enemy_self_buff_decide(sb_map, sb_ai_archer, [sb_ai_archer, sb_prey]).get("skill", "")) == "aim", "敵AI瞄準射程+1後搆得到才用")
	sb_prey["pos"] = Vector2i(0, 3)
	check(Rules.enemy_self_buff_decide(sb_map, sb_ai_archer, [sb_ai_archer, sb_prey]).is_empty(), "敵AI瞄準+1仍搆不到不用")
	# 敵AI側步：近戰敵人多才用、退開落點離敵更遠
	sb_ai["skills"] = ["sidestep"]; sb_ai["pos"] = Vector2i(6, 3)
	var sb_prey2 := sb_prey.duplicate(); sb_prey["pos"] = Vector2i(5, 3); sb_prey2["pos"] = Vector2i(5, 4)
	check(String(Rules.enemy_self_buff_decide(sb_map, sb_ai, [sb_ai, sb_prey, sb_prey2]).get("skill", "")) == "sidestep", "敵AI側步近戰敵人多時用")
	check(Rules.enemy_self_buff_decide(sb_map, sb_ai, [sb_ai, sb_prey]).is_empty(), "敵AI側步近戰敵人少且滿血不用")
	var sb_retreat := Rules.sidestep_retreat_tile(sb_map, sb_ai, [sb_ai, sb_prey, sb_prey2])
	check(Rules.manhattan(sb_retreat, sb_prey["pos"]) > Rules.manhattan(sb_ai["pos"], sb_prey["pos"]), "敵AI側步退開落點離敵更遠")
	# 敵AI封魔／已用不用
	sb_ai["skills"] = ["roar"]; sb_ai["silence_turns"] = 2
	check(Rules.enemy_self_buff_decide(sb_map, sb_ai, [sb_ai, sb_prey]).is_empty(), "敵AI封魔不用自buff")
	sb_ai["silence_turns"] = 0; sb_ai["self_buff_used"] = true
	check(Rules.enemy_self_buff_decide(sb_map, sb_ai, [sb_ai, sb_prey]).is_empty(), "敵AI本回合已用自buff不再用")

	# ---- 雷鏈（元素法師3）／混亂（詛咒師5）：最後2招，63/63 ----
	var lc_map := [".............", ".............", ".....WW......", ".............", ".............", ".............", "............."]
	var lc_mage := {"name": "法師", "team": "ally", "job": "元素法師", "pos": Vector2i(2, 3), "hp": 180, "max_hp": 180, "mp": 400, "max_mp": 400, "atk": 120, "def": 20, "move": 4, "min_range": 1, "max_range": 2, "healer": false, "skills": ["lightning_chain"], "items": []}
	var lc_e1 := {"name": "敵甲", "team": "enemy", "job": "劍士", "pos": Vector2i(4, 3), "hp": 300, "max_hp": 300, "mp": 200, "max_mp": 200, "atk": 110, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": [], "items": []}
	var lc_e2 := lc_e1.duplicate(); lc_e2["name"] = "敵乙"; lc_e2["pos"] = Vector2i(5, 3); lc_e2["hp"] = 200
	var lc_e3 := lc_e1.duplicate(); lc_e3["name"] = "敵丙"; lc_e3["pos"] = Vector2i(4, 2); lc_e3["hp"] = 100
	var lc_ally := lc_mage.duplicate(); lc_ally["name"] = "隊友"; lc_ally["pos"] = Vector2i(4, 4); lc_ally["hp"] = 50; lc_ally["skills"] = []
	var lc_units := [lc_mage, lc_e1, lc_e2, lc_e3, lc_ally]
	check(Data.IMPLEMENTED.get("元素法師_3", "") == "lightning_chain" and Data.IMPLEMENTED.get("詛咒師_5", "") == "confusion" and Data.IMPLEMENTED.size() == 63, "雷鏈／混亂目錄已實作對照（63/63）")
	check(lc_e1 in Rules.skill_targets(lc_map, lc_mage, lc_units, "lightning_chain") and Vector2i(5, 3) in Rules.skill_tiles(lc_map, lc_mage, "lightning_chain") and Vector2i(6, 3) not in Rules.skill_tiles(lc_map, lc_mage, "lightning_chain"), "雷鏈射程1-3")
	check(Rules.lightning_chain_target(lc_mage, lc_e1, lc_units) == lc_e3, "雷鏈跳躍相鄰敵人 HP 最低者（不跳隊友）")
	var lc_base := Rules.damage(lc_map, lc_mage, lc_e1)
	check(Rules.skill_damage(lc_map, lc_mage, lc_e1, "lightning_chain") == lc_base and Rules.skill_damage(lc_map, lc_mage, lc_e3, "lightning_chain", {}, {}, {}, {}, true) == maxi(10, Rules.damage(lc_map, lc_mage, lc_e3) - 30), "雷鏈主目標中傷害、跳躍低傷害")
	# 水面／冰面 +50%（各自判定）：敵甲站水面、敵丙站凍結格
	lc_e1["pos"] = Vector2i(5, 2)
	check(Rules.lightning_wet(lc_map, lc_e1) and Rules.skill_damage(lc_map, lc_mage, lc_e1, "lightning_chain") == maxi(1, int(round(float(Rules.damage(lc_map, lc_mage, lc_e1)) * 1.5))), "雷鏈水面目標傷害+50%")
	lc_e1["pos"] = Vector2i(4, 3)
	var lc_frozen := {Vector2i(4, 2): {"turns": 3}}
	check(Rules.lightning_wet(lc_map, lc_e3, lc_frozen) and Rules.skill_damage(lc_map, lc_mage, lc_e3, "lightning_chain", {}, {}, {}, lc_frozen, true) > Rules.skill_damage(lc_map, lc_mage, lc_e3, "lightning_chain", {}, {}, {}, {}, true), "雷鏈冰面跳躍目標傷害+50%")
	var lc_hp1: int = lc_e1["hp"]; var lc_hp3: int = lc_e3["hp"]; var lc_hp2: int = lc_e2["hp"]; var lc_hpa: int = lc_ally["hp"]
	var lc_res := Rules.apply_skill(lc_map, lc_mage, lc_e1, lc_units, "lightning_chain", null, 0, Vector2i(-999, -999), {}, {}, {}, lc_frozen)
	check(lc_mage["mp"] == 270 and lc_e1["hp"] == lc_hp1 - lc_base and lc_e3["hp"] < lc_hp3 and lc_e2["hp"] == lc_hp2 and lc_ally["hp"] == lc_hpa, "雷鏈結算：主傷＋只跳一次、不傷隊友、扣MP130")
	# 無相鄰敵人不跳躍；主目標倒地仍跳躍
	lc_e3["pos"] = Vector2i(9, 3); lc_e2["pos"] = Vector2i(9, 4)
	lc_e1["hp"] = 300
	Rules.apply_skill(lc_map, lc_mage, lc_e1, lc_units, "lightning_chain", null, 0)
	check(lc_e1["hp"] == 300 - lc_base and lc_e2["hp"] == lc_hp2, "雷鏈無相鄰敵人不跳躍")
	lc_e2["pos"] = Vector2i(5, 3); lc_e1["hp"] = 10; var lc_hp2b: int = lc_e2["hp"]
	Rules.apply_skill(lc_map, lc_mage, lc_e1, lc_units, "lightning_chain", null, 0)
	check(lc_e1["hp"] == 0 and lc_e2["hp"] < lc_hp2b, "雷鏈主目標倒地仍跳躍相鄰敵人")
	# 城牆阻擋直線、隱匿主目標不可選、跳躍可波及隱匿者
	lc_e1["hp"] = 300; lc_e1["pos"] = Vector2i(5, 3); lc_e2["pos"] = Vector2i(5, 2)
	var lc_walls := {Vector2i(4, 3): {"team": "enemy", "turns": 2, "kind": "city"}}
	check(lc_e1 not in Rules.skill_targets(lc_map, lc_mage, lc_units, "lightning_chain", lc_walls), "雷鏈城牆阻擋直線不可選")
	lc_e1["pos"] = Vector2i(4, 3); lc_e2["pos"] = Vector2i(5, 3)
	lc_e2["hidden"] = true; lc_e2["hidden_anywhere"] = true
	check(Rules.lightning_chain_target(lc_mage, lc_e1, lc_units) == lc_e2, "雷鏈跳躍波及隱匿者")
	lc_e1["hidden"] = true; lc_e1["hidden_anywhere"] = true
	check(lc_e1 not in Rules.skill_targets(lc_map, lc_mage, lc_units, "lightning_chain"), "雷鏈隱匿主目標不可選")
	lc_e1["hidden"] = false; lc_e2["hidden"] = false
	# 瞄準／鷹眼射程+1 疊加
	lc_mage["aim_pending"] = true
	check(Vector2i(6, 3) in Rules.skill_tiles(lc_map, lc_mage, "lightning_chain"), "雷鏈瞄準射程+1（1-4）")
	lc_mage["items"] = ["eagle_eye_lens"]
	check(Vector2i(7, 3) in Rules.skill_tiles(lc_map, lc_mage, "lightning_chain"), "雷鏈瞄準與鷹眼疊加（1-5）")
	lc_mage["aim_pending"] = false; lc_mage["items"] = []
	# 掩護攔截主傷害、護盾吸收跳躍傷害
	lc_mage["mp"] = 400
	lc_ally["team"] = "enemy"; lc_ally["pos"] = Vector2i(4, 4); lc_ally["hp"] = 300; lc_e1["covered_by"] = lc_ally; lc_e1["hp"] = 300
	var lc_hp_cover: int = lc_ally["hp"]
	Rules.apply_skill(lc_map, lc_mage, lc_e1, lc_units, "lightning_chain", null, 0)
	check(lc_e1["hp"] == 300 and lc_ally["hp"] < lc_hp_cover, "雷鏈掩護攔截主傷害")
	lc_ally["team"] = "ally"; lc_e1["covered_by"] = null
	# 敵AI雷鏈：有跳躍目標才用、單名乾燥不用、水面目標用
	var lc_ai := lc_mage.duplicate(); lc_ai["team"] = "enemy"; lc_ai["pos"] = Vector2i(8, 3); lc_ai["mp"] = 400
	var lc_prey := lc_e1.duplicate(); lc_prey["team"] = "ally"; lc_prey["pos"] = Vector2i(6, 3); lc_prey["hp"] = 300; lc_prey["covered_by"] = null
	var lc_prey2 := lc_prey.duplicate(); lc_prey2["pos"] = Vector2i(6, 2); lc_prey2["hp"] = 200
	check(String(Rules.enemy_skill_decide(lc_map, lc_ai, [lc_ai, lc_prey, lc_prey2]).get("skill", "")) == "lightning_chain", "敵AI雷鏈有跳躍目標時用")
	check(Rules.enemy_skill_decide(lc_map, lc_ai, [lc_ai, lc_prey]).is_empty(), "敵AI雷鏈單名乾燥目標不用不浪費MP")
	lc_prey["pos"] = Vector2i(5, 2); lc_ai["pos"] = Vector2i(7, 2)
	check(String(Rules.enemy_skill_decide(lc_map, lc_ai, [lc_ai, lc_prey]).get("skill", "")) == "lightning_chain", "敵AI雷鏈水面目標導電時用")

	# 混亂：施放、負面清單、淨化順序、詛咒符+1
	var cf_curser := {"name": "詛咒師", "team": "ally", "job": "詛咒師", "pos": Vector2i(2, 3), "hp": 200, "max_hp": 200, "mp": 360, "max_mp": 360, "atk": 90, "def": 30, "move": 5, "min_range": 1, "max_range": 3, "healer": false, "skills": ["confusion"], "items": []}
	var cf_foe := {"name": "敵狂戰", "team": "enemy", "job": "狂戰", "pos": Vector2i(5, 3), "hp": 280, "max_hp": 280, "mp": 240, "max_mp": 240, "atk": 130, "def": 40, "move": 5, "min_range": 1, "max_range": 1, "healer": false, "skills": ["roar"], "items": []}
	var cf_foe2 := cf_foe.duplicate(); cf_foe2["name"] = "敵治療"; cf_foe2["pos"] = Vector2i(6, 3); cf_foe2["atk"] = 80; cf_foe2["healer"] = true; cf_foe2["skills"] = []
	var cf_units := [cf_curser, cf_foe, cf_foe2]
	check(cf_foe in Rules.skill_targets(lc_map, cf_curser, cf_units, "confusion") and Vector2i(6, 3) not in Rules.skill_tiles(lc_map, cf_curser, "confusion"), "混亂射程1-3")
	Rules.apply_skill(lc_map, cf_curser, cf_foe, cf_units, "confusion", null, 0)
	check(cf_curser["mp"] == 100 and Rules.is_confused(cf_foe) and "confusion" in Rules.negative_statuses(cf_foe), "混亂施放扣MP260、列入負面狀態")
	cf_foe["silence_turns"] = 2
	var cf_cleansed := Rules.cleanse_negative(cf_foe, 1)
	check(cf_cleansed == ["混亂"] and not Rules.is_confused(cf_foe) and Rules.is_silenced(cf_foe), "淨化順序混亂優先於封魔")
	cf_foe["silence_turns"] = 0
	cf_curser["items"] = ["curse_talisman"]; cf_curser["mp"] = 360
	Rules.apply_skill(lc_map, cf_curser, cf_foe, cf_units, "confusion", null, 0)
	check(int(cf_foe["confused_turns"]) == 2, "混亂詛咒符持續+1回合")
	cf_curser["items"] = []
	# 混亂決策：最近單位不分敵我（隊友更近打隊友）、同距離隨機、打不到朝其移動
	check(Rules.confused_target(lc_map, cf_foe, cf_units) == cf_foe2, "混亂最近單位是隊友就打隊友")
	var cf_dec := Rules.confused_decide(lc_map, cf_foe, cf_units)
	check(cf_dec["target"] == cf_foe2 and Rules.manhattan(cf_dec["move_to"], cf_foe2["pos"]) == 1, "混亂朝最近單位移動後普攻")
	cf_foe2["pos"] = Vector2i(5, 1); cf_curser["pos"] = Vector2i(3, 3)
	var cf_rng := RandomNumberGenerator.new(); cf_rng.seed = 42
	var cf_tie_names := {}
	for i in range(20):
		cf_tie_names[Rules.confused_target(lc_map, cf_foe, cf_units, cf_rng)["name"]] = true
	check(cf_tie_names.size() == 2, "混亂同距離隨機挑一個")
	cf_foe2["pos"] = Vector2i(12, 3); cf_curser["pos"] = Vector2i(0, 3); cf_foe["move"] = 2
	var cf_dec2 := Rules.confused_decide(lc_map, cf_foe, cf_units)
	check(cf_dec2["target"] == null and Rules.manhattan(cf_dec2["move_to"], cf_curser["pos"]) < Rules.manhattan(cf_foe["pos"], cf_curser["pos"]), "混亂打不到朝最近單位靠近")
	cf_foe["move"] = 5
	# 混亂不用技能／自 buff／工具；到期遞減
	check(Rules.enemy_skill_decide(lc_map, cf_foe, cf_units).is_empty() and Rules.enemy_self_buff_decide(lc_map, cf_foe, cf_units).is_empty() and Rules.enemy_tool_decide(lc_map, cf_foe, cf_units).is_empty(), "混亂敵AI不用技能／自buff／工具")
	Rules.expire_confusion(cf_units, "enemy")
	check(int(cf_foe["confused_turns"]) == 1 and Rules.is_confused(cf_foe), "混亂目標隊伍回合結束遞減（詛咒符2回合）")
	Rules.expire_confusion(cf_units, "enemy")
	check(not Rules.is_confused(cf_foe), "混亂到期解除")
	# 治療師混亂打傷害不治療（決策目標含受傷隊友、射程用普攻射程）
	var cf_healer := cf_foe2.duplicate(); cf_healer["pos"] = Vector2i(5, 3); cf_healer["min_range"] = 1; cf_healer["max_range"] = 2
	Rules.apply_confusion(cf_healer)
	var cf_hurt := cf_foe.duplicate(); cf_hurt["pos"] = Vector2i(6, 3); cf_hurt["hp"] = 50
	var cf_hdec := Rules.confused_decide(lc_map, cf_healer, [cf_healer, cf_hurt, cf_curser])
	check(cf_hdec["target"] == cf_hurt, "混亂治療師朝最近單位普攻（不治療）")
	# 敵AI混亂：最近是其隊友時用、低攻且最近是我方不用
	var cf_ai := cf_curser.duplicate(); cf_ai["team"] = "enemy"; cf_ai["pos"] = Vector2i(8, 3); cf_ai["mp"] = 360
	var cf_prey := cf_foe.duplicate(); cf_prey["team"] = "ally"; cf_prey["pos"] = Vector2i(6, 3); cf_prey["confused_turns"] = 0
	var cf_prey2 := cf_prey.duplicate(); cf_prey2["name"] = "我方治療"; cf_prey2["pos"] = Vector2i(6, 4); cf_prey2["atk"] = 80
	check(String(Rules.enemy_skill_decide(lc_map, cf_ai, [cf_ai, cf_prey, cf_prey2]).get("skill", "")) == "confusion", "敵AI混亂最近是其隊友時用")
	cf_prey2["pos"] = Vector2i(0, 0); cf_prey["atk"] = 80
	check(Rules.enemy_skill_decide(lc_map, cf_ai, [cf_ai, cf_prey, cf_prey2]).is_empty(), "敵AI混亂低攻且最近是施放者方不用")
	# 城牆阻擋、隱匿不可選
	cf_prey["pos"] = Vector2i(5, 3)
	check(cf_prey not in Rules.skill_targets(lc_map, cf_ai, [cf_ai, cf_prey], "confusion", {Vector2i(6, 3): {"team": "ally", "turns": 2, "kind": "city"}}), "混亂城牆阻擋直線不可選")
	cf_prey["hidden"] = true; cf_prey["hidden_anywhere"] = true
	check(cf_prey not in Rules.skill_targets(lc_map, cf_ai, [cf_ai, cf_prey], "confusion"), "混亂隱匿目標不可選")



	# ---- 道具方案A第一批（2026-12-25）：補齊未實作道具效果 ----
	var imap := [
		".......",
		".FFGG..",
		".......",
		".......",
	]
	# 時之沙漏：每場一次、攻擊後完整移動力再移動
	var hg := mk_unit("沙漏", "ally", Vector2i(0, 0), ["hourglass"])
	check(Rules.hourglass_available(hg), "時之沙漏可用")
	check(Rules.hourglass_tiles(imap, hg, [hg]).has(Vector2i(4, 0)), "時之沙漏再移動用完整移動力4")
	check(Rules.consume_hourglass(hg) and not Rules.hourglass_available(hg) and not Rules.consume_hourglass(hg), "時之沙漏每場只消耗一次")
	var hg_enemy := mk_unit("敵", "enemy", Vector2i(1, 0), [])
	var hg2 := mk_unit("沙漏2", "ally", Vector2i(0, 0), ["hourglass"])
	check(Rules.manhattan(Rules.hourglass_retreat_tile(imap, hg2, [hg2, hg_enemy]), hg_enemy["pos"]) > 1, "敵AI時之沙漏朝遠離敵人退開")
	check(not Rules.hourglass_available(mk_unit("無沙漏", "ally", Vector2i(0, 0), [])), "未裝時之沙漏不可用")

	# 共鳴石：被主動治療額外回復 MP 上限10%（60→6）
	var res := mk_unit("共鳴", "ally", Vector2i(0, 0), ["resonance_stone"])
	res["mp"] = 100
	check(Rules.resonance_mp_gain(res, 5) == 60 and res["mp"] == 160, "共鳴石被治療回復MP上限10%")
	check(Rules.resonance_mp_gain(res, 0) == 0 and res["mp"] == 160, "共鳴石實際回復0不觸發")
	res["mp"] = 580
	check(Rules.resonance_mp_gain(res, 5) == 20 and res["mp"] == 600, "共鳴石回復不超過MP上限")
	var res_healer := mk_unit("治療", "ally", Vector2i(0, 1), [])
	res_healer["atk"] = 80
	res["hp"] = 200
	res["mp"] = 100
	Rules.apply_skill(imap, res_healer, res, [res_healer, res], "minor_heal")
	check(res["hp"] > 200 and res["mp"] == 160, "共鳴石治療技能觸發回MP")
	var res2 := mk_unit("共鳴2", "ally", Vector2i(1, 1), ["resonance_stone"])
	res2["hp"] = 200
	res2["mp"] = 100
	Rules.apply_skill(imap, res_healer, res_healer, [res_healer, res2], "cross_heal", null, -1, Vector2i(0, 1))
	check(res2["hp"] > 200 and res2["mp"] == 160, "共鳴石範圍治療觸發回MP")

	# 獵人徽章：森林格額外攻擊+20（基礎攻擊在道具數值）
	var hunter := mk_unit("獵人", "ally", Vector2i(0, 0), ["hunter_badge"])
	var hunter_plain_atk := Rules.attack_total(imap, hunter)
	hunter["pos"] = Vector2i(1, 1)
	check(Rules.attack_total(imap, hunter) == hunter_plain_atk + 20, "獵人徽章森林格額外攻擊+20")

	# 每回合回復：神奇泉水5%／清泉瓶2.5%／生命之杖固定3／魔力石5%／微光魔石2.5%
	var spring := mk_unit("泉水", "ally", Vector2i(0, 0), ["magic_spring", "clear_spring", "life_staff", "mana_stone", "dim_mana_stone"])
	spring["hp"] = 200
	spring["mp"] = 100
	var spring_foe := mk_unit("敵泉", "enemy", Vector2i(6, 0), ["magic_spring"])
	spring_foe["hp"] = 200
	Rules.item_turn_start([spring, spring_foe], "ally")
	check(spring["hp"] == 260, "神奇泉水2+清泉瓶1+生命之杖3每回合回復疊加")
	check(spring["mp"] == 145, "魔力石3+微光魔石1每回合額外回MP疊加")
	check(spring_foe["hp"] == 200, "道具回復只結算該隊回合開始")
	Rules.item_turn_start([spring, spring_foe], "enemy")
	check(spring_foe["hp"] == 220, "敵方回合開始道具回復照常")
	spring["hp"] = 400
	spring["mp"] = 600
	check(Rules.item_turn_start([spring], "ally").is_empty(), "滿血滿MP道具回復不產生效果")

	# 毒箭：弓手專精60傷4回合（60/4）、非專精40傷3回合（40/3）；護盾吸收仍附毒
	var archer := mk_unit("弓手", "ally", Vector2i(0, 0), ["poison_arrow"])
	archer["job"] = "弓手"
	var poison_foe := mk_unit("毒敵", "enemy", Vector2i(1, 0), [])
	Rules.resolve_attack(imap, archer, poison_foe, 50)
	check(poison_foe["poison_amount"] == 60 and poison_foe["poison_turns"] == 4, "毒箭弓手專精中毒6傷4回合")
	var mage_arrow := mk_unit("法師箭", "ally", Vector2i(0, 0), ["poison_arrow"])
	mage_arrow["job"] = "元素法師"
	var poison_foe2 := mk_unit("毒敵2", "enemy", Vector2i(1, 0), [])
	Rules.resolve_attack(imap, mage_arrow, poison_foe2, 50)
	check(poison_foe2["poison_amount"] == 40 and poison_foe2["poison_turns"] == 3, "毒箭非專精中毒4傷3回合")
	var poison_foe3 := mk_unit("毒敵3", "enemy", Vector2i(1, 0), [])
	poison_foe3["shield_turns"] = 2
	Rules.resolve_attack(imap, archer, poison_foe3, 50)
	check(poison_foe3["hp"] == 300 and poison_foe3["poison_amount"] == 60, "毒箭護盾吸收傷害仍附毒")

	# 火焰箭：點燃目標腳下格（草地3回合／森林1回合／平地無效；大地之心+1）
	var fire_archer := mk_unit("火弓", "ally", Vector2i(2, 0), ["fire_arrow"])
	var fire_foe := mk_unit("火敵", "enemy", Vector2i(3, 1), [])
	var fire_burning := {}
	Rules.resolve_attack(imap, fire_archer, fire_foe, 5, null, false, {}, {}, {}, fire_burning)
	check(fire_burning.has(Vector2i(3, 1)) and fire_burning[Vector2i(3, 1)]["turns"] == 3, "火焰箭點燃草地格3回合")
	var fire_foe2 := mk_unit("火敵2", "enemy", Vector2i(1, 1), [])
	var fire_burning2 := {}
	Rules.resolve_attack(imap, fire_archer, fire_foe2, 5, null, false, {}, {}, {}, fire_burning2)
	check(fire_burning2.has(Vector2i(1, 1)) and fire_burning2[Vector2i(1, 1)]["turns"] == 1, "火焰箭森林只燒命中格1回合")
	var fire_foe3 := mk_unit("火敵3", "enemy", Vector2i(3, 0), [])
	var fire_burning3 := {}
	Rules.resolve_attack(imap, fire_archer, fire_foe3, 5, null, false, {}, {}, {}, fire_burning3)
	check(fire_burning3.is_empty(), "火焰箭平地格不點燃")
	fire_archer["items"] = ["fire_arrow", "earth_heart"]
	var fire_burning4 := {}
	Rules.resolve_attack(imap, fire_archer, fire_foe, 5, null, false, {}, {}, {}, fire_burning4)
	check(fire_burning4[Vector2i(3, 1)]["turns"] == 4, "火焰箭+大地之心燃燒持續+1")

	# 吸血鬼牙：回復造成傷害20%（實際傷害計、護盾吸收不回、過量不計）
	var vamp := mk_unit("吸血", "ally", Vector2i(0, 0), ["vampire_fang"])
	vamp["hp"] = 200
	var vamp_foe := mk_unit("血敵", "enemy", Vector2i(1, 0), [])
	Rules.resolve_attack(imap, vamp, vamp_foe, 100)
	check(vamp["hp"] == 220, "吸血鬼牙回復造成傷害20%")
	var vamp_foe2 := mk_unit("血敵2", "enemy", Vector2i(1, 0), [])
	vamp_foe2["shield_turns"] = 2
	Rules.resolve_attack(imap, vamp, vamp_foe2, 100)
	check(vamp["hp"] == 220, "吸血鬼牙護盾吸收不回復")
	var vamp_foe3 := mk_unit("血敵3", "enemy", Vector2i(1, 0), [])
	vamp_foe3["hp"] = 100
	Rules.resolve_attack(imap, vamp, vamp_foe3, 500)
	check(vamp["hp"] == 240, "吸血鬼牙過量傷害只計實際HP傷害")

	# 鳳凰羽毛：倒地以HP上限20%站起一次（40→8）、清負面；第二次倒地不再觸發
	var phoenix := mk_unit("鳳凰", "ally", Vector2i(0, 0), ["phoenix_feather"])
	phoenix["hp"] = 50
	Rules.apply_poison(phoenix, 40, 3)
	Rules.deal_damage(phoenix, 100)
	check(phoenix["hp"] == 80 and phoenix["phoenix_used"] and not Rules.is_poisoned(phoenix), "鳳凰羽毛倒地以20%站起並清負面")
	check(Rules.collect_phoenix_effects([phoenix]).size() == 1, "鳳凰羽毛觸發飄字收集")
	Rules.deal_damage(phoenix, 200)
	check(phoenix["hp"] == 0, "鳳凰羽毛每場只觸發一次")
	var phoenix2 := mk_unit("鳳凰2", "ally", Vector2i(0, 0), ["phoenix_feather"])
	phoenix2["hp"] = 30
	phoenix2["poison_amount"] = 50
	phoenix2["poison_turns"] = 2
	phoenix2["poison_fresh"] = false
	var phoenix_tick := Rules.tick_debuffs([phoenix2], "ally")
	check(phoenix2["hp"] == 80 and phoenix_tick.size() == 2, "鳳凰羽毛中毒tick致死也站起")

	# 大地之心：地形／障礙／陷阱持續+1（與專精加強疊加）
	var earth := mk_unit("大地", "ally", Vector2i(0, 0), ["earth_heart"])
	check(Rules.wall_turns(earth) == 3 and Rules.trap_turns(earth) == 3 and Rules.holy_turns(earth) == 3, "大地之心牆／陷阱／聖光持續+1")
	earth["items"] = ["earth_heart", "barricade_tool"]
	check(Rules.wall_turns(earth) == 4, "大地之心與路障專精加強疊加")
	var earth_tool := mk_unit("大地工具", "ally", Vector2i(0, 2), ["earth_heart", "trap_tool", "barricade_tool", "fire_oil", "freeze_device", "heal_totem", "dense_fog_device"])
	var earth_traps := {}
	Rules.apply_tool(imap, earth_tool, [earth_tool], "trap_tool", Vector2i(1, 2), {}, {}, earth_traps)
	check(earth_traps[Vector2i(1, 2)]["turns"] == 3, "大地之心陷阱工具持續+1")
	var earth_walls := {}
	Rules.apply_tool(imap, earth_tool, [earth_tool], "barricade_tool", Vector2i(1, 2), earth_walls)
	check(earth_walls[Vector2i(1, 2)]["turns"] == 3, "大地之心路障持續+1")
	var earth_burning := {}
	var earth_tool2 := mk_unit("大地工具2", "ally", Vector2i(3, 0), ["earth_heart", "fire_oil"])
	var oil_res := Rules.apply_tool(imap, earth_tool2, [earth_tool2], "fire_oil", Vector2i(3, 1), {}, {}, {}, {}, {}, {}, earth_burning)
	check(oil_res["burning"][Vector2i(3, 1)]["turns"] == 4, "大地之心火油瓶燃燒+1")
	var earth_fog := {}
	Rules.apply_tool(imap, earth_tool, [earth_tool], "dense_fog_device", Vector2i(0, 2), {}, {}, {}, {}, {}, {}, {}, earth_fog)
	check(earth_fog[Vector2i(0, 2)]["turns"] == 3, "大地之心濃霧持續+1")
	var earth_mud := Rules.apply_mud(imap, [Vector2i(0, 0)], {}, {}, Rules.earth_heart_bonus(earth))
	check(earth_mud[Vector2i(0, 0)]["turns"] == 3, "大地之心泥濘持續+1")
	var earth_scorch := Rules.apply_scorched(imap, [Vector2i(0, 0)], {}, {}, Rules.earth_heart_bonus(earth))
	check(earth_scorch[Vector2i(0, 0)]["turns"] == 4, "大地之心焦土持續+1")
	var earth_caster := mk_unit("大地法", "ally", Vector2i(0, 2), ["earth_heart"])
	earth_caster["mp"] = 600
	var decay_res := Rules.apply_skill(imap, earth_caster, earth_caster, [earth_caster], "decay_field", null, -1, Vector2i(2, 2))
	check(decay_res["decay_zones"][Vector2i(2, 2)]["ally"]["turns"] == 3, "大地之心衰弱領域持續+1")

	# 風行羽翼／旅行斗篷：森林移動不加倍；風行另抵泥濘加成
	var walker := mk_unit("行者", "ally", Vector2i(0, 1), [])
	walker["move"] = 2
	check(not Rules.move_range(imap, walker, [walker]).has(Vector2i(2, 1)), "無道具森林成本2移動2到不了第二格森林")
	walker["items"] = ["travel_cloak"]
	check(Rules.move_range(imap, walker, [walker]).has(Vector2i(2, 1)), "旅行斗篷森林移動不加倍")
	walker["items"] = ["wind_wings"]
	check(Rules.move_range(imap, walker, [walker]).has(Vector2i(2, 1)), "風行羽翼森林移動不加倍")
	var mud_walker := mk_unit("泥行者", "ally", Vector2i(0, 0), [])
	mud_walker["move"] = 2
	var mud_tiles := {Vector2i(1, 0): {"turns": 2}, Vector2i(2, 0): {"turns": 2}}
	check(not Rules.move_range(imap, mud_walker, [mud_walker], {}, mud_tiles).has(Vector2i(2, 0)), "泥濘成本+1移動2到不了第二格")
	mud_walker["items"] = ["wind_wings"]
	check(Rules.move_range(imap, mud_walker, [mud_walker], {}, mud_tiles).has(Vector2i(2, 0)), "風行羽翼不受泥濘成本影響")
	mud_walker["items"] = ["travel_cloak"]
	check(not Rules.move_range(imap, mud_walker, [mud_walker], {}, mud_tiles).has(Vector2i(2, 0)), "旅行斗篷只抵森林不抵泥濘")

	# 影行衣：森林格敵AI較不易選為目標（同分時改打別人；唯一目標照打）
	var shadow_map := [".....", ".F...", "....."]
	var shadow_foe := mk_unit("影敵", "enemy", Vector2i(2, 1), [])
	shadow_foe["move"] = 0
	var shadow_ally := mk_unit("影行", "ally", Vector2i(1, 1), [])
	shadow_ally["def"] = 0
	var plain_ally := mk_unit("平地", "ally", Vector2i(3, 1), [])
	plain_ally["def"] = 20
	check(Rules.enemy_decide(shadow_map, shadow_foe, [shadow_foe, shadow_ally, plain_ally])["target"] == shadow_ally, "無影行衣同分先選森林目標（對照）")
	shadow_ally["items"] = ["shadow_cloth"]
	check(Rules.enemy_decide(shadow_map, shadow_foe, [shadow_foe, shadow_ally, plain_ally])["target"] == plain_ally, "影行衣森林格敵AI改選其他目標")
	check(Rules.enemy_decide(shadow_map, shadow_foe, [shadow_foe, shadow_ally])["target"] == shadow_ally, "影行衣唯一目標仍被攻擊")
	shadow_ally["pos"] = Vector2i(1, 0)
	check(Rules.enemy_decide(shadow_map, shadow_foe, [shadow_foe, shadow_ally, plain_ally])["target"] == plain_ally, "影行衣離開森林不扣分（平地目標傷害較高）")


	# ---- 劇情對話資料（階段13–31）----
	var dlg_stages := {}
	var dlg_line_count := 0
	var dlg_lines_ok := true
	for sid in DialogueData.scene_ids():
		var sc: Dictionary = DialogueData.get_scene(sid)
		dlg_stages[int(sc["stage"])] = true
		for ln in sc["lines"]:
			dlg_line_count += 1
			if String(ln[1]).strip_edges() == "":
				dlg_lines_ok = false
	var dlg_all_stages := true
	for st in range(13, 32):
		if not dlg_stages.has(st):
			dlg_all_stages = false
	check(DialogueData.scene_ids().size() == 61 and dlg_line_count == 382 and dlg_lines_ok, "對話資料61場382行完整（含分支戰銜接場）")
	check(dlg_all_stages, "對話階段13–31齊全")
	check(DialogueData.render_text("『{團名}』晉級", "疾風冒險團") == "『疾風冒險團』晉級", "對話{團名}代入")
	check(DialogueData.render_text("{團名}", "") == "無名冒險團", "對話團名空白預設無名")
	check(DialogueData.normalize_party_name("") == "無名冒險團" and DialogueData.normalize_party_name("  ") == "無名冒險團", "團名空白沿用無名冒險團")
	check(DialogueData.normalize_party_name("疾") == "疾冒險團" and DialogueData.normalize_party_name("疾風烈火") == "疾風烈火冒險團", "團名1–4字接冒險團")
	check(DialogueData.normalize_party_name("疾風烈火團") == "", "團名超過4字不合法")
	check(DialogueData.recruit_scene("賽恩") == "26_recruit_賽恩" and DialogueData.recruit_scene("馬可") == "27_recruit_馬可" and DialogueData.recruit_scene("洛恩") == "", "城鎮招募加入台詞對照12人")
	check(DialogueData.pre_battle_scenes(0, "葛拉漢") == ["15", "31_葛拉漢_pre"], "第1輪賽前章節＋隊長台詞")
	check(DialogueData.pre_battle_scenes(3, "凱伊") == ["21_a", "21_b", "22_a", "22_b", "31_凱伊_pre"], "第4輪賽前21+22＋隊長台詞")
	check(DialogueData.pre_battle_scenes(4, "瑟琳娜") == ["24_a", "24_b"], "決賽賽前不重播階段31引用句")
	check(DialogueData.post_battle_scenes(2, "莫爾嘉娜") == ["31_莫爾嘉娜_post", "19_b", "20"], "第3輪賽後隊長＋19賽後＋20城鎮")
	check(DialogueData.post_battle_scenes(4, "瑟琳娜") == ["25_a", "25_b"], "決賽結尾只播階段25")
	check(DialogueData.has_scene("28_a") and DialogueData.has_scene("28_b") and DialogueData.has_scene("30_a") and DialogueData.has_scene("30_b"), "艾莉絲／薇爾丹蒂支線兩場台詞齊全")
	check(DialogueData.has_scene("29_a") and DialogueData.has_scene("29_b"), "奧蘭多支線兩場台詞齊全")

	# ---- 道具方案A第二批（池60→96：武器+12/防具+8/特殊品+12/工具+4）----
	# 低階基礎飾品8件：池階0不進掉落池、不計上限2、不計集滿，招募自帶供給（第三批）
	var b2_basic_ok := Data.BASIC_ACCESSORIES.size() == 8
	for bid in Data.BASIC_ACCESSORIES:
		var bit := Data.item_by_id(bid)
		if bit["kind"] != "special" or int(bit["pool"]) != 0 or not bit["basic_accessory"] or not bit["basic"]:
			b2_basic_ok = false
	check(b2_basic_ok, "低階基礎飾品8件標記（特殊品/池階0/basic_accessory）")
	var b2_member := Data.make_member({"name": "測試員", "branch": "近戰", "job": "劍士", "bg": ""})
	b2_member["items"] = []
	var b2_other := Data.make_member({"name": "同伴", "branch": "近戰", "job": "狂戰", "bg": ""})
	b2_other["items"] = ["power_bracer"]
	check(Data.can_equip_item(b2_member, Data.item_by_id("power_bracer"), {}, [b2_member, b2_other]) == "", "基礎飾品不計持有上限（庫存0、同伴已裝仍可裝）")
	check(Data.collected_kinds({"power_bracer": 5, "lucky_coin": 1}) == 8, "基礎飾品不計集滿（基礎7＋幸運銅幣1＝8，力量護腕持有不算）")
	var b2_rng := RandomNumberGenerator.new()
	b2_rng.seed = 4242
	var b2_drops := Data.draw_drops(b2_rng, {}, 0, 20)
	var b2_basic_in_drop := false
	for d in b2_drops:
		if d in Data.BASIC_ACCESSORIES or d in Data.BASIC_ITEMS:
			b2_basic_in_drop = true
	check(not b2_basic_in_drop, "基礎飾品與基礎裝備不進掉落池")
	# 弱裝尺度：低階弱於既有基礎/中階，不接近中階
	check(int(Data.item_by_id("short_sword")["fx"]["atk"]) < int(Data.item_by_id("iron_sword")["fx"]["atk"]), "短劍攻擊弱於鐵劍")
	check(int(Data.item_by_id("coarse_cloth")["fx"]["hp"]) < int(Data.item_by_id("cloth")["fx"]["hp"]), "粗布衣HP弱於布衣")
	check(int(Data.item_by_id("bronze_armor")["fx"]["hp"]) < int(Data.item_by_id("chainmail")["fx"]["hp"]), "青銅甲HP弱於鎖子甲")
	check(int(Data.item_by_id("war_hammer")["fx"]["atk"]) > int(Data.item_by_id("battle_axe")["fx"]["atk"]) and int(Data.item_by_id("war_hammer")["pool"]) > int(Data.item_by_id("battle_axe")["pool"]), "重錘高攻低移動且階級高於戰斧")
	# 新武器/防具/飾品 fx 進 member_stats（取向型：射程/暴擊/移動）
	var b2_stats_member := Data.make_member({"name": "測試員", "branch": "近戰", "job": "劍士", "bg": ""})
	var b2_base_stats := Data.member_stats(b2_stats_member)
	b2_stats_member["items"] = ["long_spear", "swift_leather", "focus_headband"]
	var b2_stats := Data.member_stats(b2_stats_member)
	check(int(b2_stats["rmax"]) == int(b2_base_stats["rmax"]) + 1 and int(b2_stats["move"]) == int(b2_base_stats["move"]) + 1 and int(b2_stats["crit"]) == int(b2_base_stats["crit"]) + 5, "長槍射程+1/疾行輕甲移動+1/專注頭巾暴擊+5%進數值")
	# 新弱裝掉落：只剩急救包未滿2件時候選只有它
	var b2_nearly := {}
	for e in Data.ITEMS:
		if int(e[4]) >= 1 and e[0] != "first_aid_kit":
			b2_nearly[e[0]] = 2
	check(Data.draw_drops(b2_rng, b2_nearly, 0, 6) == ["first_aid_kit"], "新工具急救包進掉落池（其餘滿2件只剩它）")
	check(Data.drop_weight(1, 0) > Data.drop_weight(5, 0), "前期弱裝（池階1）權重高於高階")
	# ---- 新工具效果（急救包，全職業可用、無專精加強；投石索/木柵板/閃光粉補滿方案移除）----
	var b2_map := [".......", ".......", ".......", ".......", "......."]
	var b2_caster := mk_unit("醫護手", "ally", Vector2i(1, 2), ["first_aid_kit"])
	check(Rules.usable_tools(b2_caster).size() == 1, "急救包全職業可用（無專精限制）")
	var b2_ranger := mk_unit("遊俠", "ally", Vector2i(1, 2), ["first_aid_kit"])
	b2_ranger["job"] = "遊俠"
	b2_ranger["skills"] = ["trap", "forest_hide"]
	check("first_aid_kit" in Rules.usable_tools(b2_ranger), "急救包專精職業也給基本效果（不做加強、不擋行動）")
	check(Data.item_by_id("sling").is_empty() and Data.item_by_id("wooden_fence").is_empty() and Data.item_by_id("flash_powder").is_empty(), "補滿方案移除投石索/木柵板/閃光粉（未知id回空、讀檔清掉）")
	check(not Rules.TOOLS.has("sling") and not Rules.TOOLS.has("wooden_fence") and not Rules.TOOLS.has("flash_powder") and Rules.TOOLS.size() == 11, "工具表11種一列全滿")
	var b2_ally_hurt := mk_unit("傷友", "ally", Vector2i(1, 3), [])
	b2_ally_hurt["hp"] = 380
	var b2_ally_full := mk_unit("滿血友", "ally", Vector2i(0, 2), [])
	b2_ally_full["hp"] = 400
	b2_caster["hp"] = 400
	var b2_aid_targets := Rules.tool_targets(b2_map, b2_caster, "first_aid_kit", [b2_caster, b2_ally_hurt, b2_ally_full], {})
	check(b2_ally_hurt in b2_aid_targets and b2_ally_full not in b2_aid_targets and b2_caster not in b2_aid_targets, "急救包只選相鄰未滿血友軍（滿血自己不可選）")
	Rules.apply_tool(b2_map, b2_caster, [b2_caster, b2_ally_hurt], "first_aid_kit", Vector2i(1, 3), {}, {}, {}, {}, {}, {}, {}, {})
	check(int(b2_ally_hurt["hp"]) == 400, "急救包回復4且不超過上限（38→40）")
	b2_caster["hp"] = 200
	Rules.apply_tool(b2_map, b2_caster, [b2_caster], "first_aid_kit", Vector2i(1, 2), {}, {}, {}, {}, {}, {}, {}, {})
	check(int(b2_caster["hp"]) == 240, "急救包可補自己（20→24）")
	# 敵AI急救包保守決策：相鄰殘血隊友才補
	var b2_ai_medic := mk_unit("敵醫護", "enemy", Vector2i(1, 2), ["first_aid_kit"])
	var b2_ai_hurt := mk_unit("敵傷兵", "enemy", Vector2i(1, 3), [])
	b2_ai_hurt["hp"] = 100
	var b2_ai_foe2 := mk_unit("我方2", "ally", Vector2i(6, 2), [])
	var b2_ai_decision2 := Rules.enemy_tool_decide(b2_map, b2_ai_medic, [b2_ai_medic, b2_ai_hurt, b2_ai_foe2], {}, {}, {}, {})
	check(String(b2_ai_decision2.get("tool", "")) == "first_aid_kit", "敵AI相鄰殘血隊友用急救包")
	# ---- 補滿方案加6件：三系武器各11、防具專屬、特殊品數值型 ----
	var fill_counts := {}
	for e in Data.ITEMS:
		var fk := "%s/%s" % [e[2], e[3]]
		fill_counts[fk] = int(fill_counts.get(fk, 0)) + 1
	check(int(fill_counts.get("weapon/近戰", 0)) == 11 and int(fill_counts.get("weapon/遠攻", 0)) == 11 and int(fill_counts.get("weapon/輔助", 0)) == 11, "武器三系各11把一列全滿")
	check(int(fill_counts.get("armor/全", 0)) == 13 and int(fill_counts.get("armor/近戰", 0)) == 7 and int(fill_counts.get("armor/遠攻", 0)) == 1 and int(fill_counts.get("armor/輔助", 0)) == 1, "防具合併22件（全13+重甲7+遠攻專屬1+輔助專屬1）兩列全滿")
	var fill_archer := Data.make_member({"name": "弓手測", "branch": "遠攻", "job": "弓手", "bg": ""})
	fill_archer["items"] = []
	check(Data.can_equip_item(fill_archer, Data.item_by_id("hunter_cloak"), {"hunter_cloak": 1}, [fill_archer]) == "", "獵手斗篷遠攻可裝")
	check(Data.can_equip_item(fill_archer, Data.item_by_id("priest_robe"), {"priest_robe": 1}, [fill_archer]) == "限輔助職業", "祭司長袍限輔助職業（灰格hover說明）")
	var fill_healer := Data.make_member({"name": "治療測", "branch": "輔助", "job": "治療師", "bg": ""})
	fill_healer["items"] = []
	check(Data.can_equip_item(fill_healer, Data.item_by_id("priest_robe"), {"priest_robe": 1}, [fill_healer]) == "", "祭司長袍輔助可裝")
	check(Data.can_equip_item(fill_healer, Data.item_by_id("hunter_cloak"), {"hunter_cloak": 1}, [fill_healer]) == "限遠攻職業", "獵手斗篷限遠攻職業")
	check(int(Data.item_by_id("knight_sword")["fx"]["atk"]) == 80 and int(Data.item_by_id("knight_sword")["fx"]["def"]) == 20 and int(Data.item_by_id("knight_sword")["pool"]) == 3, "騎士劍攻擊+80防禦+20池階3")
	check(int(Data.item_by_id("element_book")["fx"]["atk"]) == 60 and int(Data.item_by_id("element_book")["fx"]["mp"]) == 100 and int(Data.item_by_id("prayer_book")["pool"]) == 2, "元素法書魔攻+60MP+100池階3、祈禱書池階2")
	check("first_aid_kit" in Data.GUILD_SUPPLY_ITEMS and "smoke_tool" in Data.GUILD_SUPPLY_ITEMS and Data.GUILD_SUPPLY_ITEMS.size() == 8, "公會補給投石索/木柵板換急救包/煙霧工具（仍8選4）")
	check(Data.collected_kinds({}) == 7 and Data.collection_target() == 60, "收集目標維持60種（99種池、可計上限91）")

	# ---- 道具方案A第三批（前期供給／掉落8選4／收集60種）----
	# 公會補給池：8件弱特殊品/工具、池階1-2、全職業、不重複、與原團隊起始不重疊，選4件
	var b3_supply_ok := Data.GUILD_SUPPLY_ITEMS.size() == 8 and Data.GUILD_SUPPLY_PICKS == 4
	var b3_seen := {}
	for iid in Data.GUILD_SUPPLY_ITEMS:
		var it := Data.item_by_id(iid)
		if iid in b3_seen or it["kind"] not in ["special", "tool"] or int(it["pool"]) < 1 or int(it["pool"]) > 2 or it["limit"] != "全" or it["basic"]:
			b3_supply_ok = false
		b3_seen[iid] = true
	for iid in ["wind_boots", "magic_spring", "poison_arrow", "mana_stone", "amulet"]:
		if iid in Data.GUILD_SUPPLY_ITEMS:
			b3_supply_ok = false
	check(b3_supply_ok, "公會補給8選4池（弱特殊品/工具、池階1-2、全職業、與起始不重疊）")
	# 招募者自帶依系別基礎飾品（開頭/城鎮/特殊人才）；原團隊 make_member 不自帶
	var b3_melee := Data.make_member({"name": "招近", "branch": "近戰", "job": "狂戰", "bg": ""}, true)
	var b3_ranged := Data.make_member({"name": "招遠", "branch": "遠攻", "job": "元素法師", "bg": ""}, true)
	var b3_support := Data.make_member({"name": "招輔", "branch": "輔助", "job": "祝福者", "bg": ""}, true)
	var b3_original := Data.make_member(Flow.ORIGINAL_TEAM[0])
	check(b3_melee["items"].size() == 3 and "power_bracer" in b3_melee["items"], "近戰招募者自帶力量護腕（武器+防具+飾品）")
	check("focus_headband" in b3_ranged["items"] and "heal_gloves" in b3_support["items"], "遠攻自帶專注頭巾、輔助自帶治療手套")
	check(b3_original["items"].size() == 2, "原團隊不重複自帶基礎飾品（起始特殊品另給）")
	var b3_talent := Data.make_member(Flow.ORLANDO, true)
	check("power_bracer" in b3_talent["items"] and b3_talent["items"].size() == 3, "特殊人才加入自帶依系別基礎飾品")
	var b3_new_archer := Data.make_member({"name": "新弓手", "branch": "遠攻", "job": "弓手", "bg": ""}, true)
	Data.fill_basic_accessories([b3_new_archer], {}, [b3_new_archer])
	check(b3_new_archer["items"].size() == Data.item_slots(b3_new_archer), "新成員加入基礎飾品補滿本人空格（弓手7格全滿）")
	# 基礎飾品不計每種上限2：同系兩位招募者同飾品都裝著，第三人庫存0仍可裝
	var b3_melee2 := Data.make_member({"name": "招近二", "branch": "近戰", "job": "劍士", "bg": ""}, true)
	var b3_third := Data.make_member({"name": "第三人", "branch": "近戰", "job": "重裝", "bg": ""})
	check(Data.can_equip_item(b3_third, Data.item_by_id("power_bracer"), {}, [b3_melee, b3_melee2, b3_third]) == "", "基礎飾品不計上限2（兩人已裝同種、庫存0第三人仍可裝）")
	# 補給確認：進 inventory、自動裝給空格最多者、總裝備件數22（教學戰前就裝得上）
	var b3_party: Array = []
	for base in Flow.ORIGINAL_TEAM:
		b3_party.append(Data.make_member(base))
	b3_party[0]["items"].append("wind_boots")
	b3_party[1]["items"].append("magic_spring")
	b3_party[2]["items"].append("poison_arrow")
	b3_party[3]["items"] = ["apprentice_heal_staff", "amulet", "mana_stone"]
	b3_party.append(b3_ranged)
	b3_party.append(b3_melee)
	var b3_inv := {"wind_boots": 1, "magic_spring": 1, "poison_arrow": 1, "mana_stone": 1, "amulet": 1}
	var b3_selected := Data.GUILD_SUPPLY_ITEMS.slice(0, 4)
	var b3_assigned := Data.grant_guild_supply(b3_party, b3_inv, b3_selected)
	var b3_equipped_total := 0
	for m in b3_party:
		b3_equipped_total += m["items"].size()
	var b3_assign_ok := b3_assigned.size() == 4
	for iid in b3_selected:
		if int(b3_inv.get(iid, 0)) != 1:
			b3_assign_ok = false
		var found := false
		for m in b3_party:
			if m["name"] == b3_assigned.get(iid, "") and iid in m["items"]:
				found = true
		if not found:
			b3_assign_ok = false
	check(b3_assign_ok and b3_equipped_total == 22, "公會補給確認進庫存並自動裝備（6人共裝22件）")
	check(Data.collected_kinds(b3_inv) == 16, "補給後已收集16種（招募基礎飾品不計）")
	# 收集60判定與舊存檔相容：59種未達成、60種達成（基礎7+非基礎53）
	var b3_inv59 := {}
	var b3_inv60 := {}
	var b3_droppable: Array = []
	for e in Data.ITEMS:
		if int(e[4]) >= 1:
			b3_droppable.append(e[0])
	for k in range(52):
		b3_inv59[b3_droppable[k]] = 1
	for k in range(53):
		b3_inv60[b3_droppable[k]] = 1
	check(Data.collected_kinds(b3_inv59) == 59 and not Data.collection_achieved(b3_inv59), "收集59種未達成萬寶收藏家")
	check(Data.collected_kinds(b3_inv60) == 60 and Data.collection_achieved(b3_inv60), "收集60種達成（舊存檔讀取補發判定）")
	var b3_wanbao := Data.achievement_def("wanbao")
	check(String(b3_wanbao["condition"]).contains("60種") and String(b3_wanbao["desc"]).contains("9選4"), "萬寶囊條件與效果文字同步（收集60種、9選4）")
	# 掉落候選8/9張不重複、已持有1件可再掉第2件、滿2件不掉
	var b3_rng := RandomNumberGenerator.new()
	b3_rng.seed = 99
	var b3_choices := Data.draw_drops(b3_rng, {}, 0, int(Data.drop_spec("main", true)["choices"]))
	var b3_dup := false
	for i in range(b3_choices.size()):
		for j in range(i + 1, b3_choices.size()):
			if b3_choices[i] == b3_choices[j]:
				b3_dup = true
	check(b3_choices.size() == 9 and not b3_dup, "萬寶囊掉落候選9張不重複")

	# 一鍵裝備：只堆數值、機制型/工具不自動選入、不搶他人、系別限制、總分不低於手動組合
	var ae_party: Array = []
	for base in Flow.ORIGINAL_TEAM:
		ae_party.append(Data.make_member(base))
	var ae_inv := {"mithril_sword": 1, "knight_armor": 1, "calm_heart": 1, "lucky_coin": 1, "tough_necklace": 1, "element_ring": 1, "magic_spring": 1, "trap_tool": 1, "elf_bow": 1, "hawk_bow": 1, "scope": 1, "archer_finger_guard": 1}
	ae_party[1]["items"] = ["wood_shield", "leather", "mithril_sword"]  # 他人佔用秘銀劍（持有1件）
	var ae_before_other: Array = ae_party[1]["items"].duplicate()
	var ae_r := Data.auto_equip_numeric(ae_party[0], ae_inv, ae_party)
	check("mithril_sword" not in ae_party[0]["items"] and ae_party[1]["items"] == ae_before_other, "一鍵裝備不搶他人已裝備道具")
	check("magic_spring" not in ae_party[0]["items"] and "trap_tool" not in ae_party[0]["items"], "一鍵裝備機制型特殊品與工具不自動選入")
	var ae_branch_ok := true
	for iid in ae_party[0]["items"]:
		var it0 := Data.item_by_id(iid)
		if it0["limit"] != "全" and it0["limit"] != "近戰":
			ae_branch_ok = false
	check(ae_branch_ok and ae_party[0]["items"].size() <= Data.item_slots(ae_party[0]), "一鍵裝備遵守系別限制與格數")
	# 手動組合（鐵劍+皮甲+基礎飾品）總分不應高於一鍵結果
	var ae_manual := ["iron_sword", "leather", "power_bracer", "stamina_belt", "defense_brooch"]
	var ae_manual_score := 0.0
	for iid in ae_manual:
		ae_manual_score += Data.auto_equip_score("近戰", Data.item_by_id(iid))
	check(float(ae_r["score"]) >= ae_manual_score, "一鍵裝備總分不低於手動組合抽查")
	check("knight_armor" in ae_party[0]["items"] or "calm_heart" in ae_party[0]["items"], "一鍵裝備選入高數值道具（騎士鎧/殺意之心）")
	# 遠攻：重甲（近戰限）不可裝、瞄準鏡（機制型）不自動選入
	var ae_r2 := Data.auto_equip_numeric(ae_party[2], ae_inv, ae_party)
	check("knight_armor" not in ae_party[2]["items"] and "scope" not in ae_party[2]["items"], "一鍵裝備遠攻不裝重甲、機制型瞄準鏡不自動選入")
	check("elf_bow" in ae_party[2]["items"] or "hawk_bow" in ae_party[2]["items"], "一鍵裝備遠攻選高攻武器")
	# 已裝成就道具保留（雙劍士：兩武器不裝防具）
	var ae_dual := Data.make_member(Flow.ORIGINAL_TEAM[0])
	ae_dual["items"] = ["dual_swordsman_proof", "iron_sword"]
	var ae_party2 := [ae_dual]
	Data.auto_equip_numeric(ae_dual, {"steel_sword": 1, "knight_armor": 1}, ae_party2)
	var ae_weapons := 0
	var ae_armors := 0
	for iid in ae_dual["items"]:
		if Data.item_by_id(iid)["kind"] == "weapon":
			ae_weapons += 1
		elif Data.item_by_id(iid)["kind"] == "armor":
			ae_armors += 1
	check("dual_swordsman_proof" in ae_dual["items"] and ae_weapons == 2 and ae_armors == 0, "一鍵裝備保留已裝成就道具並照其規則（雙武器不裝防具）")

	# 道具表排序：各分區池階低在前（上列左邊）、高在後；成就道具順序不動
	var sort_sections := [["weapon", "近戰", 11], ["weapon", "遠攻", 11], ["weapon", "輔助", 11], ["armor", "", 22], ["special", "", 33], ["tool", "", 11]]
	for sec in sort_sections:
		var sids := Data.item_table_ids(sec[0], sec[1])
		var mono := sids.size() == int(sec[2])
		for i in range(1, sids.size()):
			if int(Data.item_by_id(sids[i])["pool"]) < int(Data.item_by_id(sids[i - 1])["pool"]):
				mono = false
		check(mono, "道具表排序池階低到高：%s%s（%d件）" % [sec[0], sec[1], sids.size()])
	check(Data.item_table_ids("special", "")[0] in Data.BASIC_ACCESSORIES, "特殊品第一格為池階0基礎飾品")
	check(int(Data.item_by_id(Data.item_table_ids("armor", "")[0])["pool"]) == 0 and int(Data.item_by_id(Data.item_table_ids("armor", "")[-1])["pool"]) == 5, "防具首格池階0、末格池階5")
	check(Data.ACHIEVEMENT_ITEMS[0] == "iron_wall_emblem" and Data.ACHIEVEMENT_ITEMS[-1] == "strongest_firepower", "成就道具順序不動")

	# ---- 輔助被動替換（2026-12-25）：祝福擴散／詛咒汲取／治療餘韻 ----
	var sp_map := [".........", ".........", ".........", ".........", "........."]
	# 祝福擴散：主目標全幅2回合（祝福符3）、相鄰隊友半幅1回合不吃祝福符；敵人不受惠
	var sp_caster := mk_unit("祝福", "ally", Vector2i(2, 2), ["bless_talisman"])
	sp_caster["job"] = "祝福者"; sp_caster["passives"] = ["passive_rock"]; sp_caster["mp"] = 360; sp_caster["max_mp"] = 360
	var sp_main := mk_unit("主目標", "ally", Vector2i(3, 2), [])
	var sp_adj := mk_unit("相鄰", "ally", Vector2i(3, 3), [])
	var sp_foe := mk_unit("敵", "enemy", Vector2i(4, 2), [])
	var sp_units := [sp_caster, sp_main, sp_adj, sp_foe]
	check(sp_adj in Rules.bless_spread_units(sp_caster, sp_main, sp_units) and sp_foe not in Rules.bless_spread_units(sp_caster, sp_main, sp_units) and sp_main not in Rules.bless_spread_units(sp_caster, sp_main, sp_units), "祝福擴散預覽受惠者（相鄰隊友、不含主目標/敵人）")
	var sp_res := Rules.apply_skill(sp_map, sp_caster, sp_main, sp_units, "inspire", null, 0)
	check(Rules.buff_amount(sp_main, "atk") == 30 and int(sp_main["atk_up_turns"]) == 3, "祝福擴散主目標全幅、祝福符延長")
	check(Rules.buff_amount(sp_adj, "atk") == 15 and int(sp_adj["atk_up_turns"]) == 1, "祝福擴散相鄰半幅1回合、不吃祝福符")
	check(Rules.buff_amount(sp_foe, "atk") == 0, "祝福擴散敵人不受惠")
	var sp_spread_text := false
	for e in sp_res["effects"]:
		if String(e["text"]).begins_with("擴散"):
			sp_spread_text = true
	check(sp_spread_text, "祝福擴散飄字")
	# 沒裝被動不擴散
	sp_caster["passives"] = []
	var sp_adj2 := mk_unit("相鄰2", "ally", Vector2i(3, 1), [])
	sp_units.append(sp_adj2)
	Rules.apply_skill(sp_map, sp_caster, sp_main, sp_units, "aegis_blessing", null, 0)
	check(Rules.buff_amount(sp_adj2, "def") == 0 and Rules.buff_amount(sp_main, "def") == 40, "沒裝祝福擴散不擴散")
	# 詛咒汲取：單體5%、毒霧多人上限10%、衰弱只算施放當下
	var cd_caster := mk_unit("詛咒", "ally", Vector2i(2, 2), [])
	cd_caster["job"] = "詛咒師"; cd_caster["passives"] = ["passive_regen"]; cd_caster["mp"] = 500; cd_caster["max_mp"] = 1000
	var cd_foe := mk_unit("敵1", "enemy", Vector2i(4, 2), [])
	var cd_units := [cd_caster, cd_foe]
	var cd_res := Rules.apply_skill(sp_map, cd_caster, cd_foe, cd_units, "weaken", null, 0)
	# 弱化MP5：50-5+5(上限100的5%)=50
	check(int(cd_caster["mp"]) == 500, "詛咒汲取單體回MP上限5%")
	var cd_drain_text := false
	for e in cd_res["effects"]:
		if String(e["text"]).begins_with("汲取MP"):
			cd_drain_text = true
	check(cd_drain_text, "詛咒汲取飄字")
	# 毒霧打3人：回上限10%封頂（毒霧MP13）
	var cd_f1 := mk_unit("敵2", "enemy", Vector2i(5, 2), [])
	var cd_f2 := mk_unit("敵3", "enemy", Vector2i(4, 1), [])
	var cd_f3 := mk_unit("敵4", "enemy", Vector2i(4, 3), [])
	cd_caster["mp"] = 500
	Rules.apply_skill(sp_map, cd_caster, cd_caster, [cd_caster, cd_f1, cd_f2, cd_f3], "poison_fog", null, 0, Vector2i(4, 2))
	check(int(cd_caster["mp"]) == 470, "詛咒汲取毒霧多人單次最多10%")
	# 衰弱領域：區域內2人回10%，之後走進來的不再回（汲取只在施放結算）
	cd_caster["mp"] = 500
	var cd_zones := {}
	var cd_dres := Rules.apply_skill(sp_map, cd_caster, cd_caster, [cd_caster, cd_f1, cd_f2], "decay_field", null, 0, Vector2i(4, 2), {}, {}, {}, {}, {}, {}, cd_zones)
	# 衰弱MP30：50-30+10=30
	check(int(cd_caster["mp"]) == 300, "詛咒汲取衰弱領域算施放當下敵人數")
	# 沒裝被動不回
	cd_caster["passives"] = []; cd_caster["mp"] = 500
	Rules.apply_skill(sp_map, cd_caster, cd_foe, cd_units, "slow_curse", null, 0)
	check(int(cd_caster["mp"]) == 425, "沒裝詛咒汲取不回MP")
	# 治療餘韻：溢出50%轉相鄰HP比例最低隊友；範圍治療不觸發；血怒減半先結算
	var he_caster := mk_unit("治療", "ally", Vector2i(2, 2), [])
	he_caster["job"] = "治療師"; he_caster["healer"] = true; he_caster["passives"] = ["passive_burn_resist"]; he_caster["atk"] = 200; he_caster["mp"] = 500; he_caster["max_mp"] = 500
	var he_main := mk_unit("主目標", "ally", Vector2i(3, 2), [])
	he_main["hp"] = 380; he_main["max_hp"] = 400
	var he_low := mk_unit("最殘", "ally", Vector2i(3, 3), [])
	he_low["hp"] = 100; he_low["max_hp"] = 400
	var he_mid := mk_unit("次殘", "ally", Vector2i(3, 1), [])
	he_mid["hp"] = 200; he_mid["max_hp"] = 400
	var he_units := [he_caster, he_main, he_low, he_mid]
	check(Rules.heal_echo_target(he_caster, he_main, he_units) == he_low, "治療餘韻預覽受惠者（相鄰HP比例最低）")
	# 治療量=20+6=26，主目標只缺2，溢出24，餘韻12給最殘
	var he_res := Rules.apply_skill(sp_map, he_caster, he_main, he_units, "heal", null, 0)
	check(int(he_main["hp"]) == 400 and int(he_low["hp"]) == 220 and int(he_mid["hp"]) == 200, "治療餘韻溢出50%轉最殘隊友")
	var he_echo_text := false
	for e in he_res["effects"]:
		if String(e["text"]).begins_with("餘韻"):
			he_echo_text = true
	check(he_echo_text, "治療餘韻飄字")
	# 無溢出不觸發；範圍治療不觸發
	he_main["hp"] = 100; he_low["hp"] = 100
	Rules.apply_skill(sp_map, he_caster, he_main, he_units, "heal", null, 0)
	check(int(he_main["hp"]) == 360 and int(he_low["hp"]) == 100, "治療無溢出餘韻不觸發")
	he_main["hp"] = 390; he_low["hp"] = 100
	Rules.apply_skill(sp_map, he_caster, he_caster, he_units, "cross_heal", null, 0, Vector2i(3, 2))
	check(int(he_low["hp"]) > 100 and int(he_main["hp"]) == 400, "範圍治療正常回復（餘韻不另觸發）")
	# 血怒減半先結算：治療量26減半13，主目標缺2溢出11，餘韻5
	he_main["hp"] = 380; he_main["blood_rage_turns"] = 2; he_low["hp"] = 100; he_mid["hp"] = 400; he_caster["mp"] = 500
	Rules.apply_skill(sp_map, he_caster, he_main, he_units, "heal", null, 0)
	check(int(he_main["hp"]) == 400 and int(he_low["hp"]) == 155, "治療餘韻血怒減半先結算")
	he_main["blood_rage_turns"] = 0
	# 舊效果移除：燃燒格照常受傷（原燃燒耐性ID已換治療餘韻）
	var sp_burn_unit := mk_unit("站火", "ally", Vector2i(1, 1), [])
	sp_burn_unit["passives"] = ["passive_burn_resist"]
	var burn_res := Rules.tick_burning([sp_burn_unit], {Vector2i(1, 1): {"turns": 2, "stacks": 1}})
	check(int(sp_burn_unit["hp"]) < 300, "舊燃燒耐性效果移除（站燃燒格受傷）")


	# ---- 分支招募戰（奧蘭多驗證流程＋艾莉絲／薇爾丹蒂複製）----
	check(Flow.has_branch_battles("orlando") and Flow.has_branch_battles("alice") and Flow.has_branch_battles("verdandi"), "分支戰三位特殊人才皆有定義")
	var bb1 := Flow.branch_battle_def("orlando", 1)
	var bb2 := Flow.branch_battle_def("orlando", 2)
	check(bb1["map"] == "plains" and bool(bb1["guest_ai"]) and bb1["enemies"].size() == 5, "分支戰1平原挑戰者編成、奧蘭多友軍AI")
	check(bb2["map"] == "forest" and not bool(bb2["guest_ai"]) and bb2["enemies"].size() == 5, "分支戰2森林野狼獵人、奧蘭多可操作")
	check(Flow.branch_battle_def("orlando", 3).is_empty(), "分支戰只有兩場")
	check(Data.battle_exp("branch", 1) == Data.outside_exp(1), "分支戰經驗比照同輪外出戰")
	# 加入等級：準時 Lv2；拖延到隊伍平均6時加入 Lv5（平均-1）；平均低不倒扣
	check(Data.level_from_exp(Data.talent_join_exp(Flow.ORLANDO, [])) == 2, "奧蘭多準時加入Lv2")
	var bb_party: Array = []
	for i in range(6):
		bb_party.append({"name": "隊員%d" % i, "level": 6})
	check(Data.level_from_exp(Data.talent_join_exp(Flow.ORLANDO, bb_party)) == 5, "拖延招募加入等級=隊伍平均-1")
	var bb_guest := Data.make_member(Flow.ORLANDO, true, bb_party)
	check(int(bb_guest["level"]) == 5 and "劍士_3" in bb_guest["skills"], "拖延加入客座等級與三階技能跟上")
	var bb_party_low: Array = [{"name": "甲", "level": 1}, {"name": "乙", "level": 1}]
	check(Data.talent_join_exp(Flow.VERDANDI, bb_party_low) == int(Flow.VERDANDI["join_exp"]), "隊伍平均低時加入經驗不倒扣")
	# 友軍 AI 決策：team=ally 的單位用敵方決策會朝敵人移動/攻擊，不打隊友
	var bb_map := ["............", "............", "............", "............", "............"]
	var bb_guest_u := mk_unit("奧蘭多", "ally", Vector2i(2, 2), [])
	bb_guest_u["move"] = 4
	var bb_foe := mk_unit("挑戰者", "enemy", Vector2i(6, 2), [])
	var bb_ally := mk_unit("洛恩", "ally", Vector2i(3, 2), [])
	var bb_dec := Rules.enemy_decide(bb_map, bb_guest_u, [bb_guest_u, bb_ally, bb_foe])
	check(bb_dec["target"] == bb_foe or Rules.manhattan(bb_dec["move_to"], bb_foe["pos"]) < 4, "友軍AI朝敵人靠近或攻擊、不打隊友")
	# 艾莉絲：戰1平原保護 NPC＋支援型友軍AI，戰2湖畔可操作
	var ab1 := Flow.branch_battle_def("alice", 1)
	var ab2 := Flow.branch_battle_def("alice", 2)
	check(ab1["map"] == "plains" and bool(ab1["guest_ai"]) and String(ab1.get("guest_ai_mode", "")) == "support" and ab1["enemies"].size() == 5, "艾莉絲戰1平原混混、支援型友軍AI")
	check(String(ab1.get("protect_npc", {}).get("name", "")) == "送貨大哥", "艾莉絲戰1保護送貨大哥")
	check(ab2["map"] == "lake" and not bool(ab2["guest_ai"]) and ab2["enemies"].size() == 5, "艾莉絲戰2湖畔野狼盜匪、可操作客座")
	check(Flow.branch_battle_def("alice", 3).is_empty(), "艾莉絲分支戰只有兩場")
	check(Data.level_from_exp(Data.talent_join_exp(Flow.ALICE, [])) == 3, "艾莉絲準時加入Lv3")
	var alice_guest := Data.make_member(Flow.ALICE, true, [])
	check("治療師_1" in alice_guest["skills"] and "祝福者_1" in alice_guest["skills"], "艾莉絲客座治療＋祝福起手")
	# 薇爾丹蒂：戰1洞窟野獸友軍AI，戰2洞窟更強編成可操作
	var vb1 := Flow.branch_battle_def("verdandi", 1)
	var vb2 := Flow.branch_battle_def("verdandi", 2)
	check(vb1["map"] == "cave" and bool(vb1["guest_ai"]) and vb1["enemies"].size() == 5, "薇爾丹蒂戰1洞窟野獸、友軍AI")
	check(vb2["map"] == "cave" and not bool(vb2["guest_ai"]) and vb2["enemies"].size() == 6, "薇爾丹蒂戰2洞窟更強編成、可操作客座")
	check(Flow.branch_battle_def("verdandi", 3).is_empty(), "薇爾丹蒂分支戰只有兩場")
	check(Data.level_from_exp(Data.talent_join_exp(Flow.VERDANDI, [])) == 5, "薇爾丹蒂準時加入Lv5")
	var verd_guest := Data.make_member(Flow.VERDANDI, true, [])
	check("元素法師_3" in verd_guest["skills"], "薇爾丹蒂客座雷鏈（元素法師3階）")
	# 對話拆段場次齊全（原台詞不改、登記旁白移至 _c）
	for sid in ["28_a", "28_pre1", "28_b", "28_pre2", "28_c", "30_a", "30_pre1", "30_b", "30_pre2", "30_c"]:
		check(DialogueData.has_scene(sid), "分支對話場次齊全：" + sid)
	# 保護勝負條件：NPC 倒地判負（即使敵人全滅）；NPC 存活且敵全滅判勝
	var pv_npc := mk_unit("送貨大哥", "ally", Vector2i(3, 4), [])
	pv_npc["protect_npc"] = true
	var pv_ally := mk_unit("洛恩", "ally", Vector2i(2, 4), [])
	var pv_foe := mk_unit("混混", "enemy", Vector2i(8, 4), [])
	check(Rules.check_victory([pv_npc, pv_ally, pv_foe]) == "", "保護NPC存活、敵未全滅未分勝負")
	pv_foe["hp"] = 0
	check(Rules.check_victory([pv_npc, pv_ally, pv_foe]) == "win", "保護NPC存活且敵全滅判勝")
	pv_npc["hp"] = 0
	check(Rules.check_victory([pv_npc, pv_ally, pv_foe]) == "lose", "保護NPC倒地判負（優先於全滅敵人）")
	pv_foe["hp"] = 100
	check(Rules.check_victory([pv_npc, pv_ally, pv_foe]) == "lose", "保護NPC倒地立即判負")


	# ---- 2026-12-27 定案：七階 MP 尺度／泥濘只上平地草地／地形適應優先／敵方 MP 成長 ----
	for job_name in Data.JOB_SKILLS.keys():
		var lv16 := {"job": job_name, "level": 16, "skills": [], "items": []}
		var lv16_mp: int = Data.member_stats(lv16)["mp"]
		var tier7_mp: int = Data.skill_by_id(Data.skill_id(job_name, 7))["mp"]
		var tier1_mp: int = Data.skill_by_id(Data.skill_id(job_name, 1))["mp"]
		var tier6_mp: int = Data.skill_by_id(Data.skill_id(job_name, 6))["mp"]
		check(lv16_mp == int(round(float(Data.JOBS[job_name]["mp"]) + float(Data.GROWTH[job_name]["mp"]) * 15.0)), job_name + " Lv16基礎MP=職業基礎+MP成長×15")
		check(lv16_mp >= tier7_mp and lv16_mp - tier7_mp >= tier1_mp, job_name + " Lv16基礎MP放得出七階且剩餘>=一階消耗")
		check(tier6_mp < tier7_mp, job_name + " 六階消耗<七階消耗")
	var mud_map := [".GF", "GFR", ".W."]
	var mud_new_tiles := Rules.apply_mud(mud_map, [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(0, 2), Vector2i(1, 2)], {})
	check(mud_new_tiles.size() == 4 and mud_new_tiles.has(Vector2i(0, 0)) and mud_new_tiles.has(Vector2i(1, 0)) and mud_new_tiles.has(Vector2i(0, 1)) and mud_new_tiles.has(Vector2i(0, 2)) and not mud_new_tiles.has(Vector2i(2, 0)) and not mud_new_tiles.has(Vector2i(1, 1)), "泥濘只上平地／草地，不上森林")
	var mud_walker2 := mk_unit("地形適應者", "ally", Vector2i(0, 0), [])
	mud_walker2["move"] = 2; mud_walker2["passives"] = ["passive_terrain_free"]
	check(int(Rules.move_range(["..."], mud_walker2, [mud_walker2], {}, {Vector2i(1, 0): {"turns": 2}, Vector2i(2, 0): {"turns": 2}})[Vector2i(2, 0)]) == 2, "地形適應優先權最高、抵銷泥濘+1")
	var MainScript := load("res://scripts/main.gd")
	var main_inst = MainScript.new()
	var foe_t7: Dictionary = main_inst._enemy_unit("敵法師", "元素法師", 5, 2, 1.0, 0, [1, 7])
	var foe_t2: Dictionary = main_inst._enemy_unit("敵法師", "元素法師", 5, 2, 1.0, 0, [1, 2])
	var foe_t6: Dictionary = main_inst._enemy_unit("敵弓手", "弓手", 5, 2, 1.0, 0, [6])
	check(int(foe_t7["max_mp"]) == int(Data.JOBS["元素法師"]["mp"]) + 150 and int(foe_t7["mp"]) == int(foe_t7["max_mp"]), "敵方七階MP=基礎+(16-1)比照成長")
	check(int(foe_t2["max_mp"]) == int(Data.JOBS["元素法師"]["mp"]), "敵方低階MP不成長（解鎖等級1）")
	check(int(foe_t6["max_mp"]) == int(Data.JOBS["弓手"]["mp"]) + 120, "敵方六階MP=基礎+(13-1)")
	main_inst.free()

	# ---- 數值尺度統一（2026-12-27 B1）：單一尺度關鍵值＋舊存檔遷移 ----
	check(Data.member_stats({"job": "重裝", "level": 1, "skills": [], "items": []})["hp"] == 340, "尺度統一：重裝Lv1 HP340")
	check(Data.member_stats({"job": "元素法師", "level": 1, "skills": [], "items": []})["mp"] == 400, "尺度統一：法師Lv1 MP400")
	check(Data.skill_by_id(Data.skill_id("重裝", 7))["mp"] == 270, "尺度統一：城牆消耗270")
	check(Data.item_fx_text(Data.item_by_id("knight_armor")).contains("HP上限+350"), "尺度統一：騎士鎧HP+350顯示")
	var mig_main = MainScript.new()
	mig_main._apply_state({"party": [{"name": "舊", "branch": "近戰", "job": "劍士", "skills": [], "level": 3, "exp": 0, "cur_hp": 18, "items": []}, {"name": "滿", "branch": "近戰", "job": "劍士", "skills": [], "level": 3, "exp": 0, "cur_hp": -1, "items": []}], "side_progress": {"orlando": {"stage": 1, "guest": {"name": "客", "branch": "近戰", "job": "劍聖", "skills": [], "items": [], "level": 2, "exp": 0, "cur_hp": 12}}}})
	check(int(mig_main.party[0]["cur_hp"]) == 180 and int(mig_main.party[1]["cur_hp"]) == -1, "舊存檔遷移：cur_hp乘10、滿血-1不動")
	check(int(mig_main.side_progress["orlando"]["guest"]["cur_hp"]) == 120, "舊存檔遷移：分支客座cur_hp乘10")
	mig_main._apply_state({"scale_version": 2, "party": [{"name": "新", "branch": "近戰", "job": "劍士", "skills": [], "level": 3, "exp": 0, "cur_hp": 180, "items": []}]})
	check(int(mig_main.party[0]["cur_hp"]) == 180, "新存檔不重複遷移")
	mig_main.free()


	# ---- 職業成長系統（2026-12-27 第二批）----
	var lv16_hp_expect := {"重裝": 790, "狂戰": 655, "劍士": 560, "弓手": 425, "元素法師": 360, "遊俠": 425, "治療師": 380, "祝福者": 380, "詛咒師": 380}
	var lv16_mp_expect := {"重裝": 360, "狂戰": 375, "劍士": 450, "弓手": 375, "元素法師": 640, "遊俠": 465, "治療師": 610, "祝福者": 540, "詛咒師": 540}
	for job_name in lv16_hp_expect.keys():
		var naked := {"job": job_name, "level": 16, "skills": [], "items": [], "growth": Data.growth_for_levels(job_name, 15)}
		var nst := Data.member_stats(naked)
		check(int(nst["hp"]) == int(lv16_hp_expect[job_name]) and int(nst["mp"]) == int(lv16_mp_expect[job_name]), job_name + " Lv16裸裝HP/MP對照")
	# 升級累積不重複：劍士分段加經驗到Lv3，成長=2級份；未升級不累積
	var grow_m := Data.make_member({"name": "成長測試", "branch": "近戰", "job": "劍士", "bg": ""})
	check(float(grow_m["growth"]["hp"]) == 0.0, "Lv1新成員成長0")
	Data.gain_exp(grow_m, 500)
	check(float(grow_m["growth"]["hp"]) == 0.0, "未升級不累積成長")
	Data.gain_exp(grow_m, 500) # Lv2
	Data.gain_exp(grow_m, 1200) # Lv3
	check(grow_m["level"] == 3 and float(grow_m["growth"]["hp"]) == 40.0 and float(grow_m["growth"]["mp"]) == 20.0 and float(grow_m["growth"]["atk"]) == 12.0 and float(grow_m["growth"]["def"]) == 2.0, "分段升級成長累積2級份、不重複")
	# 一次跳多級只累積跳過的級數
	var jump_m := Data.make_member({"name": "跳級", "branch": "近戰", "job": "重裝", "bg": ""})
	Data.gain_exp(jump_m, Data.total_exp_for_level(6))
	check(jump_m["level"] == 6 and float(jump_m["growth"]["hp"]) == 150.0 and float(jump_m["growth"]["def"]) == 7.5, "一次跳5級成長累積5級份（含小數防禦）")
	jump_m["items"] = []
	check(int(Data.member_stats(jump_m)["def"]) == 98, "成長小數加總四捨五入（90+7.5→98）")
	# 轉職保留成長、新成長生效：法師練到Lv11（MP成長16×10=160）轉劍士，再升1級MP+10
	var switch_m := Data.make_member({"name": "轉職測試", "branch": "遠攻", "job": "元素法師", "bg": ""})
	Data.gain_exp(switch_m, Data.total_exp_for_level(11))
	check(switch_m["level"] == 11 and float(switch_m["growth"]["mp"]) == 160.0, "法師Lv11 MP成長累積160")
	switch_m["job"] = "劍士"
	check(float(switch_m["growth"]["mp"]) == 160.0 and int(Data.member_stats(switch_m)["mp"]) == 460, "轉職保留累積成長、基礎換新職業（300+160）")
	Data.gain_exp(switch_m, Data.exp_required(11))
	check(switch_m["level"] == 12 and float(switch_m["growth"]["mp"]) == 170.0, "轉職後升級用新職業成長率（劍士MP+10）")
	# 舊存檔無growth遷移：以當前職業×(等級-1)回推
	var old_m := {"name": "舊檔", "branch": "輔助", "job": "治療師", "level": 11, "exp": Data.total_exp_for_level(11), "skills": [], "items": []}
	Data.ensure_growth(old_m)
	check(float(old_m["growth"]["hp"]) == 120.0 and float(old_m["growth"]["mp"]) == 140.0, "舊存檔無growth以當前職業回推")
	var old_m2 := {"name": "舊檔2", "branch": "近戰", "job": "狂戰", "level": 4, "exp": 0, "skills": [], "items": []}
	Data.gain_exp(old_m2, Data.total_exp_for_level(5) - int(old_m2["exp"]))
	check(old_m2["level"] == 5 and float(old_m2["growth"]["hp"]) == 100.0, "舊存檔升級先回推再累積、不漏不重（25×4）")
	# 招募/特殊人才加入等級成長：艾莉絲Lv3聖女、薇爾丹蒂Lv5大魔導、延遲加入
	var alice_g := Data.make_member(Flow.ALICE, true, [])
	check(alice_g["level"] == 3 and float(alice_g["growth"]["hp"]) == 24.0 and float(alice_g["growth"]["mp"]) == 32.0, "特殊人才加入等級照自己職業成長（聖女Lv3）")
	var verd_g := Data.make_member(Flow.VERDANDI, true, [])
	check(verd_g["level"] == 5 and float(verd_g["growth"]["mp"]) == 72.0, "特殊人才加入等級照自己職業成長（大魔導Lv5 MP18×4）")
	var late_party := [{"name": "甲", "level": 12}, {"name": "乙", "level": 12}]
	var late_alice := Data.make_member(Flow.ALICE, true, late_party)
	check(late_alice["level"] == 11 and float(late_alice["growth"]["mp"]) == 160.0, "延遲加入等級成長照加入等級累積（聖女Lv11）")
	var recruit_g := Data.make_member({"name": "招募", "branch": "遠攻", "job": "弓手", "bg": ""}, true)
	check(recruit_g["level"] == 1 and float(recruit_g["growth"]["hp"]) == 0.0, "城鎮招募Lv1成長0")
	# 神殿暫行規則：來源growth歸零、接收者依當下職業累積
	var t_src := Data.make_member({"name": "神殿來源", "branch": "近戰", "job": "劍士", "bg": ""})
	Data.gain_exp(t_src, Data.total_exp_for_level(6))
	var t_tgt := Data.make_member({"name": "神殿目標", "branch": "輔助", "job": "治療師", "bg": ""})
	Data.temple_transfer(t_src, t_tgt)
	check(t_src["level"] == 1 and float(t_src["growth"]["hp"]) == 0.0, "神殿暫行：來源等級回初始、growth歸零")
	check(float(t_tgt["growth"]["mp"]) == 14.0 * float(int(t_tgt["level"]) - 1) and float(t_tgt["growth"]["hp"]) == 12.0 * float(int(t_tgt["level"]) - 1), "神殿暫行：接收者依當下職業成長累積")
	# 讀檔遷移補growth（party＋分支客座）
	var mig2_main = MainScript.new()
	mig2_main._apply_state({"scale_version": 2, "party": [{"name": "舊", "branch": "近戰", "job": "重裝", "skills": [], "level": 6, "exp": 0, "cur_hp": -1, "items": []}], "side_progress": {"orlando": {"stage": 1, "guest": {"name": "客", "branch": "近戰", "job": "劍聖", "skills": [], "items": [], "level": 3, "exp": 0, "cur_hp": -1}}}})
	check(float(mig2_main.party[0]["growth"]["hp"]) == 150.0, "讀檔遷移：party無growth回推補上")
	check(float(mig2_main.side_progress["orlando"]["guest"]["growth"]["hp"]) == 50.0, "讀檔遷移：分支客座無growth回推補上")
	mig2_main.free()
	# ---- 轉職預覽與 branch 同步（Friday 總檢第6段）----
	var jpv_m := Data.make_member({"name": "洛恩", "branch": "近戰", "job": "劍士", "bg": ""})
	Data.gain_exp(jpv_m, Data.EXP_TUTORIAL) # Lv2，成長 HP+20/MP+10/攻+6/防+1
	jpv_m["items"] = ["iron_sword", "leather", "wind_boots", "first_aid_kit", "power_bracer"]
	var jpv: Dictionary = Data.job_change_preview(jpv_m, "元素法師")
	check(jpv_m["job"] == "劍士" and jpv_m["branch"] == "近戰" and jpv_m["items"].size() == 5, "轉職預覽不改本人")
	check(jpv["removed_items"] == ["鐵劍", "力量護腕"], "預覽列出跨系武器與超格道具卸下")
	check(int(jpv["stats"]["hp"]) == 290 and int(jpv["stats"]["mp"]) == 410 and int(jpv["stats"]["atk"]) == 126, "預覽轉後數值=新職業基礎+保留成長+還能裝的裝備")
	var jpv2_m := Data.make_member({"name": "米菈", "branch": "遠攻", "job": "弓手", "bg": ""})
	jpv2_m["skills"] = ["弓手_3", "弓手_2"]
	jpv2_m["items"] = ["hunting_bow", "cloth", "poison_arrow", "clear_spring", "trap_tool", "focus_headband", "power_bracer"]
	var jpv2: Dictionary = Data.job_change_preview(jpv2_m, "遊俠")
	check(jpv2["removed_skills"] == ["釘足箭"] and jpv2["removed_items"].size() == 4, "預覽列出專精技能與道具格7→3超格卸下")
	jpv_m["cur_hp"] = 999
	Data.change_job(jpv_m, "元素法師")
	check(jpv_m["branch"] == "遠攻" and jpv_m["job"] == "元素法師", "轉職後 branch 跟著新職業")
	check(float(jpv_m["growth"]["hp"]) == 20.0 and int(jpv_m["level"]) == 2, "change_job 保留等級與累積成長")
	check(int(jpv_m["cur_hp"]) == int(Data.member_stats(jpv_m)["hp"]), "轉職後目前HP夾到新上限、不顯示超過上限")
	check(Data.allowed_jobs(jpv_m).size() == 9, "洛恩跨系後仍可轉三系九職業")
	var stale_m := {"name": "巴爾特", "branch": "遠攻", "job": "重裝", "level": 2, "exp": 0, "skills": [], "items": [], "cur_hp": -1}
	check(Data.allowed_jobs(stale_m) == ["重裝", "狂戰", "劍士"], "allowed_jobs 以目前職業系別為準、不看舊 branch 欄位")
	# ---- 訓練／外出／神殿（Friday 總檢第7段）----
	# 神殿預覽不改本人，損失／等級／數值／成長去向與實際轉移一致
	var tp_src := Data.make_member({"name": "預覽來源", "branch": "遠攻", "job": "元素法師", "bg": ""})
	Data.gain_exp(tp_src, 36000) # Lv16，成長 HP+180/MP+240/攻+105
	tp_src["skills"] = ["元素法師_1", "元素法師_7"]
	var tp_tgt := Data.make_member({"name": "預覽目標", "branch": "近戰", "job": "劍士", "bg": ""})
	Data.gain_exp(tp_tgt, Data.EXP_TUTORIAL) # Lv2
	var tp: Dictionary = Data.temple_preview(tp_src, tp_tgt)
	check(int(tp_src["exp"]) == 36000 and int(tp_src["level"]) == 16 and int(tp_tgt["exp"]) == Data.EXP_TUTORIAL, "神殿預覽不改本人")
	check(int(tp["gain"]) == 32000 and int(tp["loss"]) == 4000 and int(tp["src_level"]) == 1 and int(tp["tgt_level"]) == 15 and int(tp["new_tier"]) == 6, "神殿預覽損失上限與目標等級／新開階級")
	check(float(tp["src_growth_cleared"]["hp"]) == 180.0 and int(tp["src_stats"]["hp"]) == 240, "神殿預覽來源成長歸零後數值（法師基礎180＋布衣60）")
	check(float(tp["tgt_growth_gain"]["hp"]) == 260.0 and float(tp["tgt_growth_gain"]["atk"]) == 78.0, "神殿預覽目標成長依目前職業（劍士Lv2→15）")
	# 追趕門檻快照：以結算前平均判定，不因先升級者拉高平均而改變
	check(Data.catchup_eligible({"level": 2}, 2.5) and not Data.catchup_eligible({"level": 2}, 2.0) and not Data.catchup_eligible({"level": 3}, 2.5), "追趕資格=等級低於快照平均（等於平均不算）")
	# 訓練分配總量：11人總量高於12人（階梯比例的已知陷阱，待使用者拍板是否平滑）
	check(Data.train_exp(0, 11) * 11 == 7865 and Data.train_exp(0, 12) * 12 == 7800, "訓練11人合計7865＞12人7800（現行比例記錄）")

	# ---- 一級8項拍板實作（2026-12-30）----
	# 訓練基準隨輪次 +7%/輪：6人訓練 vs 外出同量級但不勝（79%+無掉落）
	check(Data.train_pool_exp(4) == 12480 and Data.train_exp(4, 6) == 3994 and Data.outside_exp(4) == 5070, "訓練決賽前基準12480、6人每人3994＜外出5070")
	check(Data.train_exp(1, 6) == 1669 and Data.train_exp(2, 6) == 2371 and Data.train_exp(3, 6) == 3146, "訓練6人各輪1669/2371/3146隨輪次增加")
	check(Data.train_exp(4, 6) < Data.outside_exp(4) and Data.train_exp(4, 1) > Data.outside_exp(4), "訓練6人不勝外出、專練1人勝外出")
	# 支援HP成長12（聖女本來12不動）
	check(float(Data.GROWTH["治療師"]["hp"]) == 12.0 and float(Data.GROWTH["祝福者"]["hp"]) == 12.0 and float(Data.GROWTH["詛咒師"]["hp"]) == 12.0 and float(Data.GROWTH["聖女"]["hp"]) == 12.0, "支援三職HP成長12")
	# 神殿來源回Lv1卸下超解鎖技能/被動，1-2階與道具保留；預覽列卸下清單
	var tu_src := Data.make_member({"name": "轉出法師", "branch": "遠攻", "job": "元素法師", "bg": ""})
	Data.gain_exp(tu_src, 36000) # Lv16
	tu_src["skills"] = ["元素法師_1", "元素法師_2", "元素法師_3", "元素法師_7", "passive_atk", "passive_mp", "passive_move"]
	var tu_items: Array = tu_src["items"].duplicate()
	var tu_tgt := Data.make_member({"name": "接收者", "branch": "近戰", "job": "劍士", "bg": ""})
	var tu_pv: Dictionary = Data.temple_preview(tu_src, tu_tgt)
	check(tu_pv["src_removed_skills"] == ["雷鏈", "隕石", "魔力充盈", "疾行"], "神殿預覽列出會卸下的超解鎖技能/被動")
	check(tu_src["skills"].size() == 7, "神殿預覽不改本人技能")
	var tu_removed: Array = []
	Data.temple_transfer(tu_src, tu_tgt, tu_removed)
	check(tu_src["level"] == 1 and tu_src["skills"] == ["元素法師_1", "元素法師_2", "passive_atk"], "神殿來源Lv1只留1-2階與Lv1解鎖被動")
	check(tu_removed == ["雷鏈", "隕石", "魔力充盈", "疾行"] and tu_src["items"] == tu_items, "神殿卸下清單正確、道具不動")
	# 分支敗北回城鎮接續：進度stage保留、行動0也能接續（不扣行動、已贏場次不重打）
	var br_main = MainScript.new()
	br_main._apply_state({"scale_version": 2, "party": [{"name": "洛恩", "branch": "近戰", "job": "劍士", "skills": [], "level": 5, "exp": 0, "cur_hp": -1, "items": []}], "side_progress": {"orlando": {"stage": 2, "guest": {"name": "奧蘭多", "branch": "近戰", "job": "劍聖", "skills": [], "items": [], "level": 3, "exp": 2535, "cur_hp": 1}}}, "actions_left": 0, "round_idx": 1})
	check(int(br_main.side_progress["orlando"]["stage"]) == 2 and int(br_main.side_progress["orlando"]["guest"]["exp"]) == 2535, "分支接續進度保留第2場與客座經驗（已贏場次不重領）")
	check(not br_main._side_entry_disabled(), "分支接續行動0也能進地點拜訪（不扣行動）")
	br_main.free()

	# ---- 二級1-18+21拍板實作（2026-12-30）----
	# 掉落混入已持有：8選4候選6未持有+2已持有、9選4為7+2（已持有池夠時）
	var mix_inv := {"steel_sword": 1, "iron_sword": 1, "leather_armor": 1}
	# iron_sword/leather_armor 若為基礎不進池，改用實際池內道具組已持有
	mix_inv = {}
	var pool_ids: Array = []
	for e in Data.ITEMS:
		if int(e[4]) >= 1:
			pool_ids.append(e[0])
	for k in range(5):
		mix_inv[pool_ids[k]] = 1
	var mix_rng := RandomNumberGenerator.new()
	mix_rng.seed = 99
	var mix8 := Data.draw_drops(mix_rng, mix_inv, 0, 8)
	var mix_owned := 0
	for cid in mix8:
		if int(mix_inv.get(cid, 0)) == 1:
			mix_owned += 1
	check(mix8.size() == 8 and mix_owned == 2, "掉落8選4混入2件已持有（6新+2舊）")
	var mix9 := Data.draw_drops(mix_rng, mix_inv, 0, 9)
	var mix9_owned := 0
	for cid in mix9:
		if int(mix_inv.get(cid, 0)) == 1:
			mix9_owned += 1
	check(mix9.size() == 9 and mix9_owned == 2, "萬寶囊9選4混入2件已持有（7新+2舊）")
	var mix_none := Data.draw_drops(mix_rng, {}, 0, 8)
	check(mix_none.size() == 8, "無已持有時候選全未持有補滿8件")
	# 追趕門檻出戰6人平均：板凳Lv1不拉低
	var dep_party: Array = []
	var dep_names: Array = []
	for i in range(6):
		var dm := Data.make_member({"name": "出戰%d" % i, "branch": "近戰", "job": "劍士", "bg": ""})
		dm["level"] = 5
		dep_party.append(dm)
		dep_names.append(dm["name"])
	for i in range(6):
		var bm := Data.make_member({"name": "板凳%d" % i, "branch": "近戰", "job": "劍士", "bg": ""})
		dep_party.append(bm)
	check(Data.deployed_avg_level(dep_party, dep_names) == 5.0 and Data.party_avg_level(dep_party) == 3.0, "追趕門檻出戰平均5.0（全隊平均3.0，板凳不拉低）")
	check(Data.catchup_amount_avg(dep_party[6], 5.0, 1000) == 1500 and Data.catchup_amount_avg(dep_party[0], 5.0, 1000) == 1000, "板凳Lv1訓練追趕×1.5、出戰Lv5等於平均不追趕")
	# 成就進度文字：編成差幾人／收集／全外出／無人倒地
	var ach_main = MainScript.new()
	ach_main.party = dep_party.slice(0, 6)
	ach_main.deployed = dep_names
	ach_main.inventory = {"steel_sword": 1}
	ach_main.achievements_owned = ["wanbao"]
	ach_main.run_tracking = {"ally_downed_main": false, "outside_actions": 3, "total_actions": 3, "all_outside_failed": false}
	check(ach_main._achievement_progress("iron_wall_emblem").contains("6／6"), "成就進度全近戰編成6/6")
	check(ach_main._achievement_progress("eagle_eye_lens").contains("差 6 人"), "成就進度全遠攻差6人")
	check(ach_main._achievement_progress("wanbao").contains("已取得"), "成就進度已取得標示")
	check(ach_main._achievement_progress("hunter_compass").contains("3／3"), "成就進度全外出3/3")
	check(ach_main._achievement_progress("undefeated_banner").contains("無人倒地"), "成就進度無人倒地進行中")
	ach_main.run_tracking["all_outside_failed"] = true
	check(ach_main._achievement_progress("hunter_compass").contains("失去資格"), "成就進度全外出失去資格")
	# 小酒館傳聞：解鎖前三位線索都在，加入後消失
	ach_main.party = dep_party.slice(0, 6)
	var rumors0: Array = ach_main._tavern_rumors()
	check(rumors0.size() == 5, "小酒館傳聞真線索3+一般2")
	ach_main.party.append(Data.make_member({"name": "奧蘭多", "branch": "近戰", "job": "劍聖", "bg": ""}))
	check(ach_main._tavern_rumors().size() == 4, "奧蘭多加入後其傳聞消失")
	ach_main.free()

	if failures == 0:
		print("ALL TESTS PASSED")
	else:
		printerr("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
