## 对局记录 — 完整的一局游戏数据，结算时传递给 GameOver 场景
class_name MatchRecord
extends RefCounted

var total_rounds: int = 0                          ## 总回合数
var tiebreak_count: int = 0                        ## 加赛次数
var winner_id: int = -1                            ## 胜者ID（-1表示平局）
var winning_team_id := 0
var stopped_early := false
var player_stats: Dictionary = {}                  ## {player_id: PlayerMatchStats} 每位玩家的统计数据
var round_snapshots: Array[RoundSnapshot] = []     ## 每回合快照（含加赛），用于回放
var skill_use_logs: Array[SkillUseLog] = []        ## 技能使用日志列表

## 同一次施放在回放和战报里的两条记录。后续附伤仍写回原施放。
class SkillEntry:
	var action := ActionLog.new()
	var use := SkillUseLog.new()

func has_won(pid: int) -> bool:
	var ps: PlayerMatchStats = player_stats.get(pid)
	return ps != null and not stopped_early and (pid==winner_id or (winning_team_id!=0 and ps.team_id==winning_team_id))

## 伤害沿用各来源结算出的数值（包括超额部分），不从当前生命差额反推。
func record_damage(source_id: int, target_id: int, amount: float, blocked := 0.0, shield_blocked := false) -> void:
	var source: PlayerMatchStats = player_stats.get(source_id)
	var target: PlayerMatchStats = player_stats.get(target_id)
	if source:
		source.total_damage_dealt += amount
	if target:
		target.total_damage_taken += amount
		target.total_damage_blocked += maxf(0.0,blocked)
		if shield_blocked:
			target.shield_blocked_count += 1

func record_healing(player_id: int, amount: float) -> void:
	var stats: PlayerMatchStats = player_stats.get(player_id)
	if stats and amount > 0:
		stats.total_healing += amount

func _record_effect(actor_id: int, tid: int, effect: int, res: Dictionary) -> void:
	var actor: PlayerMatchStats = player_stats.get(actor_id)
	var target: PlayerMatchStats = player_stats.get(tid)
	match effect:
		SkillEffect.EffectType.DAMAGE, SkillEffect.EffectType.FTG_MARK, SkillEffect.EffectType.TRUE_DAMAGE, SkillEffect.EffectType.PIERCE_DAMAGE, SkillEffect.EffectType.PERCENT_DAMAGE:
			record_damage(actor_id,tid,res.get("damage_dealt",0),res.get("damage_blocked",0.0),res.get("shield_blocked",false))
			record_healing(actor_id,res.get("lifesteal_heal",0.0))
		SkillEffect.EffectType.DEATH_SENTENCE:
			record_damage(actor_id,tid,res.get("damage_dealt",0),res.get("damage_blocked",0.0))
			record_healing(actor_id,res.get("total_heal",0.0))
		SkillEffect.EffectType.HEAL:
			record_healing(actor_id,res.get("heal_amount",0.0))
		SkillEffect.EffectType.PARALYZE, SkillEffect.EffectType.ZEUS_JUDGEMENT:
			if not res.get("counter_immune",false):
				if actor:
					actor.paralyze_applied_count += 1
				if target:
					target.paralyze_suffered_count += 1

## 只消费已经结算的结果。独立反击不产生主动施放，附伤可续写原施放。
func record_effects(actor_id: int, logs: Array[Dictionary], cast: SkillEntry = null) -> void:
	for entry in logs:
		var tid: int = entry.get("target_id",-1)
		var res: Dictionary = entry.get("result",{})
		# 两种招架能独立触发。即使攻击者是没有统计行的召唤物，也要给反击者计分。
		var counter: float = res.get("counter_damage",0.0) + res.get("uchiha_counter_damage",0.0)
		if counter > 0:
			record_damage(tid,actor_id,counter)
		_record_effect(actor_id,tid,entry.get("effect_type",-1),res)
		if cast:
			cast.action.target_ids.append(tid)
			cast.action.effect_results.append(res.duplicate(true))
			cast.use.total_damage += res.get("damage_dealt",0)
	if cast:
		if not cast.use.effects_summary.is_empty():
			cast.use.effects_summary += " + "
		cast.use.effects_summary += SkillUseLog.describe(logs)

## 每次实际施放只写一份行动和技能记录，连锁命中沿用同一份 logs。
func record_skill(actor: PlayerState, skill: SkillData, logs: Array[Dictionary],
		round_no: int, snapshot: RoundSnapshot, lookup: Callable) -> SkillEntry:
	var stats: PlayerMatchStats = player_stats.get(actor.player_id)
	if stats == null:
		record_effects(actor.player_id,logs)
		return null
	stats.skill_use_count += 1
	var cast := SkillEntry.new()
	var action := cast.action
	action.actor_id = actor.player_id
	action.action_type = PlayerState.ActionType.USE_SKILL
	action.skill_name = skill.skill_name
	var use := cast.use
	use.round_number = round_no
	use.actor_id = actor.player_id
	use.actor_name = actor.player_name
	use.skill_name = skill.skill_name
	use.art_owner = CharacterRegistry.skill_owner(actor.character,skill)
	use.awakened = actor.gate_count >= 8
	record_effects(actor.player_id,logs,cast)
	for entry in logs:
		var target: PlayerState = lookup.call(entry.get("target_id",-1))
		if target:
			use.target_names.append(target.player_name)
	if snapshot:
		snapshot.actions.append(action)
	skill_use_logs.append(use)
	return cast

## 序列化为字典（网络传输用）
func to_dict() -> Dictionary:
	var stats_dict := {}
	for pid in player_stats:
		stats_dict[str(pid)] = player_stats[pid].to_dict()
	var snapshot_dicts: Array[Dictionary] = []
	for s in round_snapshots:
		snapshot_dicts.append(s.to_dict())
	var log_dicts: Array[Dictionary] = []
	for l in skill_use_logs:
		log_dicts.append(l.to_dict())
	return {
		"total_rounds": total_rounds,
		"tiebreak_count": tiebreak_count,
		"winner_id": winner_id,
		"winning_team_id": winning_team_id,
		"stopped_early": stopped_early,
		"player_stats": stats_dict,
		"round_snapshots": snapshot_dicts,
		"skill_use_logs": log_dicts,
	}

## 从字典反序列化（客户端用）
static func from_dict(data: Dictionary) -> MatchRecord:
	var r := MatchRecord.new()
	r.total_rounds = data.get("total_rounds", 0)
	r.tiebreak_count = data.get("tiebreak_count", 0)
	r.winner_id = data.get("winner_id", -1)
	r.winning_team_id = data.get("winning_team_id",0)
	r.stopped_early = data.get("stopped_early",false)

	var stats_dict: Dictionary = data.get("player_stats", {})
	for pid_str in stats_dict:
		var d: Dictionary = stats_dict[pid_str]
		var ps := PlayerMatchStats.new()
		ps.player_id = d.get("player_id", 0)
		ps.team_id = d.get("team_id",0)
		ps.player_name = d.get("player_name", "")
		var char_path: String = d.get("character_path", "")
		if char_path != "":
			ps.character = CharacterRegistry.get_character_by_path(char_path)
		ps.is_human = d.get("is_human", false)
		ps.final_hp = d.get("final_hp", 0.0)
		ps.max_hp = d.get("max_hp", 0.0)
		ps.total_damage_dealt = d.get("total_damage_dealt", 0.0)
		ps.total_damage_taken = d.get("total_damage_taken", 0.0)
		ps.total_damage_blocked = d.get("total_damage_blocked", 0.0)
		ps.total_healing = d.get("total_healing", 0.0)
		ps.skill_use_count = d.get("skill_use_count", 0)
		ps.charge_count = d.get("charge_count", 0)
		ps.win_count = d.get("win_count", 0)
		ps.tiebreak_win_count = d.get("tiebreak_win_count", 0)
		ps.shield_blocked_count = d.get("shield_blocked_count", 0)
		ps.paralyze_applied_count = d.get("paralyze_applied_count", 0)
		ps.paralyze_suffered_count = d.get("paralyze_suffered_count", 0)
		ps.elimination_round = d.get("elimination_round", -1)
		ps.elimination_reason = d.get("elimination_reason", "")
		ps.unlocked_skills.assign(d.get("unlocked_skills", []))
		r.player_stats[int(pid_str)] = ps

	for snap_data in data.get("round_snapshots", []):
		var snap := RoundSnapshot.new()
		snap.round_number = snap_data.get("round_number", 0)
		snap.is_tiebreak = snap_data.get("is_tiebreak", false)
		snap.tiebreak_candidates.assign(snap_data.get("tiebreak_candidates", []))
		snap.gestures = snap_data.get("gestures", {}).duplicate()
		snap.winners.assign(snap_data.get("winners", []))
		snap.losers.assign(snap_data.get("losers", []))
		snap.is_draw = snap_data.get("is_draw", false)
		for ad in snap_data.get("actions", []):
			var alog := ActionLog.new()
			alog.actor_id = ad.get("actor_id", 0)
			alog.action_type = ad.get("action_type", 0)
			alog.skill_name = ad.get("skill_name", "")
			alog.target_ids.assign(ad.get("target_ids", []))
			alog.effect_results.assign(ad.get("effect_results", []).duplicate(true))
			snap.actions.append(alog)
		for sd in snap_data.get("player_states_after", []):
			snap.player_states_after.append(PlayerStateSnapshot.from_dict(sd))
		snap.events.assign(snap_data.get("events", []))
		r.round_snapshots.append(snap)

	for log_data in data.get("skill_use_logs", []):
		var slog := SkillUseLog.new()
		slog.round_number = log_data.get("round_number", 0)
		slog.actor_id = log_data.get("actor_id", 0)
		slog.actor_name = log_data.get("actor_name", "")
		slog.skill_name = log_data.get("skill_name", "")
		slog.art_owner = log_data.get("art_owner","")
		slog.awakened = log_data.get("awakened",false)
		slog.target_names.assign(log_data.get("target_names", []))
		slog.total_damage = log_data.get("total_damage", 0)
		slog.effects_summary = log_data.get("effects_summary", "")
		r.skill_use_logs.append(slog)

	return r
