## 通过出手校验时确定选项、变招与目标。后续回调不能再按会变化的技能索引查找。
class_name SkillAction
extends RefCounted

var actor: PlayerState
var selected: SkillData
var skill: SkillData
var targets: Array[PlayerState]
var splash_targets: Array[PlayerState]
var hp_paid: int

func _init(user: PlayerState, original: SkillData, effective: SkillData,
		primary: Array[PlayerState], splash: Array[PlayerState], payment := 0) -> void:
	actor = user
	selected = original
	skill = effective
	targets = primary
	splash_targets = splash
	hp_paid = payment

## 血付只补足欠缺的气。实际技能费用仍在对应技能结算处支付。
func pay_with_hp() -> int:
	if hp_paid <= 0 or not skill.can_pay_with_hp:
		return 0
	var amount := mini(hp_paid,mini(floori(actor.hp - 1.0),skill.energy_cost - actor.energy))
	if amount <= 0:
		return 0
	actor.hp -= amount
	actor.add_energy(amount)
	hp_paid = 0
	return amount

static func pay_standard_cost(actor: PlayerState, move: SkillData) -> void:
	actor.energy -= move.energy_cost
	if move.bell_cost > 0:
		actor.bell_count = maxi(0,actor.bell_count-move.bell_cost)
	if move.ftg_cost > 0:
		actor.ftg_marks = maxi(0,actor.ftg_marks-move.ftg_cost)
	if move.is_limited and not move.skill_name in actor.limited_skills_used:
		actor.limited_skills_used.append(move.skill_name)
