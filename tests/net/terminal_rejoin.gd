## Local ENet only. Reconnect the native battle scenes after the server has released the room.
extends Node

var server = preload("res://core/net/RoomManager.gd").new()
var port := 0
var failed := 0
var result := {}

func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		print("FAIL: ", label)

func _ready() -> void:
	await get_tree().process_frame
	var root := Node.new()
	add_child(root)
	var api := SceneMultiplayer.new()
	get_tree().set_multiplayer(api,root.get_path())
	server.name = "RoomManager"
	root.add_child(server)
	var peer := ENetMultiplayerPeer.new()
	peer.set_bind_ip("127.0.0.1")
	if peer.create_server(0,4) != OK:
		get_tree().quit(1)
		return
	port = peer.host.get_local_port()
	api.multiplayer_peer = peer
	api.peer_disconnected.connect(server._on_peer_disconnected)
	get_tree().create_timer(24.0).timeout.connect(func(): print("FAIL: timeout"); get_tree().quit(1))
	await play("ffa")
	await play("tower")
	await play("ffa",true)
	peer.close()
	get_tree().set_multiplayer(null,root.get_path())
	print("Terminal rejoin FAIL=",failed)
	get_tree().quit(1 if failed else 0)

func play(mode: String, expired := false) -> void:
	result.clear()
	NetworkManager.connect_to_game_server("127.0.0.1",port,"")
	await NetworkManager.connected_to_game_server
	RoomManager.create_room.rpc_id(1,{"mode":mode,"protocol":NetworkProtocol.PROTOCOL_VERSION})
	await RoomManager.lobby_sync_received
	RoomManager.select_character.rpc_id(1,"naruto")
	if mode == "ffa": RoomManager.add_ai.rpc_id(1)
	RoomManager.start_game.rpc_id(1)
	var cfg: Dictionary = await RoomManager.game_starting
	SceneManager.last_game_config = cfg
	var view
	if mode == "tower":
		SceneManager.last_tower_config = {"players":[{"character":CharacterRegistry.get_character("naruto"),"is_human":true}]}
		view = load("res://scenes/tower/tower_battle.tscn").instantiate()
		view.fast_mode = true
	else:
		view = load("res://scenes/main.tscn").instantiate()
	add_child(view)
	var client: NetworkGameClient = view._net_client
	if mode == "tower":
		client.tower_run_ended_received.disconnect(view._on_net_run_ended)
		client.tower_run_ended_received.connect(func(won,floor_num): result = {"won":won,"floor":floor_num,"stats":client.tower_stats})
	else:
		client.game_over_received.disconnect(view.get_node("GameUI")._on_game_over_result)
		client.game_over_received.connect(func(winner,record): result = {"winner":winner,"record":record})
	await client.full_state_received
	RoomManager.join_failed.emit("unrelated lobby event")
	check(view.find_children("*","AcceptDialog",true,false).is_empty(),"ignore unrelated lobby errors")
	NetworkManager.disconnect_from_game()
	await get_tree().create_timer(.25).timeout
	var host: NetworkGameHost = server._rooms[cfg.room_code].game_host
	check(host._player_to_peer[0] == -1,mode+" disconnected before result")
	host._game_manager.get_player(0).hp = 0
	host._game_manager._enter_phase(BattleSession.GamePhase.ELIMINATION)
	await get_tree().create_timer(3.1).timeout
	check(not server._rooms.has(cfg.room_code),mode+" active room reclaimed")
	if expired: server._results_by_token.erase(cfg.token)
	NetworkManager.connect_to_game_server("127.0.0.1",port,cfg.token)
	await NetworkManager.connected_to_game_server
	await get_tree().create_timer(1.1).timeout
	if expired:
		var dialogs: Array = view.find_children("*","AcceptDialog",true,false)
		check(client.find_children("*","AcceptDialog",false,false).is_empty(),"scene owns the reconnect dialog")
		check(result.is_empty() and dialogs.size()==1 and "过期" in dialogs[0].dialog_text,"explicit feedback after cache expiry")
	elif mode == "tower":
		check(result.get("won") == false and result.floor == 1 and result.stats.has(0),"tower defeat and totals replayed")
	else:
		check(result.get("winner") == 1 and result.record.player_stats.size() == 2,"classic winner and record replayed")
	if not expired:
		result.clear()
		RoomManager.join_room.rpc_id(1,cfg.room_code,"",NetworkProtocol.PROTOCOL_VERSION,cfg.token)
		await get_tree().create_timer(.2).timeout
		check(result.is_empty(),mode+" ignores duplicate terminal packet")
	NetworkManager.disconnect_from_game()
	view.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
