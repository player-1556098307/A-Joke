## HGWAIController — 冬木战棋 AI（御主+从者双单位启发式）
class_name HGWAIController
extends RefCounted

func move_phase(gm: HGWGameManager, pid: int) -> void:
	if gm.get_phase() != HGWGameManager.Phase.MOVE or gm.get_current_player_id() != pid:
		return
	var p := gm.get_player(pid)
	# 从者：低血回防御主，否则按局势逼近（终局优先拦截敌方携带者）
	var sv := p.servant
	if sv.hp > 0 and sv.paralyzed == 0 and not sv.moved:
		var target := _pick_servant_target(gm, p)
		_move_toward(gm, sv, target)
	# 御主：远离最近敌从者；小圣杯阶段趋向圣杯/教会
	var ma := p.master
	if ma.hp > 0 and ma.paralyzed == 0 and not ma.moved:
		_move_master(gm, p, ma)
	gm.end_move_phase(pid)

func action_phase(gm: HGWGameManager, pid: int) -> void:
	if gm.get_phase() != HGWGameManager.Phase.ACTION or gm.get_current_player_id() != pid:
		return
	var p := gm.get_player(pid)
	var sv := p.servant
	# 低血从者 → 令咒急召回还（阈值约 40% 血量）
	if sv.hp > 0 and sv.hp <= maxi(3, int(sv.max_hp * 0.4)) and p.command_spells > 0 and not p.cs_used_this_night:
		gm.cast_command_spell(pid, HGWGameManager.CSKind.RECALL)
	# 射程内可选目标 → 用最高伤技能攻击
	if sv.hp > 0 and sv.paralyzed == 0 and not p.acted:
		var target := _best_attack_target(gm, p)
		if target != null and not p.cs_used_this_night and p.command_spells > 0:
			# 必胜之证：这一击能终结敌方单位（斩杀/斩首）时不留手
			var will_kill: bool = target.hp <= _expected_damage(gm, p, target)
			var is_master_kill: bool = target.kind == HGWGameManager.UnitKind.MASTER and target.hp <= _expected_damage(gm, p, target) + 1
			if will_kill or is_master_kill:
				gm.cast_command_spell(pid, HGWGameManager.CSKind.FORTUNE_WON)
		if not _try_attack(gm, p, pid):
			# 魔力不足且有令咒 → 魔力供给后再试
			if p.mana < 1 and p.command_spells > 0 and not p.cs_used_this_night:
				gm.cast_command_spell(pid, HGWGameManager.CSKind.MANA_SUPPLY)
				_try_attack(gm, p, pid)
			elif _try_self_buff(gm, p, pid):
				pass
			elif gm.submit_claim(pid):
				pass
			elif p.mana >= 1 and HGWMapGenerator.hex_distance(p.master.q, p.master.r, sv.q, sv.r) <= 2:
				# 注魔：行动换魔力，优于发呆
				gm.submit_inject(pid)
			elif gm.get_vessel().get("state") == "hidden":
				gm.submit_recon(pid)
			else:
				gm.submit_pass(pid)
		return
	gm.submit_pass(pid)

## 无攻击目标时释放可负担的增益类自我技能（影分身/圣盾/须佐等）
func _try_self_buff(gm: HGWGameManager, p: HGWGameManager.GWPlayer, pid: int) -> bool:
	var skills: Array = gm.get_self_skills(pid)
	for i in range(skills.size()):
		var s: Dictionary = skills[i]
		if not (s.has("clone") or s.has("infinite_shield") or s.has("invincible")):
			continue
		if int(s.get("cost", 0)) > p.mana:
			continue
		if s.has("infinite_shield") and p.servant.shield:
			continue
		if gm.submit_self_skill(pid, i):
			return true
	return false

## 预计对目标伤害（含相性/强化），供令咒决策
func _expected_damage(gm: HGWGameManager, p: HGWGameManager.GWPlayer, target: HGWGameManager.GWUnit) -> int:
	var dmg := HGWGameManager.BASIC_ATTACK_DAMAGE
	if target.is_servant():
		dmg += GrailWarKits.affinity_bonus(p.servant.char_class, target.char_class)
	dmg += p.servant.empower
	return dmg

## 当前最优攻击目标（供令咒时机判断，含圣杯携带者优先）
func _best_attack_target(gm: HGWGameManager, p: HGWGameManager.GWPlayer) -> HGWGameManager.GWUnit:
	var sv := p.servant
	var best_target: HGWGameManager.GWUnit = null
	for other in gm.get_alive_players():
		if other.player_id == p.player_id:
			continue
		for pair in [[other.master, HGWGameManager.UnitKind.MASTER], [other.servant, HGWGameManager.UnitKind.SERVANT]]:
			var u: HGWGameManager.GWUnit = pair[0]
			if u.hp <= 0 or _in_church_zone(gm, u):
				continue
			var dist := HGWMapGenerator.hex_distance(sv.q, sv.r, u.q, u.r)
			var rng_range: int = sv.atk_range + (1 if _on_highland(gm, sv) else 0)
			if _stealthed(gm, u) and dist > 1:
				continue
			if u.kind == HGWGameManager.UnitKind.MASTER and Vector2i(u.q, u.r) == gm.get_church_pos():
				continue
			if dist <= rng_range:
				if best_target == null or u.hp < best_target.hp or (u.kind == HGWGameManager.UnitKind.MASTER and best_target.kind != HGWGameManager.UnitKind.MASTER):
					best_target = u
	return best_target

## 教会中立区（3 格）内的单位不可被攻击
func _in_church_zone(gm: HGWGameManager, u: HGWGameManager.GWUnit) -> bool:
	var cp := gm.get_church_pos()
	if cp == Vector2i(9999, 9999):
		return false
	return HGWMapGenerator.hex_distance(u.q, u.r, cp.x, cp.y) <= HGWGameManager.CHURCH_ZONE

func _try_attack(gm: HGWGameManager, p: HGWGameManager.GWPlayer, pid: int) -> bool:
	var sv := p.servant
	# 自己在中立区内不可发起攻击（避免无效尝试刷日志）
	if _in_church_zone(gm, sv):
		return false
	var vessel: Dictionary = gm.get_vessel()
	var best_target: HGWGameManager.GWUnit = null
	var best_kind := 1
	for other in gm.get_alive_players():
		if other.player_id == p.player_id:
			continue
		for pair in [[other.master, HGWGameManager.UnitKind.MASTER], [other.servant, HGWGameManager.UnitKind.SERVANT]]:
			var u: HGWGameManager.GWUnit = pair[0]
			if u.hp <= 0 or _in_church_zone(gm, u):
				continue
			var dist := HGWMapGenerator.hex_distance(sv.q, sv.r, u.q, u.r)
			var rng_range: int = sv.atk_range + (1 if _on_highland(gm, sv) else 0)
			# 潜行目标只能贴脸
			if _stealthed(gm, u) and dist > 1:
				continue
			# 教会庇护
			if u.kind == HGWGameManager.UnitKind.MASTER and Vector2i(u.q, u.r) == gm.get_church_pos():
				continue
			if dist <= rng_range:
				# 优先级：敌方圣杯携带者 > 低血 > 御主
				var better := false
				if best_target == null:
					better = true
				elif u.kind == HGWGameManager.UnitKind.MASTER and vessel.get("state") == "carried" and vessel.get("carrier") == u.owner_id:
					better = true  # 截杀携带者
				elif u.hp < best_target.hp:
					better = true
				elif u.kind == HGWGameManager.UnitKind.MASTER and best_target.kind != HGWGameManager.UnitKind.MASTER:
					better = true
				if better:
					best_target = u
					best_kind = pair[1]
	if best_target == null:
		return false
	# 选可负担的最高伤技能
	var skills: Array = gm.get_attack_skills(p.player_id)
	var best_idx := -1
	var best_cost := -1
	for i in range(skills.size()):
		var s: Dictionary = skills[i]
		var rng2: int = int(s.get("range", sv.atk_range)) + (1 if _on_highland(gm, sv) else 0)
		var dist := HGWMapGenerator.hex_distance(sv.q, sv.r, best_target.q, best_target.r)
		if dist <= rng2 and int(s.get("cost", 1)) <= p.mana and int(s.get("damage", 1)) > best_cost:
			best_cost = int(s.get("damage", 1))
			best_idx = i
	return gm.submit_attack(pid, best_idx, best_target.owner_id, best_kind)

func _pick_servant_target(gm: HGWGameManager, p: HGWGameManager.GWPlayer) -> Vector2i:
	# 低血 → 己方御主
	if p.servant.hp <= 2:
		return Vector2i(p.master.q, p.master.r)
	var vessel: Dictionary = gm.get_vessel()
	# 终局：敌方携带小圣杯 → 从者在台座旁（中立区外）蹲守——占台座会堵死路径且区内不可攻击
	if vessel.get("state") == "carried" and vessel.get("carrier") != p.player_id:
		var ambush := _ambush_cell(gm, p)
		if ambush != Vector2i(9999, 9999):
			return ambush
		return Vector2i(0, 0)
	# 终局：我方携带 → 从者贴身护航（挡在御主旁）
	if vessel.get("state") == "carried" and vessel.get("carrier") == p.player_id:
		return Vector2i(p.master.q, p.master.r)
	# 常规：最近敌方单位（御主权重更高）
	var best := Vector2i(0, 0)
	var best_score := 999.0
	for other in gm.get_alive_players():
		if other.player_id == p.player_id:
			continue
		for pair in [[other.master, 2.0], [other.servant, 1.0]]:
			var u: HGWGameManager.GWUnit = pair[0]
			if u.hp <= 0:
				continue
			var d: int = HGWMapGenerator.hex_distance(p.servant.q, p.servant.r, u.q, u.r) - int(pair[1])
			if d < best_score:
				best_score = d
				best = Vector2i(u.q, u.r)
	# 无敌人可见时 → 最近龙脉驻留发育
	if best_score >= 999.0:
		var ley := _nearest_leyline(gm, p)
		if ley != Vector2i(9999, 9999):
			return ley
	return best

## 台座蹲守位：中立区外、贴台座、不占台座格（携杯者不受庇护，区外可射杀）
func _ambush_cell(gm: HGWGameManager, p: HGWGameManager.GWPlayer) -> Vector2i:
	var sv := p.servant
	var best := Vector2i(9999, 9999)
	var best_score := 9999.0
	var score_cur := _ambush_score(gm, sv.q, sv.r)
	best_score = score_cur
	best = Vector2i(sv.q, sv.r)
	for cell_pos: Vector2i in gm.get_reachable_cells(sv):
		var s2 := _ambush_score(gm, cell_pos.x, cell_pos.y)
		if s2 < best_score:
			best_score = s2
			best = cell_pos
	if best == Vector2i(sv.q, sv.r):
		return Vector2i(9999, 9999)
	return best

func _ambush_score(gm: HGWGameManager, q: int, r: int) -> float:
	var d: int = HGWMapGenerator.hex_distance(q, r, 0, 0)
	var s := float(d if d > 0 else 4) * 10.0
	if gm.get_church_pos() != Vector2i(9999, 9999) and HGWMapGenerator.hex_distance(q, r, gm.get_church_pos().x, gm.get_church_pos().y) <= HGWGameManager.CHURCH_ZONE:
		s += 60.0
	return s

## 最近龙脉格（未被我方驻留占用）
func _nearest_leyline(gm: HGWGameManager, p: HGWGameManager.GWPlayer) -> Vector2i:
	var best := Vector2i(9999, 9999)
	var best_d := 999
	for pos: Vector2i in gm.get_map_cells():
		var c = gm.get_map_cells()[pos]
		if c.is_void or not c.is_leyline:
			continue
		var d: int = HGWMapGenerator.hex_distance(p.servant.q, p.servant.r, pos.x, pos.y)
		if d < best_d:
			best_d = d
			best = pos
	return best

func _move_toward(gm: HGWGameManager, unit: HGWGameManager.GWUnit, target: Vector2i) -> void:
	var reachable := gm.get_reachable_cells(unit)
	if reachable.is_empty():
		return
	var best: Vector2i = Vector2i(unit.q, unit.r)
	var best_d := HGWMapGenerator.hex_distance(unit.q, unit.r, target.x, target.y)
	for cell: Vector2i in reachable:
		var d: int = HGWMapGenerator.hex_distance(cell.x, cell.y, target.x, target.y)
		if d < best_d:
			best_d = d
			best = cell
	if best != Vector2i(unit.q, unit.r):
		gm.submit_move(unit.owner_id, unit.kind, best.x, best.y)

func _move_master(gm: HGWGameManager, p: HGWGameManager.GWPlayer, ma: HGWGameManager.GWUnit) -> void:
	var vessel: Dictionary = gm.get_vessel()
	# 小圣杯现世后：未携带 → 趋向圣杯；已携带 → 趋向台座
	if vessel.get("state") == "at_church" or vessel.get("state") == "on_ground":
		_move_toward(gm, ma, vessel.get("pos"))
		return
	if vessel.get("state") == "carried" and vessel.get("carrier") == p.player_id:
		_move_toward(gm, ma, Vector2i(0, 0))
		return
	# 常规：远离最近敌从者，兼顾己方从者方向
	var reachable := gm.get_reachable_cells(ma)
	if reachable.is_empty():
		return
	var threat: HGWGameManager.GWUnit = null
	var threat_d := 999
	for other in gm.get_alive_players():
		if other.player_id == p.player_id:
			continue
		var d: int = HGWMapGenerator.hex_distance(ma.q, ma.r, other.servant.q, other.servant.r)
		if other.servant.hp > 0 and d < threat_d:
			threat_d = d
			threat = other.servant
	var best: Vector2i = Vector2i(ma.q, ma.r)
	var best_score := -999.0
	for cell: Vector2i in reachable:
		var score := 0.0
		if threat != null:
			score += float(HGWMapGenerator.hex_distance(cell.x, cell.y, threat.q, threat.r)) * 1.5
		score -= float(HGWMapGenerator.hex_distance(cell.x, cell.y, p.servant.q, p.servant.r)) * 0.4
		var c = gm.get_cell(cell.x, cell.y)
		if c != null and c.is_church:
			score += 1.0
		if c != null and c.is_leyline:
			score += 0.8
		if score > best_score:
			best_score = score
			best = cell
	if best != Vector2i(ma.q, ma.r):
		gm.submit_move(p.player_id, HGWGameManager.UnitKind.MASTER, best.x, best.y)

func _on_highland(gm: HGWGameManager, u: HGWGameManager.GWUnit) -> bool:
	var c = gm.get_cell(u.q, u.r)
	return c != null and c.terrain == HGWMapGenerator.Terrain.HIGHLAND

func _stealthed(gm: HGWGameManager, u: HGWGameManager.GWUnit) -> bool:
	if not u.is_servant() or gm.is_night_reveal():
		return false
	var c = gm.get_cell(u.q, u.r)
	return c != null and c.terrain == HGWMapGenerator.Terrain.FOREST
