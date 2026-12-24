## 以本地宿主生成的真实消息驱动原生场景和网页接入层。隔离连接，保留原技能及广播顺序。
extends Node

const Op = NetworkProtocol.SrvOp
const Phase = BattleSession.GamePhase
const Action = PlayerState.ActionType
const G = PlayerState.Gesture
const EVENING := preload("res://resources/characters/skills/夕象.tres")

class Host extends NetworkGameHost:
	signal packet(op: int, data: Dictionary)
	func _broadcast(op: int, data: Dictionary, _extra: Array[int]) -> void:
		packet.emit(op,bytes_to_var(var_to_bytes(data)))

class Client extends NetworkGameClient:
	var pressed := []
	func submit_action(action: PlayerState.ActionType, index: int, target: int, paid := 0) -> void:
		pressed.append([ticket,action,index,target,paid])

class Browser extends "res://server/browser_session.gd":
	var frame := {}
	var results := []
	func _send(event: String, data: Dictionary) -> void:
		if data.has("players"): frame = data
		if event == "12": results.append(data.type)

var host: Host
var ui: GameUI
var client: Client
var web: Browser
var gm: BattleSession
var events := []
var passed := 0
var failed := 0

func check(ok: bool, message: String) -> void:
	if ok: passed += 1
	else:
		print("FAIL: ",message)
		failed += 1

func open(ids: Array) -> void:
	if host:
		host.queue_free()
		ui.queue_free()
		client.free()
		web.free()
		await get_tree().process_frame
	print("EVENT_CASE ",ids)
	events.clear()
	ui = preload("res://scenes/game_ui.tscn").instantiate()
	add_child(ui)
	client = Client.new()
	client.my_player_id = 0
	ui.bind_client(client)
	web = Browser.new()
	host = Host.new()
	add_child(host)
	gm = host._game_manager
	var players := []
	for id in ids:
		var cd := CharacterRegistry.get_character(id)
		if id=="zeus": cd=preload("res://resources/characters/tower/宙斯（幻象）.tres")
		players.append({"name":id,"character":cd,"is_human":true})
	host.initialize_from_config({"players":players})
	host.packet.connect(deliver)

func deliver(op: int, data: Dictionary) -> void:
	web._packet(op,data)
	client.server_broadcast(op,data)
	if op == Op.ACTION_RESULT:
		events.append(data.type)
		match data.type:
			"jiedu_applied":
				var card: ArenaUnit = ui._player_cards[data.target_id]
				check(card.marks.visible and "解" in card.marks.text and "飞雷神" in card.marks.text,"收到解读事件立即显示两类标记")
			"charge":
				var p := GameManager.get_player(data.player_id)
				check(p.energy==data.energy and ui._player_cards[p.player_id].energy.text==str(p.energy),"数值同步后名牌立即刷新")
			"ftg_swap":
				check(GameManager._distance_system._seat_order==gm._distance_system._seat_order,"换位只执行一次")
			"eliminated":
				check(not GameManager.get_player(data.player_id).is_alive and data.player_id not in ui.players_container.seats,"离场立即反映在成员和画面")
	elif op in [Op.PHASE_ENTER,Op.FULL_STATE_SYNC]:
		events.append(Phase.keys()[data.phase])
		if data.has("players"):
			check(GameManager._current_phase==data.phase and GameManager._current_round_number==data.round and client.ticket==data.ticket,"帧与输入窗口一致")
			check(web.frame.seats==GameManager._distance_system._seat_order,"两端按同一座次显示")
		if data.phase==Phase.ACTION_INPUT and data.winner_id==0:
			check(host.turns.waiting_for(0) and ui.action_panel.visible and web.frame.ticket==host.turns.ticket,"允许输入后才开放原生和网页行动")
		if data.phase==Phase.ROUND_END and not data.players[1].delayed_dmg.is_empty():
			check(data.players[1].hp==6 and data.players[1].delayed_dmg[0].trigger_in==1,"结束帧先于延迟伤害")

func win(id: int) -> void:
	for pid in gm._rps_participants.duplicate():
		check(host.turns.submit(pid,host.turns.ticket,"gesture",[G.ROCK if pid==id else G.SCISSORS]),"提交有效手势")
	gm._resolve_timer.stop()
	gm._on_resolve_timer_timeout()

func replay() -> void:
	var card: ArenaUnit = ui._player_cards[0]
	var ticket := client.ticket
	for i in 2:
		deliver(Op.FULL_STATE_SYNC,bytes_to_var(var_to_bytes(host.build_full_frame())))
	check(ui._player_cards[0]==card and client.ticket==ticket and host.turns.ticket==ticket,"重复快照保留原卡与同一票号")

func submit_ui() -> void:
	check(client.pressed.size()==1,"界面只提交一次")
	if client.pressed.size()!=1: return
	var command: Array = client.pressed.pop_front()
	check(host.turns.submit(0,command[0],"action",command.slice(1)),"服务端接受实际界面输入")

func energy_and_delay() -> void:
	await open(["caster","naruto"])
	gm.get_player(1).delayed_damages.append({"trigger_in":1,"damage":1.0,"attacker_id":0})
	await get_tree().process_frame
	win(0)
	ui.btn_charge.pressed.emit()
	submit_ui()
	check(host.turns.submit(0,host.turns.ticket,"lake",[0]),"湖之加护正常回气")
	check(web.results.count("charge")==2 and web.results.count("gather")==1,"网页收到两次数值更新和一次主动聚气")
	check(ui._log_entries.filter(func(row):return "聚气 +" in row.text).size()==1,"原生只播报一次主动聚气")
	check(GameManager.get_player(0).energy==7 and web.players[0].energy==7,"聚气和被动加气各一次")
	check(events.find("ROUND_END")>=0 and events.find("ROUND_END")<events.find("delayed_damage") and GameManager.get_player(1).hp==5 and web.players[1].hp==5,"延迟伤害在结束帧后进入下一轮")
	print("EVENT_ORDER ",events)

func blood_payment() -> void:
	await open(["mightgai","naruto"])
	var actor := gm.get_player(0)
	actor.hp = 1
	actor.gate_count = 8
	actor.regen_per_round = 1
	actor.unlocked_skills.append(EVENING)
	gm.get_player(1).shield = -1
	await get_tree().process_frame
	win(0)
	check(events.find("burn_damage")>=0 and events.find("burn_damage")<events.find("ACTION_INPUT"),"回生先于行动帧")
	check(GameManager.get_player(0).hp==2 and web.players[0].hp==2,"两端都先恢复生命")
	var index := actor.get_all_skills().find(EVENING)
	var option: Dictionary = web.frame.skills[index]
	check(option.name=="夕象" and option.hp==1 and option.confirm and option.issue.is_empty(),"网页解锁的血付技能可用")
	replay()
	check(ui.skills_container.get_child_count()==actor.get_all_skills().size(),"快照不重复添加技能按钮")
	ui.skills_container.get_child(index).pressed.emit()
	ui._player_cards[1].activated.emit(1)
	var confirm := ui.target_panel.find_child("ConfirmCast",true,false) as Button
	check(is_instance_valid(confirm) and confirm.visible and client.pressed.is_empty(),"血付需要确认")
	if not is_instance_valid(confirm): return
	confirm.pressed.emit()
	check(client.pressed==[[web.frame.ticket,Action.USE_SKILL,index,1,1]],"按相同索引和费用提交")
	submit_ui()
	check(actor.hp==1 and GameManager.get_player(0).hp==1 and web.players[0].hp==1,"实际生命只支付一次")
	check(GameManager.get_player(1).shield==0 and web.players[1].shield==0 and not "圣盾" in ui._player_cards[1].statuses(),"圣盾破除")
	check(web.results.count("hp_payment")==1 and web.results.count("skill")==1 and not "gather" in web.results,"血付、施法与能量同步不误报聚气")
	print("EVENT_ORDER ",events)

func swap_and_rewind() -> void:
	await open(["sasuke","minato","naruto","shisui_new"])
	gm.get_player(0).energy = 3
	gm.get_player(2).ftg_marked_by.append(1)
	gm.get_player(2).hp = 2
	gm.get_player(3).energy = 1
	gm._distance_system.modify_distance(0,3,1)
	await get_tree().process_frame
	var card: ArenaUnit = ui._player_cards[2]
	win(0)
	check(card.distance==2 and ui._player_cards[3].distance==2,"正确还原距离和偏移")
	check(host.turns.submit(0,host.turns.ticket,"action",[Action.USE_SKILL,1,1,0]),"豪火球发起")
	check(host.turns.submit(1,host.turns.ticket,"ftg",[BattleSession.FTGChoice.SWAP,2]),"飞雷神换位")
	check(events.find("ftg_swap")>=0 and events.find("ftg_swap")<events.find("eliminated") and not web.players[2].is_alive,"换位后替身离场")
	win(3)
	check(host.turns.submit(3,host.turns.ticket,"backtrack",[true]),"天劫止水回溯")
	replay()
	check(GameManager.get_player(2).is_alive and web.players[2].is_alive and ui._player_cards[2]==card and card.visible,"复活恢复成员和原卡片")
	check(ui._elimination_log.is_empty() and web.frame.seats==[0,1,2,3] and card.distance==2,"恢复座位、距离和有效离场记录")
	print("EVENT_ORDER ",events)

func parry() -> void:
	await open(["naruto","hashirama"])
	gm.get_player(0).energy = 1
	gm.get_player(1).counter_stance = true
	await get_tree().process_frame
	win(0)
	check(host.turns.submit(0,host.turns.ticket,"action",[Action.USE_SKILL,0,1,0]),"普攻触发一次招架")
	check(web.results.count("counter_triggered")==1 and web.results.count("skill")==1,"反击提示与普攻各一次")
	check(not "gather" in web.results and not ui._log_entries.any(func(row):return "聚气 +" in row.text),"招架回气不触发主动聚气提示")
	check(GameManager.get_player(0).hp==5 and GameManager.get_player(1).energy==1 and web.players[1].energy==1,"反击扣血和回气各一次")
	print("EVENT_ORDER ",events)

func marks() -> void:
	await open(["minato","big_herta","naruto","minato"])
	var marked := gm.get_player(2)
	marked.ftg_marked_by.assign([0,3])
	gm.get_player(1).energy = 1
	await get_tree().process_frame
	win(1)
	check(host.turns.submit(1,host.turns.ticket,"action",[Action.USE_SKILL,0,2,0]),"大黑塔普攻挂解")
	check(events.count("jiedu_applied")==1 and web.results.count("jiedu_applied")==1,"原生与网页各收到一次解读事件")
	replay()
	var card: ArenaUnit = ui._player_cards[2]
	check(card.marks.text=="飞雷神×2 · 解" and web.players[2].jiedu_by==[1] and web.players[2].ftg_marked_by==[0,3],"重复同步保留所有标记且不叠加")

func summon() -> void:
	await open(["naruto","zeus"])
	await get_tree().process_frame
	win(1)
	var boss := gm.get_player(1)
	var index := boss.get_all_skills().find(gm._get_skill_by_name(boss,"变异军团"))
	check(host.turns.submit(1,host.turns.ticket,"action",[Action.USE_SKILL,index,1,0]),"宙斯召唤")
	check(web.results.count("skill")==1 and events.count("skill")==1,"两端都收到一次召唤技能事件")
	var id: int = gm._players.back().player_id
	replay()
	check(id>1 and ui._player_cards.size()==3 and ui._player_cards.has(id) and web.players.has(id),"下一行动帧包含召唤物且无重复卡片")
	check(not ui.action_panel.visible and not web.frame.has("skills"),"敌方行动不开放本地输入")
	print("EVENT_ORDER ",events)

func _ready() -> void:
	await get_tree().process_frame
	SettingsManager.reduced_fx = true
	await energy_and_delay()
	await blood_payment()
	await swap_and_rewind()
	await parry()
	await marks()
	await summon()
	client.free()
	web.free()
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
