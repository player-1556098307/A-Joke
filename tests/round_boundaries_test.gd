extends Node

const Gesture = PlayerState.Gesture
const Action = PlayerState.ActionType
const Phase = BattleSession.GamePhase
var gm := BattleSession.new()
var passed := 0
var failed := 0

func check(ok: bool, message: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL: ", message)

func start(ids: Array) -> void:
	var players := []
	for id in ids:
		var cd := CharacterRegistry.get_character(id)
		if id == "zeus":
			cd = preload("res://resources/characters/tower/宙斯（幻象）.tres")
		players.append({"name":id, "character":cd, "is_human":true})
	gm.setup_game({"players":players, "allow_watch":true, "tower_mode":"zeus" in ids})
	await get_tree().process_frame

func resolve() -> void:
	gm._resolve_timer.stop()
	gm._on_resolve_timer_timeout()

func win(pid: int) -> void:
	for id in gm._rps_participants.duplicate():
		gm.submit_gesture(id, Gesture.ROCK if id == pid else Gesture.SCISSORS)
	resolve()

func cast(pid: int, skill: String, target: int) -> void:
	var player := gm.get_player(pid)
	var index := player.get_all_skills().find(gm._get_skill_by_name(player, skill))
	check(gm.submit_action(pid, Action.USE_SKILL, index, target), "提交 " + skill)

func test_takeover() -> void:
	for cause in ["普攻","灼烧","九尾","狂战士"]:
		await start(["shisui","naruto","sasuke"])
		var shisui := gm.get_player(0)
		shisui.energy = 4
		gm.get_player(1).hp = 5
		gm.get_player(2).energy = 6
		win(0)
		cast(0,"须佐能乎·斩",1)
		win(0)
		cast(0,"须佐能乎·螺旋",1)
		gm.kotoamatsukami_made.emit(0,true)
		check(shisui.takeover_active and shisui.hp == 3, "成功夺舍")
		if cause in ["普攻","灼烧"]:
			win(2)
			cast(2,"豪火球之术",0)
			win(2)
			if cause == "灼烧":
				gm.submit_action(2,Action.CHARGE,-1,-1)
			else:
				cast(2,"普攻",0)
		else:
			win(2)
			if cause == "九尾":
				gm.get_player(2).nine_tails_stage = 2
			else:
				shisui.hp = 1
				shisui.berserker = true
				shisui.took_damage_this_round = true
			gm.submit_action(2,Action.CHARGE,-1,-1)
		check(shisui.is_alive and not shisui.takeover_active and shisui.hp == 6 and
			shisui.character == CharacterRegistry.get_character("shisui"), "03 夺舍体死亡回退 " + cause)
		check(gm._current_phase == Phase.GESTURE_INPUT and gm.get_distance(0,2) == 1 and
			gm._match_record.player_stats[0].elimination_round == -1, "03 回退后仍能参与下一轮")

func test_palm_stun() -> void:
	for size in [5,8]:
		var ids := ["sasuke","naruto","sakura","naruto_fy","xiye","minato","herta","caster"]
		await start(ids.slice(0,size))
		gm.get_player(0).energy = 2
		for id in size:
			gm.submit_odd_even(id, id == 0 or (size == 8 and id == 2))
		resolve()
		if size == 8:
			win(0)
		cast(0,"千鸟",1)
		var target := gm.get_player(1)
		check(target.paralyze_turns == 1 and target.current_gesture == Gesture.SKIP,
			"04 黑白配落选不提前消耗新麻痹 " + str(size))
		if size == 8:
			check(1 not in gm._odd_even_participants, "04 麻痹者不参与下一轮黑白配")
			for id in gm._odd_even_participants:
				gm.submit_odd_even(id,id == 0)
			resolve()
		else:
			check(gm._current_phase == Phase.GESTURE_INPUT and 1 not in gm._rps_participants,
				"04 只剩四人出拳")
			win(0)
		gm.submit_action(0,Action.CHARGE,-1,-1)
		check(target.paralyze_turns == 0 and 1 in gm._odd_even_participants, "04 实际跳过一轮后恢复")

func test_nine_tails() -> void:
	await start(["minato","sakura"])
	var minato := gm.get_player(0)
	var target := gm.get_player(1)
	minato.energy = 5
	win(0)
	cast(0,"漂泊九尾",-1)
	check(target.hp == 6.5 and minato.nine_tails_stage == 1, "06 释放轮只造成三次半点伤害")
	win(0)
	gm.submit_action(0,Action.CHARGE,-1,-1)
	check(target.hp == 4.5 and minato.nine_tails_stage == 2 and minato.nine_tails_invincible,
		"06 下回合末第二段且无敌持续")
	win(0)
	gm.submit_action(0,Action.CHARGE,-1,-1)
	check(target.hp == 0.5 and minato.nine_tails_stage == 0 and not minato.nine_tails_invincible,
		"06 下下回合末第三段并退出无敌")
	await start(["sasuke","minato"])
	minato = gm.get_player(1)
	minato.energy = 5
	gm.get_player(0).energy = 3
	win(0)
	cast(0,"豪火球之术",1)
	check(minato.hp == 6 and minato.delayed_damages.size() == 1, "07 已排入一次灼烧")
	win(1)
	cast(1,"漂泊九尾",-1)
	check(minato.nine_tails_invincible and minato.hp == 6 and minato.delayed_damages.is_empty(),
		"07 无敌拦截到期灼烧并清理队列")

func test_summon_rewind() -> void:
	await start(["shisui_new","zeus"])
	gm.get_player(0).energy = 1
	gm.get_player(1).energy = 0
	win(1)
	cast(1,"变异军团",1)
	cast(1,"神盾",1)
	var summon := gm._players.back() as PlayerState
	summon.is_human = true
	check(gm._players.size() == 3, "08 宙斯召唤成功")
	win(0)
	gm.submit_backtrack_decision(0,true)
	check(gm.get_player(summon.player_id) == null and gm._distance_system._seat_order == [0,1],
		"08 回溯撤回新增成员及座位")
	check(gm.get_player(1).hp == 50 and gm.get_player(1).shield == 0, "08 不触发死亡爆炸")
	gm.submit_action(0,Action.CHARGE,-1,-1)
	check(gm._rps_participants == [0,1], "08 下轮名单无已撤销召唤物")

func test_delayed_damage_rewind() -> void:
	await start(["sasuke","naruto","shisui_new"])
	gm.get_player(0).energy = 3
	gm.get_player(2).energy = 1
	var target := gm.get_player(1)
	win(0)
	cast(0,"豪火球之术",1)
	win(1)
	var saved: Array = gm._last_round_pre_snapshot.states[1].delayed_damages
	check(saved.size() == 1 and saved[0].trigger_in == 1, "25 快照记录尚余一轮的灼烧")
	gm.submit_action(1,Action.CHARGE,-1,-1)
	check(target.hp == 3 and target.delayed_damages.is_empty(), "25 当前灼烧到期并移出队列")
	check(saved.size() == 1 and saved[0].trigger_in == 1, "25 结算不改动历史倒计时")
	win(2)
	gm.submit_backtrack_decision(2,true)
	check(target.hp == 4 and target.delayed_damages.size() == 1 and target.delayed_damages[0].trigger_in == 1,
		"25 回溯恢复灼烧前的生命与剩余回合")
	gm.submit_action(2,Action.CHARGE,-1,-1)
	check(target.hp == 3 and target.delayed_damages.is_empty(), "25 恢复后的灼烧只触发一次")
	check(saved.size() == 1 and saved[0].trigger_in == 1, "25 恢复后再次结算仍不改动历史")

func _ready() -> void:
	add_child(gm)
	await test_takeover()
	await test_palm_stun()
	await test_nine_tails()
	await test_summon_rewind()
	await test_delayed_damage_rewind()
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
