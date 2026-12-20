## 只监听 127.0.0.1 的随机端口。使用实际客户端场景反复挂接，关闭后独立检查结果回放。
extends Node

class Replay extends NetworkGameClient:
	func _ready() -> void:
		pass # 房间已经释放，不主动向旧房间路径请求同步。

var lobby := preload("res://core/net/RoomManager.gd").new()
var port := 0
var failures := []
var passed := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else:
		failed += 1
		print("FAIL: ",label)

func connections() -> Array:
	return [NetworkManager.connected_to_game_server.get_connections().size(),
		NetworkManager.disconnected_from_game_server.get_connections().size(),
		RoomManager.join_failed.get_connections().size(),RoomManager.get_child_count()]

func link(token := "") -> void:
	NetworkManager.connect_to_game_server("127.0.0.1",port,token)
	await NetworkManager.connected_to_game_server

func pause(seconds: float) -> void:
	await get_tree().create_timer(seconds,true,false,true).timeout

func disconnect_link() -> void:
	NetworkManager.disconnect_from_game()
	await pause(.15)

func replay(cfg: Dictionary, tower: bool) -> void:
	await link()
	var client := Replay.new()
	client.name = "Room_" + cfg.room_code
	RoomManager.add_child(client)
	var sequence := []
	client.tower_run_sync_received.connect(func(_f,_n,_s,_b): sequence.append("tower"))
	client.full_state_received.connect(func(_p,_ph,_r): sequence.append("frame"))
	client.game_over_received.connect(func(_who,_result): sequence.append("result"))
	client.tower_run_ended_received.connect(func(_won,_floor): sequence.append("result"))
	for i in 2:
		RoomManager.join_room.rpc_id(1,cfg.room_code,"",NetworkProtocol.PROTOCOL_VERSION,cfg.token)
		await pause(.2)
	var expected := ["tower","frame","result"] if tower else ["frame","result"]
	check(sequence==expected,"终局二次申请仅回放一次 "+cfg.mode)
	lobby._results_by_token.erase(cfg.token)
	failures.clear()
	RoomManager.join_room.rpc_id(1,cfg.room_code,"",NetworkProtocol.PROTOCOL_VERSION,cfg.token)
	await pause(.2)
	check(failures.size()==1 and "过期" in failures[0] and sequence==expected,"过期仅提示一次 "+cfg.mode)
	client.queue_free()
	await disconnect_link()

func cancelled_join() -> void:
	await link()
	var view := preload("res://scenes/tower/tower_select.tscn").instantiate()
	add_child(view)
	get_tree().multiplayer_poll = false
	view._on_create_room_pressed()
	check(view._net_joining and view._net_pending.is_empty(),"复用已有连接发出建房后仍在等回执")
	view._cancel_pending_join()
	get_tree().multiplayer_poll = true
	view._on_net_lobby_sync({"mode":"tower","slots":[]})
	await pause(.3)
	check(not view._in_net() and not view._net_joining and not NetworkManager.is_connected_to_game,
		"取消后迟到的回执不恢复房间")
	check(lobby._rooms.is_empty() and lobby._peer_to_room.is_empty(),"取消待确认建房不遗留席位")
	view.queue_free()
	await get_tree().process_frame

func play(mode: String) -> void:
	var before := connections()
	failures.clear()
	await link()
	var tower := mode=="tower"
	RoomManager.create_room.rpc_id(1,{"mode":mode,"protocol":NetworkProtocol.PROTOCOL_VERSION,"limits":{"gesture":120,"action":120}})
	await RoomManager.lobby_sync_received
	if tower:
		RoomManager.start_game.rpc_id(1)
		await RoomManager.join_failed
		check(failures==["房主请先选择角色"],"未选角的尖塔房主不能开始")
		failures.clear()
	RoomManager.select_character.rpc_id(1,"naruto")
	if not tower: RoomManager.add_ai.rpc_id(1)
	RoomManager.start_game.rpc_id(1)
	var cfg: Dictionary = await RoomManager.game_starting
	SceneManager.last_game_config = cfg
	var view
	if tower:
		SceneManager.last_tower_config = {"players":[{"character":CharacterRegistry.get_character("naruto"),"is_human":true}]}
		view = load("res://scenes/tower/tower_battle.tscn").instantiate()
		view.fast_mode = true
	else:
		view = load("res://scenes/main.tscn").instantiate()
	add_child(view)
	var path := "Room_"+str(cfg.room_code)
	var client: NetworkGameClient = RoomManager.get_node(path)
	await client.full_state_received
	var host: NetworkGameHost = lobby.get_node(path)
	# 将两边都在等的对局停在首次猜拳结算，避免随机 AI 先于重连结束比赛。
	host._game_manager._resolve_timer.paused = true
	var joins := []
	var frames := []
	host.player_rejoined.connect(func(peer,seat): joins.append([peer,seat]))
	client.full_state_received.connect(func(_p,_phase,round_no): frames.append(round_no))
	var old_peer := multiplayer.get_unique_id()
	await disconnect_link()
	await link(cfg.token)
	if tower:
		# 第一次接通后，立即再断开。上次接通时遗留的延迟回调不能使用新的连接。
		await pause(.05)
		await disconnect_link()
		# 如果短连接已即时完成过重入，只统计最后一次连接的回执。
		joins.clear()
		frames.clear()
		await link(cfg.token)
	var peer := multiplayer.get_unique_id()
	await pause(1.2)
	lobby._on_peer_disconnected(old_peer)
	await get_tree().process_frame
	await get_tree().process_frame
	print("REJOIN ",mode," joins=",joins," frames=",frames," errors=",failures)
	check(joins==[[peer,0]] and frames.size()==1,"仅当前有效连接恢复一次 "+mode)
	check(failures.is_empty(),"旧回调不重复请求座位 "+mode)
	check(lobby._peer_to_room.get(peer)==cfg.room_code and not host._game_manager.get_player(0).is_ai_controlled,"旧连接离线不撤销新座位 "+mode)
	if tower:
		# 客户端已换链，服务端仍能收到旧连接的数据。先得到暂忙回执，再释放旧席位。
		var prior := NetworkManager._game_peer
		multiplayer.multiplayer_peer = null
		NetworkManager._game_peer = null
		NetworkManager.disconnect_from_game()
		joins.clear()
		frames.clear()
		await link(cfg.token)
		await RoomManager.join_failed
		check(failures==[NetworkProtocol.SEAT_BUSY] and not client._finished,"旧连接仍在线时暂忙不结束会话")
		prior.close()
		await client.full_state_received
		await pause(.4)
		check(joins==[[multiplayer.get_unique_id(),0]] and frames.size()==1 and not client._resuming,
			"旧连接释放后自动重入一次，不重复提交")
		check(not host._game_manager.get_player(0).is_ai_controlled,"暂忙恢复后收回控制权")
	if not tower:
		# 真正等过原生重入的 9 秒超时后，再请求一次完整状态。
		await pause(8.1)
	client.rpc_id(1,"client_request_sync")
	await pause(.25)
	check(frames.size()==2 and NetworkManager.is_connected_to_game,"成功恢复后仍接受后续完整状态 "+mode)
	await disconnect_link()
	view.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	check(not is_instance_valid(client) and connections()==before,"退出后无残留客户端与监听 "+mode)
	host._game_manager.get_player(0).hp = 0
	host._game_manager._enter_phase(BattleSession.GamePhase.ELIMINATION)
	await pause(2.35)
	check(not is_instance_valid(host) and not lobby.has_node(path) and lobby.get_child_count()==0,"终局后清理宿主与尖塔控制器 "+mode)
	check(lobby._results_by_token.has(cfg.token),"销房后仍能读取结算 "+mode)
	await replay(cfg,tower)
	check(connections()==before,"再次退出恢复监听数量 "+mode)
	SceneManager.last_game_config = {}

func _ready() -> void:
	await get_tree().process_frame
	var root := Node.new()
	add_child(root)
	var api := SceneMultiplayer.new()
	get_tree().set_multiplayer(api,root.get_path())
	lobby.name = "RoomManager"
	root.add_child(lobby)
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip("127.0.0.1")
	if peer.create_server(0,4)!=OK:
		get_tree().quit(1)
		return
	port = peer.host.get_local_port()
	api.multiplayer_peer = peer
	api.peer_disconnected.connect(lobby._on_peer_disconnected)
	RoomManager.join_failed.connect(func(reason): failures.append(reason))
	get_tree().create_timer(40.0).timeout.connect(func(): print("FAIL: reconnect timeout"); get_tree().quit(1))
	SettingsManager.reduced_fx = true
	await cancelled_join()
	await play("ffa")
	await play("tower")
	peer.close()
	get_tree().set_multiplayer(null,root.get_path())
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
