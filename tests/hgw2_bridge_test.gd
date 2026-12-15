## HGW2 桥接测试 — 外部 agent（python 子进程）与 bot 混合完整对局
## 验证：外部进程能被拉起、按协议往返、不阻塞对局、对局自然终局。
## 运行：
##   godot --headless --path . res://tests/hgw2_bridge_test.tscn                     # 5 bot + 2 随机agent
##   godot --headless --path . res://tests/hgw2_bridge_test.tscn -- --llm           # 5 bot + 2 LLM agent
##   godot --headless --path . res://tests/hgw2_bridge_test.tscn -- --llm 7         # 全员 LLM agent 大乱斗
extends Node

var _pass := 0
var _fail := 0
var _last_round := -1


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_pass += 1
		print("PASS: ", msg)
	else:
		_fail += 1
		print("FAIL: ", msg)


func _ready() -> void:
	await get_tree().process_frame
	var args := OS.get_cmdline_user_args()
	var llm_count := 0
	var script := "tools/hgw2_random_agent.py"
	for i in args.size():
		if args[i] == "--llm":
			script = "tools/hgw2_llm_agent.py"
			llm_count = 2
			if i + 1 < args.size() and args[i + 1].is_valid_int():
				llm_count = clampi(int(args[i + 1]), 1, 7)
	# pid < llm_count 的玩家交给外部 LLM 子代理，其余为内置 bot
	var exts: Array = []
	for i in llm_count:
		var a := HGW2ExternalAgent.new("python",
			["-u", script, "--key-file", ".zcode/zhipu_api_key.txt"], "llm-%d" % i)
		exts.append(a)
	var all_started := true
	for a in exts:
		all_started = all_started and a.start()
	if llm_count > 0:
		_assert(all_started, "T1: %d 个 LLM 子代理进程启动" % llm_count)
	var g := HGW2Game.new()
	var ps: Array = []
	for i in 7:
		ps.append({"name": "P%d" % i})
	g.setup({"seed": 20260901, "players": ps})
	var kits: Array = g.players.map(func(p): return p["kit_id"])
	print("LLMGAME setup: ", JSON.stringify({"kits": kits, "llm_pids": range(llm_count)}))
	var bot := HGW2Bot.new()
	var guard := 0
	var llm_calls := 0
	var llm_acts := 0
	while not g.over and guard < 12000:
		var pid := g.await_pid()
		var act := {}
		if pid < exts.size():
			act = exts[pid].choose_action(g, pid)
			llm_calls += 1
			if not act.is_empty():
				llm_acts += 1
		else:
			act = bot.choose_action(g, pid)
		g.apply_action(pid, act)
		if g.round != _last_round:
			_last_round = g.round
			var n_illegal := 0
			for e in g.events:
				if String(e["t"]).begins_with("illegal"):
					n_illegal += 1
			var alive_line: Array = g.alive_players().map(func(p): return "%d:%s" % [p["pid"], p["kit_id"]])
			var grail_note := "" if not g.grail["open"] else " 圣杯%d" % int(g.grail["hp"])
			print("LLMGAME r%02d 存活[%s]%s 非法%d" % [g.round, ",".join(PackedStringArray(alive_line)), grail_note, n_illegal])
		guard += 1
	_assert(g.over, "T2: 混合对局自然终局（rounds=%d result=%s winner=%d）" % [g.round, g.result, g.winner])
	if llm_count > 0:
		_assert(float(llm_acts) / maxi(1, llm_calls) > 0.5,
			"T3: 外部agent有效决策率>50%%（%d/%d）" % [llm_acts, llm_calls])
	var illegal := 0
	for e in g.events:
		if String(e["t"]).begins_with("illegal"):
			illegal += 1
	_assert(illegal <= maxi(llm_calls / 2, 3), "T4: 非法动作不失控（illegal=%d）" % illegal)
	print("LLMGAME summary: ", JSON.stringify(g.summary()))
	for a in exts:
		a.stop()
	print("==== HGW2 桥接测试: %d 通过 / %d 失败 ====" % [_pass, _fail])
	get_tree().quit(0 if _fail == 0 else 1)
