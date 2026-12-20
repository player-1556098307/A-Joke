## 用同一份协议帧驱动原生信号和两个独立网页会话，只截取最后的输入、输出。
extends Node

const Op = NetworkProtocol.SrvOp
const RASENGAN := preload("res://resources/characters/skills/螺旋丸.tres")
const KIRIN := preload("res://resources/characters/skills/kirin.tres")

class Client extends NetworkGameClient:
	var submitted := []
	func submit_action(action: PlayerState.ActionType, index: int, target: int, paid := 0) -> void:
		submitted = [ticket,action,index,target,paid]

class Browser extends "res://server/browser_session.gd":
	var sent := {}
	func _send(_event: String, data: Dictionary) -> void:
		sent = data

var ui: GameUI = preload("res://scenes/game_ui.tscn").instantiate()
var client := Client.new()
var web := Browser.new()
var other := Browser.new()
var passed := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL: ",label)

func player(id: int, hero: String) -> PlayerState:
	return PlayerState.new(id,"seat%d" % id,CharacterRegistry.get_character(hero),id == 0)

func action_frame() -> Dictionary:
	var actor := player(0,"emiya")
	actor.hp = 4.5
	actor.energy = 6
	actor.shield = -1
	actor.team_id = 1
	actor.projected_skill = RASENGAN
	actor.binding_field_targets.assign([2,7])
	actor.binding_field_skills.append(KIRIN)
	actor.binding_field_turns = 5
	actor.ftg_marked_by.append(7)
	actor.delayed_damages.append({"trigger_in":3,"damage":1.5,"attacker_id":7})
	var gai := player(7,"mightgai")
	gai.gate_count = 8
	gai.immune_next_attack = true
	gai.charge_bonus = 2
	gai.regen_per_round = 1.5
	var summon := PlayerState.new(108,"召唤物",preload("res://resources/characters/tower/异种.tres"),false)
	var entries := []
	for p in [actor,player(2,"naruto"),gai,summon]:
		entries.append(NetworkProtocol.serialize_player_state(p))
	return {"players":entries,"seats":[0,7,108,2],"offsets":{"0:7":1},
		"phase":BattleSession.GamePhase.ACTION_INPUT,"round":4,"kind":"action","winner_id":0,
		"ticket":27,"remaining":45.0,"participants":[0,2,7,108],"decided":[],"candidates":[]}

func deliver(frame: Dictionary) -> void:
	client.server_broadcast(Op.FULL_STATE_SYNC,frame)
	web._packet(Op.FULL_STATE_SYNC,frame)

func check_action() -> void:
	var skills := GameManager.get_player(0).get_all_skills()
	check(web.sent.skills.size() == skills.size(),"两端行动列表长度相同")
	for i in skills.size():
		var option: Dictionary = web.sent.skills[i]
		check(option.index == i and option.name == skills[i].skill_name,"保留技能原始索引 %d" % i)
	check(web.sent.skills[0].targets == [2],"座位及偏移限制普通攻击目标")
	ui.skills_container.get_child(0).pressed.emit()
	check(ui._player_cards[2].valid and not ui._player_cards[7].valid and not ui._player_cards[108].valid,"原生普攻目标包含换位且受偏移限制")
	ui._clear_aim()
	ui.action_panel.show()
	var index := skills.find(RASENGAN)
	check(index == 5 and skills[4].skill_name == "飞雷神拔除" and skills.back() == KIRIN,"飞雷神拔除、投影、结界技能恢复顺序")
	for button in ui.skills_container.get_children():
		if button.caption == SkillArt.short_name(RASENGAN):
			button.pressed.emit()
			break
	check(ui._aim_index == index,"跳过准备技后仍提交投影技能原索引")
	var targets := []
	for id in ui._player_cards:
		if ui._player_cards[id].valid:
			targets.append(id)
	check(targets == web.sent.skills[index].targets and targets == [2,7,108],"原生选中区与网页目标一致")
	ui._on_target_selected(2,index)
	check(client.submitted == [27,PlayerState.ActionType.USE_SKILL,index,2,0],"重连后提交原票号、索引、目标及费用")

func check_without_ui() -> void:
	var headless := Client.new()
	ClientStateSync.bind_native(headless)
	var source := action_frame()
	source.players[0].hp = 1.75
	source.players[0].jiedu_by = [7]
	headless.server_broadcast(Op.FULL_STATE_SYNC,source)
	var actor := GameManager.get_player(0)
	var seats := GameManager._distance_system
	var roster := ClientStateSync._native_roster()
	check(actor != null and actor.hp == 1.75 and actor.jiedu_by == [7] and GameManager._current_round_number == 4,
		"未加载界面也能按完整帧恢复成员、状态、轮次")
	check(ClientStateSync.frame_differences(source.players,source,roster,seats).is_empty(),"完整帧恢复无差异")
	actor.hp = 1.8
	actor.team_id = 2
	actor.is_alive = false
	actor.jiedu_by.clear()
	actor.delayed_damages[0].trigger_in -= 1
	seats.swap_seats(7,2)
	seats.modify_distance(0,7,1)
	var diff := ClientStateSync.frame_differences(source.players,source,roster,seats)
	for key in ["seats","offsets","player[0].hp","player[0].team","player[0].alive","player[0].jiedu_by","player[0].delayed_dmg"]:
		check(key in diff,"逐字段复核 " + key)
	headless.server_broadcast(Op.FULL_STATE_SYNC,source)
	check(ClientStateSync.frame_differences(source.players,source,roster,seats).is_empty(),"反复恢复修正全部差异")
	var votes := []
	headless.gesture_decided.connect(func(id): votes.append(id))
	for stamp in [26,27,27]:
		headless.server_broadcast(Op.GESTURE_DECIDED,{"ticket":stamp,"player_id":0})
	check(votes == [0] and headless.frame.decided == [0],"只处理本票一次提交回执")
	headless.free()

func _ready() -> void:
	await get_tree().process_frame
	check_without_ui()
	add_child(ui)
	client.my_player_id = 0
	ui.bind_client(client)
	var frame := action_frame()
	var original := frame.duplicate(true)
	deliver(frame)
	var actor := GameManager.get_player(0)
	var card: ArenaUnit = ui._player_cards[0]
	var old := GameManager.get_player(7)
	var distances := GameManager._distance_system
	check(distances._seat_order == [0,7,108,2] and distances._distance_offsets == {"0:7":1},"换位和距离偏移分别恢复")
	check(ui.players_container.seats == [0,7,108,2] and ui._player_cards[7].distance == 2,"原生场地与卡片按座次刷新")
	deliver(frame)
	check(actor == GameManager.get_player(0) and card == ui._player_cards[0],"重复同步复用对象及卡片")
	check(GameManager._distance_system == distances and GameManager.get_distance(0,7) == 2,"重复同步偏移不累加")
	other._packet(Op.FULL_STATE_SYNC,frame)
	for entry in frame.players:
		var native := GameManager.get_player(entry.id)
		check(NetworkProtocol.serialize_player_state(native) == entry,"原生所有公开字段 %d" % entry.id)
		check(NetworkProtocol.serialize_player_state(web.players[entry.id]) == entry,"网页所有公开字段 %d" % entry.id)
	check_action()
	web.players[0].hp = 1
	web.players[0].delayed_damages[0].trigger_in = 8
	check(other.players[0].hp == 4.5 and other.players[0].delayed_damages[0].trigger_in == 3,"两局网页互不污染")
	check(actor.hp == 4.5 and actor.delayed_damages[0].trigger_in == 3,"网页不写原生状态")
	check(frame == original,"恢复和装饰网页输出未改写输入帧")
	var empty := Browser.new()
	empty._packet(Op.FULL_STATE_SYNC,{"players":[],"kind":"","seats":[],"offsets":{}})
	check(empty.players.is_empty() and GameManager.get_player(0) == actor,"空网页会话不会借用原生集合")
	var foreign := frame.players[0].duplicate(true) as Dictionary
	foreign.hp = 2
	ClientStateSync.apply_full_sync([foreign],empty.players)
	check(actor.hp == 4.5,"对空会话应用局部更新不回退到全局玩家")
	empty.free()

	var next := frame.duplicate(true)
	next.players[1].name = "新名字"
	next.players[1].team = 1
	next.players[1].is_human = true
	deliver(next)
	check(ui._player_cards[2].ally and GameManager.get_player(2).is_human and GameManager.get_player(2).player_name == "新名字","原生名字、人类标志和队伍更新")
	check(not web.sent.skills[0].targets.has(2),"新队友不能再选作普通攻击目标")
	next.players[2] = NetworkProtocol.serialize_player_state(player(7,"sasuke"))
	deliver(next)
	check(GameManager.get_player(7) != old and ui._player_cards[7].player == GameManager.get_player(7),"同 ID 换角色只更新对应绑定")
	check(ui._player_cards[7].actor.identity == "sasuke" and web.sent.players[2].hero == "sasuke","两端身份同步更新")
	check(actor == GameManager.get_player(0) and card == ui._player_cards[0],"换角色保留其他玩家和卡片")
	check(other.players[7].character == old.character,"另一局保留旧角色")
	var replacement := GameManager.get_player(7)
	var kept: ArenaUnit = ui._player_cards[7]
	ui._on_filter_button_pressed(108)
	next.players.pop_back()
	next.seats.erase(108)
	next.participants.erase(108)
	deliver(next)
	check(not ui._player_cards.has(108) and not web.players.has(108) and not GameManager.get_player(108),"移除召唤物及对应座位")
	check(ui._log_filter_pid == -1,"移除召唤物后不再筛选已不存在的玩家")
	check(replacement == GameManager.get_player(7) and kept == ui._player_cards[7],"移除召唤物保留其他成员和卡片")

	deliver(frame)
	check(ui._player_cards.has(108) and web.players.has(108),"重放后召唤物复位")
	var sparse := frame.duplicate(true)
	for key in ["immune_next_attack","charge_bonus","regen_per_round","gate_count","limited_used"]:
		sparse.players[2].erase(key)
	for key in ["binding_field_skills_path","projected_skill_path","ftg_marked_by","delayed_dmg"]:
		sparse.players[0].erase(key)
	sparse.erase("seats")
	sparse.erase("offsets")
	sparse.players[3].alive = false
	# 非行动阶段也要能从精简帧恢复。
	sparse.kind = ""
	sparse.phase = BattleSession.GamePhase.PREPARATION
	deliver(sparse)
	var native_gai := GameManager.get_player(7)
	check(not native_gai.immune_next_attack and native_gai.charge_bonus == 0 and native_gai.regen_per_round == 0.0,"缺省特性恢复初值")
	check(GameManager._distance_system._seat_order == [0,2,7] and GameManager._distance_system._distance_offsets.is_empty(),"缺少座次时按存活名单重建并清空偏移")
	check(GameManager.get_player(0).projected_skill == null and GameManager.get_player(0).binding_field_skills.is_empty(),"缺省技能不继承上帧")
	for entry in sparse.players:
		check(NetworkProtocol.serialize_player_state(GameManager.get_player(entry.id)) == NetworkProtocol.serialize_player_state(web.players[entry.id]),"精简帧还原一致 %d" % entry.id)
	sparse.kind = "action"
	sparse.phase = BattleSession.GamePhase.ACTION_INPUT
	deliver(sparse)
	check(web.sent.skills[0].targets == [2,7],"网页精简行动帧也按存活顺序恢复距离")
	var reordered := frame.duplicate(true)
	reordered.players.reverse()
	deliver(reordered)
	check(GameManager._players.front().player_id == 108 and web.players.keys() == [108,7,2,0],"名单顺序与座次分开恢复")
	check(GameManager._distance_system._seat_order == [0,7,108,2] and web.sent.skills[0].targets == [2],"名单乱序后仍按指定座次、偏移选人")
	check(actor == GameManager.get_player(0) and card == ui._player_cards[0],"乱序和多次回放保留原生用户对象和卡片")
	check(other.players[0].projected_skill == RASENGAN and other.players[7].gate_count == 8,"技能资源可复用，另一局角色状态不受影响")
	await get_tree().process_frame
	web.free()
	other.free()
	client.free()
	ui.queue_free()
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
