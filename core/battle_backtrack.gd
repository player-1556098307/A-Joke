## 别天神只恢复上一行动开始前的战斗状态。输入窗口、历史行动和累计统计继续沿用。
class_name BattleBacktrack
extends RefCounted

static func capture(battle: BattleSession) -> Dictionary:
	var states := {}
	var members := {}
	for p in battle._players:
		states[p.player_id] = p.capture_backtrack_snapshot()
		members[p.player_id] = {"name":p.player_name,"team":p.team_id,"human":p.is_human}
		var stats: PlayerMatchStats = battle._match_record.player_stats.get(p.player_id)
		if stats and not p.is_alive:
			members[p.player_id].elimination_round = stats.elimination_round
			members[p.player_id].elimination_reason = stats.elimination_reason
	return {
		"winner_id":battle._sole_winner_id, "round":battle._current_round_number,
		"states":states, "members":members, "distance":battle._distance_system.capture_snapshot(),
	}

static func restore(battle: BattleSession, snapshot: Dictionary) -> void:
	var states: Dictionary = snapshot.states
	# 撤销本次行动以后新增的召唤物，不经过死亡、爆炸或统计逻辑。
	var existing := {}
	for player in battle._players:
		var pid := player.player_id
		if not states.has(pid):
			battle._rps_participants.erase(pid)
			battle._tiebreak_candidates.erase(pid)
			battle._odd_even_participants.erase(pid)
			battle._odd_even_choices.erase(pid)
		else:
			existing[pid] = player

	# 连续回溯可能重新进入召唤物在场的回合。只重建缺失成员，其余玩家保留当前控制权。
	var living: Array[int] = []
	battle._players.clear()
	for pid in states:
		var p: PlayerState = existing.get(pid)
		if p == null:
			var identity: Dictionary = snapshot.members[pid]
			p = PlayerState.new(pid,identity.name,states[pid].character,identity.human)
			p.team_id = identity.team
		p.restore_from_backtrack_snapshot(states[pid])
		battle._players.append(p)
		if p.is_alive:
			living.append(p.player_id)
		var stats: PlayerMatchStats = battle._match_record.player_stats.get(p.player_id)
		if stats:
			stats.elimination_round = snapshot.members[pid].get("elimination_round",-1)
			stats.elimination_reason = snapshot.members[pid].get("elimination_reason","")
	battle._distance_system.restore_from_snapshot(snapshot.distance,living)
