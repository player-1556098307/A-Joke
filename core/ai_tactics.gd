## 一次行动的只读估算。只保留本次决策的技能和威胁，变招、夺舍和解锁后重新读取。
extends RefCounted

const E = SkillEffect.EffectType
const T = SkillEffect.EffectTarget
const FINISH := 16.0

var actor: PlayerState
var living: Array[PlayerState]
var enemies: Array[PlayerState] = []
var seats: DistanceSystem
var skills: Array[SkillData]
var hero: String
var advanced: bool
var risk := 0.0
var pressure := {}
var priority := {}
var identity := {}
var reach := {}
var incoming := {}
var lethal: PlayerState
var melee := false

# 末日只保留当前候选第一击的结果，不复制 PlayerState 或调用结算器。
var after_shield: int
var after_clones: int
var after_immune: bool
var after_parry: bool
var after_double: bool
var after_energy: int
var after_stun: bool
var after_mark: bool
var after_phantoms: int

func _init(player: PlayerState, players: Array[PlayerState], distances: DistanceSystem,
		doomsday: bool, recent: Array[Vector3i], actions: Array[SkillData] = []) -> void:
	actor = player
	living = players
	seats = distances
	advanced = doomsday
	skills = actions
	hero = CharacterRegistry.id_for(actor.character)
	for p in living:
		if friendly(p) or not p.is_alive or p.hp<=0:
			continue
		enemies.append(p)
		identity[p] = CharacterRegistry.id_for(p.character)
		reach[p] = seats.get_distance(p.player_id,actor.player_id)
		var danger := _threat(p)
		pressure[p] = danger
		risk = maxf(risk,danger)
		priority[p] = minf(danger,6.0)*(.32 if advanced else .17) + 1.0/maxf(1,p.hp)
	melee = not actor.team_id and enemies.size()>=2
	# 只记录主动单点，群伤、反击不算挑衅。已还击就结束警告，避免无限追仇。
	for target in enemies:
		var times := 0
		for i in range(recent.size()-1,-1,-1):
			var hit := recent[i]
			if hit.x == actor.player_id and hit.y == target.player_id:
				break
			if hit.y == target.player_id and actor.team_id and hit.z == actor.team_id:
				priority[target] += 2.5 if i>=recent.size()-3 else .6
				break
			if hit.x == target.player_id and hit.y == actor.player_id:
				times += 1
		if melee and times>=2:
			priority[target] += 3.0

func friendly(p: PlayerState) -> bool:
	return p.player_id==actor.player_id or (actor.team_id!=0 and actor.team_id==p.team_id)

## 威胁和投影预筛共用一个粗估，逐段防御只在实际选招时计算。
static func potential(skill: SkillData, user: PlayerState, control := true) -> float:
	var power := 0.0
	for e in skill.effects:
		match e.effect_type:
			E.DAMAGE,E.TRUE_DAMAGE,E.PIERCE_DAMAGE,E.FROG_KATA,E.DELAYED_DAMAGE,E.SUSANOO_SLASH:
				power += e.value
			E.PARALYZE,E.KNOCKDOWN:
				if control:
					power += e.value
			E.HIANO_KAGEROHI: power += 6 if user.energy>=4 else 3
			E.SUSANOO_SPIRAL,E.MAGIC: power += 3
			E.SUSANOO_NINETY_NINE: power += 4
			E.HIROARI,E.DEATH_SENTENCE,E.ZEUS_JUDGEMENT: power += 8
			E.NINE_TAILS: power += 7.5
			E.HEAL,E.SWORD_FORGE: power += 2
			E.SHIELD: power += 3 if e.value==-1 else e.value
			E.CLONE_SHIELD: power += 1.5
	return power

func _threat(enemy: PlayerState) -> float:
	if enemy.paralyze_turns>0 or enemy.knockdown_turns>0:
		return 0.0
	var peak := 0.0
	var dist: int = reach[enemy]
	var full_power: bool = identity[enemy]=="xiye" and enemy.hp>=enemy.get_max_hp()
	var worst := 0.0
	for base in enemy.get_all_skills():
		if enemy.energy<base.energy_cost and not base.can_pay_with_hp:
			continue
		var skill := ActionRules.effective(enemy,base) if enemy.energy>=4 or enemy.clone_count else base
		var label := skill.rule_name()
		if (dist<skill.min_range or dist>skill.max_range) and label!="漂泊九尾":
			continue
		if label=="投影" or skill.ftg_cost>enemy.ftg_marks or skill.phantom_cost>enemy.phantom_count or skill.bell_cost>enemy.bell_count:
			continue
		if (skill.can_pay_with_hp or label in ["神大罚","分身"]) and not ActionRules.cost_issue(enemy,skill).is_empty():
			continue
		var power := potential(skill,enemy,not actor.bati_active)
		if label=="普攻":
			power += enemy.fury_marks + .5*enemy.phantom_count
		peak = maxf(peak,power)
		if advanced and power>0:
			var harm := _reply_damage(enemy,skill,label,full_power)
			if harm>worst:
				worst = harm
				if harm>=actor.hp and harm>incoming.get(lethal,0.0):
					lethal = enemy
				incoming[enemy] = worst
	if enemy.night_curtain_active:
		peak = 0
	if enemy.glory_unlocked and enemy.energy>=4:
		peak += 2
	if enemy.force_win_next_round:
		peak += 3
	if actor.jiedu_by.has(enemy.player_id):
		peak += 1
	if full_power:
		peak *= 2
	return peak * (2 if enemy.damage_double_next else 1)

# 预测对手获得下一次行动时的直接威胁。控制、治疗和未来几轮的延伤不算当场击杀。
func _reply_damage(enemy: PlayerState, skill: SkillData, label: String, full_power: bool) -> float:
	if enemy.night_curtain_active or skill.effects.is_empty():
		return 0.0
	var e := skill.effects[0]
	var n := 1
	var raw := e.value
	match e.effect_type:
		E.HIANO_KAGEROHI: n = 6 if enemy.energy>=4 else 3
		E.SUSANOO_SPIRAL: n = 3
		E.SUSANOO_NINETY_NINE,E.HIROARI: n = 4
		E.MAGIC: raw = 2
		E.DAMAGE,E.TRUE_DAMAGE,E.PIERCE_DAMAGE,E.FROG_KATA,E.SUSANOO_SLASH: pass
		_: return 0.0
	var pierce := e.effect_type==E.PIERCE_DAMAGE
	if not pierce and (actor.invincible_turns>1 or actor.nine_tails_invincible):
		return 0.0
	if label=="普攻":
		raw += .5*enemy.phantom_count
	if identity[enemy]=="xiye":
		raw += RoundResolver.agent_bonus(enemy,actor)
		if full_power:
			raw *= 2
	if identity[enemy]=="big_herta" and enemy.player_id in actor.jiedu_by:
		raw += 1
	n -= int(actor.immune_next_attack)
	if pierce:
		return raw*n*(2 if enemy.damage_double_next else 1)
	var ignores_shield := e.effect_type in [E.TRUE_DAMAGE,E.FROG_KATA]
	n -= actor.clone_count + int(actor.shield==-1 and not ignores_shield)
	if n<=0:
		return 0
	if not ignores_shield:
		raw += enemy.damage_bonus_basic
	var amount := raw*n
	if enemy.damage_double_next and not actor.clone_count and actor.shield!=-1:
		amount += raw
	if not ignores_shield:
		amount -= maxi(0,actor.shield)+n*actor.damage_reduction
	if label=="普攻":
		amount += enemy.fury_marks
	if e.effect_type==E.MAGIC and amount>0:
		amount += 2
	return maxf(0,amount)

static func due(p: PlayerState) -> float:
	if p.delayed_damages.is_empty() or p.invincible_turns>0 or p.nine_tails_invincible:
		return 0
	var immune := p.immune_next_attack
	var blocked := p.clone_count + int(p.shield==-1)
	var parry := RoundResolver.can_counter(p)
	var shield := maxi(0,p.shield)
	var damage := 0.0
	for entry in p.delayed_damages:
		if entry.trigger_in<=1:
			if immune:
				immune = false
			elif parry:
				parry = false
				damage += maxf(0,DamageHit.parried(entry.damage)-p.damage_reduction)
			elif blocked>0:
				blocked -= 1
			else:
				damage += maxf(0,entry.damage-shield-p.damage_reduction)
				shield = maxi(0,shield-ceili(entry.damage))
	return damage

# 一个技能各段逐次消耗免伤、分身和盾，仅修改局部变量。暴击不计入必杀。
func damage(skill: SkillData, p: PlayerState, splash := false, remember := false, follow := false) -> float:
	if actor.night_curtain_active:
		return 0
	var label := skill.rule_name()
	var shield := after_shield if follow else p.shield
	var clones := after_clones if follow else p.clone_count
	var immune := after_immune if follow else p.immune_next_attack
	var parry := after_parry if follow else RoundResolver.can_counter(p) or (p.uchiha_stance and not RoundResolver.is_controlled(p))
	var doubled := after_double if follow else actor.damage_double_next
	var total := 0.0
	for e in skill.effects:
		if (e.target==T.ENEMY_SPLASH)!=splash:
			continue
		var raw := e.value
		var kind := e.effect_type
		var hits := 1
		match kind:
			E.HIANO_KAGEROHI: hits = 6 if (after_energy if follow else actor.energy)>=4 else 3
			E.SUSANOO_SPIRAL: hits = 3
			E.SUSANOO_NINETY_NINE,E.HIROARI: hits = 4
			E.FROG_KATA: kind = E.TRUE_DAMAGE
			E.MAGIC: raw = 2.0
			E.PERCENT_DAMAGE: raw *= p.hp
			E.DAMAGE,E.TRUE_DAMAGE,E.PIERCE_DAMAGE,E.FTG_MARK,E.SUSANOO_SLASH: pass
			_: continue
		if kind!=E.PIERCE_DAMAGE and (p.invincible_turns>0 or p.nine_tails_invincible):
			continue
		if label=="夕象":
			raw += maxi(0,actor.consecutive_rounds-1)
		if label=="普攻" and hero=="shisui_new":
			raw += .5*(after_phantoms if follow else actor.phantom_count)
		if (after_stun if follow else p.paralyze_turns>0):
			raw += maxi(e.bonus_if_paralyzed,skill.bonus_if_paralyzed)
		if hero=="xiye" and kind!=E.TRUE_DAMAGE:
			raw += RoundResolver.agent_bonus(actor,p)
			if actor.hp>=actor.get_max_hp():
				raw *= 2
		if kind not in [E.TRUE_DAMAGE,E.PIERCE_DAMAGE]:
			raw += actor.damage_bonus_basic
			if hero=="big_herta" and (actor.player_id in p.jiedu_by or (follow and after_mark)):
				raw += 1
		for i in hits:
			if immune:
				immune = false
				continue
			var amount := raw * (2 if doubled else 1)
			doubled = false
			if kind==E.PIERCE_DAMAGE:
				total += amount
				continue
			if parry:
				amount = DamageHit.parried(amount)
				parry = false
			if clones>0:
				clones -= 1
			elif kind==E.TRUE_DAMAGE:
				total += amount
			elif shield==-1:
				shield = 0
			else:
				var blocked := minf(shield,amount)
				shield -= ceili(blocked)
				total += maxf(0,amount-blocked-p.damage_reduction)
	if label=="魔法" and (not p.jiedu_by.is_empty() or (hero=="big_herta" and total>0)) and not (p.invincible_turns or p.nine_tails_invincible):
		total += maxf(0,1+int(hero=="big_herta")-maxi(shield,0)-p.damage_reduction) if clones==0 and shield!=-1 else 0.0
	if remember:
		after_shield = shield
		after_clones = clones
		after_immune = immune
		after_parry = parry
		after_double = doubled
	return total

## 只检查最危险的目标和收尾机会。推演剩余费用、破防后的第二击和行动权，不把普通猜拳胜利当作必然。
func continuation(skill: SkillData, target: PlayerState, dealt: float) -> float:
	if actor.night_curtain_active or target.hp<=dealt or (target.phantom_count and target.energy and not target.paralyze_turns):
		return 0.0
	var label := skill.rule_name()
	var control := false
	after_stun = target.paralyze_turns>1
	if skill.effects.size()>1 and not target.bati_active and not target.invincible_turns and not target.nine_tails_invincible and not RoundResolver.is_strategist(target):
		for e in skill.effects:
			if e.target==T.ENEMY_SINGLE and e.effect_type in [E.PARALYZE,E.KNOCKDOWN]:
				if not RoundResolver.can_counter(target) or label=="明神门":
					control = true
					after_stun = e.effect_type==E.PARALYZE
	var score := 0.0
	if control:
		score += 4.0 if target==lethal else minf(1.5,incoming.get(target,0.0)*.45)
	elif target.stomp_active and dealt>0 and not actor.invincible_turns:
		score -= 2.0
	if label=="飞雷神" and target==lethal and actor.player_id not in target.ftg_marked_by:
		score += 3.0
	if label=="普攻" and hero=="caster" and not actor.sword_forge_unlocked and not actor.shield:
		score += 1.3
	after_energy = maxi(0,actor.energy-skill.energy_cost)
	if label=="明神门": after_energy += 2
	if label=="宇智波流·日晕舞" and after_energy>=2: after_energy -= 2
	after_mark = hero=="big_herta" and dealt>0
	if after_mark and actor.player_id in target.jiedu_by: after_energy += 1
	after_phantoms = actor.phantom_count-skill.phantom_cost
	if hero=="shisui_new" and label=="普攻" and dealt>0: after_phantoms = mini(3,after_phantoms+1)
	if after_energy==0 or (enemies.size()>2 and target.hp-dealt>4 and target!=lethal):
		return score
	for base in skills:
		if base.energy_cost>after_energy or (base==skill and (base.is_limited or base==actor.projected_skill)):
			continue
		var next := ActionRules.effective(actor,base) if after_energy>=4 or actor.clone_count else base
		if next.bell_cost+skill.bell_cost>actor.bell_count or next.phantom_cost>after_phantoms or next.ftg_cost+skill.ftg_cost>actor.ftg_marks:
			continue
		if next.min_range>reach[target] or next.max_range<reach[target] or next.effects.is_empty() or next.effects[0].target!=T.ENEMY_SINGLE:
			continue
		if next.effects[0].effect_type==E.PROJECT_SKILL or (next==skill and next.is_limited):
			continue
		if damage(next,target,false,false,true)>=target.hp-dealt:
			return score + (3.0 if control and enemies.size()==1 else 1.15)
	return score

func _control(skill: SkillData, p: PlayerState, splash: bool, hit: bool) -> float:
	if p.bati_active or RoundResolver.is_strategist(p) or p.invincible_turns or p.nine_tails_invincible:
		return 0
	if hit and RoundResolver.can_counter(p):
		return 0
	var value := 0.0
	for e in skill.effects:
		if (e.target==T.ENEMY_SPLASH)!=splash:
			continue
		match e.effect_type:
			E.PARALYZE:
				if e.value>p.paralyze_turns:
					value += 1.2+.55*(e.value-p.paralyze_turns)
			E.DISABLE_SKILL,E.SUSANOO_SPIRAL:
				if not p.skill_disabled_turns and not p.paralyze_turns:
					value += .5
			E.KNOCKDOWN:
				if not p.knockdown_turns and not p.paralyze_turns:
					value += 1.2
	return value

func attack(skill: SkillData, p: PlayerState, splash := false, hp_damage := -1.0) -> float:
	# 夜幕归零不会消耗数值盾，不能给这次攻击计算破盾收益。
	if actor.night_curtain_active:
		return -INF
	var label := skill.rule_name()
	if hp_damage<0:
		hp_damage = damage(skill,p,splash)
	var contact := false
	var has_control := false
	var extra := 0.0
	for e in skill.effects:
		if (e.target==T.ENEMY_SPLASH)!=splash:
			continue
		match e.effect_type:
			E.DAMAGE,E.TRUE_DAMAGE,E.FTG_MARK,E.MAGIC,E.HIANO_KAGEROHI,E.HIROARI,E.SUSANOO_SPIRAL,E.SUSANOO_NINETY_NINE,E.FROG_KATA:
				contact = true
			E.PARALYZE,E.DISABLE_SKILL,E.KNOCKDOWN:
				has_control = true
			E.DELAYED_DAMAGE:
				if p.invincible_turns<=1 and not p.nine_tails_invincible:
					extra += .82*e.value if not p.clone_count and not p.immune_next_attack and not p.shield else .55
			E.DEATH_SENTENCE: extra += 3.5 + .4*p.hp + minf(2,actor.get_max_hp()-actor.hp)
			E.ZEUS_JUDGEMENT: extra += p.hp+3.0
	var control := _control(skill,p,splash,contact) if has_control or label=="须佐能乎·螺旋" else 0.0
	var invulnerable := p.invincible_turns>0 or p.nine_tails_invincible
	if not splash and label=="飞雷神" and actor.player_id not in p.ftg_marked_by:
		extra += 1.15
	if contact and not invulnerable and hp_damage==0:
		if p.immune_next_attack or p.clone_count or p.shield==-1:
			extra += .8
		elif p.shield>0:
			extra += .5
	if friendly(p):
		return -1.65*(hp_damage+extra+control) - (FINISH*2 if hp_damage>=p.hp else 0.0)
	if hp_damage+extra+control<=0:
		return -INF if not splash else 0.0
	if due(p)>=p.hp and not p.immortal_medal and not p.niepan_active:
		return -.5
	var score: float = minf(hp_damage,p.hp) + extra + control + priority[p]
	var intercept := not splash and p.paralyze_turns<=0 and label!="蛙组手"
	if intercept and p.player_id in actor.ftg_marked_by and identity[p]=="minato":
		return -2.0
	var dodge := intercept and p.phantom_count>0 and p.energy>0 and label not in [
		"宇智波流·日晕舞","须佐能乎·螺旋","须佐能乎·九十九","日影舞","魔法","须佐能乎·斩"] and contact
	if hp_damage>=p.hp and not dodge:
		# 两个都可直接击倒时优先解决威胁更高或血量更低的对手。
		score = priority[p] + (3.0 if p.immortal_medal or p.niepan_active else FINISH)
	elif control>0:
		score += minf(pressure[p]*.4,2.5)
	if dodge:
		score = minf(score,1.25)
	if contact and not invulnerable and not p.immune_next_attack and not actor.invincible_turns and not actor.nine_tails_invincible:
		if RoundResolver.can_counter(p) or (p.uchiha_stance and not RoundResolver.is_controlled(p)):
			score -= 25.0 if actor.hp<=1+ActionRules.hp_cost(actor,skill) else 1.55
	if hp_damage>0:
		if p.stomp_active or (not p.jiedu_by.is_empty() and actor.player_id not in p.jiedu_by):
			score -= .45
		if p.berserker and not p.took_damage_this_round:
			score += .8
		if actor.lifesteal_per_hit and actor.hp<actor.get_max_hp():
			score += actor.lifesteal_per_hit
	return score

func area(skill: SkillData, primary: PlayerState = null) -> float:
	var score := 0.0
	var count := 0
	var radius := -1
	var magic := skill.rule_name()=="魔法"
	if primary and not magic:
		for e in skill.effects:
			if e.target==T.ENEMY_SPLASH:
				radius = e.splash_range
				break
		if radius<0:
			return 0.0
	for p in living:
		if p==actor or p==primary or not p.is_alive or p.hp<=0:
			continue
		if magic:
			if not p.jiedu_by.is_empty() and not p.invincible_turns and not p.nine_tails_invincible:
				score += -2.0 if friendly(p) else 1.0
			continue
		if p.untargetable_turns:
			continue
		if primary:
			if seats.get_distance(primary.player_id,p.player_id)>radius:
				continue
		elif not ActionRules.in_range(actor,skill,p,seats):
			continue
		var value := attack(skill,p,primary!=null)
		if not friendly(p):
			if value<=0:
				continue
			count += 1
		score += value
	if melee and count>1 and score<FINISH:
		score -= (count-1)*1.75
	return score if primary or count else -INF
