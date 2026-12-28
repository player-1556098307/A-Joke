## 仅连接回环测试服务器。由 tools/test_rooms.py 同时驱动两个房间。
extends Node

var tag := ""
var seat := 0
var state := ""
var code := ""
var client: NetworkGameClient
var ui: GameUI
var rejoined := false
var waiting := false
var total := 0
var mode := "ffa"
var is_tower := false
var checked_support := false
var hash_count := 0
var curtain_offers := 0
var voice_cues: Array[String] = []
var before_drop := []

func fail(msg: String) -> void:
	print("V2_FAIL ", tag, seat, " ", msg)
	get_tree().quit(1)

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		get_tree().quit()
		return
	# 多实例同时载入资源时，首帧的真实时间包含启动耗时。等该帧结束再计连接超时。
	await get_tree().create_timer(0.0).timeout
	tag = args[0]
	seat = int(args[1])
	code = args[2]
	is_tower = tag == "T"
	mode = "tower" if is_tower else "ffa"
	NetworkManager.connected_to_game_server.connect(_connected)
	RoomManager.lobby_sync_received.connect(_lobby)
	RoomManager.join_failed.connect(fail)
	RoomManager.game_starting.connect(_start)
	get_tree().create_timer(110.0).timeout.connect(func(): fail("timed out in " + state))
	NetworkManager.connect_to_game_server("127.0.0.1", NetworkProtocol.PORT, "")

func _connected() -> void:
	if waiting:
		return # 主场景收到同一连接信号后自行恢复座位
	elif seat == 0:
		RoomManager.create_room.rpc_id(1, {"mode":mode, "player_name":tag+"0", "max_players":5 if tag=="P" else 2,
			"limits":{"gesture":15,"action":14}, "protocol":NetworkProtocol.PROTOCOL_VERSION})
	else:
		RoomManager.join_room.rpc_id(1, code, tag+"1", NetworkProtocol.PROTOCOL_VERSION)

func _lobby(room: Dictionary) -> void:
	if room.status != "waiting":
		return
	if room.limits.gesture != 15 or room.protocol != 2:
		fail("room configuration mismatch")
		return
	if state == "":
		code = room.room_code
		print("V2_ROOM ", code)
		state = "selecting"
		var character := "caster" if tag == "A" and seat == 0 else "naruto"
		if tag=="N" and seat==0: character="oberon"
		if is_tower:
			character = "edohashirama"
		RoomManager.select_character.rpc_id(1, character)
	elif state == "selecting" and seat == 1 and room.slots[1].character != "":
		state = "ready"
		RoomManager.toggle_ready.rpc_id(1)
	elif state == "selecting" and seat == 0 and room.slots.size() == 2 and room.slots[1].is_ready:
		if tag=="P":
			state="populate"
			RoomManager.add_ai.rpc_id(1)
		else:
			state = "starting"
			RoomManager.start_game.rpc_id(1)
	elif state=="populate":
		if room.slots.size()<5:
			RoomManager.add_ai.rpc_id(1)
		else:
			state = "starting"
			RoomManager.start_game.rpc_id(1)

func _start(config: Dictionary) -> void:
	state = "battle"
	if config.my_player_id != seat or code != config.room_code:
		fail("unexpected room or seat")
		return
	SceneManager.last_game_config = config
	if is_tower:
		var party := []
		for member in config.party:
			party.append({"character":CharacterRegistry.get_character(member.character_id), "is_human":true})
		SceneManager.last_tower_config = {"players":party}
		var tower = load("res://scenes/tower/tower_battle.tscn").instantiate()
		tower.fast_mode = true
		add_child(tower)
		client = tower._net_client
		ui = tower._ui
		client.tower_reward_offer_received.connect(_pick)
		client.tower_floor_start_received.connect(_floor)
		client.tower_run_ended_received.connect(func(_ok, _floor_no): fail("no reward before run ended"))
	else:
		var main := preload("res://scenes/main.tscn").instantiate()
		add_child(main)
		ui = main.get_node("GameUI")
		client = main.get("_net_client")
		client.game_over_received.disconnect(ui._on_game_over_result)
		client.game_over_received.connect(_over)
	if tag=="N":
		client.curtain_received.connect(_curtain)
		client.dream_end_received.connect(func(pid,_choices): client.submit_dream_end(pid,pid))
		client.action_result.connect(func(data: Dictionary):
			if data.type=="voice" and data.player_id==seat:
				voice_cues.append(data.actor+"_"+data.cue))
	if tag=="P":
		client.odd_even_received.connect(_palm_result)
	client.phase_changed.connect(_phase)
	client.state_hash_received.connect(func(expected: int):
		if ui._compute_local_state_hash() != expected:
			fail("state hash mismatch")
		hash_count += 1)
	client.player_reconnected_notice.connect(func(who: int):
		if who == 1:
			rejoined = true
			waiting = false
			print("V2_REJOIN ", tag, seat))
	client.lake_blessing_received.connect(func(pid, _targets): client.submit_lake_blessing(pid,pid))

func _curtain(pid: int) -> void:
	if seat!=0 or pid!=seat or not is_instance_valid(ui._target_pick_dialog):
		fail("curtain offered to wrong player")
		return
	curtain_offers+=1
	if curtain_offers==1:
		client.rpc_id(1,"client_request_sync")
		return
	var label := "开启夜幕" if total==1 else "保持进攻"
	for b: Button in ui._target_pick_dialog.find_children("*","Button",true,false):
		if b.text.begins_with(label):
			b.pressed.emit()
			b.pressed.emit()
			return
	fail("missing option "+label)

func _palm_result(choices: Dictionary,_winners: Array[int],_tie: bool) -> void:
	if choices.size()!=5 or not choices.get(0,false) or choices.get(1,true):
		fail("palm and back choices reached wrong players")
		return
	print("V2_PASS P",seat," 5-seat online hand selection")
	state="done"
	get_tree().create_timer(.45).timeout.connect(func(): get_tree().quit())

func _phase(phase: int, data: Dictionary) -> void:
	var player := GameManager.get_player(seat)
	if player == null:
		fail("missing roster")
		return
	if ui.hud.trim.court!=ui.players_container.court or ui.hud.trim.tower!=is_tower or not ui.btn_rock.printed:
		fail("battle HUD lost on network frame")
		return
	if tag=="P":
		if state=="battle" and phase==BattleSession.GamePhase.ODD_EVEN_INPUT:
			if not ui._odd_even_panel.visible or not ui._odd_even_panel.get_child(seat).printed or data.kind!="palm" or data.participants.size()!=5 or data.has("choices"):
				fail("palm controls or privacy")
				return
			ui._odd_even_panel.get_child(seat).pressed.emit()
			if ui._odd_even_panel.visible: fail("choice did not lock")
		return
	if not is_tower:
		for p in GameManager._players:
			if not p.player_name.begins_with(tag):
				fail("cross-room state " + p.player_name)
				return
	total = data.round
	if state != "battle":
		return
	if tag=="N":
		var caster := GameManager.get_player(0)
		if phase==BattleSession.GamePhase.GESTURE_INPUT and total>=3:
			if seat==0 and voice_cues != ["oberon_curtain","oberon_wake"]:
				fail("missing or repeated curtain/dream voice "+str(voice_cues))
				return
			if GameManager.get_player(1).hp!=4 or caster.damage_double_next or caster.night_curtain_active or (seat==0 and curtain_offers!=3):
				fail("offensive turn did not deal exactly two damage")
			else:
				state="done"
				print("V2_PASS N",seat," curtain sync, charge, dream, double damage")
				get_tree().create_timer(.45).timeout.connect(func(): get_tree().quit())
			return
		if phase==BattleSession.GamePhase.ACTION_INPUT:
			if total==1:
				if not caster.night_curtain_active or caster.energy!=1: fail("activation energy")
				if seat==0: client.submit_action(PlayerState.ActionType.CHARGE,-1,-1)
			else:
				if caster.night_curtain_active or caster.energy!=2 or not caster.damage_double_next: fail("turn two state")
				if seat==0: client.submit_action(PlayerState.ActionType.USE_SKILL,0,1)
			return
	if phase==BattleSession.GamePhase.ODD_EVEN_INPUT:
		client.submit_odd_even(seat==0)
	elif phase in [BattleSession.GamePhase.GESTURE_INPUT, BattleSession.GamePhase.TIEBREAK_INPUT]:
		if tag == "B" and seat == 1 and total == 3 and not rejoined and not waiting:
			_drop.call_deferred()
			return
		var eligible: Array = data.candidates if phase == BattleSession.GamePhase.TIEBREAK_INPUT else data.participants
		if seat in eligible and seat not in data.decided:
			var g := randi_range(1,3) if is_tower else (1 if seat == 0 else 2)
			client.submit_gesture(g)
	elif phase == BattleSession.GamePhase.ACTION_INPUT and data.winner_id == seat:
		if tag == "A" and seat == 0 and not checked_support:
			checked_support = true
			client.submit_action(PlayerState.ActionType.USE_SKILL, 1, seat)
			return
		for enemy in GameManager.get_alive_players():
			if player.energy >= player.get_all_skills()[0].energy_cost and enemy.player_id != seat and (not is_tower or enemy.team_id == 2) and GameManager.get_distance(seat, enemy.player_id) == 1:
				client.submit_action(PlayerState.ActionType.USE_SKILL, 0, enemy.player_id)
				return
		client.submit_action(PlayerState.ActionType.CHARGE, -1, -1)

func _drop() -> void:
	waiting = true
	NetworkManager.disconnect_from_game()
	await get_tree().create_timer(0.35).timeout
	NetworkManager.connect_to_game_server("127.0.0.1", NetworkProtocol.PORT, client.reconnect_token)

func _over(winner: int, record: Dictionary) -> void:
	if tag == "A" and (hash_count == 0 or hash_count != total - 1):
		fail("missing or duplicate round-end hashes")
		return
	if record.is_empty() or winner != 0 or (tag == "B" and not rejoined) or (tag == "A" and seat == 0 and not checked_support):
		fail("unexpected result")
		return
	print("V2_PASS ", tag, seat, " rounds=", total, " hashes=", hash_count)
	get_tree().quit()

func _pick(idx: int, _character: String, choices: Array) -> void:
	if idx == seat and not choices.is_empty():
		if seat == 1 and before_drop.is_empty():
			before_drop = choices.duplicate(true)
			_drop.call_deferred()
			return
		if seat == 1 and waiting and before_drop != choices:
			fail("reward offer changed on rejoin")
			return
		if seat == 0:
			await get_tree().create_timer(1.0).timeout
		client.submit_reward_pick(seat, choices[0])

func _floor(n: int, _enemy: String, _seed: int, _buffs: Array) -> void:
	if n == 2:
		var buffs: Array = SceneManager.last_tower_config.get("tower_buffs_per_player", [])
		if rejoined and buffs.size() == 2 and buffs[0].size() == 1 and buffs[1].size() == 1:
			print("V2_PASS ", tag, seat, " tower floor 2")
			get_tree().quit()
		else:
			fail("tower rewards missing")
