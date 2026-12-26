## 用本地 Main 入口验证四人场。四席独立提交，只在测试中预置手势与血气。
extends Node

var passed := 0
var failed := 0
var screen := SubViewport.new()

func check(ok: bool, message: String) -> void:
	if ok:
		passed+=1
	else:
		failed+=1
		print("FAIL ",message)

func key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode=code
	for pressed in [true,false]:
		ev.pressed=pressed
		screen.push_input(ev,true)
	await get_tree().process_frame

func check_openings() -> void:
	var players := []
	for id in ["mightgai","emiya","big_herta","oberon","minato","shisui","caster","hashirama"]:
		players.append({"name":id,"character":CharacterRegistry.get_character(id),"is_human":true})
	for n in range(2,9):
		SceneManager.last_game_config={"players":players.slice(0,n)}
		var scene := preload("res://scenes/main.tscn").instantiate()
		screen.add_child(scene)
		await get_tree().process_frame
		await get_tree().process_frame
		var ui: GameUI = scene.get_node("GameUI")
		var board := ui.players_container
		check(board.court.texture.resource_path.ends_with("four/sun_court.png") and ui.hud.trim.court==board.court,
			"%d seats use the same stage and HUD" % n)
		check(board.lighting!=null and board.notice!=null and ui.btn_rock.printed and ui.btn_charge.court==board.court,
			"%d seats use lighting, notices and action cards" % n)
		check(ui._odd_even_panel.visible==(n>4) and ui.gesture_panel.visible==(n<=4),"%d opening prompt" % n)
		if n>4:
			check(ui._odd_even_panel.get_child(0).printed and ui._odd_even_panel.get_child(1).printed,"both hand cards %d" % n)
		if n==8:
			GameManager.get_player(0).energy=5
			await key(KEY_1)
			await key(KEY_2)
			check(not ui._odd_even_panel.visible and not ui.timer_label.visible and GameManager._odd_even_choices=={0:true},
				"only the first hand is submitted")
			for i in range(1,8): GameManager.submit_odd_even(i,i==7)
			GameManager._resolve_timer.stop()
			GameManager._on_resolve_timer_timeout()
			await get_tree().process_frame
			check(ui.gesture_panel.visible and not ui._odd_even_panel.visible and board.seats.size()==8,"eight seats survive the hand vote")
			await key(KEY_1)
			GameManager.submit_gesture(7,PlayerState.Gesture.SCISSORS)
			GameManager._resolve_timer.stop()
			GameManager._on_resolve_timer_timeout()
			await get_tree().process_frame
			check(ui.action_panel.visible and board.cards[7].slot_key==7,"seven target shortcuts after the hand vote")
			await key(KEY_2)
			await key(KEY_4)
			check(ui.target_panel.visible and ui._aim_id<0 and board.cards[4].out_of_range,"distant opponent cannot be targeted")
			await key(KEY_7)
			check(ui._aim_id==7 and ui._confirm.visible,"seventh shortcut points to adjacent opponent")
			await key(KEY_ESCAPE)
			await key(KEY_SPACE)
			check(ui._odd_even_panel.visible and not ui.action_panel.visible and not board.cards[0].focus,
				"next hand vote clears action highlight")
		GameManager.end_session()
		scene.queue_free()
		await get_tree().process_frame

func _ready() -> void:
	screen.size=Vector2i(960,540)
	add_child(screen)
	await check_openings()
	var team := []
	for id in ["mightgai","emiya","big_herta","oberon"]:
		team.append({"name":id,"character":CharacterRegistry.get_character(id),"is_human":true})
	SceneManager.last_game_config={"players":team,"allow_watch":true}
	var battle := preload("res://scenes/main.tscn").instantiate()
	screen.add_child(battle)
	await get_tree().process_frame
	await get_tree().process_frame
	var ui: GameUI = battle.get_node("GameUI")
	var board := ui.players_container
	check(board.seats==[0,1,2,3] and ui.gesture_panel.visible,"local four-seat start")
	check(board.court.texture.resource_path.ends_with("four/sun_court.png"),"sun court")
	for p in GameManager.get_alive_players():
		var actor: SkyActor = board.cards[p.player_id].actor
		check(actor.sheet!=null and actor.identity==CharacterRegistry.id_for(p.character),"own combat atlas")
	await key(KEY_1)
	await key(KEY_3)
	check(ui._pending_reveals.size()==1 and not ui.timer_label.visible,"one private choice, clock stopped")
	check(not ui._log_entries.any(func(row):return row.text.contains("出了")),"private until revealed")
	for i in [1,2,3]:
		GameManager.submit_gesture(i,PlayerState.Gesture.SCISSORS)
	GameManager._resolve_timer.stop()
	GameManager.get_player(0).energy=5
	GameManager.get_player(1).hp=4.
	GameManager._on_resolve_timer_timeout()
	await get_tree().process_frame
	check(ui.action_panel.visible and GameManager._sole_winner_id==0,"win and handoff")
	await key(KEY_2)
	check(ui.target_panel.visible and ui._aim_skill.rule_name()=="昼虎","visible action shortcut")
	var caster: SkyActor = board.cards[0].actor
	board._hover(1,true)
	check(caster.left,"preview the left opponent")
	board._hover(1,false)
	check(not caster.left,"leaving a preview restores idle facing")
	await key(KEY_2)
	check(ui._aim_id<0 and not ui._confirm.visible,"distance two refused")
	await key(KEY_3)
	check(ui._confirm.visible and ui._aim_id==3,"adjacent target")
	board._hover(1,true)
	check(caster.left,"preview can temporarily face away from the selected opponent")
	board._hover(1,false)
	check(not caster.left,"leaving a preview restores the confirmed direction")
	await key(KEY_ESCAPE)
	check(GameManager.get_player(0).energy==5 and ui.action_panel.visible,"cancel keeps energy")
	await key(KEY_2)
	await key(KEY_1)
	await key(KEY_ENTER)
	check(caster.left,"face the left victim during simultaneous regroup")
	caster._process(1.0)
	check(not caster.left,"return to the new idle direction only after recovery")
	check(board.seats==[0,2,3] and board.court.scene_id=="dusk_court","one loss triggers dusk")
	check(GameManager.get_player(0).energy==0 and GameManager.get_player(1).hp==0.,"actual cost and damage")
	check(ui._log_entries.filter(func(row):return row.text=="迈特凯 击杀 卫宫").size()==1,"attributed KO once")
	check(GameManager.get_distance(0,2)==1,"ring distance after regrouping")
	check(ui.gesture_panel.visible,"return input after regrouping "+ui.phase_label.text+" "+str(GameManager._current_phase))
	GameManager.end_session()
	battle.queue_free()
	await get_tree().process_frame
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
