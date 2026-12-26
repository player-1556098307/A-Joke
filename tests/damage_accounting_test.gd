## 伤害与统计按来源核对。各场景独立开局，追踪回调发生时已经写入的数值。
extends "res://tests/round_boundaries_test.gd"

var events := []

func begin(ids: Array) -> void:
	await start(ids)
	events.clear()

func observe(kind: String) -> void:
	var stats := gm._match_record.player_stats
	events.append([kind,stats[0].total_damage_dealt,stats[1].total_damage_dealt,stats[1].total_damage_blocked])

func trace(label: String) -> void:
	var record := MatchRecord.from_dict(gm._match_record.to_dict())
	var rows := []
	for p in gm._players:
		if not record.player_stats.has(p.player_id): continue
		var s: PlayerMatchStats = record.player_stats[p.player_id]
		rows.append([p.hp,p.energy,p.shield,p.clone_count,p.last_hit_by_id,s.total_damage_dealt,
			s.total_damage_taken,s.total_damage_blocked,s.total_healing,s.skill_use_count,s.elimination_reason])
	var logs := []
	for entry in record.skill_use_logs:
		logs.append([entry.actor_id,entry.skill_name,entry.total_damage,entry.effects_summary])
	print("DAMAGE_TRACE ",JSON.stringify([label,rows,logs,events]))

func test_hit() -> void:
	await begin(["naruto_fy","sasuke"])
	var actor := gm.get_player(0)
	var victim := gm.get_player(1)
	actor.hp = 7.5
	actor.energy = 2
	actor.lifesteal_per_hit = 2
	victim.hp = .5
	victim.shield = 1
	victim.damage_reduction = .5
	win(0)
	cast(0,"螺旋丸",1)
	trace("overkill")
	check(events == [["skill",0.0,0.0,0.0],["out",1.5,0.0,1.5]],"技能回调时尚未记账，离场回调已可见")
	var stats := gm._match_record.player_stats
	check(victim.hp == 0 and victim.shield == 0 and victim.last_hit_by_id == 0,"先减盾与坚壁，最低零血")
	check(stats[0].total_damage_dealt == 1.5 and stats[1].total_damage_taken == 1.5 and stats[1].total_damage_blocked == 1.5,"含溢出伤害，抵挡独立统计")
	check(stats[0].total_healing == .5 and actor.hp == 8,"吸血只记有效回复")
	check(gm._match_record.skill_use_logs[0].total_damage == 1.5 and gm._current_snapshot.actions[0].effect_results[0].damage_dealt == 1.5,"技能战报与行动明细保留小数")
	check(gm._match_record.skill_use_logs[0].effects_summary.begins_with("1.5伤害"),"普通伤害摘要保留半点")
	for shield in [0,1]:
		await begin(["minato","hashirama"])
		victim = gm.get_player(1)
		victim.shield = shield
		victim.counter_stance = true
		win(0)
		cast(0,"飞雷神",1)
		trace("mark"+str(shield))
		check(events == [["counter",0.0,0.0,0.0],["skill",0.0,0.0,0.0]],"即时反击和用技信号先于统计")
		stats = gm._match_record.player_stats
		check(stats[0].total_damage_dealt == (.5 if shield==0 else 0.0) and victim.shield == 0,"飞雷神半点伤害不因招架放大，半点吸收消耗一盾")
		check(stats[1].total_damage_dealt == 1 and stats[0].total_damage_taken == 1 and victim.energy == 1,"反击只记一次且获得一点气")

func test_special() -> void:
	for clone in [0,1]:
		await begin(["mightgai","hashirama"])
		var actor := gm.get_player(0)
		var victim := gm.get_player(1)
		actor.unlocked_skills.append(preload("res://resources/characters/skills/夜凯.tres"))
		actor.clone_count = 1
		actor.energy = 4
		victim.shield = -1
		victim.clone_count = clone
		win(0)
		var index := actor.get_all_skills().find(gm._get_skill_by_name(actor,"夜凯"))
		check(gm.submit_action(0,Action.USE_SKILL,index,1,1),"双龙戏珠支付一血")
		trace("blood_true"+str(clone))
		var stats := gm._match_record.player_stats
		check(actor.hp == 15 and actor.energy == 0 and stats[0].total_damage_taken == 0,"血付不是承伤")
		check(victim.shield == -1 and victim.clone_count == 0 and stats[1].total_damage_blocked == clone*10,"真实伤害保留圣盾，分身可全挡")
		check(stats[0].total_damage_dealt == (1-clone)*10 and stats[0].skill_use_count == 1,"真实伤害只计一次")
	await begin(["xiye","naruto"])
	var xiye := gm.get_player(0)
	var target := gm.get_player(1)
	xiye.hp = 5
	xiye.energy = 4
	target.shield = 3
	target.invincible_turns = 2
	win(0)
	cast(0,"原理血戒·断头台",1)
	trace("pierce")
	check(target.shield == 3 and target.hp == 2 and gm._match_record.player_stats[1].total_damage_taken == 4,"穿透忽略无敌和数值盾")
	for value in [103,105]:
		await begin(["xiye","naruto"])
		xiye = gm.get_player(0)
		xiye.energy = 6
		xiye.hp = 2
		win(0)
		seed(value)
		cast(0,"第七圣典·断罪死",1)
		trace("sentence"+str(value))
		var next := randi()
		print("DAMAGE_RNG ",value," ",next)
		var result: Dictionary = gm._current_snapshot.actions[0].effect_results[0]
		var stats := gm._match_record.player_stats
		check([result.damage_dealt,result.total_heal,result.instant_kill,next] == ([2.0,4.0,false,1927771119] if value==103 else [5.0,2.0,true,308673443]),
			"固定七轮结果及后续随机序列 "+str(value))
		check(result.rounds.size() == 7 and stats[0].total_healing == xiye.hp-2 and stats[0].total_healing == result.total_heal,"断罪死七轮与有效治疗")
		check(stats[0].total_damage_dealt == result.damage_dealt and stats[1].total_damage_taken == result.damage_dealt,"断罪死以七轮攻击伤害计分")

func test_reactions() -> void:
	for shield in [0,1,3]:
		await begin(["naruto","minato"])
		var attacker := gm.get_player(0)
		attacker.ftg_marked_by.append(1)
		attacker.energy = 1
		attacker.shield = shield
		gm.get_player(1).energy = 2
		win(0)
		cast(0,"普攻",1)
		gm.submit_ftg_intercept(1,BattleSession.FTGChoice.DODGE,-1)
		gm.submit_rasengan_counter(1,true)
		gm.submit_rasengan_counter(1,true)
		var book := gm._match_record.player_stats
		check(attacker.hp == 3+shield and gm.get_player(1).energy == 0,"闪避反击实际扣血和支付不变")
		check(book[1].total_damage_dealt == 3-shield and book[0].total_damage_taken == 3-shield,"螺旋丸反击只记穿盾部分一次")
		check(book[0].total_damage_blocked == shield and book[1].skill_use_count == 0,"反击抵挡归入受击者，不增加主动施放")
	for parry in [false,true]:
		await begin(["naruto","izuna"])
		gm.get_player(0).energy = 1
		gm.get_player(1).uchiha_stance = true
		gm.get_player(1).counter_stance = parry
		win(0)
		cast(0,"普攻",1)
		var book := gm._match_record.player_stats
		var amount := 1 + int(parry)
		check(gm.get_player(0).hp == 6-amount and book[1].total_damage_dealt == amount and book[0].total_damage_taken == amount,"宇智波流和普通招架各记一次")
		check(book[0].total_damage_dealt == 1 and book[1].skill_use_count == 0,"反击不混入来袭技能")
	await begin(["izuna","zeus"])
	win(1)
	cast(1,"变异军团",1)
	var summon: PlayerState = gm._players.back()
	summon.is_human = true
	summon.energy = 1
	cast(1,"神盾",1)
	gm.get_player(0).uchiha_stance = true
	win(summon.player_id)
	cast(summon.player_id,"普攻",0)
	var stats := gm._match_record.player_stats
	check(summon.hp == 5 and stats[0].total_damage_dealt == 1,"召唤物发动普攻时反击归泉奈")
	check(not stats.has(summon.player_id) and stats[0].skill_use_count == 0,"不为召唤物新增统计行或将反击计为施放")

func test_slash() -> void:
	for forged in [false,true]:
		await begin(["caster","shisui","naruto"] if forged else ["shisui","naruto"])
		var id := int(forged)
		var actor := gm.get_player(id)
		gm.get_player(id+1).shield = 1
		if forged:
			gm.get_player(0).sword_forge_unlocked = true
		else:
			actor.energy = 2
		win(0)
		if forged:
			cast(0,"圣剑锻造",1)
			var index: int = gm._sword_forge_pending.target_skills.find(gm._get_skill_by_name(actor,"须佐能乎·斩"))
			gm.submit_sword_forge(0,index,2)
			gm.submit_lake_blessing(0,0)
		else:
			cast(0,"须佐能乎·斩",1)
		var record := MatchRecord.from_dict(gm._match_record.to_dict())
		var book := record.player_stats
		check(book[id].skill_use_count == 1 and record.skill_use_logs.size() == id+1,"斩正常与锻造施放各记一次")
		check(record.skill_use_logs.size() > id and record.skill_use_logs[id].actor_id == id and record.skill_use_logs[id].effects_summary == "延迟2伤","斩归实际施法者，记录延迟效果")
		check(book[id].total_damage_dealt == 1 and book[id+1].total_damage_blocked == 1 and book[id+1].total_damage_taken == 1,"斩仅按延迟命中的结果入账")

func test_doubled_damage() -> void:
	for defense in ["none","clone","counter","curtain"]:
		await begin(["mightgai","hashirama"])
		var actor := gm.get_player(0)
		var victim := gm.get_player(1)
		actor.unlocked_skills.append(preload("res://resources/characters/skills/夜凯.tres"))
		actor.energy = 5
		actor.clone_count = 1
		actor.damage_double_next = true
		actor.night_curtain_active = defense == "curtain"
		victim.clone_count = int(defense == "clone")
		victim.counter_stance = defense == "counter"
		win(0)
		cast(0,"夜凯",1)
		var book := gm._match_record.player_stats
		var dealt: int = {"none":20,"clone":0,"counter":10,"curtain":0}[defense]
		var blocked := 0 if defense == "curtain" else 20-dealt
		check(book[0].total_damage_dealt == dealt and book[1].total_damage_taken == dealt,"翻倍真伤实际输出和承伤 "+defense)
		check(book[1].total_damage_blocked == blocked and gm._current_snapshot.actions[0].effect_results[0].damage_blocked == blocked,"翻倍真伤只记防御抵挡 "+defense)
	await begin(["naruto","izuna"])
	var half := SkillEffect.new()
	half.effect_type = SkillEffect.EffectType.TRUE_DAMAGE
	half.value = 0.5
	gm.get_player(1).uchiha_stance = true
	var hit := RoundResolver.apply_effect_standalone(half,gm.get_player(0),gm.get_player(1),gm._distance_system)
	check(hit.damage_dealt == 0.5 and hit.damage_blocked == 0,"招架不能放大半点真伤，抵挡不为负数")

func test_other_sources() -> void:
	for kind in ["delay","tails"]:
		await begin(["minato","hashirama"])
		var target := gm.get_player(1)
		target.counter_stance = true
		target.shield = 2
		if kind == "delay":
			target.delayed_damages.append({"trigger_in":1,"damage":3.0,"attacker_id":0})
		else:
			gm.get_player(0).nine_tails_stage = 2
		win(0)
		check(gm.submit_action(0,Action.CHARGE,-1,-1),"触发回合末伤害")
		trace(kind)
		check(events.size() == 2 and events[0] == ["counter",0.0,1.0,0.0] and events[1][1] == 2,"回合末反击在自身入账后、主伤害前发信号")
		var stats := gm._match_record.player_stats
		check(stats[0].total_damage_dealt == 2 and stats[0].total_damage_taken == 1 and stats[1].total_damage_dealt == 1,"回合末反击单独归因")
		check(target.shield == 2 and target.energy == 1 and stats[1].total_damage_blocked == (1 if kind=="delay" else 2),"回合末招架保留数值盾")
		check(gm._match_record.skill_use_logs.is_empty(),"回合末独立结算不虚增用技次数")
	await begin(["izuna","naruto"])
	var owner := gm.get_player(0)
	owner.energy = 4
	owner.glory_charge = 4
	gm.get_player(1).shield = 1
	win(1)
	gm.submit_glory_decision(0,true)
	trace("glory")
	check(events == [["glory",1.0,0.0,1.0]],"荣耀信号发出前记录进攻和抵挡")
	var book := gm._match_record.player_stats
	check(book[0].total_damage_dealt == 1 and book[1].total_damage_blocked == 1 and owner.energy == 4,"荣耀不扣气，正常记录伤害与吸收")
	await begin(["naruto","mightgai"])
	var gai := gm.get_player(1)
	gai.hp = 2
	gai.burning = true
	gai.berserker = true
	gai.took_damage_this_round = true
	win(0)
	gm.submit_action(0,Action.CHARGE,-1,-1)
	trace("burn")
	book = gm._match_record.player_stats
	check(book[0].total_damage_dealt == 0 and book[1].total_damage_taken == 2 and book[1].elimination_reason == "狂战士","燃烧与狂战士只记自身承伤，致命来源为后者")

func test_healing_and_judgement() -> void:
	await begin(["sakura","naruto"])
	var healer := gm.get_player(0)
	healer.hp = healer.get_max_hp() - 1.5
	healer.regen_per_round = 1
	healer.energy = 2
	win(0)
	cast(0,"治疗",0)
	trace("heal")
	check(healer.hp == healer.get_max_hp() and gm._match_record.player_stats[0].total_healing == 1.5,"行动开始回复与治疗有效值各计一次")
	await begin(["naruto","zeus"])
	gm.get_player(1).hp = 24
	win(1)
	cast(1,"神大罚",0)
	trace("judgement")
	var book := gm._match_record.player_stats
	check(gm.get_player(0).hp==1 and book[0].total_damage_taken==0 and book[1].total_damage_dealt==0,"设血不是伤害")
	check(book[1].skill_use_count == 1 and book[1].paralyze_applied_count==1 and book[0].paralyze_suffered_count==1,"单记控制与施放")

func test_summon() -> void:
	await begin(["naruto","zeus"])
	var boss := gm.get_player(1)
	win(1)
	cast(1,"变异军团",1)
	cast(1,"神盾",1)
	var summon: PlayerState = gm._players.back()
	summon.hp = 0
	gm._enter_phase(Phase.ROUND_END)
	trace("summon")
	var stats := gm._match_record.player_stats
	check(boss.hp == 49 and boss.shield == 1 and stats[1].total_damage_taken == 1,"召唤物爆炸绕盾，宙斯只记一次承伤")
	check(stats[0].total_damage_dealt == 0 and stats[1].total_damage_dealt == 0,"爆炸不归入操作者攻击")

func test_forge() -> void:
	await begin(["caster","naruto_fy","hashirama"])
	gm.get_player(0).sword_forge_unlocked = true
	gm.get_player(2).counter_stance = true
	win(0)
	cast(0,"圣剑锻造",1)
	var skill := gm._get_skill_by_name(gm.get_player(1),"螺旋丸")
	var index: int = gm._sword_forge_pending.target_skills.find(skill)
	gm.submit_sword_forge(0,index,2)
	trace("forge")
	var book := gm._match_record.player_stats
	check(book[0].skill_use_count == 1 and book[1].skill_use_count == 1 and gm._match_record.skill_use_logs.size()==2,"锻造、免费施法各记一次")
	check(book[0].total_damage_dealt == 0 and book[1].total_damage_dealt == 2 and gm.get_player(1).energy == 0,"免费施法者实际造成伤害，无支付")
	check(book[1].total_damage_taken == 1 and book[2].total_damage_dealt == 1 and book[2].total_damage_blocked == 1,"锻造反击归属实际施法者")

func _ready() -> void:
	add_child(gm)
	gm.skill_applied.connect(func(_logs): observe("skill"))
	gm.hp_payment_made.connect(func(_pid,_cost): observe("pay"))
	gm.counter_stance_triggered.connect(func(_defender,_attacker): observe("counter"))
	gm.delayed_damage_triggered.connect(func(_target,_dmg,_hp): observe("delay"))
	gm.nine_tails_attack.connect(func(_pid,_stage,_dmg,_targets): observe("tails"))
	gm.glory_takeover.connect(func(_pid,_target,_dmg,_absorb,_clone): observe("glory"))
	gm.burn_damage_triggered.connect(func(_pid,_dmg,_hp,cause): observe(cause))
	gm.player_eliminated.connect(func(_pid): observe("out"))
	await test_hit()
	await test_special()
	await test_reactions()
	await test_slash()
	await test_doubled_damage()
	await test_other_sources()
	await test_healing_and_judgement()
	await test_summon()
	await test_forge()
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
