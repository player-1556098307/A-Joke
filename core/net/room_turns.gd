## 一局内的输入窗口。所有 RPC 和超时回调用同一个序号，只结算当前窗口。
class_name RoomTurns
extends Node

signal prompt_changed
signal control_changed(pid: int)
const Phase = BattleSession.GamePhase
const DEFAULTS := {"gesture":10, "tiebreak":6, "action":20, "reaction":5, "selection":12, "reward":25}
const LIMIT_LABELS := ["猜拳", "加赛", "行动", "招架与闪避", "技能选择", "尖塔祝福"]
const IDLE_LIMIT := 2

var battle: BattleSession
var limits := DEFAULTS.duplicate()
var ticket := 0
var kind := ""
var owner_id := -1
var args: Array = []
var _missed := {}
var _absent := {}
var _timer := Timer.new()
var _deadline_ms := 0
var _resolving := {}

static func normalize(settings: Dictionary) -> Dictionary:
	var result := DEFAULTS.duplicate()
	for key in result:
		if settings.get(key) is int:
			result[key] = clampi(settings[key], 3, 120)
	return result

func bind_session(session: BattleSession) -> void:
	battle = session
	_timer.ignore_time_scale = true
	_timer.one_shot = true
	add_child(_timer)
	_timer.timeout.connect(_on_timer_timeout)
	session.phase_changed.connect(_phase)
	session.end_phase_bell_decision_required.connect(func(pid, count): _prompt("bell", pid, [count]))
	session.glory_required.connect(func(pid, target): _prompt("glory", pid, [target]))
	session.project_skill_required.connect(func(pid, ids): _prompt("project", pid, [ids]))
	session.phantom_dodge_required.connect(func(pid, attacker): _prompt("dodge", pid, [attacker]))
	session.backtrack_required.connect(func(pid): _prompt("backtrack", pid, []))
	session.hiano_interrupt_required.connect(func(pid, target, max_hit): _prompt("hiano", pid, [target, max_hit]))
	session.hiroari_targets_required.connect(func(pid, ids): _prompt("hiroari", pid, [ids]))
	session.kotoamatsukami_required.connect(func(pid, target): _prompt("takeover", pid, [target]))
	session.ftg_intercept_required.connect(func(pid, attacker, marked, dodge): _prompt("ftg", pid, [attacker, marked, dodge]))
	session.rasengan_counter_required.connect(func(pid, attacker, energy): _prompt("counter", pid, [attacker, energy]))
	session.night_curtain_required.connect(func(pid): _prompt("curtain",pid,[]))
	session.dream_end_required.connect(func(pid, ids): _prompt("dream", pid, [ids]))
	session.lake_blessing_required.connect(func(pid, ids): _prompt("lake", pid, [ids]))
	session.sword_forge_required.connect(func(caster, target, skills, ids): _prompt("forge", caster, [skills, ids, target]))

func _open(next: String, actor: int, seconds: int, payload: Array = []) -> void:
	ticket += 1
	kind = next
	owner_id = actor
	args = payload
	_timer.stop()
	_deadline_ms = Time.get_ticks_msec() + seconds * 1000
	if seconds > 0:
		_timer.start(seconds)

func _phase(phase: Phase) -> void:
	for pid in _absent:
		var p := battle.get_player(pid)
		if p:
			p.is_ai_controlled = true
	match phase:
		Phase.ODD_EVEN_INPUT: _open("palm",-1,limits.gesture)
		Phase.GESTURE_INPUT: _open("gesture", -1, limits.gesture)
		Phase.TIEBREAK_INPUT: _open("tiebreak", -1, limits.tiebreak)
		Phase.ACTION_INPUT: _open("action", battle._sole_winner_id, limits.action)
		_: _open("", -1, 0)

func _prompt(name_: String, pid: int, payload: Array) -> void:
	var complex := name_ in ["project", "forge", "hiroari"]
	_open(name_, pid, limits.selection if complex else limits.reaction, payload)
	prompt_changed.emit()

func remaining() -> float:
	return maxf(0.0,(_deadline_ms-Time.get_ticks_msec())/1000.0)

func _on_timer_timeout() -> void:
	# 长帧内新建的窗口不能承担加载场景所用的时间。
	var left := remaining()
	if left > 0:
		var duration := _timer.wait_time
		_timer.start(left)
		_timer.wait_time = duration
		return
	_expired()

func waiting_for(pid: int) -> bool:
	var p := battle.get_player(pid)
	if p == null or not p.is_alive or kind == "":
		return false
	if kind=="palm":
		return pid in battle._odd_even_participants and not battle._odd_even_choices.has(pid)
	if kind in ["gesture", "tiebreak"]:
		var candidates := battle._tiebreak_candidates if kind == "tiebreak" else battle._rps_participants
		return pid in candidates and p.current_gesture == PlayerState.Gesture.NONE
	return pid == owner_id

func submit(pid: int, stamp: int, command: String, data: Array) -> bool:
	if stamp != ticket or command != kind or not waiting_for(pid) or remaining() <= 0:
		return false
	var player := battle.get_player(pid)
	if not player.is_human or player.is_ai_controlled:
		return false
	var accepted := _resolve(pid, data)
	if accepted:
		_missed.erase(pid)
	return accepted

func _resolve(pid: int, data: Array) -> bool:
	# 同栈信号可立即应答新窗口，也可能重发旧提交。只锁住当前票号与玩家。
	var key := Vector2i(ticket,pid)
	if _resolving.has(key):
		return false
	_resolving[key] = true
	var accepted := _dispatch(pid,data)
	_resolving.erase(key)
	return accepted

func _dispatch(pid: int, data: Array) -> bool:
	match kind:
		"gesture", "tiebreak":
			if data.size() != 1 or data[0] not in [1, 2, 3]:
				return false
			if kind == "tiebreak":
				battle.submit_tiebreak_gesture(pid, data[0])
			else:
				battle.submit_gesture(pid, data[0])
		"action":
			if data.size() != 4 or not data.all(func(v): return v is int):
				return false
			return battle.submit_action(pid, data[0], data[1], data[2], data[3])
		"project":
			if data.size() != 2 or not data[0] is int or not data[1] is String:
				return false
			if data[0] != -1:
				var skill := battle.projection_candidate(battle.get_player(data[0]),data[1])
				if data[0] not in args[0] or not skill or not ActionRules.projection_issue(battle.get_player(pid),skill).is_empty():
					return false
			battle.submit_project_skill(pid, data[0], data[1])
		"forge":
			if data.size() != 2 or not data[0] is int or not data[1] is int:
				return false
			if data[0] < 0 or data[0] >= args[0].size() or (data[1] != -1 and data[1] not in args[1]):
				return false
			battle.submit_sword_forge(pid, data[0], data[1])
			return battle._sword_forge_pending.is_empty()
		"ftg":
			if data.size() != 2 or not data[1] is int or data[0] not in [1, 2, 3]:
				return false
			if (data[0] == BattleSession.FTGChoice.SWAP and data[1] not in args[1]) or (data[0] == BattleSession.FTGChoice.DODGE and not args[2]):
				return false
			battle.submit_ftg_intercept(pid, data[0], data[1])
		"hiroari":
			if data.size() != 4 or not data.all(func(id): return id is int and (id==-1 or id in args[0])):
				return false
			var ids: Array[int] = []
			ids.assign(data)
			battle.submit_hiroari_targets(pid, ids)
		"hiano":
			if data.size() != 1 or data[0] not in [0, 1, 2]:
				return false
			battle.submit_hiano_interrupt(pid, data[0])
		"lake", "dream":
			if data.size() != 1 or data[0] not in args[0]:
				return false
			if kind == "lake":
				battle.submit_lake_blessing(pid, data[0])
			else:
				battle.submit_dream_end(pid, data[0])
		_:
			if data.size() != 1 or not data[0] is bool:
				return false
			match kind:
				"curtain": return battle.submit_night_curtain(pid,data[0])
				"palm": battle.submit_odd_even(pid,data[0])
				"bell": battle.submit_bell_decision(pid, data[0])
				"glory": battle.submit_glory_decision(pid, data[0])
				"dodge": battle.submit_phantom_dodge(pid, data[0])
				"counter": battle.submit_rasengan_counter(pid, data[0])
				"backtrack": battle.submit_backtrack_decision(pid, data[0])
				"takeover": battle.kotoamatsukami_made.emit(pid, data[0])
				_: return false
	return true

func _fallback(pid: int) -> void:
	if not waiting_for(pid):
		return
	match kind:
		"palm": _resolve(pid,[randf()<.5])
		"gesture", "tiebreak": _resolve(pid, [randi_range(1, 3)])
		"action": _resolve(pid, [PlayerState.ActionType.CHARGE, -1, -1, 0])
		"project": _resolve(pid, [-1, ""])
		"ftg": _resolve(pid, [BattleSession.FTGChoice.SKIP, -1])
		"hiano": _resolve(pid, [0])
		"lake", "dream": _resolve(pid, [pid])
		"hiroari": _resolve(pid, [args[0][0],args[0][0],args[0][0],args[0][0]])
		"forge": battle.finish_forge_automatically()
		_: _resolve(pid, [false])

func _expired() -> void:
	var current := ticket
	for player in battle.get_alive_players():
		var pid := player.player_id
		if ticket != current:
			break
		if not waiting_for(pid):
			continue
		if player.is_human and not player.is_ai_controlled:
			_missed[pid] = _missed.get(pid, 0) + 1
			if _missed[pid] >= IDLE_LIMIT:
				hand_off(pid)
				continue
		_fallback(pid)

func hand_off(pid: int) -> void:
	_absent[pid] = true
	var player := battle.get_player(pid)
	if player:
		player.is_ai_controlled = true
		control_changed.emit(pid)
		if kind == "action" and waiting_for(pid):
			battle.play_ai_action(player)
		else:
			_fallback(pid)

func reclaim(pid: int) -> void:
	_absent.erase(pid)
	_missed.erase(pid)
	var player := battle.get_player(pid)
	if player:
		player.is_ai_controlled = false
		battle.set_control_mode(pid, PlayerState.ControlMode.MANUAL)
		control_changed.emit(pid)
