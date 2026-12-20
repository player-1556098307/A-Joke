extends Node

class LocalLobby extends "res://core/net/RoomManager.gd":
	func _is_dedicated_server() -> bool:
		return true

class Tower extends TowerMatchHost:
	var timeouts := 0
	func _on_pick_timeout(floor_num: int) -> void:
		if _reward_phase: timeouts += 1
		super._on_pick_timeout(floor_num)

var failed := 0
var closed := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		print("FAIL: ",label)

func _ready() -> void:
	await get_tree().process_frame
	await empty_expiry()
	await destroy_towers()
	for offset in [1000,0,-100]:
		reward_deadline(offset)
	print("Room lifecycle FAIL=",failed)
	get_tree().quit(1 if failed else 0)

func empty_expiry() -> void:
	var host := NetworkGameHost.new()
	add_child(host)
	host.room_empty.connect(func(): closed += 1)
	host._peer_to_player = {2:0,3:1}
	host._player_to_peer = {0:2,1:3}
	Engine.time_scale = 30
	host.on_player_disconnect(2)
	await get_tree().create_timer(50).timeout
	host.on_player_disconnect(3)
	await get_tree().create_timer(16).timeout
	check(closed == 0,"19: first disconnect must not start the empty-room grace period")
	# A player returned and disconnected again in the same frame.
	host._peer_to_player[4] = 0
	host._player_to_peer[0] = 4
	host.on_player_disconnect(4)
	await get_tree().create_timer(50).timeout
	check(closed == 0,"19: previous empty interval cannot retire the new one")
	await get_tree().create_timer(15).timeout
	Engine.time_scale = 1
	check(closed == 1,"19: retire exactly once after the last player has been absent for 60 seconds")
	host.queue_free()

func destroy_towers() -> void:
	var lobby := LocalLobby.new()
	add_child(lobby)
	for pending in [false,true]:
		lobby.create_room({"mode":"tower","protocol":NetworkProtocol.PROTOCOL_VERSION})
		lobby.select_character("naruto")
		var code: String = lobby._rooms.keys()[0]
		lobby.start_game()
		var host: NetworkGameHost = lobby._rooms[code].game_host
		var tower: TowerMatchHost = host.tower_host
		var floor_manager := tower._tm
		if pending: tower._on_floor_cleared(1,"")
		lobby._destroy_room(code)
		await get_tree().process_frame
		check(not is_instance_valid(host) and not is_instance_valid(tower) and not is_instance_valid(floor_manager)
			and lobby.get_child_count() == 0,"20: release tower and battle nodes, pending reward="+str(pending))
	lobby.queue_free()

func reward_deadline(offset: int) -> void:
	var host := NetworkGameHost.new()
	add_child(host)
	var tower := Tower.new()
	host.add_child(tower)
	host.tower_host = tower
	tower.setup(host,"",{"players":[{"character":CharacterRegistry.get_character("naruto"),"is_human":true}]})
	tower.start_run()
	tower._on_floor_cleared(1,"")
	var choice: Dictionary = tower._offers[0][0]
	tower._on_pick_timeout(1)
	check(tower._reward_phase and tower._pending_humans == [0] and tower._tm.get_current_floor()==1,
		"17: timer firing before the monotonic deadline leaves the original offer open")
	tower.timeouts = 0
	tower._reward_deadline_ms = Time.get_ticks_msec() + offset
	tower._on_reward_pick(0,choice)
	check(tower.timeouts == int(offset<=0),"21: auto-pick at/after deadline, offset="+str(offset))
	tower._on_reward_pick(0,choice)
	tower._on_pick_timeout(1)
	check(tower._tm.get_current_floor()==2 and tower._buffs_per_player[0].size()==1,"21: duplicate pick/timeout cannot grant twice")
	host.queue_free()
