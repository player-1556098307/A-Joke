## 星盘上的操作按钮。命中区保留完整触控尺寸，外缘与亮点单独绘制。
class_name BattleOrb
extends Button

const S = preload("res://ui/sky_theme.gd")
const BRONZE := Color("#80522a")
const LIGHT := Color("#ffedbd")
const DARK := Color("#071429")
const HUES := [S.IVORY,Color("#ff966a"), Color("#72dcff"), Color("#67f4c6"),Color("#ffe07c"),Color("#c9beff")]

var caption := ""
var hand := 0
var _art: Texture2D
var _over := 0.0
var _pulse := 0.0
var _start := 0.0

func _ready() -> void:
	text = ""
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for key in ["normal","pressed","hover","focus","disabled","hover_pressed"]:
		add_theme_stylebox_override(key, StyleBoxEmpty.new())
	resized.connect(queue_redraw)
	visibility_changed.connect(_appear)
	_appear()

func _appear() -> void:
	_start = 0.0
	_over = 0.0
	_pulse = 0.0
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
	var tick := int(_pulse * 30)
	_pulse += delta
	_start = minf(1.0,_start+delta*4.6)
	var target := 1.0 if is_hovered() and not disabled else 0.0
	_over = move_toward(_over,target,delta*7.0)
	if int(_pulse*30) != tick and (not disabled or _start<1):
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
	var hue: Color = HUES[hand]
	var punch := 0.92 if button_pressed else 1.0
	var r := minf(size.x*0.46,(size.y-16)*0.47) * (1.0+_over*0.05)*punch
	var lift := 0.0 if SettingsManager.reduced_fx else 20*pow(1.0-_start,3) - _over*5.0
	var c := Vector2(size.x*0.5,size.y-r-17+lift)
	draw_circle(c+Vector2(0,3),r+1,Color("#07142aa0"),true,-1,true)
	if _over>0 or button_pressed:
		draw_circle(c,r+3,Color(hue,_over*0.6),false,5,true)
	gilt(self,c,r)
	var color := Color("#666d79") if disabled else Color.WHITE
	if hand > 0:
		var tint: Color = [S.INK,Color("#b44429"),Color("#245bae"),Color("#117677"), Color("#f48128"), Color("#746de9")][hand]
		for i in 24:
			draw_circle(c,(r-6)*(1.0-i/24.0),Color("#0c1c3c").lerp(tint,0.36+0.64*i/24),true,-1,true)
		if hand==4:
			for i in 14:
				var d := Vector2.from_angle(TAU*i/14+.02)
				draw_colored_polygon(PackedVector2Array([c+d*(r-6),c+d*13+d.orthogonal()*4,c+d*13-d.orthogonal()*4]),Color("#ffde773e"))
		if hand==5:
			for i in 7:
				var p := c+Vector2.from_angle(TAU*i/7-.2)*r*.68
				S.compass(self,p,2.8 if i%2 else 1.8,Color("#fcf5ffdb"))
		var width := (r-3)*(1.62 if hand==1 else (1.50 if hand>3 else 1.35))
		var lift_hand := -1.0 - _over * 2
		var area := Rect2(c-Vector2(width*0.5,width*0.50+2-lift_hand),Vector2.ONE*width)
		draw_texture_rect(_art,area,false,color)
	if disabled:
		draw_circle(c,r-5,Color("#0a17286a"))
	else:
		var angle := _pulse*0.85+hand*2.4
		draw_arc(c,r-2.0,angle,angle+.68,10,Color("#fffdeb"),1.7,true)
		S.compass(self,c+Vector2.from_angle(angle)*(r-2),3.2+1.3*_over,LIGHT)
	var bar_y := c.y+r-3
	var w := minf(size.x-3,maxf(66.0 if hand>3 else 52.0,caption.length()*12.0+13))
	var pts := PackedVector2Array([Vector2(-w/2,0),Vector2(-w/2+7,-10),Vector2(w/2-7,-10),Vector2(w/2,0),Vector2(w/2-7,10),Vector2(-w/2+7,10)])
	for i in pts.size():
		pts[i] += Vector2(c.x,bar_y)
	draw_colored_polygon(pts,Color("#10213ef7"))
	pts.append(pts[0])
	draw_polyline(pts,S.GOLD if not disabled else S.LINE,1.1,true)
	var fs := 14
	draw_string(S.font(700),Vector2(c.x-w/2,bar_y+5),caption,HORIZONTAL_ALIGNMENT_CENTER,w,fs,S.IVORY if not disabled else S.MIST)
	jewel(self,c+Vector2(0,-r+1),4.5,hue)
