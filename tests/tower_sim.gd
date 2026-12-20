## 与经典模拟一样走真实 AI。各层独立开局，避免早期失败掩盖后期关卡。
extends Node

class GuardedBattle extends BattleSession:
	var depth := 0
	var trapped := false

	func play_ai_action(player: PlayerState) -> void:
		if depth >= 8:
			trapped = true
			return
		depth += 1
		super.play_ai_action(player)
		depth -= 1

var finished := false

func _ready() -> void:
	Engine.time_scale = 50.0
	var roster := CharacterRegistry.list()
	var failed := 0
	var total := 0
	for size in [1,2,3]:
		for floor_id in range(1,TowerManager.MAX_FLOORS + 1):
			var run_seed: int = 20261219 + floor_id * 103 + size * 13
			seed(run_seed)
			var battle := GuardedBattle.new()
			add_child(battle)
			battle.game_over.connect(func(_id,_record): finished = true)
			var tower := TowerManager.new()
			tower.battle = battle
			tower.set_auto_advance(false)
			tower.set_seed(run_seed)
			add_child(tower)
			var party := []
			for i in size:
				var entry: Dictionary = roster[(floor_id + size * 3 + i) % roster.size()]
				party.append({"character":entry.resource, "is_human":false})
			finished = false
			tower.start_tower(party,floor_id)
			var frames := 0
			while not finished and not battle.trapped and frames < 4000:
				await get_tree().process_frame
				frames += 1
			var row := {"seed":run_seed,"size":size,"floor":floor_id,"complete":finished,
				"guard":battle.trapped,"rounds":battle._current_round_number,"phase":battle._current_phase,
				"actor":battle._sole_winner_id,"stats":battle._match_record.player_stats.size(),
				"players":battle._players.size()}
			print("FLOOR ",JSON.stringify(row))
			if not finished or battle.trapped or row.stats != row.players:
				failed += 1
			total += 1
			battle.end_session()
			tower.queue_free()
			battle.queue_free()
			await get_tree().process_frame
	print("TOWER_SUMMARY: ",JSON.stringify({"games":total,"failed":failed}))
	get_tree().quit(1 if failed else 0)
