## HGW Sim — 冬木战棋自动对局模拟器（headless，AI 全自动）
## 用法：
##   godot --headless --path <项目> res://tests/hgw_sim.tscn -- --map fuyuki --players 4 --seed 1 --games 10 [--verbose] [--scale 8]
## 输出：每局一行 JSON（SIM_RESULT: {...}）+ 末尾聚合统计（SIM_SUMMARY: {...}）
extends Node

var _verbose := false

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var map_id := "fuyuki"
	var nplayers := 4
	var seed_base := 1
	var games := 10
	var scale := 8.0
	for i in range(args.size() - 1):
		match args[i]:
			"--map": map_id = args[i + 1]
			"--players": nplayers = int(args[i + 1])
			"--seed": seed_base = int(args[i + 1])
			"--games": games = int(args[i + 1])
			"--scale": scale = float(args[i + 1])
	_verbose = args.has("--verbose")
	Engine.time_scale = scale
	await get_tree().process_frame
	var roster: Array = GrailWarKits.roster()
	var results: Array = []
	for g in range(games):
		var rec := await _run_one(map_id, nplayers, seed_base + g * 101, roster)
		results.append(rec)
		print("SIM_RESULT: ", JSON.stringify(rec))
	_print_summary(results)
	get_tree().quit()

func _run_one(map_id: String, nplayers: int, seed_val: int, roster: Array) -> Dictionary:
	var gm := HGWGameManager.new()
	add_child(gm)
	var rec := {
		"map": map_id, "players": nplayers, "seed": seed_val,
		"nights": 0, "winner": -1, "winner_name": "", "reason": "",
		"attacks": 0, "hits": 0, "misses": 0, "skill_attacks": 0, "basic_attacks": 0,
		"self_skills": 0, "cmd_spells": 0, "claims": 0, "injects": 0, "recons": 0, "passes": 0,
		"eliminations": 0, "vessel_night": 0, "vessel_state_end": "",
		"final_hp": {}, "frames": 0, "events": [],
	}
	var done := {"v": false}
	gm.combat_resolved.connect(func(log: Dictionary) -> void:
		rec["attacks"] = int(rec["attacks"]) + 1
		if log.get("hit", false):
			rec["hits"] = int(rec["hits"]) + 1
		else:
			rec["misses"] = int(rec["misses"]) + 1
		if String(log.get("skill_name", "普攻")) == "普攻":
			rec["basic_attacks"] = int(rec["basic_attacks"]) + 1
		else:
			rec["skill_attacks"] = int(rec["skill_attacks"]) + 1)
	gm.command_spell_used.connect(func(_pid: int, _k: int) -> void:
		rec["cmd_spells"] = int(rec["cmd_spells"]) + 1)
	gm.player_eliminated.connect(func(pid: int, _reason: String) -> void:
		rec["eliminations"] = int(rec["eliminations"]) + 1
		if _verbose:
			(rec["events"] as Array).append("elim:p%d@n%d" % [pid, gm.get_night()]))
	gm.vessel_spawned.connect(func(_pos: Vector2i) -> void:
		rec["vessel_night"] = gm.get_night())
	gm.night_started.connect(func(n: int) -> void:
		rec["nights"] = n)
	gm.log_message.connect(func(text: String, _c: int) -> void:
		if text.contains("降下结界"):
			rec["claims"] = int(rec["claims"]) + 1
		elif text.contains("注入魔力"):
			rec["injects"] = int(rec["injects"]) + 1
		elif text.contains("侦察结界"):
			rec["recons"] = int(rec["recons"]) + 1
		elif text.contains("按兵不动"):
			rec["passes"] = int(rec["passes"]) + 1
		elif text.contains("使用 "):
			rec["self_skills"] = int(rec["self_skills"]) + 1
		if _verbose:
			(rec["events"] as Array).append(text))
	gm.game_over.connect(func(winner: int, reason: String) -> void:
		rec["winner"] = winner
		rec["reason"] = reason
		var wp := gm.get_player(winner)
		rec["winner_name"] = wp.player_name if wp != null else "无"
		rec["vessel_state_end"] = String(gm.get_vessel().get("state", ""))
		for p in gm.get_all_players():
			rec["final_hp"]["p%d_sv" % p.player_id] = int(p.servant.hp)
			rec["final_hp"]["p%d_ma" % p.player_id] = int(p.master.hp)
			rec["final_hp"]["p%d_alive" % p.player_id] = p.alive
		done["v"] = true)
	var players: Array = []
	for i in range(nplayers):
		var cd: CharacterData = roster[i % roster.size()]
		players.append({"name": "AI-%d-%s" % [i, cd.character_name], "is_human": false, "character": cd})
	gm.setup({"num_players": nplayers, "seed": seed_val, "map": map_id, "players": players})
	var guard := 0
	while not done["v"] and guard < 20000:
		await get_tree().process_frame
		guard += 1
		rec["frames"] = guard
		if guard % 600 == 0:
			var manas := []
			for i in range(nplayers):
				manas.append(gm.get_player(i).mana)
			print("SIM_PROGRESS: game_seed=%d frame=%d night=%d phase=%d cur=%d mana=%s vessel=%s" % [
				seed_val, guard, gm.get_night(), gm.get_phase(), gm.get_current_player_id(),
				str(manas), str(gm.get_vessel().get("state"))])
	if not done["v"]:
		rec["reason"] = "TIMEOUT_NO_WINNER"
	rec["nights"] = gm.get_night()
	gm.queue_free()
	return rec

func _print_summary(results: Array) -> void:
	var n := results.size()
	if n == 0:
		return
	var agg := {
		"games": n,
		"reasons": {}, "winner_names": {}, "map": results[0]["map"], "players": results[0]["players"],
		"avg_nights": 0.0, "avg_attacks": 0.0, "hit_rate": 0.0, "skill_attack_ratio": 0.0,
		"avg_cmd": 0.0, "avg_claims": 0.0, "avg_passes": 0.0, "avg_self_skills": 0.0,
		"vessel_spawned_games": 0, "avg_vessel_night": 0.0, "grail_win_rate": 0.0, "timeout_games": 0,
	}
	var nights := 0.0
	var attacks := 0.0
	var hits := 0.0
	var skill_atk := 0.0
	var cmd := 0.0
	var claims := 0.0
	var passes := 0.0
	var sskills := 0.0
	var vgames := 0
	var vnight := 0.0
	var grail := 0
	for r: Dictionary in results:
		agg["reasons"][r["reason"]] = int(agg["reasons"].get(r["reason"], 0)) + 1
		agg["winner_names"][r["winner_name"]] = int(agg["winner_names"].get(r["winner_name"], 0)) + 1
		nights += int(r["nights"])
		attacks += int(r["attacks"])
		hits += int(r["hits"])
		skill_atk += int(r["skill_attacks"])
		cmd += int(r["cmd_spells"])
		claims += int(r["claims"])
		passes += int(r["passes"])
		sskills += int(r["self_skills"])
		if int(r["vessel_night"]) > 0:
			vgames += 1
			vnight += int(r["vessel_night"])
		if r["reason"] == "grail_reach":
			grail += 1
		if r["reason"] == "TIMEOUT_NO_WINNER":
			agg["timeout_games"] = int(agg["timeout_games"]) + 1
	agg["avg_nights"] = nights / n
	agg["avg_attacks"] = attacks / n
	agg["hit_rate"] = hits / maxf(1.0, attacks)
	agg["skill_attack_ratio"] = skill_atk / maxf(1.0, attacks)
	agg["avg_cmd"] = cmd / n
	agg["avg_claims"] = claims / n
	agg["avg_passes"] = passes / n
	agg["avg_self_skills"] = sskills / n
	agg["vessel_spawned_games"] = vgames
	agg["avg_vessel_night"] = vnight / maxf(1.0, float(vgames))
	agg["grail_win_rate"] = float(grail) / n
	print("SIM_SUMMARY: ", JSON.stringify(agg))
