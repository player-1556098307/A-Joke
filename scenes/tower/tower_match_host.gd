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
	_tm.name = "TowerMgr"
	_tm.set_auto_advance(false)
	_run_seed = checkpoint.get("run_seed", _meta_rng.randi())
	if not checkpoint.is_empty():
		_buffs_per_player = checkpoint.tower_buffs_per_player
		_tower_stats = checkpoint.stats
	_tm.set_seed(_run_seed)
	add_child(_tm)
	_tm.floor_changed.connect(_on_floor_changed)
	_tm.floor_cleared.connect(_on_floor_cleared)
	_tm.tower_victory.connect(_on_run_over.bind(true))
	_tm.tower_defeat.connect(_on_run_over.bind(false))
	# 一次性被动祝福（免死金牌/涅槃）触发 → 标记消耗（下次选祝福回池的依据）
	_tm.battle.tower_blessing_triggered.connect(_on_blessing_triggered)
	var party_lite: Array = []
	for p in _party:
		party_lite.append({"character": p["character"], "is_human": p["is_human"]})
	print("[TowerHost] %s 开局：party=%d 人" % [room_code, _party.size()])
	_tm.battle.game_over.connect(func(_winner,record): _tm.accumulate_totals(_tower_stats,record))
	_tm.start_tower(party_lite, checkpoint.get("floor", 1))


# ─────────────────────────────────────────────────────────────
# 楼层事件
# ─────────────────────────────────────────────────────────────

## TowerManager 每层 setup_game 完成后触发：注入队伍祝福与敌人强化，广播开局
func _on_floor_changed(floor_num: int, enemy_name: String) -> void:
	_inject_team_buffs()
	_apply_enemy_attack_bonus()
	_enemy_buffs = _roll_enemy_buffs()
	for entry in _enemy_buffs:
		var p := _tm.battle.get_player(entry.get("player_id", -1))
		if p != null:
			for b in entry.get("buffs", []):
				TowerBuffs.apply_buff(p, b)
	game_host.broadcast_tower_op(NetworkProtocol.SrvOp.TOWER_FLOOR_START,_floor_snapshot())
	print("[TowerHost] 第%d层开始 — %s" % [floor_num, enemy_name])


## 层胜利：广播 + 启动祝福选择流程（人类三选一 / AI 自动）
func _on_floor_cleared(floor_num: int, _enemy_name: String) -> void:
	_cleanup_consumed_buffs()
	game_host.broadcast_tower_op(NetworkProtocol.SrvOp.TOWER_FLOOR_CLEARED, {
		"floor": floor_num,
	})
	_reward_phase = true
	_offers.clear()
	_pending_humans.clear()
	_pending_picks.clear()
	var duration: int = game_host.turns.limits.reward
	_reward_deadline_ms = Time.get_ticks_msec() + duration * 1000
	for i in _party.size():
		var p := _tm.battle.get_player(i)
		if not _party[i].is_human or p.is_ai_controlled or p.control_mode == PlayerState.ControlMode.AUTO:
			_pending_picks[i] = _pick_one_reward()
			continue
		_pending_humans.append(i)
		_offers[i] = _pick_rewards()
		_send_offer(i)
	if _pending_humans.is_empty():
		_finalize_rewards()
	else:
		get_tree().create_timer(duration, true, false, true).timeout.connect(_on_pick_timeout.bind(floor_num), CONNECT_ONE_SHOT)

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
	var chosen: Dictionary = {}
	for candidate in _offers[player_index]:
		if candidate.id == selection.get("id"):
			chosen = candidate
			break
	if chosen.is_empty():
		return
	if chosen.get("unique", false) and chosen.id in _all_obtained_ids():
		_offers[player_index] = _pick_rewards()
		_send_offer(player_index)
		return
	_pending_humans.erase(player_index)
	_pending_picks[player_index] = chosen.duplicate(true)
	if _pending_humans.is_empty():
		_finalize_rewards()

func _on_pick_timeout(floor_num: int) -> void:
	if not _reward_phase or _tm.get_current_floor() != floor_num:
		return
	for i in _pending_humans.duplicate():
		var taken := _all_obtained_ids()
		var choices: Array = _offers[i].filter(func(b): return not b.get("unique",false) or b.id not in taken)
		_pending_picks[i] = choices.pick_random().duplicate(true) if not choices.is_empty() else _pick_one_reward()
	_pending_humans.clear()
	_finalize_rewards()


## 全员选定 → 广播权威结果（含AI自动选，只广播一次）→ 推进下一层
func _finalize_rewards() -> void:
	if not _reward_phase:
		return
	_reward_phase = false
	for i in _pending_picks:
		var buff: Dictionary = _pending_picks[i]
		if buff.is_empty():
			continue
		while _buffs_per_player.size() <= i:
			_buffs_per_player.append([])
		_buffs_per_player[i].append(buff)
		game_host.broadcast_tower_op(NetworkProtocol.SrvOp.TOWER_REWARD_PICKED, {
			"player_index": i, "buff": buff,
		})
	_pending_picks = {}
	_tm.start_next_floor()


func _broadcast_pick(player_index: int) -> void:
	var buff: Dictionary = _pending_picks.get(player_index, {})
	if buff.is_empty():
		return
	game_host.broadcast_tower_op(NetworkProtocol.SrvOp.TOWER_REWARD_PICKED, {
		"player_index": player_index, "buff": buff,
	})


## 通关 / 团灭：广播整局结束并销毁房间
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

func _reward_pool() -> Array[Dictionary]:
	var floor_num: int = _tm.get_current_floor()
	var allow_elite: bool = floor_num > 0 and floor_num < TowerManager.MAX_FLOORS and floor_num % 4 == 0
	var obtained := _all_obtained_ids()
	var pool: Array[Dictionary] = []
	for reward in TowerRewardUI.REWARD_POOL:
		if not allow_elite and reward.get("tier", "normal") != "normal":
			continue
		if reward.get("unique", false) and reward.get("id", "") in obtained:
			continue
		pool.append(reward)
	return pool


func _pick_rewards() -> Array:
	var pool := _reward_pool()
	var copy := pool.duplicate()
	for i in range(copy.size() - 1, 0, -1):
		var j := _meta_rng.randi_range(0, i)
		var tmp = copy[i]
		copy[i] = copy[j]
		copy[j] = tmp
	return copy.slice(0, min(3, copy.size()))


func _pick_one_reward() -> Dictionary:
	var choices := _pick_rewards()
	return choices[_meta_rng.randi_range(0, choices.size() - 1)].duplicate(true) if not choices.is_empty() else {}


func _all_obtained_ids() -> Array:
	var ids: Array = []
	for buffs in _buffs_per_player:
		if buffs is Array:
			for b in buffs:
				if b is Dictionary and b.has("id"):
					ids.append(b.get("id"))
	# 本轮已定（含AI自动选）也计入，防止 unique 祝福本轮重复出现
	for i in _pending_picks:
		var b: Dictionary = _pending_picks[i]
		if b is Dictionary and b.has("id"):
			ids.append(b.get("id"))
	return ids


## 换层前清理已消耗的一次性祝福（斩魂/回春用完即弃；免死金牌/涅槃触发后回池）
func _cleanup_consumed_buffs() -> void:
	TowerBuffs.clean_spent(_tm.battle._players,_buffs_per_player)

func _on_blessing_triggered(player_id: int, blessing_name: String) -> void:
	TowerBuffs.consume_passive(_buffs_per_player,player_id,blessing_name)
	if game_host:
		game_host.broadcast_tower_op(NetworkProtocol.SrvOp.ACTION_RESULT,{
			"type":"tower_blessing_triggered","player_id":player_id,"blessing_name":blessing_name})

func _inject_team_buffs() -> void:
	for p in _tm.battle.get_alive_players():
		if p.team_id==1 and p.player_id<_buffs_per_player.size():
			for b in _buffs_per_player[p.player_id]:
				TowerBuffs.apply_buff(p,b)


## 后期小怪攻击力强化（确定性，无随机）
func _apply_enemy_attack_bonus() -> void:
	var atk_bonus := _tm.get_small_enemy_attack_bonus(_tm.get_current_floor())
	if atk_bonus <= 0:
		return
	for p in _tm.battle.get_alive_players():
		if p.team_id != 2:
			continue
		p.damage_bonus_basic += atk_bonus


## 后期小怪自带祝福（cycle≥3 的小怪层随机 0-2 个），返回分配表供广播给客户端镜像
func _roll_enemy_buffs() -> Array:
	var floor_num: int = _tm.get_current_floor()
	if floor_num > 0 and floor_num <= TowerManager.MAX_FLOORS and floor_num % 4 == 0:
		return []
	var cycle := ceili(float(floor_num) / 4.0)
	if cycle < 3:
		return []
	var normal_pool: Array = []
	for reward in TowerRewardUI.REWARD_POOL:
		if reward.get("tier", "normal") != "normal":
			continue
		if reward.get("id", "") in ["soul_slash", "spring", "immortal_medal"]:
			continue
		normal_pool.append(reward)
	if normal_pool.is_empty():
		return []
	var out: Array = []
	for p in _tm.battle.get_alive_players():
		if p.team_id != 2:
			continue
		var count := _meta_rng.randi_range(0, 2)
		var pool_copy := normal_pool.duplicate(true)
		for i in range(pool_copy.size() - 1, 0, -1):
			var j := _meta_rng.randi_range(0, i)
			var tmp = pool_copy[i]
			pool_copy[i] = pool_copy[j]
			pool_copy[j] = tmp
		out.append({
			"player_id": p.player_id,
			"buffs": pool_copy.slice(0, min(count, pool_copy.size())),
		})
	return out
