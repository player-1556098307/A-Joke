## 固定楼层与抽奖随机流，在淘汰入口注入胜利条件，验证整次挑战与真人选奖。
extends Node

const Op = NetworkProtocol.SrvOp
const Phase = BattleSession.GamePhase

class Host extends NetworkGameHost:
	var floors := []
	var picks := []
	var endings := []
	func _broadcast(op: int, data: Dictionary, _extra: Array[int]) -> void:
		match op:
			NetworkProtocol.SrvOp.TOWER_FLOOR_START: floors.append(data.floor)
			NetworkProtocol.SrvOp.TOWER_REWARD_PICKED: picks.append([data.player_index,data.buff.id])
			NetworkProtocol.SrvOp.TOWER_RUN_ENDED: endings.append(data.duplicate(true))

class Run extends TowerMatchHost:
	var sent := []
	func _send_offer(i: int) -> void:
		sent.append([i,_offers[i].duplicate(true)])

var passed := 0
var failed := 0

func check(ok: bool, label: String) -> void:
	if ok: passed += 1
	else:
		print("FAIL: ",label)
		failed += 1

func ids(buffs: Array) -> Array:
	return buffs.map(func(b): return b.id)

func party() -> Array:
	return [{"character":CharacterRegistry.get_character("naruto"),"is_human":true,"peer_id":2},
		{"character":CharacterRegistry.get_character("sasuke"),"is_human":true,"peer_id":3}]

func native_choice() -> void:
	var save := TowerCheckpoint.new()
	save.path = "user://test_tower_run_flow.run"
	var people := party()
	people[1].is_human = false
	var cfg := {"players":people,"tower_buffs_per_player":[[],[{"id":"spring"}]]}
	check(TowerCheckpoint.VERSION==1 and save.save_run(cfg,4,103,{},0)==OK,"写入精英层真人待选位置")
	SceneManager.last_tower_config = save.load_run()
	var battle = preload("res://scenes/tower/tower_battle.tscn").instantiate()
	battle.checkpoint.path = save.path
	add_child(battle)
	await get_tree().process_frame
	var panel: TowerRewardUI = battle._reward_ui
	var offered := ids(panel._current_choices)
	check(panel.visible and offered==["lifesteal","shield_wall","bati"],"真人可选三项，排除队友持有的唯一祝福")
	var button := panel._card_container.get_child(0) as Button
	button.pressed.emit()
	button.pressed.emit()
	var next := save.load_run()
	var buffs: Array = next.tower_buffs_per_player
	print("NATIVE_FLOW ",JSON.stringify([offered,ids(buffs[0]),ids(buffs[1]),next.floor,next.reward]))
	check(next.floor==5 and next.reward==-1 and next.run_seed==103,"真人确认后 AI 接续选奖并存入下一层")
	check(ids(buffs[0])==[offered[0]] and ids(buffs[1])==["spring","blade_power"],"重复点击不重复授予，AI 只选一次")
	battle.queue_free()
	GameManager.end_session()
	await get_tree().process_frame

func resolve_conflict(host: Host, run: Run) -> void:
	var a := ids(run._offers[0])
	var b := ids(run._offers[1])
	check(a.has("charge_bonus") and b.has("charge_bonus"),"两人抽中同一份唯一奖励")
	var stamp := run._reward_deadline_ms
	host.tower_reward_pick_received.emit(0,{"id":"charge_bonus","value":999})
	host.tower_reward_pick_received.emit(0,{"id":"charge_bonus"})
	check(host.picks.is_empty() and run._tm.get_current_floor()==1,"第一人重复提交不能提前广播或换层")
	host.tower_reward_pick_received.emit(1,{"id":"charge_bonus"})
	var fresh := ids(run._offers[1])
	check(not fresh.has("charge_bonus") and run._reward_deadline_ms==stamp,"冲突后只为后选者重抽，截止不延期")
	var count := run.sent.size()
	run._on_player_rejoined(0,1)
	check(run.sent.size()==count+1 and run.sent.back()[0]==1 and ids(run.sent.back()[1])==fresh,"重连重发当前候选")
	host.tower_reward_pick_received.emit(1,{"id":"charge_bonus"})
	check(host.picks.is_empty() and ids(run._offers[1])==fresh,"重连后拒绝上一份候选里已失效的奖励")
	host.tower_reward_pick_received.emit(1,{"id":fresh[0]})
	check(run._tm.battle.get_player(0).charge_bonus==1,"奖励采用服务端数值且仅注入一次")

func cooperative() -> void:
	var native := TowerRewardUI.new()
	add_child(native)
	native._rng.seed = 109
	var host := Host.new()
	add_child(host)
	var run := Run.new()
	host.tower_host = run
	host.add_child(run)
	var cfg := {"players":party(),"tower_mode":true}
	host.initialize_from_config(cfg)
	run.setup(host,"local",cfg)
	run._meta_rng.seed = 5
	run.start_run({"run_seed":103,"stats":{},"tower_buffs_per_player":[
		[{"id":"spring"}],[{"id":"soul_slash"},{"id":"immortal_medal"}]]})
	var gm := host._game_manager
	# 离线直调 RPC 的发送端编号为 0，模拟第二席的旧楼层消息。
	host._peer_to_player[0] = 1
	for level in range(1,17):
		check(run._tm.get_current_floor()==level,"按序进入第 %d 层" % level)
		if level==1:
			gm.get_player(0).hp = 0
			gm.get_player(1).limited_skills_used.append("斩魂")
			gm.get_player(1).hp = 0
		if level==2: gm.set_control_mode(0,PlayerState.ControlMode.AUTO)
		if level==3:
			gm.set_control_mode(0,PlayerState.ControlMode.MANUAL)
			host.turns.hand_off(0)
		if level==4: host.turns.reclaim(0)
		gm._match_record.player_stats[1].win_count = 1
		for p in gm.get_alive_players():
			if p.team_id==2: p.hp=0
		gm._enter_phase(Phase.ELIMINATION)
		if level==16:
			var boss := gm.get_player(2)
			check(boss.is_zeus_phase2 and not run._reward_phase,"最终层换形态不提前发奖")
			boss.hp = 0
			gm._enter_phase(Phase.ELIMINATION)
		if level==1:
			check(ids(run._buffs_per_player[0])==["spring"] and run._buffs_per_player[1].is_empty(),"队友离场后按原席位清理斩魂与免死金牌")
		var taken := ids(run._buffs_per_player[0])+ids(run._buffs_per_player[1])
		var eligible := ids(native._pick_random_rewards(100,level in [4,8,12],taken))
		check(eligible.has("blade_power_2")==(level in [4,8,12]),"高级祝福只在 4、8、12 层")
		check(eligible.has("swift") and not eligible.has("spring"),"可叠加项保留，跨席位唯一项排除")
		if level==1: check(eligible.has("soul_slash") and eligible.has("immortal_medal"),"已消耗项重新入池")
		var hands := []
		for i in run._offers:
			var hand := ids(run._offers[i])
			hands.append(hand)
			check(hand.size()==3 and hand.all(func(id):return eligible.has(id)),"服务端与原生候选资格一致 %d" % level)
		check(run._offers.size()==(1 if level in [2,3] else 2),"全自动与托管由主机代选")
		print("TOWER_FLOW ",JSON.stringify([level,run._tm.get_current_enemy_name(),hands,str(run._meta_rng.state)]))
		if level==1:
			resolve_conflict(host,run)
		else:
			if run._offers.has(0):
				host.tower_reward_pick_received.emit(0,run._offers[0][0])
			check(host.picks.size()==(level-1)*2,"仍在等待整队确认")
			if level==2:
				host.client_submit_reward_pick(1,{"floor":1,"id":run._offers[1][0].id})
				check(run._reward_phase and host.picks.size()==2,"旧楼层消息即使包含本层可选 ID 也无效")
			if level==6:
				seed(106)
				run._reward_deadline_ms = Time.get_ticks_msec()
			host.tower_reward_pick_received.emit(1,run._offers[1][0])
			if run._reward_phase:
				host.tower_reward_pick_received.emit(1,run._offers[1][0])
		if level==6: check(host.picks.back()==[1,"blade_power"],"截止点自动选择而非提交的神速")
		run._on_pick_timeout(level)
		check(host.picks.size()==level*2,"每席最终只确认一项，旧超时不影响后续楼层")
	check(host.floors==range(1,17) and host.endings.size()==1,"依次开层十六次，只结束整次挑战一次")
	check(host.endings[0].victory and host.endings[0].floor==16 and host.endings[0].stats[1].win_count==16,"末层结算含全部楼层统计")
	print("TOWER_PICKS ",JSON.stringify(host.picks))
	host.queue_free()
	native.queue_free()

func rewind_blessing(key: String) -> void:
	var host := Host.new()
	add_child(host)
	var run := Run.new()
	host.tower_host = run
	host.add_child(run)
	var cfg := {"players":party(),"tower_mode":true}
	cfg.players[1].character = CharacterRegistry.get_character("shisui_new")
	host.initialize_from_config(cfg)
	run.setup(host,"rewind",cfg)
	run.start_run({"run_seed":103,"floor":8,"stats":{},"tower_buffs_per_player":[
		[{"id":key},{"id":"vitality","value":1.0}],[]]})
	var gm := host._game_manager
	var player := gm.get_player(0)
	var enemy := gm.get_player(2)
	check(gm._match_record.player_stats[0].max_hp == player.get_max_hp() and player.hp == 7,"楼层注入生命后更新统计")
	player.hp = 1
	enemy.is_human = true
	enemy.energy = 2
	gm.get_player(1).energy = 3
	await get_tree().process_frame
	for winner in [2,1]:
		for id in gm._rps_participants.duplicate():
			gm.submit_gesture(id,PlayerState.Gesture.ROCK if id == winner else PlayerState.Gesture.SCISSORS)
		gm._resolve_timer.stop()
		gm._on_resolve_timer_timeout()
		if winner == 2:
			var index := enemy.get_all_skills().find(gm._get_skill_by_name(enemy,"普攻"))
			check(gm.submit_action(2,PlayerState.ActionType.USE_SKILL,index,0),"命中保命祝福")
			check(run._buffs_per_player[0][0].get("_consumed",false),"消耗标志已同步 " + key)
		else:
			check(host.turns.submit(1,host.turns.ticket,"backtrack",[true]),"按当前票号回溯")
	check(player.hp == 1 and (player.immortal_medal if key=="immortal_medal" else player.niepan_active),"战斗回退 " + key)
	run._cleanup_consumed_buffs()
	check(key in run._all_obtained_ids() and not run._buffs_per_player[0][0].get("_consumed",false),"回溯后持有唯一道具 " + key)
	host.queue_free()
	await get_tree().process_frame

func _ready() -> void:
	await get_tree().process_frame
	await native_choice()
	await rewind_blessing("immortal_medal")
	await rewind_blessing("niepan")
	cooperative()
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)
