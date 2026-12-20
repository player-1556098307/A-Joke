## 技能数据 — 定义一个技能的名称、消耗、射程和效果列表
## 作为 .tres 资源文件存储，被 CharacterData 引用
class_name SkillData
extends Resource

@export var skill_name: String          ## 技能名称
@export var description: String         ## 技能描述文本
@export var energy_cost: int            ## 能量消耗
@export var min_range: int              ## 最小距离
@export var max_range: int              ## 最大距离（999表示无限）
@export var effects: Array[SkillEffect] ## 效果列表（按顺序执行）
@export var bell_cost: int = 0 ## 钟消耗（0=不需要钟）
@export var is_limited: bool = false ## 限定技（一局游戏只能使用一次）
@export var bonus_if_paralyzed: int = 0 ## 目标被禁锢时额外伤害（0=无增伤）
@export var is_passive: bool = false ## 被动技/锁定技（不在操作阶段技能列表显示）
@export var can_pay_with_hp: bool = false ## 可用生命值代替气支付
@export var phantom_cost: int = 0 ## 幻影层数消耗
@export var ftg_cost: int = 0 ## 飞雷神标记消耗量（0=不需要标记）

## 运行时副本保留最初的技能模板。资源路径、技能归属和规则不随副本显示名变化。
var _template: SkillData

func template() -> SkillData:
	return _template if _template else self

func rule_name() -> String:
	return template().skill_name

func with_damage_bonus(bonus: float) -> SkillData:
	var copy := duplicate(false) as SkillData
	copy._template = template()
	copy.effects = []
	var applied := false
	for effect in effects:
		var part := effect.duplicate(false) as SkillEffect
		if not applied and effect.effect_type in [SkillEffect.EffectType.DAMAGE,SkillEffect.EffectType.TRUE_DAMAGE]:
			part.value += bonus
			applied = true
		copy.effects.append(part)
	return copy

func for_free_cast() -> SkillData:
	var copy := duplicate(false) as SkillData
	copy._template = template()
	copy.effects = effects.duplicate()
	copy.energy_cost = 0
	copy.min_range = 0
	copy.max_range = 999
	copy.bell_cost = 0
	copy.ftg_cost = 0
	copy.phantom_cost = 0
	copy.is_limited = false
	copy.is_passive = false
	copy.can_pay_with_hp = false
	return copy

func is_end_phase_only() -> bool:
	for effect in effects:
		if effect.effect_type in [SkillEffect.EffectType.COUNTER_STANCE, SkillEffect.EffectType.DREAM_END]:
			return true
	return false

## 宙斯专用的设血、召唤和依赖夜幕的技能无法由复制者执行。
func can_be_copied() -> bool:
	if is_passive or rule_name() == "投影" or is_end_phase_only():
		return false
	for effect in effects:
		if effect.effect_type in [SkillEffect.EffectType.ZEUS_JUDGEMENT,
				SkillEffect.EffectType.ZEUS_SUMMON_MUTANT, SkillEffect.EffectType.ZEUS_SUMMON_CLODIA,
				SkillEffect.EffectType.MIDSUMMER_DREAM]:
			return false
	return true
