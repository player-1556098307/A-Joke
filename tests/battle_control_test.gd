extends Node

var passed := 0
var failed := 0
const Mode = PlayerState.ControlMode

func check(ok: bool, msg: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL: ",msg)

func duel(id: String) -> PlayerState:
	GameManager.setup_game({"players": [
		{"name":"P", "is_human":true,"character":CharacterRegistry.get_character(id)},
		{"name":"T", "is_human":true,"character":CharacterRegistry.get_character("naruto")}
	]})
	await get_tree().process_frame
	return GameManager.get_player(0)

func win() -> void:
	GameManager.submit_gesture(0, PlayerState.Gesture.ROCK)
	GameManager.submit_gesture(1, PlayerState.Gesture.SCISSORS)
	GameManager._resolve_timer.stop()
	GameManager._on_resolve_timer_timeout()

func _ready() -> void:
	await get_tree().process_frame
	var gm := GameManager
	var p := await duel("mightgai")
	gm.set_control_mode(0,Mode.GESTURES)
	win()
	check(gm._current_phase == gm.GamePhase.ACTION_INPUT and p.energy == 0, "auto gesture hands back action")
	gm.set_control_mode(0, Mode.ASSIST)
	await get_tree().create_timer(0.5).timeout
	check(p.gate_count == 1 and p.energy == 1, "assist charges when no special skill")
	p = await duel("mightgai")
	p.gate_count = 7
	gm.set_control_mode(0,Mode.ASSIST)
	win()
	await get_tree().create_timer(0.5).timeout
	check(p.gate_count == 7 and not p.burning and gm._current_phase == gm.GamePhase.ACTION_INPUT, "assist stops at last gate")
	gm.set_control_mode(0,Mode.AUTO)
	await get_tree().create_timer(0.45).timeout
	check(p.gate_count == 8 and p.burning and gm._current_round_number == 2, "auto triggers gate only once")
	gm.set_control_mode(0,Mode.MANUAL)
	p.energy = 0
	p.hp = 11
	win()
	var night := gm._get_skill_by_name(p,"夜凯")
	check(ActionRules.hp_cost(p,night) == 5 and gm.controls.should_prompt(p),"零气仍可血付夜凯")
	gm.set_control_mode(0,Mode.ASSIST)
	await get_tree().create_timer(.5).timeout
	check(gm._current_phase == gm.GamePhase.ACTION_INPUT and p.hp == 11 and p.energy == 0,
		"半自动不抢聚气，不代扣生命")
	check(gm.submit_action(0,PlayerState.ActionType.USE_SKILL,p.get_all_skills().find(night),1,5),"玩家仍能自行支付生命")
	p = await duel("caster")
	gm.set_control_mode(0, Mode.AUTO)
	win()
	await get_tree().create_timer(0.48).timeout
	check(gm._current_round_number == 2 and gm._lake_blessing_pending.is_empty(), "auto completes follow-up decisions")
	p = await duel("caster")
	gm.set_control_mode(0, Mode.AUTO)
	gm.set_control_mode(0, Mode.MANUAL)
	await get_tree().create_timer(0.48).timeout
	check(p.current_gesture == PlayerState.Gesture.NONE, "takeover cancels queued gesture")
	gm._is_network_game = true
	check(not gm.set_control_mode(0,Mode.AUTO), "no voluntary PvP bot")
	check(gm.set_control_mode(0,Mode.GESTURES), "PvP auto gesture")
	gm._is_tower_mode = true
	check(gm.set_control_mode(0,Mode.AUTO), "co-op auto mode")
	gm._is_network_game = false
	p = await duel("emiya")
	p.energy = 2
	win()
	check(gm._current_phase == gm.GamePhase.PREPARATION, "projection requested")
	gm.submit_project_skill(0,1,"res://resources/characters/skills/夜凯.tres")
	check(p.projected_skill == null and p.energy == 2 and gm._current_phase == gm.GamePhase.PREPARATION, "reject unrelated skill")
	gm.submit_project_skill(0,-1,"")
	check(gm._current_phase == gm.GamePhase.ACTION_INPUT, "skip projection resumes action")
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
