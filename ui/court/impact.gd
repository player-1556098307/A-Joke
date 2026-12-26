## 首次建场时生成弹道和受击两张带状网格，战斗时只上传每个目标的时相与姿态。
extends Node3D

const Forms=preload("res://ui/court/forms.gd")
const CYAN:=Color("#4ee9ff")
const SUN:=Color("#ffd445")
const FLIGHT:=.168
# 与 brush.gdshaderinc 内的材质编号对应。
const FAMILY:=["strike","ember","spark","bloom","phase","nova","flash","vortex","seal","blink",
	"shield","heal","clone","charge","parry","ward","counter","bell","pressure","comet","arsenal","pinwheel"]
var wind:=preload("res://ui/court/wind.gd").new()
var blade:MeshInstance3D
var orb:=MeshInstance3D.new()
var halo:=MeshInstance3D.new()
var lantern:=OmniLight3D.new()
var volley:MultiMesh
var impact:MultiMesh
var field:ArrayMesh
var floor_material:ShaderMaterial
var shots:Array[Dictionary]=[]
var pulses:Array[Dictionary]=[]
var ghosts:Array[Dictionary]=[]
var wave:=Vector3(0,0,1)
var gust:=Vector3.ZERO
var focus:=Vector3.ZERO
var shock_age:=10.
var shock_at:=Vector3.ZERO
var lamp_strength:=0.
var radius:=0.
var clock:=0.

func _ready() -> void:
	add_child(wind)
	volley=_batch("Trails",preload("res://ui/court/volley.gdshader"),12,12)
	impact=_batch("Impacts",preload("res://ui/court/impact.gdshader"),17,26)
	field=impact.mesh
	var f:=Forms.new()
	f.pole(Vector3(-.51,0,0),Vector3(.05,0,0),.046,.046,Color("#362938"))
	f.pole(Vector3(-.04,0,0),Vector3(.62,0,0),.112,.006,Color("#393a5c"),4)
	f.ring(Vector3(-.575,0,0),.106,.032,SUN,Vector3.BACK)
	for k in [-1.,1.]:
		f.pole(Vector3(-.13,0,0),Vector3(.17,.19*k,0),.069,.009,SUN,5)
		f.pole(Vector3(.15,.18*k,0),Vector3(.37,.172*k,0),.056,.003,Color("#4d5269"),4)
	blade=f.finish(self,"Trident")
	blade.hide()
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

func follow(point: Vector3,hue: Color,amount: float) -> void:
	lantern.position=point
	lantern.light_color=hue
	lamp_strength=amount
	halo.material_override.set_shader_parameter("hue",hue)


# VERTEX.x 沿曲线，y 为左右边界，z 标识弧线/粒子。实际坐标在材质中计算。
func _batch(label:String,shader:Shader,ribbons:int,splinters:int) -> MultiMesh:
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
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_colors=true
	batch.use_custom_data=true
	batch.mesh=mesh
	batch.custom_aabb=AABB(Vector3(-18,-8,-16),Vector3(36,24,32))
	batch.instance_count=16
	batch.visible_instance_count=0
	var node:=MultiMeshInstance3D.new()
	node.name=label
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	mat.render_priority=3
	node.material_override=mat
	node.multimesh=batch
	add_child(node)
	return batch

func afterimage(actor: MeshInstance3D,art: SkyActor) -> void:
	if not art.sheet:return
	var ghost:=Sprite3D.new()
	ghost.texture=art.sheet
	ghost.region_enabled=true
	ghost.region_rect=art.frame_rect()
	ghost.pixel_size=1./ghost.region_rect.size.x
	ghost.flip_h=art.left
	ghost.modulate=Color(1.8,1.5,.42,.58)
	ghost.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ghost)
	ghost.global_transform=actor.global_transform
	ghosts.append({"sprite":ghost,"age":0.})


static func approach_fraction(t:float) -> float:
	return smoothstep(.165,.354,t)*(1.-smoothstep(.414,.636,t))

func cast(a:Vector3,b:Vector3,foot:Vector3,kind:String,tint:Color,impact_time:float,heavy:bool,primary:bool,reach:=Vector3.ZERO,finisher:=false,skill_name:="",caster_id:=-1) -> void:
	shots.append({"a":a,"b":b,"foot":foot,"kind":kind,"tone":tint,"time":0.,"end":impact_time,"caster":caster_id,
		"power":2 if finisher else int(heavy),"primary":primary,"reach":reach,"name":skill_name})

# 脚步直接跟随骨架位移，只对腕部的换帧偏差做阻尼，出手后锁定发射点。
func grip(id:int,base:Vector3,offset:Vector3,dt:float) -> void:
	for shot in shots:
		if shot.caster!=id or not shot.primary:continue
		if shot.reach==Vector3.ZERO and shot.end-shot.time<FLIGHT:continue
		var previous:Vector3=shot.get("wrist",offset)
		shot.wrist=previous.lerp(offset,1.-exp(-dt*36.))
		shot.hand=base+shot.wrist

func burst(at:Vector3,kind:String,tint:=Color.TRANSPARENT,heavy:=false,finisher:=false,skill_name:="") -> void:
	var hue:=tint if tint.a>0. else (CYAN if kind=="vortex" else SUN)
	_land(at,kind,hue,2 if finisher else int(heavy),skill_name,Vector3.RIGHT,1.)

# 按落点与致命那一段的命中时间匹配。旧调用没有时间时取最后一段攻击。
func confirm_finish(foot:Vector3,remaining:=INF) -> bool:
	var chosen:Dictionary={}
	var distance:=.25
	var latest:=-INF
	for group in [shots,pulses]:
		for event:Dictionary in group:
			if event.kind in ["heal","charge","shield","ward","blink","clone","bell","parry","aura","arsenal"]:continue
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
		if chosen.has("point"):_crack(chosen.point,chosen.color)
	return true

func _crack(point:Vector3,tint:Color) -> void:
	shock_age=0.
	shock_at=point
	if floor_material:floor_material.set_shader_parameter("impact_color",tint)

func _land(point:Vector3,kind:String,tint:Color,power:int,key:String,path:Vector3,span:float,overrun:=.0) -> void:
	var strong:=power>0 or kind in ["vortex","pinwheel"]
	var assist:=kind in ["heal","shield","charge","clone","ward","bell","arsenal"]
	var push:=2. if strong else (.32 if assist else 1.18)
	wind.blast(point,7.*push,span*(4. if strong else 2.4))
	gust=Vector3(point.x,point.z,push)
	if strong and not assist:_crack(point,tint)
	var dir:=Vector3(path.x,0,path.z).normalized()
	if dir==Vector3.ZERO:dir=Vector3.RIGHT
	var pose:=Basis(dir,Vector3.UP,dir.cross(Vector3.UP)).scaled(Vector3.ONE*span)
	pulses.append({"point":point,"age":overrun,"kind":kind,"color":tint,"power":power,
		"name":key,"pose":Transform3D(pose,point+Vector3.UP*.05)})
	var peak:=3.55 if strong else (1.67 if assist else 2.53)
	var close:=kind in ["pressure","comet","pinwheel"]
	if close:peak=1.36 if kind=="pressure" else 1.95
	follow(point+Vector3.UP*span*(.56 if close else .82),tint,peak)

func _instance(group:MultiMesh,i:int,pose:Transform3D,kind:String,hue:Color,t:float,power:int,key:String) -> void:
	group.set_instance_transform(i,pose)
	group.set_instance_color(i,hue)
	group.set_instance_custom_data(i,Color(t,maxi(0,FAMILY.find(kind))/32.,power*.5,(key.hash()%97)/97.))

func _launch(dt:float,cam:Camera3D) -> void:
	focus.z=0.
	orb.hide()
	blade.hide()
	if volley.instance_count<shots.size():volley.instance_count=shots.size()
	var count:=0
	for i in range(shots.size()-1,-1,-1):
		var s:=shots[i]
		s.time+=dt
		var a:Vector3=s.a
		var b:Vector3=s.b
		var remaining:float=s.end-s.time
		if remaining<=.00001:
			_land(s.foot,s.kind,s.tone,s.power,s.name,b-a,clampf(b.y/.78,.69,1.48),maxf(0.,-remaining))
			shots.remove_at(i)
			continue
		# 后续连击只在本段发射前出现，避免重复蓄力。
		if not s.primary and remaining>FLIGHT:continue
		var t:=clampf(1.-remaining/FLIGHT,0.,1.)
		var strength:=smoothstep(0.,.19,s.time) if s.primary else 1.
		var start:Vector3=s.get("hand",a)
		var head:=start.lerp(b,t)+Vector3.UP*(.72 if s.kind=="seal" else .42)*sin(t*PI)
		if s.reach!=Vector3.ZERO:
			var step:=approach_fraction(s.time)
			var hand:Vector3=s.get("hand",a+s.reach*step+cam.basis.y*.17*sin(PI*step))
			head=hand.lerp(b,1.-smoothstep(0.,.065,remaining))
		var dir:=a.direction_to(b)
		if dir==Vector3.ZERO:dir=Vector3.RIGHT
		var side:=dir.cross(Vector3.UP).normalized()
		if side==Vector3.ZERO:side=Vector3.BACK
		var h:=clampf(a.y/.88,.69,1.5)
		var pose:=Transform3D(Basis(dir*maxf(.001,head.distance_to(a)),side.cross(dir)*h,side),head)
		if t==0.:
			pose.basis.x=dir*.001
		_instance(volley,count,pose,s.kind,s.tone,.5*(strength+t),s.power,s.name)
		count+=1
		if not s.primary:continue
		if s.kind in ["vortex","ember","nova","pinwheel"]:
			var vortex:bool=s.kind in ["vortex","pinwheel"]
			radius=(.14+strength*.86)*clampf(a.y*.408,.205,.42)
			if vortex:focus=Vector3(head.x,head.z,strength)
			else:radius*=.89+.36*t
			if s.kind=="pinwheel":radius*=.7
			orb.position=head
			orb.scale=Vector3.ONE*radius
			orb.material_override.set_shader_parameter("family",FAMILY.find(s.kind))
			orb.material_override.set_shader_parameter("phase",clock)
			orb.show()
			follow(head,CYAN if vortex else s.tone,.55+strength*1.85)
		elif s.kind=="seal" and t>0.:
			blade.position=head
			blade.basis=Basis(dir,side.cross(dir),side)*Basis(Vector3.RIGHT,t*TAU)
			blade.show()
			follow(head,SUN,1.64)
		else:follow(head,s.tone,strength*(1.9 if t>0. else 1.14))
	volley.visible_instance_count=count

func advance(dt:float,cam:Camera3D,breeze:float) -> void:
	clock+=dt
	for p in pulses:p.age+=dt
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
		halo.material_override.set_shader_parameter("intensity",minf(.78,lamp_strength*.24))
		lamp_strength=move_toward(lamp_strength,0.,dt*8.)
	for i in range(ghosts.size()-1,-1,-1):
		var ghost:=ghosts[i]
		ghost.age+=dt
		ghost.sprite.modulate.a=.59*(1.-minf(1.,ghost.age/.29))
		if ghost.age>=.29:
			ghost.sprite.queue_free()
			ghosts.remove_at(i)
	if impact.instance_count<pulses.size():impact.instance_count=pulses.size()
	var count:=0
	for i in range(pulses.size()-1,-1,-1):
		var p:=pulses[i]
		var age:float=p.age/(.98 if p.kind=="arsenal" else [.62,.76,.84][p.power])
		if age>=1.:
			pulses.remove_at(i)
			continue
		_instance(impact,count,p.pose,p.kind,p.color,age,p.power,p.name)
		count+=1
	impact.visible_instance_count=count

func reset() -> void:
	wind.reset()
	shots.clear()
	pulses.clear()
	blade.hide()
	orb.hide()
	halo.hide()
	for g in ghosts:g.sprite.queue_free()
	ghosts.clear()
	volley.visible_instance_count=0
	impact.visible_instance_count=0
	lantern.light_energy=0.
	lamp_strength=0.
	shock_age=10.
	focus=Vector3.ZERO
	wave=Vector3(0,0,1)
	gust=Vector3.ZERO
	if floor_material:floor_material.set_shader_parameter("scar",0.)
