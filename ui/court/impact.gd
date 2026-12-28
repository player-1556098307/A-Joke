## 轨迹、命中与召唤纹样共用三批网格，战斗时只上传各目标的时相与姿态。
extends Node3D

const Forms=preload("res://ui/court/forms.gd")
const CYAN:=Color("#4ee9ff")
const SUN:=Color("#ffd445")
const FLIGHT:=.168
const INTERCEPT:=["ward","immune","parry"]
const ICON:={"storm":0,"pressure":1,"dragon":2,"twin":2,"palms":4,"moth":5,"dusk":5,"gate":6,"verdict":7,
	"timber":12,"unseal":13,"toad":14,"cleave":15}
# 与 brush.gdshaderinc 内的材质编号对应。
const FAMILY:=["strike","ember","spark","bloom","phase","nova","flash","vortex","seal","blink",
	"shield","heal","clone","charge","parry","ward","counter","bell","pressure","comet","arsenal","pinwheel",
	"immune","wake","lance","storm","thunder","dragon","twin","piston","prism","moth","forge","blessing",
	"gate","petals","palms","chime","sever","verdict","crush","rift","shadow","solar","coil","barrage",
	"roar","claw","eclipse","drill","giant","dusk","reap","spring","abyss","rewind","pinion",
	"inscribe","unseal","timber","toad","cleave","drawcut"]
# 造型只在渲染层分流。抵挡、声音和致命确认使用游戏日志给出的原始类别。
const MOTIF:={
	"送你砖石":"prism","须佐能乎·斩":"drawcut","宇智波流":"rift","反馈":"crush","破败王者之刃":"reap",
	"飞雷神聚":"inscribe","飞雷神拔除":"unseal","木人之术":"timber","蛙组手":"toad","重劈":"cleave",
	"千鸟":"pinion","千鸟锐枪":"lance","麒麟":"storm","神大罚":"thunder","火遁·豪龙火":"dragon",
	"双龙戏珠":"twin","夕象":"piston","魔法":"prism","于彼方点缀的梦之童话":"moth",
	"圣剑锻造":"forge","Around Caliburn":"blessing","仲夏夜之梦":"dusk","明神门":"gate",
	"仙法·木龙覆花海":"petals","仙法·花树界降临":"petals","仙法·真数千手":"palms","砸钟":"chime",
	"原理血戒·断头台":"sever","第七圣典·断罪死":"verdict","铁锤":"crush","怪力":"crush",
	"相位滑剑":"rift","斩魂":"reap","日影舞":"shadow","宇智波流·日晕舞":"solar","日晕舞":"solar",
	"须佐能乎·螺旋":"coil","须佐能乎·九十九":"barrage","伪·螺旋剑":"drill","仙法·超大玉螺旋丸":"giant",
	"回春":"spring","地狱魔杀":"abyss","别天神":"rewind"
}

static func motif(kind:String,key:String) -> String:
	if kind in INTERCEPT or kind in ["clone","wake"]:return kind
	if kind=="heal" and key!="回春":return kind
	if key=="漂泊九尾":return {"ember":"roar","phase":"claw","nova":"eclipse"}.get(kind,kind)
	return MOTIF.get(key,kind)

var wind:=preload("res://ui/court/wind.gd").new()
var blade:MeshInstance3D
static var _relics:={}
var relic:=MeshInstance3D.new()
var grant:=MeshInstance3D.new()
var orb:=MeshInstance3D.new()
var halo:=MeshInstance3D.new()
var lantern:=OmniLight3D.new()
var volley:MultiMesh
var impact:MultiMesh
const WEB_LAYERS:={
	"shield":"restore","bell":"restore","blessing":"restore","heal":"restore","spring":"restore","rewind":"restore","gate":"restore","chime":"restore","forge":"restore",
	"bloom":"crush","petals":"crush","palms":"crush","timber":"crush","toad":"crush","crush":"crush","cleave":"crush","drawcut":"crush",
	"pressure":"force","piston":"force","roar":"force","comet":"force","twin":"force","pinwheel":"force","wake":"force","ember":"force","dragon":"force",
	"storm":"volt","thunder":"volt","pinion":"volt","spark":"volt","lance":"volt",
	"reap":"slash","abyss":"slash","sever":"slash","rift":"slash","claw":"slash","solar":"slash","shadow":"slash","barrage":"slash","coil":"slash","drill":"slash","phase":"slash","arsenal":"slash",
	"prism":"night","moth":"night","dusk":"night","eclipse":"night","nova":"night","verdict":"night","flash":"night","vortex":"night","giant":"night",
}
var _split:=OS.has_feature("web") and ResourceLoader.exists("res://ui/court/impact-common.gdshader")
var _layers:={}
var _active:={}
var invocation:MultiMesh
var _drawn:=0
var _prime:=not OS.has_feature("web") and not OS.has_feature("mobile") and DisplayServer.get_name()!="headless"
var field:ArrayMesh
var floor_material:ShaderMaterial
var shots:Array[Dictionary]=[]
var pulses:Array[Dictionary]=[]
var ghosts:Array[Echo]=[]
var _spare:Array[Echo]=[]
var wave:=Vector3(0,0,1)
var gust:=Vector3.ZERO
var focus:=Vector3.ZERO
var shock_age:=10.
var shock_at:=Vector3.ZERO
var lamp_strength:=0.
var light_kind:=""
var light_age:=10.
var light_span:=1.
var radius:=0.

func _ready() -> void:
	add_child(wind)
	volley=_batch("Trails",(load("res://ui/court/volley-common.gdshader") as Shader) if _split else preload("res://ui/court/volley.gdshader"),_ribbons(12,12)).multimesh
	impact=_batch("Impacts",(load("res://ui/court/impact-common.gdshader") as Shader) if _split else preload("res://ui/court/impact.gdshader"),_ribbons(17,26)).multimesh
	field=impact.mesh
	var grid:=PlaneMesh.new()
	grid.orientation=PlaneMesh.FACE_Z
	grid.size=Vector2.ONE
	grid.subdivide_width=19
	grid.subdivide_depth=11
	var sheet:=_batch("Invocations",preload("res://ui/court/invocation.gdshader"),grid)
	invocation=sheet.multimesh
	sheet.material_override.render_priority=1
	# 只在三维战场建场时读入，简化模式和无场景的服务端不占这些图集的纹理内存。
	sheet.material_override.set_shader_parameter("spirits",load("res://assets/sky/court/invocations.png"))
	sheet.material_override.set_shader_parameter("rites",load("res://assets/sky/court/rites.png"))
	sheet.material_override.set_shader_parameter("accents",load("res://assets/sky/court/accents.png"))
	sheet.material_override.set_shader_parameter("techniques",load("res://assets/sky/court/techniques.png"))
	var f:=Forms.new()
	f.pole(Vector3(-.51,0,0),Vector3(.05,0,0),.046,.046,Color("#362938"))
	f.pole(Vector3(-.04,0,0),Vector3(.62,0,0),.112,.006,Color("#393a5c"),4)
	f.ring(Vector3(-.575,0,0),.106,.032,SUN,Vector3.BACK)
	for k in [-1.,1.]:
		f.pole(Vector3(-.13,0,0),Vector3(.17,.19*k,0),.069,.009,SUN,5)
		f.pole(Vector3(.15,.18*k,0),Vector3(.37,.172*k,0),.056,.003,Color("#4d5269"),4)
	blade=f.finish(self,"Trident")
	blade.hide()
	if _relics.is_empty():
		for form in ["chime","prism","forge","stone","shuttle"]:_relics[form]=Forms.new().relic(form)
		_relics.arsenal=Forms.new().arsenal(_relics.forge)
	# 圣剑锻造与获得免费施法的角色同帧出手，两件法器的时钟独立。
	for prop:MeshInstance3D in [relic,grant]:
		var metal:=ShaderMaterial.new()
		metal.shader=preload("res://ui/court/relic.gdshader")
		prop.material_override=metal
		prop.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(prop)
		prop.hide()
	var globe:=SphereMesh.new()
	globe.radial_segments=32
	globe.rings=16
	globe.radius=1.
	globe.height=2.
	orb.mesh=globe
	var energy:=ShaderMaterial.new()
	energy.shader=preload("res://ui/court/orb.gdshader")
	orb.material_override=energy
	orb.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(orb)
	orb.hide()
	var glow:=ShaderMaterial.new()
	glow.shader=preload("res://ui/court/aura.gdshader")
	halo.mesh=QuadMesh.new()
	halo.material_override=glow
	halo.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)
	add_child(lantern)
	lantern.omni_range=5.3
	lantern.omni_attenuation=1.45
	lantern.light_energy=0.
	halo.hide()

func follow(point:Vector3,hue:Color,amount:float,kind:String,age:float,span:float) -> void:
	lantern.position=point
	lantern.light_color=hue
	lamp_strength=amount
	light_kind=kind
	light_age=age
	light_span=span
	halo.material_override.set_shader_parameter("hue",hue)


# VERTEX.x 沿曲线，y 为左右边界，z 标识弧线/粒子。实际坐标在材质中计算。
func _ribbons(ribbons:int,splinters:int) -> ArrayMesh:
	var points:=PackedVector3Array()
	var indices:=PackedInt32Array()
	for i in ribbons+splinters:
		var n:=20 if i<ribbons else 2
		for j in n+1:
			var k:=points.size()
			points.append(Vector3(float(j)/n,-1,i))
			points.append(Vector3(float(j)/n,1,i))
			if j<n:indices.append_array([k,k+1,k+2,k+2,k+1,k+3])
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func _batch(label:String,shader:Shader,mesh:Mesh) -> MultiMeshInstance3D:
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.use_custom_data=true
	batch.mesh=mesh
	batch.custom_aabb=AABB(Vector3(-18,-8,-16),Vector3(36,24,32))
	batch.instance_count=16
	batch.visible_instance_count=0
	return _layer(label,shader,batch)

func _layer(label:String,shader:Shader,batch:MultiMesh) -> MultiMeshInstance3D:
	var node:=MultiMeshInstance3D.new()
	node.name=label
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	mat.render_priority=3
	node.material_override=mat
	node.multimesh=batch
	add_child(node)
	return node

# 发射时保留上一帧的画格与各骨姿势。只共享不可变网格，后续攻击不能带动旧残影。
class Echo extends MeshInstance3D:
	var rig:=SkyActor.Rig.new()
	var ink:=ShaderMaterial.new()
	var source:MeshInstance3D
	var age:=0.
	var base:=Vector3.ZERO
	var drift:=Vector3.ZERO

	func _init() -> void:
		cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ink.shader=preload("res://ui/court/echo.gdshader")
		material_override=ink
		rig.bind_model(self)

	func capture(model:MeshInstance3D,skeleton_pose:Skeleton3D,tint:Color,spread:float) -> void:
		source=model
		mesh=model.mesh
		global_transform=model.global_transform
		base=global_position
		drift=(global_basis.x*spread-global_basis.z*absf(spread)*.51)
		for i in skeleton_pose.get_bone_count():rig.set_bone_pose(i,skeleton_pose.get_bone_pose(i))
		for key in ["sheet","cell","face"]:
			ink.set_shader_parameter(key,model.material_override.get_shader_parameter(key))
		ink.set_shader_parameter("tint",tint)
		ink.set_shader_parameter("is_clone",spread!=0.)
		age=0.
		show()

	func advance(dt:float,cam:Camera3D) -> bool:
		var split:=drift!=Vector3.ZERO
		age+=dt/(.59 if split else .19)
		if age>=1. or not is_instance_valid(source):return false
		var opacity:=1.
		if split:global_position=base+drift*smoothstep(.0,.51,age)
		else:
			# 纵向突进时近端残像可能正好盖住本体，按视线垂直分量避开面部。
			var sight:=cam.position.direction_to(source.global_position)
			var delta:=(base-source.global_position)/maxf(.001,source.global_basis.x.length())
			opacity=smoothstep(.076,.39,delta.slide(sight).length())
			# 同列向后排突进时，前景旧姿势的头部正好掠过拖地的手掌。
			var front:=smoothstep(.08,.43,-delta.dot(sight))
			opacity*=1.-.77*front*(1.-smoothstep(.08,.48,absf(delta.dot(cam.basis.x))))
		ink.set_shader_parameter("trail",Vector2(age,opacity))
		return true

func _retire(index:int) -> void:
	var ghost:=ghosts[index]
	ghost.hide()
	ghost.source=null
	ghost.ink.set_shader_parameter("sheet",null)
	_spare.append(ghost)
	ghosts.remove_at(index)

func afterimage(actor:MeshInstance3D,art:SkyActor,clone:=false) -> void:
	if not art.sheet or not is_instance_valid(art._rig):return
	var tint:Color=lantern.light_color if light_age<0. else SkyActor.ACCENTS[art.role]
	for spread:float in ([-.44,.44] if clone else [0.]):
		if ghosts.size()>=4:_retire(0)
		var echo:Echo
		if _spare.is_empty():
			echo=Echo.new()
			add_child(echo)
		else:echo=_spare.pop_back()
		echo.capture(actor,art._rig,CYAN if clone else tint,spread)
		ghosts.append(echo)


static func approach_fraction(t:float,contact:=.38) -> float:
	var r:=t-contact
	return smoothstep(-minf(contact,.215),-.026,r)*(1.-smoothstep(.034,.256,r))

func cast(a:Vector3,b:Vector3,foot:Vector3,kind:String,tint:Color,impact_time:float,heavy:bool,primary:bool,reach:=Vector3.ZERO,finisher:=false,skill_name:="",caster_id:=-1,art_id:="") -> void:
	# 格挡结果只改变接触一刻的造型。出手时仍是施法者自己的招式。
	var flight:=kind
	var glow:=tint
	if kind in INTERCEPT or (kind=="clone" and skill_name not in ["影分身","分身",""]):
		flight="seal" if skill_name=="飞雷神" else ArenaFX.visual(skill_name)
		glow=ArenaFX.cast_color(skill_name,SUN)
	if not primary and kind=="pinwheel":
		kind="wake"
		for shot in shots:
			if shot.primary and shot.caster==caster_id and shot.name==skill_name and shot.end==impact_time:
				a=shot.b
				break
	var missile:=""
	if skill_name=="普攻" and art_id in ArenaFX.THROWS:
		missile=ArenaFX.THROWS[art_id][0]
		glow=Color(ArenaFX.THROWS[art_id][1])
	var segment:=0
	if skill_name in ArenaFX.CHAIN:
		for shot in shots:
			if shot.caster==caster_id and shot.name==skill_name and shot.end<impact_time:segment+=1
	# 跨排突进可从目标内侧出手。轨迹前锋、盾面、裂纹和碎片共用最后一段的水平来向。
	var axis:=(b-a-reach).slide(Vector3.UP).normalized()
	if axis==Vector3.ZERO:axis=Vector3.RIGHT
	shots.append({"a":a,"b":b,"foot":foot,"kind":kind,"tone":tint,"time":0.,"end":impact_time,"caster":caster_id,
		"form":motif(flight,skill_name),"segment":segment,"axis":axis,"missile":missile,
		"power":2 if finisher else int(heavy),"primary":primary,"reach":reach,"name":skill_name,"flight":flight,"glow":glow})

# 逐帧贴合关键姿势。远程在松手时锁定起点，避免后续挥臂牵动已经飞出的弹道。
func grip(id:int,base:Vector3,offset:Vector3,blade_edge:=false) -> void:
	for shot in shots:
		if shot.caster!=id or shot.kind=="wake":continue
		if shot.reach==Vector3.ZERO and shot.end-shot.time<FLIGHT:continue
		shot.hand=base+offset
		if blade_edge:shot.edge=true

func burst(at:Vector3,kind:String,tint:=Color.TRANSPARENT,heavy:=false,finisher:=false,skill_name:="",axis:=Vector3.RIGHT) -> void:
	var hue:=tint if tint.a>0. else (CYAN if kind=="vortex" else SUN)
	_land(at,kind,hue,2 if finisher else int(heavy),skill_name,axis,1.)

static func _nonlethal(kind:String,key:String) -> bool:
	return (kind in ArenaFX.SUPPORT and kind!="counter") or key in ["明神门","圣剑锻造","飞雷神聚","飞雷神拔除"]

# 按落点与致命那一段的命中时间匹配。旧调用没有时间时取最后一段攻击。
func confirm_finish(foot:Vector3,remaining:=INF) -> bool:
	var chosen:Dictionary={}
	var distance:=.25
	var latest:=-INF
	for group in [shots,pulses]:
		for event:Dictionary in group:
			if _nonlethal(event.kind,event.name):continue
			var flying:=event.has("foot")
			var left:float=event.end-event.time if flying else -event.age
			if left<-.48 or (is_finite(remaining) and not is_equal_approx(left,remaining)):continue
			var d:=foot.distance_squared_to(event.foot if flying else event.point)
			if d>distance or (d==distance and left<latest):continue
			chosen=event
			distance=d
			latest=left
	if chosen.is_empty():return false
	if chosen.power!=2:
		chosen.power=2
		if chosen.has("point"):_crack(chosen.point,chosen.color,chosen.pose.basis.x)
	return true

func _crack(point:Vector3,tint:Color,axis:Vector3) -> void:
	shock_age=0.
	shock_at=point
	if floor_material:
		floor_material.set_shader_parameter("impact_color",tint)
		floor_material.set_shader_parameter("impact_axis",Vector2(axis.x,axis.z).normalized())

func _land(point:Vector3,kind:String,tint:Color,power:int,key:String,dir:Vector3,span:float,overrun:=.0,segment:=0,primary:=true,hand:=Vector3.INF) -> void:
	var assist:=_nonlethal(kind,key)
	var strong:=not assist and (power>0 or kind in ["vortex","pinwheel"])
	var form:=motif(kind,key)
	var origin:=point
	var seed_phase:=float(segment)*.25 if key in ArenaFX.CHAIN else (key.hash()%97)/97.
	# 近身接触以实测掌点为准。地圈保持水平，独立的闪光高度复用非连段相位通道。
	var contact:=point+Vector3.UP*span*.77
	if form in ["strike","crush","drawcut"]:
		if hand.is_finite():
			if form=="drawcut":hand+=(dir*.12+Vector3.UP*.205)*span
			# 跨排时掌心不在两人连线上。保留实际纵深，避免把火花投回受击者胸口。
			origin+=(hand-point).slide(Vector3.UP).limit_length(.77*span)
			contact=origin+Vector3.UP*clampf(hand.y,.107*span,(1.65 if form=="strike" else 1.24)*span)
		seed_phase=maxf(.046,(contact.y-.05)/span)
	elif form=="cleave":contact=point+Vector3.UP*.18*span
	var push:=2. if strong else (.28 if assist else 1.18)
	wind.blast(origin,7.*push,span*(4. if strong else 2.4))
	gust=Vector3(origin.x,origin.z,push)
	if strong:_crack(origin,tint,dir)
	var pose:=Basis(dir,Vector3.UP,dir.cross(Vector3.UP)).scaled(Vector3.ONE*span)
	if key=="木龙之术" and form=="bloom" and not primary:pose=pose.scaled(Vector3.ONE*.8)
	pulses.append({"point":point,"age":overrun,"kind":kind,"color":tint,"power":power,
		"name":key,"form":form,"phase":seed_phase,"primary":primary,"pose":Transform3D(pose,origin+Vector3.UP*.05)})
	var peak:=2.14 if strong else (1.22 if assist else 1.81)
	if kind in ["pressure","comet","pinwheel","wake","vortex"]:peak=1.68
	if kind=="strike":peak=1.18
	if kind in INTERCEPT:contact-=dir*span*.62
	follow(contact,tint,peak,kind,overrun,span)

func _instance(group:MultiMesh,i:int,pose:Transform3D,kind:String,hue:Color,t:float,power:int,phase:float) -> void:
	# 全部实例仍由主批次记录一次。额外图层只给本帧出现的技能绘制主体。
	if _split and WEB_LAYERS.has(kind):
		var key:String=("impact-" if group==impact else "volley-")+WEB_LAYERS[kind]
		if not _layers.has(key):
			var shader:=load("res://ui/court/"+key+".gdshader") as Shader
			_layers[key]=_layer(key,shader,group)
		_active[key]=true
	group.set_instance_transform(i,pose)
	group.set_instance_color(i,hue)
	group.set_instance_custom_data(i,Color(t,maxi(0,FAMILY.find(kind))/64.,power*.5,phase))

func _stamp(index:int,axes:Basis,at:Vector3,span:float,age:float,tint:Color,opacity:float,phase:=.0) -> void:
	if _drawn>=invocation.instance_count or opacity<=0.:return
	invocation.set_instance_transform(_drawn,Transform3D(axes.scaled(Vector3.ONE*span),at))
	invocation.set_instance_color(_drawn,tint)
	invocation.set_instance_custom_data(_drawn,Color(index/16.,age+.5,opacity,phase))
	_drawn+=1

# age 为相对于接触帧的秒数。主弹携带兽首，掌阵和门扉则直接以目标脚点定位。
func _invoke(form:String,key:String,cam:Camera3D,foot:Vector3,head:Vector3,span:float,age:float,facing:float,tint:Color) -> void:
	if form=="dusk":age=age*.81-.119
	if age<-.37 or age>.43:return
	var rune:int=ICON.get(form,-1)
	if form in ["bloom","petals"] and key in ["木龙之术","木龙之术·豪","仙法·木龙覆花海"]:rune=3
	if rune<0:return
	var x:=cam.basis.x*facing
	var y:=cam.basis.y
	var eye:=cam.basis.z
	var view:=Basis(x,y,eye)
	var travel:=clampf(1.+age/FLIGHT,0.,1.)
	var release:=smoothstep(.0,.36,age)
	if rune==12:
		# 分节木拳向前递送，命中后沿原路缩回。手指前缘落在目标体表。
		var open:=smoothstep(-.22,-.05,age)
		var recoil:=smoothstep(.0,.22,age)
		var width:=span*(.36+.88*open-.43*recoil)
		var center:=head-x*(width*.49+recoil*span*.79)+eye*.14*span
		_stamp(12,view,center,width,age,tint,open*(1.-recoil))
	elif rune==13:
		# 自身符纸从接触前 .26 秒显现，沿原画中缝撕开。
		var split:=smoothstep(.239,.52,age)
		var center:=foot+(y*.83+x*.58+eye*.17)*span
		for side:float in [-1.,1.]:
			var sweep:=(x*.81+y*.42)*side*split*span
			_stamp(13,view*Basis(Vector3.BACK,-side*.65*split),center+sweep,span*.91,age-.26,tint,smoothstep(.0,.10,age)*(1.-split),.5+side*.5)
	elif rune==14:
		var push:=smoothstep(-.047,.18,age)
		var center:=head+(x*(push*1.08-.23)+eye*.12)*span
		_stamp(14,Basis(x*.70,y,eye),center,span*(.43+.48*travel),age,tint,smoothstep(-.12,-.04,age)*(1.-push)*.96)
	elif rune==15:
		var fall:=smoothstep(-.12,.0,age)
		var center:=foot+(y*(.84+.38*(1.-fall))-x*(.41+.29*(1.-fall))+eye*.22)*span
		_stamp(15,view,center,span*1.73,age,tint,fall*(1.-smoothstep(.014,.19,age)))
	elif rune<4:
		var dive:=.52 if rune==0 else .28
		var lead:=.41-1.38*travel+release*.4
		if rune==0:lead-=.18*travel
		if rune==1:lead+=1.71*smoothstep(-.051,.038,age)+.18*release
		if form=="twin":lead+=.32*travel
		var rise:=.12+dive*travel-.16*release
		var back:=.19+.73*travel
		var width:=(.93+.73*travel+.17*release)*span
		var center:=head+(x*lead+y*rise-eye*back)*span
		if form=="twin":
			var spiral:=(x*.18*sin(age*19.)+y*(.36+.06*cos(age*13.)))*span
			_stamp(rune,view*Basis(Vector3.BACK,-.13),center+spiral,width*.78,age,SUN,.86,1.)
			center-=spiral
			view*=Basis(Vector3.BACK,.17)
			width*=.79
		_stamp(rune,view,center,width,age,tint,.92)
	elif rune==4:
		for j in range(-3,4):
			var push:=smoothstep(-.152,.07,age-absf(j)*.013)
			var pose:=cam.basis*Basis(Vector3.FORWARD,j*(.31+.123*push))
			if j<0:pose.x=-pose.x
			var center:=foot+(y*.23-eye*(.51+.07*absf(j))+pose.y*(.44+.73*push))*span
			_stamp(4,pose,center,span*1.16,age,tint,push,.15*float(j+3))
	elif rune==5:
		var rest:=foot+(y*.97-eye*1.03)*span
		var palm:=head+(x*.27-eye*.36)*span
		var center:=palm.lerp(rest,smoothstep(-.1,.0,age))+y*.37*release*span
		var width:=(1.03+travel*.72+smoothstep(-.03,.1,age)*.82)*span
		if form=="dusk":center=rest
		_stamp(5,view,center,width,age,tint,.94)
	else:
		var drop:=2.72*(1.-smoothstep(-.18,.0,age))
		var bounce:=.12*exp(-maxf(0.,age)*11.)*sin(maxf(.0,age)*29.)
		var center:=foot+(y*(1.19+drop+bounce)-eye*.63)*span
		if rune==6:
			# 两根门柱必须站在石板上，门檐朝向相机，竖轴保持世界向上。
			var right:=x.slide(Vector3.UP).normalized()
			view=Basis(right,Vector3.UP,right.cross(Vector3.UP)*facing)
			center=foot+(Vector3.UP*(1.079+drop+bounce)-view.z*.71)*span
		elif age>=.0:
			for j:float in [-3.,-2.,-1.,1.,2.,3.]:
				var phase:float=age-absf(j)*.023
				var fall:=1.-smoothstep(-.04,.11,phase)
				var spear:=foot+(x*j*.479+y*(.73+fall*.83)-eye*.66)*span
				_stamp(7,view*Basis(Vector3.FORWARD,j*.094),spear,span*.97,phase,tint,.72*smoothstep(-.02,.064,phase),.54)
		_stamp(rune,view,center,span*(2.27 if rune==6 else 2.44),age,tint,.97)

# 用命中批次的入射方向推开烟尘，近侧火焰压低到膝部。连斩按实际段数交替换刃。
func _accent(p:Dictionary,cam:Camera3D,span:float,facing:float) -> void:
	var age:float=p.age
	if age>.43:return
	var x:=cam.basis.x*facing
	var y:=cam.basis.y
	var eye:=cam.basis.z
	var foot:Vector3=p.point
	var push:=1.-pow(1.-age/.43,3.)
	var view:=Basis(x,y,eye)
	if p.form in ["ember","dragon"]:
		var rise:=smoothstep(.0,.23,age)
		var far:=foot+(x*(.57+.22*push)+y*(.75+.34*rise)-eye*.48)*span
		var near:=foot+(-x*.32+y*(.48+.11*rise)+eye*.067)*span
		_stamp(8,view,far,span*(1.64+.42*rise),age,p.color,.96)
		_stamp(8,Basis(-x,y,eye),near,span*(1.07+.24*rise),age,p.color,.88,.61)
	if p.form in ["shadow","phase","rift","solar","sever","reap"]:
		var cut:float=-1. if p.form=="shadow" and int(p.phase*4.)%2==0 else 1.
		var lengthwise:float=1.19+.24*push+.23*p.power
		var center:=foot+(x*(-.19+.42*push)+y*.79+eye*.31)*span
		_stamp(10,Basis(x,y*cut*.49,eye),center,span*lengthwise,minf(.44,age*1.78),p.color,.97)
		if p.form=="reap":
			_stamp(10,Basis(x,-y*.68,eye),center+y*.043*span,span*lengthwise,age*1.42,p.color,.86)
	if p.form in ["pressure","piston","roar"]:
		var arc:=foot+(x*(.46+push*1.06)+y*.77-eye*.24)*span
		_stamp(11,Basis(x*.67,y,eye),arc,span*(.94+.53*push),age,p.color,.79)
	if p.form in ["strike","crush","comet","twin","pressure","ember","dragon"]:
		var size:=.59 if p.form=="strike" else 1.
		var to:=foot+(x*(.35+.78*push)+y*.36+eye*.031)*span*size
		var weight:=smoothstep(.013,.12,age)*(1.-smoothstep(.17,.4,age))
		_stamp(9,view,to,span*size*(.67+.42*push),age,p.color,weight*.72)

func _place_relic(form:String,origin:Vector3,cam:Camera3D,span:float,age:float,sign_x:=1.) -> void:
	var prop:=grant if form=="forge" else relic
	var x:=cam.basis.x.slide(Vector3.UP).normalized()
	var pose:=Basis(x,Vector3.UP,x.cross(Vector3.UP))
	var offset:=Vector3.ZERO
	var life:=maxf(0.,age)
	match form:
		"stone":
			pose*=Basis(Vector3(.44,.23,-sign_x).normalized(),age*23.)
		"shuttle":
			pose*=Basis(Vector3.UP,PI if sign_x<0. else .0)*Basis(Vector3.RIGHT,age*36.)
		"chime":
			offset=Vector3(0.,-.38,.0) if age<0. else Vector3(-.47*sign_x,.05+.62*exp(-6.*age),.19)
			pose*=Basis(Vector3.BACK,.24*cos(age*16.))
			span*=.87
		"prism":
			pose*=Basis(Vector3.UP,age*6.)
		"forge":
			if age>=0.:offset=Vector3(-.83*sign_x,.82+.33*life,.05)
			pose*=Basis(Vector3.BACK,.13)
			span*=.89
	if prop.mesh!=_relics[form]:
		prop.mesh=_relics[form]
		prop.material_override.set_shader_parameter("shape",FAMILY.find(form))
	prop.transform=Transform3D(pose.scaled(Vector3.ONE*span),origin+pose*offset*span)
	prop.material_override.set_shader_parameter("life",age)
	prop.show()

func _launch(dt:float,cam:Camera3D) -> void:
	focus.z=0.
	orb.hide()
	blade.hide()
	relic.hide()
	grant.hide()
	if volley.instance_count<shots.size():volley.instance_count=shots.size()
	var count:=0
	for i in range(shots.size()-1,-1,-1):
		var s:=shots[i]
		s.time+=dt
		var a:Vector3=s.a
		var b:Vector3=s.b
		var remaining:float=s.end-s.time
		var touch:bool=s.reach!=Vector3.ZERO and s.form in ["strike","crush","drawcut"] and s.has("hand") and s.kind not in INTERCEPT
		if remaining<=.00001:
			_land(s.foot,s.kind,s.tone,s.power,s.name,s.axis,clampf(b.y/.78,.69,1.48),maxf(0.,-remaining),s.segment,s.primary,s.hand if touch else Vector3.INF)
			shots.remove_at(i)
			continue
		# 后续连击只在本段发射前出现，避免重复蓄力。
		if not s.primary and (s.kind=="wake" or s.form=="storm" or remaining>FLIGHT):continue
		var t:=clampf(1.-remaining/FLIGHT,0.,1.)
		var strength:=smoothstep(0.,maxf(.01,s.end-FLIGHT),s.time) if s.primary else 1.
		var kind:String=s.flight
		var form:String=s.form
		var tint:Color=s.glow
		var start:Vector3=s.get("hand",a)
		if s.kind in INTERCEPT:
			b-=s.axis*(b.y*.8)
		elif s.reach!=Vector3.ZERO:
			b-=s.axis*(b.y*.22)
		var arc:=.72 if kind=="seal" else (.07 if kind in ["spark","strike","phase"] else .42)
		if s.missile=="stone":arc=.49*a.y
		if form in ["storm","thunder","verdict","gate"]:arc=.88 if form=="storm" else 1.32
		var travel:=t*(.56+.44*t)
		var head:=start.lerp(b,travel)+Vector3.UP*arc*sin(travel*PI)
		# 群体木遁的侧枝先沿石板疾行，最后一刻破土。避免七条横向藤蔓切过前排的脸。
		var creeping:bool=s.name=="仙法·树界降诞" or (not s.primary and form in ["bloom","petals","palms"])
		if creeping:
			start.y=.15
			head=start.lerp(b,travel)
			head.y=.15+.13*sin(travel*PI)+smoothstep(.84,1.,travel)*(b.y-.15)
		if s.reach!=Vector3.ZERO:
			var step:=approach_fraction(s.time,s.end)
			var hand:Vector3=s.get("hand",a+s.reach*step+cam.basis.y*.17*sin(PI*step))
			head=hand if touch else hand.lerp(b,1.-smoothstep(0.,.053,remaining))
			start=a
		var dir:Vector3=s.axis if s.reach!=Vector3.ZERO else start.direction_to(head if t>0. else b)
		if dir==Vector3.ZERO:dir=Vector3.RIGHT
		var side:=dir.cross(Vector3.UP).normalized()
		if side==Vector3.ZERO:side=Vector3.BACK
		var h:=clampf(a.y/.88,.69,1.5)
		if creeping:h*=.53
		var tail:=maxf(.001,head.distance_to(start)) if t>0. else .001
		var pose:=Transform3D(Basis(dir*tail,side.cross(dir)*h,side),head)
		# 持剑普攻已有贴刃弧光，无需再画一枚与剑锋分离的拳风。
		if not s.has("edge") or form!="strike":
			_instance(volley,count,pose,form,tint,.5*(strength+t),s.power,s.time*.25)
			count+=1
		if not s.primary:continue
		var amount:=strength*(1.9 if t>0. else 1.14)
		if kind=="strike":amount*=.43
		var facing:float=-1. if s.axis.dot(cam.basis.x)<0. else 1.
		var art_span:=clampf(b.y/.78,.69,1.48)
		if s.kind not in INTERCEPT or form not in ["palms","gate","verdict"]:
			_invoke(form,s.name,cam,s.foot,head,lerpf(h,art_span,t),-remaining,facing,tint)
		if s.missile!="":
			_place_relic(s.missile,head,cam,h*.358*maxf(.01,strength),-remaining,facing)
		elif form=="prism":
			_place_relic(form,head,cam,h*maxf(.01,strength)*.88,s.time-s.end)
		elif form in ["chime","forge"] and t>0.:
			_place_relic(form,head,cam,h*smoothstep(0.,.29,t),t-1.)
		if form in ["vortex","ember","nova","pinwheel","giant","eclipse","abyss"]:
			var vortex:bool=form in ["vortex","pinwheel","giant"]
			radius=(.14+strength*.86)*clampf(a.y*.408,.205,.42)
			if vortex:focus=Vector3(head.x,head.z,strength)
			else:radius*=.89+.36*t
			if kind=="pinwheel":radius*=.7
			if form in ["giant","eclipse"]:radius*=1.+t*.51
			orb.position=head
			orb.scale=Vector3.ONE*radius
			orb.material_override.set_shader_parameter("family",FAMILY.find(kind))
			orb.material_override.set_shader_parameter("phase",s.time)
			orb.show()
			if vortex:tint=CYAN
			amount=.28+strength*1.72
		elif kind=="seal" and t>0.:
			blade.position=head
			blade.basis=Basis(dir,side.cross(dir),side)*Basis(Vector3.RIGHT,t*TAU)
			blade.show()
			amount=1.64
		follow(head,tint,amount,kind,-remaining,h)
	volley.visible_instance_count=count

func advance(dt:float,cam:Camera3D,breeze:float) -> void:
	light_age+=dt
	lamp_strength=move_toward(lamp_strength,0.,dt*8.)
	for p in pulses:p.age+=dt
	_drawn=0
	_launch(dt,cam)
	gust.z=move_toward(gust.z,0.,dt*1.9)
	if shock_age<=5.:
		shock_age+=dt
		wave=Vector3(shock_at.x,shock_at.z,minf(1.,shock_age/.52))
		if floor_material:floor_material.set_shader_parameter("scar",1.-smoothstep(2.5,5.,shock_age))
	wind.advance(dt,breeze,orb.position,focus.z)
	lantern.light_energy=lamp_strength*.32
	halo.visible=lamp_strength>.001
	if halo.visible:
		halo.position=lantern.position+lantern.position.direction_to(cam.position)*.28
		var size:=radius*8.9 if orb.visible else 1.86+lamp_strength*.39
		halo.basis=cam.basis.scaled(Vector3.ONE*size)
		halo.material_override.set_shader_parameter("intensity",minf(.58,lamp_strength*.21))
	for i in range(ghosts.size()-1,-1,-1):
		if not ghosts[i].advance(dt,cam):_retire(i)
	if impact.instance_count<pulses.size():impact.instance_count=pulses.size()
	var count:=0
	for i in range(pulses.size()-1,-1,-1):
		var p:=pulses[i]
		var age:float=p.age/(.98 if p.kind=="arsenal" else (.76 if p.kind=="heal" else [.62,.76,.84][p.power]))
		if age>=1.:
			pulses.remove_at(i)
			continue
		if p.primary or p.form in ["shadow","solar"]:
			var facing:float=-1. if p.pose.basis.x.dot(cam.basis.x)<0. else 1.
			var span:float=p.pose.basis.y.length()
			_invoke(p.form,p.name,cam,p.point,p.point+Vector3.UP*.78*span,span,p.age,facing,p.color)
			_accent(p,cam,span,facing)
			if p.form=="forge" or (not relic.visible and p.form in ["chime","arsenal"]):
				_place_relic(p.form,p.point,cam,span,age,facing)
		_instance(impact,count,p.pose,p.form,p.color,age,p.power,p.phase)
		count+=1
	impact.visible_instance_count=count
	for key in _layers:_layers[key].visible=_active.has(key)
	_active.clear()
	invocation.visible_instance_count=_drawn
	# GL 在首次绘制时编译着色器。进入场地的首帧用透明实例预热，下一帧仍由真实事件覆盖计数。
	if _prime:
		_prime=false
		if not shots and not pulses:
			_instance(impact,0,Transform3D.IDENTITY,"seal",SUN,1.,0,.5)
			_instance(volley,0,Transform3D.IDENTITY,"seal",SUN,0.,0,.5)
			impact.visible_instance_count=1
			volley.visible_instance_count=1

func reset() -> void:
	wind.reset()
	shots.clear()
	pulses.clear()
	blade.hide()
	relic.hide()
	grant.hide()
	orb.hide()
	halo.hide()
	while not ghosts.is_empty():_retire(ghosts.size()-1)
	volley.visible_instance_count=0
	impact.visible_instance_count=0
	_active.clear()
	for key in _layers:_layers[key].hide()
	invocation.visible_instance_count=0
	lantern.light_energy=0.
	lamp_strength=0.
	light_kind=""
	light_age=10.
	light_span=1.
	shock_age=10.
	focus=Vector3.ZERO
	wave=Vector3(0,0,1)
	gust=Vector3.ZERO
	if floor_material:floor_material.set_shader_parameter("scar",0.)
