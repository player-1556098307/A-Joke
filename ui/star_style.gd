## 星盘界面的材质。尺寸由容器决定，切角、金属细边与渐变在绘制时生成。
class_name StarStyle
extends StyleBox

enum Kind { GLASS, GOLD, TAB, LINK, ROW, FRAME, COVER, FIELD, ROUND, SLOT, SOCKET, FOCUS, CAPTION }
const SKY := preload("res://assets/sky/interface/astral_veil.png")
const GILT := Color("#ecc688")
const LIGHT := Color("#fff3cf")
const JADE := Color("#7fede6")
const EDGE := Color("#769fc9a0")
var kind: Kind
var lit := false
var down := false
var dim := false
var selected := false

func _init(form: Kind = Kind.GLASS, active := false, hover := false, pressed := false, disabled := false) -> void:
	kind = form
	selected = active
	lit = hover
	down = pressed
	dim = disabled

static func _cut(r: Rect2, c: float) -> PackedVector2Array:
	var l := r.position.x
	var t := r.position.y
	var b := r.end.y
	var e := r.end.x
	c = minf(c,minf(r.size.x,r.size.y)*.34)
	return PackedVector2Array([Vector2(l+c,t),Vector2(e-c,t),Vector2(e,t+c),Vector2(e,b-c),
		Vector2(e-c,b),Vector2(l+c,b),Vector2(l,b-c),Vector2(l,t+c)])

static func _edge(id: RID, pts: PackedVector2Array, color: Color, width:=1.0) -> void:
	pts.append(pts[0])
	RenderingServer.canvas_item_add_polyline(id,pts,PackedColorArray([color]),width,true)

static func _fill(id: RID, pts: PackedVector2Array, first: Color, last: Color, vertical := true) -> void:
	var inks := PackedColorArray()
	for pt in pts:
		var k := inverse_lerp(pts[0].y,pts[4].y,pt.y) if vertical else inverse_lerp(pts[6].x,pts[2].x,pt.x)
		inks.append(first.lerp(last,k))
	RenderingServer.canvas_item_add_polygon(id,pts,inks)

static func _jewel(id: RID, p: Vector2, scale: float, color: Color) -> void:
	var v := Vector2.UP*scale
	var h := Vector2.RIGHT*scale*.68
	RenderingServer.canvas_item_add_polygon(id,PackedVector2Array([p+v,p+h,p-v,p-h]),PackedColorArray([LIGHT,color,color.darkened(.35),color]))

static func _line(id: RID, a: Vector2, b: Vector2, ca: Color, cb: Color, weight:=1.0) -> void:
	RenderingServer.canvas_item_add_polyline(id,PackedVector2Array([a,b]),PackedColorArray([ca,cb]),weight,true)

static func _sky(id: RID, rect: Rect2, pts: PackedVector2Array) -> void:
	var uv := PackedVector2Array()
	var aspect := minf(1.0,rect.size.y/rect.size.x)
	for p in pts:
		var local := (p-rect.position)/rect.size
		uv.append(Vector2(local.x,local.y*aspect))
	RenderingServer.canvas_item_add_polygon(id,pts,PackedColorArray([Color.WHITE]),uv,SKY.get_rid())

func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if rect.size.x<4 or rect.size.y<4: return
	var id := to_canvas_item
	var r := rect.grow(-1)
	var mid := r.get_center()
	var lo := r.position
	var hi := r.end
	var clear := Color(GILT,0)
	var ink := LIGHT if lit else (GILT if selected else EDGE)
	if kind==Kind.FOCUS:
		_edge(id,_cut(r.grow(-2),6),JADE,1.6)
		return
	if kind==Kind.ROUND:
		var rad := minf(r.size.x,r.size.y)*.5
		var pts := PackedVector2Array()
		var colors := PackedColorArray()
		for i in 48:
			var unit := Vector2.from_angle(TAU*i/48)
			pts.append(mid+unit*rad)
			colors.append((Color("#347695") if lit else Color("#203d61ed")).lerp(Color("#09162cfb"),unit.y*.5+.5))
		RenderingServer.canvas_item_add_polygon(id,pts,colors)
		_edge(id,pts,ink)
		_line(id,mid+Vector2(-5,1-rad),mid+Vector2(5,1-rad),clear,LIGHT)
		_jewel(id,mid+Vector2(0,-rad),2.8,GILT)
		return
	if kind in [Kind.LINK,Kind.TAB]:
		var left := Vector2(lo.x,hi.y-2)
		var right := Vector2(hi.x,hi.y-2)
		var center := left.lerp(right,.5)
		if lit or selected or down:
			var c := GILT if selected else JADE
			_fill(id,_cut(r,4),Color(c,0),Color(c,.29 if selected or down else .17))
			_line(id,left,center,Color(c,0),c,1.5)
			_line(id,center,right,c,Color(c,0),1.5)
			_jewel(id,center,4.1,c)
		elif kind==Kind.TAB:
			_line(id,left,right,Color(EDGE,.4),Color(EDGE,.28))
		return
	if kind==Kind.CAPTION:
		_fill(id,_cut(r,4),Color("#061529ed"),Color("#091b3433"),false)
		_line(id,lo+Vector2(5,1),Vector2(hi.x-5,lo.y+1),Color("#ffdf9c66"),clear)
		_jewel(id,Vector2(lo.x+10,mid.y),4,GILT)
		return
	if kind==Kind.ROW:
		_fill(id,_cut(r,5),Color("#37678499") if lit else Color("#22456b77"),Color("#193a5406"),false)
		_line(id,Vector2(lo.x,hi.y),hi,GILT if lit else EDGE,clear)
		if lit:
			_line(id,lo,Vector2(hi.x,lo.y),GILT,clear)
		return
	if kind==Kind.FIELD:
		_fill(id,_cut(r,5),Color("#091932f6"),Color("#102b47ef"))
		_line(id,Vector2(lo.x+4,hi.y),hi,JADE if lit else EDGE,ink,1.4)
		return
	if kind in [Kind.FRAME,Kind.COVER]:
		var c := minf(13,r.size.y*.19)
		var face := _cut(r,c)
		_sky(id,r,face)
		_fill(id,face,Color("#0911272c"),Color("#060e20bd"))
		_edge(id,face,Color("#cbac74") if kind==Kind.FRAME else Color("#7197b88e"),1.1)
		if kind==Kind.FRAME:
			_edge(id,_cut(r.grow(-4),c-2),Color("#bda3794f"))
		for x in [lo.x,hi.x]:
			for y in [lo.y,hi.y]:
				var d := Vector2(1 if x<mid.x else -1,1 if y<mid.y else -1)
				var p := Vector2(x,y)
				var h := Vector2(d.x,0)
				var v := Vector2(0,d.y)
				_line(id,p+h*c,p+h*minf(82,r.size.x*.28),LIGHT,clear,1.45)
				_line(id,p+v*c,p+v*minf(60,r.size.y*.31),GILT,clear,1.25)
				_line(id,p+h*c,p+v*c,LIGHT,GILT,1.6)
				if kind==Kind.FRAME: _jewel(id,p+d*(c*.86),3.1,GILT)
		if kind==Kind.FRAME:
			var crest := Vector2(mid.x,lo.y)
			_line(id,crest-Vector2(90,0),crest,clear,LIGHT,2)
			_line(id,crest,crest+Vector2(90,0),LIGHT,clear,2)
			_jewel(id,crest,8.0,GILT)
			_jewel(id,crest,4.7,JADE)
		return
	if kind==Kind.SOCKET and not lit:
		_fill(id,_cut(r,7),Color("#112849f6") if selected else Color("#0c1933bc"),Color("#0b1331e3") if selected else Color("#19284080"))
		for y in [lo.y,hi.y]:
			_line(id,Vector2(lo.x+6,y),Vector2(mid.x,y),EDGE,clear)
			_line(id,Vector2(mid.x,y),Vector2(hi.x-6,y),clear,EDGE)
		return
	var gold := kind==Kind.GOLD and not dim
	var cut := minf(9,r.size.y*.22) if gold else 6.0
	var points := _cut(r,cut)
	var top := Color("#274e72df") if lit else Color("#173659eb")
	var bottom := Color("#112843f5") if lit else Color("#0c1932f7")
	if gold:
		top = Color("#fff5c6") if lit else Color("#ffe9ad")
		bottom = Color("#d79b4f") if lit else Color("#d69c55")
		ink = LIGHT
	elif selected:
		top=Color("#2d6682")
		bottom=Color("#0d2944")
		ink=GILT
	if dim:
		top=Color("#1a2a42bc")
		bottom=Color("#0e203a75")
		ink=Color("#49658173")
	if down:
		top=top.darkened(.21)
		bottom=bottom.darkened(.18)
	_fill(id,points,top,bottom)
	_edge(id,points,ink,1.2 if gold else 1.0)
	if not dim:
		_line(id,lo+Vector2(cut+1,2),Vector2(hi.x-cut-1,lo.y+2),Color(LIGHT,.76 if gold else .25),clear)
	if gold:
		_edge(id,_cut(r.grow(-3),maxf(2,cut-2)),Color("#a16e33a3"),.86)
		_line(id,Vector2(mid.x-22,hi.y-2),Vector2(mid.x+22,hi.y-2),Color("#fff5cc3c"),LIGHT,1.2)
		if r.size.x > 130:
			_jewel(id,Vector2(lo.x+10,mid.y),4.2,Color("#704629"))
			_jewel(id,Vector2(hi.x-10,mid.y),4.2,Color("#704629"))
	elif kind==Kind.SLOT or selected:
		_line(id,Vector2(lo.x+6,hi.y-1),Vector2(hi.x-6,hi.y-1),GILT if selected else EDGE,clear,1.6)
