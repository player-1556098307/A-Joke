extends "res://tests/round_boundaries_test.gd"

func p(id: int) -> PlayerState:
	return gm.get_player(id)

func book(id: int) -> PlayerMatchStats:
	return gm._match_record.player_stats[id]

func charge(id: int) -> void:
	check(gm.submit_action(id,Action.CHARGE,-1,-1),"聚气后继续下一轮")

func test_fatal_hits() -> void:
	for id in [0,1]:
		await start(["shisui","hashirama","naruto"] if id == 0 else ["hashirama","shisui","naruto"])
		p(id).hp = 1
		p(id).energy = 1
		p(id).has_kotoamatsukami_skill = true
		p(1-id).hp = 1
		p(1-id).counter_stance = true
		win(id)
		cast(id,"普攻",1-id)
		check(not p(id).is_alive and not p(1-id).is_alive and gm._koto_pending.is_empty(),"双亡与座次无关")
		check(gm._match_record.winner_id == 2 and gm._current_phase == Phase.GAME_OVER,"双亡后选出唯一幸存者")
	await start(["shisui","naruto","hashirama"])
	p(0).has_kotoamatsukami_skill = true
	p(0).energy = 2
	p(1).hp = 2
	p(1).energy = 2
	p(2).energy = 1
	win(0)
	cast(0,"普攻",1)
	win(2)
	cast(2,"普攻",0)
	gm.submit_bell_decision(2,true)
	win(1)
	cast(1,"普攻",2)
	check(p(1).last_hit_by_id == 2 and gm._koto_pending.is_empty() and not p(1).is_alive,"反击致死不沿用止水的旧命中")
	await start(["izuna","naruto","shisui"])
	p(0).energy = 3
	p(0).glory_charge = 3
	p(1).hp = 3
	p(2).energy = 1
	p(2).has_kotoamatsukami_skill = true
	win(2)
	cast(2,"普攻",1)
	win(0)
	charge(0)
	win(1)
	gm.submit_glory_decision(0,true)
	check(p(1).hp == 0 and p(1).last_hit_by_id == 0,"荣耀致死归属于实际施法者")
	check(not ActionRules.target_issue(p(0),p(0).get_all_skills()[0],p(1),gm._distance_system).is_empty(),"待离场的零血者不能被选为新目标")
	charge(0)
	check(not p(1).is_alive and gm._koto_pending.is_empty(),"荣耀不会触发其他角色夺舍")

func test_body_and_rewind() -> void:
	await start(["shisui","edohashirama","naruto"])
	p(1).hp = 5
	p(1).energy = 6
	p(0).energy = 8
	win(0)
	cast(0,"须佐能乎·斩",1)
	win(0)
	cast(0,"须佐能乎·螺旋",1)
	gm.kotoamatsukami_made.emit(0,true)
	win(0)
	charge(0)
	check(p(0).takeover_active and p(0).energy == 6 and p(0).max_energy == 6,"夺舍按新角色封顶")
	check(gm._get_skill_by_name(p(0),"须佐能乎·九十九") == null and not p(0).has_kotoamatsukami_skill,"原身技能只留在快照")
	await start(["naruto","shisui_new","shisui_new","sasuke"])
	p(0).hp = 1
	for id in [1,2,3]: p(id).energy = 4
	win(3)
	cast(3,"普攻",0)
	win(1)
	gm.submit_backtrack_decision(1,true)
	charge(1)
	check(p(0).is_alive and book(0).elimination_round == -1,"回溯复活清除离场")
	win(2)
	gm.submit_backtrack_decision(2,true)
	check(not p(0).is_alive and book(0).elimination_round == 1 and book(0).elimination_reason == "HP归零",
		"撤销复活恢复原始离场记录")
	check(book(3).total_damage_dealt == 1 and 0 not in gm._distance_system._seat_order,"保留历史累计且不重复离场")
	charge(2)

func test_boss_and_copy() -> void:
	await start(["sasuke","zeus"])
	p(1).hp = 1
	p(0).energy = 6
	win(0)
	cast(0,"千鸟",1)
	check(p(1).is_zeus_phase2 and p(1).bati_active and p(1).paralyze_turns == 0,"真实换形清控并激活霸体")
	win(0)
	cast(0,"千鸟",1)
	check(p(1).hp == 48 and p(1).paralyze_turns == 0 and 1 in gm._rps_participants,"二阶段继续受伤且免疫控制")
	win(1)
	var index := p(1).get_all_skills().find(gm._get_skill_by_name(p(1),"神大罚"))
	p(1).hp = 25.5
	check(not gm.submit_action(1,Action.USE_SKILL,index,0) and p(1).action_points == 3 and not p(1).zeus_judgement_used,
		"神大罚超出阈值拒绝且不消耗行动")
	p(1).hp = 25
	cast(1,"神大罚",0)
	check(p(0).hp == 1 and p(1).action_points == 2 and p(1).zeus_judgement_used,"神大罚边界生效")
	await start(["emiya","zeus"])
	p(0).energy = 4
	win(0)
	for label in ["神大罚","变异军团"]:
		var skill := gm._get_skill_by_name(p(1),label)
		gm.submit_project_skill(0,1,skill.resource_path)
		check(not skill.can_be_copied() and p(0).projected_skill == null and p(0).energy == 4 and gm._current_phase == Phase.PREPARATION,
			"专属技能不能投影，可继续改选 " + label)
	gm.submit_project_skill(0,1,gm._get_skill_by_name(p(1),"神盾").resource_path)
	var copy := p(0).get_all_skills().find(p(0).projected_skill)
	check(gm.submit_action(0,Action.USE_SKILL,copy,0),"使用投影在行动列表中的真实索引")
	check(p(0).shield == 1 and p(0).energy == 3,"普通主动技能投影正常施放")

func test_reactions() -> void:
	for when in ["before","after","end"]:
		await start(["naruto","minato","sasuke"])
		p(0).energy = 1
		p(0).ftg_marked_by.append(1)
		p(1).energy = 2
		if when == "before": p(1).paralyze_turns = 2
		win(0)
		cast(0,"普攻",1)
		check(gm._ftg_pending.is_empty() == (when == "before"),"麻痹前后拦截窗口 " + when)
		if when == "end":
			gm.end_session()
		elif when == "after":
			p(1).paralyze_turns = 2
		gm.submit_ftg_intercept(1,BattleSession.FTGChoice.DODGE,-1)
		gm.submit_rasengan_counter(1,true)
		check(p(1).energy == 2 and 1 in p(0).ftg_marked_by and p(0).hp == 6,"禁止闪避和反击时不消耗资源 " + when)
		if when == "end":
			check(gm._current_phase == Phase.SETUP and p(1).hp == 8,"结束会话后不执行迟到的技能")
		else:
			check(p(1).hp == 7 and gm._current_round_number == 2,"拦截失效时原攻击结算一次")
	await start(["edohashirama","sasuke","naruto"])
	p(0).energy = 1
	p(1).energy = 3
	win(0)
	cast(0,"普攻",2)
	win(1)
	cast(1,"千鸟",0)
	win(1)
	check(gm._sole_winner_id == 1 and p(0).force_win_next_round and p(0).paralyze_turns == 1,"麻痹期间保留必赢回合")
	charge(1)
	win(1)
	check(gm._sole_winner_id == 0 and not p(0).force_win_next_round,"恢复后只消费一次必赢")
	for move in ["仙法·木龙覆花海","麒麟"]:
		await start(["hashirama" if move.begins_with("仙法") else "sasuke2","minato","naruto","sakura"])
		p(0).energy = 8
		p(0).team_id = 1
		p(1).team_id = 2
		p(2).team_id = 2
		p(3).team_id = 1
		if move == "麒麟":
			win(0)
			cast(0,"火遁·豪龙火",1)
		p(2).ftg_marked_by.append(1)
		win(0)
		cast(0,move,1)
		gm.submit_ftg_intercept(1,BattleSession.FTGChoice.SWAP,2)
		check(p(2).hp == (3 if move=="麒麟" else 4) and p(2).paralyze_turns == (1 if move=="麒麟" else 3),
			"换位后同一人不重复承受群伤或溅射 " + move)
		if move != "麒麟": check(p(3).hp == p(3).get_max_hp() - 2,"群攻按描述波及队友")
	await start(["minato","naruto"])
	win(0)
	cast(0,"飞雷神聚",-1)
	check(p(0).energy == 0 and p(0).ftg_marks == 4 and book(0).charge_count == 0,"飞雷神聚只补标记")

func test_damage_paths() -> void:
	for move in ["宇智波流·日晕舞","须佐能乎·斩","漂泊九尾"]:
		await start(["edohashirama","shisui","big_herta","minato"])
		p(0).stomp_active = 2
		p(0).jiedu_by.append(2)
		p(0).counter_stance = move == "漂泊九尾"
		var actor := 3 if move == "漂泊九尾" else 1
		p(actor).energy = 8
		win(actor)
		cast(actor,move,0)
		if move == "宇智波流·日晕舞": gm.submit_hiano_interrupt(1,0)
		var hits := 1 if move == "须佐能乎·斩" else 3
		check(p(2).energy == hits and p(0).force_win_next_round and p(0).energy == hits + int(move == "漂泊九尾"),
			"每个有效伤害段触发跺脚和格局打开各一次 " + move)
		if move == "漂泊九尾":
			check(p(0).hp == 6.5 and p(3).hp == 8 and book(3).total_damage_taken == 0,"招架不放大半点伤害，九尾无敌免疫反击")
	for hero in ["naruto","naruto_fy"]:
		await start([hero,"sasuke"])
		p(0).hp = 2
		p(0).energy = 5
		p(0).damage_bonus_basic = 1
		p(0).lifesteal_per_hit = 1
		p(1).damage_reduction = .5
		win(0)
		cast(0,"螺旋丸",1)
		if hero == "naruto":
			win(1)
			charge(1)
		check(book(0).total_damage_dealt == 3.5 and book(1).total_damage_blocked == .5 and p(0).hp == 3 and book(0).total_healing == 1,
			"螺旋丸增减伤与吸血 " + hero)

func test_statistics() -> void:
	await start(["naruto","zeus"])
	win(1)
	cast(1,"变异军团",1)
	var soldier: PlayerState = gm._players.back()
	soldier.is_human = true
	soldier.energy = 1
	cast(1,"神盾",1)
	check(book(1).shield_blocked_count == 0 and gm._match_record.skill_use_logs.back().effects_summary == "护盾1","授盾只记增量")
	win(soldier.player_id)
	cast(soldier.player_id,"普攻",0)
	check(book(0).total_damage_taken == 1 and not gm._match_record.player_stats.has(soldier.player_id),"召唤物命中只记被击方")
	await start(["caster","naruto"])
	win(0)
	cast(0,"Around Caliburn",1)
	gm.submit_lake_blessing(0,0)
	win(1)
	p(1).energy = 1
	cast(1,"普攻",0)
	check(book(0).total_damage_blocked == 2 and book(0).shield_blocked_count == 1 and book(1).shield_blocked_count == 0,"圣盾实际吸收才记格挡")
	await start(["mightgai","naruto"])
	p(0).gate_count = 7
	p(0).hp = 15
	win(0)
	charge(0)
	check(book(0).total_healing == 1 and p(0).hp == 15,"八门按上限计实际回复，后续燃烧独立结算")
	p(0).hp = 1.5
	p(0).damage_double_next = true
	win(1)
	charge(1)
	check(p(0).hp == 1 and p(0).is_alive and not p(0).damage_double_next,"翻倍燃烧最低保留1血")

func _ready() -> void:
	seed(20261220)
	add_child(gm)
	await test_fatal_hits()
	await test_body_and_rewind()
	await test_boss_and_copy()
	await test_reactions()
	await test_damage_paths()
	await test_statistics()
	gm.end_session()
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
