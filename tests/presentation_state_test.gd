## 同一操作分别挂载和不挂载界面，战斗数值必须相同。
extends Node

var passed := 0
var failed := 0

func check(ok: bool, message: String) -> void:
	if ok: passed += 1
	else:
		failed += 1
		print("FAIL: ",message)

func play(boss: bool, visible_ui: bool) -> void:
	var ui: GameUI
	if visible_ui:
		ui = preload("res://scenes/game_ui.tscn").instantiate()
		add_child(ui)
	var members := []
	for id in (["zeus","naruto"] if boss else ["naruto","minato","minato"]):
		var cd := CharacterRegistry.get_character(id)
		if id=="zeus": cd = preload("res://resources/characters/tower/宙斯（幻象）.tres")
		members.append({"character":cd,"is_human":true,"name":id})
	GameManager.setup_game({"players":members,"tower_mode":boss})
	var actor := GameManager.get_player(0)
	if boss:
		actor.shield = 2
	else:
		actor.energy = 1
		actor.ftg_marked_by.assign([1,2])
	if ui: ui.setup_players(GameManager.get_alive_players())
	await get_tree().process_frame
	for pid in members.size():
		GameManager.submit_gesture(pid,1 if pid==0 else 2)
	GameManager._resolve_timer.stop()
	GameManager._on_resolve_timer_timeout()
	var index := actor.get_all_skills().find(GameManager._get_skill_by_name(actor,"神盾")) if boss else 0
	check(GameManager.submit_action(0,PlayerState.ActionType.USE_SKILL,index,0 if boss else 1),"有效行动")
	if boss:
		check(actor.shield == 3,"神盾保留累计值，挂载 UI="+str(visible_ui))
	else:
		GameManager.submit_ftg_intercept(1,BattleSession.FTGChoice.DODGE,-1)
		check(actor.ftg_marked_by == [2],"仅消费对应水门的标记，挂载 UI="+str(visible_ui))
	GameManager.end_session()
	if ui: ui.queue_free()
	await get_tree().process_frame

func replay_prompt() -> void:
	var ui: GameUI = preload("res://scenes/game_ui.tscn").instantiate()
	add_child(ui)
	var client := NetworkGameClient.new()
	client.my_player_id = 0
	ui.bind_client(client)
	var p := PlayerState.new(0,"A",CharacterRegistry.get_character("oberon"),true)
	var frame := {"phase":BattleSession.GamePhase.PREPARATION,"round":1,"ticket":5,"kind":"curtain",
		"players":[NetworkProtocol.serialize_player_state(p)],"seats":[0],"offsets":{}}
	var decision := {"ticket":5,"kind":"curtain","remaining":5.0,"actor":0,"args":[]}
	client.server_broadcast(NetworkProtocol.SrvOp.FULL_STATE_SYNC,frame)
	client.server_broadcast(NetworkProtocol.SrvOp.DECISION,decision)
	var first := ui._target_pick_dialog
	check(is_instance_valid(first),"打开夜幕窗口")
	client.server_broadcast(NetworkProtocol.SrvOp.FULL_STATE_SYNC,frame)
	client.server_broadcast(NetworkProtocol.SrvOp.DECISION,decision)
	check(ui._target_pick_dialog == first and not first.is_queued_for_deletion(),"重复同步不重建同票窗口")
	var local := GameManager.get_player(0)
	local.ftg_marked_by.assign([1,2])
	for payload in [{"type":"ftg_dodge","player_id":1,"attacker_id":0},{"type":"ftg_mark_removed","player_id":0}]:
		client.server_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,payload)
	check(local.ftg_marked_by == [2],"网络闪避只移除对应来源")
	client.server_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,{"type":"nine_tails_stage","player_id":0,"stage":2})
	check(local.nine_tails_stage == 2,"九尾阶段事件")
	client.server_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,{"type":"skill","logs":[{"target_id":0,
		"effect_type":SkillEffect.EffectType.SHIELD,"result":{"shield_value":1,"total_shield":3}}]})
	check(local.shield == 3,"优先使用服务器护盾总量")
	p.hp = 1.75
	frame.merge({"players":[NetworkProtocol.serialize_player_state(p)],"phase":BattleSession.GamePhase.ODD_EVEN_INPUT,
		"kind":"palm","ticket":6,"participants":[0],"decided":[],"remaining":20.0},true)
	client.server_broadcast(NetworkProtocol.SrvOp.FULL_STATE_SYNC,frame)
	check("1.75" in ui._player_cards[0].hp.text,"战场显示保留四分之一点生命")
	client._deadline_ms -= 7250
	ui._start_turn_timer()
	check(ui._turn_seconds_left <= 12.75 and ui._turn_seconds_left > 11,"重画手势面板使用原始截止时间")
	client.server_broadcast(NetworkProtocol.SrvOp.GESTURE_DECIDED,{"player_id":0,"ticket":6})
	client.server_broadcast(NetworkProtocol.SrvOp.CONTROL,{"pid":0,"mode":0,"delegated":false})
	check(not ui._palm_due and not ui._odd_even_panel.visible,"已自动提交手心手背，切回手动不开窗")
	ui._on_filter_button_pressed(0)
	for i in 200:
		ui._append_log(str(i),0,1 if i%2 == 0 else 0)
	await get_tree().process_frame
	check(ui._log_rows.size() == 100,"筛选后仅显示当前玩家日志")
	for i in 20:
		ui._append_log("hidden",0,1)
	await get_tree().process_frame
	check(ui._log_entries.size() == 200 and ui._log_rows.size() == 90,"隐藏行被挤出不删除可见行")
	ui._on_filter_button_pressed(0)
	await get_tree().process_frame
	check(ui._log_rows.size() == 90,"增量筛选和重建一致")
	client.free()
	ui.queue_free()
	await get_tree().process_frame

func _ready() -> void:
	await get_tree().process_frame
	for boss in [true,false]:
		for present in [false,true]:
			await play(boss,present)
	await replay_prompt()
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
