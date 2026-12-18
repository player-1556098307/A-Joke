extends Node

var failed := 0
var passed := 0

func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
	else:
		print("FAIL: ", what)
		failed += 1

func start_round() -> void:
	var players := []
	for id in ["caster", "naruto", "sasuke", "sakura"]:
		players.append({"name":id, "character":CharacterRegistry.get_character(id), "is_human":true, "team_id":1 if players.size()<2 else 2})
	GameManager.setup_game({"players":players})
	await get_tree().process_frame
	for i in 4:
		GameManager.submit_gesture(i, PlayerState.Gesture.ROCK if i == 0 else PlayerState.Gesture.SCISSORS)
	GameManager._resolve_timer.stop()
	GameManager._on_resolve_timer_timeout()
	check(GameManager._current_phase == GameManager.GamePhase.ACTION_INPUT, "caster wins action")

func check_phantoms() -> void:
	var gm := GameManager
	var players := []
	for id in ["shisui_new","sakura","naruto","sasuke"]:
		players.append({"name":id,"character":CharacterRegistry.get_character(id),"is_human":true,"team_id":1 if players.size()<2 else 2})
	gm.setup_game({"players":players})
	await get_tree().process_frame
	for i in 4:
		gm.submit_gesture(i, PlayerState.Gesture.ROCK if i == 0 else PlayerState.Gesture.SCISSORS)
	gm._resolve_timer.stop()
	gm._on_resolve_timer_timeout()
	var actor := gm.get_player(0)
	var dance := gm._get_skill_by_name(actor,"日影舞")
	var idx := actor.get_all_skills().find(dance)
	actor.energy = 3
	actor.phantom_count = 2
	check(ActionRules.cost_issue(actor,dance).contains("1 幻影"),"shows missing phantom")
	check(SkillArt.cost(actor,dance).contains("3幻影"),"shows both costs")
	check(not gm.submit_action(0, PlayerState.ActionType.USE_SKILL, idx, 2),"not enough phantoms")
	check(gm._current_phase == gm.GamePhase.ACTION_INPUT and actor.energy == 3 and actor.phantom_count == 2,"no lost turn or cost")
	actor.phantom_count = 3
	check(gm.submit_action(0, PlayerState.ActionType.USE_SKILL, idx, 2),"three phantoms and three energy")
	if gm._hiroari_pending.is_empty():
		return
	gm.get_player(2).hp = 1
	gm.get_player(3).hp = 1
	var ally_hp := gm.get_player(1).hp
	var my_hp := actor.hp
	gm.submit_hiroari_targets(0, [2,2,2,2])
	check(gm.get_player(2).hp == 0 and gm.get_player(3).hp == 0,"remaining hits transfer to next enemy")
	check(gm.get_player(1).hp == ally_hp and actor.hp == my_hp,"extra hits never spill onto team")
	check(actor.phantom_count == 0 and actor.energy == 0,"paid exactly once")

func check_forge() -> void:
	var gm := GameManager
	for scenario in ["self","range","instant","support","splash"]:
		var party := []
		var source := "caster" if scenario == "support" else ("naruto_fy" if scenario in ["instant","splash"] else "naruto")
		for id in ["caster",source,"sasuke","sakura"]:
			party.append({"name":id,"character":CharacterRegistry.get_character(id),"is_human":true,"team_id":1 if party.size()<2 else 2})
		gm.setup_game({"players":party})
		await get_tree().process_frame
		var caster := gm.get_player(0)
		var ally := gm.get_player(1)
		caster.sword_forge_unlocked = true
		for i in 4:
			gm.submit_gesture(i, PlayerState.Gesture.ROCK if i == 0 else PlayerState.Gesture.SCISSORS)
		gm._resolve_timer.stop()
		gm._on_resolve_timer_timeout()
		var index := caster.get_all_skills().find(gm._get_skill_by_name(caster,"圣剑锻造"))
		check(gm.submit_action(0,PlayerState.ActionType.USE_SKILL,index,1),"forge begins")
		var free_skill: String = {"self":"影分身","range":"螺旋丸","instant":"螺旋丸","support":"Around Caliburn","splash":"螺旋手里剑"}[scenario]
		var skill := gm._get_skill_by_name(ally,free_skill)
		var slot: int = gm._sword_forge_pending.target_skills.find(skill)
		var energy := ally.energy
		match scenario:
			"self":
				gm.submit_sword_forge(1,slot,-1)
				check(ally.clone_count == 0 and not gm._sword_forge_pending.is_empty(),"only the caster can pick a skill")
				gm.submit_sword_forge(0,slot,-1)
				check(ally.clone_count == 1,"self forge does not require enemy")
			"range","instant":
				var hp := gm.get_player(3).hp
				gm.submit_sword_forge(0,slot,0)
				check(not gm._sword_forge_pending.is_empty(),"forge cannot attack ally")
				gm.submit_sword_forge(0,slot,3)
				if scenario == "instant":
					check(gm.get_player(3).hp == hp - 3,"forge ignores distance")
				else:
					var hits := gm.get_player(3).delayed_damages
					check(gm.get_player(3).hp == hp and hits.size()==1 and hits[0].damage==3,"delayed variation retains timing beyond normal range")
			"support":
				gm.submit_sword_forge(0,slot,1)
				check(ally.shield == -1 and ally.damage_double_next,"free shield applies both effects")
			"splash":
				gm.submit_sword_forge(0,slot,2)
				check(gm.get_player(3).knockdown_turns > 0,"splash reaches adjacent player")
		check(ally.energy == energy and caster.energy == 2,"only caster pays")
		check(gm._sword_forge_pending.is_empty() and gm._lake_blessing_pending.get("player_id",-1)==0,"returns to independent blessing")

func _ready() -> void:
	await get_tree().process_frame
	var gm := GameManager
	for wrong in [[1, -1, -1], [0, 1, -1], [0, 0, 1], [0, 0, 0], [0, 0, 12], [0, 1, 2]]:
		await start_round()
		gm.get_player(2).untargetable_turns = 1
		var idx: int = wrong[1]
		var action := PlayerState.ActionType.CHARGE if idx == -1 else PlayerState.ActionType.USE_SKILL
		gm.submit_action(wrong[0], action, idx, wrong[2])
		check(gm._current_phase == gm.GamePhase.ACTION_INPUT and gm.get_player(0).energy == 5, "reject invalid input without cost or turn loss %s" % [wrong])
	var ui = preload("res://scenes/game_ui.tscn").instantiate()
	add_child(ui)
	for target_id in [0,1]:
		await start_round()
		ui.setup_players(gm.get_alive_players())
		ui._on_action_required(0)
		await get_tree().process_frame
		var p := gm.get_player(0)
		var index := -1
		for skill in p.get_all_skills():
			index += 1
			if skill.skill_name == "Around Caliburn":
				ui._on_skill_button_pressed(index,skill)
				break
		check(ui.target_panel.visible and gm._current_phase == gm.GamePhase.ACTION_INPUT, "support skill opens target picker")
		if not ui.target_panel.visible:
			continue
		check(p.energy == 5, "opening target picker does not spend energy")
		ui._on_target_selected(target_id, index)
		var target := gm.get_player(target_id)
		check(target.shield == -1 and target.damage_double_next, "shield and next hit for target %d" % target_id)
		check(p.energy == 2, "paid once")
		gm.submit_action(0, PlayerState.ActionType.USE_SKILL,index,target_id)
		check(p.energy == 2, "late double tap ignored")
		check(gm._current_phase == gm.GamePhase.END_PHASE and not gm._lake_blessing_pending.is_empty(), "independent follow-up decision")
		gm.submit_lake_blessing(0,1)
		check(gm._current_round_number == 2, "next round")
	await get_tree().process_frame
	ui.queue_free()
	await get_tree().process_frame
	await check_phantoms()
	await check_forge()
	print("PASS=%d FAIL=%d" % [passed, failed])
	get_tree().quit(1 if failed else 0)
