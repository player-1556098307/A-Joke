## --headless --fixed-fps 30 res://tests/classic_sim.tscn -- --games 25 --seed 103
## 驱动真实 BattleSession，只缩短显示等待，不改战斗规则。
extends Node

const Phase = BattleSession.GamePhase
var battle := BattleSession.new()
var completed := false
var resolver := {}
var pulls := 0

func _ready() -> void:
	var options := OS.get_cmdline_user_args()
	var games := int(options[options.find("--games")+1]) if "--games" in options else 25
	var first := int(options[options.find("--seed")+1]) if "--seed" in options else 103
	Engine.time_scale = 50.0
	add_child(battle)
	battle.game_over.connect(func(_winner, _rec): completed=true)
	battle.action_required.connect(func(id): resolver[id]=resolver.get(id,0)+1)
	battle.odd_even_resolved.connect(func(_choices,_winners,_draw): pulls+=1)
	var failed := 0
	var total := 0
	for group in ["duel","four","eight","teams"]:
		var n: int = {"duel":2,"four":4,"eight":8,"teams":4}[group]
		for i in games:
			var run_seed := first+total*101
			seed(run_seed)
			var roster := CharacterRegistry.list().duplicate()
			roster.shuffle()
			var players := []
			for slot in n:
				players.append({"name":roster[slot].id,"is_human":false,"character":roster[slot].resource,
					"team_id":1+slot/2 if group=="teams" else 0})
			pulls=0
			completed=false
			resolver.clear()
			battle.setup_game({"players":players})
			var repeats := 0
			var steps := 0
			var last_phase := -1
			while not completed and repeats<45 and steps<4200 and battle._current_round_number<=260:
				await get_tree().process_frame
				steps+=1
				repeats=repeats+1 if last_phase==battle.phase_id else 0
				last_phase=battle.phase_id
			var record:=battle._match_record
			var row: Dictionary = {"mode":group,"seed":run_seed,"rounds":battle._current_round_number,
				"tiebreaks":record.tiebreak_count,"odd_even":pulls,"complete":completed,
				"winner":record.winner_id,"team":record.winning_team_id,"participants":[]}
			for p in battle._players:
				var stats: PlayerMatchStats=record.player_stats[p.player_id]
				row.participants.append({"id":p.player_name,"win":record.has_won(p.player_id),"turns":resolver.get(p.player_id,0),
					"casts":stats.skill_use_count,"charges":stats.charge_count,"damage":stats.total_damage_dealt,
					"out":stats.elimination_round,"hp":p.hp,"energy":p.energy})
			if not completed:
				row["phase"]=Phase.keys()[battle._current_phase]
				row["actor"]=battle._sole_winner_id
				failed+=1
			print("SIM_RESULT: ",JSON.stringify(row))
			battle.end_session()
			total += 1
	print("SIM_SUMMARY: ",JSON.stringify({"games":total,"incomplete":failed,"first_seed":first}))
	get_tree().quit(1 if failed else 0)
