## 手势图伸出票边，只移动印刷层，不改变连续点按的命中区。
class_name BattleOrb
extends Button

const S = preload("res://ui/sky_theme.gd")
const Print = preload("res://ui/battle_print.gd")
const DUEL_CARDS = preload("res://assets/sky/interface/duelist-cards.svg")
const BRONZE := Color("#80522a")
const LIGHT := Color("#ffedbd")
const DARK := Color("#071429")

var caption := ""
var hand := 0
var printed := false
var _art: Texture2D
var _over := 0.0

func _ready() -> void:
	text = ""
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	S.clear_button_surface(self)
	resized.connect(queue_redraw)
	visibility_changed.connect(_appear)
	_appear()

func _appear() -> void:
	_over = 0.0
	queue_redraw()

func set_hand(which: int) -> void:
	hand = which
	caption = ["","石头","剪刀","布","手心","手背"][hand]
	accessibility_name = caption
	_art = S.hand(hand)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var target := 1.0 if is_hovered() and not disabled else 0.0
	if target!=_over:
		_over = move_toward(_over,target,delta*7.0)
		queue_redraw()

static func round_art(canvas: CanvasItem, tex: Texture2D, center: Vector2, r: float, cell := Rect2(0,0,1,1), tint := Color.WHITE) -> void:
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	for i in 48:
		var unit := Vector2.from_angle(TAU*i/48.0)
		pts.append(center+unit*r)
		uv.append(cell.get_center()+unit*cell.size*0.495)
	canvas.draw_colored_polygon(pts,tint,uv,tex)

static func jewel(canvas: CanvasItem, p: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array([p+Vector2.UP*r,p+Vector2.RIGHT*r*0.8,p+Vector2.DOWN*r,p+Vector2.LEFT*r*0.8])
	canvas.draw_polygon(pts, PackedColorArray([LIGHT,color,color.darkened(0.46),color]))
	pts.append(pts[0])
	canvas.draw_polyline(pts,LIGHT,1,true)

static func gilt(canvas: CanvasItem, c: Vector2, r: float) -> void:
	canvas.draw_circle(c,r,DARK,true,-1,true)
	canvas.draw_circle(c,r-1.6,BRONZE,false,2.8,true)
	canvas.draw_arc(c,r-1.7,PI*0.93,TAU*1.1,48,LIGHT,2,true)
	canvas.draw_arc(c,r-2.3,0.32,2.9,32,S.GOLD,1.5,true)
	canvas.draw_circle(c,r-5.1,S.GOLD,false,0.9,true)

func _draw() -> void:
	if hand==0 or size.x < 3 or size.y < 3:
		return
	if not printed:return
	var lift := 2.0 if button_pressed else (-5.0*_over if not SettingsManager.reduced_fx else 0.0)
	var w := size.x
	var y := size.y-5
	var front := Rect2(0,y-81,w,81)
	var lit := _over>0.2 or has_focus()
	draw_set_transform(Vector2(-1,lift+1),-.018)
	if hand>3:
		var cell := DUEL_CARDS.get_size()/Vector2(2,1)
		draw_texture_rect_region(DUEL_CARDS,front,Rect2(Vector2((hand-4)*cell.x,0),cell))
	else:
		var tint: Color = Print.SUITS[hand-1]
		var face := Print.flag(front,tint.lightened(.12*_over),12)
		var origin := Vector2(w*.5,y-4)
		for i in 5:
			var x := 14+i*(w-17)/5
			face.polygon(PackedVector2Array([origin,Vector2(x,y-81),Vector2(x+8,y-81)]),Color(1,1,1,.12))
		face.draw(self)
		Print.dots(self,Vector2(15,y-78))
		Print.dots(self,Vector2(w-5,y-78),true)
	var side := 91.0 if hand==1 else (76.0 if hand>3 else 77.0)
	var angle: float = [-.21,.09,.16,-.12,.10][hand-1]
	var pos := Vector2(w*(.56 if hand==4 else .48 if hand==5 else .54),y-(24 if hand>3 else 14)+lift)
	var area := Rect2(-side*.5,-side,side,side)
	draw_set_transform(pos+Vector2(-2,2),angle)
	draw_texture_rect(_art,area,false,Print.INK)
	draw_set_transform(pos,angle)
	draw_texture_rect(_art,area,false)
	draw_set_transform(Vector2(-3,lift+1),-.034)
	var base := Rect2(0,y-27,w-5,27)
	var short := Rect2((w-5-caption.length()*18)*.5-14,y-22,18,18)
	var strip := Print.flag(base,Color("#ffda8d") if lit else Print.PAPER)
	strip.add(short,2,Print.INK)
	strip.draw(self)
	Print.label(self,str(hand-3 if hand>3 else hand),short,12,Print.PAPER,900)
	Print.label(self,caption,Rect2(short.end.x+4,y-27,caption.length()*18+3,27),18,Print.INK,900)
	draw_set_transform(Vector2.ZERO)
