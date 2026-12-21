## 热区始终固定。票面、印刷、徽记、双行字和票根相互独立。
class_name ModePortal
extends Button

const S = preload("res://ui/sky_theme.gd")
const EMBLEMS = preload("res://assets/sky/menu/theme_seal.png")
const PAPER := Color("#fae9c9")
const INK := Color("#10232a")
const VERMILION := Color("#bb361e")
var active := false:
	set(value):
		if active == value: return
		active = value
		if is_node_ready(): _refresh()

var _shadow := Control.new()
var _ticket := Control.new()
var _print := Control.new()
var _stamp := TextureRect.new()
var _stub := Control.new()
var _heading: Label
var _summary: Label
var _lift := 0.0
var _ink := INK

func configure(index: int, caption: String, description: String) -> void:
	_stamp.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	focus_mode = FOCUS_NONE if OS.has_feature("mobile") else FOCUS_ALL
	accessibility_name = caption
	accessibility_description = description
	for key in ["normal","hover","pressed","focus","hover_pressed","disabled"]:
		add_theme_stylebox_override(key,StyleBoxEmpty.new())
	_shadow.name = "Shadow"
	_ticket.name = "Ticket"
	_print.name = "Letterpress"
	_stamp.name = "Emblem"
	_stub.name = "Stub"
	for layer in [_shadow,_ticket,_print,_stamp,_stub]:
		layer.mouse_filter = MOUSE_FILTER_IGNORE
		if layer in [_ticket,_shadow]:
			add_child(layer)
		else:
			_ticket.add_child(layer)
	_shadow.draw.connect(_draw_shadow)
	_ticket.draw.connect(_draw_paper)
	_print.draw.connect(_draw_ink)
	_stub.draw.connect(_draw_stub)
	var crest := AtlasTexture.new()
	crest.atlas = EMBLEMS
	crest.region = Rect2(168*index,0,144,136)
	crest.filter_clip = true
	_stamp.texture = crest
	_stamp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_stamp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_heading = S.label(_ticket,caption,24,INK,900)
	_heading.name = "Heading"
	_heading.add_theme_font_override("font",S.font(900))
	_summary = S.label(_ticket,description,13,INK,550)
	_summary.name = "Description"
	active = index==0
	_lift = float(active)
	resized.connect(_layout)
	button_down.connect(_refresh)
	button_up.connect(_refresh)
	focus_entered.connect(_refresh)
	focus_exited.connect(_refresh)
	_refresh()

func _layout() -> void:
	for layer in [_shadow,_ticket,_print]:
		layer.size = size
	var w := size.x
	var h := size.y
	var icon := minf(w*.255,h*.78)
	S.place(_stamp,w*.185-icon*.5,(h-icon)*.5,icon,icon)
	S.place(_heading,w*.36,h*.115,w*.51,h*.45)
	S.place(_summary,w*.36,h*.545,w*.51,h*.31)
	S.place(_stub,w*.876,0,w*.124,h)
	_refresh()

func _has_point(point: Vector2) -> bool:
	# 保留整块静态热区，也接受上浮后露出的票面上沿。
	return Rect2(0,-7,size.x,size.y+7).has_point(point)

func _refresh() -> void:
	_ink = Color("#fff3d6") if active else INK
	_stamp.self_modulate = _ink
	_heading.add_theme_color_override("font_color",_ink)
	_summary.add_theme_color_override("font_color",_ink)
	for layer in [_shadow,_ticket,_print,_stub]:
		layer.queue_redraw()
	set_process(true)

func _process(delta: float) -> void:
	var held := button_pressed
	var target := .18 if held else float(active)
	_lift = target if SettingsManager.reduced_fx else move_toward(_lift,target,delta*8.0)
	_ticket.position.y = 0.0 if SettingsManager.reduced_fx else -7.0*_lift
	_stub.position.x = size.x*.876 + (0.0 if SettingsManager.reduced_fx else 3.0*_lift)
	if is_equal_approx(_lift,target):
		set_process(false)

func _corners(padding: float, cut: float) -> PackedVector2Array:
	var a := padding
	var b := size.x-padding
	var c := size.y-padding
	return PackedVector2Array([Vector2(a+10+cut,a),Vector2(b-cut,a),Vector2(b,a+cut),
		Vector2(b-10,c-cut),Vector2(b-10-cut,c),Vector2(a+cut,c),Vector2(a,c-cut),Vector2(a+10,a+cut)])

func _draw_shadow() -> void:
	_shadow.draw_colored_polygon(_corners(0,6),Color("#091820"))

func _draw_paper() -> void:
	var fill := VERMILION if active else PAPER
	_ticket.draw_colored_polygon(_corners(0,6),INK)
	_ticket.draw_colored_polygon(_corners(2.5,6),fill.darkened(.16) if button_pressed else fill)

func _draw_ink() -> void:
	var line := _corners(7,2)
	line.append(line[0])
	_print.draw_polyline(line,Color(_ink,.82),1.05,true)
	for i in 16:
		var x := 11.0+4*i
		_print.draw_line(Vector2(x, size.y-9),Vector2(x+26,9),Color(_ink,.105),.8,true)
	if active and has_focus() and not OS.has_feature("mobile"):
		_print.draw_line(Vector2(size.x*.325,3),Vector2(size.x*.78,3),Color("#ffd07e"),2.6,true)

func _draw_stub() -> void:
	var h := size.y
	for i in range(8,int(h-9),6):
		var p := Vector2(4-i*.122,i)
		_stub.draw_line(p,p+Vector2(-.34,3),Color(_ink,.7),1.1,true)
	var c := Vector2(_stub.size.x*.39,h*.5)
	if active:
		_stub.draw_colored_polygon(PackedVector2Array([c+Vector2(-4,-7),c+Vector2(5,0),c+Vector2(-4,7)]),_ink)
	else:
		for n in [-1,0,1]:
			_stub.draw_line(c+Vector2(-3,n*4),c+Vector2(3,n*4),Color(_ink,.68),1.5,true)
