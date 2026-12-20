## NetworkGameClient — 客户端，接收服务器 RPC，映射到本地 UI 信号
class_name NetworkGameClient
extends Node

## 无界面网页接入服务订阅原始事件，跳过本机界面和会话文件。
signal browser_packet(op: int, data: Dictionary)
signal resume_started
signal resume_failed(reason: String)

## 透传给 UI 层的信号（与 GameManager 信号名一致，方便 UI 兼容）
signal phase_changed(phase: int, data: Dictionary)
signal gestures_revealed(gestures: Dictionary, result: Dictionary)
signal action_result(data: Dictionary)
signal full_state_received(state: Array, phase: int, round: int)
signal gesture_decided(player_id: int)
signal player_disconnected_notice(player_id: int)
signal player_reconnected_notice(player_id: int)
signal high_latency_notice(player_id: int, ms: int)
signal game_over_received(winner_id: int, match_data: Dictionary)
signal state_hash_received(hash_val: int)
signal end_phase_bell_received(player_id: int, bell_count: int)
signal glory_received(pid: int, target: int)
signal interrupt_received(pid: int, target: int, limit: int)
signal takeover_received(pid: int, target: int)
signal odd_even_received(choices: Dictionary, winners: Array[int], draw: bool)
signal prompt_received(seconds: float)
signal cheer_received(pid: int, message: String)
signal control_received(pid: int, mode: int, delegated: bool)
signal ftg_intercept_received(target_id: int, attacker_id: int, marked_player_ids: Array[int], attacker_is_marked: bool)
signal rasengan_counter_received(target_id: int, attacker_id: int, minato_energy: int)
signal project_skill_received(player_id: int, target_ids: Array[int])
signal phantom_dodge_received(player_id: int, attacker_id: int)
signal backtrack_received(player_id: int)
signal hiroari_received(player_id: int, target_ids: Array[int])
signal curtain_received(player_id: int)
signal dream_end_received(player_id: int, target_ids: Array[int])
signal lake_blessing_received(player_id: int, target_ids: Array[int])
signal sword_forge_received(caster_id: int, target_id: int, skill_names: Array[String], attack_target_ids: Array[int])
# 塔模式专用信号
signal tower_floor_start_received(floor_num: int, enemy_name: String, seed_val: int, enemy_buffs: Array)
signal tower_floor_cleared_received(floor_num: int)
signal tower_reward_offer_received(player_index: int, char_name: String, choices: Array)
signal tower_reward_picked_received(player_index: int, buff: Dictionary)
signal tower_run_ended_received(victory: bool, floor_num: int)
signal tower_run_sync_received(floor_num: int, enemy_name: String, seed_val: int, buffs_per_player: Array)

var my_player_id: int = -1
var reconnect_token: String = ""
var room_id: String = ""

var reward_floor := -1
var reward_remaining := 0.0
var tower_stats := {}
var tower_frame := {}
var ticket := -1
var kind := ""
var frame: Dictionary = {}
var _latency_monitor  # LatencyMonitor
var _finished := false
var _resuming := false
var _resume_peer := 0
var _retry_busy := false
var _deadline_ms := 0
const RESUME_TIMEOUT := 9.0

static func for_room(config: Dictionary) -> NetworkGameClient:
	var client := NetworkGameClient.new()
	client.room_id = config.get("room_code","")
	client.name = "Room_" + client.room_id if not client.room_id.is_empty() else "CurrentGameHost"
	client.my_player_id = config.get("my_player_id",0)
	client.reconnect_token = config.get("token","")
	return client

func _ready() -> void:
	if browser_packet.has_connections():
		return
	_latency_monitor = LatencyMonitor.new()
	_latency_monitor.set_client(self)
	add_child(_latency_monitor)
	RoomManager.join_failed.connect(_resume_failed)
	NetworkManager.connected_to_game_server.connect(_resume_current)
	# 拉取状态：向主机请求同步（取代 push-based _send_initial_syncs）
	rpc_id(1, "client_request_sync")

func _resume_current() -> void:
	var token := reconnect_token
	if token.is_empty() and room_id == NetworkManager._load_pref("reconnect_room",""):
		token = NetworkManager._load_pref("reconnect_token","")
	resume(room_id,token)

func resume(code: String, token: String) -> void:
	if _finished or token.is_empty() or not multiplayer.has_multiplayer_peer():
		return
	var peer := multiplayer.multiplayer_peer.get_instance_id()
	if _resume_peer == peer or multiplayer.multiplayer_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	_resume_peer = peer
	_resuming = true
	_retry_busy = false
	var until := Time.get_ticks_msec() + int(RESUME_TIMEOUT * 1000)
	if _latency_monitor:
		_latency_monitor.set_process(false)
	resume_started.emit()
	# 原生与网页各用自己的大厅。只有明确收到暂忙响应才重试，不延长原截止。
	var send := true
	while _same_resume(peer):
		var left := (until - Time.get_ticks_msec()) / 1000.0
		if left <= 0:
			_resume_failed(NetworkProtocol.RESUME_TIMEOUT)
			return
		if send or _retry_busy:
			send = false
			_retry_busy = false
			get_parent().rpc_id(1,"join_room",code,"",NetworkProtocol.PROTOCOL_VERSION,token)
		await get_tree().create_timer(minf(0.25,left),true,false,true).timeout

func _same_resume(peer: int) -> bool:
	return _resuming and not _finished and is_inside_tree() and _resume_peer == peer \
		and multiplayer.has_multiplayer_peer() and multiplayer.multiplayer_peer.get_instance_id() == peer \
		and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED

func _resume_failed(reason: String) -> void:
	if not _same_resume(_resume_peer):
		return
	if reason == NetworkProtocol.SEAT_BUSY:
		_retry_busy = true
		return
	_resuming = false
	_finished = true
	resume_failed.emit(reason)

func detach() -> void:
	_finished = true
	_resuming = false
	if NetworkManager.connected_to_game_server.is_connected(_resume_current):
		NetworkManager.connected_to_game_server.disconnect(_resume_current)
	if RoomManager.join_failed.is_connected(_resume_failed):
		RoomManager.join_failed.disconnect(_resume_failed)
	queue_free()

func remaining() -> float:
	return maxf(0.0,(_deadline_ms-Time.get_ticks_msec())/1000.0)

## 服务器调用此 RPC 将消息推送到客户端
@rpc("authority", "reliable")
func server_broadcast(op: int, data: Dictionary) -> void:
	if _finished:
		return
	if op in [NetworkProtocol.SrvOp.GAME_OVER_RESULT,NetworkProtocol.SrvOp.TOWER_RUN_ENDED]:
		_finished = true
	if op == NetworkProtocol.SrvOp.FULL_STATE_SYNC or _finished:
		_resuming = false
		if _latency_monitor:
			_latency_monitor.set_process(not _finished)
	if browser_packet.has_connections():
		browser_packet.emit(op, data)
		return
	match op:
		NetworkProtocol.SrvOp.GESTURE_DECIDED:
			if data.get("ticket", ticket) != ticket:
				return
			var pid := int(data.player_id)
			if pid not in frame.get("decided", []):
				frame.get_or_add("decided", []).append(pid)
				gesture_decided.emit(pid)
		NetworkProtocol.SrvOp.PHASE_ENTER, NetworkProtocol.SrvOp.FULL_STATE_SYNC:
			frame = data
			_deadline_ms = Time.get_ticks_msec()+int(data.get("remaining",0.0)*1000)
			ticket = data["ticket"]
			kind = data["kind"]
			if data.has("players"):
				full_state_received.emit(data.players, data.phase, data.round)
			phase_changed.emit(data.phase, data)
		NetworkProtocol.SrvOp.CHAT_MESSAGE:
			cheer_received.emit(data.sender_id,data.message)
		NetworkProtocol.SrvOp.CONTROL:
			control_received.emit(data.pid, data.mode, data.delegated)
		NetworkProtocol.SrvOp.ODD_EVEN:
			var winners: Array[int] = []
			winners.assign(data.winners)
			odd_even_received.emit(data.choices, winners, data.draw)
		NetworkProtocol.SrvOp.DECISION:
			ticket = data.ticket
			kind = data.kind
			_deadline_ms = Time.get_ticks_msec()+int(data.remaining*1000)
			prompt_received.emit(data.remaining)
			_prompt(data.actor, data.args)
		NetworkProtocol.SrvOp.GESTURES_REVEALED:
			gestures_revealed.emit(data.get("gestures", {}), data.get("result", {}))
		NetworkProtocol.SrvOp.ACTION_RESULT:
			action_result.emit(data)
		NetworkProtocol.SrvOp.PLAYER_DISCONNECTED:
			player_disconnected_notice.emit(data.get("player_id", -1))
		NetworkProtocol.SrvOp.PLAYER_RECONNECTED:
			player_reconnected_notice.emit(data.get("player_id", -1))
		NetworkProtocol.SrvOp.HIGH_LATENCY:
			high_latency_notice.emit(data.get("player_id", -1), data.get("ms", 0))
		NetworkProtocol.SrvOp.GAME_OVER_RESULT:
			game_over_received.emit(data.get("winner_id", -1), data.get("match_record", {}))
		NetworkProtocol.SrvOp.STATE_HASH:
			state_hash_received.emit(data.get("hash", 0))
		NetworkProtocol.SrvOp.TOWER_FLOOR_START:
			tower_frame = data
			tower_floor_start_received.emit(
				data.get("floor", 0),
				data.get("enemy_name", ""),
				data.get("seed", 0),
				data.get("enemy_buffs", []))
		NetworkProtocol.SrvOp.TOWER_FLOOR_CLEARED:
			tower_floor_cleared_received.emit(data.get("floor", 0))
		NetworkProtocol.SrvOp.TOWER_REWARD_OFFER:
			reward_floor = data.floor
			reward_remaining = data.remaining
			tower_reward_offer_received.emit(
				data.get("player_index", -1),
				data.get("char_name", ""),
				data.get("choices", []))
		NetworkProtocol.SrvOp.TOWER_REWARD_PICKED:
			tower_reward_picked_received.emit(
				data.get("player_index", -1),
				data.get("buff", {}))
		NetworkProtocol.SrvOp.TOWER_RUN_ENDED:
			tower_stats = data.get("stats",{})
			tower_run_ended_received.emit(data.get("victory", false), data.get("floor", 0))
		NetworkProtocol.SrvOp.TOWER_RUN_SYNC:
			tower_frame = data
			tower_run_sync_received.emit(
				data.get("floor", 0),
				data.get("enemy_name", ""),
				data.get("seed", 0),
				data.get("buffs_per_player", []))

func _prompt(pid: int, args: Array) -> void:
	var ids: Array[int] = []
	match kind:
		"bell": end_phase_bell_received.emit(pid, args[0])
		"glory": glory_received.emit(pid, args[0])
		"takeover": takeover_received.emit(pid, args[0])
		"counter": rasengan_counter_received.emit(pid, args[0], args[1])
		"ftg":
			ids.assign(args[1])
			ftg_intercept_received.emit(pid, args[0], ids, args[2])
		"dodge": phantom_dodge_received.emit(pid, args[0])
		"hiano": interrupt_received.emit(pid, args[0], args[1])
		"backtrack": backtrack_received.emit(pid)
		"curtain": curtain_received.emit(pid)
		"forge":
			var names: Array[String] = []
			names.assign(args[0])
			ids.assign(args[1])
			sword_forge_received.emit(pid, args[2], names, ids)
		"project", "hiroari", "dream", "lake":
			ids.assign(args[0])
			match kind:
				"project": project_skill_received.emit(pid, ids)
				"hiroari": hiroari_received.emit(pid, ids)
				"dream": dream_end_received.emit(pid, ids)
				"lake": lake_blessing_received.emit(pid, ids)

## 服务器调用：确认加入成功，返回 token 和 player_id
@rpc("authority", "reliable")
func receive_join_ack(info: Dictionary) -> void:
	if browser_packet.has_connections():
		return
	my_player_id = info.get("player_id", -1)
	reconnect_token = info.get("token", "")
	room_id = info.get("room_id", "")
	# 持久化 token（用于断线重连）
	NetworkManager._save_pref("reconnect_token", reconnect_token)
	NetworkManager._save_pref("reconnect_room", room_id)

## 服务器调用：响应 Ping
@rpc("authority", "unreliable")
func server_pong(client_ts: float) -> void:
	var rtt = (Time.get_unix_time_from_system() - client_ts) * 1000.0
	_latency_monitor.update_latency(rtt)

# ─────────────────────────────────────────────────────────────
# 客户端发送输入
# ─────────────────────────────────────────────────────────────

func _input_to_host(command: String, values: Array) -> void:
	if ticket >= 0 and command == kind:
		rpc_id(1, "client_input", ticket, command, values)

func submit_odd_even(palm: bool) -> void:
	_input_to_host("palm",[palm])

func submit_gesture(gesture: PlayerState.Gesture) -> void:
	_input_to_host("tiebreak" if kind == "tiebreak" else "gesture", [gesture])

func submit_action(action: PlayerState.ActionType, skill_index: int, target_id: int, hp_paid: int = 0) -> void:
	_input_to_host("action", [action, skill_index, target_id, hp_paid])

func set_control_mode(mode: int) -> void:
	rpc_id(1, "client_control", mode)

func submit_bell_decision(_pid: int, use_bell: bool) -> void:
	_input_to_host("bell", [use_bell])

func submit_ftg_intercept(_pid: int, choice: int, swap_target_id: int = -1) -> void:
	_input_to_host("ftg", [choice, swap_target_id])

func submit_rasengan_counter(_pid: int, use_counter: bool) -> void:
	_input_to_host("counter", [use_counter])

func submit_project_skill(_pid: int, target_id: int, skill_path: String) -> void:
	_input_to_host("project", [target_id, skill_path])

func submit_phantom_dodge(_pid: int, dodge: bool) -> void:
	_input_to_host("dodge", [dodge])

func submit_backtrack_decision(_pid: int, use_backtrack: bool) -> void:
	_input_to_host("backtrack", [use_backtrack])

func submit_hiroari_targets(_pid: int, targets: Array[int]) -> void:
	_input_to_host("hiroari", targets)

func submit_hiano_interrupt(_pid: int, after: int) -> void:
	_input_to_host("hiano", [after])

func submit_glory_decision(use: bool) -> void:
	_input_to_host("glory", [use])

func submit_takeover(use: bool) -> void:
	_input_to_host("takeover", [use])

func submit_night_curtain(enable: bool) -> void:
	_input_to_host("curtain",[enable])

func submit_dream_end(_pid: int, target_id: int) -> void:
	_input_to_host("dream", [target_id])

func submit_lake_blessing(_pid: int, target_id: int) -> void:
	_input_to_host("lake", [target_id])

func submit_sword_forge(_pid: int, skill_index: int, target_id: int) -> void:
	_input_to_host("forge", [skill_index, target_id])

## 塔模式：提交本角色的祝福选择
func submit_reward_pick(player_index: int, buff: Dictionary) -> void:
	rpc_id(1, "client_submit_reward_pick", player_index, {"id":buff.id, "floor":reward_floor})

func send_ping() -> void:
	rpc_id(1, "client_ping", Time.get_unix_time_from_system())

# ────────────────────────── ᵘ RPC 发送端存根 ─────────────────────
# ⚠ rpc_id() 从本节点发出，故本脚本也必须声明这些 @rpc 方法
@rpc("any_peer", "unreliable")
func client_ping(_ts: float) -> void:
	pass

@rpc("any_peer", "reliable")
func client_input(_stamp: int, _kind: String, _args: Array) -> void:
	pass

@rpc("any_peer", "reliable")
func client_control(_mode: int) -> void:
	pass

@rpc("any_peer", "reliable")
func client_request_spectate() -> void:
	pass

@rpc("any_peer", "reliable")
func on_player_join(_peer_id: int, _token: String) -> void:
	pass

@rpc("any_peer", "reliable")
func client_request_sync() -> void:
	pass

@rpc("any_peer", "reliable")
func client_send_chat(_message: String) -> void:
	pass

@rpc("any_peer", "reliable")
func client_submit_reward_pick(_player_index: int, _buff: Dictionary) -> void:
	pass

## RoomManager 通知加入失败时调用
@rpc("authority", "reliable")
func join_room_failed(reason: String) -> void:
	push_error("[NetworkGameClient] 加入房间失败: " + reason)
