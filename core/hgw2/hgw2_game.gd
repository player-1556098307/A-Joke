## HGW2Game — 圣杯大逃杀规则核心（纯同步、零 Node 依赖、确定性：同 seed 同结果）
##
## 驱动协议（模拟器 / UI / 外部 agent 都走这一条路）：
##   var g := HGW2Game.new()
##   g.setup({"seed": 1, "players": [{"name": "A", "kit_id": "saber"}, ...]})
##   while not g.over:
##       var pid := g.await_pid()
##       var act := agents[pid].choose_action(g, pid)   # 由 legal_actions(pid) 组合
##       g.apply_action(pid, act)
##
## 动作结构：{"move_to": [x,y]?, "level_pick": 0..2?, "action": {...}?}
##   action.type: "attack" | "skill" | "pass"
##   attack.target: {"player":pid} | {"guardian":gid} | {"grail":true}
##   skill.target:  同上，或 AoE 时 {"cell":[x,y]}
class_name HGW2Game
extends RefCounted

const C := preload("res://core/hgw2/hgw2_config.gd")   # 参数快捷引用
const M := preload("res://core/hgw2/hgw2_map.gd")

var round := 0                 # 已开始的轮数（1 起）
var phase := "idle"            # idle | await | over
var over := false
var winner := -1
var result := ""               # grail_claim | draw_cap | draw_mutual
var players: Array = []
var order: Array = []          # 本轮行动顺序（pid）
var guardians: Array = []
var leylines: Array = []
var crates: Array = []         # 物资点 [{id, pos}]，全图可见；拾取即消失（隐性情报）
var announcements: Array = []  # {round, text}
var events: Array = []
var grail := {"open": false, "hp": C.GRAIL_HP}

var _rng := RandomNumberGenerator.new()
var _actor_idx := 0
var moved_this_turn := false
var _gid_seq := 1
var _ley_seq := 1
var _crate_seq := 1


# ══ 初始化 ═════════════════════════════════════════════════════════════════

func setup(config: Dictionary) -> void:
	_rng.seed = int(config.get("seed", 1))
	round = 0
	phase = "idle"
	over = false
	result = ""
	winner = -1
	grail = {"open":false,"hp":C.GRAIL_HP}
	_actor_idx = 0
	_gid_seq = 1
	_ley_seq = 1
	_crate_seq = 1
	moved_this_turn = false
	order.clear()
	guardians.clear()
	leylines.clear()
	announcements.clear()
	events.clear()
	crates.clear()
	var cfg_players: Array = config.get("players", [])
	assert(cfg_players.size() >= 2 and cfg_players.size() <= 7, "玩家数 2-7")
	players.clear()
	var kits: Array = HGW2Kits.KITS.duplicate(true)
	var spawns: Array = M.SPAWNS.duplicate(true)
	_knuth_shuffle(kits)
	_knuth_shuffle(spawns)
	for entry in cfg_players:
		if entry.get("kit_id","")!="":
			kits.erase(HGW2Kits.get_kit(entry.kit_id))
	for i in cfg_players.size():
		var cp: Dictionary = cfg_players[i]
		var kit: Dictionary = HGW2Kits.get_kit(cp["kit_id"]) if String(cp.get("kit_id", "")) != "" else kits.pop_back()
		var spawn: Array = spawns[i % spawns.size()]
		players.append({
			"pid": i, "name": String(cp.get("name", "P%d" % i)), "kit_id": kit["id"], "kit_name": kit["name"],
			"alive": true, "pos": spawn.duplicate(),
			"hp": kit["hp"], "hp_max": kit["hp"], "mp": kit["mp"], "mp_max": kit["mp"],
			"atk": kit["atk"], "range": kit["range"], "mov": kit["mov"], "speed": kit["speed"], "regen": kit["mp_regen"],
			"growth": {"atk": 0, "hp_max": 0, "mp_max": 0, "regen": 0, "speed": 0, "mov": 0, "range": 0},
			"buffs": [], "talisman": {}, "stealth": false, "items": [], "scan_until": -1,
			"quartz": 0, "level": 1, "pending_level": {},
			"skill_growth": {"dmg": 0, "cost": 0, "range": 0, "stealth_move": 0},
			"last_grail_hit": -1, "kills": 0,
			"death_round": -1, "death_by": "", "spawn": spawn.duplicate(),
		})
	# 灵脉预登记（波次制：位置在公告时 roll 东西侧）
	var ley_id := 1
	for day in C.LEY_WAVES:
		leylines.append({"id": ley_id, "pos": [], "tier": C.LEY_WAVES[day],
			"spawn_round": (int(day) - 1) * C.ROUNDS_PER_DAY + 1,
			"active": false, "depleted": false, "announced": false, "progress": {}})
		ley_id += 1
	_begin_round()


# ══ 驱动接口 ═══════════════════════════════════════════════════════════════

func await_pid() -> int:
	return order[_actor_idx]


func get_player(pid: int) -> Dictionary:
	return players[pid]


func alive_players() -> Array:
	return players.filter(func(p): return p["alive"])


func day() -> int:
	return round / C.ROUNDS_PER_DAY + 1


func hour() -> int:
	return round % C.ROUNDS_PER_DAY


# ══ 属性计算 ════════════════════════════════════════════════════════════════

func eff_atk(p: Dictionary) -> int:
	return int(p["atk"]) + int(p["growth"]["atk"])


func eff_range(p: Dictionary) -> int:
	var v := int(p["range"]) + int(p["growth"]["range"])
	if _has_talisman(p, "range"): v += C.TALISMAN_RANGE_BONUS
	return v


func eff_mov(p: Dictionary) -> int:
	var v := int(p["mov"]) + int(p["growth"]["mov"])
	if _has_talisman(p, "move"): v += C.TALISMAN_MOVE_BONUS
	if p["stealth"]: v += int(p["skill_growth"]["stealth_move"])  # 隐身风行（技能强化）
	return v


func eff_speed(p: Dictionary) -> int:
	return int(p["speed"]) + int(p["growth"]["speed"])


func eff_regen(p: Dictionary) -> int:
	var v := int(p["regen"]) + int(p["growth"]["regen"])
	if _has_talisman(p, "mana"): v += C.TALISMAN_MANA_REGEN
	return v


func _has_talisman(p: Dictionary, kind: String) -> bool:
	return not p["talisman"].is_empty() and p["talisman"]["kind"] == kind


# ══ 查询（bot/agent/UI 共用；只读不改状态） ═════════════════════════════════

func occupied(pos: Array) -> bool:
	for p in players:
		if p["alive"] and p["pos"] == pos:
			return true
	for g in guardians:
		if g["pos"] == pos:
			return true
	return false


func reachable_cells(pid: int) -> Array:
	if moved_this_turn and not over and pid==await_pid():
		return []
	var p := get_player(pid)
	var budget := eff_mov(p)
	var start: Array = p["pos"]
	var dist_map := {}
	dist_map[Vector2i(start[0], start[1])] = 0
	var queue: Array = [start]
	var out: Array = []
	while not queue.is_empty():
		var cur: Array = queue.pop_front()
		var d: int = dist_map[Vector2i(cur[0], cur[1])]
		if d >= budget:
			continue
		for n in M.neighbors4(cur):
			var key := Vector2i(n[0], n[1])
			if M.in_bounds(n) and M.walkable(n) and not dist_map.has(key):
				dist_map[key] = d + 1
				if not occupied(n):
					out.append(n)
					queue.append(n)
	return out  # 不含原地；原地待命 = 不填 move_to


func _unit_at(pos: Array) -> Dictionary:
	for p in players:
		if p["alive"] and p["pos"] == pos:
			return p
	return {}


func _guardian_at(pos: Array) -> Dictionary:
	for g in guardians:
		if g["pos"] == pos:
			return g
	return {}


func attack_targets(pid: int, using_skill := false) -> Array:
	var p := get_player(pid)
	var skill := _eff_skill(p) if using_skill else {}
	if skill.has("stealth") or skill.has("aoe"):
		return []
	var rng := eff_range(p)+int(skill.get("range_bonus",0))
	var out: Array = []
	for e in players:
		if e["alive"] and e["pid"] != pid and not e["stealth"] and M.dist(p["pos"], e["pos"]) <= rng:
			out.append({"player": e["pid"]})
	for g in guardians:
		if M.dist(p["pos"], g["pos"]) <= rng:
			out.append({"guardian": g["id"]})
	if not using_skill and grail["open"] and M.dist(p["pos"], M.GRAIL_POS) <= C.GRAIL_ATTACK_RADIUS:
		out.append({"grail": true})
	return out


func legal_actions(pid: int) -> Dictionary:
	var p := get_player(pid)
	var skill: Dictionary = _eff_skill(p)
	var skill_usable := int(p["mp"]) >= int(skill.get("cost", 0))
	return {
		"moves": reachable_cells(pid),
		"attacks": attack_targets(pid),
		"skill": skill if skill_usable else {},
		"skill_targets": attack_targets(pid,true) if skill_usable else [],
		"level_pick": not p["pending_level"].is_empty(),
	}


## 应用技能成长后的实际技能参数（耗魔-成长、伤害+成长、射程+成长）
func _eff_skill(p: Dictionary) -> Dictionary:
	var skill: Dictionary = HGW2Kits.get_skill(HGW2Kits.get_kit(p["kit_id"])).duplicate(true)
	var g: Dictionary = p["skill_growth"]
	if skill.has("cost"):
		skill["cost"] = maxi(0, int(skill["cost"]) - int(g["cost"]))
	if skill.has("damage_bonus"):
		skill["damage_bonus"] = int(skill["damage_bonus"]) + int(g["dmg"])
	if skill.has("damage") and skill.get("aoe", false):
		skill["damage"] = int(skill["damage"]) + int(g["dmg"])
	if not skill.has("stealth"):
		skill["range_bonus"] = int(skill.get("range_bonus",0)) + int(g["range"])
	return skill


# ══ 快照（agent 的唯一观测入口：地图全亮，敌方仅视野内可见） ═══════════════

func snapshot(pid: int) -> Dictionary:
	var me := get_player(pid)
	var rng := eff_range(me)
	var scan_active := int(me["scan_until"]) >= round
	var enemies: Array = []
	for e in players:
		if e["pid"] == pid or not e["alive"]:
			continue
		if scan_active or (not e["stealth"] and M.dist(me["pos"], e["pos"]) <= rng):
			enemies.append({
				"pid": e["pid"], "kit": e["kit_id"], "pos": e["pos"],
				"hp": e["hp"], "hp_max": e["hp_max"], "buffs": e["buffs"].duplicate(),
			})
	var leys: Array = []
	for l in leylines:
		if not l["announced"]:
			continue  # 未公告的波次不进入任何 agent 的观测
		leys.append({
			"id": l["id"], "pos": l["pos"], "tier": l["tier"], "active": l["active"],
			"depleted": l["depleted"], "zone": M.zone_of(l["pos"]),
			"my_progress": int(l["progress"].get(pid, 0)),
			"fill_need": C.LEY_TIER_FILL[l["tier"]],
			"contested": _ley_contested(l),
		})
	var events_recent: Array = events.slice(maxi(0, events.size() - 8))
	var deaths_pub: Array = []
	for e in players:
		if not e["alive"]:
			deaths_pub.append({"pid": e["pid"], "round": e["death_round"]})
	var guardians_pub: Array = []
	for g in guardians:
		guardians_pub.append({"id": g["id"], "pos": g["pos"], "hp": g["hp"]})
	return {
		"round": round, "day": day(), "hour": hour(), "over": over,
		"alive_pids": alive_players().map(func(p): return p["pid"]),
		"deaths": deaths_pub,
		"grail": {"open": grail["open"], "hp": grail["hp"], "pos": M.GRAIL_POS},
		"you": {
			"pid": pid, "kit": me["kit_id"], "pos": me["pos"], "hp": me["hp"], "hp_max": me["hp_max"],
			"mp": me["mp"], "mp_max": me["mp_max"], "atk": eff_atk(me), "range": rng,
			"mov": eff_mov(me), "speed": eff_speed(me), "regen": eff_regen(me),
			"buffs": me["buffs"].duplicate(), "talisman": me["talisman"].duplicate(),
				"stealth": me["stealth"], "kills": me["kills"],
				"items": me["items"].duplicate(), "scan_active": scan_active,
				"quartz": me["quartz"], "level": me["level"],
				"next_level_cost": C.QUARTZ_LEVEL_BASE_COST + int(me["level"]),
				"pending_level": me["pending_level"].duplicate(true),
				"skill_growth": me["skill_growth"].duplicate(),
			},
		"enemies": enemies,
		"guardians": guardians_pub,
		"crates": crates.duplicate(true),
		"leylines": leys,
		"announcements": announcements.duplicate(true),
		"recent_events": events_recent,
		"turn_order": order.duplicate(),
	}


# ══ 动作执行 ═══════════════════════════════════════════════════════════════

## 玩家确认移动后才更新视野，仍保留本轮的行动。机器人也走相同的可达校验。
func commit_move(pid: int, dest: Array) -> bool:
	if phase!="await" or over or pid!=await_pid() or moved_this_turn or dest.size()!=2:
		return false
	var cell := [int(dest[0]),int(dest[1])]
	if not reachable_cells(pid).has(cell):
		return false
	get_player(pid).pos = cell
	moved_this_turn = true
	_ev("moved",{"pid":pid,"to":cell.duplicate(),"zone":M.zone_of(cell)})
	return true

func choose_upgrade(pid: int, index: int) -> bool:
	if phase!="await" or over or pid!=await_pid():
		return false
	var options: Array = get_player(pid).pending_level.get("options",[])
	if index<0 or index>=options.size():
		return false
	_apply_level_pick(pid,index)
	return true

func apply_action(pid: int, action: Dictionary) -> void:
	if over:
		return
	if phase != "await" or order[_actor_idx] != pid:
		_ev("illegal_turn", {"pid": pid})
		return
	var p := get_player(pid)
	if not p["alive"]:
		_advance()
		return
	if action.get("level_pick") != null:
		choose_upgrade(pid,int(action.level_pick))
	if action.get("move_to")!=null:
		var dest = action.move_to
		if not dest is Array or not commit_move(pid,dest):
			_ev("illegal_move",{"pid":pid,"to":dest})
	p["stealth"] = false
	# 3) 行动
	var act: Dictionary = action.get("action", {})
	if act.is_empty() or act.get("type", "pass") == "pass":
		_ev("pass", {"pid": pid})
	else:
		match String(act.get("type", "")):
			"attack": _do_attack(p, act.get("target", {}), false)
			"skill": _do_attack(p, act.get("target", {}), true)
			"item": _use_item(p, String(act.get("item", "")))
			_:
				_ev("illegal_action", {"pid": pid, "act": act})
	# 4) 回合结束：站在物资格上自动拾取（背包满则不拾取，物资保留）
	_check_crate_pickup(pid)
	_advance()


func _do_attack(p: Dictionary, target: Dictionary, is_skill: bool) -> void:
	var skill: Dictionary = {}
	if is_skill:
		skill = _eff_skill(p)
		if int(p["mp"]) < int(skill.get("cost", 0)):
			_ev("skill_no_mp", {"pid": p["pid"]})
			return
	if skill.has("stealth"):
		p["mp"] = int(p["mp"]) - int(skill["cost"])
		p["stealth"] = true
		_ev("stealth", {"pid": p["pid"]})
		return
	# 目标解析
	if skill.get("aoe", false):
		var cell: Array = target.get("cell", [])
		if cell.size()!=2 or not M.in_bounds(cell) or M.dist(p["pos"],cell)>eff_range(p)+int(skill.get("range_bonus",0)):
			_ev("illegal_action", {"pid": p["pid"], "act": target})
			return
		p["mp"] = int(p["mp"]) - int(skill["cost"])
		_ev("aoe_cast", {"pid": p["pid"], "cell": cell, "name": skill["name"]})
		for cell2 in [cell] + M.neighbors4(cell):
			var u := _unit_at(cell2)
			if not u.is_empty() and u["pid"] != p["pid"]:
				_damage_player(u, int(skill["damage"]), p["pid"], "aoe")
			var g := _guardian_at(cell2)
			if not g.is_empty():
				_damage_guardian(g, int(skill["damage"]), p["pid"])
		return
	# 单体（普攻或强化技能）
	var src_pos: Array = p["pos"]
	var rng := eff_range(p) + int(skill.get("range_bonus", 0))
	if target.has("player"):
		var id := int(target.player)
		if id<0 or id>=players.size() or id==p.pid:
			_ev("illegal_action",{"pid":p.pid,"act":target})
			return
		var e := get_player(id)
		if not e["alive"] or e["stealth"] or M.dist(src_pos, e["pos"]) > rng:
			_ev("illegal_action", {"pid": p["pid"], "act": target})
			return
		if is_skill:
			p["mp"] = int(p["mp"]) - int(skill["cost"])
		_damage_player(e, eff_atk(p) + int(skill.get("damage_bonus", 0)), p["pid"], "skill" if is_skill else "attack")
	elif target.has("guardian"):
		var g := _guardian_by_id(int(target["guardian"]))
		if g.is_empty() or M.dist(src_pos, g["pos"]) > rng:
			_ev("illegal_action", {"pid": p["pid"], "act": target})
			return
		if is_skill:
			p["mp"] = int(p["mp"]) - int(skill["cost"])
		_damage_guardian(g, eff_atk(p) + int(skill.get("damage_bonus", 0)), p["pid"])
	elif target.has("grail") and target["grail"]:
		if not grail["open"] or is_skill:
			_ev("illegal_action", {"pid": p["pid"], "act": target})
			return
		if M.dist(src_pos, M.GRAIL_POS) > C.GRAIL_ATTACK_RADIUS:
			_ev("grail_too_far", {"pid": p["pid"]})
			return
		_damage_grail(p, eff_atk(p))
	else:
		_ev("illegal_action", {"pid": p["pid"], "act": target})


# ══ 结算内部 ════════════════════════════════════════════════════════════════

func _damage_player(t: Dictionary, dmg: int, src_pid: int, cause: String) -> void:
	t["hp"] = int(t["hp"]) - dmg
	_ev("damaged", {"pid": t["pid"], "by": src_pid, "dmg": dmg, "cause": cause, "hp": int(t["hp"])})
	if int(t["hp"]) <= 0 and t["alive"]:
		# 替死分身：被动挡下致命伤，保留 1 血
		if t["items"].has("decoy"):
			t["items"].erase("decoy")
			t["hp"] = 1
			_ev("decoy_used", {"pid": t["pid"], "by": src_pid})
			return
		t["alive"] = false
		t["death_round"] = round
		t["death_by"] = cause
		_ev("killed", {"pid": t["pid"], "by": src_pid, "cause": cause, "pos": t["pos"].duplicate()})
		if src_pid >= 0 and src_pid != t["pid"]:
			_grant_kill_rewards(src_pid, t)
		_check_endgame()


func _grant_kill_rewards(killer_pid: int, victim: Dictionary) -> void:
	var k := get_player(killer_pid)
	k["kills"] = int(k["kills"]) + 1
	var heal := int(round(float(int(k["hp_max"])) * C.KILL_HEAL_RATIO))
	k["hp"] = mini(int(k["hp"]) + heal, int(k["hp_max"]))
	var buff: Dictionary = C.CLASS_KILL_BUFFS[victim["kit_id"]]
	if k["buffs"].size() < C.CLASS_BUFF_CAP and not k["buffs"].has(victim["kit_id"]):
		k["buffs"].append(victim["kit_id"])
		_apply_growth(k, buff)
	_ev("kill_reward", {"pid": killer_pid, "heal": heal, "victim": victim["pid"],
		"class_buff": buff["kind"] if k["buffs"].has(victim["kit_id"]) else "none"})


func _apply_growth(p: Dictionary, g: Dictionary) -> void:
	p["growth"][g["kind"]] = int(p["growth"][g["kind"]]) + int(g["v"])
	match g["kind"]:
		"hp_max":
			p["hp_max"] = int(p["hp_max"]) + int(g["v"])
			p["hp"] = int(p["hp"]) + int(g["v"])
		"mp_max":
			p["mp_max"] = int(p["mp_max"]) + int(g["v"])
			p["mp"] = int(p["mp"]) + int(g["v"])


func _damage_guardian(g: Dictionary, dmg: int, src_pid: int) -> void:
	g["hp"] = int(g["hp"]) - dmg
	_ev("guardian_damaged", {"gid": g["id"], "by": src_pid, "dmg": dmg, "hp": int(g["hp"])})
	if int(g["hp"]) <= 0:
		guardians.erase(g)
		var kind: String = C.TALISMAN_KINDS[_rng.randi() % C.TALISMAN_KINDS.size()]
		var p := get_player(src_pid)
		p["talisman"] = {"kind": kind, "turns": C.TALISMAN_DURATION}
		_ev("guardian_killed", {"gid": g["id"], "by": src_pid, "talisman": kind,
			"pos": g["pos"].duplicate()})


func _damage_grail(p: Dictionary, dmg: int) -> void:
	grail["hp"] = int(grail["hp"]) - dmg
	p["mp"] = mini(int(p["mp"]) + C.GRAIL_HIT_MP_RESTORE, int(p["mp_max"]))
	p["last_grail_hit"] = round
	_ev("grail_damaged", {"pid": p["pid"], "dmg": dmg, "hp": int(grail["hp"])})
	if int(grail["hp"]) <= 0:
		winner = p["pid"]
		result = "grail_claim"
		_ev("grail_claimed", {"pid": p["pid"]})
		_finish()


func _check_endgame() -> void:
	if not grail["open"] and alive_players().size() <= C.ENDGAME_ALIVE_TRIGGER:
		grail["open"] = true
		for p in alive_players():
			p["last_grail_hit"] = round  # 开启时清空惰性计数
		_ev("grail_opened", {"hp": int(grail["hp"]), "pos": M.GRAIL_POS})


func _finish() -> void:
	over = true
	phase = "over"
	_ev("game_over", {"winner": winner, "result": result, "rounds": round})


# ══ 回合流转 ═══════════════════════════════════════════════════════════════

func _advance() -> void:
	if over:
		return
	moved_this_turn = false
	_actor_idx += 1
	while _actor_idx < order.size() and not get_player(order[_actor_idx])["alive"]:
		_actor_idx += 1
	if _actor_idx >= order.size():
		_end_round()
		if over:
			return
		_begin_round()
	if not over:
		phase = "await"


func _begin_round() -> void:
	if round >= C.MAX_ROUNDS:
		result = "draw_cap"
		_finish()
		return
	round += 1
	# 守护怪：每日 12:00 在固定两点刷新（格子上没单位才刷），存留 12 轮
	if hour() == C.HOUR_GUARDIAN_SPAWN:
		for g2 in guardians.duplicate():
			guardians.erase(g2)  # 同点位旧怪移除换新
		for spot in M.GUARDIAN_SPOTS:
			if not occupied(spot):
				guardians.append({"id": _gid_seq, "pos": spot.duplicate(), "hp": C.GUARDIAN_HP,
					"turns": C.GUARDIAN_TURNS})
				_gid_seq += 1
		_ev("guardians_spawned", {"spots": M.GUARDIAN_SPOTS.duplicate(true)})
	for g2 in guardians.duplicate():
		g2["turns"] = int(g2["turns"]) - 1
		if int(g2["turns"]) <= 0:
			_ev("guardian_expired", {"gid": g2["id"]})
			guardians.erase(g2)
	# 物资点：每半天刷一波随机点（圣杯开启后停止，终局聚焦）
	if not grail["open"] and round % C.LOOT_SPAWN_EVERY == 0:
		for i in C.LOOT_PER_WAVE:
			var cell := _random_loot_cell()
			if not cell.is_empty():
				crates.append({"id": _crate_seq, "pos": cell})
				_ev("crate_spawned", {"id": _crate_seq, "pos": cell.duplicate()})
				_crate_seq += 1
	# 灵脉：公告时 roll 东西侧（提前 24 轮），生成时新波顶替一切旧波（同屏只留一个）
	for l in leylines:
		if not l["active"] and not l["depleted"] and not l["announced"] \
				and l["spawn_round"] - round <= C.LEY_ANNOUNCE_AHEAD:
			l["pos"] = C.LEY_WEST_POS.duplicate() if _rng.randf() < 0.5 else C.LEY_EAST_POS.duplicate()
			l["announced"] = true
			var ley_day := (int(l["spawn_round"]) - 1) / C.ROUNDS_PER_DAY + 1
			var text := "第%d天 灵脉涌动：%s（tier%d）" % [ley_day, M.zone_of(l["pos"]), l["tier"]]
			announcements.append({"round": round, "text": text})
			_ev("ley_announced", {"id": l["id"], "pos": l["pos"].duplicate(), "tier": l["tier"]})
		if not l["active"] and not l["depleted"] and l["announced"] and round >= int(l["spawn_round"]):
			for old in leylines:
				if old != l and old["active"]:
					old["active"] = false
					old["depleted"] = true
					_ev("ley_replaced", {"id": old["id"], "by_tier": l["tier"], "pos": old["pos"].duplicate()})
			l["active"] = true
			_ev("ley_active", {"id": l["id"], "pos": l["pos"], "tier": l["tier"]})
	# 终局触发（时间兜底）
	if not grail["open"] and day() >= C.DAY_ENDGAME_TRIGGER:
		grail["open"] = true
		for p in alive_players():
			p["last_grail_hit"] = round
		_ev("grail_opened", {"hp": int(grail["hp"]), "pos": M.GRAIL_POS, "by_time": true})
	# 行动顺序：速度降序，平手掷骰（每轮重掷）
	var alive := alive_players()
	alive.sort_custom(func(a, b): return eff_speed(a) > eff_speed(b))
	var i := 0
	while i < alive.size() - 1:
		if eff_speed(alive[i]) == eff_speed(alive[i + 1]) and _rng.randf() < 0.5:
			var tmp = alive[i]
			alive[i] = alive[i + 1]
			alive[i + 1] = tmp
			if i > 0:
				i -= 1
		else:
			i += 1
	order = alive.map(func(p): return p["pid"])
	_actor_idx = 0
	phase = "await"
	_ev("round_started", {"round": round, "day": day(), "hour": hour(), "order": order.duplicate()})


func _end_round() -> void:
	# 回魔 / 符咒倒计时
	for p in alive_players():
		p["mp"] = mini(int(p["mp"]) + eff_regen(p), int(p["mp_max"]))
		if not p["talisman"].is_empty():
			p["talisman"]["turns"] = int(p["talisman"]["turns"]) - 1
			if int(p["talisman"]["turns"]) <= 0:
				_ev("talisman_expired", {"pid": p["pid"], "kind": p["talisman"]["kind"]})
				p["talisman"] = {}
	# 灵脉：圈内玩家进度 +1；满且独占则采集成功（并立时双方照常涨，逼耗不起的先动手）
	for l in leylines:
		if not l["active"] or l["depleted"]:
			continue
		for p in alive_players():
			if M.dist(p["pos"], l["pos"]) <= C.LEY_RADIUS:
				l["progress"][p["pid"]] = int(l["progress"].get(p["pid"], 0)) + C.LEY_FILL_PER_ROUND
		var need: int = C.LEY_TIER_FILL[l["tier"]]
		for pid in l["progress"].keys().duplicate():
			var cand := get_player(pid)
			if cand["alive"] and int(l["progress"][pid]) >= need and not _ley_contested_by_other(l, pid):
				l["depleted"] = true
				l["active"] = false
				var gained: int = C.QUARTZ_LEY_BASE + C.QUARTZ_LEY_PER_TIER * int(l["tier"])
				_gain_quartz(pid, gained)
				_ev("ley_completed", {"id": l["id"], "pid": pid, "tier": l["tier"],
					"quartz": gained, "pos": l["pos"].duplicate()})
				break
	# 圣杯：圈外掉血 + 惰性抽魔
	if grail["open"]:
		for p in alive_players():
			if M.dist(p["pos"], M.GRAIL_POS) > C.GRAIL_DOT_RADIUS:
				_damage_player(p, C.GRAIL_DOT_DAMAGE, -1, "grail_dot")
		for p in alive_players():
			if round - int(p["last_grail_hit"]) > C.GRAIL_IDLE_ROUNDS:
				p["mp_max"] = maxi(int(p["mp_max"]) - C.GRAIL_IDLE_MP_MAX_DRAIN, 0)
				p["mp"] = mini(int(p["mp"]), int(p["mp_max"]))
				_ev("mp_drained", {"pid": p["pid"], "mp_max": int(p["mp_max"])})
	# 同轮全灭 → 判和
	if alive_players().is_empty():
		result = "draw_mutual"
		_finish()


func _ley_contested(l: Dictionary) -> bool:
	var inside: Array = []
	for p in alive_players():
		if M.dist(p["pos"], l["pos"]) <= C.LEY_RADIUS:
			inside.append(p["pid"])
	return inside.size() >= 2


func _ley_contested_by_other(l: Dictionary, pid: int) -> bool:
	for p in alive_players():
		if p["pid"] != pid and M.dist(p["pos"], l["pos"]) <= C.LEY_RADIUS:
			return true
	return false


# ── 圣晶石与等级（肉鸽式成长核心） ──────────────────────────────────────────

func _gain_quartz(pid: int, amount: int) -> void:
	var p := get_player(pid)
	p["quartz"] = int(p["quartz"]) + amount
	_ev("quartz_gained", {"pid": pid, "amount": amount, "quartz": int(p["quartz"])})
	_maybe_level_up(pid)


func _maybe_level_up(pid: int) -> void:
	var p := get_player(pid)
	var cost: int = C.QUARTZ_LEVEL_BASE_COST + int(p["level"])
	while int(p["quartz"]) >= cost and p["pending_level"].is_empty():
		p["quartz"] = int(p["quartz"]) - cost
		p["level"] = int(p["level"]) + 1
		p["pending_level"] = {"options": _level_options(p)}
		_ev("level_up", {"pid": pid, "level": int(p["level"])})
		cost = C.QUARTZ_LEVEL_BASE_COST + int(p["level"])


## 三选一：保证 道具 / 属性 / 技能强化 各一档
func _level_options(p: Dictionary) -> Array:
	var opts: Array = []
	var items: Array = C.LOOT_POOL.duplicate()
	_knuth_shuffle(items)
	var item_id: String = items[0]
	opts.append({"cat": "item", "kind": item_id, "v": 0,
		"label": String(C.LOOT_NAMES[item_id])})
	var stats: Array = C.STAT_POOL.duplicate()
	_knuth_shuffle(stats)
	var stat: Dictionary = stats[0]
	opts.append({"cat": "stat", "kind": stat["kind"], "v": stat["v"],
		"label": "%s+%d" % [String(stat["kind"]), int(stat["v"])]})
	var skill: Dictionary = HGW2Kits.get_skill(HGW2Kits.get_kit(p["kit_id"]))
	var sg: Dictionary = p["skill_growth"]
	if skill.has("stealth"):
		opts.append({"cat": "skill", "kind": "stealth_move", "v": 2,
			"label": "隐身风行：隐身轮移动力+2"})
	else:
		var kinds := ["skill_dmg", "skill_cost", "skill_range"]
		_knuth_shuffle(kinds)
		var kk: String = kinds[0]
		var lbl := ""
		match kk:
			"skill_dmg": lbl = "%s：伤害+1" % String(skill["name"])
			"skill_cost": lbl = "%s：耗魔-1" % String(skill["name"])
			"skill_range": lbl = "%s：射程+1" % String(skill["name"])
		opts.append({"cat": "skill", "kind": kk, "v": 1, "label": lbl})
	return opts


func _apply_level_pick(pid: int, pick: int) -> void:
	var p := get_player(pid)
	var pend: Dictionary = p["pending_level"]
	var options: Array = pend.get("options", [])
	if options.is_empty():
		return
	if pick < 0 or pick >= options.size():
		pick = 0
	var chosen: Dictionary = options[pick]
	match String(chosen["cat"]):
		"item":
			if p["items"].size() < C.LOOT_INVENTORY_CAP:
				p["items"].append(String(chosen["kind"]))
			else:
				_apply_growth(p, {"kind": "hp_max", "v": 2})  # 背包满→转生命上限补偿
		"stat":
			_apply_growth(p, {"kind": chosen["kind"], "v": int(chosen["v"])})
		"skill":
			match String(chosen["kind"]):
				"skill_dmg": p["skill_growth"]["dmg"] = int(p["skill_growth"]["dmg"]) + 1
				"skill_cost": p["skill_growth"]["cost"] = int(p["skill_growth"]["cost"]) + 1
				"skill_range": p["skill_growth"]["range"] = int(p["skill_growth"]["range"]) + 1
				"stealth_move": p["skill_growth"]["stealth_move"] = int(p["skill_growth"]["stealth_move"]) + int(chosen["v"])
	p["pending_level"] = {}
	_ev("level_pick", {"pid": pid, "cat": chosen["cat"], "kind": chosen["kind"],
		"label": chosen["label"]})
	_maybe_level_up(pid)  # 晶石够可能连升


# ══ 杂项 ═══════════════════════════════════════════════════════════════════

func _guardian_by_id(gid: int) -> Dictionary:
	for g in guardians:
		if g["id"] == gid:
			return g
	return {}


# ── 物资 ────────────────────────────────────────────────────────────────────

func _random_loot_cell() -> Array:
	for i in 60:
		var cell := [_rng.randi_range(0, M.W - 1), _rng.randi_range(0, M.H - 1)]
		if not M.walkable(cell) or occupied(cell) or cell == M.GRAIL_POS:
			continue
		var taken := false
		for c in crates:
			if c["pos"] == cell:
				taken = true
				break
		if not taken:
			return cell
	return []


func _check_crate_pickup(pid: int) -> void:
	var p := get_player(pid)
	for c in crates.duplicate():
		if c["pos"] == p["pos"]:
			crates.erase(c)
			_gain_quartz(pid, C.QUARTZ_PER_CRATE)
			# 事件不含 pid——"标记消失"就是给其他人的全部情报
			_ev("crate_taken", {"pos": c["pos"].duplicate(), "zone": M.zone_of(c["pos"]),
				"quartz": C.QUARTZ_PER_CRATE})


func _use_item(p: Dictionary, item: String) -> void:
	if not p["items"].has(item):
		_ev("illegal_action", {"pid": p["pid"], "act": {"item": item}})
		return
	match item:
		"decoy":
			_ev("illegal_action", {"pid": p["pid"], "act": {"item": item}})  # 被动物品不可主动使用
		"scan":
			p["items"].erase(item)
			p["scan_until"] = round + C.LOOT_SCAN_ROUNDS
			_ev("scan_used", {"pid": p["pid"], "until": p["scan_until"]})
		"mana":
			p["items"].erase(item)
			p["mp"] = mini(int(p["mp"]) + C.LOOT_MANA_AMOUNT, int(p["mp_max"]))
			_ev("item_used", {"pid": p["pid"], "item": item})
		"heal":
			p["items"].erase(item)
			p["hp"] = mini(int(p["hp"]) + C.LOOT_HEAL_AMOUNT, int(p["hp_max"]))
			_ev("item_used", {"pid": p["pid"], "item": item})
		_:
			_ev("illegal_action", {"pid": p["pid"], "act": {"item": item}})


func _ev(type: String, fields: Dictionary = {}) -> void:
	var e := fields.duplicate()
	e["r"] = round
	e["t"] = type
	events.append(e)


func _knuth_shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


## 对局摘要（模拟器统计用）
func summary() -> Dictionary:
	var finals: Array = []
	for p in players:
		finals.append({"pid": p["pid"], "kit": p["kit_id"], "alive": p["alive"],
			"kills": p["kills"], "buffs": p["buffs"].duplicate(), "hp": p["hp"],
			"level": p["level"], "quartz": p["quartz"]})
	var deaths: Array = []
	for p in players:
		if not p["alive"]:
			deaths.append({"pid": p["pid"], "kit": p["kit_id"],
				"round": p["death_round"], "by": p["death_by"]})
	return {
		"rounds": round, "winner": winner, "result": result,
		"deaths": deaths,
		"final": finals,
		"event_count": events.size(),
	}
