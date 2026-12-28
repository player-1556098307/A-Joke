## 尖塔共用庭院的空间和光源，柱廊、星盘、窗光与烛火单独建模。
extends RefCounted

const Forms=preload("res://ui/court/forms.gd")
const STONE=Color("#48415e")
const DARK=Color("#252039")
const BRONZE=Color("#b76e37")
const GOLD=Color("#ffca77")

static func build(yard:Node3D) -> void:
	yard.moon=ShaderMaterial.new()
	yard.moon.shader=preload("res://ui/court/glass.gdshader")
	# Web 首包只加载脚本。进入塔战后才挂载这两张塔内纹理。
	yard.moon.set_shader_parameter("nave",load("res://assets/sky/stages/spire_nave.png"))
	yard.moon.set_shader_parameter("blood",load("res://assets/sky/stages/spire_eclipse.png"))
	yard._quad("RoseWindow",Vector3(0,1.4,-13.),Vector2(56,16),yard.moon)
	var masonry:=Forms.new(823)
	var gold:=Forms.new()
	var flames:=Forms.new()
	for i in 4:
		masonry.block(Vector3(0,i*.24,-8.2-i*.81),Vector3(28,.21,.89),STONE)
		masonry.block(Vector3(0,i*.24+.11,-7.83-i*.81),Vector3(28,.02,.08),BRONZE)
	for side in [-1,1]:
		for i in 5:
			var at:=Vector3(side*9.22,0,-6.8+i*3.34)
			_column(masonry,at)
			_candles(masonry,flames,at-Vector3(side*.48,0,0))
		for i in 3:
			var x:float=side*(3.89+i*4.35)
			_column(masonry,Vector3(x,0,-8.65))
			_candles(masonry,flames,Vector3(x,.19,-7.28))
			yard._streamer(masonry,Vector3(x,.32,-8.01),side)
		for x in [1.1,5.33,6.4]:
			_candles(masonry,flames,Vector3(side*x,.42,-8.89))
		for z in [-6.6,.9]:
			var lamp:=OmniLight3D.new()
			lamp.position=Vector3(side*(4. if z<0. else 7.9),1.22,z)
			lamp.light_color=Color("#ff8d39")
			lamp.omni_range=4.9
			yard.add_child(lamp)
			yard.lamps.append(lamp)
		var last:=Vector3(side*3.88,2.24,-8.6)
		for i in 10:
			var a:=float(i+1)*PI/20.
			var next:=Vector3(side*3.88*cos(a),2.24+4.51*sin(a),-8.6)
			masonry.pole(last,next,.21,.21,BRONZE,8)
			masonry.pole(last+Vector3.UP*.29,next+Vector3.UP*.29,.29,.29,STONE,8)
			last=next
	masonry.finish(yard,"Cloister")
	yard.candle=StandardMaterial3D.new()
	yard.candle.emission_enabled=true
	flames.finish(yard,"Candles",yard.candle)
	for r in [.83,1.46,1.59]:
		gold.ring(Vector3.ZERO,r,.043,GOLD,Vector3.BACK,80)
	for i in 16:
		var rot:=Basis(Vector3.BACK,TAU*i/16.)
		var length:=1.41 if i%4==0 else (.95 if i%2==0 else .47)
		gold.pole(rot.y*.47,rot.y*(.47+length),length*.106,.008,GOLD,4)
		gold.block(rot.y*1.49,Vector3(.095,.095,.095),GOLD,rot*Basis(Vector3.BACK,.785))
	gold.pole(Vector3(0,-.47,0),Vector3.ZERO,.012,.28,BRONZE,6)
	gold.pole(Vector3.ZERO,Vector3(0,.47,0),.28,.012,GOLD,6)
	yard.pendulum=gold.finish(yard,"Astrolabe")
	yard.pendulum.position=Vector3(0,3.32,-8.654)
	yard.pendulum.material_override.emission_enabled=true
	yard.pendulum.material_override.emission=Color("#db7528")
	yard.pendulum.material_override.emission_energy_multiplier=.65

static func _column(f:Forms,p:Vector3) -> void:
	for seg in [[0.,.34,.91,.83,DARK],[.34,.18,.85,.65,BRONZE],[.52,1.,.65,.47,STONE],
			[1.52,.14,.57,.58,GOLD],[1.66,5.,.54,.48,STONE],[6.6,.35,.52,.83,BRONZE]]:
		f.post(p+Vector3.UP*seg[0],seg[1],seg[2],seg[3],seg[4],10)
	for i in 8:
		f.post(p+Vector3.UP*1.63+Vector3.BACK.rotated(Vector3.UP,i*PI*.25)*.506,5.,.047,.038,BRONZE,6)

static func _candles(f:Forms,g:Forms,p:Vector3) -> void:
	f.post(p,.83,.235,.084,BRONZE,8)
	f.post(p+Vector3.UP*.81,.14,.12,.46,GOLD,8)
	for i in range(-1,2):
		var a:=p+Vector3(i*.237,.939,0)
		var h:=.62 if not i else .37
		f.post(a,h,.09,.083,Color("#ffe6bd"),8)
		g.post(a+Vector3.UP*h,.241,.072,.002,GOLD,6)
