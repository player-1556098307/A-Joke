## 尖塔祝福用独立的赛璐璐卡面。整张牌只有一个点击区，标题和正文随牌移动。
class_name BlessingCard
extends Button

const S = preload("res://ui/sky_theme.gd")
const INK := Color("#111333")
const GILT := Color("#ffca53")
const FROST := Color("#78eaff")
const PAPER := Color("#fff7df")
var art: AtlasTexture
var rare := false
var unique := false
var title := ""
var _desc: Label
var _hover := 0.0
var _motion: Tween

func setup(data: Dictionary, illustration: AtlasTexture) -> void:
	art = illustration
	rare = data.tier=="elite"
	unique = data.get("unique",false)
	title = data.name
	accessibility_name = ("精英祝福 " if rare else "普通祝福 ")+title+" "+str(data.desc)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	focus_mode = FOCUS_NONE if OS.has_feature("mobile") else FOCUS_ALL
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	custom_minimum_size = Vector2(238,300)
	for state in ["normal","hover","pressed","focus","hover_pressed","disabled"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	_desc = S.label(self,data.desc,15,INK,650,HORIZONTAL_ALIGNMENT_CENTER)
	_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc.add_theme_constant_override("line_spacing",2)
	resized.connect(_layout)
	mouse_entered.connect(_highlight)
	mouse_exited.connect(_highlight)
	focus_entered.connect(_highlight)
	focus_exited.connect(_highlight)
	button_down.connect(_highlight)
	button_up.connect(_highlight)
	_layout()

func reveal(index: int, total: int) -> void:
	if SettingsManager.reduced_fx: return
	disabled = true
	modulate.a = 0
	var sequence := create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	sequence.tween_property(self,"modulate:a",1.0,.17).set_delay(index*.05)
	sequence.tween_interval(maxi(0,total-index-1)*.05)
	sequence.tween_callback(set_disabled.bind(false))

func _layout() -> void:
	pivot_offset = size*.5
	S.place(_desc,18,size.y-91,size.x-36,66)

func _highlight() -> void:
	if disabled: return
	if _motion: _motion.kill()
	if SettingsManager.reduced_fx:
		queue_redraw()
		return
	var high := is_hovered() or has_focus()
	var amount := .97 if button_pressed else (1.035 if high else 1.0)
	_motion = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_parallel()
	_motion.tween_property(self,"scale",Vector2.ONE*amount,.09 if button_pressed else .16)
	_motion.tween_method(_light,_hover,1.0 if high else 0.0,.16)

func _light(value: float) -> void:
	_hover = value
	queue_redraw()

func _shape(points: PackedVector2Array, fill: Color, width := 0.0, ink := INK) -> void:
	draw_colored_polygon(points,fill)
	if width>0:
		points.append(points[0])
		draw_polyline(points,ink,width,true)

func _draw() -> void:
	if not art or size.y<200: return
	var w := size.x
	var h := size.y
	var mid := w*.5
	var y := h-115
	var light := GILT if rare else FROST
	var dark := Color("#a24828") if rare else Color("#2072a7")
	var fabric := Color("#662045") if rare else Color("#153676")
	var trim := Color("#ffe9a4") if rare else Color("#e0fcff")
	var edge := 19 if rare else 12
	var box := Rect2(3,3,w-6,h-6)
	# 墨线、背光面和受光面的色块保持清晰边界。
	_shape(StarStyle._cut(Rect2(box.position+Vector2(3,7),box.size),edge),Color("#080520b8"))
	_shape(StarStyle._cut(box,edge),dark,3.5)
	_shape(StarStyle._cut(Rect2(4,4,w-10,h-13),edge-1),light)
	_shape(StarStyle._cut(Rect2(9,9,w-18,h-19),edge-4),PAPER if rare else Color("#eefaff"),2)
	draw_line(Vector2(edge+5,5),Vector2(w-edge-5,5),trim,2.5,true)
	draw_line(Vector2(5,edge+5),Vector2(5,y),trim,2,true)
	# 原画按图集格子裁切，不将邻格像素带入卡面。
	var field := Rect2(10,10,w-20,y-6)
	var pts := StarStyle._cut(field,edge-5)
	var uv := PackedVector2Array()
	var factor := minf(art.region.size.x/field.size.x,art.region.size.y/field.size.y)*(1-.028*_hover)
	for p in pts:
		uv.append((art.region.get_center()+(p-field.get_center())*factor)/art.atlas.get_size())
	draw_colored_polygon(pts,Color.WHITE,uv,art.atlas)
	# 披带折面、阶级角标，精英牌额外带有双翼。
	var banner := PackedVector2Array([Vector2(0,13),Vector2(110,13),Vector2(94,40),Vector2(0,40)])
	_shape(banner,fabric,2)
	_shape(PackedVector2Array([Vector2(0,40),Vector2(10,40),Vector2(10,49)]),dark,1.6)
	draw_line(Vector2(1,14),Vector2(108,14),light,2)
	_gem(Vector2(16,26),7,light)
	draw_string(S.font(780),Vector2(29,32),"精英祝福" if rare else "普通祝福",HORIZONTAL_ALIGNMENT_LEFT,64,14,S.IVORY)
	if unique:
		var flag := PackedVector2Array([Vector2(w-57,3),Vector2(w-19,3),Vector2(w-19,34),Vector2(w-38,42),Vector2(w-57,34)])
		_shape(flag,light,2)
		draw_string(S.font(760),Vector2(w-57,26),"唯一",HORIZONTAL_ALIGNMENT_CENTER,38,13,INK)
	var plate := StarStyle._cut(Rect2(-3,y-22,w+6,45),10)
	_shape(plate,INK,2)
	_shape(StarStyle._cut(Rect2(-1,y-20,w+2,41),9),fabric,1.7,light)
	_shape(PackedVector2Array([Vector2(3,y+4),Vector2(w*.52,y-18),Vector2(9,y-18),Vector2(3,y-11)]),Color("#ffffff1c"))
	draw_string(S.font(840,true),Vector2(0,y+9),title,HORIZONTAL_ALIGNMENT_CENTER,w,23,S.IVORY)
	for sign_x in [-1,1]:
		var c := Vector2(mid+sign_x*(mid-23),y)
		_gem(c,8,light)
		if rare:
			for k in 2:
				var start := c+Vector2(sign_x*(2+k*2),-18-k*6)
				_shape(PackedVector2Array([start,start+Vector2(15*sign_x,-14-k*3),start+Vector2(sign_x*10,-1)]),trim if k else light,1.65)
		draw_line(Vector2(mid+sign_x*9,h-20),Vector2(mid+sign_x*52,h-20),dark,1.2,true)
	_gem(Vector2(mid,h-20),5,dark)
	if is_hovered() or has_focus() or button_pressed:
		StarStyle._edge(get_canvas_item(),StarStyle._cut(box.grow(1),edge),Color.WHITE,2.5)
		S.compass(self,Vector2(w-7,h-edge-3),10+_hover*3,S.IVORY,_hover*.5)

func _gem(p: Vector2, r: float, tone: Color) -> void:
	var top := p+Vector2.UP*r
	var bottom := p+Vector2.DOWN*r
	var left := p+Vector2.LEFT*r*.7
	var right := p+Vector2.RIGHT*r*.7
	_shape(PackedVector2Array([top,right,bottom,left]),tone,1.3)
	_shape(PackedVector2Array([top,p,left]),Color.WHITE)
	_shape(PackedVector2Array([bottom,p,right]),tone.darkened(.34))
