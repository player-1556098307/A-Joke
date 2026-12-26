## 原生选人共用封面舞台、主题点缀和等级筛选。
extends RefCounted

const S = preload("res://ui/sky_theme.gd")
const Print = preload("res://ui/menu/settings_style.gd")
const Stage = preload("res://ui/menu/selection_stage.gd")
const INK := Color("#111b28")
const WHITE := Color("#fffaf3")
const SOFT := Color("#e2e6ec")

static func accent() -> Color:
	return Stage.ACCENTS[SettingsManager.menu_theme]

static func pigment() -> Color:
	return Stage.PIGMENTS[SettingsManager.menu_theme]

static func backdrop(parent: Control) -> Stage:
	var stage := Stage.new()
	parent.add_child(stage)
	return stage

static func title(parent: Control, text: String, px := 30) -> Label:
	var label := S.label(parent,text,px,WHITE,900)
	var font := S.font(900).duplicate() as FontVariation
	font.variation_transform = Transform2D(Vector2.RIGHT,Vector2(.12,1),Vector2.ZERO)
	font.spacing_glyph = 1
	label.add_theme_font_override("font",font)
	label.add_theme_color_override("font_shadow_color",Color("#071f29"))
	label.add_theme_constant_override("shadow_offset_x",2)
	label.add_theme_constant_override("shadow_offset_y",3)
	return label

static func field(parent: Control) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	parent.add_child(panel)
	return panel

# 按下只改变印刷层，按钮热区始终不动。
static func button(parent: Control, text: String, paint: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.focus_mode = Control.FOCUS_NONE if OS.has_feature("mobile") else Control.FOCUS_ALL
	b.custom_minimum_size.y = 44
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_override("font",S.font(700))
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	S.clear_button_surface(b)
	S.custom_caption(b)
	b.draw.connect(paint.bind(b))
	parent.add_child(b)
	return b

static func grade_bar(box: HBoxContainer, grades: Array, change: Callable) -> void:
	box.add_theme_constant_override("separation",2)
	var group := ButtonGroup.new()
	for g in grades:
		var b := button(box,"全部" if g=="" else g+" 级",_grade)
		b.toggle_mode = true
		b.button_group = group
		b.pressed.connect(change.bind(g))

static func grade_filter(box: HBoxContainer, grades: Array, current: String, pool: Array[CharacterData]) -> void:
	for i in grades.size():
		var b: Button = box.get_child(i)
		var grade: String = grades[i]
		b.disabled = grade!="" and not pool.any(func(cd): return (cd.grade if cd.grade!="" else "C")==grade)
		b.button_pressed = grade==current
	sync_focus(box.get_children(),box.get_child(0))

# Godot 的禁用按钮仍可接收方向焦点。先恢复整组可用项，再将失效焦点交给邻居。
static func sync_focus(buttons: Array, fallback: Control) -> void:
	if OS.has_feature("mobile"): return
	var lost := false
	for b in buttons:
		if b.disabled and b.has_focus(): lost = true
		b.focus_mode = Control.FOCUS_NONE if b.disabled else Control.FOCUS_ALL
	if lost: fallback.grab_focus()

static func slant(rect: Rect2, shift := 6.0) -> PackedVector2Array:
	var a := rect.position
	var b := rect.end
	return PackedVector2Array([Vector2(a.x+shift,a.y),Vector2(b.x,a.y),Vector2(b.x-shift,b.y),Vector2(a.x,b.y)])

static func flag(canvas: Control, rect: Rect2, color: Color, shift := 8.0) -> void:
	var face := slant(rect,shift)
	canvas.draw_colored_polygon(Transform2D(0,Vector2(-2,4))*face,INK)
	canvas.draw_colored_polygon(face,color)

static func _grade(b: Button) -> void:
	var w := b.size.x
	var y := b.size.y*.5
	var active := b.button_pressed
	var hot := (b.is_hovered() or b.has_focus()) and not b.disabled
	var ink := INK if active else Color(WHITE,.38 if b.disabled else .92)
	var face := slant(Rect2(2,6,w-4,2*y-12))
	if active or hot:
		b.draw_colored_polygon(face,accent() if active else Color(WHITE,.18))
	else:
		b.draw_line(Vector2(2,2*y-6),Vector2(w-4,2*y-6),Color(WHITE,.28))
	if b.has_focus(): StarStyle._edge(b.get_canvas_item(),face,WHITE,1.5)
	b.draw_string(S.font(800 if active else 650),Vector2(0,y+5),b.text,HORIZONTAL_ALIGNMENT_CENTER,w,16,ink)

static func link(b: Button, icon: int) -> void:
	var hot := b.is_hovered() or b.has_focus()
	var ink := accent() if hot else WHITE
	var frame := slant(Rect2(1,4,b.size.x-2,b.size.y-8),5)
	if hot or b.button_pressed: b.draw_colored_polygon(frame,Color(ink,.26 if b.button_pressed else .12))
	if b.has_focus(): StarStyle._edge(b.get_canvas_item(),frame,ink,1.5)
	var y := b.size.y*.5
	if b.button_pressed: y+=2
	var x := (b.size.x-15*b.text.length()-23)*.5
	Print.glyph(b,icon,Vector2(x+9,y),17,accent())
	b.draw_string(S.font(700),Vector2(x+23,y+5),b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,15,ink)

static func scroll_skin(scroll: ScrollContainer) -> void:
	var bar := scroll.get_v_scroll_bar()
	var rail := S.flat(Color(WHITE,.11),Color.TRANSPARENT,0,0)
	rail.set_content_margin_all(3)
	bar.add_theme_stylebox_override("scroll",rail)
	for key in ["grabber","grabber_highlight","grabber_pressed"]:
		var grip := S.flat(Color(WHITE,.62 if key=="grabber" else .92),Color.TRANSPARENT,0,0)
		grip.set_content_margin_all(4)
		bar.add_theme_stylebox_override(key,grip)
