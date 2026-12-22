## 设置页的票纸、目录和控件绘制。交互仍由原生 Button、HSlider 处理。
extends RefCounted

const S = preload("res://ui/sky_theme.gd")
const EMBLEMS = preload("res://assets/sky/interface/settings_glyphs.svg")
const NAMES = preload("res://assets/sky/interface/fonts/AJOKE-Menu.ttf")
const INK := Color("#10232a")
const PAPER := Color("#fae9c9")
const RED := Color("#bc361e")
const ACCENT := Color("#ad301e")
const RULE := Color("#5836147d")
const PAD := 29
const HEADER := 68
enum Icon { AUDIO, PLAYBACK, NETWORK, COVER, MUSIC, EFFECTS, AMBIENCE, VOICE, BACK, RESET, PLAY, CHECK }

static func glyph(c: Control, icon: int, center: Vector2, side: int, ink: Color) -> void:
	var r := Rect2(center-Vector2.ONE*side*.5,Vector2.ONE*side)
	c.draw_texture_rect_region(EMBLEMS,r,Rect2(icon*72,0,72,72),ink)

static func paper(c: Control) -> void:
	var w := c.size.x
	var h := c.size.y
	var shape := PackedVector2Array([Vector2(10,0),Vector2(w-10,0),Vector2(w,10)])
	for i in 13:
		shape.append(Vector2(w,HEADER)+Vector2.from_angle(-PI*.5-i*PI/12)*7)
	shape.append(Vector2(w,h))
	shape.append(Vector2(0,h))
	for i in 13:
		shape.append(Vector2(0,HEADER)+Vector2.from_angle(PI*.5-i*PI/12)*7)
	shape.append(Vector2(0,10))
	c.draw_colored_polygon(shape,PAPER)
	c.draw_line(Vector2(PAD,HEADER),Vector2(w-PAD,HEADER),INK,3)
	c.draw_colored_polygon(PackedVector2Array([Vector2(33,21),Vector2(41,21),Vector2(37,47),Vector2(29,47)]),RED)

static func button(parent: Control, title: String, paint: Callable) -> Button:
	var b := S.button(parent,title)
	S.custom_caption(b)
	b.add_theme_font_override("font",S.font(700))
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.custom_minimum_size.y = 44
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for state in ["normal","hover","pressed","hover_pressed","focus","disabled"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	b.draw.connect(paint.bind(b))
	return b

static func tab(b: Button) -> void:
	var w := b.size.x
	var y := b.size.y*.5
	var hot := b.is_hovered() or b.has_focus()
	var selected := b.button_pressed
	var ink := Color("#fff1d8") if selected else PAPER
	if selected:
		b.draw_set_transform(Vector2(0,w*.0175),-.035)
	if selected or hot:
		var face := PackedVector2Array([Vector2(4,0),Vector2(w+4,0),Vector2(w-4,2*y),Vector2(-4,2*y)])
		if selected:
			b.draw_colored_polygon(Transform2D(0,Vector2(0,4))*face,Color("#081b22"))
		b.draw_colored_polygon(face,RED if selected else Color(PAPER,.14))
		var line := PackedVector2Array([Vector2(8,4),Vector2(w-1,4),Vector2(w-8,2*y-4),Vector2(1,2*y-4)])
		StarStyle._edge(b.get_canvas_item(),line,Color(ink,1.0 if hot else .5),1.5 if hot else 1.0)
	else:
		b.draw_line(Vector2(-3,2*y-1),Vector2(w-3,2*y-1),Color(PAPER,.26))
	if selected:
		b.draw_dashed_line(Vector2(w-25,6),Vector2(w-31,2*y-6),ink,1,4)
		b.draw_colored_polygon(PackedVector2Array([Vector2(w-19,y-5),Vector2(w-13,y),Vector2(w-19,y+5)]),ink)
	glyph(b,b.get_index(),Vector2(33,y),24,ink)
	b.draw_string(S.font(800),Vector2(61,y+7),b.text,HORIZONTAL_ALIGNMENT_LEFT,w-90,19,ink)

static func action(b: Button) -> void:
	var back := b.name=="Back"
	var hot := b.is_hovered() or b.has_focus()
	var ink := PAPER if back else INK
	if hot: ink = Color("#ffca84") if back else ACCENT
	var y := b.size.y*.5
	if back:
		var frame := PackedVector2Array([Vector2(6,4),Vector2(90,4),Vector2(84,2*y-4),Vector2(0,2*y-4)])
		b.draw_colored_polygon(frame,Color(INK,.35))
		StarStyle._edge(b.get_canvas_item(),frame,Color(ink,1.0 if hot else .5))
	glyph(b,Icon.BACK if back else Icon.RESET,Vector2(22 if back else 17,y),20,ink)
	b.draw_string(S.font(650),Vector2(40 if back else 35,y+6),b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,17 if back else 15,ink)

static func option(b: Button) -> void:
	var active := b.button_pressed
	var hot := b.is_hovered()
	var ink := PAPER if active else INK
	var rect := Rect2(Vector2.ZERO,b.size)
	if active or hot:
		b.draw_rect(rect,INK if active else Color(INK,.09))
	b.draw_rect(rect.grow(-.75),INK if active or hot else RULE,false,1.5)
	if b.has_focus():
		b.draw_rect(rect.grow(-4),Color("#ffcc80") if active else RED,false,2)
	var font := b.get_theme_font("font")
	var play := not b.toggle_mode and b.text==b.accessibility_name
	var px := 14 if b.text.length()>4 else 16
	var inset := 20 if active or play else 0
	var left := (b.size.x-font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x-inset)*.5
	var y := b.size.y*.5
	if active or play:
		glyph(b,Icon.PLAY if play else Icon.CHECK,Vector2(left+6,y),14,RED if play else ink)
	b.draw_string(font,Vector2(left+inset,y+5.5),b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ink)

static func toggle(b: Button) -> void:
	var on := b.button_pressed
	var ink := ACCENT if on else INK
	var y := b.size.y*.5
	var pts := PackedVector2Array([Vector2(4,y-12),Vector2(57,y-12),Vector2(54,y+12),Vector2(1,y+12)])
	if on: b.draw_colored_polygon(pts,ink)
	StarStyle._edge(b.get_canvas_item(),pts,ink,1.3)
	if b.has_focus() or b.is_hovered(): b.draw_rect(Rect2(0,y-16,59,32),ink,false,1)
	var x := 32 if on else 5
	b.draw_colored_polygon(PackedVector2Array([Vector2(x+2,y-8),Vector2(x+20,y-8),Vector2(x+18,y+8),Vector2(x,y+8)]),PAPER if on else INK)
	b.draw_string(S.font(700),Vector2(68,y+5.5),"开启" if on else "关闭",HORIZONTAL_ALIGNMENT_LEFT,-1,16,ink)

static func ticks(bar: HSlider) -> void:
	var y := bar.size.y*.5
	for i in 21:
		var x := lerpf(1,bar.size.x-1,i/20.0)
		bar.draw_line(Vector2(x,y+9),Vector2(x,y+13),RULE)
	if bar.has_focus(): bar.draw_rect(Rect2(0,1,bar.size.x,bar.size.y-2),ACCENT,false,1.5)
