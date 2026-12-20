extends Node

var failed := 0
var passed := 0
const Phase = BattleSession.GamePhase
const Gesture = PlayerState.Gesture
const Action = PlayerState.ActionType

func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL: ", what)

func _ready() -> void:
	await get_tree().process_frame
	var gm := BattleSession.new()
	add_child(gm)
	gm._is_network_game = true
	var clock := RoomTurns.new()
	add_child(clock)
	clock.bind_session(gm)
	check(clock.limits.values() == [10,6,20,5,12,25], "default time windows")
	clock.limits = RoomTurns.normalize({"action":32, "gesture":-1, "reaction":4, "unused":23})
	check(clock.limits.action == 32 and clock.limits.gesture == 3 and not clock.limits.has("unused"), "host settings validated")
	var party := [
		{"name":"A", "is_human":true, "character":CharacterRegistry.get_character("caster")},
		{"name":"B", "is_human":true, "character":CharacterRegistry.get_character("naruto")}
	]
	gm.setup_game({"players":party})
	await get_tree().process_frame
	var buffs := preload("res://scenes/tower/tower_buffs.gd")
	buffs.apply_buff(gm.get_player(0), {"id":"spring"})
	var skills: Array = NetworkProtocol.serialize_player_state(gm.get_player(0)).unlocked_skills
	check(skills.size() == 1 and ResourceLoader.exists(skills[0]), "tower reward survives serialized snapshot")
	var first := clock.ticket
	check(clock.kind == "gesture" and clock._timer.wait_time == 3 and clock.remaining() > 0.0, "gesture clock starts")
	clock._on_timer_timeout()
	check(clock.ticket == first and clock.waiting_for(0),"stale timeout cannot skip fresh prompt")
	check(clock.submit(0,first,"gesture",[Gesture.ROCK]), "first gesture")
	check(not clock.submit(0,first,"gesture",[Gesture.PAPER]), "no changing a submitted hand")
	check(clock.submit(1,first,"gesture",[Gesture.SCISSORS]), "second gesture")
	gm._resolve_timer.stop()
	gm._on_resolve_timer_timeout()
	check(clock.kind == "action" and clock.owner_id == 0 and clock.remaining() > 31.0, "action clock")
	check(not clock.submit(0,first,"action",[Action.CHARGE,-1,-1,0]), "old ticket refused")
	check(not clock.submit(1,clock.ticket,"action",[Action.CHARGE,-1,-1,0]), "winner only")
	check(clock.submit(0,clock.ticket,"action",[Action.USE_SKILL,1,0,0]), "cast accepted")
	check(clock.kind == "lake" and clock.remaining() > 3.0, "follow-up reaction")
	var late := clock.ticket
	check(not clock.submit(1,late,"lake",[1]), "cannot submit another player's response")
	clock._expired()
	check(gm.get_player(0).energy == 3 and gm._current_phase == Phase.GESTURE_INPUT, "reaction timeout resolves once")
	check(not clock.submit(0,late,"lake",[1]), "late answer refused")
	check(clock.submit(1,clock.ticket,"gesture",[Gesture.ROCK]), "other user still present")
	clock._expired()
	check(gm.get_player(0).is_ai_controlled and not gm.get_player(1).is_ai_controlled, "two consecutive misses only hand off AFK player")
	clock.reclaim(0)
	check(not gm.get_player(0).is_ai_controlled, "manual reclaim")
	gm.setup_game({"players":party})
	await get_tree().process_frame
	var stamp := clock.ticket
	clock.hand_off(1)
	check(not clock.waiting_for(1), "disconnect submits fallback for pending gesture")
	clock.reclaim(1)
	check(clock.submit(0,stamp,"gesture",[Gesture.PAPER]), "remaining human can play")
	for i in 3:
		party.append({"name":"peer"+str(i),"is_human":true,"character":CharacterRegistry.get_character("naruto")})
	gm.setup_game({"players":party})
	await get_tree().process_frame
	stamp = clock.ticket
	check(clock.kind=="palm" and clock._timer.wait_time==3,"opening hand shares gesture deadline")
	check(not clock.submit(0,stamp,"palm",[1]),"palm requires a boolean")
	check(clock.submit(0,stamp,"palm",[false]),"submit back")
	check(not clock.submit(0,stamp,"palm",[true]),"cannot change side mid-vote")
	check(not clock.submit(1,first,"palm",[true]),"no replay of previous ticket")
	clock.hand_off(1)
	check(not clock.waiting_for(1),"absent player automatically chooses side")
	clock._expired()
	check(gm._current_phase==Phase.ODD_EVEN_RESOLVING,"expired choices resolve once")
	clock.reclaim(1)
	gm.setup_game({"players":party})
	await get_tree().process_frame
	var tied: Array[int]=[]
	gm.odd_even_resolved.connect(func(_votes: Dictionary, ids: Array[int], tie: bool):
		if tie: tied.append(ids.size()))
	stamp=clock.ticket
	for i in 5:
		check(clock.submit(i,stamp,"palm",[true]),"all five manual votes accepted")
	gm._resolve_timer.stop()
	gm._on_resolve_timer_timeout()
	check(tied==[0] and clock.ticket!=stamp and clock.kind=="palm","typed empty winners reach clients after tie")
	check(clock.waiting_for(0) and gm._current_round_number==1,"tie renews all inputs in same round")
	stamp=clock.ticket
	for i in 5:
		check(clock.submit(i,stamp,"palm",[i!=4]),"palm retry accepted")
	gm._resolve_timer.stop()
	gm._on_resolve_timer_timeout()
	check(clock.kind=="action" and clock.owner_id==4 and clock.waiting_for(4),"sole survivor gets action without a gesture")
	check(clock.submit(4,clock.ticket,"action",[Action.CHARGE,-1,-1,0]),"sole survivor can act")
	check(gm._current_round_number==2 and clock.kind=="palm","next palm window starts after action")

	gm.setup_game({"players":[party[1],party[0]]})
	await get_tree().process_frame
	var caster := gm.get_player(1)
	caster.sword_forge_unlocked = true
	clock.submit(0,clock.ticket,"gesture",[Gesture.SCISSORS])
	clock.submit(1,clock.ticket,"gesture",[Gesture.ROCK])
	gm._resolve_timer.stop()
	gm._on_resolve_timer_timeout()
	var forge := caster.get_all_skills().find(gm._get_skill_by_name(caster,"圣剑锻造"))
	check(clock.submit(1,clock.ticket,"action",[Action.USE_SKILL,forge,0,0]),"forge begins on another human")
	check(clock.kind=="forge" and clock.owner_id==1 and clock.args[2]==0,"caster receives the other player's skill list")
	var clone: int = clock.args[0].find("影分身")
	stamp = clock.ticket
	check(not clock.submit(0,stamp,"forge",[clone,-1]),"the selected player cannot choose")
	check(clock.submit(1,stamp,"forge",[clone,-1]),"caster chooses a free skill")
	check(gm.get_player(0).clone_count==1 and gm.get_player(0).energy==0 and clock.kind=="lake","selected player casts before lake blessing")
	check(not clock.submit(1,stamp,"forge",[clone,-1]),"cannot replay the free cast")
	await test_reclaim(gm,clock)
	await test_reactions(gm,clock)
	await test_counter_chain(gm,clock)
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)

func test_reclaim(gm: BattleSession, clock: RoomTurns) -> void:
	for kind in ["gesture","palm","tiebreak"]:
		var players := []
		for i in (5 if kind == "palm" else 3):
			players.append({"name":str(i),"character":CharacterRegistry.get_character("naruto"),"is_human":true})
		gm.setup_game({"players":players})
		await get_tree().process_frame
		for i in players.size():
			if kind == "palm":
				clock.submit(i,clock.ticket,"palm",[true])
			else:
				clock.submit(i,clock.ticket,"gesture",[Gesture.SCISSORS if kind == "tiebreak" and i == 2 else Gesture.ROCK])
		clock.hand_off(0)
		gm._resolve_timer.stop()
		gm._on_resolve_timer_timeout()
		clock.reclaim(0)
		var ticket := clock.ticket
		check(clock.kind == kind and clock.waiting_for(0), "09 reclaimed " + kind)
		await get_tree().create_timer(SettingsManager.get_ai_delay()+0.1).timeout
		check(clock.waiting_for(0) and clock.submit(0,ticket,kind,[true] if kind == "palm" else [Gesture.PAPER]),
			"09 old AI cannot submit after reclaim " + kind)

func test_reactions(gm: BattleSession, clock: RoomTurns) -> void:
	for id in ["shisui_new","hashirama","caster"]:
		var players := []
		for hero in [id,"minato","shisui_new"]:
			players.append({"name":hero,"character":CharacterRegistry.get_character(hero),"is_human":true})
		gm.setup_game({"players":players})
		await get_tree().process_frame
		var actor := gm.get_player(0)
		actor.energy = 4
		actor.ftg_marked_by.append(1)
		var defender := gm.get_player(2)
		defender.energy = 1
		defender.phantom_count = 1
		for i in 3:
			clock.submit(i,clock.ticket,"gesture",[Gesture.ROCK if i == 0 else Gesture.SCISSORS])
		gm._resolve_timer.stop()
		gm._on_resolve_timer_timeout()
		var skill := "仙法·木龙覆花海" if id == "hashirama" else "普攻"
		var idx := actor.get_all_skills().find(gm._get_skill_by_name(actor,skill))
		check(clock.submit(0,clock.ticket,"action",[Action.USE_SKILL,idx,1,0]), "05 attack accepted " + id)
		var ticket := clock.ticket
		check(clock.submit(1,ticket,"ftg",[BattleSession.FTGChoice.SKIP,-1]), "05 skip teleport " + id)
		check(not clock.submit(1,ticket,"ftg",[BattleSession.FTGChoice.SKIP,-1]), "05 cannot replay teleport")
		match id:
			"shisui_new":
				check(actor.phantom_count == 1 and actor.energy == 3 and gm.get_player(1).hp == 7,
					"05 hit after skip grants exactly one phantom")
			"hashirama":
				check(clock.submit(2,clock.ticket,"dodge",[true]), "05 other defender can still dodge")
				check(defender.hp == 6 and defender.energy == 0 and defender.phantom_count == 0 and
					gm.get_player(1).hp == 6 and actor.energy == 0, "05 one payment and one hit")
			"caster":
				check(actor.pilgrimage_count == 1 and actor.shield == -1 and actor.energy == 3,
					"05 skipped teleport still triggers pilgrimage")

func test_counter_chain(gm: BattleSession, clock: RoomTurns) -> void:
	var players := []
	for id in ["hashirama","minato","shisui_new","shisui_new"]:
		players.append({"name":id,"character":CharacterRegistry.get_character(id),"is_human":true})
	gm.setup_game({"players":players})
	await get_tree().process_frame
	var actor := gm.get_player(0)
	actor.energy = 4
	actor.ftg_marked_by.append(1)
	gm.get_player(1).energy = 2
	for i in [2,3]:
		gm.get_player(i).energy = 1
		gm.get_player(i).phantom_count = 1
	for i in 4:
		clock.submit(i,clock.ticket,"gesture",[Gesture.ROCK if i == 0 else Gesture.SCISSORS])
	gm._resolve_timer.stop()
	gm._on_resolve_timer_timeout()
	var idx := actor.get_all_skills().find(gm._get_skill_by_name(actor,"仙法·木龙覆花海"))
	check(clock.submit(0,clock.ticket,"action",[Action.USE_SKILL,idx,1,0]), "05 multi-defender attack")
	check(clock.submit(1,clock.ticket,"ftg",[BattleSession.FTGChoice.DODGE,-1]), "05 teleport dodge")
	check(clock.submit(1,clock.ticket,"counter",[true]), "05 counter before phantom decisions")
	check(clock.submit(2,clock.ticket,"dodge",[false]), "05 first defender declines")
	check(clock.submit(3,clock.ticket,"dodge",[true]), "05 second defender dodges")
	check(actor.hp == 7 and actor.energy == 0 and gm.get_player(1).hp == 8 and
		gm.get_player(2).hp == 4 and gm.get_player(3).hp == 6 and
		gm._match_record.player_stats[0].skill_use_count == 1, "05 resolve counter and original skill once each")
