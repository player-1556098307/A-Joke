## 固定输入，记录真实信号与广播顺序。只在传输边界截取消息，不改写阶段或玩家资源。
extends Node

const Phase = BattleSession.GamePhase
const Action = PlayerState.ActionType

class TraceHost extends NetworkGameHost:
	var events := []
	var awaiting_hash := false
	var order_ok := true
	var hashes := 0
	var rewards := []

	func _broadcast(op: int, data: Dictionary, _peers: Array[int]) -> void:
		if awaiting_hash != (op == NetworkProtocol.SrvOp.STATE_HASH):
			order_ok = false
		awaiting_hash = op == NetworkProtocol.SrvOp.PHASE_ENTER and data.phase == BattleSession.GamePhase.ROUND_END
		if op == NetworkProtocol.SrvOp.STATE_HASH:
			hashes += 1
			events.append(["hash",data["hash"]])
		elif op == NetworkProtocol.SrvOp.TOWER_REWARD_PICKED:
			rewards.append(data.buff.id)
			events.append(["reward",data.player_index,data.buff.id])
		else:
			events.append([op,data.get("phase",data.get("type",""))])

	func resources() -> Array:
		var result := []
		for p in _game_manager._players:
			result.append([p.player_id,p.hp,p.energy,p.shield,p.is_alive])
		return result

func play(tower: bool) -> bool:
	seed(103)
	var host := TraceHost.new()
	add_child(host)
	var battle := host._game_manager
	var turns := host.turns
	var players := [{"character":CharacterRegistry.get_character("naruto"),"name":"A","is_human":true}]
	if not tower:
		players.append({"character":CharacterRegistry.get_character("sasuke"),"name":"B","is_human":true})
	var config := {"tower_mode":tower,"players":players}
	host.initialize_from_config(config)
	var run := TowerMatchHost.new() if tower else null
	if tower:
		host.add_child(run)
		host.tower_host = run
		run.setup(host,"",config)
		run._meta_rng.seed = 103
		run.start_run()
	var results := []
	battle.phase_changed.connect(func(phase): host.events.append(["phase",phase]))
	battle.action_required.connect(func(id): host.events.append(["ready",id]))
	battle.game_over.connect(func(winner,record): results.append([winner,record.winning_team_id]))
	for step in 40:
		await get_tree().process_frame
		if turns.kind != "gesture":
			return false
		var row := {"mode":"tower" if tower else "classic","seed":103,"round":step+1,"ticket":turns.ticket,
			"participants":battle._rps_participants.duplicate(),"gestures":[],"before":host.resources()}
		# 先提交对手的手势，避免真人输入触发 AI 自动补交。
		for id in row.participants:
			if id != 0:
				row.gestures.append([id,PlayerState.Gesture.SCISSORS])
				battle.submit_gesture(id,PlayerState.Gesture.SCISSORS)
		row.gestures.append([0,PlayerState.Gesture.ROCK])
		if not turns.submit(0,turns.ticket,"gesture",[PlayerState.Gesture.ROCK]):
			return false
		await battle.action_required
		await get_tree().process_frame
		var actor := battle.get_player(0)
		var target := battle.get_alive_players()[1].player_id
		var action := [Action.USE_SKILL,0,target,0] if actor.energy > 0 else [Action.CHARGE,-1,-1,0]
		row.merge({"round":battle._current_round_number,"actor":turns.owner_id,"phase":battle._current_phase,
			"action":action,"action_ticket":turns.ticket},true)
		if row.round != step+1 or row.actor != 0 or row.phase != Phase.ACTION_INPUT:
			return false
		if not turns.submit(0,turns.ticket,"action",action):
			return false
		row.after = host.resources()
		if tower and not results.is_empty():
			var choices: Array = run._offers[0]
			row.choices = choices.map(func(item): return item.id)
			host.tower_reward_pick_received.emit(0,choices[0])
			if run._tm.get_current_floor() != 2 or host.rewards != [choices[0].id]:
				return false
		row.events = host.events
		row.outcome = results
		print("MATCH_TRACE ",JSON.stringify(row))
		host.events.clear()
		if not results.is_empty():
			host.queue_free()
			return results == [[0,1 if tower else 0]] and host.order_ok and not host.awaiting_hash and host.hashes == step
	return false

func _ready() -> void:
	Engine.time_scale = 5.0
	for tower in [false,true]:
		if not await play(tower):
			print("FAIL: trace tower=",tower)
			get_tree().quit(1)
			return
	print("MATCH_TRACE_OK")
	get_tree().quit()
