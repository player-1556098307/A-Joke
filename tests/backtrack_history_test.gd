extends "res://tests/round_boundaries_test.gd"

func _ready() -> void:
	add_child(gm)
	await start(["sasuke","naruto","shisui_new"])
	var p := gm.get_player(1)
	var caster := gm.get_player(2)
	caster.energy = 3
	p.delayed_damages.append({"trigger_in":1,"damage":1.5,"attacker_id":0})
	p.limited_skills_used.append("旧限定")
	p.ftg_marked_by.append(0)
	gm._distance_system.swap_seats(1,2)
	gm._distance_system.modify_distance(0,1,2)
	gm._capture_round_pre_snapshot()
	var saved := gm._last_round_pre_snapshot
	var history := PlayerStateSnapshot.from_player(p)
	var phase := gm.phase_id
	var charges := []
	gm.player_charged.connect(func(id,value): charges.append([id,value]))
	for i in 2:
		gm._process_delayed_damages()
		check(p.hp == 4.5 and p.delayed_damages.is_empty(),"每次推进只结算一笔")
		p.ftg_marked_by.clear()
		p.limited_skills_used.append("后来使用")
		p.fatal_damage_source = "未来"
		p.is_ai_controlled = true
		gm._distance_system.remove_player(1)
		gm._distance_system.modify_distance(0,1,3)
		BattleBacktrack.restore(gm,saved)
		check(p.hp == 6 and p.delayed_damages[0].trigger_in == 1,"回溯恢复生命与队列")
		check(p.limited_skills_used == ["旧限定"] and p.ftg_marked_by == [0],"恢复技能和标记集合")
		check(p.is_ai_controlled and p.fatal_damage_source.is_empty(),"保留当前控制权，撤销后来的致死原因")
		check(gm._distance_system._seat_order == [0,2,1] and gm.get_distance(0,1) == 3,"恢复座次及原偏移")
		check(gm.phase_id == phase and charges.is_empty(),"还原操作不重开输入或收费")
	check(history.hp == 6 and history.ftg_marked_by == [0],"历史展示不追随当前对象")
	gm._prev_round_pre_snapshot = saved
	gm._apply_backtrack(caster)
	gm._apply_backtrack(caster)
	check(charges == [[2,2]] and caster.energy == 2,"每份可用快照只消费一次")
	check(gm._match_record.player_stats[1].total_damage_taken == 3,"回溯不倒扣历史统计")
	test_legacy_record()
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)

func test_legacy_record() -> void:
	var legacy := {"winner_id":1,"player_stats":{"0":{"player_id":0,"elimination_round":2},
		"1":{"player_id":1}},"skill_use_logs":[{"actor_id":1,"skill_name":"普攻"}],
		"round_snapshots":[{"gestures":{1:1},"actions":[{"actor_id":1,"effect_results":[{"damage":1}]}],
		"player_states_after":[{"player_id":1,"hp":4.5,"has_shield":true,"lost_skills":["千鸟"]}]}]}
	var record := MatchRecord.from_dict(legacy)
	legacy.round_snapshots[0].gestures.clear()
	legacy.round_snapshots[0].actions[0].effect_results[0].damage = 99
	legacy.round_snapshots[0].player_states_after[0].lost_skills.clear()
	var round_data := record.round_snapshots[0]
	var state := round_data.player_states_after[0]
	check(record.has_won(1) and record.player_stats[0].elimination_round == 2,"旧记录赢家与离场回合")
	check(record.skill_use_logs[0].skill_name == "普攻" and state.max_energy == 999,"旧技能记录与缺省上限")
	check(state.has_shield and state.hp == 4.5 and state.lost_skills == ["千鸟"],"旧展示字段独立恢复")
	check(round_data.gestures == {1:1} and round_data.actions[0].effect_results[0].damage == 1,"解码后独立保留手势及效果")
	var saved: Dictionary = record.to_dict().player_stats["0"]
	check(saved.get("character_path") == "" and saved.get("elimination_round") == 2,"缺少角色路径的旧统计可再次序列化")
