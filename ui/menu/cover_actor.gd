## 单个封面角色。一张独立透明图，坐标均为该图的原始像素。
## 肩膀和前臂各自绕关节转动。换边只翻转根节点，手腕、袖口和眼睑一起换边。
extends Node2D

# Web 缩图只改变纹理坐标，接缝、关节和眼睑仍在原画中定位。
const ART_SIZE := {
	"gai":Vector2(853,887), "emiya":Vector2(921,887), "naruto":Vector2(858,887),
	"sasuke":Vector2(916,887), "sakura":Vector2(862,887), "oberon":Vector2(1272,1236),
	"minato":Vector2(1254,1254), "herta":Vector2(1254,1254)
}
var _art_size: Vector2
var _source: Texture2D
var _faces_right: bool
var _shoulder := Node2D.new()
var _arm: Polygon2D
var _lid := Node2D.new()
var _eye_y: float

func configure(id: String) -> void:
	name = id.to_pascal_case()
	_art_size = ART_SIZE[id]
	_source = load("res://assets/sky/menu/cast/"+id+".png")
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shoulder.name = "Shoulder"
	add_child(_shoulder)
	# 分割线从手势上方透明区，沿前臂与衣服交界落至画面底边。
	match id:
		"gai":
			_rig(true,Vector2(401,817),[853,484,542,574,520,701,394,760,394,816,422,887])
			_eyelid([385,276,420,286,438,302,434,328,421,335,396,325],[395,306,413,319,432,323],"ffbd97")
		"emiya":
			_rig(false,Vector2(363,808),[0,400,361,402,361,691,394,735,452,807,408,887])
			_eyelid([524,297,576,262,559,308,535,324],[530,313,547,307,566,290],"e89860")
		"naruto":
			_rig(true,Vector2(391,824),[858,480,568,496,494,734,471,758,413,800,331,825,237,887])
			_eyelid([378,274,411,282,432,303,417,332,389,311],[389,300,401,313,418,318],"f5bc91")
		"sasuke":
			_rig(false,Vector2(408,820),[0,446,347,497,391,760,411,810,465,859,475,887])
			_eyelid([516,304,568,271,553,311,542,329],[527,314,541,311,552,303],"f2c29c")
		"sakura":
			_rig(true,Vector2(406,824),[862,459,548,485,445,727,438,777,396,819,325,887])
			_eyelid([356,287,385,295,416,320,406,358,377,344],[369,324,385,338,404,344],"ffd0b7")
		"oberon":
			_rig(false,Vector2(562,1148),[0,495,488,535,504,924,513,1081,558,1122,598,1236])
			_eyelid([681,460,729,406,785,396,757,454,721,477],[699,454,720,457,751,439],"f2b899")
		"minato":
			_rig(false,Vector2(492,1110),[0,694,484,710,494,1080,527,1130,627,1254])
			_eyelid([680,466,730,428,713,474,687,494],[686,478,696,477,716,457],"f1b377")
		"herta":
			_rig(true,Vector2(649,1196),[1254,644,747,680,665,1016,656,1137,601,1189,545,1254])
			_eyelid([371,454,473,475,504,511,483,547,421,525],[411,498,449,520,482,529],"ffe3d8")

func _points(coords: Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in range(0,coords.size(),2):
		result.append(Vector2(coords[i],coords[i+1]))
	return result

func _part(key: String, points: PackedVector2Array, pivot: Vector2) -> Polygon2D:
	var part := Polygon2D.new()
	part.name = key
	part.texture = _source
	part.uv = Transform2D.IDENTITY.scaled(_source.get_size()/_art_size)*points
	part.polygon = points
	part.offset = -pivot
	part.position = pivot-_shoulder.position
	_shoulder.add_child(part)
	return part

func _rig(right: bool, hinge: Vector2, seam: Array) -> void:
	_faces_right = right
	var dims := _art_size
	var outside := 0.0 if right else dims.x
	var inside := dims.x-outside
	_shoulder.position = Vector2(lerpf(outside,inside,.19),dims.y*.96)
	var arm := _points(seam)
	var body := PackedVector2Array([Vector2(outside,0),Vector2(inside,0)])
	for p in arm:
		# 接缝留搭边，避免抬手时露出底色。
		if p.y>dims.y*.71:
			p.x += (1.0 if right else -1.0)*dims.y*.02
		body.append(p)
	body.append(Vector2(outside,dims.y))
	arm.append(Vector2(inside,dims.y))
	_part("Torso",body,_shoulder.position)
	_arm = _part("Forearm",arm,hinge)

func _eyelid(outline: Array, crease: Array, tone: String) -> void:
	var fill := _points(outline)
	var line := _points(crease)
	_eye_y = line[0].y
	_lid.name = "Blink"
	_lid.position = -_shoulder.position
	_lid.visible = false
	_shoulder.add_child(_lid)
	_lid.draw.connect(func():
		_lid.draw_colored_polygon(fill,Color(tone))
		_lid.draw_polyline(line,Color("#301b1d"),_art_size.y*.0058,true))

func fit(area: Rect2, left: bool) -> void:
	var h := area.size.y/432.0
	var zoom := clampf(area.size.x/960.0,h,1.14*h)*480.0/_art_size.y
	var width := _art_size.x*zoom
	# 给前臂转动留边，最宽的两只手在窄画幅内也不会相交。
	var bleed := maxf(5*h,width-area.size.x*.5+15*h)
	var edge := area.position.x-bleed if left else area.end.x+bleed
	if not _faces_right: edge += width if left else -width
	scale = Vector2(zoom if left==_faces_right else -zoom,zoom)
	position = Vector2(edge,area.position.y+minf(-4*h,164*h-_eye_y*zoom))

func pose(t: float, left: bool) -> void:
	var phase := t*1.43+.41 if left else t*1.83
	var sign_x := 1.0 if _faces_right else -1.0
	_shoulder.rotation = sign_x*.008*sin(phase)
	_arm.rotation = sign_x*(.023*sin(phase-.48)-.011*sin(2*phase))
	_lid.visible = fmod(t+1.72,5.04)>4.91 if left else fmod(t,4.37)>4.23
