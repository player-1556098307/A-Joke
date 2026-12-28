## 经典、联机和尖塔共用角色图鉴。选择以角色资源为准，排序与筛选不改变角色 ID。
class_name SkyRoster
extends ScrollContainer

signal picked(character: CharacterData)
const S = preload("res://ui/sky_theme.gd")
const C = preload("res://ui/menu/selection_style.gd")
var _grid := GridContainer.new()
var _items := {}
var _selected: CharacterData
var _shown := 0
var _tracking := false
var _dragged := false
var _finger := -1
var _press_y := 0.0
var _initial_scroll := 0
var _previous_y := 0.0
var _previous_ms := 0
var _velocity := 0.0
var _glide: Tween

## 队伍与联机座位保留相同的身份位置以及就绪信息。
class Seat extends Button:
	var face: Texture2D
	var number := ""
	var caption := ""
	var tag := ""
	var active := false

	func show_member(index: String, who: String, state: String, cd: CharacterData, highlighted: bool) -> void:
		number = index
		caption = who
		tag = state
		active = highlighted
		face = cd.portrait if cd else null
		text = " ".join([number,who,state])
		texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		S.button_surface(self,S.Plate.Kind.SLOT if face else S.Plate.Kind.SOCKET,active,13)
		S.custom_caption(self)
		queue_redraw()

	func _draw() -> void:
		var c := Vector2(27,size.y*.5)
		var radius := minf(c.y-3,20)
		if radius<4: return
		var ink := S.GOLD if active else (S.JADE if is_hovered() and not disabled else S.MIST)
		if face:
			var original := face.get_size()
			var crop := Vector2.ONE*minf(original.x,original.y)
			BattleOrb.round_art(self,face,c,radius-1.6,Rect2((original-crop)*.5/original,crop/original))
			draw_circle(c,radius,ink,false,1.3,true)
		else:
			draw_circle(c,radius-2,Color(ink,.52),false,1,true)
			S.compass(self,c,10,ink)
		var num := Vector2(4,c.y-3)
		draw_circle(num+Vector2(7,8),8.5,S.NIGHT,true,-1,true)
		draw_string(S.font(700),num+Vector2(0,12),number,HORIZONTAL_ALIGNMENT_CENTER,14,11,ink)
		draw_string(S.font(700),Vector2(56,c.y+(5 if tag.is_empty() else -1)),caption,HORIZONTAL_ALIGNMENT_LEFT,size.x-61,14,S.IVORY if face else ink)
		if not tag.is_empty():
			draw_string(S.font(550),Vector2(56,c.y+14),tag,HORIZONTAL_ALIGNMENT_LEFT,size.x-61,11,ink)

class PortraitTile extends Button:
	# 立绘图集上的双眼中点和常规取景宽度。
	const FACES := {
		"mightgai":Vector3(390,127,368), "emiya":Vector3(895,131,356),
		"hashirama":Vector3(295,122,294), "caster":Vector3(934,181,314),
		"naruto":Vector3(360,178,391), "sasuke":Vector3(937,192,353),
		"sakura":Vector3(325,168,373), "sasuke2":Vector3(922,154,335),
		"minato":Vector3(239,148,331), "xiye":Vector3(944,191,346),
		"edohashirama":Vector3(402,206,332), "izuna":Vector3(969,172,319),
		"shisui":Vector3(329,233,386), "shisui_new":Vector3(966,156,373),
		"sakura_fy":Vector3(320,168,353), "naruto_fy":Vector3(349,167,365),
		"herta":Vector3(909,236,334), "big_herta":Vector3(360,240,294),
		"oberon":Vector3(874,165,278)
	}
	var person: CharacterData
	var selected := false
	var marker := Panel.new()
	var _sheet: Texture2D
	var _face: Vector3
	var _grade: String
	var _roles: String
	var _focus := 0.0
	var _fade: Tween

	func setup(cd: CharacterData) -> void:
		person=cd
		var id := CharacterRegistry.id_for(cd)
		_grade = cd.grade if cd.grade!="" else "C"
		_roles = " / ".join(cd.tags.slice(0,2))
		_sheet = ProfileArt.sheet_for(id) if id in FACES else cd.portrait
		if _sheet:
			_face = FACES.get(id,Vector3(_sheet.get_width()*.5,_sheet.get_height()*.5,_sheet.get_width()))
			if id in FACES:_face*=_sheet.get_width()/ProfileArt.SHEET_SIDE
		mouse_filter=MOUSE_FILTER_STOP
		tooltip_text="" if OS.has_feature("mobile") else cd.character_name
		accessibility_name=cd.character_name
		mouse_default_cursor_shape=CURSOR_POINTING_HAND
		texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		focus_mode=FOCUS_NONE if OS.has_feature("mobile") else FOCUS_ALL
		for key in ["normal","hover","pressed","focus","disabled"]:
			add_theme_stylebox_override(key,StyleBoxEmpty.new())
		size_flags_horizontal=SIZE_EXPAND_FILL
		add_child(marker)
		marker.mouse_filter=MOUSE_FILTER_IGNORE
		marker.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		marker.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		marker.draw.connect(_check)
		marker.hide()
		if OS.has_feature("mobile"):
			button_down.connect(_highlight.bind(1.0))
			button_up.connect(_highlight.bind(0.0))
		else:
			mouse_entered.connect(_highlight.bind(1.0))
			mouse_exited.connect(_highlight.bind(0.0))
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func _highlight(next: float) -> void:
		if _fade: _fade.kill()
		if SettingsManager.reduced_fx:
			_set_focus(next)
			return
		var tw:=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_fade=tw
		tw.tween_method(_set_focus,_focus,next,.15)

	func _set_focus(value: float) -> void:
		_focus=value
		queue_redraw()

	func select(on: bool) -> void:
		selected=on
		marker.visible=selected
		if selected: S.reveal(marker,.19)
		queue_redraw()

	func _check() -> void:
		var at := Vector2(marker.size.x-12,12)
		marker.draw_circle(at,10,C.INK,true,-1,true)
		marker.draw_circle(at,9,C.accent(),true,-1,true)
		C.Print.glyph(marker,C.Print.Icon.CHECK,at,14,C.INK)

	func _draw_face(area: Rect2) -> void:
		var source := _sheet.get_size()
		var crop_width := minf(source.x,_face.z*clampf(area.size.aspect()/1.75,1,1.32))
		var scale_factor := maxf(area.size.x/crop_width,area.size.y/(source.y*.78))*(1+.05*_focus)
		var span := area.size/scale_factor
		var origin := Vector2(_face.x,_face.y)-span*Vector2(.53,.40)
		origin = origin.clamp(Vector2.ZERO,source-span)
		var tint := Color.WHITE if selected or has_focus() else Color("#e4e7ed").lerp(Color.WHITE,_focus)
		ProfileArt.feather(self,_sheet,area,Rect2(origin,span),tint,Vector4(.09,.06,.09,.25))

	func _caption(value: String, pos: Vector2, width: float, px: int, weight: int, ink: Color) -> void:
		var font := S.font(weight)
		draw_string_outline(font,pos,value,HORIZONTAL_ALIGNMENT_CENTER,width,px,3,Color(C.INK,.86))
		draw_string(font,pos,value,HORIZONTAL_ALIGNMENT_CENTER,width,px,ink)

	func _print_back(body: PackedVector2Array) -> void:
		var w := size.x
		var h := size.y-29
		var ink := C.accent()
		if selected:
			draw_colored_polygon(body,C.pigment())
			draw_colored_polygon(PackedVector2Array([Vector2(6,17),Vector2(w-3,5),Vector2(w-7,h*.83),Vector2(2,h*.65)]),ink)
			return
		# 同一档的头像仍按职业分出圆弧和锐角，人物头肩越过底版。
		var radius := minf(w*.405,h*.42)
		var center := Vector2(w*.51,h*.57)
		var tone := Color(ink,.31+.31*_focus)
		match person.tags[0]:
			"战士","坦克":
				draw_circle(center,radius,tone,true,-1,true)
			"法师":
				draw_colored_polygon(PackedVector2Array([Vector2(w*.17,h*.33),Vector2(w*.98,h*.12),Vector2(w*.84,h*.86),Vector2(w*.04,h*.96)]),Color(C.pigment(),.84))
			_:
				draw_colored_polygon(PackedVector2Array([Vector2(3,h*.51),Vector2(w-2,h*.15),Vector2(w-5,h*.6),Vector2(2,h)]),tone)
		if _focus>0: draw_colored_polygon(body,Color(ink,.16*_focus))

	func _draw() -> void:
		if not person or size.x<38 or size.y<78: return
		var w := size.x
		var h := size.y
		var broad := w>=112
		var accent := C.accent()
		var photo := Rect2(1,2,w-2,h-18)
		var body := C.slant(Rect2(1,2,w-2,h-4),5)
		_print_back(body)
		if _sheet: _draw_face(photo)
		draw_colored_polygon(C.slant(Rect2(6,6,18,17),3),C.INK)
		draw_string(S.font(900),Vector2(6,19),_grade,HORIZONTAL_ALIGNMENT_CENTER,18,13,accent if _grade=="S" else C.WHITE)
		var title := CharacterRegistry.short_name(person)
		var px := mini(17 if broad else 13,int((w-6)/title.length()))
		_caption(title,Vector2(1,h-(24 if broad else 21)),w-5,px,800,accent if selected else C.WHITE)
		_caption(_roles,Vector2(1,h-6),w-5,12 if broad else 11,550,C.SOFT)
		if button_pressed: draw_colored_polygon(body,Color(C.INK,.36))
		if selected or _focus>0 or has_focus():
			var edge := C.WHITE if has_focus() else accent
			StarStyle._edge(get_canvas_item(),body,Color(edge,1.0 if selected or has_focus() else _focus*.78),1.7)
		if has_focus():
			draw_line(Vector2(6,3),Vector2(w*.48,3),accent,4,true)

func _ready() -> void:
	horizontal_scroll_mode=SCROLL_MODE_DISABLED
	follow_focus=not OS.has_feature("mobile")
	scroll_deadzone=8
	_grid.mouse_filter=MOUSE_FILTER_PASS
	_grid.size_flags_horizontal=SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation",5)
	_grid.add_theme_constant_override("v_separation",8)
	add_child(_grid)
	C.scroll_skin(self)
	# 等 ScrollContainer 完成本轮排序，避免切换列数时沿用上一轮滚动上限。
	resized.connect(_resize_cards,CONNECT_DEFERRED)
	_grid.resized.connect(queue_sort,CONNECT_DEFERRED)
	get_v_scroll_bar().changed.connect(_keep_visible,CONNECT_DEFERRED)

func populate(roster: Array[CharacterData]) -> void:
	_shown = roster.size()
	for cd in roster:
		var b:=PortraitTile.new()
		b.setup(cd)
		b.button_down.connect(_start_drag)
		b.button_up.connect(_end_drag)
		b.pressed.connect(_activate.bind(cd))
		_grid.add_child(b)
		_items[cd]=b
	_resize_cards()

# 卡片和卡间空隙共用起拖阈值，滚动条保留自身的按下与拖动行为。
func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.index==_finger and event.pressed:
		_start_drag()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		_start_drag()

func _start_drag() -> void:
	if _glide: _glide.kill()
	_tracking = true
	_dragged = false
	_velocity = 0.0
	_previous_ms = Time.get_ticks_msec()
	_previous_y = _press_y
	_initial_scroll = scroll_vertical

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger==-1 and get_global_rect().has_point(event.position):
			_finger = event.index
			_press_y = event.position.y
			if _glide: _glide.kill()
		elif not event.pressed and event.index==_finger:
			_finger = -1
			_end_drag()
	elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press_y = event.position.y
			if _glide and get_global_rect().has_point(event.position): _glide.kill()
		else: _end_drag()
	if not _tracking: return
	if event is InputEventMouseMotion:
		if not (event.button_mask&MOUSE_BUTTON_MASK_LEFT):
			if _finger==-1: _tracking = false
			return
	elif not event is InputEventScreenDrag or event.index!=_finger: return
	var y: float = event.position.y
	# 平台合成的鼠标移动与触摸拖动可能来自同一采样点。
	if _previous_y==y: return
	var dy := _press_y-y
	if not _dragged and absf(dy)<scroll_deadzone: return
	_dragged = true
	var now := Time.get_ticks_msec()
	var elapsed := maxf(.008,(now-_previous_ms)*.001)
	_velocity = lerpf(_velocity,clampf((_previous_y-y)/elapsed,-2200,2200),.62)
	_previous_ms = now
	_previous_y = y
	scroll_vertical = _initial_scroll+roundi(dy)

func _end_drag() -> void:
	if not _tracking: return
	_tracking = false
	if not _dragged or absf(_velocity)<120 or Time.get_ticks_msec()-_previous_ms>90: return
	var bar := get_v_scroll_bar()
	var y := clampf(scroll_vertical+_velocity*.12,0,maxf(0,bar.max_value-bar.page))
	_glide = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_glide.tween_property(self,"scroll_vertical",roundi(y),.24)

func _activate(cd: CharacterData) -> void:
	if _dragged: return
	SFXManager.play("select")
	Soundscape.line(CharacterRegistry.id_for(cd),"intro",true)
	picked.emit(cd)

func _resize_cards() -> void:
	if size.x<1 or size.y<1: return
	var cols := clampi(int((size.x+4)/79),3,5)
	var rows := clampi(floori((size.y+8)/108),2,4)
	if _shown==4:
		cols = 2
		rows = 2
	elif _shown<=4 and _shown>0:
		cols = _shown
		rows = 1
	elif _shown<=8:
		cols = 4
		rows = 2
	_grid.columns = cols
	var h := maxf(100,floorf((size.y+8)/rows)-8)
	_grid.custom_minimum_size.y = size.y if _shown==1 else 0
	for b in _items.values():
		b.size_flags_horizontal = SIZE_EXPAND|SIZE_SHRINK_CENTER if _shown==1 else SIZE_EXPAND_FILL
		b.size_flags_vertical = SIZE_EXPAND|SIZE_SHRINK_CENTER if _shown==1 else SIZE_FILL
		b.custom_minimum_size = Vector2(minf(size.x*.55,170),minf(h,185)) if _shown==1 else Vector2(0,h)
	queue_sort()

func _keep_visible() -> void:
	if _selected and _items.has(_selected) and _items[_selected].visible:
		ensure_control_visible(_items[_selected])

func select(cd: CharacterData) -> void:
	if _selected and _items.has(_selected):
		_items[_selected].select(false)
	_selected=cd
	if cd and _items.has(cd):
		_items[cd].select(true)
		_keep_visible.call_deferred()

func filter(grade: String, pool: Array[CharacterData], auto_pick := true) -> void:
	if _glide: _glide.kill()
	_tracking = false
	_dragged = false
	var first: CharacterData
	_shown = 0
	for cd in _items:
		var b: Button=_items[cd]
		var level: String=cd.grade if cd.grade!="" else "C"
		b.visible=cd in pool and (grade=="" or grade==level)
		if b.visible:
			_shown+=1
			if not first: first=cd
	_resize_cards()
	if auto_pick and first and (_selected==null or not _items[_selected].visible):
		picked.emit(first)
	scroll_vertical=0
	_keep_visible.call_deferred()
