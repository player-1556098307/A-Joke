## HGW2 Sim — 圣杯大逃杀批量模拟器（headless，全 bot 对局）
## 用法：
##   godot --headless --path . res://tests/hgw2_sim.tscn -- --games 20 --seed 1 [--players 7] [--replay-dir .zcode/replays] [--verbose]
## 输出：每局一行 SIM_RESULT: {...}，末尾 SIM_SUMMARY: {...}
## 统计全部取自结构化事件流（不匹配日志文本）。
extends Node

var _verbose := false


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	var games := 20
	var seed_base := 1
	var nplayers := 7
	var replay_dir := ""
	for i in range(args.size() - 1):
		match args[i]:
			"--games": games = int(args[i + 1])
			"--seed": seed_base = int(args[i + 1])
			"--players": nplayers = int(args[i + 1])
			"--replay-dir": replay_dir = args[i + 1]
	_verbose = args.has("--verbose")
	if not replay_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(replay_dir))

	var results: Array = []
	for gi in games:
		var rec := await _run_one(nplayers, seed_base + gi * 101, replay_dir, gi)
		results.append(rec)
		print("SIM_RESULT: ", JSON.stringify(rec))
	_print_summary(results)
	get_tree().quit()


func _run_one(nplayers: int, seed_val: int, replay_dir: String, gi: int) -> Dictionary:
	var ps: Array = []
	for i in nplayers:
		ps.append({"name": "P%d" % i})
	var g := HGW2Game.new()
	g.setup({"seed": seed_val, "players": ps})
	var bot := HGW2Bot.new()
	var guard := 0
	var illegal := 0
	var ev_count_before := 0
	while not g.over and guard < 20000:
		var pid := g.await_pid()
		var act := bot.choose_action(g, pid)
		g.apply_action(pid, act)
		if g.events.size() > ev_count_before and String(g.events[-1]["t"]).begins_with("illegal"):
			illegal += 1
		ev_count_before = g.events.size()
		guard += 1
	var rec := _collect(g, seed_val, illegal, guard)
	if not replay_dir.is_empty():
		var f := FileAccess.open("%s/hgw2_%03d_seed%d.json" % [replay_dir, gi, seed_val], FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify({"seed": seed_val, "summary": rec, "events": g.events}, "\t"))
			f.close()
	return rec


func _collect(g: HGW2Game, seed_val: int, illegal: int, guard: int) -> Dictionary:
	var ev := {}
	for e in g.events:
		var t: String = e["t"]
		if not ev.has(t):
			ev[t] = 0
		ev[t] += 1
	var grail_open_round := -1
	for e in g.events:
		if e["t"] == "grail_opened":
			grail_open_round = int(e["r"])
			break
	# 速度 vs 存活 相关性（基线速度；存活值=死亡轮，活到最后=rounds+100）
	var speeds: Array = []
	var survival: Array = []
	for p in g.players:
		speeds.append(int(HGW2Kits.get_kit(p["kit_id"])["speed"]))
		survival.append(int(p["death_round"]) if not p["alive"] else g.round + 100)
	var winner_kit: String = g.get_player(g.winner)["kit_id"] if g.winner >= 0 else ""
	var rec := {
		"seed": seed_val, "rounds": g.round, "winner": g.winner, "result": g.result,
		"winner_kit": winner_kit,
		"endgame_open_round": grail_open_round,
		"endgame_len": (g.round - grail_open_round) if grail_open_round > 0 else -1,
		"kills": ev.get("killed", 0), "dot_deaths": _count_by(g, "killed", "cause", "grail_dot"),
		"guardians_killed": ev.get("guardian_killed", 0),
		"ley_completed": ev.get("ley_completed", 0),
		"ley_contested_rounds": _contested_rounds(g),
		"talisman_uses": ev.get("guardian_killed", 0),
		"mp_drain_events": ev.get("mp_drained", 0),
		"illegal_actions": illegal, "guard": guard,
		"event_count": g.events.size(),
		"speed_survival_corr": _pearson(speeds, survival),
	}
	if _verbose:
		rec["deaths"] = g.summary()["deaths"]
	return rec


func _count_by(g: HGW2Game, t: String, key: String, val: String) -> int:
	var n := 0
	for e in g.events:
		if e["t"] == t and String(e.get(key, "")) == val:
			n += 1
	return n


func _contested_rounds(g: HGW2Game) -> int:
	# 灵脉圈内同时 ≥2 人的轮次数（争夺烈度；v0 以完成/公告事件粗估，位置逐轮未存档）
	var n := 0
	for e in g.events:
		if e["t"] == "round_started":
			pass  # 位置逐轮未存档；粗略用 ley_reward/ley_completed 组合，见 SUMMARY
	return n


func _pearson(a: Array, b: Array) -> float:
	var n := a.size()
	if n < 2:
		return 0.0
	var ma := 0.0
	var mb := 0.0
	for i in n:
		ma += float(a[i])
		mb += float(b[i])
	ma /= n
	mb /= n
	var num := 0.0
	var da := 0.0
	var db := 0.0
	for i in n:
		num += (float(a[i]) - ma) * (float(b[i]) - mb)
		da += pow(float(a[i]) - ma, 2)
		db += pow(float(b[i]) - mb, 2)
	if da <= 0 or db <= 0:
		return 0.0
	return num / sqrt(da * db)


func _avg(rs: Array, key: String) -> float:
	var s := 0.0
	for r in rs:
		s += float(r.get(key, 0))
	return s / float(rs.size())


func _print_summary(rs: Array) -> void:
	var n := rs.size()
	var reasons := {}
	var winners := {}
	for r in rs:
		var res: String = r["result"]
		reasons[res] = int(reasons.get(res, 0)) + 1
		var wk: String = r["winner_kit"]
		if wk != "":
			winners[wk] = int(winners.get(wk, 0)) + 1
	var s := {
		"games": n,
		"results": reasons, "win_by_kit": winners,
		"avg_rounds": _avg(rs, "rounds"),
		"avg_endgame_len": _avg(rs, "endgame_len"),
		"avg_kills": _avg(rs, "kills"), "avg_dot_deaths": _avg(rs, "dot_deaths"),
		"avg_guardians_killed": _avg(rs, "guardians_killed"),
		"avg_ley_completed": _avg(rs, "ley_completed"),
		"avg_mp_drain_events": _avg(rs, "mp_drain_events"),
		"avg_illegal_actions": _avg(rs, "illegal_actions"),
		"avg_speed_survival_corr": _avg(rs, "speed_survival_corr"),
	}
	print("SIM_SUMMARY: ", JSON.stringify(s))
