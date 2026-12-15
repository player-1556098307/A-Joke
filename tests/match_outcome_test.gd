extends Node

var wins := 0
var fails := 0
var results: Array[MatchRecord] = []
var gm: BattleSession

func check(ok: bool, message: String) -> void:
	if ok:
		wins += 1
	else:
		fails += 1
		print("FAIL: ",message)

func start(teams: bool, solo := false) -> void:
	var players := []
	for id in ["naruto","sasuke","sakura","naruto_fy"]:
		players.append({"character":CharacterRegistry.get_character(id),"name":id,"is_human":not solo or players.is_empty(),
			"team_id":(1 if players.size()<2 else 2) if teams else 0})
	gm._is_network_game = teams
	gm.setup_game({"players":players,"allow_watch":solo})
	await get_tree().process_frame

func _ready() -> void:
	gm = BattleSession.new()
	add_child(gm)
	gm.game_over.connect(func(_winner,record): results.append(record))
	await start(true)
	gm.get_player(2).hp=0
	gm.get_player(3).hp=0
	gm._check_elimination()
	check(results.size()==1 and results[0].winner_id in [0,1],"two survivors on one team win together")
	if not results.is_empty():
		var restored := MatchRecord.from_dict(results[0].to_dict())
		check(restored.winning_team_id==1 and restored.has_won(0) and restored.has_won(1) and not restored.has_won(3),"team result survives network")
	await start(true)
	gm.get_player(0).hp=0
	gm.get_player(2).hp=0
	gm.get_player(3).hp=0
	gm._check_elimination()
	check(results[-1].has_won(0) and results[-1].winner_id==1,"eliminated teammate shares victory")
	await start(false,true)
	var count := results.size()
	gm.get_player(0).hp=0
	gm._check_elimination()
	check(results.size()==count and gm.get_alive_players().size()==3,"losing player may watch remaining bots")
	gm.finish_watching(2)
	check(results.size()==count,"active NPC cannot force settlement")
	gm.finish_watching(0)
	check(results.size()==count+1 and results[-1].stopped_early and results[-1].winner_id==-1,"early settlement does not invent winner")
	gm.finish_watching(0)
	check(results.size()==count+1,"early settlement only once")
	await start(true)
	for id in 4:
		gm.submit_gesture(id,1 if id<2 else 2)
	gm._resolve_timer.stop()
	gm._on_resolve_timer_timeout()
	gm.submit_tiebreak_gesture(0,1)
	gm.submit_tiebreak_gesture(1,2)
	if gm._current_phase==gm.GamePhase.TIEBREAK_RESOLVING:
		gm._resolve_timer.stop()
		gm._on_resolve_timer_timeout()
	gm.get_player(0).energy=3
	var hp := gm.get_player(3).hp
	check(gm.submit_action(0,PlayerState.ActionType.USE_SKILL,0,3),"winner can use basic after tiebreak")
	var rec := MatchRecord.from_dict(gm._match_record.to_dict())
	var last: RoundSnapshot = rec.round_snapshots[-1]
	check(rec.round_snapshots.size()==2 and last.is_tiebreak and last.tiebreak_candidates.size()==2,"tiebreak snapshot identifies seats")
	check(last.actions.size()==1 and rec.round_snapshots[0].actions.is_empty(),"action recorded in deciding round")
	check(last.player_states_after[3].hp==hp-1,"snapshot captures actual end of action")
	check(rec.skill_use_logs.size()==1 and rec.skill_use_logs[0].art_owner=="naruto","original art owner recorded")
	SceneManager.pending_game_result={"match_record":rec,"local_id":0}
	var result = preload("res://scenes/game_over.tscn").instantiate()
	add_child(result)
	await get_tree().process_frame
	if result.has_method("_select_tab"):
		result._select_tab(2)
		var entries: Array = result._list.find_children("*","Control",true,false)
		check(entries.any(func(c): return c is SkillArt.Illustration and c.texture is AtlasTexture and c.texture.atlas != null),"skill log shows actual atlas art")
		result._select_tab(1)
		result._timeline=false
		result._select_tab(1)
		result._step(1)
		check(result._cursor==1 and result._position_label.text=="2 / 2","replay advances to tiebreak")
		result._auto_play()
		result._select_tab(0)
		check(result._clock.is_stopped(),"switching tab stops replay")
	else:
		check(false,"result scene loaded")
	result.queue_free()
	print("PASS=%d FAIL=%d" % [wins,fails])
	get_tree().quit(1 if fails else 0)
