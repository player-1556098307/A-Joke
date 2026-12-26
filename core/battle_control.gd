## 只控制自动出手的时机，结算仍统一走 BattleSession 的提交接口。
class_name BattleControl
extends RefCounted

const Mode = PlayerState.ControlMode
const Phase = BattleSession.GamePhase
const AUTO_DELAY := 0.3

var battle: BattleSession
var modes := {}
var _revision := {}

func _init(session: BattleSession) -> void:
	battle = session

func configure(config: Dictionary) -> void:
	if not battle._is_tower_mode:
		modes.clear()
	if config.has("auto_rps"):
		modes[0] = Mode.GESTURES if config.auto_rps else Mode.MANUAL
	_revision.clear()

func set_mode(pid: int, mode: int) -> bool:
	var player := battle.get_player(pid)
	if player == null or not player.is_human or mode < Mode.MANUAL or mode > Mode.AUTO:
		return false
	if battle._is_network_game and not battle._is_tower_mode and mode > Mode.GESTURES:
		return false
	player.control_mode = mode
	modes[pid] = mode
	_revision[pid] = _revision.get(pid, 0) + 1
	schedule(player)
	return true

func schedule(player: PlayerState) -> void:
	if not player.is_human or player.is_ai_controlled or not player.is_alive or player.control_mode == Mode.MANUAL:
		return
	var pid := player.player_id
	var phase := battle._current_phase
	match phase:
		Phase.ODD_EVEN_INPUT:
			if pid not in battle._odd_even_participants or battle._odd_even_choices.has(pid): return
		Phase.GESTURE_INPUT, Phase.TIEBREAK_INPUT:
			if player.current_gesture != PlayerState.Gesture.NONE:
				return
			var participants := battle._rps_participants if phase == Phase.GESTURE_INPUT else battle._tiebreak_candidates
			if pid not in participants:
				return
		Phase.ACTION_INPUT:
			if pid != battle._sole_winner_id or player.control_mode < Mode.ASSIST:
				return
			if player.control_mode == Mode.ASSIST and should_prompt(player):
				return
		_:
			return
	_revision[pid] = _revision.get(pid, 0) + 1
	battle.get_tree().create_timer(AUTO_DELAY).timeout.connect(
		_perform.bind(pid, battle.phase_id, _revision[pid]), CONNECT_ONE_SHOT)

func _perform(pid: int, expected_phase: int, rev: int) -> void:
	if not is_instance_valid(battle) or not battle.is_inside_tree() or battle.tower_dialogue_paused:
		return
	if battle.phase_id != expected_phase or _revision.get(pid) != rev:
		return
	var player := battle.get_player(pid)
	if player == null or not player.is_alive or not player.is_human or player.is_ai_controlled:
		return
	match battle._current_phase:
		Phase.ODD_EVEN_INPUT:
			battle.submit_odd_even(pid,battle._ai_controller.hands.choose_palm(pid,battle._odd_even_participants))
		Phase.GESTURE_INPUT:
			battle.submit_gesture(pid, battle._ai_controller.decide_gesture(player,battle._rps_participants))
		Phase.TIEBREAK_INPUT:
			battle.submit_tiebreak_gesture(pid, battle._ai_controller.decide_gesture(player,battle._tiebreak_candidates))
		Phase.ACTION_INPUT:
			if player.control_mode == Mode.AUTO:
				battle.play_ai_action(player)
			elif player.control_mode == Mode.ASSIST and not should_prompt(player):
				battle.submit_action(pid, PlayerState.ActionType.CHARGE, -1, -1)

func should_prompt(player: PlayerState) -> bool:
	if player.gate_count == 7 or player.energy >= player.max_energy:
		return true
	for base in player.get_all_skills():
		var skill := ActionRules.effective(player, base)
		if skill.rule_name() in ["普攻", "投影"]:
			continue
		if ActionRules.available(player, skill, battle.get_alive_players(), battle._distance_system):
			return true
	return false

## 临时托管保留限定技和生命值。优先保护低血量的自己，其次只使用普通攻击。
func cautious_action(player: PlayerState) -> Dictionary:
	var skills := player.get_all_skills()
	var choice := {"action":PlayerState.ActionType.CHARGE, "skill_index":-1, "target_id":-1}
	for i in skills.size():
		var skill := skills[i]
		if skill.is_limited or skill.energy_cost > player.energy or skill.bell_cost > 0:
			continue
		if ActionRules.cost_issue(player, skill) != "":
			continue
		if player.hp <= player.get_max_hp() / 2.0 and skill.skill_name in ["治疗", "恢复", "影分身", "Around Caliburn"]:
			if not ActionRules.needs_target(skill) or ActionRules.target_issue(player, skill, player, battle._distance_system).is_empty():
				return {"action":PlayerState.ActionType.USE_SKILL, "skill_index":i, "target_id":player.player_id}
		if skill.skill_name == "普攻":
			for other in battle.get_alive_players():
				if ActionRules.target_issue(player, skill, other, battle._distance_system).is_empty():
					choice = {"action":PlayerState.ActionType.USE_SKILL, "skill_index":i, "target_id":other.player_id}
					break
	return choice
