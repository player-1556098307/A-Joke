## 私人对战使用正式的战斗、计时和尖塔逻辑，不占用公开房间。
extends NetworkGameHost

signal packet(op: int, data: Dictionary)
const Op = NetworkProtocol.SrvOp

class Run extends TowerMatchHost:
	var save := TowerCheckpoint.new()

	func _send_offer(i: int) -> void:
		game_host.broadcast_tower_op(NetworkProtocol.SrvOp.TOWER_REWARD_OFFER, {
			"player_index":i, "choices":_offers[i], "floor":_tm.get_current_floor(),
			"remaining":maxf(0.0,(_reward_deadline_ms-Time.get_ticks_msec())/1000.0)
		})

	func _on_floor_changed(floor_num: int, enemy_name: String) -> void:
		super._on_floor_changed(floor_num, enemy_name)
		save.save_run({"players":_party,"tower_buffs_per_player":_buffs_per_player}, floor_num, _run_seed, _tower_stats)

	func _on_run_over(victory: bool) -> void:
		save.finish(save.deaths + int(not victory))
		super._on_run_over(victory)

func start(players: Array, save: TowerCheckpoint, checkpoint: Dictionary) -> void:
	turns.limits = RoomTurns.normalize({"gesture":60,"action":60,"selection":45,"reaction":15,"reward":60})
	room_config = {"players":players, "tower_mode":save != null}
	_game_manager._is_network_game = false
	if save:
		var tower := Run.new()
		tower_host = tower
		tower.save = save
		add_child(tower)
		for player in players:
			player.peer_id = -1
		tower.setup(self, "", room_config)
		tower.start_run(checkpoint)
	else:
		_game_manager.setup_game({"players":players,"allow_watch":true})

func _broadcast(op: int, data: Dictionary, _peers: Array[int]) -> void:
	if op != Op.STATE_HASH:
		packet.emit(op, data)

func _send_prompt() -> void:
	if turns.owner_id == 0:
		packet.emit(Op.DECISION, {"kind":turns.kind,"ticket":turns.ticket,"remaining":turns.remaining(),"args":turns.args,"actor":0})

func sync() -> void:
	var data := _frame()
	data.merge(_snapshot())
	packet.emit(Op.FULL_STATE_SYNC, data)
	if turns.kind not in ["", "action"]:
		_send_prompt()
