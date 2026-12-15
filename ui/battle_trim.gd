## 天空竞技场和尖塔共用的星盘装饰。只绘制，输入由相邻按钮处理。
class_name BattleTrim
extends Control

const S = preload("res://ui/sky_theme.gd")
const LIGHT := Color("#fff1c9")
const DARK := Color("#0a1832f5")
var tower := false
var player: PlayerState
var remaining := 0.0
var total := 0.0
var safe := Rect2()
var _clock := 0.0

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	var tick := int(_clock*18)
	_clock += delta
	if int(_clock*18) != tick:
		queue_redraw()

func _draw() -> void:
	if not safe.has_area():
		return
	var base := Color("#2a1223") if tower else Color("#081e3d")
	var shine := Color("#e89975") if tower else Color("#87deef")
	var x := safe.position.x
	var y := safe.position.y
	var trail := Color(base,0)
	# 只压低画面边缘的明度，保留场地的天空、光线和材质。
	_fade(0,86+y,Color(base,0.64),trail)
	_fade(safe.end.y-130,size.y,trail,Color(base,0.66))
	var round_c := Vector2(x+45,y+40)
	_ribbon(round_c+Vector2(68,0),182,31,base,S.GOLD)
	BattleOrb.gilt(self,round_c,31)
	_star_ticks(round_c,34,shine)
	# 中央提示卷轴的两端渐隐，时间在下缘流逝。
	var banner := Vector2(safe.get_center().x,y+31)
	_ribbon(banner,314,39,base,S.GOLD)
	var pulse := 0.5 + sin(_clock*2.5)*0.25
	for dir in [-1,1]:
		var e := banner + Vector2(dir*157,0)
		S.compass(self,e,8,Color(S.GOLD,0.8+pulse*0.24))
		BattleOrb.jewel(self,e+Vector2(dir*15,0),3.5,shine)
	if remaining>0 and total>0:
		var ratio := clampf(remaining/total,0,1)
		var line_y := banner.y+20
		var a := Vector2(banner.x-121,line_y)
		draw_line(a,a+Vector2(242,0),S.INK,4,true)
		draw_line(a,a+Vector2(242*ratio,0),S.RUBY if remaining<5 else S.GOLD,2,true)
		S.compass(self,a+Vector2(242*ratio,0),5,LIGHT)
	if player:
		_local(Vector2(x+61,safe.end.y-57),base,shine)
	if not SettingsManager.reduced_fx:
		for i in 24:
			var t := fmod(i*.61+_clock*(.029+i%3*.007),1.0)
			var px := 0.15*(0.5+0.5*sin(i*1.75+0.1*_clock))
			if i%2: px = 1-px
			var p := Vector2(px*size.x,(1-t)*size.y)
			var c := Color(shine if tower else LIGHT,0.85*sin(t*PI))
			draw_circle(p,1.0+(i%3)*0.55,c,true,-1,true)

func _fade(top: float, bottom: float, a: Color, b: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(0,top),Vector2(size.x,top),Vector2(size.x,bottom),Vector2(0,bottom)]),PackedColorArray([a,a,b,b]))

func _ribbon(c: Vector2, w: float, h: float, fill: Color, edge: Color) -> void:
	var d := w/2
	var hh := h/2
	var p := PackedVector2Array([c+Vector2(-d,0),c+Vector2(18-d,-hh),c+Vector2(d-18,-hh),c+Vector2(d,0),c+Vector2(d-18,hh),c+Vector2(18-d,hh)])
	draw_polygon(p,PackedColorArray([Color(fill,.68),Color(fill,.9),Color(fill,.9),Color(fill,.68),Color(fill,.94),Color(fill,.94)]))
	p.append(p[0])
	draw_polyline(p,Color(edge,.89),1.15,true)
	for dy in [-1,1]:
		draw_line(c+Vector2(-d+25,dy*(hh-3)),c+Vector2(d-25,dy*(hh-3)),Color(edge,.32),.8,true)

func _star_ticks(c: Vector2, r: float, tint: Color) -> void:
	var phase := 0.0 if SettingsManager.reduced_fx else _clock * 0.08
	for i in 4:
		var angle := phase+i*PI/2
		draw_arc(c,r,angle+.09,angle+1.48,24,Color(LIGHT,.65),1,true)
		BattleOrb.jewel(self,c+Vector2.from_angle(angle)*r,4,tint)

func _local(c: Vector2, base: Color, accent: Color) -> void:
	var p := player
	var portrait := p.character.alternate_portrait if p.gate_count>=8 and p.character.alternate_portrait else p.character.portrait
	var title := p.character.character_name
	var w := 226.0
	var y := c.y
	var x := c.x
	var ends := PackedVector2Array([c+Vector2(0,-38),c+Vector2(w,-38),c+Vector2(w-13,2),c+Vector2(0,2)])
	draw_polygon(ends,PackedColorArray([base,Color(base,.65),Color(base,.84),base]))
	draw_line(c+Vector2(16,-38),c+Vector2(w,-38),Color(S.GOLD,.82),1.2,true)
	var bar := Rect2(x+36,y-12,171,9)
	draw_rect(bar.grow(2),DARK)
	var life := p.hp / maxf(p.get_max_hp(),1)
	bar.size.x *= clampf(life,0,1)
	var tint := S.JADE if life > 0.33 else S.RUBY
	draw_rect(bar,tint)
	draw_line(bar.position,bar.position+Vector2(bar.size.x,0),Color(1,1,1,.7),1.6)
	var title_font := S.font(700)
	var compact := 13 if title.length() > 9 else 15
	draw_string(title_font,Vector2(x+48,y-18),title,HORIZONTAL_ALIGNMENT_LEFT,166,compact,S.IVORY)
	var hp_text := "%s / %s" % [str(p.hp).trim_suffix(".0"),str(p.get_max_hp()).trim_suffix(".0")]
	draw_string_outline(title_font,Vector2(x+47,y+16),hp_text,HORIZONTAL_ALIGNMENT_LEFT,100,14,4,S.NIGHT)
	draw_string(title_font,Vector2(x+47,y+16),hp_text,HORIZONTAL_ALIGNMENT_LEFT,100,14,S.IVORY)
	BattleOrb.gilt(self,c,42)
	if portrait:
		var aspect := portrait.get_size()
		var square := Vector2.ONE * minf(aspect.x,aspect.y)/aspect
		BattleOrb.round_art(self,portrait,c,36,Rect2((Vector2.ONE-square)*0.5,square))
	_star_ticks(c,45,accent)
	_ribbon(c+Vector2(5,37),63,22,base,S.GOLD)
	draw_string(title_font,c+Vector2(-25,42),"%d 气" % p.energy,HORIZONTAL_ALIGNMENT_CENTER,60,13,LIGHT)
