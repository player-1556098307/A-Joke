## 只挂载正在显示的主题。以 960 × 450 为美术坐标，宽屏只延展环境层。
extends Node2D

enum ThemeId { CLOUDS, OCEAN, ECLIPSE, STAIRS }
const THEME_NAMES := ["鲸游云海","悬浮深海","蚀日尖塔","逆向阶梯"]
const SURFACE = preload("res://ui/menu/surface.gdshader")
const MEDUSA = preload("res://ui/menu/medusa.gdshader")
# 分层原画按像素装配。Web Lite 导出会按最长边缩图，横纵取整后倍率可能略有不同。
const ART_SIZE := {
	"clouds":Vector2(1920,900), "dawn":Vector2(1920,900), "whale":Vector2(656,256),
	"ocean":Vector2(1920,900), "caustics":Vector2(1920,840), "medusa":Vector2(596,696),
	"storm":Vector2(1920,900), "astrolabe":Vector2(1184,1184), "transit":Vector2(660,220),
	"stairs_sky":Vector2(2880,900), "stairs_route":Vector2(2880,900)
}
const JELLIES := [
	# 横向中心、初始高度、比例、上升速度
	Vector4(280,172,.39,9), Vector4(648,183,.32,8), Vector4(389,34,.26,6),
	Vector4(420,409,.46,12), Vector4(574,540,.54,14), Vector4(545,236,.88,15)
]

var _id: int
var _time := 0.0
var _width := 1.0
var _sky: Sprite2D
var _subject: Sprite2D
var _halo: Sprite2D
var _cover: Sprite2D
var _lens: Sprite2D
var _front: Sprite2D
var _spray: Node2D
var _wide: Array[Sprite2D] = []
var _jellies: Array[Sprite2D] = []
var _pixel: Dictionary[Sprite2D,Vector2] = {}

func _plate(key: String, at: Vector2, wide := false) -> Sprite2D:
	var layer := Sprite2D.new()
	layer.name = key.to_pascal_case()
	layer.texture = load("res://assets/sky/menu/" + key + ".png")
	layer.position = at
	var dims := layer.texture.get_size()
	_pixel[layer] = ART_SIZE.get(key,dims)/dims
	layer.scale = _pixel[layer]*.5
	layer.show_behind_parent = true
	add_child(layer)
	if wide:
		_wide.append(layer)
	return layer

func _material(node: Sprite2D, shader: Shader) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	node.material = mat

func configure(theme_id: int) -> void:
	_id = theme_id
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	match _id:
		ThemeId.CLOUDS:
			_sky = _plate("clouds",Vector2(480,225),true)
			_halo = _plate("dawn",Vector2(480,225))
			_subject = _plate("whale",Vector2(472,215))
			_subject.show_behind_parent = false
		ThemeId.OCEAN:
			_sky = _plate("ocean",Vector2(480,225),true)
			_lens = _plate("caustics",Vector2(480,210),true)
			_material(_lens,SURFACE)
			for j in JELLIES:
				var bell := _plate("medusa",Vector2(j.x,j.y))
				bell.offset.y = 100/_pixel[bell].y
				bell.scale *= j.z
				bell.self_modulate.a = minf(1.0,.48 + j.z * .58)
				_material(bell,MEDUSA)
				_jellies.append(bell)
			_jellies.back().show_behind_parent = false
			_spray = Node2D.new()
			_spray.name = "Bubbles"
			add_child(_spray)
			_spray.draw.connect(_bubbles.bind(_spray))
		ThemeId.ECLIPSE:
			_sky = _plate("storm",Vector2(480,225),true)
			_material(_sky,SURFACE)
			_sky.material.set_shader_parameter("storm",true)
			_subject = _plate("astrolabe",Vector2(505,233))
			_halo = _plate("corona",Vector2(505,231))
			_front = _plate("transit",Vector2(505,231))
			_cover = _plate("disc",Vector2(505,231))
			_cover.show_behind_parent = false
		ThemeId.STAIRS:
			_sky = _plate("stairs_sky",Vector2(480,225))
			_subject = _plate("stairs_route",Vector2(480,225))
			_halo = _plate("glow",Vector2(480,199))
			_halo.scale = Vector2(.27,.34)
	_pose()
	set_process(not SettingsManager.reduced_fx)

func fit(area: Rect2) -> void:
	var unit := area.size.y / 432.0
	scale = Vector2.ONE * unit
	position = Vector2(area.get_center().x-480*unit,area.position.y)
	_width = maxf(1.0,area.size.x/(960.0*unit))
	for layer in _wide:
		layer.scale = Vector2(.5 * _width,.5)*_pixel[layer]
	if _id == ThemeId.CLOUDS:
		_sky.scale *= Vector2(1.07,1.06)
	elif _id == ThemeId.ECLIPSE:
		_sky.position.x = 505.0-25.0*_width
		_sky.scale.x = (.5*_width + .03*(_width-1.0))*_pixel[_sky].x
	elif _id == ThemeId.STAIRS:
		# 画稿自带左右各 240 单位的余量，常用宽屏直接露出两翼。
		_sky.scale.x = .5*maxf(1.0,_width/1.5)*_pixel[_sky].x
	_pose()

func _process(delta: float) -> void:
	_time += minf(delta,.1)
	_pose()

func _pose() -> void:
	var t := _time
	match _id:
		ThemeId.CLOUDS:
			_sky.position = Vector2(480+26*sin(t*.093),225+8*sin(t*.13))
			_halo.position.x = 480+5*sin(t*.062)
			_subject.position = Vector2(475+67*sin(t*.112),213+7.5*sin(t*.49))
			_subject.rotation = -.022+.045*cos(t*.49)
			_subject.scale = _pixel[_subject]*(.486+.019*sin(t*.18))
		ThemeId.OCEAN:
			_lens.material.set_shader_parameter("phase",t)
			for i in _jellies.size():
				var j: Vector4 = JELLIES[i]
				var pulse := t*(1.56-j.z*.43)+i*2.42
				var y := fposmod(j.y+202.0-t*j.w+3.1*sin(pulse),800.0)-202.0
				var bell := _jellies[i]
				bell.position = Vector2(j.x+22*sin(.245*t+i*2.52),y)
				bell.rotation = .3*sin(.34*t+i*1.47)
				bell.material.set_shader_parameter("phase",pulse)
			_spray.queue_redraw()
		ThemeId.ECLIPSE:
			_sky.material.set_shader_parameter("phase",t)
			_subject.rotation = t*.068
			_halo.rotation = -t*.132
			_halo.scale = Vector2.ONE*(.51+.029*sin(t*.91))
			_cover.position = Vector2(505+7.5*sin(t*.43),231+3*cos(t*.64))
			_cover.scale = Vector2.ONE*(.49+.042*cos(.74*t))
			_front.self_modulate.a = .68+.31*sin(1.67*t)
		ThemeId.STAIRS:
			_halo.self_modulate.a = .15+.09*sin(t*1.18)
	queue_redraw()

func _draw() -> void:
	match _id:
		ThemeId.CLOUDS:
			_stars()
			_meteor(fposmod(_time+.51,6.8),Vector2(694,18),Vector2(-318,182))
			_meteor(fposmod(_time+3.2,8.3),Vector2(447,-18),Vector2(-255,157))
		ThemeId.OCEAN:
			_school(359,205,12,.61,Color("#07283bc9"))
			_school(617,282,-26,1.02,Color("#041529ef"))
			_school(941,160,-10,.45,Color("#8ce0ca80"))
		ThemeId.STAIRS:
			if SettingsManager.reduced_fx: return
			for i in 14:
				var h := fposmod(i*13.6+_time*(6+i%5),118)
				var x := 480+sin(i*4.68+_time*.4)*4+154*(fmod(i*.618,1.0)-.5)
				draw_circle(Vector2(x,288-h),.6+(i%3)*.25,Color(1,.88,.58,.52*sin(h/118*PI)),true,-1,true)
		ThemeId.ECLIPSE:
			for i in 44:
				var x := 502+sin(i*4.68+_time*.44)*10+510.0*(fmod(i*.618,1.0)-.5)
				var y := 440-fposmod(i*47.24 + _time*(7+i%9),300)
				var light := .65*sin((440-y)/300*PI)
				draw_circle(Vector2(x,y),.6+(i%4)*.28,Color(1,.88,.58,light),true,-1,true)

func _stars() -> void:
	for i in 88:
		var at := Vector2(fmod(127.0+i*186.17,960),fmod(41.0+i*93.53,304))
		var v := .5+.5*sin(_time*(1.1+.31*(i%6))+i*3.45)
		var color := Color(1,.95,.81,.12+.88*v)
		draw_circle(at,.5+v*.95,color,true,-1,true)
		if i%7 == 0:
			var ray := 1.0+v*5.5
			draw_line(at-Vector2(0,ray),at+Vector2(0,ray),color,1,true)
			draw_line(at-Vector2(ray*.75,0),at+Vector2(ray*.75,0),color,1,true)

func _meteor(t: float, start: Vector2, travel: Vector2) -> void:
	if t>1.26: return
	var head := start+travel*(t/1.26)
	var light := sin(PI*t/1.26)
	var tail := head-travel*.32*light
	draw_polyline_colors(PackedVector2Array([tail,head]),PackedColorArray([Color(1,.7,.8,0),Color(1,.98,.85,light)]),1.9,true)
	draw_circle(head,2.0*light,Color(1,.99,.82,light),true,-1,true)

func _school(origin: float, depth: float, speed: float, factor: float, color: Color) -> void:
	for i in 10:
		var x := fposmod(origin+_time*speed+i*17.1+240,1440)-240
		var y := depth+sin(i*4.2)*16+sin(_time*.91+i)*5
		var f := factor*(.77+.13*(i%4))
		var tail := 2.3*sin(_time*7+i)
		draw_set_transform(Vector2(x,y),.085*cos(_time*1.1+i),Vector2(f*signf(speed),f))
		draw_colored_polygon(PackedVector2Array([Vector2(11,0),Vector2(4,-3),Vector2(-2,-3.5),Vector2(-8,0),Vector2(-2,2.8),Vector2(6,2)]),color)
		draw_colored_polygon(PackedVector2Array([Vector2(-6,0),Vector2(-14,-5+tail),Vector2(-12,tail),Vector2(-14,5+tail)]),color)
	draw_set_transform(Vector2.ZERO)

func _bubbles(node: Node2D) -> void:
	for i in 43:
		var r := 1.0+fmod(i*1.13,3.6)
		var x := 215+fmod(i*147.21,535)+9*sin(_time*1.21+i)
		var y := 465-fposmod(i*39.76+_time*(16+4*r),500)
		var at := Vector2(x,y)
		node.draw_arc(at,r,0,TAU,16,Color(.72,1,.94,.41),.78,true)
		node.draw_circle(at-Vector2(.38,.42)*r,.67,Color(.94,1,.89,.84),true,-1,true)
