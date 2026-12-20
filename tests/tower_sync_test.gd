## 后期楼层的快照必须可独立重建，并按开局座位编号消费祝福。
extends Node

var passed := 0
var failed := 0

func check(ok: bool, reason: String) -> void:
	if not ok:
		print("FAIL: ",reason)
		failed += 1
	else:
		passed += 1

func _ready() -> void:
	await get_tree().process_frame
	var host := TowerMatchHost.new()
	add_child(host)
	var tower := TowerManager.new()
	host.add_child(tower)
	host._tm = tower
	tower.config_overrides = {"mirror_only":true}
	tower.set_auto_advance(false)
	tower.set_seed(37262)
	var party := [{"character":CharacterRegistry.get_character("naruto"),"is_human":true},
		{"character":CharacterRegistry.get_character("caster"),"is_human":true}]
	tower.start_tower(party,11)
	var frames: Array = []
	for p in GameManager._players:
		var entry := NetworkProtocol.serialize_player_state(p)
		frames.append(entry)
		if p.team_id != 2: continue
		check(not entry.char_id.is_empty() and ResourceLoader.exists(entry.char_id),"late enemy path "+p.player_name)
		if entry.char_id.is_empty(): continue
		var original := load(entry.char_id) as CharacterData
		check(original.max_hp+6==entry.max_hp,"floor HP plus six, base unchanged")
		var stats := PlayerMatchStats.new()
		stats.character = p.character
		check(stats.to_dict().character_path==entry.char_id,"record has same source")
	var first := GameManager.get_player(0)
	var second := GameManager.get_player(1)
	host._buffs_per_player = [[{"id":"spring"},{"id":"charge_bonus"}],[{"id":"niepan"},{"id":"soul_slash"},{"id":"regen"}]]
	first.is_alive = false
	first.limited_skills_used.append("回春")
	second.limited_skills_used.append("斩魂")
	host._on_blessing_triggered(1,"涅槃")
	check(host._buffs_per_player[1][0].get("_consumed",false),"second player's revival consumed after lead died")
	host._cleanup_consumed_buffs()
	check(host._buffs_per_player==[[{"id":"charge_bonus"}],[{"id":"regen"}]],"both seats only lose spent blessings")
	var mob := GameManager.get_player(2)
	for entry in [{"id":"bati"},{"id":"vitality_2","value":3.0},{"id":"charge_bonus"},{"id":"immortal_medal"},{"id":"niepan"}]:
		TowerMatchHost.TowerBuffs.apply_buff(mob,entry)
	mob.damage_bonus_basic = 2.0
	mob.hp -= 3
	frames[2] = NetworkProtocol.serialize_player_state(mob)
	if not frames[2].char_id.is_empty():
		mob.character = load(frames[2].char_id)
	mob.max_hp_bonus = 0
	mob.hp = 1
	mob.bati_active = false
	mob.immortal_medal = false
	mob.niepan_active = false
	mob.charge_bonus = 0
	mob.damage_bonus_basic = 0
	ClientStateSync.apply_full_sync(bytes_to_var(var_to_bytes(frames)))
	check(mob.hp==frames[2].hp and mob.get_max_hp()==frames[2].max_hp,"life and late-floor maximum restored")
	check(mob.bati_active and mob.immortal_medal and mob.niepan_active,"defensive traits restored")
	check(mob.charge_bonus==1 and mob.damage_bonus_basic==2,"charge and attack restored")
	host._run_seed = tower.run_seed
	host._enemy_buffs = [{"player_id":2,"buffs":[{"id":"regen","value":1}]}]
	var floor_data: Dictionary = bytes_to_var(var_to_bytes(host._floor_snapshot()))
	tower.start_tower(party,16)
	var boss := GameManager.get_player(2)
	boss.action_points=2
	var snapshot := NetworkProtocol.serialize_player_state(boss)
	boss.is_zeus_boss = false
	boss.action_points=0
	ClientStateSync.apply_full_sync([snapshot])
	check(boss.is_zeus_boss and boss.action_points==2,"boss stage and action points")
	GameManager.end_session()
	await _check_mirror(party,floor_data,frames)
	print("PASS=%d FAIL=%d" % [passed,failed])
	get_tree().quit(1 if failed else 0)

func _check_mirror(party: Array, floor_data: Dictionary, frames: Array) -> void:
	# 走实际客户端的消息分发，通过镜像重建中途加入的第 11 层。
	var view = preload("res://scenes/tower/tower_battle.tscn").instantiate()
	SceneManager.last_tower_config = {"players":party}
	view.fast_mode = true
	add_child(view)
	view._is_net = true
	view.tower_mgr.config_overrides = {"mirror_only":true}
	var client := NetworkGameClient.new()
	view._net_client = client
	view._ui.bind_client(client)
	client.tower_floor_start_received.connect(view._on_net_floor_start)
	client.tower_run_sync_received.connect(view._on_net_run_sync)
	client.server_broadcast(NetworkProtocol.SrvOp.TOWER_FLOOR_START,floor_data)
	check(view.tower_mgr.get_current_floor()==11,"client starts the correct floor")
	check(GameManager.get_player(0).charge_bonus==1 and GameManager.get_player(1).regen_per_round==1,"team blessings in correct seats")
	check(GameManager.get_player(2).regen_per_round==1,"enemy roll synchronized")
	if frames.all(func(f): return not f.char_id.is_empty()):
		client.full_state_received.emit(frames,BattleSession.GamePhase.GESTURE_INPUT,3)
		var enemy := GameManager.get_player(2)
		check(enemy.hp==frames[2].hp and enemy.get_max_hp()==frames[2].max_hp,"mirror uses original stats plus bonus only once")
		client.full_state_received.emit(frames,BattleSession.GamePhase.GESTURE_INPUT,3)
		check(enemy==GameManager.get_player(2),"repeat snapshot keeps current player nodes")
	floor_data.choosing_rewards = true
	client.server_broadcast(NetworkProtocol.SrvOp.TOWER_RUN_SYNC,floor_data)
	check(view._phase=="reward_wait" and GameManager.get_player(2).regen_per_round==1,"rejoin in reward phase preserves enemies and waiting UI")
	floor_data.buffs_per_player = [[],[{"id":"regen"}]]
	floor_data.choosing_rewards = false
	client.server_broadcast(NetworkProtocol.SrvOp.TOWER_FLOOR_START,floor_data)
	check(GameManager.get_player(0).charge_bonus==0,"server snapshot replaces old blessings")
	view.queue_free()
	await get_tree().process_frame
	GameManager.end_session()
