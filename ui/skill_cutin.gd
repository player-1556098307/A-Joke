## 技能演出使用指令卡的同一格原画。只覆盖战场的一侧，避开命中位置。
class_name SkillCutin
extends Control

const S = preload("res://ui/sky_theme.gd")
var art: AtlasTexture
var caption := ""
var caster := ""
var ink: Color
var elapsed := 0.0
var from_right := false
var _base := 0.0

func _init(texture: AtlasTexture, headline: String, actor: String, tint: Color, side_right: bool) -> void:
	art = texture
	caption = headline
	caster = actor
	ink = tint
	from_right = side_right
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	z_index = 7

func _ready() -> void:
	var field: Control = get_parent()
	size = Vector2(minf(386,field.size.x*0.425),108)
	scale = Vector2.ONE*.86
	var safe := S.safe_area(field.size)
	_base = safe.end.x-size.x*scale.x-34 if from_right else safe.position.x+34
	position.y = safe.position.y+60
	_animate(0.0)

func _process(delta: float) -> void:
	elapsed += delta*SettingsManager.anim_speed
	if elapsed >= 0.96 or SettingsManager.reduced_fx:
		queue_free()
		return
	_animate(elapsed/0.96)

func _animate(t: float) -> void:
	var entry := pow(1.0-minf(t*5.0,1.0),3.0)
	var exit := maxf(0.0,(t-0.78)/0.22)
	position.x = _base + (1 if from_right else -1)*(entry*size.x+exit*exit*size.x*0.58)
	modulate.a = minf(1.0,t*9.0)*(1.0-exit)
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var shape := PackedVector2Array([Vector2(22,6),Vector2(w,0),Vector2(w-29,h-11),Vector2(0,h)])
	draw_colored_polygon(shape,Color("#091731f7"))
	var mask := PackedVector2Array([Vector2(23,8),Vector2(174,5),Vector2(143,h-5),Vector2(2,h-2)])
	var uv := PackedVector2Array()
	for point in mask:
		var local := Vector2(point.x/177.0,0.015+point.y/139.0)
		uv.append((art.region.position+art.region.size*local)/art.atlas.get_size())
	draw_colored_polygon(mask,Color.WHITE,uv,art.atlas)
	draw_line(mask[1],mask[2],ink,3,true)
	draw_line(mask[1]+Vector2(5,3),mask[2]+Vector2(5,-4),S.GOLD,0.9,true)
	var start := Vector2(185,25)
	for i in 10:
		var at := fmod(elapsed*1.5+0.13*i,1.0)
		var pos := Vector2(171+at*(w-200),8+(i*31)%85)
		draw_line(pos,pos+Vector2(18+float(i%3)*10,-2),Color(ink,0.16*sin(PI*at)),1.5,true)
	draw_line(shape[0],shape[1],S.GOLD,1.7,true)
	draw_line(shape[2],shape[3],ink,2.4,true)
	draw_line(Vector2(12,h+4),Vector2(w-75,h-5),S.GOLD,0.9,true)
	draw_line(shape[1],shape[2],S.GOLD,1.0,true)
	draw_string(S.font(700),start+Vector2(0,6),caster,HORIZONTAL_ALIGNMENT_LEFT,w-206,13,S.GOLD)
	var points := clampi(floori((w-201)/maxi(1,caption.length())),15,27)
	draw_string(S.font(850,true),Vector2(175,70),caption,HORIZONTAL_ALIGNMENT_LEFT,w-198,points,S.IVORY)
	draw_line(Vector2(171,82),Vector2(w-60,82),Color(ink,0.84),1.4,true)
	S.compass(self,Vector2(w-42,81),9,ink,elapsed)
