## 技能使用日志 — 用于"技能使用记录"面板中逐条展示
class_name SkillUseLog
extends RefCounted

var round_number: int                    ## 所在回合
var actor_id: int                        ## 使用者ID
var actor_name: String                   ## 使用者名称
var art_owner := ""
var awakened := false
var skill_name: String                   ## 技能名称
var target_names: Array[String] = []     ## 目标名称列表
var total_damage: float = 0.0                ## 造成的总伤害
var effects_summary: String = ""         ## 效果摘要文本

static func _amount(value: float) -> String:
	return str(value).trim_suffix(".0")

## 将该次施放的各段效果按原顺序整理成战报文字。
static func describe(logs: Array[Dictionary]) -> String:
	var parts: Array[String] = []
	for entry in logs:
		var etype: int = entry.get("effect_type", -1)
		var res: Dictionary = entry.get("result", {})
		match etype:
			SkillEffect.EffectType.DAMAGE:
				parts.append("%s伤害" % _amount(res.get("damage_dealt", 0)))
				if res.get("paralyze_bonus", 0) > 0:
					parts.append("禁锢+1")
				if res.get("counter_stance_triggered", false):
					parts.append("防反")
			SkillEffect.EffectType.PARALYZE:
				if res.get("counter_immune", false):
					parts.append("免疫控制")
				else:
					parts.append("麻痹%d回合" % res.get("turns", 0))
			SkillEffect.EffectType.ZEUS_JUDGEMENT:
				parts.append("生命降至1")
				parts.append("免疫麻痹" if res.get("counter_immune", false) else "麻痹%d回合" % res.get("paralyzed",res.get("turns",0)))
			SkillEffect.EffectType.SHIELD:
				var sv: float = res.get("shield_value", res.get("shield_gained",0))
				parts.append("全挡" if sv == -1 else "护盾%s" % _amount(sv))
			SkillEffect.EffectType.DELAYED_DAMAGE:
				parts.append("延迟%s伤" % _amount(res.get("damage", 0)))
			SkillEffect.EffectType.HEAL:
				parts.append("回复%s" % _amount(res.get("heal_amount", 0)))
			SkillEffect.EffectType.CLONE_SHIELD:
				parts.append("影分身")
			SkillEffect.EffectType.UNLOCK_SKILL:
				parts.append("解锁技能")
			SkillEffect.EffectType.DISABLE_SKILL:
				if res.get("counter_immune", false):
					parts.append("免疫封技")
				else:
					parts.append("封技%d回合" % res.get("disabled_turns", 0))
			SkillEffect.EffectType.COUNTER_STANCE:
				parts.append("防反")
			SkillEffect.EffectType.TRUE_DAMAGE:
				parts.append("真实%s伤" % _amount(res.get("damage_dealt", 0)))
			SkillEffect.EffectType.PIERCE_DAMAGE:
				parts.append("穿透%s伤" % _amount(res.get("damage_dealt", 0)))
				if res.get("crit", false):
					parts.append("暴击")
			SkillEffect.EffectType.DEATH_SENTENCE:
				if res.get("instant_kill", false):
					parts.append("即死")
				else:
					parts.append("断罪%s伤" % _amount(res.get("damage_dealt", 0)))
				if res.get("total_heal", 0) > 0:
					parts.append("回复%s" % _amount(res.get("total_heal", 0)))
			SkillEffect.EffectType.LOSE_SKILL:
				parts.append("失去技能")
			SkillEffect.EffectType.FTG_MARK:
				parts.append("飞雷神标记(%s伤)" % _amount(res.get("damage_dealt", 0)))
			SkillEffect.EffectType.FTG_CHARGE:
				parts.append("飞雷神+1")
			SkillEffect.EffectType.FTG_REMOVE:
				parts.append("拔除飞雷神")
			SkillEffect.EffectType.NINE_TAILS:
				parts.append("漂泊九尾释放")
	return " + ".join(parts) if parts.size() > 0 else "-"

func to_dict() -> Dictionary:
	return {
		"round_number": round_number,
		"actor_id": actor_id,
		"actor_name": actor_name,
		"skill_name": skill_name,
		"art_owner":art_owner,
		"awakened":awakened,
		"target_names": target_names,
		"total_damage": total_damage,
		"effects_summary": effects_summary,
	}
