## 奥伯龙每次本人准备阶段均可选择夜幕，临时托管与联机超时不产生第二次决策。
extends Node
const Phase = BattleSession.GamePhase
const Mode = PlayerState.ControlMode
var failed := 0
var passed := 0
var ui: GameUI
var party := [{"name":"甲","is_human":true,"character":CharacterRegistry.get_character("oberon")},
	{"name":"乙","is_human":true,"character":CharacterRegistry.get_character("naruto")}]

func check(ok: bool, reason: String) -> void:
	if ok: passed+=1
	else:
		print("FAIL: ",reason)
		failed+=1

func win(gm: BattleSession,pid := 0) -> void:
	gm.submit_gesture(pid,PlayerState.Gesture.ROCK)
	gm.submit_gesture(1-pid,PlayerState.Gesture.SCISSORS)
	gm._resolve_timer.stop()
	gm._on_resolve_timer_timeout()

func choose(text: String) -> void:
	var panel := ui._target_pick_dialog
	if is_instance_valid(panel):
		for b: Button in panel.find_children("*","Button",true,false):
			if b.text.contains(text):
				b.pressed.emit()
				return
	check(false,"missing option "+text)

func _ready() -> void:
	await get_tree().process_frame
	var gm := GameManager
	gm.setup_game({"players":party})
	ui=preload("res://scenes/game_ui.tscn").instantiate()
	add_child(ui)
	ui.setup_players(gm._players)
	await get_tree().process_frame
	var actor:=gm.get_player(0)
	win(gm)
	check(gm._current_phase==Phase.PREPARATION and actor.energy==0 and not actor.night_curtain_active,"choice precedes bonus")
	check(is_instance_valid(ui._target_pick_dialog),"activation prompt appears before action")
	check(not gm.submit_night_curtain(1,true),"wrong seat rejected")
	choose("开启夜幕")
	check(actor.energy==1 and actor.night_curtain_active and gm._current_phase==Phase.ACTION_INPUT,"opt in grants exactly one energy")
	check(not gm.submit_night_curtain(0,true) and actor.energy==1,"late duplicate ignored")
	# 先让准备弹窗和输入遮罩退出场景树，再模拟下一次玩家操作。
	await get_tree().process_frame
	var first_card:=ui.skills_container.get_child(0) as Button
	first_card.pressed.emit()
	check(ui.target_panel.visible,"night still permits target inspection")
	ui._cancel_aim()
	check(ui.phase_label.text.contains("伤害为 0") and actor.energy==1,"cancelling aim preserves curtain warning")
	gm.submit_action(0,PlayerState.ActionType.CHARGE,-1,-1)
	check(is_instance_valid(ui._target_pick_dialog) and gm._current_phase==Phase.END_PHASE,"dream end is a separate decision")
	choose("奥伯龙")
	await get_tree().process_frame
	check(actor.damage_double_next and not actor.night_curtain_active,"buff survives next preparation")
	win(gm)
	check(gm._current_phase==Phase.PREPARATION and is_instance_valid(ui._target_pick_dialog),"winning again asks again")
	choose("保持进攻")
	check(not actor.night_curtain_active and actor.energy==2 and gm._current_phase==Phase.ACTION_INPUT,"decline keeps energy and does not prompt again")
	check(not gm.submit_action(0,PlayerState.ActionType.USE_SKILL,1,0) and actor.energy==2,"night-only shield unavailable after declining")
	gm.submit_action(0,PlayerState.ActionType.USE_SKILL,0,1)
	check(gm.get_player(1).hp==4 and not actor.damage_double_next,"offensive turn deals double damage once")
	check(gm._dream_end_pending.is_empty() and gm._current_phase==Phase.GESTURE_INPUT,"decline skips dream at round end")
	for mode in [Mode.GESTURES,Mode.ASSIST]:
		gm.set_control_mode(0,mode)
		win(gm)
		check(gm._current_phase==Phase.PREPARATION and is_instance_valid(ui._target_pick_dialog),"manual choice for mode "+str(mode))
		choose("保持进攻")
		gm.submit_action(0,PlayerState.ActionType.CHARGE,-1,-1)
		await get_tree().process_frame
	gm.setup_game({"players":party})
	await get_tree().process_frame
	ui.setup_players(gm._players)
	gm.set_control_mode(0,Mode.AUTO)
	win(gm)
	await get_tree().create_timer(.46).timeout
	check(gm.get_player(0).damage_double_next and gm._current_phase==Phase.GESTURE_INPUT,"AI charges under veil and chooses self")
	win(gm)
	await get_tree().create_timer(.46).timeout
	check(gm.get_player(1).hp<6,"AI makes an offensive choice and deals damage")
	gm.end_session()
	ui.queue_free()
	await get_tree().process_frame
	var battle:=BattleSession.new()
	add_child(battle)
	battle._is_network_game=true
	var turns:=RoomTurns.new()
	add_child(turns)
	turns.bind_session(battle)
	battle.setup_game({"players":party})
	await get_tree().process_frame
	win(battle)
	check(turns.kind=="curtain" and turns.owner_id==0 and turns._timer.wait_time==5,"online prompt owned by winner using reaction limit")
	var token:=turns.ticket
	check(not turns.submit(1,token,"curtain",[true]) and not turns.submit(0,token,"curtain",[1]),"foreign and ill-typed responses rejected")
	turns._expired()
	check(turns.kind=="action" and battle.get_player(0).energy==0 and not battle.get_player(0).night_curtain_active,"timeout skips without payment")
	check(not turns.submit(0,token,"curtain",[true]),"expired answer cannot reopen")
	turns.submit(0,turns.ticket,"action",[PlayerState.ActionType.CHARGE,-1,-1,0])
	win(battle)
	check(turns.submit(0,turns.ticket,"curtain",[true]) and battle.get_player(0).energy==2,"next choice may opt in")
	check(turns.kind=="action","returns input to winner")
	battle.setup_game({"players":party})
	await get_tree().process_frame
	win(battle)
	token=turns.ticket
	turns.hand_off(0)
	check(turns.ticket!=token and turns.kind!="curtain","disconnect resolves pending activation")
	turns.reclaim(0)
	check(not turns.submit(0,token,"curtain",[true]),"rejoining cannot reuse pre-disconnect decision")
	battle.end_session()
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
