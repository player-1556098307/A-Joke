## 模式入口保持完整热区，绘制的光带在场景上渐隐。
class_name ModePortal
extends Button

const S = preload("res://ui/sky_theme.gd")
var title := ""
var summary := ""
var emblem: AtlasTexture
var active := false
var _charge := 0.0
var _phase := 0.0

func configure(index: int, caption: String, description: String) -> void:
	title=caption
	summary=description
	emblem=S.seal(index)
	texture_filter=TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_default_cursor_shape=CURSOR_POINTING_HAND
	focus_mode = FOCUS_NONE if OS.has_feature("mobile") else FOCUS_ALL
	accessibility_name = title
	for key in ["normal","hover","pressed","focus","hover_pressed"]:
		add_theme_stylebox_override(key,StyleBoxEmpty.new())
	active=index==0
	_charge=float(active)

func _process(delta: float) -> void:
	var target := float(active)
	var old := _charge
	_charge = lerpf(_charge,target,1.0-exp(-delta*15.0))
	if absf(_charge-target)<.003 or SettingsManager.reduced_fx: _charge=target
	var prev := int(_phase*30)
	_phase += delta
	if old!=_charge or (active and not SettingsManager.reduced_fx and prev!=int(_phase*30)):
		queue_redraw()

func _draw() -> void:
	if not emblem or size.x<20: return
	var w := size.x
	var y := size.y*.5
	var a := _charge
	var offset := a*8.0 if not SettingsManager.reduced_fx else 0.0
	var lift := 1.5 if button_pressed else 0.0
	draw_set_transform(Vector2(offset,lift))
	var bar := PackedVector2Array([Vector2(30,y-26),Vector2(w-43,y-26),Vector2(w-4,y),Vector2(w-43,y+26),Vector2(30,y+26)])
	var front := Color("#193c6999").lerp(Color("#ffecba"),a)
	var back := Color("#14396128").lerp(Color("#efb95cce"),a)
	if button_pressed: front=front.darkened(.15)
	draw_polygon(bar,PackedColorArray([front,back,Color(back,0),back,front]))
	for edge in [-1,1]:
		var start := Vector2(45,y+edge*26)
		var end := Vector2(w-42,start.y)
		var line := PackedVector2Array([start,start.lerp(end,.48),end,Vector2(w-11,y+edge*5)])
		draw_polyline_colors(line,PackedColorArray([Color(S.GOLD,.32+.64*a),Color(S.IVORY,.23+a*.71),Color(S.GOLD,.12+a*.76),Color(S.GOLD,0)]),1.15,true)
	var center := Vector2(30,y)
	var r := 25.0+a*4
	draw_circle(center,r+3,Color("#05132ae0"),true,-1,true)
	draw_circle(center,r+2,Color(S.GOLD,.5),false,1.15,true)
	draw_texture_rect(emblem,Rect2(center-Vector2.ONE*r,Vector2.ONE*r*2),false)
	var title_color := S.IVORY.lerp(Color("#132948"),a)
	var small_color := Color("#c0d6eb").lerp(Color("#45361e"),a)
	draw_string(S.font(800,true),Vector2(73,y+2),title,HORIZONTAL_ALIGNMENT_LEFT,w-127,22,title_color)
	draw_string(S.font(550),Vector2(74,y+19),summary,HORIZONTAL_ALIGNMENT_LEFT,w-116,12,small_color)
	var next:=Vector2(w-55+a*5,y)
	var line_color:=S.GOLD.lerp(S.INK,a)
	draw_polyline(PackedVector2Array([next+Vector2(-4,-5),next+Vector2(1,0),next+Vector2(-4,5)]),line_color,1.7,true)
	if a>.05:
		var angle := _phase*.65 if not SettingsManager.reduced_fx else 0.0
		for i in 2:
			var theta := angle+PI*i
			draw_arc(center,r+5,theta,theta+1.45,24,Color(S.GOLD,a),1.15,true)
			S.compass(self,center+Vector2.from_angle(theta)*(r+5),3.7,Color(S.IVORY,a))
		if not SettingsManager.reduced_fx:
			var k:=fmod(_phase*.45,1.0)
			var x:=62+k*(w-114)
			var shine:=Color(1,1,.96,.42*a*pow(sin(k*PI),3))
			draw_polygon(PackedVector2Array([Vector2(x,y-25),Vector2(x+17,y-25),Vector2(x-1,y+25),Vector2(x-18,y+25)]),
				PackedColorArray([shine,Color(shine,0),Color(shine,0),Color(shine,0)]))
	draw_set_transform(Vector2.ZERO)
