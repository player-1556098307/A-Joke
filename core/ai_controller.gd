## AI控制器 — 非人类玩家（AI）的决策逻辑
## 手势随机选择，技能按条件筛选后随机使用，无可用技能时自动充能
## 支持钟消耗、招架决策、限定技使用、血付选择、迈特凯八门策略
class_name AIController
extends RefCounted

## 随机选择手势：ROCK/SCISSORS/PAPER 等概率
func decide_gesture(_player: PlayerState) -> PlayerState.Gesture:
	var options := [
		PlayerState.Gesture.ROCK,
		PlayerState.Gesture.SCISSORS,
		PlayerState.Gesture.PAPER
	]
	return options[randi() % 3]

# 一次决策内共享同一份技能顺序和敌方名单。变身、夺舍或解锁后，下一次决策重新取值。
class Turn:
	var actor: PlayerState
	var living: Array[PlayerState]
	var enemies: Array[PlayerState] = []
	var seats: DistanceSystem
	var skills: Array[SkillData]

	func _init(player: PlayerState, players: Array[PlayerState], distances: DistanceSystem) -> void:
		actor = player
		living = players
		seats = distances
		skills = player.get_all_skills()
		for other in players:
			if other.player_id != actor.player_id and (not actor.team_id or other.team_id != actor.team_id):
				enemies.append(other)

	func index(label: String) -> int:
		for i in skills.size():
			if skills[i].rule_name() == label:
				return i
		return -1

## 策略仅提出行动偏好。确认原始技能索引、实际招式、目标与血付后再交给结算器。
func decide_action(
	player: PlayerState,
	alive_players: Array[PlayerState],
	distance_system: DistanceSystem
) -> Dictionary:
	if player.knockdown_turns > 0:
		return _charge()
	var turn := Turn.new(player,alive_players,distance_system)
	var move := _hero_move(turn)
	if move.is_empty():
		var tower_id := CharacterRegistry.tower_id(player.character)
		if not tower_id.is_empty():
			move = _tower_move(turn,tower_id)
	if move.is_empty():
		move = _default_move(turn)
	if move.action == PlayerState.ActionType.USE_SKILL:
		if move.skill_index < 0 or move.skill_index >= turn.skills.size():
			return _charge()
		var skill := ActionRules.effective(player,turn.skills[move.skill_index])
		var target: PlayerState
		for candidate in alive_players:
			if candidate.player_id == move.target_id:
				target = candidate
				break
		if not ActionRules.valid_choice(player,skill,target,alive_players,distance_system):
			return _charge()
		move.hp_paid = ActionRules.hp_cost(player,skill)
	return move

func _charge() -> Dictionary:
	return {"action":PlayerState.ActionType.CHARGE,"skill_index":-1,"target_id":-1}

func _use(slot: int, target_id: int) -> Dictionary:
	return {"action":PlayerState.ActionType.USE_SKILL,"skill_index":slot,"target_id":target_id}

# 顺序决定优先级，数值是 AI 出手所需的最低气。实际费用仍由 ActionRules 校验。
func _attack(turn: Turn, priorities: Dictionary) -> Dictionary:
	for label: String in priorities:
		if turn.actor.energy < priorities[label]:
			continue
		var slot := turn.index(label)
		if slot < 0:
			continue
		var skill := turn.skills[slot]
		var target := _pick_best_target(turn.actor,skill,turn.enemies,turn.seats)
		if target >= 0:
			return _use(slot,target)
	return {}

func _hero_move(turn: Turn) -> Dictionary:
	var player := turn.actor
	match CharacterRegistry.id_for(player.character):
		"mightgai":
			var order := {"夜凯":5,"昼虎":5,"夕象":1} if player.clone_count > 0 else {"昼虎":5,"夜凯":5,"夕象":1}
			if "夜凯" in player.limited_skills_used:
				order.erase("夜凯")
			if player.clone_count == 0:
				order["分身"] = 2
			return _attack(turn,order)
		"minato":
			return _minato(turn)
		"xiye":
			return _attack(turn,{"第七圣典·断罪死":6,"原理血戒·断头台":4,"普攻":1})
		"emiya":
			return _emiya(turn)
		"edohashirama":
			return _edo_hashirama(turn)
		"izuna":
			if player.hp <= player.character.max_hp * .5:
				return _attack(turn,{"宇智波流":2,"火遁·豪火球":2,"普攻":1})
			return _attack(turn,{"火遁·豪火球":2,"普攻":1})
		"shisui_new":
			if player.phantom_count >= 3:
				return _attack(turn,{"日影舞":3,"普攻":1})
			var basic := _attack(turn,{"普攻":1})
			return _charge() if basic.is_empty() else basic
		"big_herta":
			return _attack(turn,{"魔法":3,"普攻":1})
		"oberon":
			if not player.night_curtain_active:
				return _attack(turn,{"于彼方点缀的梦之童话":5,"普攻":1})
			var midsummer := turn.index("仲夏夜之梦")
			if midsummer >= 0 and player.energy >= 1 and player.hp <= 3 and player.shield == 0 and not player.damage_double_next:
				return _use(midsummer,player.player_id)
			return _charge()
		"caster":
			return _caster(turn)
	return {}

func _minato(turn: Turn) -> Dictionary:
	var player := turn.actor
	var nine_tails := turn.index("漂泊九尾")
	if nine_tails >= 0 and player.energy >= 5:
		return _use(nine_tails,player.player_id)
	var move := _attack(turn,{"螺旋丸":2,"飞雷神":0} if player.ftg_marks >= 1 else {"螺旋丸":2})
	if not move.is_empty():
		return move
	if player.ftg_marks == 0 and player.energy == 0 and turn.enemies.any(func(p): return p.hp <= .5 and p.shield == 0):
		var replenish := turn.index("飞雷神聚")
		if replenish >= 0:
			return _use(replenish,player.player_id)
	if not player.ftg_marked_by.is_empty():
		var remove := turn.index("飞雷神拔除")
		if remove >= 0:
			return _use(remove,player.player_id)
	if player.energy < 2 and turn.index("螺旋丸") >= 0:
		return _charge()
	return _attack(turn,{"普攻":1})

func _caster(turn: Turn) -> Dictionary:
	var player := turn.actor
	if player.energy >= 3:
		# 锻造优先交给技能最多的队友，混战可选其他玩家。加护只选气最多的队友或自己。
		var forge := turn.index("圣剑锻造")
		var buff := turn.index("Around Caliburn")
		var smith: PlayerState
		var ally: PlayerState
		var most := -1
		for p in turn.living:
			if p.player_id == player.player_id or (player.team_id and p.team_id != player.team_id):
				continue
			if forge >= 0:
				var count := p.get_all_skills().size()
				if count > most:
					most = count
					smith = p
			if player.team_id and (not ally or p.energy > ally.energy):
				ally = p
		if smith:
			return _use(forge,smith.player_id)
		if buff >= 0:
			return _use(buff,ally.player_id if ally else player.player_id)
	return _attack(turn,{"普攻":1})

func _edo_hashirama(turn: Turn) -> Dictionary:
	var player := turn.actor
	var giant := turn.index("仙法·真数千手")
	if giant >= 0 and player.energy >= 4:
		return _use(giant,player.player_id)
	if player.energy >= 2:
		var gate := _attack(turn,{"明神门":2})
		if not gate.is_empty():
			return gate
		for label in ["木人之术","仙法·树界降诞"]:
			var slot := turn.index(label)
			if slot < 0:
				continue
			var skill := ActionRules.effective(player,turn.skills[slot])
			if label == "木人之术" and ActionRules.targets_all(skill) and ActionRules.available(player,skill,turn.enemies,turn.seats):
				return _use(slot,-1)
			var target := _pick_best_target(player,skill,turn.enemies,turn.seats)
			if target >= 0:
				return _use(slot,target)
	return _attack(turn,{"普攻":1})

func _emiya(turn: Turn) -> Dictionary:
	var player := turn.actor
	if player.binding_field_turns == 0 and player.energy >= 3:
		var field := turn.index("无限剑制")
		if field >= 0:
			return _use(field,player.player_id)
	# 结界优先选择低耗招式，同耗气时选择伤害较高的一招。
	var best := -1
	for i in turn.skills.size():
		var skill := turn.skills[i]
		if skill.rule_name() in ["投影","无限剑制","普攻"] or skill.is_passive or player.energy < skill.energy_cost:
			continue
		if not ActionRules.available(player,skill,turn.enemies,turn.seats):
			continue
		if best < 0 or skill.energy_cost < turn.skills[best].energy_cost or (
				skill.energy_cost == turn.skills[best].energy_cost and _skill_damage(skill) > _skill_damage(turn.skills[best])):
			best = i
	if best >= 0:
		var target := _pick_best_target(player,turn.skills[best],turn.enemies,turn.seats)
		if target >= 0:
			return _use(best,target)
	if player.projected_skill and not player.projected_used_this_round and player.energy >= player.projected_skill.energy_cost:
		var projected := turn.index(player.projected_skill.skill_name)
		if projected >= 0:
			var target := _pick_best_target(player,player.projected_skill,turn.enemies,turn.seats)
			if target >= 0:
				return _use(projected,target)
	if player.energy == 1 and turn.index("伪·螺旋剑") >= 0 and not turn.enemies.any(
			func(p): return p.hp <= 1 and turn.seats.get_distance(player.player_id,p.player_id) == 1):
		return _charge()
	return _attack(turn,{"伪·螺旋剑":2,"普攻":1})

## 依据尖塔模板区分策略。未命中特殊偏好时沿用通用决策。
func _tower_move(turn: Turn, label: String) -> Dictionary:
	var player := turn.actor
	match label:
		"宙斯（幻象）","宙斯（幻象·二阶段）":
			return _zeus(turn,label == "宙斯（幻象·二阶段）")
		"铁盾兵","石像鬼":
			var shield := turn.index("举盾" if label == "铁盾兵" else "石化皮肤")
			if shield >= 0 and player.shield == 0 and player.energy >= 1:
				return _use(shield,player.player_id)
		"医疗兵":
			var heal := turn.index("治疗")
			if heal >= 0 and player.energy >= 2:
				var wounded: Array[PlayerState] = []
				for p in turn.living:
					var friendly := p.team_id == player.team_id if player.team_id else p.player_id == player.player_id
					if friendly and p.hp < p.character.max_hp:
						wounded.append(p)
				wounded.sort_custom(func(a,b): return a.hp < b.hp)
				if not wounded.is_empty() and ActionRules.in_range(player,turn.skills[heal],wounded[0],turn.seats):
					return _use(heal,wounded[0].player_id)
		"爆破手":
			return _attack(turn,{"自爆":2,"普攻":1})
		"术师":
			return _attack(turn,{"麻痹术":2,"普攻":1})
		"狂战士":
			return _attack(turn,{"重劈":2,"普攻":1})
		"影刃":
			return _attack(turn,{"暗杀":2,"普攻":1})
		"漩涡鸣人（仙人模式）":
			return _attack(turn,{"仙法·超大玉螺旋丸":2,"蛙组手":2,"普攻":1})
		"破败王者（怒）","司马懿（狂）":
			return _attack(turn,{"普攻":1})
		_:
			return {}
	return _attack(turn,{"普攻":1})

func _zeus(turn: Turn, phase_two: bool) -> Dictionary:
	var player := turn.actor
	if player.hp <= 25 and not player.zeus_judgement_used:
		var judge := turn.index("神大罚")
		if judge >= 0:
			var best: PlayerState
			for enemy in turn.enemies:
				if enemy.is_alive and enemy.hp > (best.hp if best else -1.0):
					best = enemy
			if best:
				return _use(judge,best.player_id)
	var move := _attack(turn,{"神罚":1})
	if not move.is_empty():
		return move
	if player.action_points > 0:
		var minion := "克罗狄亚" if phase_two else "异种"
		var existing := 0
		for p in turn.living:
			if p.team_id == player.team_id and CharacterRegistry.tower_id(p.character) == minion:
				existing += 1
		var summon := turn.index("变异军团")
		if summon >= 0 and existing < (1 if phase_two else 2):
			return _use(summon,player.player_id)
		var shield := turn.index("神盾")
		if shield >= 0 and player.shield == 0:
			return _use(shield,player.player_id)
	return _charge()

# 没有专用招式时一次收集可用索引、最高伤害和斩杀机会。保留原顺序以稳定随机选取。
func _default_move(turn: Turn) -> Dictionary:
	var player := turn.actor
	var usable: Array[int] = []
	var hits: Array[int] = []
	var finish := false
	var best := 0.0
	var power := 2.0 if player.damage_double_next else 1.0
	for i in turn.skills.size():
		var skill := turn.skills[i]
		if player.energy < skill.energy_cost or player.bell_count < skill.bell_cost:
			continue
		if skill.is_limited and skill.skill_name in player.limited_skills_used:
			continue
		if skill.skill_name in ["治疗","恢复"] and player.hp > player.get_max_hp()*.35:
			continue
		if not ActionRules.available(player,skill,turn.living,turn.seats):
			continue
		usable.append(i)
		var damage := _skill_damage(skill)
		if damage <= 0:
			continue
		if damage > best:
			best = damage
			hits.clear()
		if damage == best:
			hits.append(i)
		if not finish:
			for target in turn.enemies:
				if target.hp+maxi(0,target.shield) <= damage*power and ActionRules.target_issue(player,skill,target,turn.seats).is_empty():
					finish = true
					break

	if usable.is_empty():
		return _charge()
	# 组队围攻最后一名敌人时，只有现有招式无法破盾才考虑蓄力。
	var last_opponent := player.team_id != 0 and turn.enemies.size() == 1
	var blocked := turn.enemies.size() == 1 and turn.enemies[0].shield >= best*power
	if best > 0 and not finish and (blocked or (not last_opponent and player.hp > 2 and randf() < .64)):
		for next in turn.skills:
			if next.is_passive or next.energy_cost != player.energy+1:
				continue
			var damage := _skill_damage(next)
			if damage <= best or (blocked and damage*power == turn.enemies[0].shield):
				continue
			if next.is_limited and next.skill_name in player.limited_skills_used:
				continue
			if next.ftg_cost > player.ftg_marks or next.phantom_cost > player.phantom_count or next.bell_cost > player.bell_count:
				continue
			if turn.enemies.any(func(p): return ActionRules.target_issue(player,next,p,turn.seats).is_empty()):
				return _charge()

	var chosen: int = hits.pick_random() if not hits.is_empty() and (finish or player.hp > 2) else usable.pick_random()
	var skill := turn.skills[chosen]
	var target_id := -1
	if ActionRules.needs_target(skill):
		var valid := turn.living.filter(func(p): return ActionRules.target_issue(player,skill,p,turn.seats).is_empty())
		if not valid.is_empty():
			valid.sort_custom(func(a,b): return a.hp < b.hp)
			target_id = valid[0].player_id
	return _use(chosen,target_id)

## 能兑现双倍伤害、限定技或直接击倒时保留攻击。否则趁夜幕蓄气或补盾。
func wants_curtain(player: PlayerState, living: Array[PlayerState], seats: DistanceSystem) -> bool:
	if player.knockdown_turns>0 or player.energy==0: return true
	for skill in player.get_all_skills():
		var damage := _skill_damage(skill)
		if damage<=0: continue
		var id := _pick_best_target(player,skill,living,seats)
		if id<0 or id==player.player_id: continue
		if player.damage_double_next or skill.is_limited: return false
		for p in living:
			if p.player_id==id and p.hp+maxi(0,p.shield)<=damage: return false
	var fairy := "于彼方点缀的梦之童话"
	return (player.hp<=3 and player.shield==0) or (fairy not in player.limited_skills_used and player.energy<5)

## 奥伯龙·梦之终结目标选择（AI自动决策）
## 优先标记即将放大招的自己，否则优先交给有气的队友。
func decide_dream_end_target(
	caster: PlayerState,
	alive_players: Array[PlayerState]
) -> PlayerState:
	if caster.energy >= 4 or not caster.team_id:
		return caster
	var best: PlayerState
	for p in alive_players:
		if p.player_id == caster.player_id or p.team_id != caster.team_id:
			continue
		if not best or p.energy > best.energy or (p.energy == best.energy and p.hp < best.hp):
			best = p
	return best if best else caster

## 估算技能伤害（用于结界技能比较优先级）
func _skill_damage(skill: SkillData) -> float:
	var dmg: float = 0.0
	for effect in skill.effects:
		if effect.effect_type in [
			SkillEffect.EffectType.DAMAGE,
			SkillEffect.EffectType.TRUE_DAMAGE,
			SkillEffect.EffectType.PIERCE_DAMAGE,
		]:
			dmg = max(dmg, effect.value)
	return dmg

## 选择最佳目标（最低HP的敌人，排除队友）
func _pick_best_target(player: PlayerState, skill: SkillData, others: Array[PlayerState], distance_system: DistanceSystem) -> int:
	if not ActionRules.cost_issue(player,skill).is_empty():
		return -1
	var valid: Array[PlayerState] = []
	for other in others:
		# 防御性过滤：排除队友（塔模式 team_id != 0 时同队不打）
		if player.team_id != 0 and other.team_id == player.team_id:
			continue
		if ActionRules.target_issue(player,skill,other,distance_system).is_empty():
			valid.append(other)
	if valid.size() == 0:
		return -1
	# 优先攻击低HP目标
	valid.sort_custom(func(a, b): return a.hp < b.hp)
	return valid[0].player_id

## 招架决策：END_PHASE阶段有钟时是否消耗钟进入防反（招架）
## 策略：HP越低越倾向招架（低血量时招架减半伤害收益高），钟多时更倾向使用
func decide_bell_action(player: PlayerState, alive_players: Array[PlayerState]) -> bool:
	if player.bell_count <= 0:
		return false
	var hp_ratio: float = player.hp / player.character.max_hp
	return hp_ratio <= .35 or (hp_ratio <= .6 and player.bell_count >= 2) or player.bell_count >= 3
