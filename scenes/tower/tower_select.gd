## 单人尖塔与三人联机大厅。选人、槽位顺序和角色预览始终使用同一个注册表。
extends Control

const S = preload("res://ui/sky_theme.gd")
const C = preload("res://ui/menu/selection_style.gd")
const GRADE_ORDER := { "S": 0, "A": 1, "B": 2, "C": 3 }
const GRADES := ["","S","A","B","C"]
const MODE_HUMAN := 0
const MODE_AI := 1
const MODE_EMPTY := -1

var _chars: Array[CharacterData] = []
var _char_ids: Array[String] = []
var _active_slot := 0
var _selections: Array[int] = [0,-1,-1]
var _slot_modes: Array[int] = [MODE_HUMAN,MODE_EMPTY,MODE_EMPTY]
var _swap_pending := -1
var _roster := SkyRoster.new()
var _preview := CharacterPreview.new()
var _checkpoint := TowerCheckpoint.new()
var _saved := {}
var _field: Panel
var _filters := HBoxContainer.new()
var _back: Button
var _title: Label
var _resume: Button
var _start_btn: Button
var _name_label: Label
var _hint: Label
var _card_buttons: Array[Button] = []
var _card_chars: Array[CharacterData] = []
var _card_sel_badges: Array[Panel] = []
var _slot_buttons: Array[Button] = []
var _slot_mode_buttons: Array[Button] = []
var _swap_buttons: Array[Button] = []
var _dialog: ColorRect

var _net_room: Dictionary = {}      # 最近一次服务器房间快照；空字典 = 未在联机房间
var _net_pending: String = ""       # "create" / 房间码（等待 ENet 连上后发送）
var _net_joining: bool = false
var _net_preview: CharacterData = null  # 联机模式下的角色预览
var _local_name: String = ""
var _create_btn: Button
var _join_btn: Button
var _leave_btn: Button
var _code_btn: Button
var _toast: Label
var _toast_seq: int = 0

func _ready() -> void:
	S.menu_gamepad(self)
	for data in Characters.LIST:
		_char_ids.append(data.get("id", ""))
		var res := load(data.get("res_path", "")) as CharacterData
		if res != null:
			_chars.append(res)
	_local_name = _default_name()
	if SceneManager.last_game_config.has("tower_room"):
		_net_room = SceneManager.last_game_config.tower_room
		SceneManager.last_game_config.erase("tower_room")
	_build_ui()
	_selections[0] = 0  # 玩家槽位默认选第一个角色
	_refresh_all()
	if not OS.has_feature("mobile"):
		_filters.get_child(0).grab_focus()
	S.reveal(_field)
	S.reveal(_start_btn,.22,.04)
	RoomManager.lobby_sync_received.connect(_on_net_lobby_sync)
	RoomManager.game_starting.connect(_on_net_game_starting)
	RoomManager.join_failed.connect(_on_net_join_failed)
	NetworkManager.disconnected_from_game_server.connect(_on_net_server_lost)

func _exit_tree() -> void:
	_cancel_pending_join()
	if RoomManager.lobby_sync_received.is_connected(_on_net_lobby_sync):
		RoomManager.lobby_sync_received.disconnect(_on_net_lobby_sync)
	if RoomManager.game_starting.is_connected(_on_net_game_starting):
		RoomManager.game_starting.disconnect(_on_net_game_starting)
	if RoomManager.join_failed.is_connected(_on_net_join_failed):
		RoomManager.join_failed.disconnect(_on_net_join_failed)
	if NetworkManager.disconnected_from_game_server.is_connected(_on_net_server_lost):
		NetworkManager.disconnected_from_game_server.disconnect(_on_net_server_lost)

func _build_ui() -> void:
	_saved = _checkpoint.load_run()
	SceneManager.tower_death_count = maxi(SceneManager.tower_death_count,_checkpoint.deaths)
	var stage := C.backdrop(self)
	stage.below_header()
	_back = S.button(self,"← 返回")
	_back.name = "Back"
	_back.z_index = 100
	_back.pressed.connect(_back_to_hub)
	_title = S.label(self,"慈悲尖塔   /   组队",21,S.IVORY,700)
	_create_btn = S.button(self,"联机建房")
	_create_btn.pressed.connect(_on_create_room_pressed)
	_join_btn = S.button(self,"加入房间")
	_join_btn.pressed.connect(_on_join_room_pressed)
	S.button_surface(_join_btn,S.Plate.Kind.ROW,false,15)
	S.button_surface(_create_btn,S.Plate.Kind.ROW,false,15)
	_leave_btn = S.button(self,"离开房间")
	_leave_btn.pressed.connect(_on_leave_room_pressed)
	_code_btn = S.button(self,"")
	_code_btn.pressed.connect(func():
		DisplayServer.clipboard_set(_net_room.get("room_code",""))
		_toast_msg("已复制房间码"))
	_resume = S.button(self,"继续第 %d 层" % _saved.get("floor",1))
	_resume.pressed.connect(_resume_run)
	_start_btn = S.button(self,"开始闯关",true)
	_start_btn.name = "Start"
	_start_btn.pressed.connect(_on_start)
	_field = C.field(self)
	_field.add_child(_filters)
	C.grade_bar(_filters,GRADES,_set_grade_filter)
	_roster.name = "CharacterList"
	_field.add_child(_roster)
	_card_chars = _sorted_characters()
	_roster.populate(_card_chars)
	_roster.picked.connect(_select_for_active)
	for cd in _card_chars:
		var b: SkyRoster.PortraitTile = _roster._items[cd]
		_card_buttons.append(b)
		_card_sel_badges.append(b.marker)
	add_child(_preview)
	_preview._gallery.visibility_changed.connect(stage.frame_art.bind(_preview._gallery))
	_name_label = _preview._name
	_hint = S.caption(self,"")
	for i in 3:
		var slot := SkyRoster.Seat.new()
		add_child(slot)
		slot.pressed.connect(_set_active_slot.bind(i))
		_slot_buttons.append(slot)
		var mode := S.button(self,"",false,13)
		S.button_surface(mode,S.Plate.Kind.SOCKET,true,14)
		mode.pressed.connect(_toggle_slot_mode.bind(i))
		_slot_mode_buttons.append(mode)
		var swap := S.button(self,"换位",false,13)
		swap.pressed.connect(_on_swap_pressed.bind(i))
		_swap_buttons.append(swap)
	_toast = S.label(self,"",15,S.GOLD,700,HORIZONTAL_ALIGNMENT_CENTER)
	_toast.add_theme_stylebox_override("normal",S.plate(S.Plate.Kind.COVER))
	_toast.z_index = 115
	_toast.hide()
	resized.connect(_layout)
	_layout()
	_set_grade_filter("")

func _layout() -> void:
	var r := S.safe_area(size).grow(-14)
	var x := r.position.x
	var y := r.position.y
	var right := r.end.x
	var h := r.size.y-141
	var w := r.size.x*.35
	S.place(_back,x,y,72,42)
	S.place(_title,x+90,y,r.size.x-587,42)
	S.place(_start_btn,right-157,y,157,42)
	S.place(_resume,right-311,y,145,42)
	var gap := 154 if not _saved.is_empty() else 0
	S.place(_join_btn,right-265-gap,y,100,42)
	S.place(_create_btn,right-374-gap,y,101,42)
	S.place(_leave_btn,right-277,y,110,42)
	S.place(_code_btn,right-544,y,258,42)
	S.place(_field,x,y+53,w,h)
	S.place(_filters,0,0,w,44)
	S.place(_roster,0,51,w,h-51)
	S.place(_preview,x+w+12,y+53,r.size.x-w-12,h)
	S.place(_hint,x,r.end.y-82,r.size.x,27)
	_layout_seats(r)
	S.place(_toast,r.get_center().x-194,y+59,388,45)

func _layout_seats(r: Rect2) -> void:
	var unit := (r.size.x+12)/3
	for i in 3:
		var sx := r.position.x+i*unit
		var edge := sx+unit-12
		for action in [_swap_buttons[i],_slot_mode_buttons[i]]:
			if action.visible:
				edge -= 52
				S.place(action,edge,r.end.y-50,52,50)
		S.place(_slot_buttons[i],sx,r.end.y-50,edge-sx,50)

func _set_grade_filter(grade: String) -> void:
	_roster.filter(grade,_card_chars,false)
	C.grade_filter(_filters,GRADES,grade,_card_chars)

func _back_to_hub() -> void:
	_cancel_pending_join()
	if _in_net():
		_on_leave_room_pressed()
	SceneManager.go_to("res://scenes/main_menu.tscn")

func _resume_run() -> void:
	if _saved.is_empty() or _in_net():
		return
	_cancel_pending_join()
	SceneManager.last_game_config = {}
	SceneManager.last_tower_config = _saved.duplicate(true)
	SceneManager.go_to("res://scenes/tower/tower_battle.tscn")

func _dialog_body(title: String) -> VBoxContainer:
	_dialog = ColorRect.new()
	_dialog.color = Color("#060f26b6")
	_dialog.z_index = 110
	_dialog.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_dialog)
	S.reveal(_dialog,.14)
	var panel := S.frame(_dialog,true)
	panel.set_anchors_and_offsets_preset(PRESET_CENTER)
	panel.size = Vector2(376,212)
	panel.position = (_dialog.size-panel.size)*.5
	var body := VBoxContainer.new()
	panel.add_child(body)
	body.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,18)
	body.add_theme_constant_override("separation",13)
	S.label(body,title,18,S.GOLD,700).custom_minimum_size.y = 31
	return body

func _choices(body: VBoxContainer, title: String, action: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	body.add_child(row)
	var cancel := S.button(row,"取消")
	cancel.pressed.connect(_dialog.queue_free)
	var primary := S.button(row,title,true)
	primary.pressed.connect(action)
	for b in [cancel,primary]:
		b.custom_minimum_size = Vector2(165,45)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if is_instance_valid(_dialog):
			_dialog.queue_free()
		elif not _preview.close_art():
			_back_to_hub()

func _in_net() -> bool:
	return not _net_room.is_empty()

func _net_is_host() -> bool:
	return _in_net() and int(_net_room.get("host_peer_id", -1)) == NetworkManager.my_game_peer_id

func _host_has_character() -> bool:
	for slot in _net_room.get("slots", []):
		if slot.peer_id == _net_room.host_peer_id:
			return not str(slot.character).is_empty()
	return false

func _default_name() -> String:
	if NetworkManager._session != null and NetworkManager._session.username != "":
		return NetworkManager._session.username
	return "玩家%d" % (randi() % 9000 + 1000)

func _on_create_room_pressed() -> void:
	if _in_net() or _net_joining:
		return
	_net_pending = "create"
	_ensure_server_connection()

func _on_join_room_pressed() -> void:
	if _in_net() or _net_joining:
		return
	_show_join_dialog()

func _on_leave_room_pressed() -> void:
	if not _in_net():
		return
	RoomManager.rpc_id(1, "leave_room")
	_leave_net_room()

## 弹出房间号输入框
func _show_join_dialog() -> void:
	var body := _dialog_body("输入房间码")
	var input := LineEdit.new()
	input.placeholder_text = "6 位房间码"
	input.max_length = 6
	input.alignment = HORIZONTAL_ALIGNMENT_CENTER
	input.custom_minimum_size.y = 48
	input.add_theme_font_size_override("font_size",20)
	body.add_child(input)
	var submit := func():
		var code := input.text.strip_edges().to_upper()
		if code.length() != 6:
			_toast_msg("请输入 6 位房间码")
			return
		_dialog.queue_free()
		_net_pending = code
		_ensure_server_connection()
	_choices(body,"加入",submit)
	input.text_submitted.connect(func(_t): submit.call())
	input.grab_focus()

func _ensure_server_connection() -> void:
	_net_joining = true
	if NetworkManager.is_connected_to_game:
		_send_pending_join()
		return
	_toast_msg("正在连接服务器...")
	NetworkManager.connected_to_game_server.connect(_on_net_server_ready, CONNECT_ONE_SHOT)
	NetworkManager.connection_failed.connect(_on_net_connect_failed, CONNECT_ONE_SHOT)
	NetworkManager.connect_to_game_server(NetworkManager.GAME_SERVER_IP, NetworkManager.GAME_SERVER_PORT, "")

func _on_net_server_ready() -> void:
	if NetworkManager.connection_failed.is_connected(_on_net_connect_failed):
		NetworkManager.connection_failed.disconnect(_on_net_connect_failed)
	if _net_joining:
		_send_pending_join()

func _cancel_pending_join() -> void:
	if not _net_joining:
		return
	_net_joining = false
	_net_pending = ""
	if NetworkManager.connected_to_game_server.is_connected(_on_net_server_ready):
		NetworkManager.connected_to_game_server.disconnect(_on_net_server_ready)
	if NetworkManager.connection_failed.is_connected(_on_net_connect_failed):
		NetworkManager.connection_failed.disconnect(_on_net_connect_failed)
	NetworkManager.disconnect_from_game()

func _on_net_connect_failed(reason: String) -> void:
	SFXManager.play("reject")
	_cancel_pending_join()
	_toast_msg(reason)

func _send_pending_join() -> void:
	if _net_pending == "create":
		RoomManager.rpc_id(1, "create_room", {
			"protocol": NetworkProtocol.PROTOCOL_VERSION,
			"limits": SettingsManager.room_limits,
			"mode": "tower",
			"max_players": 3,
			"player_name": _local_name,
		})
	elif _net_pending != "":
		RoomManager.rpc_id(1, "join_room", _net_pending, _local_name, NetworkProtocol.PROTOCOL_VERSION)
	_net_pending = ""

func _leave_net_room() -> void:
	_net_room = {}
	_net_preview = null
	_swap_pending = -1
	_slot_modes = [MODE_HUMAN, MODE_EMPTY, MODE_EMPTY]
	_refresh_all()

func _on_net_lobby_sync(data: Dictionary) -> void:
	if not _net_joining and not _in_net():
		return
	if _net_joining: SFXManager.play("lock")
	_net_joining = false
	if data.get("mode","tower") != "tower":
		SceneManager.last_game_config = {"room":data,"is_network":true,"player_name":_local_name}
		SceneManager.go_to("res://scenes/net/room.tscn")
		return
	_net_room = data
	_net_preview = null
	_refresh_all()

func _on_net_join_failed(reason: String) -> void:
	SFXManager.play("reject")
	_net_joining = false
	_toast_msg(reason)

func _on_net_server_lost() -> void:
	if _in_net() or _net_joining:
		SFXManager.play("reject")
		_cancel_pending_join()
		_leave_net_room()
		_toast_msg("与服务器的连接已断开")

func _on_net_game_starting(config: Dictionary) -> void:
	if config.get("mode", "") != "tower":
		return  # 经典模式房间由 room.gd 处理
	# 由服务器下发的队伍编成构建本地镜像（CharacterData + is_human）
	var party: Array = []
	for entry in config.get("party", []):
		var cd: Dictionary = Characters.get_by_id(str(entry.get("character_id", "")))
		if cd.is_empty():
			continue
		var res := load(cd.get("res_path", "")) as CharacterData
		if res != null:
			party.append({"character": res, "is_human": bool(entry.get("is_human", false))})
	SceneManager.last_tower_config = { "players": party }
	SceneManager.last_game_config = config
	SceneManager.go_to("res://scenes/tower/tower_battle.tscn")

func _toast_msg(msg: String) -> void:
	_toast.text = msg
	_toast.visible = true
	_toast_seq += 1
	var seq := _toast_seq
	get_tree().create_timer(3.0).timeout.connect(func():
		if seq == _toast_seq:
			_toast.visible = false
	)

func _sorted_characters() -> Array[CharacterData]:
	var sorted: Array[CharacterData] = []
	for c in _chars:
		sorted.append(c)
	sorted.sort_custom(func(a: CharacterData, b: CharacterData) -> bool:
		var ga: int = GRADE_ORDER.get(a.grade, 9)
		var gb: int = GRADE_ORDER.get(b.grade, 9)
		if ga != gb:
			return ga < gb
		return false)
	return sorted

func _set_active_slot(slot: int) -> void:
	if _in_net():
		# 联机模式：点击槽位仅预览该槽成员的角色（角色分配只作用于自己的槽位）
		var slots: Array = _net_room.get("slots", [])
		if slot < slots.size():
			_net_preview = _char_by_id(slots[slot].get("character", ""))
			_refresh_all()
		return
	if _swap_pending >= 0:
		if slot != _swap_pending:
			_swap_slots(_swap_pending, slot)
		else:
			_swap_pending = -1
			_refresh_all()
		return
	_active_slot = slot
	_refresh_all()

## 切换槽位模式（2/3号）：空 ↔ AI
## 联机模式：仅房主可操作，且只允许调整末尾槽位（服务器槽位是紧凑数组）
func _toggle_slot_mode(slot: int) -> void:
	if _in_net():
		if _net_room.get("status") != "waiting":
			return
		if not _net_is_host():
			_toast_msg("只有房主可以调整队伍")
			return
		var slots: Array = _net_room.get("slots", [])
		var n: int = slots.size()
		if slot == n:
			RoomManager.rpc_id(1, "add_ai")
		elif slot == n - 1 and slot > 0 and slots[slot]["is_ai"]:
			RoomManager.rpc_id(1, "remove_ai", slot)
		else:
			_toast_msg("只能增减最后的队伍槽位")
		return
	if _slot_modes[slot] == MODE_HUMAN:
		return  # 真人槽位不可切换
	if _slot_modes[slot] == MODE_EMPTY:
		_slot_modes[slot] = MODE_AI
		# 填充时若未选角色，默认给一个
		if _selections[slot] < 0:
			_selections[slot] = slot % _chars.size()
	else:
		_slot_modes[slot] = MODE_EMPTY
	_refresh_all()

## 换位按钮：点击进入换位模式，再点另一个槽位完成交换
func _on_swap_pressed(slot: int) -> void:
	if _in_net():
		if _net_room.get("status") != "waiting":
			return
		if _swap_pending == slot:
			_swap_pending = -1
		elif _swap_pending >= 0:
			RoomManager.rpc_id(1, "swap_slots", _swap_pending, slot)
			_swap_pending = -1
		else:
			_swap_pending = slot
		_refresh_all()
		return
	if _swap_pending == slot:
		_swap_pending = -1  # 再次点击取消
	elif _swap_pending >= 0:
		_swap_slots(_swap_pending, slot)
	else:
		_swap_pending = slot
	_refresh_all()

## 交换两个槽位的角色和模式
func _swap_slots(a: int, b: int) -> void:
	var tmp_sel: int = _selections[a]
	_selections[a] = _selections[b]
	_selections[b] = tmp_sel
	var tmp_mode: int = _slot_modes[a]
	_slot_modes[a] = _slot_modes[b]
	_slot_modes[b] = tmp_mode
	_swap_pending = -1
	_active_slot = a
	_refresh_all()

## 获取真人玩家所在槽位
func _get_human_slot() -> int:
	for i in 3:
		if _slot_modes[i] == MODE_HUMAN:
			return i
	return 0  # fallback（不应发生）

func _select_for_active(char_data: CharacterData) -> void:
	var idx := _chars.find(char_data)
	if idx < 0:
		return
	if _in_net():
		# 联机模式：角色只分配给自己的槽位，由服务器同步给全房间
		if _net_room.get("status") != "waiting":
			return
		_net_preview = char_data
		RoomManager.rpc_id(1, "select_character", _char_ids[idx])
		_refresh_all()
		return
	_selections[_active_slot] = idx
	# 空槽位选角色后自动填充为 AI（可再切真人）
	if _slot_modes[_active_slot] == MODE_EMPTY:
		_slot_modes[_active_slot] = MODE_AI
	_refresh_all()

func _char_by_id(char_id: String) -> CharacterData:
	var idx: int = _char_ids.find(char_id)
	return _chars[idx] if idx >= 0 else null

func _refresh_all() -> void:
	var online := _in_net()
	var slots: Array = _net_room.get("slots", [])
	_create_btn.visible = not online
	_join_btn.visible = not online
	_resume.visible = not online and not _saved.is_empty()
	_leave_btn.visible = online
	_code_btn.visible = online
	_code_btn.text = "房间码   %s    /   复制" % _net_room.get("room_code","")
	var needs_character := _net_is_host() and not _host_has_character()
	_start_btn.disabled = online and (not _net_is_host() or _net_room.get("status") != "waiting" or needs_character)
	var count := slots.size() if online else _build_tower_config().size()
	_start_btn.text = "等待房主开始" if _start_btn.disabled else ("开始闯关   /   %d 人" % count)
	if needs_character: _start_btn.text = "请先选择角色"
	var selected: CharacterData = _net_preview
	for i in 3:
		var data: Dictionary = slots[i] if i < slots.size() else {}
		var cd: CharacterData
		var mine := false
		var ai := false
		var name_ := "空位"
		var mode := _slot_mode_buttons[i]
		var swap := _swap_buttons[i]
		if online:
			mine = data.get("peer_id",-1)==NetworkManager.my_game_peer_id
			ai = data.get("is_ai",false)
			cd = _char_by_id(data.get("character",""))
			if not data.is_empty():
				name_ = "AI" if ai else str(data.player_name).left(6)
				if data.get("disconnected",false): name_ += " · 重连中"
			if mine and not selected:
				selected = cd
			mode.disabled = not _net_is_host() or not (i==slots.size() or (ai and i==slots.size()-1))
			swap.disabled = not _net_is_host() or i>=slots.size()
		else:
			mine = _slot_modes[i] == MODE_HUMAN
			ai = _slot_modes[i] == MODE_AI
			if (mine or ai) and _selections[i] >= 0:
				cd = _chars[_selections[i]]
				name_ = "我" if mine else "AI"
			if i==_active_slot:
				selected = cd
			mode.disabled = mine
		var slot: SkyRoster.Seat = _slot_buttons[i]
		var active := i==_swap_pending or (not online and _active_slot==i) or (online and mine)
		var caption := cd.character_name if cd else name_
		var state := name_ if cd else ""
		if cd and caption.length()>7:
			caption = CharacterRegistry.short_name(cd)
		slot.show_member(str(i+1),caption,state,cd,active)
		slot.tooltip_text = cd.character_name if cd else "选择这处站位"
		mode.text = "移除" if ai else "+ AI"
		mode.visible = not mode.disabled
		swap.text = "取消" if i==_swap_pending else "换位"
		swap.visible = not swap.disabled and (cd != null or _swap_pending>=0 or not data.is_empty())
		S.button_surface(swap,S.Plate.Kind.LINK,i==_swap_pending,13)
	_hint.text = "选择站位后点选角色     ·     每层自动存档，可从本层起点继续"
	if online: _hint.text = "房主选角后可开局，未选角的队友将随机分配角色。"
	if _swap_pending >= 0: _hint.text = "已选择第 %d 位，再点另一站位的换位按钮完成交换。" % (_swap_pending+1)
	_layout_seats(S.safe_area(size).grow(-14))
	if _roster._selected!=selected or _name_label.text.is_empty():
		_roster.select(selected)
		_preview.display(selected)

## 构建队伍配置（纯函数）：只收已填充槽位，空槽位不参战
## 返回 Array[Dictionary]：{ character, is_human }
func _build_tower_config() -> Array:
	var party: Array = []
	for i in 3:
		if _slot_modes[i] < 0:
			continue  # 空槽位不参战
		var sel: int = _selections[i]
		if sel < 0 or sel >= _chars.size():
			return []  # 已填充但未选角色（异常）
		party.append({
			"character": _chars[sel],
			"is_human": _slot_modes[i] == MODE_HUMAN,
		})
	return party

func _on_start() -> void:
	if _in_net():
		# 联机模式：房主发起，服务器校验后广播 game_starting，由 _on_net_game_starting 切场景
		if not _net_is_host() or not _host_has_character() or _net_room.get("status") != "waiting":
			return
		RoomManager.rpc_id(1, "start_game")
		return
	# 真人玩家必须已选角色
	var hs: int = _get_human_slot()
	if _selections[hs] < 0 or _selections[hs] >= _chars.size():
		return
	var party := _build_tower_config()
	if party.is_empty():
		return
	if not _saved.is_empty():
		var prompt := _dialog_body("开始新的挑战")
		var message := "进入第一层会覆盖第 %d 层的单人存档。" % _saved.floor
		S.label(prompt,message,14,S.IVORY).custom_minimum_size.y = 52
		_choices(prompt,"开始新挑战",_launch.bind(party))
	else:
		_launch(party)

func _launch(party: Array) -> void:
	_cancel_pending_join()
	SceneManager.last_game_config = {}
	SceneManager.last_tower_config = {"players":party,"checkpoint":true}
	SceneManager.go_to("res://scenes/tower/tower_gate.tscn")
