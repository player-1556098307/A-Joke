## 可即时试听声音；联机时限由创建房间的房主设置。
extends Control

const S = preload("res://ui/sky_theme.gd")
const Cover = preload("res://ui/menu/cover_stage.gd")
const Style = preload("res://ui/menu/settings_style.gd")
const AUDIO_NAMES := {"music":"音乐", "effects":"音效", "ambience":"环境", "voice":"语音"}
const TITLES := ["声音","对战与显示","联机房间","封面主题"]
var _sky := TextureRect.new()
var _detail := TextureRect.new()
var _body := Control.new()
var _tabs := VBoxContainer.new()
var _page := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _back: Button
var _reset: Button
var _title: Label
var _heading: Label
var _index := 0

func _ready() -> void:
	S.menu_gamepad(self)
	_sky.name = "Scenery"
	for layer in [_sky,_detail]:
		layer.mouse_filter = MOUSE_FILTER_IGNORE
		layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		add_child(layer)
		layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_update_landscape()
	var shade := ColorRect.new()
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = preload("res://ui/menu/settings_veil.gdshader")
	shade.material = material
	add_child(shade)
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_back = Style.button(self,"返回",Style.action)
	_back.name = "Back"
	_back.pressed.connect(_on_back)
	_title = S.label(self,"系统设置",39,Style.PAPER,900)
	var font := S.font(900).duplicate() as FontVariation
	font.variation_transform = Transform2D(Vector2.RIGHT,Vector2(.12,1),Vector2.ZERO)
	font.spacing_glyph = 1
	_title.add_theme_font_override("font",font)
	_title.add_theme_color_override("font_shadow_color",Color("#071f29"))
	_title.add_theme_constant_override("shadow_offset_x",2)
	_title.add_theme_constant_override("shadow_offset_y",3)
	add_child(_tabs)
	_tabs.add_theme_constant_override("separation",6)
	var group := ButtonGroup.new()
	for label in TITLES:
		var idx := _tabs.get_child_count()
		var b := Style.button(_tabs,label,Style.tab)
		b.custom_minimum_size.y = 63
		b.toggle_mode = true
		b.button_group = group
		b.pressed.connect(_show_tab.bind(idx))
	add_child(_body)
	_body.draw.connect(Style.paper.bind(_body))
	_heading = S.label(_body,"",26,Style.INK,900)
	_heading.add_theme_font_override("font",S.font(900))
	_reset = Style.button(_body,"恢复本页默认值",Style.action)
	_reset.pressed.connect(_defaults)
	_body.add_child(_scroll)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	S.scroll_skin(_scroll)
	_scroll.add_child(_page)
	_page.size_flags_horizontal = SIZE_EXPAND_FILL
	_page.size_flags_vertical = SIZE_EXPAND_FILL
	_page.add_theme_constant_override("separation",0)
	resized.connect(_layout)
	_layout()
	_show_tab(0)
	if not OS.has_feature("mobile"):
		_tabs.get_child(0).grab_focus()

func _update_landscape() -> void:
	# 目录后只放远景。角色、字标和翻转梯桥留给封面预览。
	var id := SettingsManager.menu_theme
	var base: String = ["clouds","ocean","storm","stairs_sky"][id]
	var overlay: String = ["dawn","caustics","astrolabe",""][id]
	_sky.texture = load("res://assets/sky/menu/"+base+".png")
	_detail.texture = null if overlay.is_empty() else load("res://assets/sky/menu/"+overlay+".png")

func _layout() -> void:
	var r := S.safe_area(size)
	var w := minf(r.size.x*.92,982)
	var h := minf(r.size.y*.90,575)
	var start := r.get_center()-Vector2(w,h)*.5
	var nav := maxf(198,w*.245)
	var sheet := w-nav-25
	var offset := minf(140,h-270)
	S.place(_back,start.x+7,start.y,90,44)
	S.place(_title,start.x+7,start.y+offset-76,nav-7,58)
	S.place(_tabs,start.x,start.y+offset,nav,270)
	S.place(_body,start.x+nav+25,start.y,sheet,h)
	S.place(_heading,49,0,sheet-216,Style.HEADER)
	S.place(_reset,sheet-Style.PAD-147,12,147,44)
	S.place(_scroll,Style.PAD,Style.HEADER+8,sheet-Style.PAD*2,h-Style.HEADER-24)

func _show_tab(idx: int) -> void:
	_index = idx
	_heading.text = TITLES[idx]
	_tabs.get_child(idx).button_pressed = true
	for node in _page.get_children():
		_page.remove_child(node)
		node.queue_free()
	_scroll.scroll_vertical = 0
	match idx:
		0: _audio()
		1: _play_settings()
		2: _network()
		3: _cover_settings()
	_link_focus()
	S.reveal(_page,.15)

func _link_focus() -> void:
	if OS.has_feature("mobile"): return
	var selected := _tabs.get_child(_index)
	_reset.focus_neighbor_left = _reset.get_path_to(selected)
	var first: Control
	for row in _page.find_children("*","HBoxContainer",true,false):
		if not row.visible: continue
		for control in row.get_children():
			if control.focus_mode == FOCUS_NONE: continue
			control.focus_neighbor_left = control.get_path_to(selected)
			if not first:
				first = control
			break
	if first:
		_reset.focus_neighbor_bottom = _reset.get_path_to(first)
		for tab in _tabs.get_children():
			tab.focus_neighbor_right = tab.get_path_to(first)
		_tabs.get_child(3).focus_neighbor_bottom = _tabs.get_child(3).get_path_to(first)

func _cover_settings() -> void:
	var frame := Control.new()
	frame.name = "CoverThemes"
	frame.custom_minimum_size.y = 196
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	_page.add_child(frame)
	var preview := Cover.new()
	preview.name = "CoverPreview"
	frame.add_child(preview)
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation",10)
	frame.resized.connect(func():
		var width := minf(frame.size.x-4,(frame.size.y-70)/.45)
		var height := width*.45
		var top := (frame.size.y-height-68)*.5
		S.place(preview,(frame.size.x-width)*.5,top,width,height)
		S.place(choices,0,top+height+18,frame.size.x,50)
		frame.queue_redraw())
	frame.draw.connect(func(): frame.draw_rect(preview.get_rect().grow(2),Style.INK))
	frame.add_child(choices)
	var group := ButtonGroup.new()
	for i in Cover.Backdrop.THEME_NAMES.size():
		var button := Style.button(choices,Cover.Backdrop.THEME_NAMES[i],Style.option)
		button.name = "Theme"+str(i)
		button.add_theme_font_override("font",Style.NAMES)
		button.custom_minimum_size.y = 50
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = i==SettingsManager.menu_theme
		button.pressed.connect(func():
			if SettingsManager.menu_theme==i: return
			SettingsManager.menu_theme = i
			SettingsManager.save_settings()
			_update_landscape()
			preview.show_theme(i))
		button.focus_neighbor_top = button.get_path_to(_reset)

func _row(title: String, icon := -1) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 47
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation",12)
	_page.add_child(row)
	var label := S.label(row,title,17,Style.INK,650)
	label.custom_minimum_size.x = 125
	if icon>=0:
		var box := StyleBoxEmpty.new()
		box.content_margin_left = 32
		label.add_theme_stylebox_override("normal",box)
		label.draw.connect(func(): Style.glyph(label,icon,Vector2(11,label.size.y*.5),21,Style.INK))
	if row.get_index()>0:
		row.draw.connect(func(): row.draw_line(Vector2.ZERO,Vector2(row.size.x,0),Color("#5a41202d")))
	return row

func _slider(row: HBoxContainer, key: String, value: float, hi: float, step: float, unit: String, update: Callable, lo := 0.0) -> void:
	var bar := HSlider.new()
	bar.name = key
	bar.min_value = lo
	bar.max_value = hi
	bar.step = step
	bar.value = value
	bar.accessibility_name = row.get_child(0).text
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.size_flags_vertical = SIZE_SHRINK_CENTER
	bar.custom_minimum_size.y = 44
	for key_name in ["grabber","grabber_highlight"]:
		bar.add_theme_icon_override(key_name,preload("res://assets/sky/interface/settings_grip.svg"))
	var rail := S.flat(Color("#c9b796"),Color.TRANSPARENT,0,0)
	rail.set_content_margin_all(3)
	bar.add_theme_stylebox_override("slider",rail)
	bar.add_theme_stylebox_override("grabber_area",S.flat(Style.ACCENT,Color.TRANSPARENT,0,0))
	bar.add_theme_stylebox_override("grabber_area_highlight",S.flat(Style.RED,Color.TRANSPARENT,0,0))
	bar.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	bar.draw.connect(Style.ticks.bind(bar))
	row.add_child(bar)
	var formatted := func(v: float):
		return "不限时" if key=="clock" and v==0 else str(v).trim_suffix(".0")+unit
	var number := S.label(row,formatted.call(value),18,Style.ACCENT,800,HORIZONTAL_ALIGNMENT_RIGHT)
	number.add_theme_font_override("font",S.font(800))
	number.custom_minimum_size.x = 69
	bar.value_changed.connect(func(v: float):
		number.text = formatted.call(v)
		update.call(v)
		SettingsManager.save_settings())

func _toggle(row: HBoxContainer, on: bool, update: Callable) -> void:
	var b := Style.button(row,"",Style.toggle)
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	b.custom_minimum_size.x = 108
	b.toggle_mode = true
	b.button_pressed = on
	b.accessibility_name = row.get_child(0).text
	b.toggled.connect(func(next: bool):
		update.call(next)
		SettingsManager.save_settings())

func _audio() -> void:
	_toggle(_row("游戏音效"),SettingsManager.sfx_enabled,func(v):
		SettingsManager.sfx_enabled = v
		SFXManager.set_enabled(v)
		Soundscape.apply_levels())
	var icon := Style.Icon.MUSIC
	for key in AUDIO_NAMES:
		var row := _row(AUDIO_NAMES[key],icon)
		icon += 1
		_slider(row,key,roundf(SettingsManager.volumes[key]*100),100,1,"%",func(v):
			SettingsManager.volumes[key] = v/100
			Soundscape.apply_levels())
	var story := _row("尖塔配音")
	var keeper := Style.button(story,"神官用短句",Style.option)
	keeper.toggle_mode = true
	keeper.button_pressed = SettingsManager.short_keeper_voice
	keeper.toggled.connect(func(on: bool):
		SettingsManager.short_keeper_voice = on
		SettingsManager.save_settings())
	var sage := Style.button(story,"仙人鸣人日语",Style.option)
	sage.toggle_mode = true
	sage.button_pressed = SettingsManager.sage_voice_ja
	sage.toggled.connect(func(on: bool):
		SettingsManager.sage_voice_ja = on
		SettingsManager.save_settings())
	var controls := _row("试听")
	for type in ["确认","聚气","护盾","语音"]:
		var b := Style.button(controls,type,Style.option)
		b.pressed.connect(func():
			b.text = type
			if type == "语音":
				if Soundscape.line("big_herta","intro",true): return
				b.text = "语音不可用" if SettingsManager.volumes.voice>0 else "语音静音"
			elif not SettingsManager.sfx_enabled or SettingsManager.volumes.effects<=0:
				b.text = "音效静音"
			else:
				SFXManager.play({"确认":"ui_click","聚气":"charge","护盾":"shield"}[type])
				return
			var feedback := b.create_tween()
			feedback.tween_interval(1.6)
			feedback.tween_callback(func(): b.text = type))

func _play_settings() -> void:
	_slider(_row("单机倒计时"),"clock",SettingsManager.gesture_timeout,180,1," 秒",func(v): SettingsManager.gesture_timeout = int(v))
	_slider(_row("演出速度"),"speed",SettingsManager.anim_speed,2.5,0.25,"×",func(v): SettingsManager.anim_speed = v,0.5)
	var difficulty := _row("人机难度")
	var levels := ButtonGroup.new()
	for key in ["normal","doomsday"]:
		var b := Style.button(difficulty,"普通" if key=="normal" else "末日",Style.option)
		b.toggle_mode = true
		b.button_group = levels
		b.button_pressed = SettingsManager.ai_difficulty == key
		b.pressed.connect(func():
			SettingsManager.ai_difficulty = key
			SettingsManager.save_settings())
	var speed := _row("AI 决策速度")
	var group := ButtonGroup.new()
	for key in ["slow","medium","fast"]:
		var b := Style.button(speed,{"slow":"慢","medium":"中","fast":"快"}[key],Style.option)
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = SettingsManager.ai_speed == key
		b.pressed.connect(func():
			SettingsManager.ai_speed = key
			SettingsManager.save_settings())
	_toggle(_row("简化特效"),SettingsManager.reduced_fx,func(v): SettingsManager.reduced_fx = v)
	if not OS.has_feature("mobile") and not OS.has_feature("web"):
		_toggle(_row("全屏显示"),SettingsManager.fullscreen,func(v):
			SettingsManager.fullscreen = v
			SettingsManager.apply_fullscreen())

func _network() -> void:
	var address := _row("服务器地址")
	if OS.has_feature("web"):
		address.hide()
	var line := S.input(address,"默认服务器",128)
	line.name = "Address"
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	line.size_flags_vertical = SIZE_SHRINK_CENTER
	line.custom_minimum_size.y = 42
	line.add_theme_color_override("font_color",Style.INK)
	line.add_theme_color_override("font_placeholder_color",Color("#605744"))
	line.add_theme_color_override("caret_color",Style.INK)
	line.add_theme_color_override("clear_button_color",Style.INK)
	for key in ["normal","focus"]:
		var box := S.flat(Color.TRANSPARENT,Style.ACCENT if key=="focus" else Style.RULE,2 if key=="focus" else 1,0)
		box.content_margin_left = 12
		box.content_margin_right = 12
		line.add_theme_stylebox_override(key,box)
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
			SettingsManager.short_keeper_voice = false
			SettingsManager.sage_voice_ja = false
			SettingsManager.sfx_enabled = true
			SFXManager.set_enabled(true)
			Soundscape.apply_levels()
		1:
			SettingsManager.gesture_timeout = SettingsManager.DEFAULT_GESTURE_TIMEOUT
			SettingsManager.anim_speed = SettingsManager.DEFAULT_ANIM_SPEED
			SettingsManager.ai_speed = SettingsManager.DEFAULT_AI_SPEED
			SettingsManager.ai_difficulty = "normal"
			SettingsManager.reduced_fx = false
			SettingsManager.fullscreen = false
			SettingsManager.apply_fullscreen()
		2:
			SettingsManager.server_address = ""
			SettingsManager.room_limits = RoomTurns.DEFAULTS.duplicate()
		3:
			SettingsManager.menu_theme = 0
			_update_landscape()
	SettingsManager.save_settings()
	_show_tab(_index)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back()

func _on_back() -> void:
	SettingsManager.save_settings()
	SceneManager.go_to("res://scenes/main_menu.tscn")
