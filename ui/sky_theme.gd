## 2D 界面共享色彩、字号和触控尺寸。所有布局都使用逻辑像素。
class_name SkyTheme
extends RefCounted

const INK := Color("#122440")
const NIGHT := Color("#0b1730")
const PANEL := Color("#122646f5")
const LINE := Color("#455f7d")
const IVORY := Color("#fff8e9")
const GOLD := Color("#f4ce86")
const MIST := Color("#b8cbe4")
const JADE := Color("#7ce7d8")
const RUBY := Color("#ff9f92")

const Plate = preload("res://ui/star_style.gd")
const SANS = preload("res://assets/sky/interface/fonts/A-Joke-Sans.ttf")
const SERIF = preload("res://assets/sky/interface/fonts/A-Joke-Serif.ttf")
const SEALS = preload("res://assets/sky/interface/celestial_seals.png")
static var _fonts := {}
static var _styles := {}

static func font(weight := 500, serif := false) -> Font:
	var key := weight + (1000 if serif else 0)
	if not _fonts.has(key):
		var f := FontVariation.new()
		f.base_font = SERIF if serif else SANS
		f.variation_opentype = {0x77676874:float(weight)}
		f.spacing_top = -1
		f.spacing_bottom = -1
		_fonts[key] = f
	return _fonts[key]

static func seal(index: int) -> AtlasTexture:
	var icon := AtlasTexture.new()
	icon.atlas = SEALS
	var scale := SEALS.get_width() / 1254.0
	icon.region = Rect2((12+(index%2)*618)*scale,(index/2)*602*scale,607*scale,601*scale)
	icon.filter_clip = true
	return icon

static func plate(kind: int, active := false, hover := false, down := false, dim := false) -> StyleBox:
	var key := kind*16+8*int(active)+4*int(hover)+2*int(down)+int(dim)
	if not _styles.has(key):
		_styles[key] = Plate.new(kind,active,hover,down,dim)
	return _styles[key]

static func frame(parent: Node, outlined := false) -> Panel:
	var surface := Panel.new()
	surface.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.add_theme_stylebox_override("panel",plate(Plate.Kind.FRAME if outlined else Plate.Kind.COVER))
	parent.add_child(surface)
	return surface

static func inset(kind: int, padding: int) -> StyleBox:
	var box := Plate.new(kind)
	box.set_content_margin_all(padding)
	return box

## 在菜单、设置和选人场景内补足缺少的手柄映射，不覆盖项目已有的绑定。
static func menu_gamepad(owner: Control) -> void:
	var added := {}
	for action in ["ui_accept","ui_cancel"]:
		var event := InputEventJoypadButton.new()
		event.device = -1
		event.button_index = JOY_BUTTON_A if action=="ui_accept" else JOY_BUTTON_B
		if not InputMap.action_has_event(action,event):
			InputMap.action_add_event(action,event)
			added[action] = event
	owner.tree_exiting.connect(func():
		for action in added:
			InputMap.action_erase_event(action,added[action])
	,CONNECT_ONE_SHOT)

static func safe_area(view: Vector2) -> Rect2:
	if not OS.has_feature("mobile"):
		return Rect2(Vector2.ZERO, view)
	var safe := DisplayServer.get_display_safe_area()
	var window := Vector2(DisplayServer.window_get_size())
	if not safe.has_area() or window.x <= 0 or window.y <= 0:
		return Rect2(Vector2.ZERO, view)
	var scale := view / window
	return Rect2(Vector2(safe.position) * scale, Vector2(safe.size) * scale).intersection(Rect2(Vector2.ZERO,view))

static func place(c: Control, x: float, y: float, w: float, h: float) -> void:
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.position = Vector2(x,y).round()
	c.size = Vector2(w,h).round()

static func flat(bg: Color, edge := Color.TRANSPARENT, width := 0, radius := 8) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	return style

static func panel(parent: Node, bg := PANEL, edge := LINE, radius := 10) -> Panel:
	var p := Panel.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel",flat(bg,edge,1,radius))
	parent.add_child(p)
	return p

static func label(parent: Node, text: String, points := 15, color := IVORY, weight := 500, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.clip_text = true
	l.add_theme_font_override("font",font(weight,points>=18 and weight>=650))
	l.add_theme_font_size_override("font_size",points)
	l.add_theme_color_override("font_color",color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

static func wrapped_label(parent: Node, text: String, points: int, color: Color, weight := 500) -> Label:
	var line := label(parent,text,points,color,weight)
	line.clip_text = false
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return line

static func style_button(b: Button, primary := false, points := 15, radius := 7) -> void:
	var style := Plate.Kind.GOLD if primary else Plate.Kind.GLASS
	if b.text in ["+","−","–","-"]:
		style = Plate.Kind.ROUND
	elif radius>=17 and b.text.length()<=3 and b.name!="AutoMode":
		style = Plate.Kind.ROUND
	elif b.text in ["返回","← 返回","关闭","取消","重新选择","返回选人","取消瞄准","离开","跳过","跳过投影","跳过本段","放弃反击","主菜单","返回主菜单","撤回上一段"]:
		style = Plate.Kind.LINK
	button_surface(b,style,primary,points)

static func button_surface(b: Button, kind: int, active := false, points := 15) -> void:
	b.focus_mode = Control.FOCUS_NONE if OS.has_feature("mobile") else Control.FOCUS_ALL
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font",font(720 if active else 600,points>=16))
	b.add_theme_font_size_override("font_size",points)
	b.add_theme_stylebox_override("normal",plate(kind,active))
	b.add_theme_stylebox_override("hover",plate(kind,active,true))
	b.add_theme_stylebox_override("pressed",plate(kind,active,true,true))
	b.add_theme_stylebox_override("hover_pressed",plate(kind,active,true,true))
	b.add_theme_stylebox_override("focus",plate(Plate.Kind.FOCUS))
	b.add_theme_stylebox_override("disabled",plate(kind,false,false,false,true))
	var ink := INK if kind==Plate.Kind.GOLD else (GOLD if active or kind==Plate.Kind.LINK else IVORY)
	b.add_theme_color_override("font_color",ink)
	for state in ["font_hover_color","font_pressed_color","font_hover_pressed_color"]:
		b.add_theme_color_override(state,INK if kind==Plate.Kind.GOLD else Color("#fff0bd"))
	b.add_theme_color_override("font_disabled_color",Color("#889db6"))
	if not b.has_meta("press_animation"):
		b.set_meta("press_animation",true)
		b.button_down.connect(_press.bind(b,true))
		b.button_up.connect(_press.bind(b,false))

static func clear_button_surface(button: Button) -> void:
	var empty := StyleBoxEmpty.new()
	for key in ["normal","hover","pressed","hover_pressed","disabled","focus"]:
		button.add_theme_stylebox_override(key,empty)

static func custom_caption(b: Button) -> void:
	b.accessibility_name = b.text
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for state in ["font_color","font_focus_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_disabled_color"]:
		b.add_theme_color_override(state,Color.TRANSPARENT)

static func caption(parent: Control, text: String) -> Label:
	var value := label(parent,text,13,IVORY,550)
	var bar := Plate.new(Plate.Kind.CAPTION)
	bar.content_margin_left = 22
	value.add_theme_stylebox_override("normal",bar)
	return value

static func _press(b: Button, down: bool) -> void:
	if SettingsManager.reduced_fx or b.disabled or not b.is_inside_tree(): return
	b.pivot_offset = b.size*.5
	var tw := b.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(b,"scale",Vector2.ONE*(.973 if down else 1.0),.068 if down else .15)

static func tab(b: Button, active: bool, points := 15) -> void:
	button_surface(b,Plate.Kind.TAB,active,points)

static func button(parent: Node, text: String, primary := false, points := 15) -> Button:
	var b := Button.new()
	b.text = text
	style_button(b,primary,points)
	parent.add_child(b)
	return b

static func reveal(node: Control, duration := .20, delay := 0.0) -> void:
	if SettingsManager.reduced_fx or not node.is_inside_tree(): return
	node.modulate.a=.0
	var t:=node.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(node,"modulate:a",1.0,duration).set_delay(delay)

static func input(parent: Control, hint: String, count: int) -> LineEdit:
	var field := LineEdit.new()
	field.max_length = count
	field.placeholder_text = hint
	field.clear_button_enabled = true
	field.add_theme_color_override("font_color",IVORY)
	field.add_theme_color_override("font_placeholder_color",MIST)
	field.add_theme_font_override("font",font(500))
	field.add_theme_font_size_override("font_size",15)
	for key in ["normal","focus"]:
		var box := Plate.new(Plate.Kind.FIELD,false,key=="focus")
		box.set_content_margin_all(7)
		field.add_theme_stylebox_override(key,box)
	parent.add_child(field)
	return field

static func backdrop(parent: Control, path: String, tint := Color.WHITE) -> TextureRect:
	var art := TextureRect.new()
	art.name = "Scenery"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.texture = load(path) as Texture2D
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.modulate = tint
	parent.add_child(art)
	parent.move_child(art,0)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return art

static func scroll_skin(scroll: ScrollContainer) -> void:
	var bar := scroll.get_v_scroll_bar()
	var track := flat(Color("#92afde24"),Color.TRANSPARENT,0,2)
	track.set_content_margin_all(2)
	bar.add_theme_stylebox_override("scroll",track)
	for key in ["grabber","grabber_highlight","grabber_pressed"]:
		var handle := flat(Color("#b1d2ec9c") if key=="grabber" else GOLD,Color.TRANSPARENT,0,2)
		handle.set_content_margin_all(3)
		bar.add_theme_stylebox_override(key,handle)

# 细线从左向右渐隐，标题和正文不再靠堆叠矩形分区。
static func rule(parent: Control, leading := true) -> Control:
	var track := Control.new()
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.custom_minimum_size.y = 6
	track.draw.connect(_draw_rule.bind(track,leading))
	parent.add_child(track)
	return track

static func _draw_rule(track: Control, leading: bool) -> void:
	var left := Vector2(4,track.size.y*.5)
	var id := track.get_canvas_item()
	Plate._line(id,left,Vector2(track.size.x,left.y),Color(GOLD,.72),Color(GOLD,.04))
	if leading: Plate._jewel(id,left,3.6,GOLD)

static func hand(gesture: int) -> AtlasTexture:
	var texture := AtlasTexture.new()
	if gesture in [4,5]:
		texture.atlas = preload("res://assets/sky/interface/eclipse_hands.png")
		var cell := texture.atlas.get_size()/Vector2(2,1)
		texture.region = Rect2(Vector2(cell.x*(gesture-4),0),cell)
		texture.filter_clip = true
		return texture
	texture.atlas = preload("res://assets/sky/gesture_icons.png")
	var w := texture.atlas.get_width() / 3.0
	texture.region = Rect2((gesture - 1)*w, 0, w, texture.atlas.get_height())
	texture.filter_clip = true
	return texture

static func compass(canvas: CanvasItem, pos: Vector2, radius: float, ink: Color, twist := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 16:
		var r := radius * (0.23 if i % 2 else (1.0 if i % 4 == 0 else 0.58))
		pts.append(pos + Vector2.from_angle(twist + i*PI/8)*r)
	canvas.draw_colored_polygon(pts, ink)
	canvas.draw_arc(pos, radius*0.68, 0, TAU, 48, ink, 1.0, true)
