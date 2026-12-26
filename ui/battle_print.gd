## 牌面随各自战场的天色换色，不读取封面配置。
extends RefCounted

const S = preload("res://ui/sky_theme.gd")
const INK := Color("#101a2e")
const PAPER := Color("#fff9e9")
const LIFE := Color("#71e8cc")
const RIVAL := Color("#ff755b")
const SUITS := [Color("#df442a"),Color("#2855b6"),Color("#128580"),Color("#d46b1d"),Color("#6242b4")]

static func accent(id: String) -> Color:
	match id:
		"dusk_court","spire_eclipse": return Color("#ffc98b")
		"stellar_court": return Color("#95f3e4")
	return Color("#ffcf60")

static func pigment(id: String) -> Color:
	match id:
		"dusk_court","spire_eclipse": return Color("#a8214b")
		"stellar_court","spire_nave": return Color("#6242b4")
	return Color("#264eb0")

static func plate(id: String) -> Color:
	match id:
		"dusk_court","spire_eclipse": return Color("#35182f")
		"stellar_court","spire_nave": return Color("#211e47")
	return Color("#192849")

static func slant(rect: Rect2, shift := 8.0) -> PackedVector2Array:
	return Bands.slant(rect,shift)

static func flag(rect: Rect2, color: Color, shift := 8.0) -> Bands:
	var panel := Bands.new()
	panel.add(Rect2(rect.position+Vector2(-2,3),rect.size),shift,INK)
	panel.add(rect,shift,color)
	return panel

static func label(canvas: CanvasItem, value: String, r: Rect2, points: int, color: Color, weight := 800, shadow := false) -> void:
	var font := S.font(weight)
	var width := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x
	if width > r.size.x:
		points = maxi(10,floori(points*r.size.x/width))
	var pos := Vector2(r.position.x,r.get_center().y+(font.get_ascent(points)-font.get_descent(points))*.5-1).round()
	if shadow:
		canvas.draw_string(font,pos+Vector2(1,2),value,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,points,INK)
	canvas.draw_string(font,pos,value,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,points,color)

# 手势票两侧与回合牌各复用一片网点，每片只交给渲染器一个网格。
static var _dots:={}

static func dots(canvas:CanvasItem,at:Vector2,reverse:=false,round_tag:=false) -> void:
	var key:=2 if round_tag else int(reverse)
	if not _dots.has(key):_dots[key]=_dot_mesh(reverse,round_tag)
	canvas.draw_mesh(_dots[key],null,Transform2D(0,at))

static func _dot_mesh(reverse:bool,round_tag:bool) -> ArrayMesh:
	var points:=PackedVector2Array()
	var colors:=PackedColorArray()
	var rim:=Color(1,1,1,0)
	for i in (5 if round_tag else 6):
		var tint:=Color(1,1,1,.13+i*.04 if round_tag else .42-i*.06)
		for j in (7 if round_tag else 8):
			var p:=Vector2((-4 if reverse else 4)*i-j*.6,4*j)
			for k in 8:
				points.append(p)
				points.append(p+Vector2.from_angle(k*PI/4.)*1.44)
				points.append(p+Vector2.from_angle((k+1)*PI/4.)*1.44)
				colors.append(tint)
				colors.append(rim)
				colors.append(rim)
	return mesh2d(points,colors)

static func mesh2d(points:PackedVector2Array, colors:PackedColorArray, indices:=PackedInt32Array()) -> ArrayMesh:
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=points
	data[Mesh.ARRAY_COLOR]=colors
	if not indices.is_empty():data[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh

# 斜切色块、血条分格和徽章底座共用一次几何提交。文字与图案在其上叠印。
class Bands:
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	static func slant(rect: Rect2, shift:float) -> PackedVector2Array:
		var a := rect.position
		var b := rect.end
		return PackedVector2Array([Vector2(a.x+shift,a.y),Vector2(b.x,a.y),Vector2(b.x-shift,b.y),Vector2(a.x,b.y)])

	func polygon(shape: PackedVector2Array, color: Color) -> void:
		var first := points.size()
		for index in Geometry2D.triangulate_polygon(shape):indices.append(first+index)
		points.append_array(shape)
		for vertex in shape:colors.append(color)

	func bolt(at: Vector2, size: float, color: Color) -> void:
		var shape := PackedVector2Array([Vector2(.60,0),Vector2(.07,.58),Vector2(.45,.58),Vector2(.35,1),Vector2(.94,.38),Vector2(.56,.38)])
		polygon(Transform2D(0,Vector2.ONE*size,0,at-Vector2.ONE*size*.5)*shape,color)

	func add(rect: Rect2, tilt: float, top: Color, bottom := Color.TRANSPARENT) -> void:
		var i := points.size()
		var shade := bottom if bottom.a else top
		points.append_array(slant(rect,tilt))
		colors.append_array([top,top,shade,shade])
		indices.append_array([i,i+1,i+2,i,i+2,i+3])

	func meter(r: Rect2, value: float, maximum: float, fill: Color, trail := 0.) -> void:
		var length := r.size.x-2.
		var step := length/maxf(1.,maximum)
		var lit := clampf(value*step,0.,length)
		add(r.grow(1),2,Color("#070e21"))
		add(r,2,Color("#242c46"),Color("#48516c"))
		if trail>value:
			add(Rect2(r.position,Vector2(minf(length,trail*step)+2,r.size.y)),2,PAPER)
		if lit>0:
			add(Rect2(r.position,Vector2(lit+2,r.size.y)),2,fill.lightened(.18),fill.darkened(.16))
			add(Rect2(r.position+Vector2(1,0),Vector2(lit+1,r.size.y*.4)),1,Color(1,1,1,.35),Color(1,1,1,.09))
			add(Rect2(r.position+Vector2(2,0),Vector2(lit,1)),0,Color(1,1,1,.62))
			if lit<length:add(Rect2(r.position+Vector2(lit-.75,0),Vector2(3,r.size.y)),2,Color(1,1,1,.77))
		# 首领血量上限高，按五点一格，避免细刻度连成一片。
		var stride := 1 if step>=4. else 5
		for k in range(stride,ceili(maximum),stride):
			add(Rect2(r.position+Vector2(roundf(step*k),0),Vector2(3,r.size.y)),2,Color(INK,.57))

	func draw(canvas: CanvasItem) -> void:
		RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),indices,points,colors)

static func hp_text(value: float, maximum: float) -> String:
	return "%s/%s" % [str(value).trim_suffix(".0"),str(maximum).trim_suffix(".0")]
