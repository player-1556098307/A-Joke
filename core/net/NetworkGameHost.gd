## NetworkGameHost — 服务器端，包装 GameManager，将信号转为 RPC 广播
class_name NetworkGameHost
extends Node

signal room_empty
signal match_finished(op: int, data: Dictionary)
signal tower_reward_pick_received(player_index: int, buff: Dictionary)
signal player_rejoined(peer_id: int, player_id: int)

var room_id: String = ""
var room_config: Dictionary = {}
## 塔模式权威控制器（TowerMatchHost），由 RoomManager 在开局时注入
var tower_host: Node = null

## key = peer_id, value = player_id
var _peer_to_player: Dictionary = {}
## key = player_id, value = peer_id（-1表示断线中）
var _player_to_peer: Dictionary = {}
## key = token, value = player_id（断线重连用）
var _tokens: Dictionary = {}

var _game_manager: BattleSession
var turns := RoomTurns.new()
var _synced_peers := {}
var _spectator_peers: Array[int] = []
var _last_cheer := {}

const RECONNECT_TIMEOUT := 60.0  # 断线后保留槽位的秒数
var _empty_timer := Timer.new()

func _ready() -> void:
	_empty_timer.one_shot = true
	_empty_timer.timeout.connect(room_empty.emit)
	add_child(_empty_timer)
	_game_manager = BattleSession.new()
	_game_manager.name = "Battle"
	_game_manager._is_network_game = true
	add_child(_game_manager)
	add_child(turns)
	turns.bind_session(_game_manager)
	turns.prompt_changed.connect(_send_prompt)
	turns.control_changed.connect(_send_control)
	_game_manager.odd_even_resolved.connect(_on_odd_even_resolved)
	_connect_signals()

func _connect_signals() -> void:
	# 行动开始时的回生等效果在 phase_changed 后结算。
	_game_manager.phase_changed.connect(func(phase):
		if phase != BattleSession.GamePhase.ACTION_INPUT: _on_phase_changed(phase))
	_game_manager.action_required.connect(func(_pid): _on_phase_changed(BattleSession.GamePhase.ACTION_INPUT))
	_game_manager.gesture_submitted.connect(_on_gesture_submitted)
	_game_manager.odd_even_submitted.connect(_on_gesture_submitted)
	_game_manager.round_resolved.connect(_on_round_resolved)
	_game_manager.skill_applied.connect(_on_skill_applied)
	_game_manager.player_paralyzed.connect(_on_player_paralyzed_broadcast)
	_game_manager.player_knocked_down.connect(_on_player_knocked_down_broadcast)
	_game_manager.player_charged.connect(_on_player_charged)
	_game_manager.energy_gathered.connect(func(pid: int, amount: int):
		_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,{"type":"gather","player_id":pid,"amount":amount},_spectator_peers))
	_game_manager.player_eliminated.connect(_on_player_eliminated)
	_game_manager.game_over.connect(_on_game_over)
	_game_manager.skill_unlocked.connect(_on_skill_unlocked)
	_game_manager.delayed_damage_triggered.connect(_on_delayed_damage)
	_game_manager.distance_changed.connect(_on_distance_changed)
	_game_manager.tiebreak_resolved.connect(_on_tiebreak_resolved)
	_game_manager.bell_gained.connect(_on_bell_gained)
	_game_manager.counter_stance_entered.connect(_on_counter_stance_entered)
	_game_manager.counter_stance_triggered.connect(_on_counter_stance_triggered)
	_game_manager.counter_stance_ended.connect(_on_counter_stance_ended)
	_game_manager.skill_disabled.connect(_on_skill_disabled_broadcast)
	_game_manager.player_invincible.connect(_on_player_invincible)
	_game_manager.player_burning.connect(_on_player_burning)
	_game_manager.player_berserker.connect(_on_player_berserker)
	_game_manager.gate_changed.connect(_on_gate_changed)
	_game_manager.eighth_gate_opened.connect(_on_eighth_gate_opened)
	_game_manager.skill_lost.connect(_on_skill_lost)
	_game_manager.burn_damage_triggered.connect(_on_burn_damage_triggered)
	_game_manager.hp_payment_made.connect(_on_hp_payment_made)
	_game_manager.ftg_marks_changed.connect(_on_ftg_marks_changed)
	_game_manager.ftg_mark_applied.connect(_on_ftg_mark_applied)
	_game_manager.jiedu_applied.connect(func(target_id, attacker_id):
		_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
			{"type":"jiedu_applied","target_id":target_id,"attacker_id":attacker_id},_spectator_peers))
	_game_manager.ftg_mark_removed.connect(_on_ftg_mark_removed)
	_game_manager.ftg_swap_triggered.connect(_on_ftg_swap_triggered)
	_game_manager.ftg_dodge_triggered.connect(_on_ftg_dodge_triggered)
	_game_manager.nine_tails_stage_changed.connect(_on_nine_tails_stage_changed)
	_game_manager.nine_tails_invincible_started.connect(_on_nine_tails_invincible_started)
	_game_manager.nine_tails_invincible_ended.connect(_on_nine_tails_invincible_ended)
	_game_manager.nine_tails_attack.connect(_on_nine_tails_attack)
	# ── 卫宫信号 ──
	_game_manager.project_skill_made.connect(_on_project_skill_made)
	_game_manager.binding_field_started.connect(_on_binding_field_started)
	_game_manager.binding_field_ended.connect(_on_binding_field_ended)
	_game_manager.projected_skill_gained.connect(_on_projected_skill_gained)
	_game_manager.projected_skill_lost.connect(_on_projected_skill_lost)
	# ── 新止水（天劫）信号 ──
	_game_manager.phantom_changed.connect(_on_phantom_changed)
	_game_manager.hiroari_used.connect(_on_hiroari_used)
	_game_manager.backtrack_performed.connect(_on_backtrack_performed)
	# ── 奥伯龙 / 卡斯特 决策弹窗信号 ──
	# ── 卡斯特 完成/回退事件广播（客户端日志显示） ──
	_game_manager.night_curtain_activated.connect(_on_night_curtain)
	_game_manager.dream_end_used.connect(_on_dream_end_used)
	_game_manager.lake_blessing_used.connect(_on_lake_blessing_used)
	_game_manager.sword_forge_used.connect(_on_sword_forge_used)
	_game_manager.sword_forge_fallback.connect(_on_sword_forge_fallback)
	_game_manager.pilgrimage_shield_gained.connect(_on_pilgrimage_shield_gained)
	_game_manager.sword_forge_unlocked_signal.connect(_on_sword_forge_unlocked)
	_game_manager.caliburn_used.connect(_on_caliburn_used)

# ─────────────────────────────────────────────────────────────
# 玩家加入/断线
# ─────────────────────────────────────────────────────────────

@rpc("any_peer", "reliable")
func on_player_join(peer_id: int, token: String) -> void:
	# 兼容旧的直接重入 RPC，仍核对真实发送者。
	if peer_id == multiplayer.get_remote_sender_id():
		try_rejoin(peer_id,token)

const EXPIRED_MESSAGE := "对局已结束或重连凭据已过期。"
const RETIRE_DELAY := 2.0

func try_rejoin(peer_id: int, token: String, in_room := false) -> String:
	if not _tokens.has(token):
		return EXPIRED_MESSAGE
	var pid: int = _tokens[token]
	if in_room or _player_to_peer.get(pid,-1) > 0 or _peer_to_player.has(peer_id):
		return NetworkProtocol.SEAT_BUSY
	_empty_timer.stop()
	_player_to_peer[pid] = peer_id
	_peer_to_player[peer_id] = pid
	_synced_peers[peer_id] = true
	turns.reclaim(pid)
	player_rejoined.emit(peer_id, pid)
	_send_full_sync(peer_id)
	_broadcast(NetworkProtocol.SrvOp.PLAYER_RECONNECTED, {"player_id": pid}, _spectator_peers)
	return ""

func start_tower() -> void:
	tower_host = preload("res://scenes/tower/tower_match_host.gd").new()
	tower_host.name = "Tower_" + room_id
	add_child(tower_host)
	tower_host.setup(self,room_id,room_config)
	tower_host.start_run()

func result_tokens() -> Array:
	return _tokens.keys()

## 在宿主仍有效时固定整包数据。房间回收后大厅不再读取对局或尖塔节点。
func terminal_packet(op: int, result: Dictionary) -> Dictionary:
	var packet := {"protocol":NetworkProtocol.PROTOCOL_VERSION,"room_code":room_id,
		"frame":build_full_frame(),"result_op":op,"result":result}
	if tower_host:
		packet.tower = tower_host._floor_snapshot()
	return packet.duplicate(true)

func on_player_disconnect(peer_id: int) -> void:
	if not _peer_to_player.has(peer_id):
		return
	var player_id: int = _peer_to_player[peer_id]
	_player_to_peer[player_id] = -1
	_peer_to_player.erase(peer_id)
	_synced_peers.erase(peer_id)
	if _game_manager._current_phase == BattleSession.GamePhase.GAME_OVER and tower_host == null:
		return
	if not _player_to_peer.values().any(func(peer): return peer > 0):
		_empty_timer.start(RECONNECT_TIMEOUT)
	turns.hand_off(player_id)
	_broadcast(NetworkProtocol.SrvOp.PLAYER_DISCONNECTED,
		{"player_id": player_id}, [])

## 从预构建的 player config 直接初始化（跳过 runtime join 流程）
func initialize_from_config(config: Dictionary) -> void:
	room_config = config
	turns.limits = RoomTurns.normalize(config.get("limits", {}))
	_game_manager._is_network_game = true
	if config.get("tower_mode", false):
		# 塔模式：GameManager 由 TowerMatchHost 逐层 setup_game 驱动，这里只建立映射
		pass
	else:
		_game_manager.setup_game({"players": config["players"], "tower_mode": false})
	# 建立 peer_id → player_id 映射（从 config 读取实际 peer_id）
	for i in range(config["players"].size()):
		var pc = config["players"][i]
		var peer_id: int = pc.get("peer_id", -1)
		# AI: 强制负数标记，不占真实 peer slot
		if not pc["is_human"]:
			peer_id = -1
		# 人类玩家：peer_id >= 2（服务器是 peer 1，不参与游戏）
		elif peer_id <= 1:
			peer_id = i + 2  # 安全回退，正常情况不应触发
		_peer_to_player[peer_id] = i
		_player_to_peer[i] = peer_id
		var token = _make_token(peer_id)
		_tokens[token] = i

# ─────────────────────────────────────────────────────────────
# 接收客户端输入（RPC any_peer）
# ─────────────────────────────────────────────────────────────

@rpc("any_peer", "reliable")
func client_input(ticket: int, kind: String, data: Array) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not _synced_peers.has(peer) or not _peer_to_player.has(peer):
		return
	var pid: int = _peer_to_player[peer]
	if not turns.submit(pid, ticket, kind, data):
		_send_full_sync(peer)

@rpc("any_peer", "reliable")
func client_control(mode: int) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not _synced_peers.has(peer) or not _peer_to_player.has(peer):
		return
	var pid: int = _peer_to_player[peer]
	if mode == PlayerState.ControlMode.MANUAL:
		turns.reclaim(pid)
	elif _game_manager.set_control_mode(pid, mode):
		_send_control(pid)

func _send_control(pid: int) -> void:
	var p := _game_manager.get_player(pid)
	if p:
		_broadcast(NetworkProtocol.SrvOp.CONTROL, {"pid":pid, "mode":p.control_mode, "delegated":p.is_ai_controlled}, _spectator_peers)

@rpc("any_peer", "unreliable")
func client_ping(ts: float) -> void:
	var peer_id = multiplayer.get_remote_sender_id()
	rpc_id(peer_id, "server_pong", ts)
	# 计算并广播延迟警告
	var rtt_ms = (Time.get_unix_time_from_system() - ts) * 1000.0
	if rtt_ms > 100.0:
		var player_id: int = _peer_to_player.get(peer_id, -1)
		if player_id >= 0:
			_broadcast(NetworkProtocol.SrvOp.HIGH_LATENCY,
				{"player_id": player_id, "ms": rtt_ms}, _spectator_peers)

@rpc("any_peer", "reliable")
func client_send_chat(message: String) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if not _synced_peers.has(peer) or not _peer_to_player.has(peer):
		return
	var pid: int = _peer_to_player[peer]
	var player := _game_manager.get_player(pid)
	if not player or player.is_alive or message not in NetworkProtocol.CHEERS:
		return
	var now := Time.get_ticks_msec()
	if now-_last_cheer.get(pid,-3000)<3000:
		return
	_last_cheer[pid]=now
	_broadcast(NetworkProtocol.SrvOp.CHAT_MESSAGE,{"sender_id":pid,"message":message},_spectator_peers)

@rpc("any_peer", "reliable")
func client_request_spectate() -> void:
	var peer_id = multiplayer.get_remote_sender_id()
	if _spectator_peers.size() >= room_config.get("max_spectators", 0):
		rpc_id(peer_id, "server_broadcast", 99, {"error": "spectator_full"})
		return
	_spectator_peers.append(peer_id)
	_send_full_sync(peer_id)

## 塔模式：客户端提交祝福选择（actor 校验：只能为自己的角色选）
@rpc("any_peer", "reliable")
func client_submit_reward_pick(player_index: int, buff: Dictionary) -> void:
	var peer_id = multiplayer.get_remote_sender_id()
	var player_id: int = _peer_to_player.get(peer_id, -1)
	if player_id != player_index:
		print("[NetHost] client_submit_reward_pick REJECT: player_id=%d != player_index=%d" % [player_id, player_index])
		return
	submit_tower_reward(player_index,buff)

func submit_tower_reward(player_index: int, buff: Dictionary) -> void:
	if not tower_host or not buff.has("floor"):
		return
	tower_reward_pick_received.emit(player_index, buff)

## 塔模式：TowerMatchHost 用此广播楼层/奖励事件
func broadcast_tower_op(op: int, data: Dictionary) -> void:
	if op == NetworkProtocol.SrvOp.TOWER_RUN_ENDED:
		match_finished.emit(op,data)
	_broadcast(op, data, _spectator_peers)

## 塔模式：整局结束，稍后销毁房间（对齐经典模式 GAME_OVER 后的节奏）
func finish_run() -> void:
	_empty_timer.stop()
	get_tree().create_timer(RETIRE_DELAY).timeout.connect(room_empty.emit, CONNECT_ONE_SHOT)

## 断线重连：查某 player_id 的重连 token（开局时随 rpc_game_starting 下发）
func get_token_for_player(player_id: int) -> String:
	for t in _tokens:
		if _tokens[t] == player_id:
			return t
	return ""

# ────────────────────────── ᵘ RPC 发送端存根 ─────────────────────
# ⚠ rpc_id() 从本节点发出，故本脚本也必须声明这些 @rpc 方法
@rpc("authority", "reliable")
func server_broadcast(_op: int, _data: Dictionary) -> void:
	pass

@rpc("authority", "reliable")
func receive_join_ack(_info: Dictionary) -> void:
	pass

@rpc("authority", "reliable")
func join_room_failed(_reason: String) -> void:
	pass

@rpc("authority", "unreliable")
func server_pong(_client_ts: float) -> void:
	pass

# 客户端拉取状态（pull-based 握手，取代 push-based _send_initial_syncs）
@rpc("any_peer", "reliable")
func client_request_sync() -> void:
	var peer := multiplayer.get_remote_sender_id()
	var pid: int = _peer_to_player.get(peer, -1)
	if pid < 0:
		return
	var initial := not _synced_peers.has(peer)
	_synced_peers[peer] = true
	rpc_id(peer, "receive_join_ack", {"player_id":pid, "token":get_token_for_player(pid), "room_id":room_id})
	if initial and tower_host != null:
		tower_host._on_player_rejoined(peer, pid)
	_send_full_sync(peer)

func _snapshot() -> Dictionary:
	var state := []
	for p in _game_manager._players:
		state.append(NetworkProtocol.serialize_player_state(p))
	var seats := _game_manager._distance_system
	return {"players": state, "seats": seats._seat_order, "offsets": seats._distance_offsets}

func _frame() -> Dictionary:
	var decided: Array[int] = []
	var palms := _game_manager._current_phase==BattleSession.GamePhase.ODD_EVEN_INPUT
	for player in _game_manager.get_alive_players():
		var submitted := _game_manager._odd_even_choices.has(player.player_id) if palms else player.current_gesture!=PlayerState.Gesture.NONE
		if submitted:
			decided.append(player.player_id)
	return {
		"phase":_game_manager._current_phase, "round":_game_manager._current_round_number,
		"ticket":turns.ticket, "kind":turns.kind, "remaining":turns.remaining(),
		"winner_id":_game_manager._sole_winner_id, "decided":decided,
		"candidates":_game_manager._tiebreak_candidates, "participants":_game_manager._odd_even_participants if palms else _game_manager._rps_participants
	}

## 即时发送可借用本局数组和字典。需要跨帧保留时，由接收方在保存边界复制完整数据包。
func build_full_frame() -> Dictionary:
	var frame := _frame()
	frame.merge(_snapshot())
	return frame

func _on_phase_changed(phase: BattleSession.GamePhase) -> void:
	var with_players := phase in [BattleSession.GamePhase.ODD_EVEN_INPUT,BattleSession.GamePhase.GESTURE_INPUT,BattleSession.GamePhase.ACTION_INPUT,BattleSession.GamePhase.ROUND_END]
	var frame := build_full_frame() if with_players else _frame()
	_broadcast(NetworkProtocol.SrvOp.PHASE_ENTER, frame, _spectator_peers)
	if phase == BattleSession.GamePhase.ROUND_END:
		_broadcast(NetworkProtocol.SrvOp.STATE_HASH, {"hash": _compute_state_hash()}, _spectator_peers)

func _send_prompt() -> void:
	var peer: int = _player_to_peer.get(turns.owner_id, -1)
	if peer > 0 and _synced_peers.has(peer):
		rpc_id(peer, "server_broadcast", NetworkProtocol.SrvOp.DECISION,
			{"kind": turns.kind, "ticket":turns.ticket, "remaining":turns.remaining(), "args":turns.args, "actor":turns.owner_id})

func _on_odd_even_resolved(choices: Dictionary, winners: Array[int], draw: bool) -> void:
	_broadcast(NetworkProtocol.SrvOp.ODD_EVEN, {"choices":choices,"winners":winners,"draw":draw}, _spectator_peers)

func _on_gesture_submitted(player_id: int, _gesture := 0) -> void:
		_broadcast(NetworkProtocol.SrvOp.GESTURE_DECIDED,
		{"player_id": player_id, "ticket": turns.ticket}, _spectator_peers)

func _on_round_resolved(result: Dictionary) -> void:
	var gestures: Dictionary = {}
	for p in _game_manager._players:
		if p.is_alive:
			gestures[p.player_id] = p.current_gesture
	_broadcast(NetworkProtocol.SrvOp.GESTURES_REVEALED,
		{"gestures": gestures, "result": result}, _spectator_peers)

func _on_skill_applied(logs: Array[Dictionary]) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "skill", "logs": logs}, _spectator_peers)

func _on_player_paralyzed_broadcast(player_id: int, turns: int) -> void:
	if turns == 0:
		_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
			{"type": "paralyze", "player_id": player_id, "turns": 0}, _spectator_peers)

func _on_player_knocked_down_broadcast(player_id: int, turns: int) -> void:
	if turns == 0:
		_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
			{"type": "knockdown", "player_id": player_id, "turns": 0}, _spectator_peers)

func _on_player_charged(player_id: int, new_energy: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "charge", "player_id": player_id, "energy": new_energy},
		_spectator_peers)

func _on_player_eliminated(player_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "eliminated", "player_id": player_id},
		_spectator_peers)

func _on_game_over(winner_id: int, _record) -> void:
	# 塔模式：game_over 是每层事件，整局结束由 TowerMatchHost 决定并广播
	if room_config.get("tower_mode", false):
		return
	var result := {"winner_id":winner_id, "match_record":_record.to_dict()}
	match_finished.emit(NetworkProtocol.SrvOp.GAME_OVER_RESULT,result)
	_broadcast(NetworkProtocol.SrvOp.GAME_OVER_RESULT,result,_spectator_peers)
	finish_run()

func _on_skill_unlocked(player_id: int, skill_name: String) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "skill_unlocked", "player_id": player_id, "skill": skill_name},
		_spectator_peers)

func _on_delayed_damage(player_id: int, damage: float, remaining_hp: float) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "delayed_damage", "player_id": player_id,
		 "damage": damage, "hp": remaining_hp}, _spectator_peers)

func _on_distance_changed(from_id: int, to_id: int, new_distance: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "distance", "from": from_id, "to": to_id, "dist": new_distance},
		_spectator_peers)

func _on_tiebreak_resolved(winner_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "tiebreak_winner", "player_id": winner_id}, _spectator_peers)

func _on_bell_gained(player_id: int, bell_count: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "bell_gained", "player_id": player_id, "bell_count": bell_count},
		_spectator_peers)

func _on_counter_stance_entered(player_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "counter_stance", "player_id": player_id}, _spectator_peers)

func _on_counter_stance_triggered(target_id: int, attacker_id: int) -> void:
	var attacker := _game_manager.get_player(attacker_id)
	var data := {"type":"counter_triggered", "target_id":target_id, "attacker_id":attacker_id}
	if attacker:
		data.attacker_hp = attacker.hp
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		data, _spectator_peers)

func _on_counter_stance_ended(player_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "counter_ended", "player_id": player_id}, _spectator_peers)

func _on_skill_disabled_broadcast(player_id: int, turns: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "skill_disabled", "player_id": player_id, "turns": turns},
		_spectator_peers)

func _on_player_invincible(player_id: int, turns: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "invincible", "player_id": player_id, "turns": turns}, _spectator_peers)

func _on_player_burning(player_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "burning", "player_id": player_id}, _spectator_peers)

func _on_player_berserker(player_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "berserker", "player_id": player_id}, _spectator_peers)

func _on_gate_changed(player_id: int, gate_count: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "gate_changed", "player_id": player_id, "gate_count": gate_count}, _spectator_peers)

func _on_eighth_gate_opened(player_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "eighth_gate", "player_id": player_id}, _spectator_peers)

func _on_skill_lost(player_id: int, skill_name: String) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "skill_lost", "player_id": player_id, "skill_name": skill_name}, _spectator_peers)

func _on_burn_damage_triggered(player_id: int, damage: float, remaining_hp: float, reason: String) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "burn_damage", "player_id": player_id, "damage": damage, "hp": remaining_hp, "reason": reason}, _spectator_peers)

## 血付广播：客户端需同步 HP 扣减与气增加
func _on_hp_payment_made(player_id: int, hp_paid: float) -> void:
	var p := _game_manager.get_player(player_id)
	if p == null:
		return
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "hp_payment", "player_id": player_id, "hp_paid": hp_paid,
		 "hp": p.hp, "energy": p.energy}, _spectator_peers)

# ── 波风水门信号广播 ──

func _on_ftg_marks_changed(player_id: int, marks: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "ftg_marks_changed", "player_id": player_id, "marks": marks}, _spectator_peers)

func _on_ftg_mark_applied(target_id: int, attacker_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "ftg_mark_applied", "target_id": target_id, "attacker_id": attacker_id}, _spectator_peers)

func _on_ftg_mark_removed(player_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "ftg_mark_removed", "player_id": player_id}, _spectator_peers)

func _on_ftg_swap_triggered(swapper_id: int, swapped_id: int, original_target_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "ftg_swap", "swapper_id": swapper_id, "swapped_id": swapped_id, "original_target_id": original_target_id}, _spectator_peers)

func _on_ftg_dodge_triggered(player_id: int, attacker_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "ftg_dodge", "player_id": player_id, "attacker_id": attacker_id}, _spectator_peers)

func _on_nine_tails_stage_changed(player_id: int, stage: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "nine_tails_stage", "player_id": player_id, "stage": stage}, _spectator_peers)

func _on_nine_tails_invincible_started(player_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "nine_tails_invincible_started", "player_id": player_id}, _spectator_peers)

func _on_nine_tails_invincible_ended(player_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "nine_tails_invincible_ended", "player_id": player_id}, _spectator_peers)

func _on_nine_tails_attack(player_id: int, stage: int, damage: float, target_ids: Array[int]) -> void:
	var hp_updates: Dictionary = {}
	for tid in target_ids:
		var tp := _game_manager.get_player(tid)
		if tp:
			hp_updates[str(tid)] = tp.hp
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "nine_tails_attack", "player_id": player_id, "stage": stage,
			 "damage": damage, "target_ids": target_ids, "hp_updates": hp_updates}, _spectator_peers)

## 幻影数量变化：广播给所有客户端（徽章刷新）
func _on_phantom_changed(player_id: int, count: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "phantom_changed", "player_id": player_id, "count": count}, _spectator_peers)

## 日影舞释放：广播给所有客户端（日志/UI）
func _on_hiroari_used(player_id: int, target_ids: Array[int]) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "hiroari_used", "player_id": player_id, "target_ids": target_ids}, _spectator_peers)

## 别天神回溯完成：广播给所有客户端（全体状态已恢复）
## 回溯恢复的是快照状态，客户端无法用增量 ACTION_RESULT 表达，需全量同步 + 日志通知
func _on_backtrack_performed(player_id: int, round: int) -> void:
	# 先发日志通知（UI 显示），再发全量状态同步（恢复客户端状态）
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "backtrack_performed", "player_id": player_id, "round": round}, _spectator_peers)
	_broadcast(NetworkProtocol.SrvOp.FULL_STATE_SYNC, build_full_frame(), _spectator_peers)

func _on_project_skill_made(player_id: int, target_id: int, skill_path: String) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "project_skill_made", "player_id": player_id, "target_id": target_id, "skill_path": skill_path},
		_spectator_peers)

func _on_binding_field_started(player_id: int, turns: int, target_ids: Array[int]) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "binding_field_started", "player_id": player_id, "turns": turns, "target_ids": target_ids},
		_spectator_peers)

func _on_binding_field_ended(player_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "binding_field_ended", "player_id": player_id}, _spectator_peers)

func _on_projected_skill_gained(player_id: int, skill_name: String) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "projected_skill_gained", "player_id": player_id, "skill_name": skill_name},
		_spectator_peers)

func _on_projected_skill_lost(player_id: int, skill_name: String) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "projected_skill_lost", "player_id": player_id, "skill_name": skill_name},
		_spectator_peers)

# ── 奥伯龙 / 卡斯特 决策弹窗信号 ──

## 梦之终结目标选择请求：仅发给奥伯龙人类玩家（结束阶段）
# ── 卡斯特 完成/回退 事件广播（客户端日志显示） ──

func _on_night_curtain(player_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,{"type":"curtain","player_id":player_id},_spectator_peers)

func _on_dream_end_used(caster_id: int, target_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "dream_end_used", "caster_id": caster_id, "target_id": target_id}, _spectator_peers)

func _on_lake_blessing_used(caster_id: int, target_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "lake_blessing_used", "caster_id": caster_id, "target_id": target_id}, _spectator_peers)

func _on_sword_forge_used(caster_id: int, target_id: int, skill_name: String) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "sword_forge_used", "caster_id": caster_id, "target_id": target_id, "skill_name": skill_name}, _spectator_peers)

func _on_sword_forge_fallback(caster_id: int, target_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "sword_forge_fallback", "caster_id": caster_id, "target_id": target_id}, _spectator_peers)

func _on_pilgrimage_shield_gained(player_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "pilgrimage_shield_gained", "player_id": player_id}, _spectator_peers)

func _on_sword_forge_unlocked(player_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "sword_forge_unlocked", "player_id": player_id}, _spectator_peers)

func _on_caliburn_used(caster_id: int, target_id: int) -> void:
	_broadcast(NetworkProtocol.SrvOp.ACTION_RESULT,
		{"type": "caliburn_used", "caster_id": caster_id, "target_id": target_id}, _spectator_peers)

# ─────────────────────────────────────────────────────────────
# 广播工具
# ─────────────────────────────────────────────────────────────

## 向所有玩家（及可选的观战者）广播
func _broadcast(op: int, data: Dictionary, extra_peers: Array[int]) -> void:
	var my_id = multiplayer.get_unique_id()
	var connected := multiplayer.get_peers()
	for player_id in _player_to_peer:
		var peer_id: int = _player_to_peer[player_id]
		if peer_id in connected and peer_id != my_id and _synced_peers.has(peer_id):
			rpc_id(peer_id, "server_broadcast", op, data)
	for peer_id in extra_peers:
		if peer_id != my_id and peer_id in connected:
			rpc_id(peer_id, "server_broadcast", op, data)

## 向单个 peer 发送当前完整状态（用于重连）
func _send_full_sync(peer_id: int) -> void:
	rpc_id(peer_id, "server_broadcast", NetworkProtocol.SrvOp.FULL_STATE_SYNC, build_full_frame())
	if _peer_to_player.get(peer_id, -1) == turns.owner_id and not turns.kind in ["", "action"]:
		_send_prompt()

func _compute_state_hash() -> int:
	return NetworkProtocol.compute_state_hash(_game_manager._players)

func _make_token(_peer_id: int) -> String:
	var crypto := Crypto.new()
	return crypto.generate_random_bytes(16).hex_encode()
