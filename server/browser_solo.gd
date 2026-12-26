## 私人对战使用正式的战斗、计时和尖塔逻辑，不占用公开房间。
extends NetworkGameHost

signal packet(op: int, data: Dictionary)
const Op = NetworkProtocol.SrvOp

class Run extends TowerMatchHost:
	var save := TowerCheckpoint.new()
	var save_error := ""

	func _send_offer(i: int) -> void:
		game_host.broadcast_tower_op(NetworkProtocol.SrvOp.TOWER_REWARD_OFFER, {
			"player_index":i, "choices":_offers[i], "floor":_tm.get_current_floor(),
			"remaining":maxf(0.0,(_reward_deadline_ms-Time.get_ticks_msec())/1000.0)
		})

	func _on_floor_changed(floor_num: int, enemy_name: String) -> void:
		if not save: return
		_meta_rng.seed = _run_seed + floor_num * 104729
		var error := save.save_run({"players":_party,"tower_buffs_per_player":_buffs_per_player}, floor_num, _run_seed, _tower_stats)
		save_error = "" if error == OK else "第 %d 层存档失败，退出后只能尝试恢复上次保存的进度。" % floor_num
		super._on_floor_changed(floor_num, enemy_name)

	func _on_run_over(victory: bool) -> void:
		if not save or _run_over: return
		var error := save.finish(save.deaths + int(not victory))
		save_error = "" if error == OK else "结算存档失败，服务器上的旧进度可能仍然保留。"
		super._on_run_over(victory)

func start(players: Array, save: TowerCheckpoint, checkpoint: Dictionary, ai_difficulty := "normal") -> void:
	turns.limits = RoomTurns.normalize({"gesture":60,"action":60,"selection":45,"reaction":15,"reward":60})
	room_config = {"players":players, "tower_mode":save != null, "ai_difficulty":ai_difficulty}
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
		_game_manager.setup_game({"players":players,"allow_watch":true,"ai_difficulty":ai_difficulty})

func release_checkpoint() -> void:
	if tower_host:
		tower_host.save = null

func _broadcast(op: int, data: Dictionary, _peers: Array[int]) -> void:
	if op in [Op.TOWER_FLOOR_START, Op.TOWER_RUN_ENDED] and not tower_host.save_error.is_empty():
		data.save_error = tower_host.save_error
	if op != Op.STATE_HASH:
		packet.emit(op, data)

func _send_prompt() -> void:
	if turns.owner_id == 0:
		packet.emit(Op.DECISION, {"kind":turns.kind,"ticket":turns.ticket,"remaining":turns.remaining(),"args":turns.args,"actor":0})

func sync() -> void:
	packet.emit(Op.FULL_STATE_SYNC, build_full_frame())
	if turns.kind not in ["", "action"]:
		_send_prompt()
