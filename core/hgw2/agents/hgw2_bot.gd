## HGW2Bot — 启发式基线 agent（批量模拟用；观测同样只走 snapshot，遵守视野）
## 决策轮廓：终结目标（能杀就杀/能收圣杯就收）> 圣杯输出 > 守护怪 > 灵脉采集 > 保持安全距离。
## 不追求强度，追求"说得通的贪心"，作为校准基线。
class_name HGW2Bot
extends HGW2Agent

const M := preload("res://core/hgw2/hgw2_map.gd")


func choose_action(game: HGW2Game, pid: int) -> Dictionary:
	var snap: Dictionary = game.snapshot(pid)
	var p := game.get_player(pid)
	var act: Dictionary = {}
	# 灵脉奖励三选一：缺什么补什么（残血拿生命上限，缺魔拿魔力，否则输出/速度）
	if not snap["you"]["pending_level"].is_empty():
		act["level_pick"] = _pick_level(snap["you"]["pending_level"]["options"], p)
	# 候选格 = 可达格 + 原地，逐格打分
	var cells: Array = game.reachable_cells(pid) + [p["pos"].duplicate()]
	var best_cell: Array = p["pos"].duplicate()
	var best_score := -1e9
	for cell in cells:
		var s := _score_cell(game, snap, p, cell)
		if s > best_score:
			best_score = s
			best_cell = cell
	if best_cell != p["pos"]:
		act["move_to"] = best_cell
	# 移动后从新位置选行动（直接用 game 查询，apply_action 会复核合法性）
	var targets: Array = _targets_after_move(game, pid, best_cell)
	if not targets.is_empty():
		act["action"] = targets[0]  # 条目本身即动作字典（attack/skill/item 三种形状）
	return act


# ── 目标选择（移动后） ───────────────────────────────────────────────────────

func _targets_after_move(game: HGW2Game, pid: int, cell: Array) -> Array:
	var p := game.get_player(pid)
	var saved: Array = p["pos"]
	p["pos"] = cell
	var out: Array = []
	var my_dmg := game.eff_atk(p)
	var skill: Dictionary = game._eff_skill(p)
	var skill_dmg := my_dmg + int(skill.get("damage_bonus", 0))
	# 1) 敌方斩杀（技能够魔就用技能确保击杀）
	for t in game.attack_targets(pid):
		if t.has("player"):
			var e := game.get_player(t["player"])
			if int(e["hp"]) <= my_dmg or (int(e["hp"]) <= skill_dmg and int(p["mp"]) >= int(skill.get("cost", 99))):
				out.append(_attack_choice(t,e.pos,skill,int(e.hp)>my_dmg))
	# 2) 圣杯：能收就收，否则有输出就打
	if game.grail["open"] and game.M.dist(cell, M.GRAIL_POS) <= HGW2Config.GRAIL_ATTACK_RADIUS:
		if game.grail["hp"] <= my_dmg:
			out.append({"type": "attack", "target": {"grail": true}})
		else:
			out.append({"type": "attack", "target": {"grail": true}})
	# 3) 守护怪：能收走符咒优先；否则没别的目标时磨血
	var guardian_fallback := true
	for t in game.attack_targets(pid):
		if t.has("guardian"):
			var g := _find_guardian(game, t["guardian"])
			if not g.is_empty() and int(g["hp"]) <= my_dmg:
				out.append({"type": "attack", "target": t})
				guardian_fallback = false
	# 4) 普通输出：够魔且技能更疼就甩技能
	if out.is_empty():
		for t in game.attack_targets(pid):
			if t.has("player"):
				out.append(_attack_choice(t,game.get_player(t.player).pos,skill,int(p.mp)>=int(skill.get("cost",99))))
				break
	# 5) 无任何目标时磨守护怪（让符咒进入循环）
	if out.is_empty() and guardian_fallback:
		for t in game.attack_targets(pid):
			if t.has("guardian"):
				out.append({"type": "attack", "target": t})
				break
	# 6) 用物资：残血急救 / 缺魔回蓝 / 终局开扫描
	if out.is_empty():
		var its: Array = game.get_player(pid)["items"]
		var hp_r := float(p["hp"]) / float(maxi(1, int(p["hp_max"])))
		if its.has("heal") and hp_r < 0.5:
			out.append({"type": "item", "item": "heal"})
		elif its.has("mana") and int(p["mp"]) <= 1:
			out.append({"type": "item", "item": "mana"})
		elif its.has("scan") and game.grail["open"]:
			out.append({"type": "item", "item": "scan"})
	p["pos"] = saved
	return out


func _attack_choice(target: Dictionary, position: Array, skill: Dictionary, use_skill: bool) -> Dictionary:
	if not use_skill or skill.has("stealth"):
		return {"type":"attack","target":target}
	return {"type":"skill","target":{"cell":position.duplicate()} if skill.has("aoe") else target}

func _find_guardian(game: HGW2Game, gid: int) -> Dictionary:
	for g in game.guardians:
		if g["id"] == gid:
			return g
	return {}


# ── 走位打分 ────────────────────────────────────────────────────────────────

func _score_cell(game: HGW2Game, snap: Dictionary, p: Dictionary, cell: Array) -> float:
	var s := 0.0
	var my_pos: Array = cell
	# 危险规避：任何可见敌人一轮内能摸到就扣分（残血时权重大增）
	var danger := 0.0
	for e in snap["enemies"]:
		var ekit := HGW2Kits.get_kit(e["kit"])
		var reach := int(ekit["mov"]) + int(ekit["range"])  # 不追踪对方成长，够用
		var d := game.M.dist(e["pos"], my_pos)
		if d <= reach:
			danger += 1.0 + float(ekit["atk"]) * 0.5
	var hp_ratio := float(p["hp"]) / float(maxi(1, int(p["hp_max"])))
	s -= danger * (3.0 if hp_ratio < 0.4 else 1.0)
	# 终局：奔圣杯，站进 5 格攻击圈
	if snap["grail"]["open"]:
		var gd := game.M.dist(my_pos, M.GRAIL_POS)
		s += 6.0 - float(gd) * (1.0 if gd > HGW2Config.GRAIL_ATTACK_RADIUS else 0.5)
	else:
		# 中盘纲领：灵脉必争(已开>公告预站位) > 物资发育 > 守护怪 > 压向中心
		var best_obj := 1e9
		var best_kind := ""
		for l in snap["leylines"]:
			if l["active"] and not l["depleted"]:
				var d: int = -2 if int(l["my_progress"]) > 0 else game.M.dist(my_pos, l["pos"])  # 已在灌的灵脉粘住
				if d < best_obj:
					best_obj = d
					best_kind = "ley"
		var inv_full: bool = snap["you"]["items"].size() >= HGW2Config.LOOT_INVENTORY_CAP
		if not inv_full:
			for c in snap.get("crates", []):
				var d := game.M.dist(my_pos, c["pos"]) - 1  # 物资磁化：愿意绕一格路
				if d < best_obj:
					best_obj = d
					best_kind = "crate"
		for l in snap["leylines"]:
			if not l["active"] and not l["depleted"]:
				var d := game.M.dist(my_pos, l["pos"]) - 2  # 公告期预站位
				if d < best_obj:
					best_obj = d
					best_kind = "ley_wait"
		for g in snap["guardians"]:
			var d := game.M.dist(my_pos, g["pos"])
			if d < best_obj + 3:  # 守护怪稍微愿意绕一点路
				best_obj = d - 3
				best_kind = "guardian"
		s -= float(best_obj) * 0.8
		s += 2.5 if best_kind == "ley" else 0.0
		s += 1.5 if best_kind == "crate" else 0.0
		s += 1.0 if best_kind == "ley_wait" else 0.0
	# 站在灵脉圈内小奖励（灌进度）
	for l in snap["leylines"]:
		if l["active"] and not l["depleted"] and game.M.dist(my_pos, l["pos"]) <= HGW2Config.LEY_RADIUS:
			s += 3.0
	return s


# ┈ 升级三选一取舍：残血拿急救/生命，否则技能强化优先，再看攻击/速度 ┈
func _pick_level(options: Array, p: Dictionary) -> int:
	var hp_low := float(p["hp"]) / float(maxi(1, int(p["hp_max"]))) < 0.5
	for i in options.size():
		var o: Dictionary = options[i]
		if hp_low and o["cat"] == "item" and String(o["kind"]) == "heal":
			return i
		if hp_low and o["cat"] == "stat" and String(o["kind"]) == "hp_max":
			return i
	for i in options.size():
		if options[i]["cat"] == "skill":
			return i
	for i in options.size():
		var o2: Dictionary = options[i]
		if o2["cat"] == "stat" and (String(o2["kind"]) == "atk" or String(o2["kind"]) == "speed"):
			return i
	return 0
