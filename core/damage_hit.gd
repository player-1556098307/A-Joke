## 一次命中。保留抵挡前数值和穿过防御的伤害，超出剩余生命的部分仍按原规则计入战报。
class_name DamageHit
extends RefCounted

var incoming: float
var amount: float
var absorbed := 0.0
var clone_broken := false

func _init(damage: float) -> void:
	incoming = damage
	amount = damage

static func parried(damage: float) -> float:
	return minf(damage, ceilf(damage / 2.0))

## 招架仍然减伤和回气，反击单独判断对方的无敌与致死来源。
static func counter(defender: PlayerState, attacker: PlayerState) -> float:
	if attacker.hp <= 0 or attacker.invincible_turns > 0 or attacker.nine_tails_invincible:
		return 0.0
	lose_hp(attacker,1.0,"招架反击",defender.player_id)
	attacker.took_damage_this_round = true
	return 1.0

func absorb_clone(target: PlayerState) -> void:
	if target.clone_count > 0:
		target.clone_count -= 1
		clone_broken = true
		absorbed = amount
		amount = 0.0

func shield_blocked() -> bool:
	return absorbed > 0 and not clone_broken

## 只有遵循分身、圣盾、数值盾顺序的来源使用此路径。
func absorb(target: PlayerState) -> void:
	absorb_clone(target)
	if clone_broken:
		return
	if target.shield == -1:
		target.shield = 0
		absorbed = amount
		amount = 0.0
	elif target.shield > 0:
		absorbed = minf(amount,target.shield)
		amount -= absorbed
		target.shield -= ceili(absorbed)

## 只在生命首次降至零时记录持续伤害或自伤的致死来源。
static func lose_hp(target: PlayerState, damage: float, reason: String, source_id := -1) -> void:
	if damage <= 0 or target.hp <= 0:
		return
	target.hp = maxf(0.0,target.hp-damage)
	if target.hp == 0:
		target.fatal_damage_source = reason
		target.last_hit_by_id = source_id

## 技能直接命中不走血付、设血或自伤的路径。
static func direct(target: PlayerState, damage: float, attacker: PlayerState) -> void:
	if damage <= 0 or target.hp <= 0:
		return
	lose_hp(target,damage,"",attacker.player_id)
	target.took_damage_this_round = true
	target.last_hit_by_id = attacker.player_id
