## 经典、联机和尖塔共用角色图鉴。选择以角色资源为准，排序与筛选不改变角色 ID。
class_name SkyRoster
extends ScrollContainer

signal picked(character: CharacterData)
const S = preload("res://ui/sky_theme.gd")
var _grid := GridContainer.new()
var _items := {}
var _selected: CharacterData
var _tracking := false
var _dragged := false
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
	var person: CharacterData
	var selected := false
	var marker := Panel.new()
	var _focus := 0.0
	var _fade: Tween

	func setup(cd: CharacterData) -> void:
		person=cd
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
		marker.draw.connect(_star)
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
		var tw:=create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_fade=tw
		tw.tween_method(_set_focus,_focus,next,.01 if SettingsManager.reduced_fx else .18)

	func _set_focus(value: float) -> void:
		_focus=value
		queue_redraw()

	func select(on: bool) -> void:
		selected=on
		marker.visible=selected
		if selected: S.reveal(marker,.19)
		queue_redraw()

	func _star() -> void:
		# 选中光点落在名字底带，保留头像右上角给角色面部。
		var at := Vector2(marker.size.x-10,marker.size.y-11)
		BattleOrb.jewel(marker,at,4.5,S.GOLD)

	func _draw() -> void:
		if not person or size.x<22: return
		var rect:=Rect2(Vector2.ZERO,size).grow(-2)
		var pts:=StarStyle._cut(rect,7)
		var bright:=selected or has_focus()
		var ink:=S.GOLD if bright else Color("#709abe").lerp(S.JADE,_focus)
		draw_colored_polygon(pts,S.NIGHT)
		if person.portrait:
			var texture:=person.portrait
			var original:=texture.get_size()
			var scale_factor:=maxf(size.x/original.x,(size.y-20)/original.y)
			var source:=original*scale_factor*(1+.045*_focus)
			var uv:=PackedVector2Array()
			for p in pts:
				uv.append((p-Vector2((size.x-source.x)*.5,0))/source)
			var color:=Color.WHITE if bright else Color("#cedae5").lerp(Color.WHITE,_focus)
			draw_colored_polygon(pts,color,uv,texture)
		var lower:=size.y-2
		var veil:=PackedVector2Array([Vector2(2,lower-57),Vector2(size.x-2,lower-57),pts[3],pts[4],pts[5],pts[6]])
		var base:=Color("#06122afc")
		draw_polygon(veil,PackedColorArray([Color(base,0),Color(base,0),base,base,base,base]))
		var fade:=PackedVector2Array([Vector2(2,lower-46),Vector2(size.x-2,lower-46),Vector2(size.x-2,lower-14),Vector2(2,lower-14)])
		draw_polygon(fade,PackedColorArray([Color(base,0),Color(base,0),Color(base,.52),Color(base,.52)]))
		var parts:=person.character_name.replace("）","").split("（")
		var title:=parts[0].get_slice("·",1) if parts[0].length()>=8 and parts[0].contains("·") else parts[0]
		var sub:=parts[1] if parts.size()>1 else " / ".join(person.tags)
		draw_string(S.font(750),Vector2(3,lower-20),title,HORIZONTAL_ALIGNMENT_CENTER,size.x-6,13,S.GOLD if bright else S.IVORY)
		draw_string(S.font(520),Vector2(2,lower-6),sub,HORIZONTAL_ALIGNMENT_CENTER,size.x-4,10,Color("#c4d6e7"))
		var grade:=person.grade if person.grade!="" else "C"
		var rank: Color={"S":S.GOLD,"A":Color("#d2bdff"),"B":Color("#9fd9ff")}.get(grade,S.IVORY)
		var flag:=PackedVector2Array([Vector2(8,3),Vector2(29,3),Vector2(29,23),Vector2(18,29),Vector2(8,23),Vector2(8,3)])
		draw_colored_polygon(flag,Color("#06142bf4"))
		draw_polyline(flag,rank,1,true)
		draw_string(S.font(800,true),Vector2(8,20),grade,HORIZONTAL_ALIGNMENT_CENTER,21,15,rank)
		pts.append(pts[0])
		draw_polyline(pts,ink,2.3 if bright else 1,true)
		if bright:
			var inner:=StarStyle._cut(rect.grow(-2.6),5.5)
			inner.append(inner[0])
			draw_polyline(inner,Color("#ffffdcce"),.88,true)

func _ready() -> void:
	horizontal_scroll_mode=SCROLL_MODE_DISABLED
	follow_focus=not OS.has_feature("mobile")
	scroll_deadzone=8
	_grid.mouse_filter=MOUSE_FILTER_PASS
	_grid.size_flags_horizontal=SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation",7)
	_grid.add_theme_constant_override("v_separation",8)
	add_child(_grid)
	S.scroll_skin(self)
	# 等 ScrollContainer 完成本轮排序，避免切换列数时沿用上一轮滚动上限。
	resized.connect(_resize_cards,CONNECT_DEFERRED)
	get_v_scroll_bar().changed.connect(_keep_visible,CONNECT_DEFERRED)

func populate(roster: Array[CharacterData]) -> void:
	for cd in roster:
		var b:=PortraitTile.new()
		b.setup(cd)
		b.button_down.connect(_start_drag)
		b.button_up.connect(_end_drag)
		b.pressed.connect(_activate.bind(cd))
		_grid.add_child(b)
		_items[cd]=b
	_resize_cards()

# 按下必须命中真实卡片，浮窗和滚动条不会启动拖动。触屏沿用与轻点一致的鼠标事件流。
func _start_drag() -> void:
	if _glide: _glide.kill()
	_tracking = true
	_dragged = false
	_velocity = 0.0
	_previous_ms = Time.get_ticks_msec()
	_previous_y = _press_y
	_initial_scroll = scroll_vertical

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		_press_y = event.position.y
	if not _tracking or not event is InputEventMouseMotion: return
	if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_tracking = false
		return
	var y: float = event.position.y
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
	_tracking = false
	if not _dragged or absf(_velocity)<120 or Time.get_ticks_msec()-_previous_ms>90: return
	var bar := get_v_scroll_bar()
	var y := clampf(scroll_vertical+_velocity*.12,0,maxf(0,bar.max_value-bar.page))
	_glide = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_glide.tween_property(self,"scroll_vertical",roundi(y),.24)

func _activate(cd: CharacterData) -> void:
	if not _dragged: picked.emit(cd)

func _resize_cards() -> void:
	var available:=size.x-10
	_grid.columns=clampi(int((available+7)/100),2,6)
	var h:=clampf((available+7)/_grid.columns+15,113,146)
	for b in _items.values():
		b.custom_minimum_size=Vector2(0,roundf(h))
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
	for cd in _items:
		var b: Button=_items[cd]
		var level: String=cd.grade if cd.grade!="" else "C"
		b.visible=cd in pool and (grade=="" or grade==level)
		if b.visible and not first: first=cd
	if auto_pick and first and (_selected==null or not _items[_selected].visible):
		picked.emit(first)
	scroll_vertical=0
