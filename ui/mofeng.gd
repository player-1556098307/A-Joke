## 名牌和个人票共用 400 × 352 图集坐标。图案、文字与血槽单独取整，角色与命中区仍使用场景坐标。
extends RefCounted

const S = preload("res://ui/sky_theme.gd")
const Print = preload("res://ui/battle_print.gd")
const ART = preload("res://assets/sky/court/mofeng.svg")
const CLEAR = preload("res://assets/sky/court/clear_ink.svg")
const INK := Color("#10182d")
const PAPER := Color("#fff5dd")
const GOLD := Color("#ffcf62")
const JADE := Color("#60e9c5")
const CORAL := Color("#ff866a")
const ALERT := Color("#ff4a43")

# 这些字形直接在目标像素字号栅格化。只调整私有副本，其他 UI 保留工程字体设置。
static var _sans:=_native(S.SANS)
static var _serif:=_native(S.SERIF)
static var names:=_face(800)
static var digits:=_face(850)
static var minor:=_face(700)
static var heading:=_face(850,true)

static func _native(source:FontFile) -> FontFile:
	var font:=source.duplicate() as FontFile
	font.oversampling=1.
	return font

static func _face(weight:int,serif:=false) -> FontVariation:
	var font:=S.font(weight,serif).duplicate() as FontVariation
	font.base_font=_serif if serif else _sans
	return font

static func piece(canvas:CanvasItem, dest:Rect2, source:Rect2, tint:=Color.WHITE) -> void:
	var px:=ART.get_width()/400.
	canvas.draw_texture_rect_region(ART,dest,Rect2(source.position*px,source.size*px),tint)

static func stock(canvas:CanvasItem, rect:Rect2, n:int) -> void:
	var grid:=new(canvas,rect.position)
	grid.kunai(Rect2(Vector2.ZERO,rect.size),n)
	grid.finish()

static func number_width(value:String, points:int, small:=false) -> float:
	return (minor if small else digits).get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x

static func energy_width(n:int,points:=15) -> float:
	return digits.get_string_size(str(n),HORIZONTAL_ALIGNMENT_LEFT,-1,points).x

static func health_room(maximum:float) -> float:
	return 54. if maximum<100 else 62.

static func reading_width(parts:PackedStringArray,sizes:Vector2i,gap:float) -> float:
	return number_width(parts[0],sizes.x)+number_width("/",sizes.y,true)+number_width(parts[1],sizes.y,true)+2.*gap

static func health_sizes(parts:PackedStringArray, room:float, ticket:=false, zoom:=1.) -> Vector2i:
	var sizes:=Vector2i(roundi((20 if ticket else 15)*zoom),roundi((15 if ticket else 12)*zoom))
	var limit:=roundi(11*zoom)
	while sizes.x>9 and reading_width(parts,sizes,roundf(zoom))>room:
		sizes.x-=1
		if sizes.y>limit or sizes.y>sizes.x:sizes.y-=1
	return sizes

# canvas_items 的拉伸包含在 viewport 变换中。以取整后的物理原点作画，最后恢复局部画布。
var canvas:CanvasItem
var scale:Vector2

func _init(owner:CanvasItem,origin:Vector2) -> void:
	canvas=owner
	var view:=canvas.get_viewport_transform()
	var world:=view*canvas.get_global_transform()
	scale=view.get_scale()
	var anchor:=(world*origin).round()
	canvas.draw_set_transform(world.affine_inverse()*anchor,0,Vector2.ONE/scale)

func finish() -> void:
	canvas.draw_set_transform(Vector2.ZERO)

func rect(box:Rect2) -> Rect2:
	var at:=(box.position*scale).round()
	return Rect2(at,(box.end*scale).round()-at)

func art(dest:Rect2,source:Rect2) -> void:
	var px:=CLEAR.get_width()/400.
	canvas.draw_texture_rect_region(CLEAR,rect(dest),Rect2(source.position*px,source.size*px))

func label(value:String,box:Rect2,points:int,font:Font,color:=PAPER,align:=HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var r:=rect(box)
	var size:=roundi(points*scale.y)
	var width:=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	while size>9 and width>r.size.x:
		size-=1
		width=font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var x:=r.position.x
	if align==HORIZONTAL_ALIGNMENT_CENTER:x+=(r.size.x-width)*.5
	elif align==HORIZONTAL_ALIGNMENT_RIGHT:x=r.end.x-width
	var y:=r.get_center().y+(font.get_ascent(size)-font.get_descent(size))*.5-1.
	canvas.draw_string(font,Vector2(x,y).round(),value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func kunai(box:Rect2,n:int) -> void:
	var ratio:=box.size/Vector2(114,32)
	piece(canvas,rect(box),Rect2(122,266 if n>0 else 302,114,32))
	label("苦无",Rect2(box.position+Vector2(34,0)*ratio,Vector2(36,32)*ratio),roundi(16*ratio.y),names)
	label(str(n),Rect2(box.position+Vector2(76,0)*ratio,Vector2(30,32)*ratio),roundi(20*ratio.y),digits,INK)

# 数值位置由实际字宽决定。名牌从右缘向左排，个人票以图文整体为中心。
func energy(at:Vector2,n:int,center:=false) -> float:
	var value:=str(n)
	var size:=roundi((12 if center and n>=100 else 15)*scale.y)
	var w:=energy_width(n,size)
	var gap:=roundf(2*scale.x)
	var span:=roundf(13*scale.x)+gap+w
	var right:=roundf(at.x*scale.x+(span*.5 if center else 0.))
	var y:=at.y*scale.y
	var icon:=Rect2(right-span,roundf(y-8.5*scale.y),roundf(13*scale.x),roundf(17*scale.y))
	var px:=CLEAR.get_width()/400.
	canvas.draw_texture_rect_region(CLEAR,icon,Rect2(192*px,216*px,13*px,17*px))
	var baseline:=roundf(y+(digits.get_ascent(size)-digits.get_descent(size))*.5-1.)
	canvas.draw_string(digits,Vector2(right-w,baseline),value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,GOLD)
	return icon.position.x/scale.x

func meter(box:Rect2,life:float,maximum:float,trail:float,friendly:bool) -> void:
	var tint:=ALERT if life<=maximum*.25 else (JADE if friendly else CORAL)
	var band:=Print.Bands.new()
	band.meter(rect(box),life,maximum,tint,trail)
	band.draw(canvas)

func health(box:Rect2,life:float,maximum:float,ticket:=false) -> void:
	var r:=rect(box)
	var parts:=Print.hp_text(life,maximum).split("/")
	var sizes:=health_sizes(parts,r.size.x,ticket,scale.y)
	var gap:=roundf(scale.y)
	var left:=r.get_center().x-reading_width(parts,sizes,gap)*.5
	var base:=Vector2(left,r.get_center().y+(digits.get_ascent(sizes.x)-digits.get_descent(sizes.x))*.5-1.).round()
	var low:=life<=maximum*.25
	var color:=Color("#ffc7b3") if low else Color("#e5e7ed")
	canvas.draw_string(digits,base,parts[0],HORIZONTAL_ALIGNMENT_LEFT,-1,sizes.x,Color("#ff9984") if low else PAPER)
	base.x+=number_width(parts[0],sizes.x)+gap
	canvas.draw_string(minor,base,"/",HORIZONTAL_ALIGNMENT_LEFT,-1,sizes.y,color)
	base.x+=number_width("/",sizes.y,true)+gap
	canvas.draw_string(minor,base,parts[1],HORIZONTAL_ALIGNMENT_LEFT,-1,sizes.y,color)
