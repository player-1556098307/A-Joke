extends Node

const Op = NetworkProtocol.SrvOp
const Solo = preload("res://server/browser_solo.gd")
const Lobby = preload("res://core/net/RoomManager.gd")
var socket := WebSocketPeer.new()
var enet: ENetMultiplayerPeer
var lobby: Node
var game: NetworkGameClient
var solo: Solo
var mine := 0
var players := {}
var started := Time.get_ticks_msec()
var connected := false
var budget := 24.0
var _checkpoint: BrowserTowerCheckpoint

func open(tcp: StreamPeerTCP) -> void:
	socket.heartbeat_interval = 20.0
	socket.inbound_buffer_size = 16384
	socket.outbound_buffer_size = 2097152
	if socket.accept_stream(tcp) != OK:
		queue_free()

func _process(delta: float) -> void:
	socket.poll()
	if socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		if socket.get_ready_state() == WebSocketPeer.STATE_CLOSED or Time.get_ticks_msec()-started > 8000:
			# 先让房间和战斗节点发完 tree_exited，再解除该会话的 MultiplayerAPI。
			if lobby:
				lobby.free()
				enet.close()
				get_tree().set_multiplayer(null, get_path())
			queue_free()
		return
	budget = minf(24, budget + 12 * delta)
	while socket.get_available_packet_count():
		var buf := socket.get_packet()
		budget -= 1
		if buf.size() > 4096 or budget < 0 or not socket.was_string_packet():
			socket.close(1008)
			return
		var msg = JSON.parse_string(buf.get_string_from_utf8())
		if msg is Dictionary and msg.get("op") is String:
			_handle(msg)

func _exit_tree() -> void:
	if _checkpoint:
		_checkpoint.release()
	socket.close()

func _on_superseded() -> void:
	connected = false
	solo.release_checkpoint()
	_send("superseded",{})
	queue_free()

func _send(event: String, data: Dictionary) -> void:
	if socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		if socket.send_text(JSON.stringify([event, data])) != OK:
			socket.close(1011)

func _error(message: String) -> void:
	_send("error", {"message":message})

func _limits(msg: Dictionary) -> Dictionary:
	var settings := {}
	if msg.get("limits") is Dictionary:
		for key in RoomTurns.DEFAULTS:
			if msg.limits.get(key) is float:
				settings[key] = int(msg.limits[key])
	return RoomTurns.normalize(settings)

func _handle(msg: Dictionary) -> void:
	for field in ["count","index","a","b","seat","ticket","floor"]:
		if msg.has(field) and (not msg[field] is float or msg[field] != floor(msg[field]) or abs(msg[field]) > 2147483647):
			return
	if not enet and not solo:
		if msg.op == "solo":
			_start_solo(msg)
		elif msg.op in ["create","join","resume"]:
			_connect_room(msg)
		return
	if not connected: return
	if lobby and not game:
		match msg.op:
			"select":
				var id := str(msg.get("id",""))
				if CharacterRegistry.get_character(id):
					lobby.rpc_id(1,"select_character",id)
			"add": lobby.rpc_id(1,"add_ai")
			"remove": lobby.rpc_id(1,"remove_ai",int(msg.get("index",-1)))
			"swap": lobby.rpc_id(1,"swap_slots",int(msg.get("a",-1)),int(msg.get("b",-1)))
			"ready": lobby.rpc_id(1,"toggle_ready")
			"limits": lobby.rpc_id(1,"set_limits",_limits(msg))
			"start": lobby.rpc_id(1,"start_game")
			"chat": lobby.rpc_id(1,"send_chat","",str(msg.get("text","")).left(100))
		return
	match msg.op:
		"input":
			var values: Array = []
			if not msg.get("values") is Array or msg.values.size() > 4: return
			for item in msg.values:
				if item is float and item == floor(item) and abs(item) < 2147483648:
					values.append(int(item))
				elif item is bool or item is String:
					values.append(item)
				else: return
			var stamp := int(msg.get("ticket",-1))
			var kind := str(msg.get("kind",""))
			if solo:
				if not solo.turns.submit(0,stamp,kind,values):
					solo.sync()
			else:
				game.rpc_id(1,"client_input",stamp,kind,values)
		"control":
			if not msg.get("mode") is float: return
			var mode := int(msg.get("mode",-1))
			if mode < 0 or mode > 3: return
			if solo:
				if mode == 0: solo.turns.reclaim(0)
				elif solo._game_manager.set_control_mode(0,mode): solo._send_control(0)
			else:
				game.rpc_id(1,"client_control",mode)
		"reward":
			var choice := {"id":str(msg.get("id","")),"floor":int(msg.get("floor",0))}
			if game: game.rpc_id(1,"client_submit_reward_pick",mine,choice)
			elif solo:
				solo.submit_tower_reward(0,choice)
		"cheer":
			if game: game.rpc_id(1,"client_send_chat",str(msg.get("text","")).left(32))

func _connect_room(msg: Dictionary) -> void:
	var code := str(msg.get("code","")).strip_edges().to_upper()
	if msg.op == "resume" and (not msg.get("token") is String or msg.token.is_empty()):
		_send("resume_failed",{"message":NetworkGameHost.EXPIRED_MESSAGE,"retryable":false})
		return
	if msg.op != "create" and (code.length() != 6 or not ("A"+code).is_valid_identifier()):
		_error("请输入六位房间码")
		return
	enet = ENetMultiplayerPeer.new()
	var api := SceneMultiplayer.new()
	get_tree().set_multiplayer(api,get_path())
	lobby = Lobby.new()
	lobby.name = "RoomManager"
	add_child(lobby)
	lobby.join_failed.connect(func(reason):
		if game:
			game._resume_failed(reason)
		else:
			_error(reason))
	lobby.lobby_sync_received.connect(func(data):
		if data.status == "waiting":
			data.me = enet.get_unique_id()
			_send("room",data))
	lobby.game_starting.connect(_start_game)
	lobby.chat_received.connect(func(who,text): _send("chat",{"name":who,"text":text}))
	api.connection_failed.connect(_error.bind("房间服务器连接失败"))
	api.server_disconnected.connect(func(): socket.close(1011))
	api.connected_to_server.connect(_connected.bind(msg,code))
	if enet.create_client("127.0.0.1",NetworkProtocol.PORT) != OK:
		_error("无法连接房间服务器")
		return
	api.multiplayer_peer = enet

func _connected(msg: Dictionary, code: String) -> void:
	connected = true
	var nick := str(msg.get("nick","玩家")).left(14)
	match msg.op:
		"create":
			var requested := str(msg.get("mode","ffa"))
			if not RoomManager.GAME_MODES.has(requested): return
			lobby.rpc_id(1,"create_room",{"player_name":nick,"mode":requested,"protocol":NetworkProtocol.PROTOCOL_VERSION,
				"ai_difficulty":msg.get("ai_difficulty","normal"),
				"max_players":int(msg.get("count",4)),"limits":_limits(msg)})
		"join":
			lobby.rpc_id(1,"join_room",code,nick,NetworkProtocol.PROTOCOL_VERSION)
		"resume":
			_start_game({"room_code":code,"mode":str(msg.get("mode","ffa")),"my_player_id":int(msg.get("seat",0)),
				"token":str(msg.get("token","")),"resume":true})

func _start_game(config: Dictionary) -> void:
	if game: return
	mine = config.my_player_id
	game = NetworkGameClient.for_room(config)
	game.browser_packet.connect(_packet)
	game.resume_failed.connect(func(reason):
		_send("resume_failed",{"message":reason,"retryable":reason==NetworkProtocol.RESUME_TIMEOUT}))
	lobby.add_child(game)
	_send("start", {"seat":mine,"code":config.room_code,"mode":config.mode,"token":config.token})
	if config.get("resume",false):
		game.resume(config.room_code,config.token)
	else:
		game.rpc_id(1,"client_request_sync")

func _start_solo(msg: Dictionary) -> void:
	var team := []
	var checkpoint := {}
	var tower: bool = msg.get("mode") == "tower"
	if tower:
		_checkpoint = BrowserTowerCheckpoint.new(str(msg.get("save","")))
		if msg.get("resume") == true:
			checkpoint = _checkpoint.load_run()
			if checkpoint.is_empty():
				_error("没有可继续的尖塔进度")
				return
			team = checkpoint.players
	if team.is_empty():
		var id := str(msg.get("id",""))
		var hero := CharacterRegistry.get_character(id)
		if not hero: return
		team.append({"name":str(msg.get("nick","玩家")).left(14),"character":hero,"is_human":true})
		var pool := []
		var demo: bool = msg.get("demo") == true and not tower
		var featured := ["mightgai","emiya","hashirama","caster"]
		if tower:
			if not msg.get("allies") is Array or msg.allies.size() > 2: return
			pool = msg.allies
		else:
			for entry in CharacterRegistry.list():
				if entry.id != id and (not demo or entry.id in featured):
					pool.append(entry.id)
			if not demo: pool.shuffle()
			pool.resize(3 if demo else clampi(int(msg.get("count",3)),1,7))
		for other in pool:
			var ally := CharacterRegistry.get_character(str(other))
			if not ally: return
			team.append({"name":"AI·"+CharacterRegistry.short_name(ally),"character":ally,"is_human":false})
	for p in team:
		if not p.has("name"): p.name = CharacterRegistry.short_name(p.character)
	solo = Solo.new()
	add_child(solo)
	solo.packet.connect(_packet)
	connected = true
	var start := {"seat":0,"mode":"tower" if tower else "classic","save":""}
	if tower:
		_checkpoint.superseded.connect(_on_superseded)
		start.save = _checkpoint.key
		start.save_owner = _checkpoint.claim()
	else:
		_checkpoint = null
	_send("start",start)
	solo.start(team,_checkpoint,checkpoint,"doomsday" if msg.get("ai_difficulty") == "doomsday" else "normal")

func _packet(op: int, data: Dictionary) -> void:
	if solo and not connected: return
	if op == Op.STATE_HASH or op == Op.HIGH_LATENCY: return
	var payload := data.duplicate(true)
	if payload.has("players"):
		_snapshot(payload)
	if op == Op.DECISION and payload.kind == "project":
		payload.options = []
		for pid in payload.args[0]:
			if not players.has(pid) or not players.has(mine): continue
			for skill in players[pid].get_all_skills():
				if skill.resource_path and not ActionRules.projection_issue(players[mine],skill):
					payload.options.append([pid,skill.resource_path,skill.skill_name])
	if op == Op.DECISION and payload.kind == "forge" and players.has(payload.args[2]):
		payload.options = []
		var actor: PlayerState = players[payload.args[2]]
		for skill in actor.get_all_skills():
			var index: int = payload.args[0].find(skill.skill_name)
			if index < 0: continue
			if not ActionRules.needs_target(skill):
				payload.options.append([index,-1,skill.skill_name])
			else:
				for pid in payload.args[1]:
					if ActionRules.target_issue(actor,skill,players.get(pid),null,true).is_empty():
						payload.options.append([index,pid,skill.skill_name])
	_send(str(op),payload)

func _snapshot(frame: Dictionary) -> void:
	var seats := DistanceSystem.new()
	players = ClientStateSync.restore_roster(frame.players,frame,players,seats)
	for entry in frame.players:
		var cd: CharacterData = players[entry.id].character
		entry.hero = CharacterRegistry.id_for(cd)
		entry.label = CharacterRegistry.short_name(cd)
	if not players.has(mine) or frame.kind != "action" or frame.winner_id != mine: return
	var actor: PlayerState = players[mine]
	var roster: Array[PlayerState] = []
	roster.assign(players.values())
	frame.skills = []
	var skills := actor.get_all_skills()
	for i in skills.size():
		var skill := ActionRules.effective(actor,skills[i])
		var targets := []
		if ActionRules.needs_target(skill):
			for target in roster:
				if ActionRules.target_issue(actor,skill,target,seats).is_empty():
					targets.append(target.player_id)
		var issue := ActionRules.cost_issue(actor,skill)
		if issue.is_empty() and not ActionRules.available(actor,skill,roster,seats): issue = "没有可选目标"
		frame.skills.append({"index":i,"name":skill.skill_name,"owner":CharacterRegistry.skill_owner(actor.character,skill),
			"description":SkillArt.description(actor,skill),"cost":skill.energy_cost,"hp":ActionRules.hp_cost(actor,skill),
			"issue":issue,"confirm":ActionRules.needs_confirmation(actor,skill),"targets":targets})
