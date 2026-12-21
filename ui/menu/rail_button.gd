## 主菜单系统按钮和设置页的封面主题选择。
extends Button

const S = preload("res://ui/sky_theme.gd")
const NAMES = preload("res://assets/sky/interface/fonts/AJOKE-Menu.ttf")
const PAPER := Color("#ffedcd")
const GOLD := Color("#ffd083")
const TINTS := [Color("#ffaca6"),Color("#81e7d7"),Color("#ff9f62"),Color("#d2b9ff")]
enum Icon { SKY, TIDE, SUN, DOOR, GEAR, QUIT }
var _kind: int
var _caption: String
var _theme: bool

func configure(kind: int, caption: String) -> void:
	_kind = kind
	_caption = caption
	_theme = kind < Icon.GEAR
	toggle_mode = _theme
	accessibility_name = caption
	focus_mode = FOCUS_NONE if OS.has_feature("mobile") else FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for key in ["normal","hover","pressed","focus","hover_pressed","disabled"]:
		add_theme_stylebox_override(key,StyleBoxEmpty.new())

func _draw() -> void:
	var selected := _theme and button_pressed
	var over := is_hovered() or has_focus()
	var ink := GOLD if selected or over else PAPER
	var tint := (TINTS[_kind] as Color) if _theme else (Color("#ff9278") if _kind==Icon.QUIT else GOLD)
	var y := size.y*.5
	var w := size.x
	var half := 22 if _theme else 15
	var border := PackedVector2Array([Vector2(9,y-half),Vector2(w-3,y-half),Vector2(w-9,y+half),Vector2(3,y+half),Vector2(9,y-half)])
	if over or selected or not _theme:
		draw_colored_polygon(border.slice(0,4),Color(tint,.19 if over else (.115 if selected else .045)))
		draw_polyline(border,Color(tint,.97 if over else (.52 if selected else .36)),1.0,true)
	if selected:
		draw_line(Vector2(11,y+half),Vector2(w-10,y+half),tint,2.0,true)
	if has_focus():
		draw_circle(Vector2(6,y),2.35,GOLD,true,-1,true)
	var offset := 1.5 if get_draw_mode()==DRAW_PRESSED and not selected else 0.0
	var font: Font = NAMES if _theme else S.font(700)
	var px := 16 if _theme else 15
	var label_width := font.get_string_size(_caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var left := (w-label_width-27)*.5
	draw_set_transform(Vector2(left+10,y+offset))
	_glyph(tint if _theme or over else ink)
	draw_set_transform(Vector2.ZERO)
	draw_string(font,Vector2(left+27,y+5+offset),_caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func _glyph(ink: Color) -> void:
	match _kind:
		Icon.SKY:
			draw_arc(Vector2(0,1),7.8,0,TAU,32,ink,1.4,true)
			draw_line(Vector2(-11,5),Vector2(11,-3),ink,1.8,true)
			S.compass(self,Vector2(7,-7),3.6,ink)
		Icon.TIDE:
			draw_arc(Vector2(0,0),7.5,PI,TAU,20,ink,1.6,true)
			draw_line(Vector2(-8,0),Vector2(8,0),ink,1.6,true)
			for i in [-1,0,1]:
				var p := Vector2(i*5,0)
				draw_polyline(PackedVector2Array([p,p+Vector2(1,3),p+Vector2(-1,7),p+Vector2(0,9)]),ink,1.35,true)
		Icon.SUN:
			draw_arc(Vector2.ZERO,5.5,0,TAU,20,ink,1.6,true)
			for n in 8:
				var v := Vector2.from_angle(n*PI*.25)
				draw_line(7.6*v,10.0*v,ink,1.55,true)
		Icon.DOOR:
			draw_rect(Rect2(-5,-9,11,16),ink,false,1.45,true)
			draw_colored_polygon(PackedVector2Array([Vector2(-6,-9),Vector2(1,-5),Vector2(1,9),Vector2(-6,7)]),ink)
			draw_line(Vector2(-9,9),Vector2(9,9),ink,1.4,true)
		Icon.GEAR:
			draw_circle(Vector2.ZERO,6.6,ink,false,2.6,true)
			draw_circle(Vector2.ZERO,2.6,ink,true,-1,true)
			for n in 8:
				var v := Vector2.from_angle(n*PI*.25)
				draw_line(v*7,v*9.8,ink,2.7,true)
		Icon.QUIT:
			draw_arc(Vector2.ZERO,7.7,-1.03,PI+1.03,30,ink,2.1,true)
			draw_line(Vector2(0,-10),Vector2(0,1),ink,2.25,true)
