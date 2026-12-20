## 仅模拟 RPC 传输边界。即时广播可以借用数据，终局缓存和接收帧应保留采集时的值。
extends Node

const Op = NetworkProtocol.SrvOp

class LocalHost extends NetworkGameHost:
	var sync := {}
	func _broadcast(op: int, data: Dictionary, _extra: Array[int]) -> void:
		if op == NetworkProtocol.SrvOp.FULL_STATE_SYNC:
			sync = bytes_to_var(var_to_bytes(data))

class LocalClient extends NetworkGameClient:
	func _ready() -> void:
		pass # 直接接收测试包，跳过自动连接。

var passed := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL: ",label)

func _ready() -> void:
	await get_tree().process_frame
	await classic()
	await tower()
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)

func make_host(code: String, is_tower := false) -> LocalHost:
	var host := LocalHost.new()
	add_child(host)
	host.room_id = code
	var config := {"tower_mode":is_tower,"players":[
		{"name":"A","character":CharacterRegistry.get_character("emiya"),"is_human":true},
		{"name":"B","character":CharacterRegistry.get_character("minato"),"is_human":true}]}
	host.initialize_from_config(config)
	host.match_finished.connect(RoomManager._remember_result.bind(host))
	if is_tower:
		var run := TowerMatchHost.new()
		host.add_child(run)
		host.tower_host = run
		run.setup(host,code,config)
		run.start_run({"run_seed":137,"stats":{},"tower_buffs_per_player":[[],[]]})
	host._game_manager.end_session()
	return host

func classic() -> void:
	var host := make_host("FRAME1")
	var gm := host._game_manager
	var p := gm.get_player(0)
	p.delayed_damages.append({"trigger_in":3,"damage":1.5,"attacker_id":1})
	p.limited_skills_used.append("无限剑制")
	p.lost_skills.append("投影")
	p.ftg_marked_by.append(1)
	p.binding_field_targets.append(1)
	gm._rps_participants.assign([0,1])
	gm._tiebreak_candidates.assign([1,0])
	gm._distance_system.modify_distance(0,1,2)
	var client := LocalClient.new()
	client.name = "Room_" + host.room_id
	RoomManager.add_child(client)
	GameManager.setup_game({"players":host.room_config.players,"mirror_only":true})
	client.full_state_received.connect(func(players,_phase,_round): ClientStateSync.apply_full_sync(players))
	gm.backtrack_performed.emit(0,1)
	client.server_broadcast(Op.FULL_STATE_SYNC,host.sync)
	ClientStateSync.tick_delayed_damages()
	check(GameManager.get_player(0).delayed_damages[0].trigger_in == 2,"镜像倒计时推进一次")
	check(client.frame.players[0].delayed_dmg[0].trigger_in == 3,"镜像倒计时不能改写重同步帧")
	check(p.delayed_damages[0].trigger_in == 3,"客户端与主机互不改写")

	var snap := RoundSnapshot.new()
	snap.gestures = {0:1,1:2}
	var action := ActionLog.new()
	action.effect_results.append({"damage_dealt":1.5})
	snap.actions.append(action)
	gm._match_record.round_snapshots.append(snap)
	gm._current_phase = BattleSession.GamePhase.GAME_OVER
	gm.game_over.emit(0,gm._match_record)
	var key := host.get_token_for_player(0)
	var other_key := host.get_token_for_player(1)
	gm._distance_system.swap_seats(0,1)
	gm._distance_system.modify_distance(0,1,3)
	gm._rps_participants.clear()
	gm._tiebreak_candidates.clear()
	p.delayed_damages[0].trigger_in = 1
	p.limited_skills_used.clear()
	p.lost_skills.clear()
	p.ftg_marked_by.clear()
	p.binding_field_targets.clear()
	snap.gestures.clear()
	action.effect_results[0].damage_dealt = 0
	host.queue_free()
	await get_tree().process_frame
	var packet: Dictionary = RoomManager._results_by_token[key]
	var frame: Dictionary = packet.frame
	var saved: Dictionary = frame.players[0]
	check(frame.seats == [0,1] and frame.offsets == {"0:1":2},"终局保留座次与距离修正")
	check(frame.participants == [0,1] and frame.candidates == [1,0],"终局保留出拳和加赛名单")
	check(saved.delayed_dmg[0].trigger_in == 3,"终局保留延迟伤害字典")
	check(saved.limited_used == ["无限剑制"] and saved.lost_skills == ["投影"],"终局保留技能消耗和丢失记录")
	check(saved.ftg_marked_by == [1] and saved.binding_field_targets == [1],"终局保留标记与结界目标")
	var records := []
	client.game_over_received.connect(func(_winner,record): records.append(record))
	RoomManager.rpc_lobby_sync(bytes_to_var(var_to_bytes(packet)))
	check(records.size() == 1 and records[0].round_snapshots.size() == 1,"重连收到一次完整战报")
	if not records.is_empty() and not records[0].round_snapshots.is_empty():
		var replay: Dictionary = records[0].round_snapshots[0]
		check(replay.gestures == {0:1,1:2} and replay.actions[0].effect_results[0].damage_dealt == 1.5,"重连保留原战报和行动效果")
	var restored: int = GameManager.get_player(0).delayed_damages[0].trigger_in
	check(restored == 3,"重连恢复保存时的延迟伤害倒计时")
	var other: int = RoomManager._results_by_token[other_key].frame.players[0].delayed_dmg[0].trigger_in
	client.frame.players[0].delayed_dmg[0].trigger_in = 0
	check(GameManager.get_player(0).delayed_damages[0].trigger_in == restored,"改写接收帧不影响恢复后的玩家")
	check(RoomManager._results_by_token[other_key].frame.players[0].delayed_dmg[0].trigger_in == other,"重放不影响另一席位")

func tower() -> void:
	var host := make_host("FRAME2",true)
	var run: TowerMatchHost = host.tower_host
	run._buffs_per_player[0].append({"id":"regen","value":1})
	run._enemy_buffs = [{"player_id":2,"buffs":[{"id":"protect","value":2}]}]
	run._tower_stats[0] = {"win_count":4}
	run._on_run_over(false)
	var key := host.get_token_for_player(0)
	run._buffs_per_player[0][0].value = 9
	run._enemy_buffs[0].buffs.clear()
	run._tower_stats[0].win_count = 0
	var client := LocalClient.new()
	client.name = "Room_" + host.room_id
	RoomManager.add_child(client)
	host.queue_free()
	await get_tree().process_frame
	var order := []
	client.tower_run_sync_received.connect(func(_n,_name,_seed,_buffs): order.append("tower"))
	client.full_state_received.connect(func(_players,_phase,_round): order.append("frame"))
	client.tower_run_ended_received.connect(func(_won,_floor): order.append("result"))
	RoomManager.rpc_lobby_sync(bytes_to_var(var_to_bytes(RoomManager._results_by_token[key])))
	check(order == ["tower","frame","result"],"尖塔重连按楼层、战斗、结果顺序恢复")
	check(client.tower_frame.buffs_per_player[0][0].value == 1,"尖塔保留各队员的祝福")
	check(client.tower_frame.enemy_buffs[0].buffs == [{"id":"protect","value":2}],"尖塔保留敌人祝福")
	check(client.tower_stats[0].win_count == 4,"尖塔保留结算时的累计统计")
