extends Node

class InstantHost extends NetworkGameHost:
	var picks := []
	func _broadcast(op: int, data: Dictionary, _peers: Array[int]) -> void:
		if op == NetworkProtocol.SrvOp.TOWER_REWARD_PICKED:
			picks.append(data.player_index)

class InstantRun extends TowerMatchHost:
	var rejected := []
	func _send_offer(i: int) -> void:
		game_host.submit_tower_reward(i,{"floor":_tm.get_current_floor(),"id":17})
		rejected.append(i in _pending_humans and not _pending_picks.has(i))
		game_host.submit_tower_reward(i,{"floor":_tm.get_current_floor(),"id":_offers[i][0].id})

var passed := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
	else:
		failed += 1
		print("FAIL: ",label)

func _ready() -> void:
	await get_tree().process_frame
	var panel := TowerRewardUI.new()
	add_child(panel)
	var choices := []
	panel.reward_selected.connect(func(buff): choices.append(buff.id))
	panel.start_with_choices([TowerRewards.lookup("clone")])
	var stale := panel._card_container.get_child(0) as Button
	panel.start_with_choices([TowerRewards.lookup("swift")])
	stale.pressed.emit()
	check(choices.is_empty(),"已换页的卡片不能替当前页面选择")
	var current := panel._card_container.get_child(0) as Button
	current.pressed.emit()
	current.pressed.emit()
	check(choices == ["swift"],"当前卡片只确认一次")

	var party := [{"character":CharacterRegistry.get_character("naruto"),"is_human":true},
		{"character":CharacterRegistry.get_character("sasuke"),"is_human":true}]
	var mirror := TowerManager.new()
	add_child(mirror)
	var stats := {}
	mirror.start_tower(party,9,stats,TowerManager.Entry.MIRROR)
	mirror.battle._match_record.player_stats[0].win_count = 2
	mirror.battle.game_over.emit(0,mirror.battle._match_record)
	mirror.start_next_floor()
	check(mirror.get_current_floor()==9 and stats.is_empty(),"联机镜像不推进、不累计服务端统计")
	mirror.queue_free()

	var host := InstantHost.new()
	add_child(host)
	var config := {"players":party,"tower_mode":true}
	host.initialize_from_config(config)
	var run := InstantRun.new()
	host.tower_host = run
	host.add_child(run)
	run.setup(host,"test",config)
	run._meta_rng.seed = 103
	run.start_run()
	run._on_floor_cleared(1,"")
	check(run.rejected.size() >= 2 and not run.rejected.has(false),"无效 ID 不占用任何席位的选择")
	check(host.picks == [0,1] and run._tm.get_current_floor()==2,"两人立即回复只在全员确认后换层")
	run._on_pick_timeout(1)
	run._on_floor_cleared(1,"")
	check(host.picks == [0,1] and run._tm.get_current_floor()==2,"过时事件不重复发奖")
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
