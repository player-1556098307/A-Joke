## 直接触发实际退场、换位、复活以及回溯，检查场景过渡与输入状态。
extends Node
var failed := 0
var passed := 0
var view := SubViewport.new()
var ui: GameUI
var presses: Array[int] = []

func check(ok: bool, msg: String) -> void:
	if ok: passed+=1
	else:
		failed+=1
		print("FAIL: ",msg)

func settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

func click(p: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position=p
	view.push_input(move,true)
	for on in [true,false]:
		var ev := InputEventMouseButton.new()
		ev.button_index=MOUSE_BUTTON_LEFT
		ev.position=p
		ev.button_mask=MOUSE_BUTTON_MASK_LEFT if on else 0
		ev.pressed=on
		view.push_input(ev,true)

func _ready() -> void:
	view.size=Vector2i(960,540)
	add_child(view)
	var gm:=GameManager
	var players: Array = []
	for id in ["caster","naruto","shisui_new","emiya"]:
		players.append({"character":CharacterRegistry.get_character(id),"name":id,"is_human":true})
	gm.setup_game({"players":players,"allow_watch":true})
	ui=preload("res://scenes/game_ui.tscn").instantiate()
	view.add_child(ui)
	ui.setup_players(gm._players)
	var field: SkyArena = ui.players_container
	field.selected.disconnect(ui._seat_tapped)
	field.selected.connect(func(id): presses.append(id))
	await settle()
	var home: ArenaUnit = field.cards[0]
	var side: ArenaUnit = field.cards[1]
	var spot := side.position+Vector2(side.size.x*.5,side.size.y-3)
	check(field.court.scene_id=="sun_court","opening field is the sunlit courtyard")
	click(spot+Vector2(side.size.x*.51,0))
	click(spot+Vector2(0,8))
	check(presses==[1,1],"the whole silhouette including shoes is tappable")
	field.selected.connect(ui._seat_tapped)
	gm._capture_round_pre_snapshot()
	gm._capture_round_pre_snapshot()
	gm.get_player(0).hp=0
	gm._check_elimination()
	var old := side.position
	check(field.seats==[1,2,3] and field.court.scene_id=="dusk_court","one loss brings on sunset")
	check(home.mouse_filter==Control.MOUSE_FILTER_IGNORE,"no lingering hit target")
	await get_tree().create_timer(.38).timeout
	check(field.travel>0 and field.travel<1 and not side.position.is_equal_approx(old),"sunset transition follows movement")
	await get_tree().create_timer(.68).timeout
	check(not home.visible and field.court._next==null,"the fallen fighter leaves no hidden hitbox")
	check(ui.is_spectating and is_instance_valid(ui._watch_panel),"spectator panel is open")
	gm._apply_backtrack(gm.get_player(2))
	await settle()
	check(not ui.is_spectating and not ui._has_modal(),"resurrection releases local spectator overlay")
	check(ui._elimination_log.is_empty(),"revoked elimination omitted")
	check(field.court.scene_id=="sun_court","time reversal restores the sunlight")
	check(home.visible and home.mouse_filter!=Control.MOUSE_FILTER_IGNORE and field.seats==[0,1,2,3],"revive and reinsert seat")
	ui._on_phase_changed(gm.GamePhase.GESTURE_INPUT)
	check(ui.gesture_panel.visible,"revived player can throw")
	gm._distance_system.swap_seats(1,2)
	ui._on_ftg_swap_triggered(1,2,1)
	check(field.seats==[0,2,1,3],"teleport swaps physical stations")
	field.play_skill([{"attacker_id":0,"target_id":2,"skill_name":"普攻","effect_type":SkillEffect.EffectType.DAMAGE}])
	check(home.actor.left,"aim at the replacement's new seat while the teleport is in flight")
	view.size=Vector2i(1200,540)
	await settle()
	check(field.travel==1 and field.court._next==null,"resize settles all motion")
	check(home.actor.left,"layout changes cannot turn an active attack around")
	home.actor._process(1.0)
	check(not home.actor.left,"recover to the current idle facing")
	field.play_skill([{"attacker_id":0,"target_id":0,"skill_name":"治疗","effect_type":SkillEffect.EffectType.SHIELD},
		{"attacker_id":0,"target_id":2,"skill_name":"治疗","effect_type":SkillEffect.EffectType.HEAL}])
	check(home.actor.left,"a self effect before a heal does not mask the ally")
	home.actor._process(1.0)
	field.play_skill([{"attacker_id":0,"target_id":0,"skill_name":"治疗","effect_type":SkillEffect.EffectType.HEAL}])
	check(not home.actor.left,"a self cast does not reuse the previous target")
	var summon:=PlayerState.new(103,"召唤",load("res://resources/characters/tower/异种.tres"),false)
	gm._players.append(summon)
	gm._distance_system._seat_order.insert(2,103)
	ui._refresh_all_cards()
	check(field.seats==[0,2,103,1,3] and field.cards.has(103),"summon builds its own station in seat order")
	var reduced := SettingsManager.reduced_fx
	SettingsManager.reduced_fx=true
	gm.get_player(1).is_alive=false
	gm.get_player(3).is_alive=false
	ui._refresh_all_cards()
	check(field.seats==[0,2,103] and field.travel==1 and not side.visible,"reduced effects settle concurrent losses")
	SettingsManager.reduced_fx=reduced
	view.size=Vector2i(960,540)
	await settle()
	SettingsManager.reduced_fx=false
	for id in [1,3]: gm.get_player(id).is_alive=true
	ui._refresh_all_cards()
	field._shift(1.0)
	gm.get_player(1).is_alive=false
	ui._refresh_all_cards()
	gm.get_player(2).is_alive=false
	ui._refresh_all_cards()
	gm.get_player(3).is_alive=false
	ui._refresh_all_cards()
	check(field.court.scene_id=="stellar_court" and field.court.texture.resource_path.ends_with("sun_court.png"),"simultaneous losses do not flash intermediate scene")
	field._shift(.5)
	check(field.court.material!=null and field.court._next!=null,"sweep active midway")
	field._shift(1.0)
	check(field.court._next==null and field.court.material.get_shader_parameter("progress")==0.0 and field.court.texture.resource_path.ends_with("four/stellar_court.png"),"sweep ends on one night field with lighting")
	gm._prev_round_pre_snapshot = gm._last_round_pre_snapshot
	gm._apply_backtrack(gm.get_player(0))
	check(not field.cards.has(103) and field.seats == [0,1,2,3],"rewind removes a newly summoned station")
	# 覆盖大坐标下的火花和命中特效末帧，渲染器报错由回归脚本检查。
	for family in ["strike","ember"]:
		var target := Vector2(800,400) if family=="strike" else Vector2(3530,1700)
		var fx := ArenaFX.new(Vector2(40,40),target,Color.WHITE,family,0.03)
		view.add_child(fx)
		fx.set_process(false)
		var frames: Array[float] = []
		fx.draw.connect(func(): frames.append(fx.elapsed))
		for progress in [0.857,0.999992,1.0]:
			frames.clear()
			fx.elapsed = fx.delay + fx.duration * progress
			fx.queue_redraw()
			await settle()
			check(frames.has(fx.elapsed),"%s draws at %s" % [family,progress])
		fx.queue_free()
	SettingsManager.reduced_fx=reduced
	gm.end_session()
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
