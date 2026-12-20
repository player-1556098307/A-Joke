## UI、AI 和服务器共用的出手前校验。只读，任何失败都不应扣除资源或推进阶段。
class_name ActionRules
extends RefCounted

const Target = SkillEffect.EffectTarget

static func effective(actor: PlayerState, base: SkillData) -> SkillData:
	if base.rule_name() == "夜凯" and actor.clone_count > 0:
		return preload("res://resources/characters/skills/双龙戏珠.tres")
	if actor.energy >= 4:
		match base.rule_name():
			"仙法·树界降诞": return preload("res://resources/characters/skills/花树界降临.tres")
			"木人之术": return preload("res://resources/characters/skills/木龙之术.tres")
	return base

static func in_range(actor: PlayerState, skill: SkillData, target: PlayerState, seats: DistanceSystem) -> bool:
	var dist := seats.get_distance(actor.player_id, target.player_id)
	return dist >= skill.min_range and dist <= skill.max_range

static func needs_target(skill: SkillData) -> bool:
	for effect in skill.effects:
		if effect.target in [Target.ENEMY_SINGLE, Target.ENEMY_SPLASH, Target.ALLY_OR_SELF]:
			return true
	return false

static func targets_all(skill: SkillData) -> bool:
	for effect in skill.effects:
		if effect.target == Target.ENEMY_ALL:
			return true
	return false

static func target_issue(actor: PlayerState, skill: SkillData, target: PlayerState, seats: DistanceSystem, ignore_distance := false) -> String:
	if target == null or not target.is_alive or target.hp <= 0:
		return "目标已离场"
	if target.untargetable_turns > 0:
		return "目标暂时无法被选中"
	var friendly := actor == target or (actor.team_id != 0 and actor.team_id == target.team_id)
	for effect in skill.effects:
		if effect.target in [Target.ENEMY_SINGLE,Target.ENEMY_SPLASH]:
			if effect.effect_type == SkillEffect.EffectType.HEAL:
				if not friendly:
					return "只能治疗己方"
			elif friendly:
				return "请选择对手"
	if ignore_distance:
		return ""
	var distance := seats.get_distance(actor.player_id, target.player_id)
	if distance < skill.min_range:
		return "距离过近"
	if distance > skill.max_range:
		return "超出射程"
	return ""

static func hp_cost(actor: PlayerState, skill: SkillData) -> int:
	return maxi(0, skill.energy_cost - actor.energy) if skill.can_pay_with_hp else 0

static func needs_confirmation(actor: PlayerState, skill: SkillData) -> bool:
	return skill.is_limited or skill.energy_cost >= 4 or hp_cost(actor,skill) > 0 \
			or skill.rule_name() in ["无限剑制", "圣剑锻造", "日影舞"]

static func projection_issue(actor: PlayerState, skill: SkillData) -> String:
	if not skill.can_be_copied():
		return "无法投影被动、阶段限定或角色专属技能"
	for owned in actor.get_all_skills():
		if owned.skill_name == skill.skill_name:
			return "已持有同名技能"
	return _resource_issue(actor,skill,true)

static func cost_issue(actor: PlayerState, skill: SkillData) -> String:
	if actor.paralyze_turns > 0:
		return "麻痹中"
	if actor.knockdown_turns > 0:
		return "击飞中，只能聚气"
	if skill.rule_name() == "投影":
		return "准备阶段可用"
	if skill.is_passive and skill.rule_name() != "双龙戏珠":
		return "被动技能"
	var issue := _resource_issue(actor,skill,false)
	if not issue.is_empty():
		return issue
	if skill.rule_name() == "仲夏夜之梦" and not actor.night_curtain_active:
		return "需要夜幕降临"
	if skill.rule_name() == "神大罚":
		if CharacterRegistry.tower_id(actor.character) not in ["宙斯（幻象）","宙斯（幻象·二阶段）"]:
			return "仅宙斯可用"
		if actor.zeus_judgement_used:
			return "本局已使用"
		if actor.hp > 25:
			return "生命不高于 25 时可用"
	if skill.rule_name() == "分身" and actor.clone_count > 0:
		return "已有分身"
	if skill.rule_name() == "飞雷神拔除" and actor.ftg_marked_by.is_empty():
		return "没有可拔除的标记"
	return ""

## 投影不预付技能气费，但必须已具备使用所需的专属资源。
static func _resource_issue(actor: PlayerState, skill: SkillData, projecting: bool) -> String:
	if skill.is_limited and skill.skill_name in actor.limited_skills_used:
		return "本局已使用"
	if not projecting and actor.energy < skill.energy_cost:
		if not skill.can_pay_with_hp:
			return "还差 %d 气" % (skill.energy_cost - actor.energy)
		if actor.hp - hp_cost(actor, skill) < 1:
			return "支付后须保留至少 1 点生命"
	if not projecting and actor.bell_count < skill.bell_cost:
		return "钟不足"
	if actor.phantom_count < skill.phantom_cost:
		return "需要 %d 幻影" % skill.phantom_cost if projecting else "还差 %d 幻影" % (skill.phantom_cost - actor.phantom_count)
	if actor.bell_count < skill.bell_cost:
		return "需要 %d 钟" % skill.bell_cost
	if actor.ftg_marks < skill.ftg_cost:
		return "需要 %d 标记" % skill.ftg_cost if projecting else "标记不足"
	return ""

static func valid_choice(actor: PlayerState, skill: SkillData, target: PlayerState, players: Array[PlayerState], seats: DistanceSystem) -> bool:
	return available(actor,skill,players,seats) and (not needs_target(skill) or target_issue(actor,skill,target,seats).is_empty())

static func available(actor: PlayerState, skill: SkillData, players: Array[PlayerState], seats: DistanceSystem) -> bool:
	if cost_issue(actor, skill) != "":
		return false
	if targets_all(skill):
		for target in players:
			if target != actor and target.is_alive and target.hp > 0 and target.untargetable_turns <= 0 and in_range(actor,skill,target,seats):
				return true
		return false
	if not needs_target(skill):
		return true
	for target in players:
		if target_issue(actor, skill, target, seats) == "":
			return true
	return false
