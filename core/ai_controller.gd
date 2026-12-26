## 每场战斗独立决策。只读取公开场面，仍由 BattleSession 校验、扣费和结算。
class_name AIController
extends RefCounted

const Hands = preload("res://core/ai_hands.gd")
const Turn = preload("res://core/ai_tactics.gd")
const Plan = preload("res://core/ai_plans.gd")
const E = SkillEffect.EffectType
const T = SkillEffect.EffectTarget

var advanced: bool
var hands: Hands
var _recent: Array[Vector3i] = []
var _turns := {}
var _last := {}
var _tower: bool

func _init(doomsday := false, tower := false) -> void:
	advanced = doomsday
	_tower = tower
	hands = Hands.new(advanced)

func decide_gesture(player: PlayerState, participants: Array[int] = []) -> PlayerState.Gesture:
	if participants.is_empty():
		return [PlayerState.Gesture.ROCK,PlayerState.Gesture.SCISSORS,PlayerState.Gesture.PAPER].pick_random()
	return hands.choose(player.player_id,participants)

# 最近八次已确认行动，依次为出手者、主动攻击目标和出手者队伍。聚气也会让旧仇过期。
func observe_action(player: PlayerState, skill: SkillData, target: PlayerState) -> void:
	_turns[player] = _turns.get(player,0)+1
	if skill:
		_last[player] = skill.rule_name()
	var victim := -1
	if skill and target and player!=target:
		for effect in skill.effects:
			if effect.target==T.ENEMY_SINGLE and effect.effect_type!=E.HEAL:
				victim = target.player_id
				break
	_recent.append(Vector3i(player.player_id,victim,player.team_id))
	if _recent.size()>8:
		_recent.pop_front()

func _charge() -> Dictionary:
	return {"action":PlayerState.ActionType.CHARGE,"skill_index":-1,"target_id":-1}

func decide_action(player: PlayerState, alive_players: Array[PlayerState], distance_system: DistanceSystem) -> Dictionary:
	if player.knockdown_turns>0 or player.paralyze_turns>0:
		return _charge()
	var skills := player.get_all_skills()
	var usable := {}
	for i in skills.size():
		var skill := ActionRules.effective(player,skills[i])
		if player.skill_disabled_turns>0 and skill.rule_name()!="普攻":
			continue
		if ActionRules.cost_issue(player,skill).is_empty():
			usable[i] = skill
	if usable.is_empty():
		return _charge()
	var turn := Plan.new(player,alive_players,distance_system,advanced,_recent,skills)
	if turn.enemies.is_empty():
		return _charge()
	turn.prepare(_turns.get(player,0),_last.get(player,""),_tower)
	var best := _charge()
	var value := turn.charge
	for i: int in usable:
		var skill: SkillData = usable[i]
		var targeted := ActionRules.needs_target(skill)
		var all := ActionRules.targets_all(skill)
		var cost := ActionRules.hp_cost(player,skill)
		var expense := .09*skill.energy_cost + .22*int(skill.is_limited) + .85*cost
		var preference: float = turn.bias.get(skill.rule_name(),0.0)
		var offensive := targeted and skill.effects[0].target==T.ENEMY_SINGLE and skill.effects[0].effect_type!=E.HEAL
		var candidates: Array = turn.enemies if offensive else alive_players if targeted else [player]
		for target: PlayerState in candidates:
			if offensive and (turn.reach[target]<skill.min_range or turn.reach[target]>skill.max_range):
				continue
			if targeted and not ActionRules.target_issue(player,skill,target,distance_system,offensive).is_empty():
				continue
			var score := _score(turn,skill,target,all,targeted)
			if score<=0:
				continue
			if score<Turn.FINISH:
				score += preference
			score -= expense
			if score<=value:
				continue
			value = score
			best = {"action":PlayerState.ActionType.USE_SKILL,"skill_index":i,
				"target_id":-1 if all else target.player_id,"hp_paid":cost}
	return best

func _score(turn: Plan, skill: SkillData, target: PlayerState, all: bool, targeted: bool) -> float:
	var p := turn.actor
	var label := skill.rule_name()
	if all:
		return turn.area(skill)
	if label=="圣剑锻造":
		return _forge_value(turn,target)
	if label=="Around Caliburn":
		if not turn.friendly(target) or (target.damage_double_next and target.shield==-1):
			return -INF
		return 2.5 + .4*mini(target.energy,5) + (1.5 if target.hp<=2 else 0.0) - int(target.damage_double_next)
	if not targeted or turn.friendly(target):
		return _support(turn,skill,target)
	var damage := turn.damage(skill,target,false,advanced)
	if label=="普攻" and turn.reserve_basic(target,damage):
		return -INF
	var score := turn.attack(skill,target,false,damage)
	if score<=0:
		return score
	if advanced and not turn.hero.is_empty() and score<Turn.FINISH:
		score += turn.continuation(skill,target,damage)
	score += turn.area(skill,target)
	if score>=Turn.FINISH:
		return score
	for e in skill.effects:
		match e.effect_type:
			E.CLONE_SHIELD: score += 1.8
			E.UNLOCK_SKILL:
				if e.unlock_skill and not p.unlocked_skills.has(e.unlock_skill):
					score += 1.6
			E.UCHIHA_STANCE: score += .7
			E.FAIRY_TALE: score += 1.8
	if label=="飞雷神" and p.player_id in target.ftg_marked_by and target.hp>.5:
		score -= 2.0
	if label=="普攻" and turn.melee and p.energy<=1 and turn.hero not in ["big_herta","caster","shisui_new","herta"] and turn.priority[target]<1.0:
		score -= .6
	return score

func _support(turn: Turn, skill: SkillData, target: PlayerState) -> float:
	var p := turn.actor
	var label := skill.rule_name()
	var urgent := turn.risk+Turn.due(p)>=p.hp or p.hp<=p.get_max_hp()*.4
	match label:
		"漂泊九尾":
			var score := 2.0
			for other in turn.living:
				if other!=p:
					if turn.friendly(other) and other.hp<=7.5 and not other.nine_tails_invincible:
						return -INF
					score += (-10.0 if turn.friendly(other) else 4.5)
			return score
		"无限剑制":
			return 4.6 if not p.binding_field_turns else -INF
		"飞雷神拔除":
			for enemy in turn.enemies:
				if enemy.player_id in p.ftg_marked_by and enemy.paralyze_turns==0:
					return 3.0 if enemy.energy>=2 else 1.0
			return -INF
		"飞雷神聚":
			if p.ftg_marks==0 and p.energy==0 and turn.enemies.any(func(t): return t.hp<=.5 and t.shield==0):
				return 1.0
			return -INF
		"仲夏夜之梦":
			return 3.0 if urgent and p.shield==0 and not p.damage_double_next else -INF
		"变异军团":
			var count := 0
			for other in turn.living:
				if turn.friendly(other) and CharacterRegistry.tower_id(other.character) in ["克罗狄亚","异种"]:
					count += 1
			return .7 if count<(1 if p.is_zeus_phase2 else 2) else -INF
	for e in skill.effects:
		match e.effect_type:
			E.HEAL:
				var restore := minf(target.get_max_hp()-target.hp,e.value)
				if restore<=0:
					return -INF
				return restore + (3.0 if target.hp<=target.get_max_hp()*.4 or Turn.due(target)>=target.hp else 0.0)
			E.CLONE_SHIELD:
				if p.clone_count==0 and not p.immune_next_attack and p.shield==0:
					return 4.2 if urgent else 1.7
			E.SHIELD:
				if label=="神盾":
					return .45 if not p.shield else -INF
				if not p.shield:
					return e.value+1.2
	return -INF

# 夜幕是准备阶段的选择，确定本轮是否放弃伤害前先检查斩杀。
func wants_curtain(player: PlayerState, living: Array[PlayerState], seats: DistanceSystem) -> bool:
	if player.knockdown_turns>0 or player.energy==0:
		return true
	var turn := Turn.new(player,living,seats,advanced,_recent,player.get_all_skills())
	var fairy_ready := "于彼方点缀的梦之童话" not in player.limited_skills_used
	var break_guard := false
	for skill in turn.skills:
		if not ActionRules.cost_issue(player,skill).is_empty():
			continue
		for enemy in turn.enemies:
			if ActionRules.target_issue(player,skill,enemy,seats).is_empty():
				var damage := turn.damage(skill,enemy)
				if skill.rule_name()=="普攻" and (enemy.shield or enemy.clone_count or enemy.immune_next_attack):
					break_guard = true
				if damage>0 and (skill.is_limited or damage>=enemy.hp):
					return false
				if damage>0 and player.damage_double_next and (not advanced or turn.lethal or enemy.hp<=4):
					return false
	if break_guard or _last.get(player)=="仲夏夜之梦":
		return false
	return (player.hp<=3 and player.shield==0 and not player.damage_double_next) or (fairy_ready and player.energy<5)

func decide_dream_end_target(caster: PlayerState, alive_players: Array[PlayerState]) -> PlayerState:
	if caster.energy>=4 or not caster.team_id:
		return caster
	var best: PlayerState
	for p in alive_players:
		if p==caster or p.team_id!=caster.team_id or p.damage_double_next or RoundResolver.is_controlled(p):
			continue
		if not best or p.energy>best.energy or (p.energy==best.energy and p.hp<best.hp):
			best = p
	return best if best else caster

func decide_bell_action(player: PlayerState, alive_players: Array[PlayerState]) -> bool:
	if player.bell_count<=0 or RoundResolver.is_controlled(player) or player.counter_stance:
		return false
	if Turn.due(player)>=player.hp:
		return true
	for p in alive_players:
		if p==player or (player.team_id and p.team_id==player.team_id) or p.paralyze_turns or p.knockdown_turns:
			continue
		if player.bell_count>=2 or p.energy>=2 or p.damage_double_next or player.hp<=3:
			return true
	return false

func _forge_value(turn: Turn, source: PlayerState) -> float:
	if source==turn.actor or (turn.actor.team_id and not turn.friendly(source)):
		return -INF
	if not turn.friendly(source) and not turn.enemies.any(func(t): return t!=source and t.untargetable_turns==0):
		return -INF
	var value := 1.0 if turn.friendly(source) else -INF
	for skill in source.get_all_skills():
		if skill.energy_cost<=0 or skill.bell_cost or not skill.can_be_copied() or skill.rule_name()=="圣剑锻造":
			continue
		for e in skill.effects:
			if e.target==T.ENEMY_SINGLE and e.effect_type!=E.HEAL:
				value = maxf(value,4.5+minf(4,Turn.potential(skill,source)))
				break
	return value

func projection(player: PlayerState, living: Array[PlayerState], seats: DistanceSystem,
		only_source: PlayerState = null) -> Dictionary:
	var best := {}
	var value := 2.4
	for source in living:
		if source==player or (only_source and source!=only_source):
			continue
		for skill in source.get_all_skills():
			if skill.resource_path.is_empty() or skill.energy_cost>player.energy-1:
				continue
			var score := Turn.potential(skill,player)-.1*skill.energy_cost
			if score<=value or not ActionRules.projection_issue(player,skill).is_empty():
				continue
			if player.team_id and (ActionRules.targets_all(skill) or skill.rule_name()=="漂泊九尾"):
				continue
			if not ActionRules.available(player,skill,living,seats):
				continue
			value = score
			best = {"source":source,"path":skill.resource_path}
	return best

## 锻造时用实际施放者判合法目标，按卡斯特阵营评估收益，混战也不能让敌人打回自己。
func forge(caster: PlayerState, source: PlayerState, skills: Array, living: Array[PlayerState], seats: DistanceSystem) -> Dictionary:
	var turn := Turn.new(caster,living,seats,advanced,_recent)
	var best := {}
	var value := -INF
	for skill: SkillData in skills:
		var aimed := ActionRules.needs_target(skill)
		for target: PlayerState in (living if aimed else [source]):
			if aimed and not ActionRules.target_issue(source,skill,target,seats,true).is_empty():
				continue
			var score := -5.0
			if skill.rule_name()=="Around Caliburn":
				score = 3.0 if turn.friendly(target) else -5.0
			elif aimed and not turn.friendly(target):
				score = maxf(-4,turn.attack(skill,target) + turn.area(skill,target))
			elif not aimed and turn.friendly(source):
				score = _support(turn,skill,source)
			elif aimed:
				score = -100.0
			if best.is_empty() or score>value:
				value = score
				best = {"skill":skill,"id":target.player_id if aimed else -1}
	return best

func lake_target(caster: PlayerState, living: Array[PlayerState]) -> PlayerState:
	var best := caster
	var value := 0.0
	if caster.team_id:
		for ally in living:
			if ally.team_id!=caster.team_id or ally.energy>=ally.max_energy or RoundResolver.is_controlled(ally):
				continue
			for skill in ally.get_all_skills():
				if skill.energy_cost!=ally.energy+1 or ally.phantom_count<skill.phantom_cost or ally.bell_count<skill.bell_cost:
					continue
				var score := Turn.potential(skill,ally) * (2 if ally.damage_double_next else 1)
				if score>value:
					value = score
					best = ally
	return best

func wants_backtrack(player: PlayerState, players: Array[PlayerState], snapshot: Dictionary) -> bool:
	var benefit := 0.0
	for p in players:
		if not snapshot.states.has(p.player_id):
			continue
		var before: Dictionary = snapshot.states[p.player_id]
		var ally := p==player or (player.team_id and p.team_id==player.team_id)
		var restore: float = before.hp-p.hp
		restore += p.paralyze_turns-before.paralyze_turns + p.knockdown_turns-before.knockdown_turns
		restore += p.delayed_damages.size()-before.delayed_damages.size()
		if not p.is_alive and before.is_alive:
			restore += 6
		benefit += restore if ally else -restore
	# 低额伤害若连同对手的气与幻影一起恢复，双方会反复还原同一轮。
	if benefit<3 and player.hp>2:
		var source: int = snapshot.winner_id
		if advanced or CharacterRegistry.id_for(snapshot.states[source].character)=="shisui_new":
			return false
	return benefit>=1 and (benefit>=3 or player.phantom_count<3 or player.energy<3)

func wants_dodge(player: PlayerState, attacker: PlayerState, skill: SkillData, seats: DistanceSystem) -> bool:
	if player.invincible_turns or player.nine_tails_invincible or player.immune_next_attack:
		return false
	var turn := Turn.new(attacker,[],seats,advanced,[])
	var damage := turn.damage(skill,player)
	if damage>=player.hp or damage>=3.0:
		return true
	for e in skill.effects:
		if e.effect_type in [E.PARALYZE,E.KNOCKDOWN] and not player.bati_active:
			return true
	return damage>0 and (player.hp<=player.get_max_hp()*.5 or (advanced and damage>=2))

func dance_targets(player: PlayerState, living: Array[PlayerState]) -> Array[int]:
	var order: Array[PlayerState] = []
	var hits := {}
	for p in living:
		if p==player or p.untargetable_turns or (player.team_id and player.team_id==p.team_id):
			continue
		if p.invincible_turns or p.nine_tails_invincible:
			continue
		var attempts := ceili((p.hp+maxi(0,p.shield))/maxf(.1,2+player.damage_bonus_basic-p.damage_reduction))
		hits[p] = attempts+p.clone_count+int(p.immune_next_attack)+int(p.shield==-1)
		order.append(p)
	order.sort_custom(func(a,b): return hits[a]<hits[b] if hits[a]!=hits[b] else a!=b and a.player_id==player.skill_target_id)
	var result: Array[int] = []
	for p in order:
		for i in mini(hits[p],4-result.size()):
			result.append(p.player_id)
	if not result.is_empty():
		while result.size()<4:
			result.append(result.back())
	return result
