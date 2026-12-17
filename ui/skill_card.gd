## 行动卡。对角切边保留特写，消耗放在左上角，中文短名始终可见。
class_name SkillCard
extends Button

signal inspected(card: SkillCard)

const S = preload("res://ui/sky_theme.gd")
var art: Texture2D
var caption := ""
var price := ""
var accent := S.GOLD
var _hover := 0.0
var _age := 0.0
var _limited := false
var _charge := false
var _special := false
var _press_time := -1
var _point := Vector2.ZERO
var held := false

func _ready() -> void:
	text = ""
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	custom_minimum_size = Vector2(104,105)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for key in ["normal","pressed","hover","focus","disabled","hover_pressed"]:
		add_theme_stylebox_override(key,StyleBoxEmpty.new())
	visibility_changed.connect(func():
		if is_visible_in_tree():
			_age = 0.0
			_press_time = -1
			held = false
			_hover = 0.0
			queue_redraw())

func set_skill(skill: SkillData, actor: PlayerState, active: bool) -> void:
	art = SkillArt.icon(actor.character,skill,actor.gate_count>=8)
	caption = SkillArt.short_name(skill)
	price = SkillArt.cost(actor,skill)
	disabled = not active
	_limited = skill.is_limited
	_special = skill.energy_cost >= 4 or _limited
	accent = S.RUBY if price.contains("血") else (S.GOLD if _special else Color("#9cdeff"))
	var reason := ActionRules.cost_issue(actor,skill)
	if not active and reason.is_empty():
		reason = "没有合法目标"
	tooltip_text = skill.skill_name + "\n" + SkillArt.description(actor,skill) + ("\n" + reason if reason else "")
	queue_redraw()

func set_charge(actor: PlayerState, gain: int) -> void:
	_charge = true
	caption = "聚气  +%d" % gain if actor.gate_count != 7 else "开启八门"
	art = SkillArt.icon(actor.character,null,actor.gate_count>=7)
	accent = Color("#ffe990")
	tooltip_text = "获得 %d 气" % gain
	if actor.gate_count == 7:
		tooltip_text = "聚气后开启第八门，恢复生命并持续燃烧"
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			held = false
			_press_time = Time.get_ticks_msec()
			_point = event.position
		else:
			_press_time = -1
			if disabled and not held and _point.distance_to(event.position) <= 12:
				inspected.emit(self)
	elif event is InputEventMouseMotion and _point.distance_to(event.position) > 12:
		_press_time = -1

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _press_time >= 0 and Time.get_ticks_msec() - _press_time >= ArenaUnit.HOLD_MS:
		_press_time = -1
		held = true
		inspected.emit(self)
	var step := int(_age*25)
	_age += delta
	var goal := 1.0 if is_hovered() and not disabled else 0.0
	_hover = move_toward(_hover,goal,delta*8.0)
	if _age < .36 or _hover != goal or (not disabled and step != int(_age*25)):
		queue_redraw()

static func _corners(r: Rect2, tilt: float) -> PackedVector2Array:
	var x := r.position.x
	var y := r.position.y
	var w := r.size.x
	var h := r.size.y
	return PackedVector2Array([Vector2(x+tilt+7,y), Vector2(x+w,y),Vector2(x+w-tilt,y+h-8),
		Vector2(x+w-tilt-7,y+h),Vector2(x,y+h),Vector2(x+tilt,y+8)])

func _draw() -> void:
	if size.x < 2:
		return
	var lift := 0.0 if SettingsManager.reduced_fx else (13*pow(1.0-minf(1.0,_age*5),3)-_hover*4.0)
	if button_pressed:
		lift += 4
	var box := Rect2(4,7+lift,size.x-9,90)
	var ink := S.MIST if disabled else accent
	draw_colored_polygon(_corners(box.grow(3),10),Color("#09172bd6"))
	draw_colored_polygon(_corners(box.grow(1.6),10),ink)
	draw_colored_polygon(_corners(box,10),S.INK)
	var bounds := box.grow(-1.5)
	var shape := _corners(bounds,10)
	if art:
		var atlas := art as AtlasTexture
		var texture: Texture2D = atlas.atlas if atlas else art
		var region := atlas.region if atlas else Rect2(Vector2.ZERO,texture.get_size())
		var sq := Vector2.ONE*minf(region.size.x,region.size.y)
		var uv := PackedVector2Array()
		for p in shape:
			var rel := (p-bounds.position)/bounds.size
			uv.append((region.get_center()+(rel-Vector2.ONE*.5)*sq*.99)/texture.get_size())
		var shade := Color("#7c8292") if disabled else Color.WHITE
		draw_colored_polygon(shape,shade,uv,texture)
	else:
		S.compass(self,box.get_center(),26,ink)
	var y := box.end.y-5
	var w := size.x-5
	var plate := PackedVector2Array([Vector2(1,y+10),Vector2(8,y-10),Vector2(w+2,y-10),Vector2(w-4,y+10)])
	draw_colored_polygon(plate,Color("#f3cf88") if _charge else Color("#0c1932f4"))
	plate.append(plate[0])
	draw_polyline(plate,ink,1.15,true)
	var txt := S.INK if _charge else (S.MIST if disabled else S.IVORY)
	var font_size := clampi(floori((w-6)/maxi(caption.length(),1)),11,14)
	draw_string(S.font(700),Vector2(3,y+5),caption,HORIZONTAL_ALIGNMENT_CENTER,w-5,font_size,txt)
	if not price.is_empty():
		var tag := price.replace(" + ","+")
		var points := 10 if size.x < 80 and tag.length() > 5 else (11 if tag.length() > 5 else 12)
		var span := maxf(33, S.font(700).get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x+12)
		var badge := PackedVector2Array([Vector2(5,2),Vector2(span+5,2),Vector2(span-1,22),Vector2(0,22),Vector2(5,2)])
		draw_set_transform(Vector2(0,lift))
		draw_colored_polygon(badge,Color("#0b1c36f7"))
		draw_polyline(badge,ink,1.3,true)
		draw_string(S.font(700),Vector2(3,16),tag,HORIZONTAL_ALIGNMENT_CENTER,span-2,points,ink)
		draw_set_transform(Vector2.ZERO)
	if _limited:
		var corner := Vector2(box.end.x-9,box.position.y+7)
		draw_circle(corner,10,S.NIGHT,true,-1,true)
		draw_circle(corner,9,S.GOLD,false,1.2,true)
		draw_string(S.font(700),corner+Vector2(-8,4),"限",HORIZONTAL_ALIGNMENT_CENTER,16,11,S.GOLD)
	if not disabled:
		var p := Vector2(box.end.x-4,box.position.y+4)
		if (_special and not _limited) or _charge:
			S.compass(self,p,7+sin(_age*3),S.GOLD,_age*.3)
		if _hover > 0:
			draw_line(box.position+Vector2(24,0),box.position+Vector2(box.size.x,0),Color(1,1,1,_hover),2.3,true)
