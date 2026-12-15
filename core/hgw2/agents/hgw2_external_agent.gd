## HGW2ExternalAgent — 外部进程 agent 桥（JSON-lines over stdio）
## 用法：
##   var a := HGW2ExternalAgent.new("python", ["-u", "tools/hgw2_random_agent.py"])
##   a.start()
##   a.choose_action(game, pid)   # 写一行请求，阻塞读一行响应；异常/超时自动降级为待机
## 协议见 tools/HGW2_AGENT_PROTOCOL.md
class_name HGW2ExternalAgent
extends HGW2Agent

var timeout_ms := 30000

var _pid := -1
var _stdio: FileAccess = null
var _exe := ""
var _args: Array = []
var _label := "ext"


func _init(exe: String, args: Array = [], label: String = "ext") -> void:
	_exe = exe
	_args = args
	_label = label


func start() -> bool:
	var spawn_exe := _exe
	var spawn_args: Array = _args.duplicate()
	if OS.get_name() == "Windows":
		var lower := _exe.to_lower()
		if lower.ends_with(".cmd") or lower.ends_with(".bat"):
			spawn_exe = "cmd.exe"
			spawn_args = ["/c", _exe] + _args
	var info := OS.execute_with_pipe(spawn_exe, spawn_args)
	if info.is_empty():
		push_error("HGW2ExternalAgent[%s]: 无法启动 %s" % [_label, _exe])
		return false
	_pid = int(info.get("pid", -1))
	_stdio = info.get("stdio", null)
	if _pid <= 0 or _stdio == null:
		push_error("HGW2ExternalAgent[%s]: 管道不可用" % _label)
		return false
	return true


func is_running() -> bool:
	return _pid > 0 and OS.is_process_running(_pid)


func choose_action(game: HGW2Game, pid: int) -> Dictionary:
	if not is_running() or _stdio == null:
		return {}
	var req := {
		"type": "decide",
		"you": pid,
		"snapshot": game.snapshot(pid),
		"legal": game.legal_actions(pid),
	}
	_stdio.store_string(JSON.stringify(req) + "\n")
	_stdio.flush()
	# 阻塞读一行（回合制可接受；子进程承诺总是回应，LLM 适配器内部有超时兜底）
	var line := _stdio.get_line()
	if line.is_empty():
		return {}
	var resp = JSON.parse_string(line)
	if resp is Dictionary and resp.has("action") and resp["action"] is Dictionary:
		return _coerce_ints(resp["action"])
	return {}


## JSON 数字一律解析为 float；引擎格子/ID 全是 int，不转换会被当成非法动作拒掉
func _coerce_ints(act: Dictionary) -> Dictionary:
	if act.has("move_to") and act["move_to"] is Array and act["move_to"].size() == 2:
		act["move_to"] = [int(act["move_to"][0]), int(act["move_to"][1])]
	if act.has("ley_pick") and act["ley_pick"] != null:
		act["ley_pick"] = int(act["ley_pick"])
	if act.has("action") and act["action"] is Dictionary:
		var a2: Dictionary = act["action"]
		var tgt = a2.get("target")
		if tgt is Dictionary:
			for k in ["player", "guardian"]:
				if tgt.has(k) and tgt[k] != null:
					tgt[k] = int(tgt[k])
			if tgt.has("cell") and tgt["cell"] is Array and tgt["cell"].size() == 2:
				tgt["cell"] = [int(tgt["cell"][0]), int(tgt["cell"][1])]
	return act


func stop() -> void:
	if _pid > 0:
		OS.kill(_pid)
		_pid = -1
	if _stdio != null:
		_stdio.close()
		_stdio = null
