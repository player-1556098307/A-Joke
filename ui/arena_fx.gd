## 一个战斗特效实例。沿施法者到目标的轨迹发射，落点在释放时锁定。
class_name ArenaFX
extends Control

# 0.38 是动画源轨的接触点和常规施法默认值。表现时间一律使用 1× 秒数。
const IMPACT := .38
const INTERVAL := .118
const TRAVEL := .223
const CHAIN:=["日影舞","日晕舞","宇智波流·日晕舞","须佐能乎·螺旋","须佐能乎·九十九"]
const SIGNATURE_TIMES:={
	"千鸟":.50,"千鸟锐枪":.54,"螺旋手里剑":.68,"日影舞":.46,"日晕舞":.45,
	"宇智波流·日晕舞":.45,"须佐能乎·螺旋":.52,"须佐能乎·九十九":.58,
	"火遁·豪龙火":.63,"魔法":.66,"无限剑制":.62,"昼虎":.58,
	"怪力":.57,"原理血戒·断头台":.64,"仙法·真数千手":.74,"仙法·木龙覆花海":.69,
	"圣剑锻造":.54,"仙法·超大玉螺旋丸":.63,"须佐能乎·斩":.51
}
const ULTIMATE_TIMES:={
	"夜凯":1.18,"双龙戏珠":1.26,"明神门":1.10,"于彼方点缀的梦之童话":1.32,
	"漂泊九尾":1.14,"神大罚":1.04,"第七圣典·断罪死":1.26,"麒麟":1.12
}

static func tier(key:String,skill:SkillData=null) -> int:
	if key in ["","普攻"]:return 1
	if key in ULTIMATE_TIMES or (skill and skill.is_limited):return 4
	if key in SIGNATURE_TIMES or (skill and skill.energy_cost>=4):return 3
	return 2

static func contact(key:String,rank:int) -> float:
	match rank:
		1:return .274
		3:return SIGNATURE_TIMES.get(key,.61)
		4:return ULTIMATE_TIMES.get(key,1.06)
	match key:
		"飞雷神","夕象","相位滑剑":return .31
		"治疗","恢复","影分身","分身","仲夏夜之梦":return .26
		"豪火球之术","火遁·豪火球","木龙之术·豪","铁锤":return .46
	return IMPACT

static func segment(first:float,index:int,count:int) -> float:
	# 连招中段逐步加快，末段在重音前留出一点空隙。
	if index==0 or count<3:return first+INTERVAL*index
	return first+INTERVAL*index-.014*maxi(0,index-1)+(.063 if index==count-1 else 0.)

static func defense(result:Dictionary) -> String:
	if result.get("invincible",false):return "无敌"
	if result.get("immune_next_attack",false):return "免伤"
	if result.get("clone_destroyed",false):return "分身挡伤"
	if result.get("counter_stance_triggered",false) or result.get("uchiha_counter_triggered",false):return "招架"
	if result.get("shield_absorbed",0)>0 or result.get("shield_blocked",false):return "护盾"
	return "抵挡"

const ELEMENTS := {
	"vortex":["昼虎","螺旋丸","螺旋手里剑","飞雷神拔除","仙法·超大玉螺旋丸"],
	"spark":["千鸟","千鸟锐枪","麒麟","须佐能乎·九十九","须佐能乎·螺旋","神罚","神大罚","麻痹术"],
	"bloom":["仙法·木龙覆花海","仙法·花树界降临","木龙之术·豪","木龙之术","木人之术","仙法·树界降诞","仙法·真数千手"],
	"ember":["夜凯","双龙戏珠","夕象","豪火球之术","火遁·豪火球","火遁·豪龙火","伪·螺旋剑","斩魂","自爆"],
	"flash":["飞雷神","飞雷神聚","砸钟","明神门","无限剑制","铁锤","圣剑锻造","Around Caliburn"],
	"phase":["日影舞","日晕舞","宇智波流·日晕舞","宇智波流","相位滑剑","怪力","须佐能乎·斩","重劈","破败王者之刃","蛙组手"],
	"nova":["魔法","送你砖石","第七圣典·断罪死","原理血戒·断头台","于彼方点缀的梦之童话","地狱魔杀","仲夏夜之梦"]
}
# 同系技能仍共用音效，专用造型只覆盖画面。
const SIGNATURES:={"昼虎":"pressure","夜凯":"comet","无限剑制":"arsenal","螺旋手里剑":"pinwheel"}
const COLORS := {"vortex":Color("#57c6ff"),"spark":Color("#9382ff"),"bloom":Color("#35ba71"),
	"pressure":Color("#a8ecff"),"comet":Color("#ff372b"),"arsenal":Color("#ffc35c"),"pinwheel":Color("#4ddcff"),
	"ember":Color("#ff4422"),"flash":Color("#ffbf33"),"phase":Color("#31df9f"),"nova":Color("#df71fe")}
const THROWS:={"gargoyle":["stone","#e5ab63"],"sima_yi":["shuttle","#c888ff"]}
const TINT:={
	"飞雷神":Color("#ffcf55"),"日晕舞":Color("#ff913b"),"宇智波流·日晕舞":Color("#ff913b"),
	"原理血戒·断头台":Color("#ff4082"),"麒麟":Color("#70d2ff"),"神大罚":Color("#87bfff"),
	"相位滑剑":Color("#8f8aff"),"怪力":Color("#ff6f88"),"仙法·真数千手":Color("#96e496"),
	"蛙组手":Color("#ffcf64"),"重劈":Color("#ff5329"),"须佐能乎·斩":Color("#65ffe5"),
	"飞雷神聚":Color("#ffd34d"),"飞雷神拔除":Color("#ffc875"),
	"斩魂":Color("#b062fc"),"地狱魔杀":Color("#b942b9"),
	"双龙戏珠":Color("#ff6539"),"于彼方点缀的梦之童话":Color("#ac94ff"),"明神门":Color("#ff9d5d")
}

static func cast_color(key:String,fallback:=Color("#ffbc54")) -> Color:
	if key in TINT:return TINT[key]
	return COLORS.get(visual(key),fallback)

static func element(name_: String) -> String:
	for family in ELEMENTS:
		if name_ in ELEMENTS[family]:
			return family
	return "strike"

static func visual(skill:String) -> String:
	return SIGNATURES[skill] if SIGNATURES.has(skill) else element(skill)

const SUPPORT:=["aura","heal","shield","bell","clone","charge","parry","counter","ward","immune","blink","arsenal"]
var start:Vector2
var end:Vector2
var tone:Color
var kind:String
var elapsed:=0.
var duration:=.53
var delay:=0.
var travel:=.0
var arena:SkyArena
var arrived:bool:
	get:return elapsed+.00001>=delay+travel

func _init(from:Vector2,to:Vector2,color:Color,type:String,offset:=0.) -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	show_behind_parent=true
	start=from
	end=to
	tone=color
	kind=type
	delay=offset
	# 支援与攻击走同一段弹道，自身效果才会直接在原位生效。
	travel=TRAVEL if start.distance_squared_to(end)>16. else 0.
	if type in SUPPORT:duration=.76

func _ready() -> void:
	arena=get_parent() as SkyArena
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)

func _process(delta:float) -> void:
	elapsed+=delta*SettingsManager.anim_speed
	if elapsed>=delay+duration or SettingsManager.reduced_fx or (arena and arena.stage.active):
		hide()
		queue_free()
	elif elapsed>=delay:queue_redraw()

func _draw() -> void:
	var t:=elapsed-delay
	if t<0. or t>=duration:return
	if not arrived:
		var f:=clampf(1.-(travel-t)/.168,0.,1.)
		var head:=start.lerp(end,f)+Vector2.UP*(22.*sin(PI*f))
		_trail(head,start.lerp(head,.56),f)
		return
	var k:=clampf((t-travel)/(duration-travel),0.,1.)
	if kind in SUPPORT:_support(k)
	else:_burst(k)

# 两端不对称的刃锋。直接画三角形，尾帧极小的顶点也无需多边形三角化。
func _tip(a:Vector2,b:Vector2,w:float,c:Color) -> void:
	var side:=a.direction_to(b).orthogonal()*w
	draw_primitive(PackedVector2Array([a-side,a+side,b]),PackedColorArray([c,c,c]),PackedVector2Array())

func _bolt(a:Vector2,b:Vector2,age:float) -> void:
	var path:=PackedVector2Array([a])
	var n:=a.direction_to(b).orthogonal()
	for i in range(1,11):
		path.append(a.lerp(b,i/11.)+n*sin(i*19.57+floorf(age*11.)*6.7)*11.)
	path.append(b)
	draw_polyline(path,Color(tone,.9),5.)
	draw_polyline(path,Color.WHITE,1.8)

func _trail(head:Vector2,tail:Vector2,k:float) -> void:
	var axis:=start.direction_to(end)
	if k>.0:
		_tip(head,tail,6,Color(tone,.73))
		_tip(head,tail,1.9,Color.WHITE)
		if kind=="spark":_bolt(start,head,k)
	match kind:
		"pressure":
			draw_set_transform(head,axis.angle(),Vector2(.32,1.))
			for i in 3:draw_arc(Vector2.LEFT*(29.*i),18.+6.*i,0.,TAU,24,tone,4.)
			draw_set_transform(Vector2.ZERO)
		"comet":
			_tip(head,tail-axis*28.,14.,Color("#621634"))
			_tip(head,tail+axis.orthogonal()*17.,9.,tone)
			_tip(head,tail-axis.orthogonal()*12.,5.,Color("#ffbd6b"))
		"pinwheel":
			_wheel(head,29.,k*11.,tone)
		"ember","bloom":
			for side:float in [-1.,1.]:
				var points:=PackedVector2Array()
				for i in 9:
					var f:=i/8.
					points.append(head.lerp(tail,f)+axis.orthogonal()*side*f*sin(k*6.+f*4.)*17.)
				draw_polyline(points,tone,6.)
			draw_circle(head,15,tone)
			draw_circle(head-axis*3,10,Color("#fff69f"))
		"vortex","nova":
			for i in 5:
				var a:=i*2.4+k*8.
				draw_arc(head,13.+2.*i,a,a+3.8,19,tone if i%2 else Color.WHITE,2.8)
			draw_circle(head,12,Color("#dcffff") if kind=="vortex" else Color("#492486"))
		"seal":
			var d:=axis.orthogonal()
			draw_line(head-axis*14.,head+axis*16.,Color("#15213c"),4.)
			for side:float in [-1.,1.]:_tip(head-axis*4.,head+d*side*10.+axis*9.,2.6,tone)
		_:
			draw_arc(head,13.,k*6.,k*6.+4.9,19,tone,3.)
			_tip(head-axis*9.,head+axis*13.,5.,Color.WHITE)

func _wheel(at:Vector2,r:float,a:float,c:Color) -> void:
	for i in 4:
		var d:=Vector2.from_angle(a+i*PI*.5)
		_tip(at+d*r*.35,at+(d+d.orthogonal()*.54)*r,r*.19,c)
	draw_circle(at,r*.27,Color(Color.WHITE,c.a))

func _burst(k:float) -> void:
	var fade:=1.-k
	var c:=Color(tone,fade)
	var radius:=14.+52.*sqrt(k)
	if kind=="pinwheel":_wheel(end,radius,k*8.,c)
	if kind=="pressure":draw_arc(end,radius*1.28,0.,TAU,33,Color(Color.WHITE,fade),4.)
	if kind=="comet":
		for i in 3:draw_arc(end,radius+6*i,-3.+k*7.+i*.26,.08+k*7.,24,c,5.)
	draw_arc(end,radius,0.,TAU,36,c,2.3)
	if kind in ["vortex","nova","seal"]:
		for i in 4:
			var a:=i*PI*.5+5.*k
			draw_arc(end,radius+i*3.,a,a+1.4,17,Color(Color.WHITE,fade),3.)
	if kind=="spark":_bolt(end-Vector2(36,106),end,k)
	for i in 12:
		var d:=Vector2.from_angle(TAU*i/12.+.23)
		var p:=end+d*radius
		match kind:
			"ember":
				_tip(p,p+Vector2(14.*sin(k*8.+i),-42.*fade),7.*fade,c)
				_tip(p,p+Vector2(4,-28.*fade),3.*fade,Color(Color.YELLOW,fade))
			"bloom":
				_tip(p,p+d*19.+d.orthogonal()*9.,6.*fade,c)
			"flash":
				_tip(p-Vector2(9,54)*fade,p,4.*fade,c)
			_:
				_tip(end+d*radius*.35,p+d*(i%3)*9.,3.7*fade,c if i%3 else Color(Color.WHITE,fade))
	if kind in ["strike","phase"]:
		_tip(end-Vector2(44,-39),end+Vector2(56,-47),8.*fade,c)
		_tip(end-Vector2(44,-39),end+Vector2(56,-47),3.*fade,Color(Color.WHITE,fade))

func _support(k:float) -> void:
	var fade:=sin(k*PI)
	var c:=Color(tone,fade)
	var radius:=34.+16.*fade
	if kind=="arsenal":
		for i in 5:
			var p:=end+Vector2.from_angle(i*TAU/5.+.36)*Vector2(66.,21.)
			_tip(p,p-Vector2(16.,76.)*fade,6.*fade,c)
			draw_line(p-Vector2(26.,23.)*fade,p+Vector2(11.,-28.)*fade,c,3.)
	elif kind=="immune":
		for i in 3:
			var a:=TAU*i/3.+k*1.5
			draw_arc(end,radius*(1.+k*.6),a,a+1.54,16,c,2.)
	elif kind in ["shield","bell","ward"]:
		draw_circle(end,radius,Color(tone,.22*fade))
		draw_arc(end,radius,0.,TAU,7,Color(.03,.13,.31,.67*fade),5.)
		draw_arc(end,radius,0.,TAU,7,c,3.)
		draw_arc(end,radius*.84,0.,TAU,7,c,1.3)
	elif kind in ["parry","counter"]:
		for side:float in [-1.,1.]:
			var d:=Vector2(41*side,38)
			_tip(end-d,end+d,6.*fade,c)
			_tip(end-d,end+d,2.*fade,Color(Color.WHITE,fade))
	elif kind=="clone":
		for side:float in [-1.,1.]:
			draw_arc(end+Vector2.RIGHT*side*(18.+k*39.),36.,k*4.,k*4.+5.1,24,c,3.)
	else:
		draw_set_transform(end+Vector2.DOWN*(31.-k*18.),0.,Vector2(1.,.31))
		draw_arc(Vector2.ZERO,radius,0.,TAU,32,c,3.)
		draw_set_transform(Vector2.ZERO)
	for i in 7:
		var t:=fposmod(k+.28*i,1.)
		var at:=end+Vector2(cos(i*2.34+k*2.)*37.,31.-81.*t)
		if kind=="heal":
			var cross:=PackedVector2Array([at-Vector2(0,6),at+Vector2(0,6),at-Vector2(6,0),at+Vector2(6,0)])
			draw_multiline(cross,Color(.0,.28,.32,.64*fade),5.)
			draw_multiline(cross,c,3.)
		elif kind=="blink":
			at.y=end.y+25.-41.*t
			_tip(at,at+Vector2.UP*43.,3.2*fade,c)
		else:_tip(at,at+Vector2.UP*13.,2.3*fade,c)
