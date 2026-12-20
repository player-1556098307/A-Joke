## 一个战斗特效实例。沿施法者到目标的轨迹发射，落点在释放时锁定。
class_name ArenaFX
extends Control

const ELEMENTS := {
	"vortex":["昼虎","螺旋丸","螺旋手里剑","飞雷神拔除"],
	"spark":["千鸟","千鸟锐枪","麒麟","须佐能乎·九十九","须佐能乎·螺旋"],
	"bloom":["仙法·木龙覆花海","仙法·花树界降临","木龙之术·豪","木龙之术","木人之术","仙法·树界降诞","仙法·真数千手"],
	"ember":["夜凯","双龙戏珠","夕象","豪火球之术","火遁·豪火球","火遁·豪龙火","伪·螺旋剑","斩魂"],
	"flash":["飞雷神","飞雷神聚","砸钟","明神门","无限剑制"],
	"phase":["日影舞","日晕舞","宇智波流·日晕舞","相位滑剑","怪力","须佐能乎·斩"],
	"nova":["魔法","第七圣典·断罪死","原理血戒·断头台","于彼方点缀的梦之童话"]
}
const COLORS := {"vortex":Color("#57c6ff"),"spark":Color("#9382ff"),"bloom":Color("#35ba71"),
	"ember":Color("#ff4422"),"flash":Color("#ffbf33"),"phase":Color("#31df9f"),"nova":Color("#df71fe")}

static func element(name_: String) -> String:
	for family in ELEMENTS:
		if name_ in ELEMENTS[family]:
			return family
	return "strike"

var start: Vector2
var end: Vector2
var tone: Color
var kind: String
var elapsed := 0.0
var duration := 0.53
var delay := 0.0

func _init(from: Vector2, to: Vector2, color: Color, type: String, offset := 0.0) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 5
	start = from
	end = to
	tone = color
	kind = type
	delay = offset
	if type in ["aura","heal","shield","bell"]:
		duration = 0.76

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _process(delta: float) -> void:
	elapsed += delta*SettingsManager.anim_speed
	if elapsed > delay + duration:
		queue_free()
	else:
		queue_redraw()

func _draw() -> void:
	if elapsed < delay:
		return
	var t := clampf((elapsed - delay) / duration, 0.0, 1.0)
	if kind in ["aura","heal","shield","bell"]:
		_support(t)
		return
	var travel := 0.42 if start.distance_to(end) > 4 else 0.0
	if t < travel:
		var k := t / travel
		var head := start.lerp(end,k) - Vector2(0,sin(k*PI)*25)
		var tail := start.lerp(end,maxf(0,k-0.28))
		_trail(k,head,tail)
		return
	var v := (t-travel)/(1.0-travel)
	var fade := 1.0-v
	_burst(v,fade)
	draw_circle(end,26*fade,Color(tone,0.4*fade),true,-1,true)
	draw_arc(end,9+51*sqrt(v),0,TAU,44,Color(tone,fade),3*fade+0.5,true)
	for i in 9:
		var d := Vector2.from_angle(TAU*i/9.0+0.28)
		var point := end+d*15
		var edge := d.orthogonal()*2.9*fade
		_triangle(point+edge,point-edge,end+d*(34+(i%4)*11+v*29),Color(tone if i%2 else Color.WHITE,fade))
	var slash := Vector2(45,-30)
	draw_line(end-slash*(1-v),end+slash*(0.5+v),Color(tone,fade),8*fade+0.5,true)
	draw_line(end-slash*(1-v),end+slash*(0.5+v),Color(Color.WHITE,fade),3*fade+0.3,true)

func _triangle(a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	# 直接提交三角形，避免细小火花和末帧重合顶点再次参与多边形三角化。
	draw_primitive(PackedVector2Array([a,b,c]),PackedColorArray([color,color,color]),PackedVector2Array())

func _trail(k: float, head: Vector2, tail: Vector2) -> void:
	draw_line(tail,head,Color(tone,0.52),10,true)
	draw_line(tail,head,Color.WHITE,3,true)
	var dir := start.direction_to(end)
	match kind:
		"spark","phase":
			var bolt := PackedVector2Array([start])
			for i in range(1,10):
				bolt.append(start.lerp(head,i/10.0)+dir.orthogonal()*sin(i*76.1+k*18)*12)
			bolt.append(head)
			draw_polyline(bolt,Color(tone,0.85),6,true)
			draw_polyline(bolt,Color.WHITE,1.8,true)
		"ember","bloom":
			for i in 13:
				var f := i/13.0
				var p := head.lerp(tail,f) + dir.orthogonal()*sin(i*1.7+k*8)*f*33
				draw_circle(p,16*(1.0-f),Color(tone,0.65),true,-1,true)
				draw_circle(p,9*(1.0-f),Color("#fff49c") if kind=="ember" else Color("#e5ffa8"),true,-1,true)
		"vortex","nova":
			for i in 5:
				var angle := i*TAU/5+k*9
				draw_arc(head,13+2*i,angle,angle+2,17,tone,5,true)
				draw_arc(head,12+2*i,angle,angle+1.5,17,Color.WHITE,1.8,true)
			draw_circle(head,12,Color("#dcffff"),true,-1,true)
		"flash":
			for p in [start,head]:
				draw_arc(p,28+8*k,0,TAU,36,tone,3,true)
				SkyTheme.compass(self,p,21,Color.WHITE,k*3)
		_:
			draw_circle(head,12,Color(tone,0.4),true,-1,true)
			SkyTheme.compass(self,head,14,Color.WHITE,k*3)

func _burst(t: float, fade: float) -> void:
	if kind == "strike":
		return
	if kind in ["flash","nova","vortex"]:
		for i in 3:
			var angle := TAU*i/3+t*6
			draw_arc(end,26+t*48+i*7,angle,angle+1.7,28,Color(tone,fade),4,true)
		SkyTheme.compass(self,end,45+t*36,Color(Color.WHITE,fade),t)
		return
	for i in 15:
		var angle := i*TAU/15
		var dir := Vector2.from_angle(angle)
		var p := end+dir*(17+sqrt(t)*(30+8*(i%5)))
		if kind == "bloom":
			var edge := dir.orthogonal().rotated(t*4)*4
			var length := edge.orthogonal()*1.9
			draw_colored_polygon(PackedVector2Array([p-length,p+edge,p+length,p-edge]),Color(Color("#ff9dc1") if i%3 else tone,fade))
		elif kind in ["spark","phase"]:
			var offset := Vector2(11*sin(2*i),-16)
			draw_polyline(PackedVector2Array([p-dir*24,p+offset,p+dir*20]),Color(tone,fade),2,true)
		else:
			var normal := dir.orthogonal()*3.6*fade
			var tip := p+Vector2(0,-12*t)+dir*(i%4)*4
			_triangle(p-dir*23+normal,p-dir*28-normal,tip,Color(Color("#ff5a27"),fade))
			_triangle(p-dir*20+normal*.6,p-dir*18-normal*.6,p,Color(Color("#fff77d"),fade))

func _support(t: float) -> void:
	var fade := sin(t*PI)
	if kind in ["shield", "bell"]:
		var radius := 42.0 + 9.0 * t
		draw_circle(end, radius, Color(tone,0.25*fade),true,-1,true)
		for i in 3:
			draw_arc(end, radius+i*4, -PI+t*3+i, 1.8+t*3+i,50,Color(tone,fade),2.0,true)
		if kind == "bell":
			draw_arc(end, radius+t*60,0,TAU,64,Color(tone,1-t),3,true)
	else:
		draw_set_transform(end+Vector2(0,29-42*t),0,Vector2(1,0.32))
		draw_circle(Vector2.ZERO,46*sqrt(t),Color(tone,fade),false,3,true)
		draw_set_transform(Vector2.ZERO)
	for i in 10:
		var k := fmod(t+i*0.24,1.0)
		var p := end + Vector2(sin(i*2.4+k)*36,34-k*84)
		var c := Color(tone,fade*sin(k*PI))
		if kind == "heal":
			draw_line(p-Vector2(4,0),p+Vector2(4,0),c,2.4,true)
			draw_line(p-Vector2(0,4),p+Vector2(0,4),c,2.4,true)
		else:
			SkyTheme.compass(self,p,4,c,t*2)
