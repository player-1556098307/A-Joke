class_name TowerMatchHost
extends Node
## 服务器权威的塔模式整局控制器（仅运行在专用服务器上）。
## 持有 TowerManager 逐层推进；战斗内阶段仍由服务器端 GameManager 权威驱动，
## NetworkGameHost 负责把对局状态广播给客户端；本节点负责塔元状态：
## 楼层推进、祝福三选一编排（人类 RPC 提交 / AI 自动选）、敌人强化、整局结束。
## 事件流：
##   start_run → floor_changed → TOWER_FLOOR_START 广播
##   层胜 → floor_cleared → TOWER_FLOOR_CLEARED 广播 → 逐人 TOWER_REWARD_OFFER
##   全员选定 → TOWER_REWARD_PICKED 广播 ×N → start_next_floor（下一层）
##   通关/团灭 → TOWER_RUN_ENDED 广播 → finish_run（销毁房间）

const TowerBuffs := preload("res://scenes/tower/tower_buffs.gd")

var game_host: NetworkGameHost
var room_code: String = ""

var _tm: TowerManager
var _party: Array = []            # [{character: CharacterData, is_human: bool, peer_id: int}]
var _buffs_per_player: Array = [] # 与 _party 平行：每角色持久化祝福列表
var _meta_rng := RandomNumberGenerator.new()  # 奖励/敌人强化专用（不影响 TowerManager 的镜像随机流）
var _run_seed: int = 0
var _enemy_buffs: Array = []
var _reward_phase := false
var _offers := {}
var _reward_deadline_ms := 0
var _pending_humans: Array = []   # 待提交选择的 party 索引
var _pending_picks: Dictionary = {}  # party 索引 -> 祝福
var _run_over := false
var _tower_stats := {}


func _ready() -> void:
	_meta_rng.randomize()


## 由 RoomManager 在开局时调用
func setup(host: NetworkGameHost, p_room_code: String, config: Dictionary) -> void:
	game_host = host
	room_code = p_room_code
	for pc in config.get("players", []):
		_party.append({
			"character": pc.get("character", null),
			"is_human": pc.get("is_human", false),
			"peer_id": pc.get("peer_id", -1),
		})
	_buffs_per_player.resize(_party.size())
	for i in _party.size():
		_buffs_per_player[i] = []
	game_host.tower_reward_pick_received.connect(_on_reward_pick)
	game_host.player_rejoined.connect(_on_player_rejoined)


## 断线重连：给重回的玩家补发塔元状态快照（+ 若处于奖励期则重发选项）
func _on_player_rejoined(peer_id: int, player_index: int) -> void:
	if _tm == null or not _tm.is_running():
		return
	_party[player_index]["peer_id"] = peer_id
	game_host.rpc_id(peer_id, "server_broadcast", NetworkProtocol.SrvOp.TOWER_RUN_SYNC, _floor_snapshot())
	if _reward_phase and player_index in _pending_humans:
		_send_offer(player_index)
	print("[TowerHost] 玩家 %d 重连（player_index=%d）" % [peer_id, player_index])


## 开层和重连使用同一份楼层状态。实战中的生命、能量和技能另由战斗快照覆盖。
func _floor_snapshot() -> Dictionary:
	return {"floor":_tm.get_current_floor(), "enemy_name":_tm.get_current_enemy_name(),
		"seed":_run_seed, "enemy_buffs":_enemy_buffs, "buffs_per_player":_buffs_per_player,
		"choosing_rewards":_reward_phase}

func start_run(checkpoint: Dictionary = {}) -> void:
	_tm = TowerManager.new()
	_tm.battle = game_host._game_manager
	_tm.config_overrides.ai_difficulty = game_host.room_config.get("ai_difficulty","normal")
	_tm.name = "TowerMgr"
	_tm.set_auto_advance(false)
	_run_seed = checkpoint.get("run_seed", _meta_rng.randi())
	if not checkpoint.is_empty():
		_buffs_per_player = checkpoint.tower_buffs_per_player.duplicate(true)
		_tower_stats = checkpoint.stats.duplicate(true)
	_tm.set_seed(_run_seed)
	add_child(_tm)
	_tm.floor_changed.connect(_on_floor_changed)
	_tm.floor_cleared.connect(_on_floor_cleared)
	_tm.tower_victory.connect(_on_run_over.bind(true))
	_tm.tower_defeat.connect(_on_run_over.bind(false))
	# 一次性被动祝福（免死金牌/涅槃）触发 → 标记消耗（下次选祝福回池的依据）
	_tm.battle.tower_blessing_triggered.connect(_on_blessing_triggered)
	_tm.battle.backtrack_performed.connect(_on_backtrack)
	var party_lite: Array = []
	for p in _party:
		party_lite.append({"character": p["character"], "is_human": p["is_human"]})
	print("[TowerHost] %s 开局：party=%d 人" % [room_code, _party.size()])
	_tm.start_tower(party_lite,checkpoint.get("floor",1),_tower_stats)


# ─────────────────────────────────────────────────────────────
# 楼层事件
# ─────────────────────────────────────────────────────────────

## TowerManager 每层 setup_game 完成后触发：注入队伍祝福与敌人强化，广播开局
func _on_floor_changed(floor_num: int, enemy_name: String) -> void:
	_enemy_buffs = TowerRewards.enemy_rolls(floor_num,_tm.battle.get_alive_players(),_meta_rng)
	TowerBuffs.apply_floor(_tm,_buffs_per_player,_enemy_buffs)
	game_host.broadcast_tower_op(NetworkProtocol.SrvOp.TOWER_FLOOR_START,_floor_snapshot())
	print("[TowerHost] 第%d层开始 — %s" % [floor_num, enemy_name])


## 层胜利：广播 + 启动祝福选择流程（人类三选一 / AI 自动）
func _on_floor_cleared(floor_num: int, _enemy_name: String) -> void:
	if _run_over or _reward_phase or floor_num != _tm.get_current_floor():
		return
	_cleanup_consumed_buffs()
	game_host.broadcast_tower_op(NetworkProtocol.SrvOp.TOWER_FLOOR_CLEARED,{"floor":floor_num})
	_reward_phase = true
	_offers.clear()
	_pending_humans.clear()
	_pending_picks.clear()
	var duration: int = game_host.turns.limits.reward
	_reward_deadline_ms = Time.get_ticks_msec()+duration*1000
	for i in _party.size():
		var p := _tm.battle.get_player(i)
		if not _party[i].is_human or p.is_ai_controlled or p.control_mode == PlayerState.ControlMode.AUTO:
			_confirm_pick(i,_pick_one_reward())
		else:
			_pending_humans.append(i)
			_offers[i] = _pick_rewards()
	if _pending_humans.is_empty():
		_finalize_rewards()
		return
	# 发出第一个窗口前建立整队候选，允许在信号栈内立即确认。
	_schedule_pick_timeout(floor_num, duration)
	for i in _pending_humans.duplicate():
		_send_offer(i)

func _send_offer(i: int) -> void:
	var peer: int = _party[i].peer_id
	if peer not in multiplayer.get_peers():
		return
	game_host.rpc_id(peer, "server_broadcast", NetworkProtocol.SrvOp.TOWER_REWARD_OFFER, {
		"player_index":i, "char_name":_party[i].character.character_name, "choices":_offers[i],
		"floor":_tm.get_current_floor(), "remaining":maxf(0.0, (_reward_deadline_ms - Time.get_ticks_msec()) / 1000.0)
	})

## 客户端只决定选项。祝福属性和可选范围始终使用本次实际发出的内容。
func _on_reward_pick(player_index: int, selection: Dictionary) -> void:
	if not _reward_phase or player_index not in _pending_humans:
		return
	var level := _tm.get_current_floor()
	if selection.get("floor",level) != level:
		return
	if Time.get_ticks_msec() >= _reward_deadline_ms:
		_on_pick_timeout(level)
		return
	if not selection.get("id") is String:
		return
	var chosen := TowerRewards.lookup(selection.id,_offers[player_index])
	if chosen.is_empty():
		return
	if not TowerRewards.available(chosen,_all_obtained_ids()):
		_offers[player_index] = _pick_rewards()
		_send_offer(player_index)
		return
	_confirm_pick(player_index,chosen)
	if _pending_humans.is_empty():
		_finalize_rewards()

func _schedule_pick_timeout(floor_num: int, seconds: float) -> void:
	get_tree().create_timer(seconds,true,false,true).timeout.connect(_on_pick_timeout.bind(floor_num),CONNECT_ONE_SHOT)

func _on_pick_timeout(floor_num: int) -> void:
	if not _reward_phase or _tm.get_current_floor() != floor_num:
		return
	var remaining := _reward_deadline_ms - Time.get_ticks_msec()
	if remaining > 0:
		_schedule_pick_timeout(floor_num, remaining / 1000.0)
		return
	for i in _pending_humans.duplicate():
		var taken := _all_obtained_ids()
		var choices: Array = _offers[i].filter(func(b): return TowerRewards.available(b,taken))
		# 超时沿用全局随机流，AI 抽取沿用本挑战的随机流。
		_confirm_pick(i,choices.pick_random() if not choices.is_empty() else _pick_one_reward())
	_finalize_rewards()

func _confirm_pick(seat: int, reward: Dictionary) -> void:
	if _pending_picks.has(seat):
		return
	_pending_humans.erase(seat)
	_pending_picks[seat] = reward.duplicate(true)

func _finalize_rewards() -> void:
	if not _reward_phase or not _pending_humans.is_empty() or _pending_picks.size() != _party.size():
		return
	_reward_phase = false
	for i in _pending_picks:
		var buff: Dictionary = _pending_picks[i]
		if buff.is_empty():
			continue
		TowerRewards.grant(_buffs_per_player,i,buff)
		game_host.broadcast_tower_op(NetworkProtocol.SrvOp.TOWER_REWARD_PICKED,{"player_index":i,"buff":buff})
	_pending_picks.clear()
	_tm.start_next_floor()
func _on_run_over(victory: bool) -> void:
	if _run_over:
		return
	_run_over = true
	game_host.broadcast_tower_op(NetworkProtocol.SrvOp.TOWER_RUN_ENDED, {
		"victory": victory, "floor": _tm.get_current_floor(), "stats":_tower_stats,
	})
	print("[TowerHost] %s 整局结束 victory=%s floor=%d" % [room_code, victory, _tm.get_current_floor()])
	game_host.finish_run()


# ─────────────────────────────────────────────────────────────
# 祝福池 / 注入（服务器权威）
# ─────────────────────────────────────────────────────────────

func _pick_rewards() -> Array[Dictionary]:
	return TowerRewards.draw(_meta_rng,3,TowerRewards.elite_allowed(_tm.get_current_floor()),_all_obtained_ids())

func _pick_one_reward() -> Dictionary:
	var choices := _pick_rewards()
	return choices[_meta_rng.randi_range(0,choices.size()-1)] if not choices.is_empty() else {}

func _all_obtained_ids() -> Array:
	return TowerRewards.collected(_buffs_per_player,_pending_picks)

func _cleanup_consumed_buffs() -> void:
	TowerBuffs.clean_spent(_tm.battle._players,_buffs_per_player)

func _on_backtrack(_pid: int, _round: int) -> void:
	TowerBuffs.restore_passives(_tm.battle._players,_buffs_per_player)

func _on_blessing_triggered(player_id: int, blessing_name: String) -> void:
	TowerBuffs.consume_passive(_buffs_per_player,player_id,blessing_name)
	if game_host:
		game_host.broadcast_tower_op(NetworkProtocol.SrvOp.ACTION_RESULT,{
			"type":"tower_blessing_triggered","player_id":player_id,"blessing_name":blessing_name})
