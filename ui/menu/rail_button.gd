## 主菜单的设置和退出按钮。
extends Button

const S = preload("res://ui/sky_theme.gd")
const PAPER := Color("#ffedcd")
const GOLD := Color("#ffd083")
enum Icon { GEAR, QUIT }
var _kind: int
var _caption: String

func configure(kind: int, caption: String) -> void:
	_kind = kind
	_caption = caption
	accessibility_name = caption
	focus_mode = FOCUS_NONE if OS.has_feature("mobile") else FOCUS_ALL
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for key in ["normal","hover","pressed","focus","hover_pressed","disabled"]:
		add_theme_stylebox_override(key,StyleBoxEmpty.new())

func _draw() -> void:
	var over := is_hovered() or has_focus()
	var ink := GOLD if over else PAPER
	var tint := Color("#ff9278") if _kind==Icon.QUIT else GOLD
	var y := size.y*.5
	var w := size.x
	var half := 15
	var border := PackedVector2Array([Vector2(9,y-half),Vector2(w-3,y-half),Vector2(w-9,y+half),Vector2(3,y+half),Vector2(9,y-half)])
	draw_colored_polygon(border.slice(0,4),Color(tint,.19 if over else .045))
	draw_polyline(border,Color(tint,.97 if over else .36),1.0,true)
	if has_focus():
		draw_circle(Vector2(6,y),2.35,GOLD,true,-1,true)
	var offset := 1.5 if get_draw_mode()==DRAW_PRESSED else 0.0
	var font: Font = S.font(700)
	var px := 15
	var label_width := font.get_string_size(_caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var left := (w-label_width-27)*.5
	draw_set_transform(Vector2(left+10,y+offset))
	_glyph(tint if over else ink)
	draw_set_transform(Vector2.ZERO)
	draw_string(font,Vector2(left+27,y+5+offset),_caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

func _glyph(ink: Color) -> void:
	match _kind:
		Icon.GEAR:
			draw_circle(Vector2.ZERO,6.6,ink,false,2.6,true)
			draw_circle(Vector2.ZERO,2.6,ink,true,-1,true)
			for n in 8:
				var v := Vector2.from_angle(n*PI*.25)
				draw_line(v*7,v*9.8,ink,2.7,true)
		Icon.QUIT:
			draw_arc(Vector2.ZERO,7.7,-1.03,PI+1.03,30,ink,2.1,true)
			draw_line(Vector2(0,-10),Vector2(0,1),ink,2.25,true)
