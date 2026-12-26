## 经典对战房间，槽位、角色、准备状态、时限均以服务器快照为准。
extends Control

const S = preload("res://ui/sky_theme.gd")
const C = preload("res://ui/menu/selection_style.gd")
const GRADES := ["","S","A","B","C"]
var room_code := ""
var mode := "ffa"
var max_players := 8
var _is_host := false
var _host_peer_id := -1
var _my_ready := false
var _my_name := ""
var _slots: Array = []
var _limits := RoomTurns.DEFAULTS.duplicate()
var _pool: Array[CharacterData] = []
var _roster := SkyRoster.new()
var _preview := CharacterPreview.new()
var _active: CharacterData
var _field: Panel
var _grades := HBoxContainer.new()
var _header := HBoxContainer.new()
var _title: Label
var _code: Button
var _chat: Button
var _clocks: Button
var _add_ai: Button
var _start: Button
var _seat_buttons: Array[Button] = []
var _status: Label
var _dialog: ColorRect
var _chatbox: RichTextLabel
var _messages := PackedStringArray()
var _swap := -1
var _retry := false

func _ready() -> void:
	S.menu_gamepad(self)
	var config := SceneManager.last_game_config
	mode = config.get("mode","ffa")
	max_players = config.get("max_players",8)
	_my_name = config.get("player_name","玩家")
	var stage := C.backdrop(self)
	stage.below_header()
	_build_ui()
	_preview._gallery.visibility_changed.connect(stage.frame_art.bind(_preview._gallery))
	RoomManager.lobby_sync_received.connect(_on_lobby_sync)
	RoomManager.game_starting.connect(_on_game_starting)
	RoomManager.join_failed.connect(_failed)
	RoomManager.chat_received.connect(_on_chat)
	NetworkManager.connected_to_game_server.connect(_connected)
	NetworkManager.connection_failed.connect(_failed)
	NetworkManager.disconnected_from_game_server.connect(_lost)
	resized.connect(_layout)
	_layout()
	if config.has("room"):
		_on_lobby_sync(config.room)
		config.erase("room")
	elif config.get("is_network",false):
		_connect_room()
	if not OS.has_feature("mobile"):
		_grades.get_child(0).grab_focus()

func _build_ui() -> void:
	add_child(_header)
	_header.add_theme_constant_override("separation",8)
	var back := S.button(_header,"离开")
	back.custom_minimum_size.x = 68
	back.pressed.connect(_back)
	_title = S.label(_header,"等待连接",19,S.IVORY,700,HORIZONTAL_ALIGNMENT_CENTER)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_code = S.button(_header,"房间码")
	S.button_surface(_code,S.Plate.Kind.SLOT,true)
	_code.custom_minimum_size.x = 162
	_code.pressed.connect(func():
		if not room_code.is_empty():
			DisplayServer.clipboard_set(room_code)
			_status.text = "房间码已复制")
	_clocks = S.button(_header,"时限")
	_clocks.custom_minimum_size.x = 78
	_clocks.pressed.connect(_show_clocks)
	_chat = S.button(_header,"聊天")
	_chat.custom_minimum_size.x = 78
	_chat.pressed.connect(_show_chat)
	_add_ai = S.button(_header,"添加 AI")
	_add_ai.custom_minimum_size.x = 97
	_add_ai.pressed.connect(func(): RoomManager.add_ai.rpc_id(1))
	for b in [_chat,_clocks]:
		S.button_surface(b,S.Plate.Kind.ROW)
	_start = S.button(_header,"等待中",true)
	_start.custom_minimum_size.x = 136
	_start.pressed.connect(_ready_or_start)
	for b in [_start,_add_ai,_clocks,_chat,_code]:
		b.disabled=true
	_field = C.field(self)
	_field.add_child(_grades)
	C.grade_bar(_grades,GRADES,_filter)
	for entry in CharacterRegistry.list():
		_pool.append(entry.resource)
	_pool.sort_custom(func(a,b): return GRADES.find(a.grade)<GRADES.find(b.grade))
	_field.add_child(_roster)
	_roster.populate(_pool)
	_filter("")
	_roster.picked.connect(_select)
	_roster.mouse_filter = MOUSE_FILTER_STOP
	add_child(_preview)
	_preview.display(null)
	_status = S.caption(self,"正在连接游戏服务器…")
	for i in 8:
		var b := SkyRoster.Seat.new()
		add_child(b)
		b.pressed.connect(_on_seat.bind(i))
		_seat_buttons.append(b)
	_show_seats()

func _layout() -> void:
	var r := S.safe_area(size).grow(-14)
	var w := r.size.x*.35
	var rows := 2 if max_players>4 else 1
	var cols := mini(4,max_players)
	var h := r.size.y-98-rows*49
	S.place(_header,r.position.x,r.position.y,r.size.x,43)
	S.place(_field,r.position.x,r.position.y+53,w,h)
	S.place(_grades,0,0,w,44)
	S.place(_roster,0,51,w,h-51)
	S.place(_preview,r.position.x+w+12,r.position.y+53,r.size.x-w-12,h)
	S.place(_status,r.position.x,r.position.y+h+59,r.size.x,30)
	var space := (r.size.x+8)/cols
	for i in 8:
		_seat_buttons[i].visible = i < max_players
		S.place(_seat_buttons[i],r.position.x+(i%cols)*space,r.end.y-(rows-i/cols)*49,space-8,44)

func _filter(grade: String) -> void:
	_roster.filter(grade,_pool,false)
	C.grade_filter(_grades,GRADES,grade,_pool)

func _select(cd: CharacterData) -> void:
	_preview.display(cd)
	if room_code.is_empty():
		return
	_roster.select(cd)
	_active = cd
	RoomManager.select_character.rpc_id(1,CharacterRegistry.id_for(cd))

func _connect_room() -> void:
	_retry = false
	_start.disabled = true
	_status.text = "正在连接服务器…"
	if NetworkManager.is_connected_to_game:
		_connected()
	else:
		NetworkManager.connect_to_game_server(NetworkManager.GAME_SERVER_IP,NetworkProtocol.PORT,"")

func _connected() -> void:
	var config := SceneManager.last_game_config
	if config.get("is_host",false):
		_status.text = "正在创建房间…"
		RoomManager.create_room.rpc_id(1,{"mode":mode,"max_players":max_players,"player_name":_my_name,
			"ai_difficulty":SettingsManager.ai_difficulty,
			"limits":SettingsManager.room_limits,"protocol":NetworkProtocol.PROTOCOL_VERSION})
	else:
		_status.text = "正在加入房间…"
		RoomManager.join_room.rpc_id(1,config.get("room_code",""),_my_name,NetworkProtocol.PROTOCOL_VERSION)

func _on_lobby_sync(data: Dictionary) -> void:
	if data.get("status") != "waiting":
		return
	if data.mode == "tower":
		SceneManager.last_game_config = {"tower_room":data,"is_network":true}
		SceneManager.go_to("res://scenes/tower/tower_select.tscn")
		return
	if room_code.is_empty(): SFXManager.play("lock")
	room_code = data.room_code
	_slots = data.slots
	_limits = RoomTurns.normalize(data.limits)
	mode = data.mode
	max_players = data.max_players
	_host_peer_id = data.host_peer_id
	_is_host = _host_peer_id==NetworkManager.my_game_peer_id
	_title.text = ("自由混战" if mode=="ffa" else "2 对 2") + "   /   %d 人" % _slots.size()
	_code.text = room_code + "  ·  复制"
	_code.disabled = false
	_chat.disabled = false
	_clocks.disabled = false
	_add_ai.visible = _is_host
	_add_ai.disabled = _slots.size() >= max_players
	var ready := true
	var mine: CharacterData
	for slot in _slots:
		if slot.peer_id == NetworkManager.my_game_peer_id:
			_my_ready = slot.is_ready
			mine = CharacterRegistry.get_character(slot.character)
		elif not slot.is_ai and slot.peer_id != data.host_peer_id and not slot.is_ready:
			ready = false
	if mine!=_active:
		_active = mine
		_roster.select(mine)
		_preview.display(mine)
	_start.text = "开始对战" if _is_host else ("取消准备" if _my_ready else "准备")
	_start.disabled = not mine or (_is_host and (not ready or _slots.size()<(4 if mode=="2v2" else 2)))
	_status.text = "请选择角色" if not mine else ("点选下方两个座位换位，点击 AI 可将其移除。" if _is_host else "准备后等待房主开始，重新选人会取消准备。")
	if room_code and _is_host and not ready: _status.text = "等待其他玩家准备"
	_swap = -1
	_show_seats()
	_layout()

func _show_seats() -> void:
	for i in 8:
		var b: SkyRoster.Seat = _seat_buttons[i]
		b.disabled = i>=_slots.size()
		var lead := ("甲" if i<2 else "乙") if mode=="2v2" else str(i+1)
		if b.disabled:
			b.show_member(lead,"空位","",null,false)
			b.tooltip_text = ""
			continue
		var slot: Dictionary = _slots[i]
		var mine: bool = slot.peer_id==NetworkManager.my_game_peer_id
		var cd := CharacterRegistry.get_character(slot.character)
		var state := "房主" if slot.peer_id==_host_peer_id else ("就绪" if slot.is_ready else "待定")
		if slot.is_ai: state = "AI"
		if slot.get("disconnected",false): state = "重连中"
		var actor := "我" if mine else str(slot.player_name).left(7)
		var title := actor+"   ·   "+state
		if _swap==i: title = "点另一座位交换"
		b.show_member(lead,title,cd.character_name if cd else "未选角色",cd,mine or i==_swap)
		b.tooltip_text = str(slot.player_name)+"   "+(cd.character_name if cd else "未选角色")

func _on_seat(index: int) -> void:
	if index >= _slots.size():
		return
	var slot: Dictionary = _slots[index]
	if not _is_host:
		_preview.display(CharacterRegistry.get_character(slot.character))
		return
	if _swap>=0:
		if _swap!=index:
			RoomManager.swap_slots.rpc_id(1,_swap,index)
		_swap = -1
	elif slot.is_ai:
		var body := _pop("管理 "+str(slot.player_name))
		_line_button(body,"调整站位",func():
			_dialog.queue_free()
			_swap = index
			_show_seats())
		_line_button(body,"移除 AI",func():
			_dialog.queue_free()
			RoomManager.remove_ai.rpc_id(1,index))
	else:
		_swap = index
	_show_seats()

func _pop(title: String) -> VBoxContainer:
	_dialog = ColorRect.new()
	_dialog.color = Color("#051328a5")
	add_child(_dialog)
	_dialog.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_dialog.add_child(center)
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel",S.inset(S.Plate.Kind.FRAME,21))
	S.reveal(_dialog,.14)
	center.add_child(panel)
	var body := VBoxContainer.new()
	body.custom_minimum_size.x = 380
	body.add_theme_constant_override("separation",8)
	panel.add_child(body)
	var top := HBoxContainer.new()
	body.add_child(top)
	S.label(top,title,18,S.GOLD,700).size_flags_horizontal = SIZE_EXPAND_FILL
	_line_button(top,"关闭",_dialog.queue_free)
	S.rule(body)
	return body

func _line_button(row: Control, label: String, callback: Callable) -> Button:
	var btn := S.button(row,label,label in ["应用到本房间","发送"])
	btn.custom_minimum_size = Vector2(48 if label in ["−","+"] else 72,42)
	btn.pressed.connect(callback)
	return btn

func _show_clocks() -> void:
	var box := _pop("操作时限   /   秒")
	var limits := _limits.duplicate()
	var i := 0
	for key in limits:
		var row := HBoxContainer.new()
		box.add_child(row)
		S.label(row,RoomTurns.LIMIT_LABELS[i],15).size_flags_horizontal = SIZE_EXPAND_FILL
		var value := S.label(row,str(limits[key]),18,S.GOLD,700,HORIZONTAL_ALIGNMENT_CENTER)
		value.custom_minimum_size = Vector2(65,42)
		if _is_host:
			var minus := _line_button(row,"−",func():
				limits[key] = maxi(3,limits[key]-1)
				value.text = str(limits[key]))
			row.move_child(minus,1)
			_line_button(row,"+",func():
				limits[key] = mini(120,limits[key]+1)
				value.text = str(limits[key]))
		i += 1
	if _is_host:
		_line_button(box,"应用到本房间",func():
			RoomManager.set_limits.rpc_id(1,limits)
			_dialog.queue_free())

func _show_chat() -> void:
	var box := _pop("房间聊天")
	_chat.text = "聊天"
	_chatbox = RichTextLabel.new()
	_chatbox.custom_minimum_size = Vector2(415,247)
	_chatbox.scroll_following = true
	_chatbox.bbcode_enabled = false
	_chatbox.add_theme_font_override("normal_font",S.font())
	_chatbox.add_theme_font_size_override("normal_font_size",15)
	_chatbox.add_theme_color_override("default_color",S.IVORY)
	_chatbox.text = "\n".join(_messages)
	box.add_child(_chatbox)
	var row := HBoxContainer.new()
	box.add_child(row)
	var input := S.input(row,"消息",200)
	input.size_flags_horizontal = SIZE_EXPAND_FILL
	var send := func():
		var content := input.text.strip_edges()
		if content.is_empty() or not NetworkManager.is_connected_to_game:
			return
		RoomManager.send_chat.rpc_id(1,_my_name,content)
		_on_chat("我",content)
		input.clear()
	_line_button(row,"发送",send)
	input.text_submitted.connect(func(_value): send.call())
	input.grab_focus()

func _on_chat(sender: String, msg: String) -> void:
	if sender != _my_name: SFXManager.play("target")
	_messages.append(sender+"   "+msg)
	if _messages.size()>60: _messages.remove_at(0)
	if is_instance_valid(_chatbox):
		_chatbox.text = "\n".join(_messages)
	else:
		_chat.text = "新消息"

func _ready_or_start() -> void:
	if _retry:
		_connect_room()
	elif _is_host:
		_start.disabled = true
		RoomManager.start_game.rpc_id(1)
	else:
		RoomManager.toggle_ready.rpc_id(1)

func _on_game_starting(config: Dictionary) -> void:
	SceneManager.last_game_config = config
	SceneManager.go_to("res://scenes/main.tscn")

func _failed(reason: String) -> void:
	SFXManager.play("reject")
	_status.text = reason
	_start.disabled = false
	_retry = room_code.is_empty()
	if _retry: _start.text = "重试连接"

func _lost() -> void:
	room_code = ""
	_slots.clear()
	_show_seats()
	for b in [_clocks,_chat,_code,_add_ai]: b.disabled = true
	_failed("连接已断开，可重新连接或返回大厅。")

func _back() -> void:
	if NetworkManager.is_connected_to_game and room_code:
		RoomManager.leave_room.rpc_id(1)
	NetworkManager.disconnect_from_game()
	SceneManager.last_game_config = {"player_name":_my_name}
	SceneManager.go_to("res://scenes/net/lobby.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if is_instance_valid(_dialog):
			_dialog.queue_free()
		elif not _preview.close_art():
			_back()
