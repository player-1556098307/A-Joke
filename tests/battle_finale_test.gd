## 实际扣费释放与终结反例。测试只截住场景跳转，不替换判胜。
extends Node

var passed:=0
var failed:=0
var scene:Node
var arena:SkyArena

func check(ok:bool,title:String) -> void:
	if ok:passed+=1
	else:
		failed+=1
		print("FAIL ",title)

func frames(n:int) -> void:
	for i in n:await get_tree().process_frame

func setup(ids:Array) -> void:
	GameManager.end_session()
	if scene:
		scene.queue_free()
		await frames(2)
	var players:=[]
	for id in ids:players.append({"character":CharacterRegistry.get_character(id),"name":id,"is_human":true})
	SceneManager.last_game_config={"players":players,"allow_watch":true}
	scene=load("res://scenes/main.tscn").instantiate()
	add_child(scene)
	var ui:GameUI=scene.get_node("GameUI")
	arena=ui.players_container
	GameManager.game_over.disconnect(ui._on_game_over)
	await frames(5)

func release(pid:int,target:int,key:String) -> void:
	var user:=GameManager.get_player(pid)
	for p in GameManager._players:
		GameManager.submit_gesture(p.player_id,1 if p==user else 2)
	GameManager._resolve_timer.stop()
	GameManager._on_resolve_timer_timeout()
	var ability:=GameManager._get_skill_by_name(user,key)
	check(ability!=null and GameManager.submit_action(pid,PlayerState.ActionType.USE_SKILL,
		user.get_all_skills().find(ability),target),"real action "+key)

func lethal(target:int,delay:=.38) -> void:
	arena.stage.aim_cast(0,target,"spark",Color.WHITE,delay,true,true,"千鸟",true)
	arena.stage.confirm_elimination(target)

func check_cycles() -> void:
	var baseline:=[]
	var prior:WeakRef
	for cycle in 6:
		await setup(["minato","naruto_fy","sasuke","mightgai"])
		if prior:check(not prior.get_ref(),"previous viewport freed")
		prior=weakref(arena.stage.viewport)
		var target:=GameManager.get_player(1)
		target.delayed_damages.assign([{"damage":2.,"trigger_in":1,"attacker_id":0},
			{"damage":1.,"trigger_in":2,"attacker_id":2},{"damage":.5,"trigger_in":2}])
		var card:ArenaUnit=arena.cards[1]
		card.refresh()
		var list:=VBoxContainer.new()
		ArenaUnit.Tags.show_details(list,card)
		var lines:=""
		for text in list.find_children("*","Label",true,false):lines+=text.text
		check("1 号 我" in lines and "3 号 sasuke" in lines and "来源未知" in lines,"independent delay origins")
		list.free()
		arena.play_skill([{"attacker_id":0,"target_id":1,"skill_name":"螺旋丸","result":{"damage_dealt":2.,"remaining_hp":6.}}])
		arena.show_signature(0,"漂泊九尾",1,Color.WHITE)
		arena.float_text(1,"−2",Color.WHITE,23,0,.38)
		arena.react(0,"blink","闪避",Color.GOLD)
		arena.cancel_actions()
		await frames(3)
		var fx:=arena.stage.fx
		check(not card.has_pending_hp() and arena._pending_hits.is_empty() and fx.shots.is_empty() and fx.pulses.is_empty() and fx.ghosts.is_empty(),"no stale visual state")
		var counts:=[arena.get_child_count(),arena.stage.viewport.get_child_count(),fx.get_child_count(),
			GameManager.skill_applied.get_connections().size(),GameManager.game_over.get_connections().size()]
		if cycle==0:baseline=counts
		print("CYCLE ",cycle+1," arena/viewport/effects/skill/end=",counts)
		check(baseline==counts,"constant node and listener counts")
	# 恢复连接时中止旧演出，普通带状态阶段帧不应误触清除。
	var client:=NetworkGameClient.new()
	var ui:GameUI=scene.get_node("GameUI")
	ui.bind_client(client)
	arena.stage.pulse(0,"blink",Color.GOLD)
	client.resume_started.emit()
	check(arena.stage.fx.pulses.is_empty() and arena.stage.fx.ghosts.is_empty(),"reconnect clears old stage")
	client.free()

func _ready() -> void:
	var reduced:=SettingsManager.reduced_fx
	SettingsManager.reduced_fx=false
	SettingsManager.sfx_enabled=false
	await setup(["minato","sasuke"])
	var user:=GameManager.get_player(0)
	user.energy=2
	var target:=GameManager.get_player(1)
	target.hp=2.
	arena.cards[1].refresh()
	release(0,1,"螺旋丸")
	var record:=GameManager._match_record
	check(record.winner_id==0 and not target.is_alive and target.hp==0. and user.energy==0,"single defeat with real cost")
	var shot:=arena.stage.finish(record.winner_id,record.winning_team_id)
	check(shot!=null and shot.cue.actor==0 and shot.cue.target==1,"confirmed lethal cast starts once")
	check(arena.stage.finish(0,0)==null,"duplicate terminal event ignored")
	if shot:
		var time_scale:=Engine.time_scale
		var before:=arena.stage.camera.transform
		shot.advance(.29)
		shot.place_camera(arena.stage.camera)
		check(arena.stage.camera.transform!=before and Engine.time_scale==time_scale,"camera only, no global time change")
		var button:=InputEventMouseButton.new()
		button.button_index=MOUSE_BUTTON_LEFT
		button.pressed=true
		shot._input(button)
		check(arena.stage.finale==null and user.energy==0 and record.winner_id==0,"skip restores presentation without a second action")

	for pair in [["edohashirama","明神门"],["mightgai","夜凯"]]:
		await setup([pair[0],"naruto_fy"])
		user=GameManager.get_player(0)
		if pair[0]=="mightgai":
			user.gate_count=7
			GameManager._process_gate_open(user)
			user.energy=5
		release(0,1,pair[1])
		check(pair[1] in user.limited_skills_used,"limited charge recorded "+pair[1])
		check(not user.get_all_skills().any(func(sk):return sk.skill_name==pair[1]),"limited skill removed from menu")
		check(is_instance_valid(arena._cutin) and arena._cutin.art!=null and arena._cutin.caption==SkillArt.LABELS.get(pair[1],pair[1]),"portrait after debit "+pair[1])
		check(arena.stage.finish(-1,0)==null,"nonlethal cannot finish")
		arena.rewind()
		await frames(2)
		check(not is_instance_valid(arena._cutin) and arena.stage.fx.shots.is_empty() and not arena.cards[1].has_pending_hp(),"rewind clears visual and HP queues")

	await setup(["minato","sasuke","sakura"])
	GameManager.get_player(0).energy=2
	GameManager.get_player(1).hp=1.
	var last:=GameManager.get_player(2)
	last.hp=1.
	last.delayed_damages.append({"damage":2.,"trigger_in":1,"attacker_id":0})
	scene.get_node("GameUI")._refresh_all_cards()
	release(0,1,"螺旋丸")
	check(GameManager._match_record.winner_id==0 and not last.is_alive,"delayed hit decides a three-person game")
	check(arena.stage.finish(0,0)==null,"no execution of the first target after the second dies to a delayed hit")

	await setup(["minato","sasuke","naruto_fy","mightgai"])
	var stage:=arena.stage
	for p in GameManager._players:p.team_id=1 if p.player_id<2 else 2
	var victim:=GameManager.get_player(2)
	lethal(2)
	check(stage.finish(0,1)==null,"survival or revival cannot finish")
	victim.is_alive=false
	lethal(2)
	check(stage.finish(-1,0)==null,"draw cannot finish")
	lethal(2)
	GameManager.get_player(3).is_alive=false
	check(stage.finish(0,1)==null,"later damage cannot use a previous elimination")
	lethal(2)
	stage.survived(2)
	check(stage.finish(0,1)==null,"revive invalidates the first attack")
	lethal(2)
	GameManager._current_round_number+=1
	check(stage.finish(0,1)==null,"no previous-round cinematic")
	arena.cancel_actions()
	lethal(2)
	stage.fx.reset()
	check(stage.finish(0,1)==null,"expired effect cannot finish")
	lethal(2)
	arena.rewind()
	check(stage.finish(0,1)==null,"cancelled strike cannot finish")
	lethal(2)
	SettingsManager.reduced_fx=true
	check(stage.finish(0,1)==null,"reduced effects bypass finale")
	SettingsManager.reduced_fx=false
	arena.cancel_actions()
	GameManager.get_player(1).is_alive=false
	lethal(1,.55)
	lethal(2)
	shot=stage.finish(0,1)
	check(shot!=null and shot.cue.target==2,"simultaneous ally defeat never steals the camera")
	if shot:shot.close()
	arena.cancel_actions()
	lethal(2)
	GameManager.get_player(0).is_alive=false
	check(stage.finish(0,1)==null,"counter double KO")
	await check_cycles()
	SettingsManager.reduced_fx=reduced
	GameManager.end_session()
	scene.queue_free()
	Soundscape.stop_audio()
	SFXManager.stop_audio()
	await frames(5)
	print("PASS=%d FAIL=%d"%[passed,failed])
	get_tree().quit(1 if failed else 0)
