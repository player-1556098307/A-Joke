extends "res://tests/round_boundaries_test.gd"

func test_delayed_damage() -> void:
	for shield in [0,1,3]:
		await start(["sasuke","oberon","big_herta"])
		var target := gm.get_player(1)
		target.jiedu_by.append(2)
		gm.get_player(0).energy = 3
		win(0)
		cast(0,"豪火球之术",1)
		check(gm.get_player(2).energy == 1, "12 主伤害仅回一次气")
		win(1)
		gm.submit_night_curtain(1,true)
		cast(1,"仲夏夜之梦",-1)
		check(target.shield == 3, "11 仲夏夜之梦获得三盾")
		target.shield = shield
		var hp := target.hp
		gm.submit_dream_end(1,0)
		var absorbed := mini(2,shield)
		check(target.shield == shield - absorbed and target.hp == hp - (2 - absorbed) and
			not gm.get_player(0).damage_double_next, "11 翻倍灼烧先抵盾再扣血，盾=" + str(shield))
		var stats: PlayerMatchStats = gm._match_record.player_stats[1]
		check(stats.total_damage_blocked == absorbed and stats.total_damage_taken == 4 - absorbed and
			gm._match_record.player_stats[0].total_damage_dealt == 4 - absorbed, "11 统计增伤后吸收和扣血")
		check(gm.get_player(2).energy == (1 if shield == 3 else 2), "12 仅实际扣血回气，盾=" + str(shield))
	await start(["sasuke","naruto","big_herta"])
	gm.get_player(1).jiedu_by.append(2)
	gm.get_player(0).is_alive = false
	gm._apply_delayed_damage(gm.get_player(1),1,0)
	check(gm.get_player(2).energy == 1, "12 伤害来源死亡不影响存活标记者")
	gm.get_player(2).is_alive = false
	gm._apply_delayed_damage(gm.get_player(1),1,0)
	check(gm.get_player(2).energy == 1, "12 已离场标记者不能回气")

func test_binding_field() -> void:
	for mode in ["ffa","teams","tower"]:
		await start(["emiya","sasuke","naruto","sakura"])
		if mode != "ffa":
			for p in gm._players:
				p.team_id = 1 if p.player_id < 2 else 2
		if mode == "tower":
			gm._is_tower_mode = true
			gm._distance_system.swap_seats(2,3)
		var actor := gm.get_player(0)
		actor.energy = 3
		win(0)
		gm.submit_project_skill(0,-1,"")
		cast(0,"无限剑制",-1)
		var expected := [1,3] if mode == "ffa" else ([2] if mode == "tower" else [3])
		check(actor.binding_field_targets == expected, "13 仅锁定邻座敌人 " + mode)
		var chidori := gm._get_skill_by_name(gm.get_player(1),"千鸟")
		check(actor.binding_field_skills.has(chidori) == (mode == "ffa"), "13 不复制队友技能 " + mode)

func test_revival() -> void:
	for again in [false,true]:
		await start(["sasuke","naruto","shisui_new"])
		gm.get_player(0).energy = 2
		gm.get_player(0).hp = 1
		gm.get_player(1).energy = 3
		gm.get_player(1).hp = 2
		gm.get_player(2).energy = 1
		gm.get_player(2).hp = 1
		win(0)
		cast(0,"千鸟",1)
		var stats: PlayerMatchStats = gm._match_record.player_stats[1]
		check(stats.elimination_round == 1, "14 首轮已离场")
		win(2)
		gm.submit_backtrack_decision(2,true)
		check(stats.elimination_round == -1 and stats.elimination_reason.is_empty(), "14 复活清除离场标记")
		gm.submit_action(2,Action.CHARGE,-1,-1)
		if again:
			win(0)
			cast(0,"千鸟",1)
			check(stats.elimination_round == 3, "14 再次离场记录新轮次")
		else:
			win(1)
			cast(1,"普攻",0)
			win(1)
			cast(1,"普攻",2)
			var record := MatchRecord.from_dict(gm._match_record.to_dict())
			check(record.has_won(1) and record.player_stats[1].elimination_round == -1 and
				record.player_stats[1].final_hp == 2, "14 结算序列化后赢家仍在场")

func test_damage_credit() -> void:
	await start(["herta","naruto","sakura"])
	gm.get_player(0).energy = 1
	gm.get_player(1).hp = 3
	win(0)
	cast(0,"普攻",1)
	var stats := gm._match_record.player_stats
	check(stats[0].skill_use_count == 1 and stats[0].total_damage_dealt == 3 and
		stats[1].total_damage_taken == 2 and stats[2].total_damage_taken == 1, "15 砖石伤害逐人计入战报")
	check(gm._match_record.skill_use_logs.size() == 1 and gm._match_record.skill_use_logs[0].total_damage == 3,
		"15 连锁归入原技能")
	await start(["herta","naruto","sasuke","sakura"])
	gm.get_player(0).energy = 1
	gm.get_player(1).hp = 3
	gm.get_player(2).hp = 3
	win(0)
	cast(0,"普攻",2)
	stats = gm._match_record.player_stats
	check(stats[0].total_damage_dealt == 7 and stats[0].skill_use_count == 1 and
		stats[1].total_damage_taken == 2 and stats[2].total_damage_taken == 3 and stats[3].total_damage_taken == 2,
		"15 砖石两次连锁只记六段额外命中")
	var tower := TowerManager.new()
	tower._party = [{"character":gm.get_player(0).character}]
	var totals := {}
	tower.accumulate_totals(totals,gm._match_record)
	check(totals[0].damage_dealt == 7, "15 跨层累计包含连锁")
	tower.free()
	for ally in ["shisui_new","herta","big_herta"]:
		await start(["caster",ally,"naruto"])
		gm.get_player(0).sword_forge_unlocked = true
		var actor := gm.get_player(1)
		var victim := gm.get_player(2)
		victim.hp = 3
		win(0)
		cast(0,"圣剑锻造",1)
		var skill := "魔法" if ally == "big_herta" else "普攻"
		var choice: int = gm._sword_forge_pending.target_skills.find(gm._get_skill_by_name(actor,skill))
		gm.submit_sword_forge(0,choice,2)
		stats = gm._match_record.player_stats
		check(stats[0].skill_use_count == 1 and stats[1].skill_use_count == 1 and
			stats[0].total_damage_dealt == 0 and stats[1].total_damage_dealt > 0, "15 锻造和实际施放分别记一次 " + ally)
		if ally == "shisui_new":
			check(actor.phantom_count == 1 and actor.energy == 0 and stats[1].total_damage_dealt == 1,
				"15 免费普攻命中获得幻影")
		elif ally == "herta":
			check(victim.hp == 1 and stats[1].total_damage_dealt == 3, "15 免费普攻也能触发砖石")
		else:
			check(stats[1].total_damage_dealt == 4 and stats[2].total_damage_taken == 4, "15 魔法不重复计伤")

func test_judgement() -> void:
	for protection in ["none","bati","invincible","nine_tails"]:
		await start(["naruto","zeus"])
		var target := gm.get_player(0)
		target.bati_active = protection == "bati"
		target.invincible_turns = int(protection == "invincible")
		target.nine_tails_invincible = protection == "nine_tails"
		gm.get_player(1).hp = 24
		win(1)
		cast(1,"神大罚",0)
		var turns := 3 if protection == "none" else 0
		check(target.hp == 1 and target.paralyze_turns == turns, "16 神大罚设血与控制独立 " + protection)
		check(gm._current_snapshot.actions[0].effect_results[0].paralyzed == turns, "16 真实控制回合写入日志 " + protection)
		check(("免疫" in gm._match_record.skill_use_logs[0].effects_summary) == (turns == 0), "16 战报反映控制免疫 " + protection)

func test_fatal_source() -> void:
	var eliminations := []
	gm.player_eliminated.connect(func(id): eliminations.append(id))
	for health in [1,2]:
		eliminations.clear()
		await start(["sasuke","sakura","minato"])
		var victim := gm.get_player(1)
		victim.hp = health
		victim.delayed_damages.append({"damage":1.0,"attacker_id":0,"trigger_in":1})
		gm.get_player(2).nine_tails_stage = 1
		win(0)
		gm.submit_action(0,Action.CHARGE,-1,-1)
		var stats: PlayerMatchStats = gm._match_record.player_stats[1]
		var expected := "延迟伤害" if health == 1 else "九尾"
		check(stats.elimination_reason == expected and victim.last_hit_by_id == (0 if health == 1 else 2),
			"17 首次致死事件决定来源 " + expected)
		check(stats.total_damage_taken == health, "17 已致死目标不再计入后续伤害")
		check(eliminations == [1], "17 淘汰只广播一次")
	await start(["minato","naruto"])
	gm.get_player(0).energy = 5
	gm.get_player(1).hp = 1
	win(0)
	cast(0,"漂泊九尾",-1)
	check(gm._match_record.player_stats[1].elimination_reason == "九尾", "17 释放轮九尾致死")

func test_control_reset() -> void:
	await start(["naruto","sasuke"])
	gm.set_control_mode(0,PlayerState.ControlMode.AUTO)
	gm.end_session()
	check(gm.controls.modes.is_empty(), "18 离开对局后清空席位操作方式")
	var tower := TowerManager.new()
	tower.battle = gm
	add_child(tower)
	var party := [{"character":CharacterRegistry.get_character("naruto"),"is_human":true}]
	tower.start_tower(party)
	check(gm.get_player(0).control_mode == PlayerState.ControlMode.MANUAL, "18 经典切尖塔恢复手动")
	gm.set_control_mode(0,PlayerState.ControlMode.ASSIST)
	tower.start_next_floor()
	check(gm.get_player(0).control_mode == PlayerState.ControlMode.ASSIST, "18 同次换层保留模式")
	tower.start_tower(party,3)
	check(gm.get_player(0).control_mode == PlayerState.ControlMode.MANUAL, "18 另一次挑战不沿用旧席位")
	gm.set_control_mode(0,PlayerState.ControlMode.AUTO)
	tower.start_tower([{"character":CharacterRegistry.get_character("caster"),"is_human":false},party[0]])
	check(gm.get_player(1).control_mode == PlayerState.ControlMode.MANUAL and gm.controls.modes.is_empty(),
		"18 真人换位后旧席位没有残留模式")
	gm.end_session()

func _ready() -> void:
	add_child(gm)
	await test_delayed_damage()
	await test_binding_field()
	await test_revival()
	await test_damage_credit()
	await test_judgement()
	await test_fatal_source()
	await test_control_reset()
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
