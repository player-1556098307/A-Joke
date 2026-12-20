## 回溯改变成员时，下一轮仍应有完整座次。出手只从行动初始化完成时开始接受。
extends "res://tests/round_boundaries_test.gd"

var turns := RoomTurns.new()
var exits := []
var original_control := []
var early := []
var ready_states := []
var use_room := false

func _ready() -> void:
	add_child(gm)
	add_child(turns)
	turns.bind_session(gm)
	gm.player_eliminated.connect(func(id): exits.append(id))
	gm.zeus_summon_destroyed.connect(func(id,_damage,_boss): exits.append(id))
	await rewind_summon()
	gm.phase_changed.connect(on_phase)
	gm.action_required.connect(on_ready)
	for via_room in [false,true]:
		await submit_when_ready(via_room)
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)

func rewind_summon() -> void:
	await start(["shisui_new","shisui_new","zeus"])
	for i in [0,1]:
		gm.get_player(i).team_id = 1
		gm.get_player(i).energy = 3
	var boss := gm.get_player(2)
	boss.team_id = 2
	win(2)
	cast(2,"变异军团",2)
	cast(2,"神盾",2)
	var summon: PlayerState = gm._players.back()
	var sid := summon.player_id
	check(sid>2 and not summon.is_human and summon.team_id==2,"真实召唤物属于宙斯方")
	summon.hp = 4.5
	summon.energy = 2
	var template := summon.character
	var seats := [0,1,2,sid]
	check(gm._distance_system._seat_order==seats,"召唤物坐在宙斯旁")
	# 先提交召唤物的手势，避免首位真人出拳时随机补齐 AI。
	gm.submit_gesture(sid,Gesture.SCISSORS)
	win(0)
	check(turns.submit(0,turns.ticket,"backtrack",[true]),"第一位止水撤销召唤")
	check(gm.get_player(sid)==null and gm._distance_system._seat_order==[0,1,2] and gm.get_distance(0,2)==1,"撤销后成员与座次都移除")
	check(gm.submit_action(0,Action.CHARGE,-1,-1),"完成第一位止水的行动")
	win(1)
	turns.hand_off(0)
	# 在下一次阶段通知覆盖控制权之前，确认恢复操作自身没有回滚托管。
	gm.backtrack_performed.connect(func(_id,_round): original_control.append(gm.get_player(0).is_ai_controlled),CONNECT_ONE_SHOT)
	check(turns.submit(1,turns.ticket,"backtrack",[true]),"第二位止水撤销上一轮回溯")
	var restored := gm.get_player(sid)
	var ids := gm.get_alive_players().map(func(p): return p.player_id)
	print("REWIND ",JSON.stringify([ids,gm._distance_system._seat_order,gm.get_distance(0,2),original_control,exits]))
	check(ids==seats and gm._distance_system._seat_order==seats and gm.get_distance(0,2)==2,"按原顺序恢复成员和座次，不能只恢复空座")
	check(restored!=null and restored.character==template and restored.team_id==2 and not restored.is_human and
		restored.hp==4.5 and restored.energy==2,"恢复同一编号召唤物的身份、属性和队伍")
	check(original_control==[true] and gm.get_player(0).is_ai_controlled,"真人仍由当前托管方控制")
	check(exits.is_empty() and boss.hp==boss.get_max_hp(),"两次回溯都不产生淘汰或爆炸")
	turns.reclaim(0)
	check(gm.submit_action(1,Action.CHARGE,-1,-1),"完成第二位止水的行动")
	check(turns.kind=="gesture" and gm._rps_participants==seats,"恢复的召唤物在下一轮正常参猜")

func charge() -> bool:
	if use_room:
		return turns.submit(0,turns.ticket,"action",[Action.CHARGE,-1,-1,0])
	return gm.submit_action(0,Action.CHARGE,-1,-1)

func on_phase(phase: int) -> void:
	if phase==Phase.ACTION_INPUT:
		early.append(charge())

func on_ready(pid: int) -> void:
	var p := gm.get_player(pid)
	var state := [pid,gm._current_phase,turns.kind,p.hp,p.consecutive_rounds,p.energy]
	state.append(charge())
	ready_states.append(state)

func submit_when_ready(via_room: bool) -> void:
	await start(["naruto","sakura"])
	use_room = via_room
	early.clear()
	ready_states.clear()
	var actor := gm.get_player(0)
	actor.hp = 3
	actor.regen_per_round = 1
	win(0)
	print("READY ",JSON.stringify([via_room,early,ready_states,turns.kind,actor.hp,actor.energy]))
	check(early==[false],"行动初始化前拒绝阶段信号内的提交")
	check(ready_states==[[0,Phase.ACTION_INPUT,"action",4.0,1,0,true]],"回生和连胜初始化完成后可同步应答一次")
	check(gm._current_round_number==2 and turns.kind=="gesture" and actor.hp==4 and actor.energy==1 and
		gm._match_record.player_stats[0].charge_count==1,"仅聚气一次并进入下一轮")
