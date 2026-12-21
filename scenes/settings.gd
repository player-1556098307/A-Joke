## 可即时试听声音；联机时限由创建房间的房主设置。
extends Control

const S = preload("res://ui/sky_theme.gd")
const Cover = preload("res://ui/menu/cover_stage.gd")
const ThemeButton = preload("res://ui/menu/rail_button.gd")
const AUDIO_NAMES := {"music":"音乐", "effects":"音效", "ambience":"环境", "voice":"语音"}
var _body: Panel
var _tabs := HBoxContainer.new()
var _page := VBoxContainer.new()
var _help: Label
var _scroll := ScrollContainer.new()
var _back: Button
var _reset: Button
var _title: Label
var _index := 0

func _ready() -> void:
	S.menu_gamepad(self)
	S.backdrop(self,"res://assets/sky/atlas_land.png",Color("#657791"))
	_back = S.button(self,"返回")
	_back.name = "Back"
	_back.pressed.connect(_on_back)
	_title = S.label(self,"系统设置",25,S.IVORY,700)
	_reset = S.button(self,"恢复本页默认值",false,14)
	_reset.pressed.connect(_defaults)
	_body = S.frame(self,true)
	_body.add_child(_tabs)
	_tabs.add_theme_constant_override("separation",8)
	for label in ["声音","对战与显示","联机房间","封面主题"]:
		var idx := _tabs.get_child_count()
		var b := S.button(_tabs,label)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.pressed.connect(_show_tab.bind(idx))
	_body.add_child(_scroll)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	S.scroll_skin(_scroll)
	_scroll.add_child(_page)
	_page.size_flags_horizontal = SIZE_EXPAND_FILL
	_page.add_theme_constant_override("separation",5)
	_help = S.label(_body,"",13,S.MIST)
	_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	resized.connect(_layout)
	_layout()
	_show_tab(0)
	if not OS.has_feature("mobile"):
		_tabs.get_child(0).grab_focus()

func _layout() -> void:
	var r := S.safe_area(size).grow(-22)
	var w := minf(r.size.x,782)
	var x := r.get_center().x-w/2
	S.place(_back,x,r.position.y,82,42)
	S.place(_title,x+99,r.position.y,301,42)
	S.place(_reset,x+w-151,r.position.y,151,42)
	S.place(_body,x,r.position.y+57,w,r.size.y-57)
	S.place(_tabs,22,18,w-44,45)
	S.place(_scroll,30,72,w-60,_body.size.y-129)
	S.place(_help,30,_body.size.y-56,w-60,45)

func _show_tab(idx: int) -> void:
	_index = idx
	_tabs.get_child(3).focus_neighbor_bottom = NodePath("")
	for i in _tabs.get_child_count():
		S.tab(_tabs.get_child(i),i==idx,17)
	for node in _page.get_children():
		_page.remove_child(node)
		node.queue_free()
	_scroll.scroll_vertical = 0
	match idx:
		0: _audio()
		1: _play_settings()
		2: _network()
		3: _cover_settings()
	S.reveal(_page,.15)

func _cover_settings() -> void:
	_help.text = "选择主题后自动保存。封面角色在每次启动时随机搭配。"
	var row := HBoxContainer.new()
	row.name = "CoverThemes"
	row.add_theme_constant_override("separation",16)
	row.custom_minimum_size.y = 250
	_page.add_child(row)
	var frame := AspectRatioContainer.new()
	frame.ratio = 960.0/432.0
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(frame)
	var preview := Cover.new()
	preview.name = "CoverPreview"
	frame.add_child(preview)
	var choices := VBoxContainer.new()
	choices.custom_minimum_size.x = 156
	choices.add_theme_constant_override("separation",6)
	row.add_child(choices)
	var group := ButtonGroup.new()
	for i in Cover.Backdrop.THEME_NAMES.size():
		var button := ThemeButton.new()
		button.name = "Theme"+str(i)
		button.configure(i,Cover.Backdrop.THEME_NAMES[i])
		button.size_flags_vertical = SIZE_EXPAND_FILL
		button.button_group = group
		button.button_pressed = i==SettingsManager.menu_theme
		choices.add_child(button)
		button.pressed.connect(func():
			if SettingsManager.menu_theme==i: return
			SettingsManager.menu_theme = i
			SettingsManager.save_settings()
			preview.show_theme(i))
		if i==0:
			button.focus_neighbor_top = button.get_path_to(_tabs.get_child(3))
			_tabs.get_child(3).focus_neighbor_bottom = _tabs.get_child(3).get_path_to(button)

func _row(title: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0,42)
	row.add_theme_constant_override("separation",12)
	_page.add_child(row)
	S.label(row,title,16,S.IVORY,600).custom_minimum_size.x = 150
	return row

func _slider(row: HBoxContainer, key: String, value: float, hi: float, step: float, unit: String, update: Callable, lo := 0.0) -> void:
	var bar := HSlider.new()
	bar.name = key
	bar.min_value = lo
	bar.max_value = hi
	bar.step = step
	bar.value = value
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.size_flags_vertical = SIZE_SHRINK_CENTER
	bar.custom_minimum_size.y = 39
	for key_name in ["grabber","grabber_highlight"]:
		bar.add_theme_icon_override(key_name,preload("res://assets/sky/interface/slider_grip.svg"))
	var rail := S.flat(Color("#05132b"),Color("#678cb6a1"),1,3)
	rail.set_content_margin_all(3)
	bar.add_theme_stylebox_override("slider",rail)
	var filled := S.flat(Color("#edae59"),S.GOLD,1,3)
	filled.set_content_margin_all(3)
	bar.add_theme_stylebox_override("grabber_area",filled)
	bar.add_theme_stylebox_override("grabber_area_highlight",S.flat(S.JADE,Color("#c9fff0"),1,3))
	row.add_child(bar)
	var number := S.label(row,str(value).trim_suffix(".0")+unit,15,S.GOLD,700,HORIZONTAL_ALIGNMENT_RIGHT)
	number.custom_minimum_size.x = 69
	bar.value_changed.connect(func(v: float):
		number.text = str(v).trim_suffix(".0")+unit
		update.call(v)
		SettingsManager.save_settings())

func _toggle(row: HBoxContainer, on: bool, update: Callable) -> void:
	var b := S.button(row,"")
	b.custom_minimum_size.x = 121
	b.toggle_mode = true
	b.button_pressed = on
	b.accessibility_name = row.get_child(0).text
	for key in ["normal","hover","pressed","hover_pressed"]:
		b.add_theme_stylebox_override(key,StyleBoxEmpty.new())
	b.draw.connect(_draw_switch.bind(b))
	b.toggled.connect(func(next: bool):
		update.call(next)
		SettingsManager.save_settings())

func _draw_switch(b: Button) -> void:
	var on := b.button_pressed
	var y := b.size.y*.5
	var ink := S.JADE if on else S.MIST
	var id := b.get_canvas_item()
	var r := Rect2(0,y-10,58,20)
	var pts := StarStyle._cut(r,8)
	StarStyle._fill(id,pts,Color(ink,.15),Color(ink,.34))
	StarStyle._edge(id,pts,S.GOLD if b.is_hovered() else ink)
	BattleOrb.jewel(b,Vector2(44 if on else 14,y),12,ink)
	b.draw_string(S.font(650),Vector2(72,y+5),"开启" if on else "关闭",HORIZONTAL_ALIGNMENT_LEFT,46,15,ink)

func _audio() -> void:
	_help.text = "音乐会随战况变化。语音使用设备中的中文合成声音，设为零可关闭。"
	for key in AUDIO_NAMES:
		var row := _row(AUDIO_NAMES[key])
		_slider(row,key,roundf(SettingsManager.volumes[key]*100),100,1,"%",func(v):
			SettingsManager.volumes[key] = v/100
			Soundscape.apply_levels())
	var controls := _row("试听")
	for type in ["确认","聚气","护盾","语音"]:
		var b := S.button(controls,type,false,14)
		S.button_surface(b,S.Plate.Kind.ROW,false,14)
		SkyGlyph.attach(b,"play",S.GOLD,16).position = Vector2(8,13)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.pressed.connect(func():
			if type == "语音":
				if not Soundscape.speak("准备好了，出发吧！",true):
					_help.text = "请检查语音音量及设备是否安装了中文语音。"
			else:
				SFXManager.play({"确认":"ui_click","聚气":"charge","护盾":"shield"}[type]))
	_toggle(_row("游戏音效"),SettingsManager.sfx_enabled,func(v):
		SettingsManager.sfx_enabled = v
		SFXManager.set_enabled(v)
		Soundscape.apply_levels())

func _play_settings() -> void:
	_help.text = "单机倒计时设为 0 即可不限时。演出速度仅影响本机动画，联机倒计时保持不变。"
	_slider(_row("单机倒计时"),"clock",SettingsManager.gesture_timeout,180,1," 秒",func(v): SettingsManager.gesture_timeout = int(v))
	_slider(_row("演出速度"),"speed",SettingsManager.anim_speed,2.5,0.25,"×",func(v): SettingsManager.anim_speed = v,0.5)
	var speed := _row("AI 决策速度")
	for key in ["slow","medium","fast"]:
		var b := S.button(speed,{"slow":"慢","medium":"中","fast":"快"}[key],SettingsManager.ai_speed == key)
		S.tab(b,SettingsManager.ai_speed==key)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.pressed.connect(func():
			SettingsManager.ai_speed = key
			SettingsManager.save_settings()
			_show_tab(1))
	_toggle(_row("简化特效"),SettingsManager.reduced_fx,func(v): SettingsManager.reduced_fx = v)
	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		_toggle(_row("全屏显示"),SettingsManager.fullscreen,func(v):
			SettingsManager.fullscreen = v
			SettingsManager.apply_fullscreen())

func _network() -> void:
	_help.text = "地址留空沿用默认服务器。局域网联机时填写房主服务器的 IP，双方使用 2.0 客户端和 UDP 7778。以下时限在创建房间时生效。"
	var address := _row("服务器地址")
	if OS.has_feature("web"):
		address.hide()
		_help.text = "网页版使用默认服务器。与好友分享六位房间码即可联机。以下时限在创建房间时生效。"
	var line := S.input(address,"默认服务器",128)
	line.name = "Address"
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	line.text = SettingsManager.server_address
	line.text_changed.connect(func(v):
		SettingsManager.server_address = v.strip_edges()
		SettingsManager.save_settings())
	var keys := RoomTurns.DEFAULTS.keys()
	for i in keys.size():
		var key: String = keys[i]
		_slider(_row(RoomTurns.LIMIT_LABELS[i]),key,SettingsManager.room_limits[key],120,1," 秒",func(v): SettingsManager.room_limits[key] = int(v),3)

func _defaults() -> void:
	match _index:
		0:
			SettingsManager.volumes = SettingsManager.DEFAULT_VOLUMES.duplicate()
			SettingsManager.sfx_enabled = true
			SFXManager.set_enabled(true)
			Soundscape.apply_levels()
		1:
			SettingsManager.gesture_timeout = SettingsManager.DEFAULT_GESTURE_TIMEOUT
			SettingsManager.anim_speed = SettingsManager.DEFAULT_ANIM_SPEED
			SettingsManager.ai_speed = SettingsManager.DEFAULT_AI_SPEED
			SettingsManager.reduced_fx = false
			SettingsManager.fullscreen = false
			SettingsManager.apply_fullscreen()
		2:
			SettingsManager.server_address = ""
			SettingsManager.room_limits = RoomTurns.DEFAULTS.duplicate()
		3:
			SettingsManager.menu_theme = 0
	SettingsManager.save_settings()
	_show_tab(_index)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back()

func _on_back() -> void:
	SettingsManager.save_settings()
	SceneManager.go_to("res://scenes/main_menu.tscn")
