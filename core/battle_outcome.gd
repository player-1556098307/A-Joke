## 只读判胜。调用方负责回合数据清理、阶段推进和终局通知。
class_name BattleOutcome
extends RefCounted

var finished := false
var winner_id := -1
var winning_team_id := 0

static func evaluate(players: Array[PlayerState], stop_on_human_loss: bool, stopped_early: bool) -> BattleOutcome:
	var result := BattleOutcome.new()
	if stopped_early:
		result.finished = true
		return result
	var alive: Array[PlayerState] = []
	for p in players:
		if p.is_alive:
			alive.append(p)
		elif p.is_human and stop_on_human_loss:
			result.finished = true
	if alive.is_empty():
		result.finished = true
		return result
	var team := alive[0].team_id
	if team != 0 and alive.all(func(p): return p.team_id == team):
		result.winning_team_id = team
	if alive.size() == 1 or result.winning_team_id != 0:
		result.finished = true
		result.winner_id = alive[0].player_id
	return result
