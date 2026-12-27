## 房间码直连只依赖游戏服务器。公开房间列表由 Nakama 提供。
extends Control

const S = preload("res://ui/sky_theme.gd")
const MODES := {"ffa":"自由混战","2v2":"2 对 2","tower":"尖塔合作"}
const PAGE := 5
var _nickname: LineEdit
var _code: LineEdit
var _host: LineEdit
var _search: LineEdit
var _mode_btn: Button
var _refresh: Button
var _status: Label
var _count: Label
var _left: Panel
var _right: Panel
var _header := HBoxContainer.new()
var _list := VBoxContainer.new()
var _empty := Control.new()
var _message: Label
var _page_label: Label
var _prev: Button
var _next: Button
var _max_players := 4
var _rooms: Array = []
var _filter := 0
var _page := 0

func _ready() -> void:
	var scenery := S.backdrop(self,"res://assets/sky/interface/cloud_bridge.png")
	scenery.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# 屋檐下保留昵称和状态文字的对比度，中间让出云桥。
	var wash := GradientTexture2D.new()
	wash.fill_to = Vector2.DOWN
	wash.gradient = Gradient.new()
	wash.gradient.offsets = PackedFloat32Array([0.,.21,.55,.85,1.])
	wash.gradient.colors = PackedColorArray([Color("#07162fdb"),Color("#07162f00"),Color("#07162f00"),Color("#07162fce"),Color("#07162ff2")])
	var shade := TextureRect.new()
	shade.texture = wash
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	scenery.add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_header)
	_header.add_theme_constant_override("separation",16)
	var back := S.button(_header,"返回")
	back.custom_minimum_size.x = 80
	back.pressed.connect(_back)
	S.label(_header,"联机对战",22,S.IVORY,700).size_flags_horizontal = SIZE_EXPAND_FILL
	S.label(_header,"昵称",14,S.GOLD).custom_minimum_size.x = 33
	_nickname = S.input(_header,"玩家昵称",14)
	_nickname.custom_minimum_size.x = 246
	_nickname.text = SceneManager.last_game_config.get("player_name","")
	if _nickname.text.is_empty():
		_nickname.text = NetworkManager._session.username if NetworkManager.is_authenticated() else "玩家%d" % randi_range(1000,9999)
	_left = S.frame(self)
	S.place(S.rule(_left),139,27,150,8)
	var title := S.label(_left,"点击模式建房",18,S.GOLD,700)
	S.place(title,18,14,264,32)
	var settings := S.label(_left,"混战人数上限",14,S.MIST)
	S.place(settings,18,53,137,41)
	var minus := S.button(_left,"−",false,20)
	S.place(minus,156,52,42,42)
	_count = S.label(_left,"4",19,S.GOLD,700,HORIZONTAL_ALIGNMENT_CENTER)
	S.place(_count,203,52,44,42)
	var plus := S.button(_left,"+",false,19)
	S.place(plus,251,52,42,42)
	minus.pressed.connect(_change_limit.bind(-1))
	plus.pressed.connect(_change_limit.bind(1))
	for i in 2:
		var mode := "ffa" if i==0 else "2v2"
		var b := S.button(_left,MODES[mode],false,15)
		S.button_surface(b,S.Plate.Kind.SLOT,false,15)
		b.icon = S.seal(i)
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width",36)
		b.add_theme_constant_override("h_separation",6)
		b.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		S.place(b,18+i*142,105,134,47)
		b.pressed.connect(_launch.bind(mode,""))
	S.place(S.rule(_left),122,183,169,8)
	S.place(S.label(_left,"房间码直连",18,S.GOLD,700),18,171,244,30)
	_code = S.input(_left,"6 位房间码",6)
	S.place(_code,18,207,173,44)
	_code.text_submitted.connect(func(_value): _join_code())
	var join := S.button(_left,"加入",true)
	S.place(join,198,207,95,44)
	join.pressed.connect(_join_code)
	S.place(S.label(_left,"游戏服务器",14,S.MIST),18,272,260,27)
	_host = S.input(_left,"留空使用默认服务器",128)
	S.place(_host,18,306,275,43)
	_host.text = SettingsManager.server_address
	_host.text_changed.connect(func(_value):
		_rooms.clear()
		_render_rooms())
	var tip := S.label(_left,"与好友填写相同的服务器地址。房主可在房间内设置每步时限。",13,S.MIST)
	if OS.has_feature("web"):
		_host.text = ""
		_host.editable = false
		_host.placeholder_text = "默认服务器 · 加密连接"
		tip.text = "创建房间后，将六位房间码发给好友。房主可在房间内设置每步时限。"
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	S.place(tip,18,352,272,51)
	_right = S.frame(self)
	_right.add_theme_stylebox_override("panel",S.flat(Color("#09183224"),Color("#fff1ce42"),1,6))
	_search = S.input(_right,"搜索房间名或房间码",40)
	_search.text_changed.connect(func(_value):
		_page = 0
		_render_rooms())
	_mode_btn = S.button(_right,"全部模式")
	S.button_surface(_mode_btn,S.Plate.Kind.SLOT,true)
	_mode_btn.pressed.connect(func():
		_filter = (_filter+1)%4
		_mode_btn.text = "全部模式" if _filter==0 else MODES.values()[_filter-1]
		_page = 0
		_render_rooms())
	_refresh = S.button(_right,"刷新列表")
	_refresh.pressed.connect(_refresh_rooms)
	_empty.mouse_filter = MOUSE_FILTER_IGNORE
	_right.add_child(_empty)
	_message = S.label(_empty,"",17,S.IVORY,700,HORIZONTAL_ALIGNMENT_CENTER)
	_message.add_theme_color_override("font_shadow_color",S.NIGHT)
	_message.add_theme_constant_override("shadow_offset_y",2)
	_right.add_child(_list)
	_list.add_theme_constant_override("separation",7)
	_page_label = S.label(_right,"",14,S.MIST,500,HORIZONTAL_ALIGNMENT_CENTER)
	_prev = S.button(_right,"上一页")
	_next = S.button(_right,"下一页")
	for b in [_prev,_next]:
		S.button_surface(b,S.Plate.Kind.LINK,false,14)
	_prev.pressed.connect(_change_page.bind(-1))
	_next.pressed.connect(_change_page.bind(1))
	_status = S.caption(self,"公开房间需要连接匹配服务，也可以直接创建房间或输入房间码。")
	S.reveal(_left)
	S.reveal(_right,.22,.05)
	resized.connect(_layout)
	_layout()
	_render_rooms()
	if OS.has_feature("web"):
		_search.hide()
		_mode_btn.hide()
		_refresh.hide()
		_message.text = "和好友一起玩"
		_page_label.text = "输入房间码加入"
		_status.text = "选择左侧模式建房，或输入好友分享的六位房间码。"
	elif NetworkManager.is_authenticated() and _host.text.is_empty() and OS.get_environment("GAME_SERVER_IP").is_empty():
		_refresh_rooms()

func _layout() -> void:
	var r := S.safe_area(size).grow(-18)
	var w := r.size.x-325
	var h := r.size.y-88
	S.place(_header,r.position.x,r.position.y,r.size.x,42)
	S.place(_left,r.position.x,r.position.y+53,311,h)
	S.place(_right,r.position.x+325,r.position.y+53,w,h)
	S.place(_status,r.position.x+3,r.end.y-29,r.size.x-6,29)
	S.place(_search,16,15,w-259,42)
	S.place(_mode_btn,w-234,15,108,42)
	S.place(_refresh,w-118,15,102,42)
	S.place(_list,16,70,w-32,h-132)
	S.place(_empty,16,70,w-32,h-132)
	S.place(_message,8,_empty.size.y-42,_empty.size.x-16,38)
	S.place(_prev,16,h-53,98,40)
	S.place(_next,w-114,h-53,98,40)
	S.place(_page_label,116,h-53,w-232,40)

func _change_limit(change: int) -> void:
	_max_players = clampi(_max_players+change,2,8)
	_count.text = str(_max_players)

func _change_page(by: int) -> void:
	_page += by
	_render_rooms()

func _render_rooms() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	var key := _search.text.strip_edges().to_lower()
	var rows := _rooms.filter(func(r):
		return (_filter==0 or r.mode==MODES.keys()[_filter-1]) and (key.is_empty() or (str(r.get("name",""))+" "+str(r.room_code)).to_lower().contains(key)))
	var pages := maxi(1,ceili(rows.size()/float(PAGE)))
	_page = clampi(_page,0,pages-1)
	_page_label.text = "%d 间房   ·   第 %d / %d 页" % [rows.size(),_page+1,pages]
	_prev.disabled = _page<=0
	_next.disabled = _page>=pages-1
	_empty.visible = rows.is_empty()
	_prev.visible = pages>1
	_next.visible = pages>1
	if rows.is_empty():
		_message.text = "没有匹配的房间" if not _rooms.is_empty() else ("使用房间码加入自定义服务器" if not _host.text.is_empty() else "点击刷新，查看公开房间")
		_page_label.text = "可直接建房，邀请好友加入"
	for i in range(_page*PAGE,mini(rows.size(),(_page+1)*PAGE)):
		var data: Dictionary = rows[i]
		var open: bool = data.status=="waiting" and data.player_count < data.max_players
		var row := S.button(_list,"")
		row.custom_minimum_size.y = 49
		row.disabled = not open
		S.button_surface(row,S.Plate.Kind.SLOT)
		var cols := HBoxContainer.new()
		row.add_child(cols)
		cols.set_anchors_and_offsets_preset(PRESET_FULL_RECT,PRESET_MODE_MINSIZE,6)
		cols.mouse_filter = MOUSE_FILTER_IGNORE
		SkillArt.thumbnail(cols,S.seal(MODES.keys().find(data.mode) if data.mode in MODES else 0),37)
		var room_name := str(data.get("name",""))
		var label := S.label(cols,room_name if room_name else str(data.room_code),15,S.IVORY,650)
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		S.label(cols,MODES.get(data.mode,"对战"),14,S.GOLD).custom_minimum_size.x = 95
		S.label(cols,"%d / %d" % [data.player_count,data.max_players],14,S.MIST).custom_minimum_size.x = 62
		var status := "加入" if open else ("已满" if data.status=="waiting" else "对战中")
		S.label(cols,status,15,S.JADE if open else S.MIST,700).custom_minimum_size.x = 60
		row.tooltip_text = room_name+"  ·  "+str(data.room_code)
		row.accessibility_name = row.tooltip_text+" "+status
		row.pressed.connect(_launch.bind(data.mode,data.room_code))

func _refresh_rooms() -> void:
	if not _host.text.strip_edges().is_empty() or not OS.get_environment("GAME_SERVER_IP").is_empty():
		_status.text = "当前使用自定义服务器，请使用房间码直连。"
		return
	_refresh.disabled = true
	_status.text = "正在查询公开房间…"
	if not NetworkManager.is_authenticated():
		await NetworkManager.login_device()
	if not is_inside_tree():
		return
	if NetworkManager.is_authenticated():
		var rows := await NetworkManager.list_rooms()
		if not is_inside_tree():
			return
		_rooms = rows if _host.text.is_empty() else []
		_status.text = "当前服务没有可见房间，仍可用房间码直连。" if _rooms.is_empty() else "公开房间列表已更新。"
	else:
		_status.text = "匹配服务暂时不可用，仍可使用房间码直连。"
	_refresh.disabled = false
	_render_rooms()

func _join_code() -> void:
	var code := _code.text.strip_edges().to_upper()
	if code.length()!=6:
		_status.text = "请输入完整的 6 位房间码。"
		return
	_launch("ffa",code)

func _launch(mode: String, code: String) -> void:
	var host := _host.text.strip_edges()
	if host.contains("/") or host.contains(" "):
		_status.text = "请填写服务器 IP 或域名，无需输入网址。"
		return
	if SettingsManager.server_address!=host:
		NetworkManager.disconnect_from_game()
		SettingsManager.server_address = host
		SettingsManager.save_settings()
	var nick := _nickname.text.strip_edges()
	SceneManager.last_game_config = {"is_network":true,"is_host":code.is_empty(),
		"mode":mode,"room_code":code,"max_players":4 if mode=="2v2" else _max_players,
		"player_name":nick if nick else "玩家"}
	SceneManager.go_to("res://scenes/net/room.tscn")

func _back() -> void:
	SceneManager.go_to("res://scenes/main_menu.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_back()
