## HGWGameManager — 冬木战棋：御主+从者双单位战棋主状态机
## 覆盖替换旧 HGW 大逃杀规则（封印/缩圈/沙漠雪地已移除）。
## 规则见 .md/冬木战棋玩法设计_v1.0.md
class_name HGWGameManager
extends Node

enum Phase { SETUP, MOVE, ACTION, GAME_OVER }
enum CSKind { FORTUNE_WON, RECALL, MANA_SUPPLY }
enum UnitKind { MASTER, SERVANT }

const MAX_NIGHTS := 7
const MASTER_HP := 4
const MASTER_MOVE := 3
const CHURCH_ZONE := 3          # 教会中立区半径
const CHURCH_REST_EVERY := 3    # 驻留第 3 夜歇一夜
const BASIC_ATTACK_DAMAGE := 2  # 普攻伤害（2026-09-01 节奏重构：1→2）
const BASE_MANA_INCOME := 2     # 每回合基础魔力收入（御主存活时）

# ── Signals（UI）─────────────────────────────────────────────────────────────
signal phase_changed(phase: Phase)
signal night_started(night: int)
signal unit_moved(player_id: int, kind: int, from_q: int, from_r: int, to_q: int, to_r: int)
signal mana_changed(player_id: int, amount: int)
signal action_required(player_id: int)
signal move_required(player_id: int)
signal rps_needed(atk_pid: int, atk_kind: int, def_pid: int, def_kind: int)
signal self_skill_used(pid: int, skill: Dictionary)
signal rps_resolved(atk_pid: int, def_pid: int, hit: bool)
signal combat_resolved(log: Dictionary)
signal command_spell_used(pid: int, kind: int)
signal player_eliminated(pid: int, reason: String)
signal vessel_spawned(pos: Vector2i)
signal vessel_picked(pid: int)
signal vessel_dropped(pos: Vector2i)
signal log_message(text: String, color: int)
signal game_over(winner_id: int, reason: String)

# ── 单位/玩家 ────────────────────────────────────────────────────────────────
class GWUnit:
	var owner_id: int = -1
	var kind: int = UnitKind.MASTER
	var q: int = 0
	var r: int = 0
	var max_hp: float = 4.0
	var hp: float = 4.0
	var move: int = 3
	var atk_range: int = 1
	var moved := false
	var paralyzed := 0       # 剩余不可行动回合
	# 从者字段
	var char_id := ""
	var char_name := ""
	var char_class := ""
	var kit := {}
	var revealed := false
	var clone := 0
	var shield := false       # 无限盾（一次性）
	var invincible := 0       # 无敌回合
	var counter_ready := false
	var bell := 0
	var empower := 0
	var mark := Vector2i(9999, 9999)
	var skill_uses := {}  # 技能名 -> 剩余次数（每场独立，不污染 kit 常量表）

	func is_servant() -> bool:
		return kind == UnitKind.SERVANT

class GWPlayer:
	var player_id: int = -1
	var player_name := ""
	var is_human := false
	var mana := 2
	var command_spells := 3
	var cs_used_this_night := false
	var fortune_won := false
	var acted := false
	var master: GWUnit
	var servant: GWUnit
	var alive := true
	var claimed_landmark := Vector2i(9999, 9999)
	var church_stay := 0

# ── 状态 ─────────────────────────────────────────────────────────────────────
var _players: Array[GWPlayer] = []
var _turn_order: Array[int] = []
var _turn_index := 0
var _night := 1
var _current_phase: Phase = Phase.SETUP
var _map_cells: Dictionary = {}
var _map_radius := 8
var _church_pos := Vector2i(9999, 9999)
var _rng := RandomNumberGenerator.new()
var _ai := HGWAIController.new()

var _vessel := {"state": "hidden", "pos": Vector2i(9999, 9999), "carrier": -1}
var _church_pool := 0            # 出局者沉淀的令咒
var _landmark_claims := {}       # pos(Vector2i) -> owner_id
var _night_reveal := false       # 侦察：本夜潜行失效
var _pending_attack := {}        # 攻门上下文
var _rps_a := -1
var _rps_d := -1
var _vessel_night := 7           # 小圣杯现世夜（按人数：4~7）
var _eliminated_count := 0       # 出局玩家数（首次出局提前触发终局）

# ═══════════════════════════════════════════════════════════════════════════
# 初始化

func setup(config: Dictionary) -> void:
	_current_phase = Phase.SETUP
	var seed_val: int = config.get("seed", randi() % 99999 + 1)
	var num_players: int = config.get("num_players", config.get("players", []).size())
	_rng.seed = seed_val
	_vessel_night = clampi(1 + num_players, 3, 6)
	_eliminated_count = 0

	# 地图：固定地图（如「冬木市」）或按人数随机生成
	var map_id: String = config.get("map", "fuyuki")
	var map_def: Dictionary = HGWMaps.by_id(map_id)
	var radius: int = int(map_def.get("radius", 0)) if not map_def.is_empty() else 0
	if radius <= 0:
		radius = HGWMapGenerator.PLAYERS_TO_RADIUS.get(num_players, 8)
	var map_seed := seed_val
	if not map_def.is_empty() and map_def.get("fixed", false):
		map_seed = int(map_def.get("seed", seed_val))
	var gen := HGWMapGenerator.new(radius, map_seed, num_players)
	gen.generate()
	if not map_def.is_empty() and map_def.get("fixed", false):
		gen.apply_preset(map_id)
	# 对局 RNG（猜拳/随机位移）始终用对局 seed，与地图 seed 分离
	_rng.seed = hash("hgw-run-%d" % seed_val)
	_map_cells = gen.cells
	_map_radius = gen.game_radius
	_church_pos = gen.church_pos

	var pcs: Array = config.get("players", [])
	for i in range(pcs.size()):
		var pc: Dictionary = pcs[i]
		var p := GWPlayer.new()
		p.player_id = i
		p.player_name = pc.get("name", "P%d" % i)
		p.is_human = pc.get("is_human", false)
		var kit: Dictionary = GrailWarKits.kit_for_character(pc.get("character"))
		p.servant = _make_servant(i, kit)
		p.master = _make_master(i)
		p.mana = int(kit.get("mana_start", 2)) + int(kit.get("passive", {}).get("mana_start_bonus", 0))
		# 后手补偿：末位行动的玩家开局 +1 魔力，抵消先手攻击轮差
		if i == pcs.size() - 1 and pcs.size() > 1:
			p.mana += 1
		_players.append(p)

	# 出生点：御主在 spawn，从者在附近空格
	var gen_spawns: Array = gen.spawns
	for i in range(_players.size()):
		var p := _players[i]
		var sp: Vector2i = gen_spawns[i] if i < gen_spawns.size() else Vector2i(0, i)
		p.master.q = sp.x
		p.master.r = sp.y
		var sq := _nearest_free_cell(sp, 3, i)
		p.servant.q = sq.x
		p.servant.r = sq.y

	_turn_order.clear()
	for p in _players:
		_turn_order.append(p.player_id)
	_turn_index = 0
	_night = 1
	log_message.emit("第 1 夜 · 圣杯战争开始", 2)
	night_started.emit(_night)
	start_player_turn()

func _make_servant(pid: int, kit: Dictionary) -> GWUnit:
	var u := GWUnit.new()
	u.owner_id = pid
	u.kind = UnitKind.SERVANT
	u.char_id = kit.get("id", "")
	u.char_name = kit.get("name", "？？？")
	u.char_class = kit.get("char_class", "Saber")
	u.kit = kit
	u.max_hp = float(kit.get("servant_hp", 6))
	u.hp = u.max_hp
	u.move = int(kit.get("move", 3))
	u.atk_range = int(kit.get("range", 1))
	return u

func _make_master(pid: int) -> GWUnit:
	var u := GWUnit.new()
	u.owner_id = pid
	u.kind = UnitKind.MASTER
	u.max_hp = MASTER_HP
	u.hp = MASTER_HP
	u.move = MASTER_MOVE
	return u

# ═══════════════════════════════════════════════════════════════════════════
# 回合流转

func start_player_turn() -> void:
	while _turn_index < _turn_order.size() and not get_player(_turn_order[_turn_index]).alive:
		_turn_index += 1
	if _turn_index >= _turn_order.size():
		_turn_index = 0
	var p := get_current_player()
	if p == null or not p.alive:
		return
	p.acted = false
	p.cs_used_this_night = false
	for u in [p.master, p.servant]:
		u.moved = false
		if u.paralyzed > 0:
			u.paralyzed -= 1
	_check_spell_inheritance(p)
	# 魔力收入：基础 2（御主在场），龙脉 +1/单位，教会驻留 +1（隔 2 夜歇 1 夜）
	if p.master.hp > 0:
		p.mana += BASE_MANA_INCOME
	for u in [p.master, p.servant]:
		var c = _cell_at(Vector2i(u.q, u.r))
		if c != null and c.is_leyline:
			p.mana += 1
	if _on_church(p.master):
		p.church_stay += 1
		if (p.church_stay - 1) % CHURCH_REST_EVERY != CHURCH_REST_EVERY - 1:
			p.mana += 1
	mana_changed.emit(p.player_id, p.mana)
	_enter_phase(Phase.MOVE)
	move_required.emit(p.player_id)
	if not p.is_human:
		get_tree().create_timer(0.5).timeout.connect(func(): _ai.move_phase(self, p.player_id), CONNECT_ONE_SHOT)

func end_move_phase(pid: int) -> void:
	if _current_phase != Phase.MOVE or pid != get_current_player_id():
		return
	_enter_phase(Phase.ACTION)
	action_required.emit(pid)
	var p := get_player(pid)
	if p != null and not p.is_human:
		get_tree().create_timer(0.5).timeout.connect(func(): _ai.action_phase(self, pid), CONNECT_ONE_SHOT)

func end_player_turn() -> void:
	var p := get_current_player()
	if p != null and p.alive:
		_end_of_turn_income(p)
	_turn_index += 1
	while _turn_index < _turn_order.size() and not get_player(_turn_order[_turn_index]).alive:
		_turn_index += 1
	if _turn_index >= _turn_order.size():
		_turn_index = 0
		_night += 1
		log_message.emit("第 %d 夜" % _night, 0)
		night_started.emit(_night)
		_night_reveal = false
		_check_vessel_spawn()
		# 硬性收尾：超出期限仍无胜者 → 按（御主×2 + 从者×0.5 + 携杯加成）裁定
		if _current_phase != Phase.GAME_OVER and _night > MAX_NIGHTS + 3:
			var best_pid := -1
			var best_score := -1.0
			for q in get_alive_players():
				var score: float = q.master.hp * 2.0 + q.servant.hp * 0.5
				if _vessel.get("state") == "carried" and _vessel.get("carrier") == q.player_id:
					score += 2.0
				if score > best_score:
					best_score = score
					best_pid = q.player_id
			log_message.emit("战争延宕过久，圣杯按残存力量裁定胜者", 2)
			_end_game(best_pid, "night_limit")
			return
	start_player_turn()

func _end_of_turn_income(p: GWPlayer) -> void:
	# 驻留龙脉/柳洞寺：回合结束 +1
	for u in [p.master, p.servant]:
		var c = _cell_at(Vector2i(u.q, u.r))
		if c != null and c.is_leyline:
			p.mana += 1
	mana_changed.emit(p.player_id, p.mana)

func _enter_phase(phase: Phase) -> void:
	_current_phase = phase
	phase_changed.emit(phase)

# ═══════════════════════════════════════════════════════════════════════════
# 移动

func get_reachable_cells(unit: GWUnit) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var start := Vector2i(unit.q, unit.r)
	var max_d := unit.move
	var carrier: bool = _vessel.get("state") == "carried" and _vessel.get("carrier") == unit.owner_id and unit.kind == UnitKind.MASTER
	if carrier:
		max_d = max(1, max_d - 1)
	if unit.paralyzed > 0:
		return result
	var visited := {start: 0}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_front()
		var d: int = visited[cur]
		if d >= max_d:
			continue
		for nb: Vector2i in HGWMapGenerator.hex_neighbors(cur.x, cur.y):
			if visited.has(nb) or not _map_cells.has(nb):
				continue
			var c = _map_cells[nb]
			if c.is_void or c.terrain == HGWMapGenerator.Terrain.MOUNTAIN:
				continue
			if _unit_at(nb.x, nb.y) != null:
				continue
			visited[nb] = d + 1
			queue.append(nb)
			result.append(nb)
	return result

func submit_move(pid: int, kind: int, to_q: int, to_r: int) -> bool:
	if _current_phase != Phase.MOVE:
		return false
	var p := get_player(pid)
	if p == null or pid != get_current_player_id():
		return false
	var u := p.master if kind == UnitKind.MASTER else p.servant
	if u.moved or u.paralyzed > 0:
		return false
	var from := Vector2i(u.q, u.r)
	var to := Vector2i(to_q, to_r)
	if not get_reachable_cells(u).has(to):
		return false
	u.q = to.x
	u.r = to.y
	u.moved = true
	unit_moved.emit(pid, kind, from.x, from.y, to.x, to.y)
	_check_vessel_pickup(p)
	# 御主携小圣杯抵达台座 → 胜利
	if _vessel.get("state") == "carried" and _vessel.get("carrier") == pid and kind == UnitKind.MASTER and to == Vector2i(0, 0):
		_end_game(pid, "grail_reach")
	return true

# ═══════════════════════════════════════════════════════════════════════════
# 行动（每回合一个）

func submit_attack(pid: int, skill_idx: int, target_pid: int, target_kind: int) -> bool:
	if _current_phase != Phase.ACTION:
		return false
	var p := get_player(pid)
	if p == null or pid != get_current_player_id() or p.acted:
		return false
	var atk := p.servant
	if atk.paralyzed > 0 or atk.hp <= 0:
		return false
	if target_pid==pid or target_kind not in [UnitKind.MASTER,UnitKind.SERVANT] or skill_idx < -1:
		return false
	var def_p := get_player(target_pid)
	if def_p == null or not def_p.alive:
		return false
	var def_u := def_p.master if target_kind == UnitKind.MASTER else def_p.servant
	if def_u.hp <= 0:
		return false
	# 教会中立区（停战区）：攻方 3 格内不可发起；目标在区内亦受庇护
	# —— 但携带小圣杯的御主不受庇护（圣杯暴露于神前，护送即暴露）
	if _dist_to_church(Vector2i(atk.q, atk.r)) <= CHURCH_ZONE:
		log_message.emit("教会中立区内不可发起攻击", 1)
		return false
	var def_carries: bool = def_u.kind == UnitKind.MASTER and _vessel.get("state") == "carried" and _vessel.get("carrier") == def_u.owner_id
	if not def_carries and _dist_to_church(Vector2i(def_u.q, def_u.r)) <= CHURCH_ZONE:
		log_message.emit("目标处于教会中立区庇护下", 1)
		return false
	# 御主驻留教会不可被选为目标
	if def_u.kind == UnitKind.MASTER and _on_church(def_u):
		log_message.emit("目标在教会庇护下", 1)
		return false
	# 潜行目标只能近身（贴脸 1 格）攻击
	var dist := HGWMapGenerator.hex_distance(atk.q, atk.r, def_u.q, def_u.r)
	if _is_stealthed(def_u) and dist > 1:
		log_message.emit("目标隐匿于树丛，无法锁定", 1)
		return false
	# 射程
	var skills := _attack_skills(p)
	var skill: Dictionary
	if skill_idx < 0:
		skill = {"name": "普攻", "cost": 0, "range": atk.atk_range, "damage": BASIC_ATTACK_DAMAGE}
	else:
		if skill_idx >= skills.size():
			return false
		skill = skills[skill_idx]
	var rng_range: int = int(skill.get("range", atk.atk_range))
	if _on_highland(atk):
		rng_range += 1
	if dist > rng_range:
		return false
	var cost := int(skill.get("cost", 1))
	if p.mana < cost:
		return false
	p.mana -= cost
	mana_changed.emit(pid, p.mana)
	p.acted = true
	if not atk.revealed and skill_idx >= 0:
		atk.revealed = true
	_pending_attack = {
		"atk_pid": pid, "atk": atk, "def_pid": target_pid, "def": def_u,
		"skill": skill,
	}
	_setup_rps()
	return true

func _setup_rps() -> void:
	_rps_a = -1
	_rps_d = -1
	var atk_pid: int = _pending_attack.get("atk_pid", -1)
	var def_pid: int = _pending_attack.get("def_pid", -1)
	var atk_kind: int = (_pending_attack.get("atk", null) as GWUnit).kind if _pending_attack.has("atk") else 0
	var def_kind: int = (_pending_attack.get("def", null) as GWUnit).kind if _pending_attack.has("def") else 0
	rps_needed.emit(atk_pid, atk_kind, def_pid, def_kind)
	var atk_p := get_player(atk_pid)
	var def_p := get_player(def_pid)
	var pending := _pending_attack
	if atk_p and not atk_p.is_human:
		get_tree().create_timer(0.7).timeout.connect(func():
			if is_same(pending,_pending_attack): submit_attack_rps(_rng.randi_range(0, 2)), CONNECT_ONE_SHOT)
	if def_p and not def_p.is_human:
		get_tree().create_timer(0.9).timeout.connect(func():
			if is_same(pending,_pending_attack): submit_defend_rps(_rng.randi_range(0, 2)), CONNECT_ONE_SHOT)

func submit_attack_rps(gesture: int) -> void:
	if _pending_attack.is_empty() or _rps_a>=0 or gesture not in [0,1,2]:
		return
	_rps_a = gesture
	_try_resolve_rps()

func submit_defend_rps(gesture: int) -> void:
	if _pending_attack.is_empty() or _rps_d>=0 or gesture not in [0,1,2]:
		return
	_rps_d = gesture
	_try_resolve_rps()

func _try_resolve_rps() -> void:
	if _rps_a < 0 or _rps_d < 0:
		return
	var atk: GWUnit = _pending_attack.get("atk")
	var def: GWUnit = _pending_attack.get("def")
	var atk_pid: int = _pending_attack.get("atk_pid")
	var def_pid: int = _pending_attack.get("def_pid")
	var hit := attack_hits(_rps_a,_rps_d)
	# 同手势 = 交锋擦伤：命中但伤害减半（攻方无事发生的概率 1/3 → 1/3）
	var graze := not hit and _rps_a == _rps_d
	# 令咒·必胜之证：双方任一宣言之御主强制己方胜
	var atk_p := get_player(atk_pid)
	var def_p := get_player(def_pid)
	if atk_p != null and atk_p.fortune_won:
		hit = true
		graze = false
		atk_p.fortune_won = false
	elif def_p != null and def_p.fortune_won:
		hit = false
		graze = false
		def_p.fortune_won = false
	rps_resolved.emit(atk_pid, def_pid, hit)
	_resolve_attack(atk, def, hit, graze)

func _resolve_attack(atk: GWUnit, def: GWUnit, hit: bool, graze := false) -> void:
	var skill: Dictionary = _pending_attack.get("skill", {})
	var atk_p := get_player(atk.owner_id)
	var def_p := get_player(def.owner_id)
	var log := {"atk_pid": atk.owner_id, "atk_kind": atk.kind, "def_pid": def.owner_id, "def_kind": def.kind, "skill_name": skill.get("name", "普攻"), "damage": 0, "hit": hit}
	if hit or graze:
		var dmg := int(skill.get("damage", 1))
		if graze:
			dmg = maxi(1, dmg / 2)
			log["graze"] = true
		# 相性
		if def.is_servant():
			dmg += GrailWarKits.affinity_bonus(atk.char_class, def.char_class)
		# 强化（须佐能乎）
		if atk.empower > 0:
			dmg += atk.empower
			atk.empower = 0
		# 阵地结界：防御方御主占领的地标 2 格内 -1
		if def_p != null and def_p.claimed_landmark != Vector2i(9999, 9999):
			if HGWMapGenerator.hex_distance(def.q, def.r, def_p.claimed_landmark.x, def_p.claimed_landmark.y) <= 2:
				dmg -= 1
		dmg = max(0, dmg)
		# 无敌
		if def.invincible > 0:
			dmg = 0
			log["negated"] = "invincible"
		# 招架（柱间）：无效 + 反 1 伤
		if def.counter_ready and dmg > 0:
			def.counter_ready = false
			dmg = 0
			atk.hp = max(0.0, atk.hp - 1)
			log["parried"] = true
			if atk.hp <= 0:
				_kill_unit(atk)
		# 吸收链：分身 → 无限盾 → HP
		if dmg > 0:
			if def.clone > 0:
				def.clone -= 1
				dmg = 0
				log["clone_broken"] = true
			elif def.shield:
				def.shield = false
				dmg = 0
				log["shield_broken"] = true
		if dmg > 0:
			def.hp = max(0.0, def.hp - float(dmg))
		log["damage"] = dmg
		# 命中附带效果
		if def.hp > 0 or dmg > 0:
			_apply_on_hit_effects(atk, def, skill)
		# 携带者被命中掉落小圣杯
		if _vessel.get("state") == "carried" and _vessel.get("carrier") == def.owner_id and def.kind == UnitKind.MASTER:
			_vessel = {"state": "on_ground", "pos": Vector2i(def.q, def.r), "carrier": -1}
			vessel_dropped.emit(Vector2i(def.q, def.r))
			log_message.emit("小圣杯跌落！", 2)
		if def.hp <= 0:
			_kill_unit(def)
	else:
		log["miss"] = true
	_pending_attack = {}
	combat_resolved.emit(log)
	if _current_phase != Phase.GAME_OVER:
		end_player_turn()

func _apply_on_hit_effects(atk: GWUnit, def: GWUnit, skill: Dictionary) -> void:
	if skill.has("knockback"):
		_push_unit(def, atk)
	if skill.has("bell"):
		atk.bell = mini(atk.bell + int(skill.get("bell", 1)), 3)
	if skill.has("mark"):
		atk.mark = Vector2i(def.q, def.r)
	if skill.has("paralyze"):
		def.paralyzed += int(skill.get("paralyze", 1))
	if def.is_servant():
		def.revealed = true
	# 攻击落在敌方自家阵地上 → 击破其结界
	var def_p := get_player(def.owner_id)
	if def_p != null and def_p.claimed_landmark == Vector2i(def.q, def.r):
		def_p.claimed_landmark = Vector2i(9999, 9999)
		log_message.emit("%s 的阵地结界被击破" % def_p.player_name, 1)

func _push_unit(def: GWUnit, atk: GWUnit) -> void:
	var dx: int = signi(def.q - atk.q)
	var dr: int = signi(def.r - atk.r)
	var offsets: Array[Vector2i] = [Vector2i(dx, dr), Vector2i(dx, 0), Vector2i(0, dr)]
	for offset: Vector2i in offsets:
		if offset == Vector2i.ZERO:
			continue
		var to: Vector2i = Vector2i(def.q, def.r) + offset
		var c = _map_cells.get(to)
		if c != null and not c.is_void and c.terrain != HGWMapGenerator.Terrain.MOUNTAIN and _unit_at(to.x, to.y) == null:
			var from := Vector2i(def.q, def.r)
			def.q = to.x
			def.r = to.y
			unit_moved.emit(def.owner_id, def.kind, from.x, from.y, to.x, to.y)
			return

## 战棋的手势编号为石头 0、布 1、剪刀 2。平手由后续擦伤分支处理。
static func attack_hits(attack: int, defense: int) -> bool:
	return posmod(attack-defense,3)==1

func self_skill_issue(p: GWPlayer, skill: Dictionary) -> String:
	var sv := p.servant
	if sv.paralyzed or sv.hp<=0:
		return "从者无法行动"
	if p.mana < int(skill.get("cost",0)):
		return "魔力不足"
	if skill.has("parry") and sv.bell<int(skill.get("needs_bell",1)):
		return "钟不足"
	if skill.has("infinite_shield") and sv.shield:
		return "已持有圣盾"
	if skill.has("limited") and sv.skill_uses.get(skill.name,0)>=skill.limited:
		return "本场次数已用完"
	if skill.has("teleport") and _free_cells_near(Vector2i(sv.q,sv.r),skill.teleport).is_empty():
		return "周围没有空位"
	return ""

func submit_self_skill(pid: int, skill_idx: int) -> bool:
	if _current_phase != Phase.ACTION:
		return false
	var p := get_player(pid)
	if p == null or pid != get_current_player_id() or p.acted:
		return false
	var sv := p.servant
	if sv.paralyzed > 0:
		return false
	var self_skills := _self_skills(p)
	if skill_idx < 0 or skill_idx >= self_skills.size():
		return false
	var skill: Dictionary = self_skills[skill_idx]
	if not self_skill_issue(p,skill).is_empty():
		return false
	p.mana -= int(skill.get("cost",0))
	if skill.has("limited"):
		sv.skill_uses[skill.name] = sv.skill_uses.get(skill.name,0)+1
	mana_changed.emit(pid, p.mana)
	p.acted = true
	if not sv.revealed:
		sv.revealed = true
	if skill.has("clone"):
		sv.clone += int(skill.get("clone", 1))
	if skill.has("heal"):
		sv.hp = minf(sv.max_hp, sv.hp + float(skill.get("heal", 1)))
	if skill.has("infinite_shield"):
		sv.shield = true
	if skill.has("invincible"):
		sv.invincible += int(skill.get("invincible", 1))
		if skill.has("empower"):
			sv.empower += int(skill.get("empower", 1))
	if skill.has("parry"):
		sv.bell -= int(skill.get("needs_bell", 1))
		sv.counter_ready = true
	if skill.has("teleport"):
		var spots := _free_cells_near(Vector2i(sv.q, sv.r), int(skill.get("teleport", 2)))
		var to: Vector2i = spots[_rng.randi_range(0, spots.size() - 1)]
		var from := Vector2i(sv.q, sv.r)
		sv.q = to.x
		sv.r = to.y
		unit_moved.emit(pid, UnitKind.SERVANT, from.x, from.y, to.x, to.y)
	if skill.has("reveal"):
		_night_reveal = true
		for other in _players:
			if other.alive and other.player_id != pid:
				other.servant.revealed = true
	log_message.emit("%s 使用 %s" % [sv.char_name, skill.get("name", "")], 0)
	self_skill_used.emit(pid,skill)
	end_player_turn()
	return true

## 攻击类技能列表（含普攻占位）
func _attack_skills(p: GWPlayer) -> Array:
	var out: Array = []
	for s in p.servant.kit.get("skills", []):
		if s.has("damage"):
			out.append(s)
	return out

## 自我类技能列表
func _self_skills(p: GWPlayer) -> Array:
	var out: Array = []
	for s in p.servant.kit.get("skills", []):
		if not s.has("damage"):
			out.append(s)
	return out

func get_self_skills(pid: int) -> Array:
	var p := get_player(pid)
	return [] if p == null else _self_skills(p)

func get_attack_skills(pid: int) -> Array:
	var p := get_player(pid)
	return [] if p == null else _attack_skills(p)

# ── 御主行动 ─────────────────────────────────────────────────────────────────

## 注魔：御主为从者 +2 魔力（射程 2 内）
func submit_inject(pid: int) -> bool:
	if _current_phase != Phase.ACTION:
		return false
	var p := get_player(pid)
	if p == null or pid != get_current_player_id() or p.acted:
		return false
	if p.master.paralyzed > 0 or p.master.hp <= 0:
		return false
	if HGWMapGenerator.hex_distance(p.master.q, p.master.r, p.servant.q, p.servant.r) > 2:
		return false
	p.mana += 2
	p.acted = true
	mana_changed.emit(pid, p.mana)
	log_message.emit("%s 向从者注入魔力" % p.player_name, 0)
	end_player_turn()
	return true

## 侦察：本夜潜行失效 + 揭示全部敌从者真名
func submit_recon(pid: int) -> bool:
	if _current_phase != Phase.ACTION:
		return false
	var p := get_player(pid)
	if p == null or pid != get_current_player_id() or p.acted:
		return false
	if p.master.paralyzed > 0 or p.master.hp <= 0:
		return false
	p.acted = true
	_night_reveal = true
	for other in _players:
		if other.alive and other.player_id != pid:
			other.servant.revealed = true
	log_message.emit("%s 展开侦察结界" % p.player_name, 0)
	end_player_turn()
	return true

func submit_pass(pid: int) -> void:
	if _current_phase != Phase.ACTION or pid != get_current_player_id():
		return
	var p := get_player(pid)
	if p != null and not p.acted:
		p.acted = true
		log_message.emit("%s 按兵不动" % p.player_name, 0)
	end_player_turn()

## 从者占领阵地（驻留地标格，3 魔力）
func submit_claim(pid: int) -> bool:
	if _current_phase != Phase.ACTION:
		return false
	var p := get_player(pid)
	if p == null or pid != get_current_player_id() or p.acted:
		return false
	var sv := p.servant
	if sv.paralyzed > 0 or p.mana < 3:
		return false
	var c = _cell_at(Vector2i(sv.q, sv.r))
	if c == null or not c.is_landmark:
		return false
	var pos := Vector2i(sv.q, sv.r)
	if _landmark_claims.get(pos, -1) == pid:
		return false
	p.mana -= 3
	p.acted = true
	mana_changed.emit(pid, p.mana)
	_landmark_claims[pos] = pid
	p.claimed_landmark = pos
	log_message.emit("%s 在 %s 降下结界" % [p.player_name, c.landmark_name], 2)
	end_player_turn()
	return true

# ── 令咒 ─────────────────────────────────────────────────────────────────────

func cast_command_spell(pid: int, kind: int) -> bool:
	var p := get_player(pid)
	if p == null or not p.alive or p.command_spells <= 0 or p.cs_used_this_night:
		return false
	if p.master.hp <= 0:
		return false
	match kind:
		CSKind.FORTUNE_WON:
			if _night < 2:
				log_message.emit("战争初期（第 1 夜）禁止动用必胜之证", 1)
				return false
			p.fortune_won = true
			log_message.emit("%s 发动令咒·必胜之证" % p.player_name, 2)
		CSKind.RECALL:
			var spots := _free_cells_near(Vector2i(p.master.q, p.master.r), 1)
			if spots.is_empty():
				return false
			var to: Vector2i = spots[_rng.randi_range(0, spots.size() - 1)]
			var from := Vector2i(p.servant.q, p.servant.r)
			p.servant.q = to.x
			p.servant.r = to.y
			unit_moved.emit(pid, UnitKind.SERVANT, from.x, from.y, to.x, to.y)
			log_message.emit("%s 发动令咒·急召回还" % p.player_name, 2)
		CSKind.MANA_SUPPLY:
			p.mana += 3
			p.acted = false
			mana_changed.emit(pid, p.mana)
			log_message.emit("%s 发动令咒·魔力供给" % p.player_name, 2)
		_:
			return false
	p.command_spells -= 1
	p.cs_used_this_night = true
	command_spell_used.emit(pid, kind)
	return true

## 教会继承令咒：御主驻留教会时自动继承 1 划（每夜至多一次）
func _check_spell_inheritance(p: GWPlayer) -> void:
	if _on_church(p.master) and _church_pool > 0 and p.command_spells < 3 and not p.cs_used_this_night:
		p.command_spells += 1
		_church_pool -= 1
		log_message.emit("%s 在教会继承了一划令咒" % p.player_name, 2)

# ═══════════════════════════════════════════════════════════════════════════
# 击杀 / 淘汰 / 胜负

func _kill_unit(u: GWUnit) -> void:
	var p := get_player(u.owner_id)
	if p == null or not p.alive:
		return
	p.alive = false
	_eliminated_count += 1
	_church_pool += p.command_spells
	var reason := "master_fallen" if u.kind == UnitKind.MASTER else "servant_fallen"
	if _vessel.get("state") == "carried" and _vessel.get("carrier") == p.player_id:
		_vessel = {"state": "on_ground", "pos": Vector2i(u.q, u.r), "carrier": -1}
		vessel_dropped.emit(Vector2i(u.q, u.r))
	player_eliminated.emit(p.player_id, reason)
	log_message.emit("%s 败北，退出圣杯战争" % p.player_name, 1)
	var alive := get_alive_players()
	if alive.size() <= 1:
		var wid: int = alive[0].player_id if alive.size() == 1 else -1
		_end_game(wid, "last_standing")

func _check_vessel_spawn() -> void:
	if _vessel.get("state") != "hidden":
		return
	# 现世三条件（2026-09-01 节奏重构，替代旧「从者≤3」规则）：
	# 1) 夜数期限已至（2人=第4夜 … 5人+=第7夜）
	# 2) 首次出现出局者（战争白热化，提前进入终局）
	# 3) 存活玩家 ≤2（决斗终局）
	var reason := ""
	if _night >= _vessel_night:
		reason = "期限已至"
	elif _eliminated_count > 0:
		reason = "首次流血"
	elif get_alive_players().size() <= 2 and _players.size() > 2:
		reason = "残局"
	if reason != "":
		_vessel = {"state": "at_church", "pos": _church_pos, "carrier": -1}
		vessel_spawned.emit(_church_pos)
		log_message.emit("小圣杯在冬木教会现世（%s）！御主取得并送抵大圣杯台座即可获胜" % reason, 2)

func _check_vessel_pickup(p: GWPlayer) -> void:
	if _vessel.get("state") == "at_church" and p.master.hp > 0 and Vector2i(p.master.q, p.master.r) == _vessel.get("pos"):
		_vessel = {"state": "carried", "pos": _church_pos, "carrier": p.player_id}
		vessel_picked.emit(p.player_id)
		log_message.emit("%s 取得了小圣杯！" % p.player_name, 2)
	elif _vessel.get("state") == "on_ground" and p.master.hp > 0 and Vector2i(p.master.q, p.master.r) == _vessel.get("pos"):
		_vessel = {"state": "carried", "pos": _vessel.get("pos"), "carrier": p.player_id}
		vessel_picked.emit(p.player_id)
		log_message.emit("%s 捡起了小圣杯！" % p.player_name, 2)

func _end_game(winner_id: int, reason: String) -> void:
	_current_phase = Phase.GAME_OVER
	game_over.emit(winner_id, reason)

# ═══════════════════════════════════════════════════════════════════════════
# 查询 API（UI / AI）

func get_player(pid: int) -> GWPlayer:
	for p in _players:
		if p.player_id == pid:
			return p
	return null

func get_all_players() -> Array[GWPlayer]:
	return _players

func get_alive_players() -> Array[GWPlayer]:
	var out: Array[GWPlayer] = []
	for p in _players:
		if p.alive:
			out.append(p)
	return out

func get_current_player() -> GWPlayer:
	if _turn_index < _turn_order.size():
		return get_player(_turn_order[_turn_index])
	return null

func get_current_player_id() -> int:
	var p := get_current_player()
	return p.player_id if p != null else -1

func get_phase() -> Phase:
	return _current_phase

func get_night() -> int:
	return _night

func get_vessel_night() -> int:
	return _vessel_night

func get_eliminated_count() -> int:
	return _eliminated_count

func get_map_cells() -> Dictionary:
	return _map_cells

func get_cell(q: int, r: int):
	return _map_cells.get(Vector2i(q, r), null)

func get_vessel() -> Dictionary:
	return _vessel

func get_church_pos() -> Vector2i:
	return _church_pos

func get_church_pool() -> int:
	return _church_pool

func get_landmark_claims() -> Dictionary:
	return _landmark_claims

func get_unit(pid: int, kind: int) -> GWUnit:
	var p := get_player(pid)
	if p == null:
		return null
	return p.master if kind == UnitKind.MASTER else p.servant

func get_pending_attack() -> Dictionary:
	return _pending_attack

func is_night_reveal() -> bool:
	return _night_reveal

func _cell_at(pos: Vector2i):
	return _map_cells.get(pos)

func _on_church(u: GWUnit) -> bool:
	return Vector2i(u.q, u.r) == _church_pos

func _on_highland(u: GWUnit) -> bool:
	var c = _cell_at(Vector2i(u.q, u.r))
	return c != null and c.terrain == HGWMapGenerator.Terrain.HIGHLAND

func _is_stealthed(u: GWUnit) -> bool:
	if _night_reveal:
		return false
	if not u.is_servant():
		return false
	var c = _cell_at(Vector2i(u.q, u.r))
	return c != null and c.terrain == HGWMapGenerator.Terrain.FOREST

func _dist_to_church(pos: Vector2i) -> int:
	if _church_pos == Vector2i(9999, 9999):
		return 999
	return HGWMapGenerator.hex_distance(pos.x, pos.y, _church_pos.x, _church_pos.y)

func _unit_at(q: int, r: int) -> GWUnit:
	for p in _players:
		if not p.alive:
			continue
		if p.master.hp > 0 and p.master.q == q and p.master.r == r:
			return p.master
		if p.servant.hp > 0 and p.servant.q == q and p.servant.r == r:
			return p.servant
	return null

func _nearest_free_cell(origin: Vector2i, radius: int, _pid: int) -> Vector2i:
	var spots := _free_cells_near(origin, radius)
	if not spots.is_empty():
		return spots[0]
	return origin

func _free_cells_near(origin: Vector2i, radius: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var d: int = 1
	while d <= radius:
		var ring: Array[Vector2i] = []
		for pos: Vector2i in _map_cells:
			if HGWMapGenerator.hex_distance(pos.x, pos.y, origin.x, origin.y) == d:
				ring.append(pos)
		ring.sort_custom(func(a, b): return a.y + a.x < b.y + b.x)
		for pos: Vector2i in ring:
			var c = _map_cells[pos]
			if c != null and not c.is_void and c.terrain != HGWMapGenerator.Terrain.MOUNTAIN and _unit_at(pos.x, pos.y) == null:
				out.append(pos)
		if not out.is_empty():
			return out
		d += 1
	return out
