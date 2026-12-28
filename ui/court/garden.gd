extends Node3D

const Forms=preload("res://ui/court/forms.gd")
const GOLD=Color("#efb64c")
const INDIGO=Color("#243453")
const STONE=Color("#cac6bb")
const CHALK=Color("#ede3d3")
const RED=Color("#c53c21")
const WOOD=Color("#71382a")
const BARK=Color("#513130")
const DAY=["晴昼","夕照","星夜","晨光"]
var light:=DirectionalLight3D.new()
var env:=Environment.new()
var sun_mat:=ShaderMaterial.new()
var leaves:=ShaderMaterial.new()
var floor_mat:=ShaderMaterial.new()
var clouds:Array[MeshInstance3D]=[]
var lantern_mat:=StandardMaterial3D.new()
var lamps:Array[OmniLight3D]=[]
var time_of_day:=.065
var seek:=-1.
var cycle:=true
var temple:=false
var eclipse:=0.
var eclipse_goal:=0.
var domain:=0.
var pendulum:Node3D
var candle:StandardMaterial3D
var moon:ShaderMaterial
var wind:=0.
var rng:=RandomNumberGenerator.new()
var clock:=0.
var fabric:=ShaderMaterial.new()
var mobile:=OS.has_feature("mobile")
var _spill:=false
var _exposure:=0.

func _ready() -> void:
	rng.seed=7026
	var world:=WorldEnvironment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("#b4d7fb")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	world.environment=env
	add_child(world)
	add_child(light)
	light.shadow_enabled=true
	light.shadow_bias=.075
	light.shadow_blur=1.8
	light.shadow_opacity=.86
	light.shadow_normal_bias=.52
	light.directional_shadow_max_distance=27 if mobile else 39
	light.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL if mobile else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	light.directional_shadow_blend_splits=true
	light.light_angular_distance=.85
	if not temple:_make_sky()
	var paving:=MeshInstance3D.new()
	paving.name="StoneCourt"
	var plane:=PlaneMesh.new()
	plane.size=Vector2(25,19)
	paving.mesh=plane
	paving.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_mat.shader=preload("res://ui/court/stone.gdshader")
	floor_mat.set_shader_parameter("slab",preload("res://assets/sky/court/slate.png"))
	paving.material_override=floor_mat
	add_child(paving)
	leaves.shader=preload("res://ui/court/grove.gdshader")
	leaves.set_shader_parameter("branches",preload("res://assets/sky/court/maple.png"))
	fabric.shader=preload("res://ui/court/wind_silk.gdshader")
	if temple:
		preload("res://ui/court/sanctum.gd").build(self)
		floor_mat.set_shader_parameter("sanctum",true)
	else:
		_architecture()
		_garden()
	advance(0.,Vector3.ZERO,Vector3.ZERO,Vector3.ZERO)

func _make_sky() -> void:
	sun_mat.shader=preload("res://ui/court/horizon.gdshader")
	sun_mat.set_shader_parameter("peaks",preload("res://assets/sky/court/peaks.png"))
	_quad("MistValley",Vector3(0,-31,-60),Vector2(338,186),sun_mat)
	for i in 13:
		var z:float=-48. if i<7 else -33.
		var w:=rng.randf_range(13,24) if i<7 else rng.randf_range(9,15)
		var mat:=StandardMaterial3D.new()
		mat.albedo_texture=preload("res://assets/sky/court/cloud.png")
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED
		var pos:=Vector3(-49.+(i%7)*16.3,rng.randf_range(-5.,6.),z)
		if i>=7: pos=Vector3(-37.+(i-7)*14.,rng.randf_range(-3.,5.7),z)
		if mobile and i in [0,2,5,7,12]:continue
		var mist:=_quad("Cloud",pos,Vector2(w,w*.262),mat)
		mist.set_meta("origin",pos)
		clouds.append(mist)

func _quad(id: String,at: Vector3,dims: Vector2,mat: Material) -> MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.name=id
	var shape:=QuadMesh.new()
	shape.size=dims
	m.mesh=shape
	m.material_override=mat
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position=at
	add_child(m)
	return m

func period() -> int:
	# 晨昏范围跟随太阳高度与光色，避免月光仍在时过早显示晴天。
	var t:=fposmod(time_of_day,1.)
	if t<.16 or t>=.84:return 0
	if t<.316:return 1
	return 2 if t<.684 else 3

func skip_time() -> void:
	seek=floorf(time_of_day)+(period()+1.)*.25
	if seek<=time_of_day:seek+=1.

# 天色更新后再压暗环境光。石板和角色共用当前技能的光源和衰减。
func update_source(point:Vector3,hue:Color,strength:float,exposure:float) -> void:
	light.light_energy*=1.-.42*exposure
	env.ambient_light_energy*=1.-.48*exposure
	if _exposure!=exposure:
		_exposure=exposure
		if not temple:sun_mat.set_shader_parameter("exposure",exposure)
	if strength>0. or _spill:
		_spill=strength>0.
		floor_mat.set_shader_parameter("spill",Vector4(point.x,point.z,point.y,strength))
		if _spill:floor_mat.set_shader_parameter("spill_tint",hue)

func advance(dt: float, vortex: Vector3, shock: Vector3, pulse: Vector3) -> void:
	clock+=dt
	if seek>=0.:
		time_of_day=move_toward(time_of_day,seek,dt*.164)
		if is_equal_approx(time_of_day,seek): seek=-1.
	elif cycle:
		time_of_day+=dt/124.
	domain=move_toward(domain,0.,dt*.36)
	eclipse=move_toward(eclipse,eclipse_goal,dt*1.61)
	var night:=.8
	var warm:=.65
	if temple:
		moon.set_shader_parameter("eclipse",eclipse)
		moon.set_shader_parameter("clock",clock)
		floor_mat.set_shader_parameter("eclipse",eclipse)
		pendulum.rotation.z=clock*.14
		candle.emission=Color("#ffaf53").lerp(Color("#ff3728"),eclipse)
		candle.emission_energy_multiplier=.96+.15*sin(clock*3.1)
		env.ambient_light_color=Color("#a490d8").lerp(Color("#ca747d"),eclipse)
		env.ambient_light_energy=.79
		light.position=Vector3(-4.+2.1*sin(clock*.125),9.,-10.)
		light.light_color=Color("#8aaaff").lerp(Color("#ff5740"),eclipse)
		light.light_energy=.88
	else:
		var phase:=time_of_day*TAU
		var height:=cos(phase)
		var sun_x:=sin(phase)
		night=maxf(1.-smoothstep(-.68,-.02,height),smoothstep(0.,.36,domain))
		warm=1.-smoothstep(.04,.82,absf(height))
		light.position=Vector3(11.*sun_x-4.,4.3+absf(height)*8.4,-4.4-2.*height)
		light.light_energy=lerpf(.65,1.04,warm)*(1.-night*.5)
		light.light_color=Color("#fff3d5").lerp(Color("#ff9648"),warm).lerp(Color("#95b2ff"),night)
		env.ambient_light_color=Color("#a6bde5").lerp(Color("#be97bc"),warm).lerp(Color("#677dca"),night)
		env.ambient_light_energy=lerpf(.76,.52,night)
		var sun_uv:=Vector2(.449+.079*sun_x,.234+.17*(1.-absf(height)))
		sun_mat.set_shader_parameter("sun_uv",sun_uv)
		sun_mat.set_shader_parameter("warmth",warm)
		sun_mat.set_shader_parameter("night",night)
		sun_mat.set_shader_parameter("clock",clock)
		var cloud_color:=Color("#fff7ea").lerp(Color("#ffbd98"),warm).lerp(Color("#7881c8"),night)
		cloud_color*=1.-.19*_exposure
		var distant:=cloud_color*Color("#d7e7ff")
		for i in clouds.size():
			var c:=clouds[i]
			var initial: Vector3=c.get_meta("origin")
			var speed:=.89 if initial.z< -40 else 1.48
			c.position.x=wrapf(initial.x+clock*speed,-62.,62.)
			c.position.y=initial.y+.27*sin(clock*.28+i)
			c.material_override.albedo_color=Color(distant,.7) if initial.z< -40 else Color(cloud_color,.82)
		lantern_mat.emission_energy_multiplier=.52+1.65*night+.11*sin(clock*2.2)
	light.look_at(Vector3.ZERO)
	wind=.14+.09*sin(clock*1.36)+.1*sin(clock*.64)+.4*pow(.5+.5*sin(clock*.92),6.)
	for mat in [leaves,fabric]:
		mat.set_shader_parameter("clock",clock)
		mat.set_shader_parameter("gust",wind)
		mat.set_shader_parameter("ripple",pulse)
	leaves.set_shader_parameter("sunlight",1.-night)
	floor_mat.set_shader_parameter("clock",clock)
	floor_mat.set_shader_parameter("night",night)
	floor_mat.set_shader_parameter("chakra",vortex)
	floor_mat.set_shader_parameter("impact",shock)
	for lamp in lamps:
		lamp.light_energy=(.7*warm+night)*(.94+.045*sin(clock*4.18+lamp.position.x))
		lamp.visible=lamp.light_energy>.025

func _architecture() -> void:
	var stone:=Forms.new()
	var fire:=Forms.new()
	stone.block(Vector3(0,-.8,0),Vector3(25.1,1,19.1),INDIGO)
	for side in [-1.,1.]:
		for i in 6:
			_rail(stone,Vector3(side*(i*2.+1),0,-7.85),0.)
		for i in 7:
			_rail(stone,Vector3(side*9.3,0,i*2.-6.8),PI*.5)
		for x in [3.,7.9]:
			_lantern(stone,fire,Vector3(side*x,0,-6.95),.94 if x==3 else 1.25)
		for z in [2.2,-5.15]:
			_lantern(stone,fire,Vector3(side*8.76,0,z),1.03)
		_streamer(stone,Vector3(7.43*side,0,-6.26),side)
		_streamer(stone,Vector3(9.12*side,0,-.46),side)
		stone.block(Vector3(side*10,.074,.6),Vector3(1.2,.145,16.8),STONE)
	stone.finish(self,"IvoryBalustrade")
	lantern_mat.albedo_color=Color("#ffe7a7")
	lantern_mat.emission_enabled=true
	lantern_mat.emission=Color("#ff9c41")
	fire.finish(self,"Lanterns",lantern_mat)
	_gates()

func _rail(f: Forms,at: Vector3,angle: float) -> void:
	var b:=Basis(Vector3.UP,angle)
	f.block(at+Vector3.UP*.1,Vector3(2,.2,.52),STONE,b)
	f.block(at+Vector3.UP*.23,Vector3(2,.085,.55),CHALK,b)
	f.block(at+Vector3.UP*.38,Vector3(2,.185,.18),RED,b)
	f.block(at+Vector3.UP*.8,Vector3(2.04,.11,.165),WOOD,b)
	f.block(at+Vector3.UP*.885,Vector3(2.04,.083,.22),RED,b)
	var p:=at+b.x
	f.block(p+Vector3.UP*.56,Vector3(.205,.98,.22),RED)
	f.block(p+Vector3.UP*.63,Vector3(.229,.08,.241),GOLD)
	f.block(p+Vector3.UP*.329,Vector3(.255,.16,.255),INDIGO)
	f.post(p+Vector3.UP*1.02,.11,.188,.119,INDIGO,8)
	f.post(p+Vector3.UP*1.13,.19,.135,.017,GOLD,8)
	for u in [-.485,0.,.485]:
		f.block(at+Vector3.UP*.617+b.x*u,Vector3(.069,.39,.083),RED,b)

func _lantern(f: Forms, fire: Forms, p: Vector3, s: float) -> void:
	if absf(p.x)<=3.1 or (not mobile and p.z>1.):
		var lamp:=OmniLight3D.new()
		lamp.position=p+Vector3.UP*1.41*s
		lamp.light_color=Color("#ff9a38")
		lamp.omni_range=3.65
		lamp.omni_attenuation=.93
		lamps.append(lamp)
		add_child(lamp)
	f.post(p,.18*s,.49*s,.397*s,INDIGO,8)
	f.post(p+Vector3.UP*.18*s,.16*s,.39*s,.263*s,STONE,8)
	f.post(p+Vector3.UP*.34*s,.64*s,.153*s,.124*s,STONE,8)
	f.post(p+Vector3.UP*.94*s,.145*s,.19*s,.45*s,CHALK,8)
	f.post(p+Vector3.UP*1.085*s,.082*s,.457*s,.42*s,INDIGO,8)
	var c:=p+Vector3.UP*1.407*s
	fire.block(c,Vector3(.469,.51,.469)*s,Color.WHITE)
	for i in [-1.,1.]:
		for j in [-1.,1.]:
			f.block(c+Vector3(.25*i,0,.25*j)*s,Vector3(.069,.55,.069)*s,WOOD)
		f.block(c+Vector3(0,0,.25*i)*s,Vector3(.522,.047,.05)*s,WOOD)
		f.block(c+Vector3(.25*i,0,0)*s,Vector3(.05,.047,.522)*s,WOOD)
	f.post(p+Vector3.UP*1.63*s,.1*s,.57*s,.58*s,GOLD,6)
	f.post(p+Vector3.UP*1.73*s,.245*s,.62*s,.136*s,INDIGO,6)
	f.post(p+Vector3.UP*1.97*s,.152*s,.135*s,.025*s,GOLD)

func _gates() -> void:
	var f:=Forms.new()
	f.block(Vector3(0,-.27,0),Vector3(7.66,.55,3.5),STONE)
	f.block(Vector3(0,-.64,0),Vector3(7.81,.19,3.58),GOLD)
	f.block(Vector3(0,-1.52,0),Vector3(7.69,1.61,3.52),INDIGO)
	for i in 7:
		f.block(Vector3(0,-.16-i*.22,1.97+i*.412),Vector3(4.11,.3,.43),CHALK)
	for side in [-1.,1.]:
		var foot:=Vector3(2.32*side,0,0)
		f.pole(foot,Vector3(2.08*side,5.73,0),.265,.21,RED,16)
		f.post(foot,.72,.34,.32,INDIGO,12)
		f.post(foot+Vector3.UP*.72,.125,.328,.302,GOLD)
		f.block(Vector3(side*2.11,5.57,0),Vector3(.84,.22,.81),INDIGO)
		f.block(Vector3(side*3.03,4.63,0),Vector3(.16,.29,.324),GOLD)
	f.block(Vector3(0,4.63,0),Vector3(6.1,.265,.32),RED)
	f.block(Vector3(0,5.18,0),Vector3(.58,1.1,.38),RED)
	f.block(Vector3(0,5.22,.256),Vector3(.75,1.13,.145),GOLD)
	f.block(Vector3(0,5.22,.346),Vector3(.62,1.,.07),INDIGO)
	f.ring(Vector3(0,5.22,.391),.24,.05,GOLD,Vector3.BACK)
	for i in range(-8,8):
		var x:float=(i+.5)*.49
		var b:=Basis(Vector3.BACK, .012*x*x*x*.38)
		var base:=Vector3(x,5.805+.002*x*x*x*x,0)
		f.block(base,Vector3(.51,.39,.68),RED,b)
		f.block(base+Vector3.UP*.217,Vector3(.52,.08,.74),GOLD,b)
		f.block(base+Vector3.UP*.325,Vector3(.53,.185,.86),INDIGO,b)
	for i in 16:
		var x:=i*.25-2.
		var p:=Vector3(x,4.01+.12*x*x,.12)
		f.pole(p,Vector3(x+.25,4.01+.12*(x+.25)*(x+.25),.12),.055,.055,Color("#e8b76b"),6)
		if i%3==2:
			f.block(p-Vector3.UP*.24,Vector3(.174,.36,.052),CHALK,Basis(Vector3.BACK,.3))
	var gate:=f.finish(self,"Sanctuary")
	var second:=gate.duplicate() as MeshInstance3D
	add_child(second)
	gate.position=Vector3(7.4,-1.25,-13.6)
	gate.rotation.y=-.291
	second.position=Vector3(-10.7,-1.55,-17.4)
	second.rotation.y=.56

func _streamer(f: Forms,foot: Vector3,side: float) -> void:
	var y:=3.97 if foot.z< -4 else 3.3
	f.post(foot,.25,.32,.23,STONE,8)
	f.post(foot,y,.069,.069,INDIGO)
	var top:=foot+Vector3.UP*y
	f.post(top,.27,.122,.008,GOLD)
	f.block(top+Vector3(.46*side,-.204,0),Vector3(1.39,.088,.094),GOLD)
	var banner:=PlaneMesh.new()
	banner.size=Vector2(.884,2.44)
	banner.orientation=PlaneMesh.FACE_Z
	banner.subdivide_width=8
	banner.subdivide_depth=20
	var flag:=MeshInstance3D.new()
	flag.mesh=banner
	flag.name="Silk"
	flag.material_override=fabric
	flag.position=top+Vector3(.545*side,-1.43,0)
	flag.extra_cull_margin=1.
	add_child(flag)

func _garden() -> void:
	var trunk:=Forms.new(311)
	var foliage:=Forms.new()
	for side in [-1.,1.]:
		_tree(trunk,foliage,Vector3(9.32*side,0,-2.64),side,.925,0 if side<0 else 2)
		_tree(trunk,foliage,Vector3(10.38*side,0,5.28),side,.89,2 if side<0 else 0)
		_tree(trunk,foliage,Vector3(12.8*side,-1.8,-9.23),side,1.19,1)
		for i in 22:
			# 最内侧叶片也应避开后排角色，矮灌木从侧栏杆外沿起种。
			var point:=Vector3(side*rng.randf_range(9.30,10.1),-.16,rng.randf_range(-6.,6.))
			for j in 3:
				var end:=point+Vector3(rng.randf_range(-.35,.35),rng.randf_range(.27,.82),rng.randf_range(-.3,.3))
				_spray(foliage,end,Vector2(rng.randf_range(.85,1.91),rng.randf_range(.6,1.2)),3)
	for i in 50:
		var bush:=Vector3(rng.randf_range(-11.,11.),rng.randf_range(.03,.54),-8.35)
		_spray(foliage,bush,Vector2(1.88,1.36),3 if i%4 else 2)
	trunk.finish(self,"OldMaples")
	foliage.finish(self,"RustlingCanopy",leaves)

func _tree(f: Forms,crown: Forms,base: Vector3,side: float,s: float,variant: int) -> void:
	var mid:=base+Vector3(-.61*side,1.8,.13)*s
	var fork:=mid+Vector3(.16*side,1.41,.04)*s
	f.pole(base-Vector3.UP*.25,mid,.65*s,.381*s,BARK,11)
	f.pole(mid-Vector3.UP*.17,fork,.432*s,.284*s,BARK.lightened(.028),10)
	for j in 8:
		var dir:=Vector3(cos(j*2.4),0,sin(j*2.4))
		f.pole(base+dir*1.38*s,base+Vector3.UP*.67*s,.043*s,.32*s,BARK,7)
	# 树干上的结绳和纸垂给微风、落日留下高反差参照。
	for i in 3:
		var a:=base.lerp(mid,.68+i*.052)
		f.pole(a,a+base.direction_to(mid)*.098*s,.54*s,.535*s,Color("#d59751"),18)
	for i in 4:
		var dir:=Vector3.FORWARD.rotated(Vector3.UP,i*.96-1.56)
		var p:=base.lerp(mid,.69)+dir*.534*s
		var b:=Basis(Vector3.UP,i*.96-1.56)
		for j in 3:
			f.block(p+Vector3.DOWN*.13*j*s,Vector3(.12,.189,.019)*s,CHALK,b*Basis(Vector3.BACK,.52 if j%2==0 else -.52))
	for i in 8:
		var ang:=float(i)*2.404+.3
		var dir:=Vector3(cos(ang)-side*.37,0,sin(ang))
		var bend:=fork+dir*s*rng.randf_range(.92,1.57)+Vector3.UP*rng.randf_range(.19,1.78)*s
		f.pole(fork-Vector3.UP*.14,bend,.247*s,.147*s,BARK,8)
		for j in 3:
			var twig:=dir.rotated(Vector3.UP,(j-1)*.524)
			var tip:=bend+twig*rng.randf_range(.87,1.79)*s+Vector3.UP*rng.randf_range(.34,1.43)*s
			f.pole(bend-.1*dir,tip,.15*s,.044*s,BARK,7)
			for k in 4:
				var center:=tip+Vector3(rng.randf_range(-.84,.84),rng.randf_range(-.23,.64),rng.randf_range(-.64,.64))*s
				var dims:=Vector2(rng.randf_range(1.9,3.19),rng.randf_range(1.49,2.46))*s
				if not mobile or k<2:_spray(crown,center,dims,variant if k!=0 else 1)

func _spray(f: Forms,center: Vector3,dimensions: Vector2,index: int) -> void:
	var basis:=Basis.from_euler(Vector3(rng.randf_range(-1.32,-.15),rng.randf_range(-1.1,1.1),rng.randf_range(-.55,.55)))
	var dx:=basis.x*dimensions.x*.5
	var dy:=basis.y*dimensions.y*.5
	var uv:=Rect2((index%2)*.5+.006,(index/2)*.5+.006,.488,.488)
	f.quad(center-dx+dy,center+dx+dy,center+dx-dy,center-dx-dy,basis.z,Color.WHITE.darkened(rng.randf_range(0,.24)),uv)
