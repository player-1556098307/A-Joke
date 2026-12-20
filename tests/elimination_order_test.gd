extends "res://tests/round_boundaries_test.gd"

var exits := []
var events := []
var endings := []

func reset_trace() -> void:
	exits.clear()
	events.clear()
	endings.clear()

func on_exit(id: int) -> void:
	var stats: PlayerMatchStats = gm._match_record.player_stats.get(id)
	events.append("exit%d" % id)
	exits.append([id,gm._current_phase,stats.elimination_round if stats else null,stats.elimination_reason if stats else null])
	check(not gm.get_player(id).is_alive and id not in gm._distance_system._seat_order,"离场回调已移除座位 %d" % id)

func on_end(winner: int, record: MatchRecord) -> void:
	events.append("end")
	endings.append([winner,record.winning_team_id,record.total_rounds])
	check(record.winner_id == winner and gm._current_phase == Phase.GAME_OVER,"终局记录已生成")

func trace(label: String) -> void:
	print("EXIT_ORDER ",label," events=",events," exits=",exits," endings=",endings," seats=",gm._distance_system._seat_order)

func test_double_death(phase: int) -> void:
	await start(["naruto","sasuke"])
	reset_trace()
	var action := phase == Phase.ELIMINATION
	gm.get_player(0).current_gesture = Gesture.ROCK
	for p in gm._players:
		p.hp = 0
		p.fatal_damage_source = "灼烧" if p.player_id == 0 else "九尾"
	gm._enter_phase(phase)
	trace("双亡")
	check(events == ["exit0","exit1","end"] and endings == [[-1,0,1]],"同轮双亡只产生一次无赢家结算")
	for id in 2:
		var reason := "灼烧" if id == 0 else "九尾"
		check(exits[id] == [id,phase,-1 if action else 1,"" if action else reason],"保留回调读到的不同统计时点")
		var stats: PlayerMatchStats = gm._match_record.player_stats[id]
		check(stats.elimination_round == 1 and stats.elimination_reason == reason and stats.final_hp == 0,"双亡最终记录")
	check(gm.get_player(0).current_gesture == (Gesture.ROCK if action else Gesture.NONE),"回合末终局先清行动数据，行动后终局保留")

func test_protection(phase: int) -> void:
	await start(["naruto","sasuke","zeus"])
	reset_trace()
	var last := gm.get_player(1)
	gm.get_player(0).team_id = 1
	last.team_id = 1
	gm.get_player(2).team_id = 2
	last.immortal_medal = true
	last.niepan_active = true
	gm.get_player(0).hp = 0
	last.hp = 0
	gm._enter_phase(phase)
	check(events == ["exit0","免死金牌"] and last.hp == 1 and last.niepan_active,"先消耗金牌，保留队伍最后一人")
	last.hp = 0
	gm._enter_phase(phase)
	check(events == ["exit0","免死金牌","涅槃"] and last.hp == last.get_max_hp()*.5,"下次致死才涅槃")
	check(gm._distance_system._seat_order == [1,2] and gm._match_record.player_stats[1].elimination_round == -1,"保护不移除座位或登记离场")
	last.hp = 0
	gm._enter_phase(phase)
	trace("最后一人")
	check(events == ["exit0","免死金牌","涅槃","exit1","end"] and endings == [[2,2,3]],"保护耗尽后判敌队胜一次")
	check(gm._distance_system._seat_order == [2] and gm._match_record.player_stats[1].elimination_round == 3,"幸存者座次与最终轮次")

func test_choice(accept: bool) -> void:
	await start(["shisui","naruto"])
	reset_trace()
	var owner := gm.get_player(0)
	owner.has_kotoamatsukami_skill = true
	owner.energy = 1
	gm.get_player(1).hp = 1
	win(0)
	cast(0,"普攻",1)
	check(events == ["ask"] and gm._current_phase == Phase.ELIMINATION and owner.koto_awaiting_confirm,"夺舍确认挂起期间不判胜")
	check(gm.get_player(1).is_alive and gm._distance_system._seat_order == [0,1],"未确认先保留目标与座位")
	gm.kotoamatsukami_made.emit(0,accept)
	gm.kotoamatsukami_made.emit(0,not accept)
	trace("夺舍确认")
	var expected := ["ask","takeover","exit1","end"] if accept else ["ask","exit1","end"]
	check(events == expected and endings == [[0,0,1]],"仅首个响应生效，重复回包不再结算")
	check(exits == [[1,Phase.ELIMINATION,-1,""]] and gm._match_record.player_stats[1].elimination_reason == "HP归零","夺舍回调后记录离场原因")
	check(owner.takeover_active == accept and not owner.koto_awaiting_confirm and owner.hp == (3 if accept else 6),"夺舍后身份、生命和确认状态一致")

func test_explosion(phase: int, second: bool) -> void:
	await start(["naruto","zeus"])
	var boss := gm.get_player(1)
	boss.team_id = 2
	gm.get_player(0).team_id = 1
	if second: gm._zeus_start_phase_transition(boss)
	win(1)
	cast(1,"变异军团",1)
	cast(1,"神盾",1)
	if second: cast(1,"神盾",1)
	reset_trace()
	var summon: PlayerState = gm._players.back()
	check(summon != boss and summon.player_id > 1,"真实召唤物排在宙斯后面")
	boss.hp = 3 if second else 1
	summon.hp = 0
	gm._enter_phase(phase)
	trace("爆炸")
	var gone := "exit%d" % summon.player_id
	check(exits[0][0]==summon.player_id and exits[0][1]==phase,"先处理召唤物离场")
	if second:
		check(events == ["explode",gone,"exit1","end"] and endings == [[0,1,2]],"爆炸补查消灭二阶段，玩家队胜一次")
		check(exits[1] == [1,Phase.ROUND_END,2,"召唤物爆炸"] and gm._distance_system._seat_order == [0],"回合末爆炸归因与离场顺序")
	else:
		check(events == ["explode",gone,"transform"] and boss.is_alive and boss.is_zeus_phase2 and boss.hp == boss.get_max_hp(),"一阶段爆炸转形态，不淘汰")
		check(gm._distance_system._seat_order == [0,1] and gm._match_record.player_stats[1].elimination_round == -1,"转阶段保留座位与统计")

func test_immediate_choice(accept: bool) -> void:
	await start(["shisui","naruto"])
	reset_trace()
	gm.get_player(0).has_kotoamatsukami_skill = true
	gm.get_player(0).energy = 1
	gm.get_player(1).hp = 1
	gm.kotoamatsukami_required.connect(func(pid,_victim):
		gm.kotoamatsukami_made.emit(pid,accept)
		gm.kotoamatsukami_made.emit(pid,not accept),CONNECT_ONE_SHOT)
	win(0)
	cast(0,"普攻",1)
	check(gm.get_alive_players().size() == 1 and not gm.get_player(1).is_alive,"立即应答后不能复活零血目标")
	check(endings.size() == 1 and exits.size() == 1 and gm.get_player(0).takeover_active == accept,"同步应答只结算一次")

func test_auto_then_manual() -> void:
	await start(["shisui","naruto","shisui","naruto_fy"])
	reset_trace()
	for pid in [0,2]:
		gm.get_player(pid).has_kotoamatsukami_skill = true
		gm.get_player(pid).energy = 1
		gm.get_player(pid+1).hp = 1
	win(0)
	gm.get_player(0).is_ai_controlled = true
	cast(0,"普攻",1)
	gm.get_player(0).is_ai_controlled = false
	check(gm._koto_pending.is_empty() and events == ["takeover","exit1"],"托管直接结算不占用待确认窗口")
	win(2)
	cast(2,"普攻",3)
	check(gm._koto_pending.get("player_id") == 2 and gm.get_player(3).is_alive,"另一名止水仍能选择")
	gm.kotoamatsukami_made.emit(0,true)
	gm.kotoamatsukami_made.emit(2,false)
	check(events == ["takeover","exit1","ask","exit3"] and gm._koto_pending.is_empty(),"旧确认不重复夺舍或离场")

func _ready() -> void:
	add_child(gm)
	gm.player_eliminated.connect(on_exit)
	gm.game_over.connect(on_end)
	gm.tower_blessing_triggered.connect(func(_pid,buff): events.append(buff))
	gm.kotoamatsukami_required.connect(func(_pid,_target): events.append("ask"))
	gm.kotoamatsukami_takeover.connect(func(_pid,_target): events.append("takeover"))
	gm.zeus_summon_destroyed.connect(func(_pid,_damage,_boss): events.append("explode"))
	gm.zeus_phase_transition_required.connect(func(_id): events.append("transform"))
	for phase in [Phase.ELIMINATION,Phase.ROUND_END]:
		await test_double_death(phase)
		await test_protection(phase)
		await test_explosion(phase,false)
		await test_explosion(phase,true)
	await test_choice(false)
	await test_choice(true)
	await test_immediate_choice(false)
	await test_immediate_choice(true)
	await test_auto_then_manual()
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
