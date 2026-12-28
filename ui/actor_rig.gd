## 同一套二维骨链在朝向镜头的平面内求解，影子与角色共用蒙皮结果。
extends Skeleton3D

enum { ROOT, HIPS, SPINE, HEAD, CAPE, HAIR, ARM_F, WRIST_F, ARM_B, WRIST_B, THIGH_F, SHIN_F, THIGH_B, SHIN_B, FOOT_F, FOOT_B }
const NAMES:=[&"root",&"hips",&"spine",&"head",&"cape",&"hair",&"arm_f",&"wrist_f",&"arm_b",&"wrist_b",&"thigh_f",&"shin_f",&"thigh_b",&"shin_b",&"foot_f",&"foot_b"]
const PARENT:=[-1,ROOT,HIPS,SPINE,HIPS,HEAD,SPINE,ARM_F,SPINE,ARM_B,HIPS,THIGH_F,HIPS,THIGH_B,ROOT,ROOT]
# 绑定点采用画格中心坐标，宽高各一单位，y 向上。
const REST:=[
	Vector2.ZERO,Vector2(0,-.16),Vector2(0,-.045),Vector2(.014,.082),
	Vector2(-.1,-.149),Vector2(-.121,.17),Vector2(.073,0),Vector2(.176,-.068),
	Vector2(-.074,.012),Vector2(-.138,-.081),Vector2(.052,-.155),Vector2(.148,-.294),
	Vector2(-.052,-.155),Vector2(-.148,-.294),Vector2(.126,-.442),Vector2(-.126,-.442)]
const GROUP:=[0,0,0,1,1,2,0,1]
enum { LOW=3, REACH, HIGH, SPREAD, LOWERED_BLADE, BRACE, GROUP_COUNT }
const KEY_GROUPS:={
	"courier":[LOW,1,LOWERED_BLADE,LOW],
	"warden":[LOWERED_BLADE,LOWERED_BLADE,LOWERED_BLADE,LOW],
	"shade":[LOW,LOWERED_BLADE,LOWERED_BLADE,LOWERED_BLADE],
	"seer":[LOW,LOW,REACH,BRACE],
	"berserker":[REACH,1,LOW,LOW],
	"sunrunner":[BRACE,1,REACH,BRACE],
	"ruined_king":[1,2,1,0],
	"zeus_phase1":[0,HIGH,HIGH,LOW],
	"zeus_phase2":[LOW,HIGH,SPREAD,LOW],
	"naruto_sage":[LOW,LOW,REACH,LOW],
	"gargoyle":[LOW,SPREAD,SPREAD,LOW],
	"sima_yi":[LOW,LOW,SPREAD,LOW],
	"bloom":[LOW,SPREAD,REACH,LOW],
	"medic":[0,0,SPREAD,0],
	"sorcerer":[LOW,SPREAD,REACH,0],
	"herta":[LOW,LOW,2,0], "big_herta":[LOW,SPREAD,REACH,LOW],
	"caster":[LOW,SPREAD,REACH,LOW], "oberon":[LOW,SPREAD,REACH,LOW],
	"minato":[LOW,REACH,REACH,LOW], "naruto_fy":[LOW,HIGH,2,LOW],
	"mightgai":[LOW,LOW,2,LOW], "sasuke2":[LOW,HIGH,REACH,LOW],
	"sakura_fy":[LOW,LOW,LOW,LOW], "izuna":[LOW,LOW,LOW,0],
	# 交叉结印的双掌共用胸前刚性区，举起分开的掌心才需要独立腕骨。
	"hashirama":[LOW,SPREAD,LOW,LOW], "edohashirama":[LOW,LOW,REACH,LOW],
	"emiya":[LOW,HIGH,SPREAD,LOW], "shisui":[LOW,LOW,SPREAD,LOWERED_BLADE],
	"shisui_new":[LOW,LOWERED_BLADE,SPREAD,LOWERED_BLADE],
	"xiye":[LOW,LOW,SPREAD,LOWERED_BLADE]
}
# 沿锁骨、腰带、膝盖和鞋口加密。所有姿势与网页烘焙共用同一索引。
const X:=[-.5,-.415,-.345,-.285,-.239,-.199,-.162,-.128,-.089,-.047,0.,
	.047,.089,.128,.162,.199,.239,.285,.345,.415,.5]
const Y:=[0.,.098,.18,.25,.311,.356,.395,.43,.46,.49,.524,.561,.6,.634,.667,.704,.742,.782,.82,.856,.889,.918,.941,.967,1.]
static var _meshes:={}
static var _bindings:={}
var _group:=-1
var _idle_step:=-1
var _drape:=Vector2.ONE
var _id:=""
var _inertia:=0.
var _pressure:=0.

static func group_for(id:String,frame:int,cel:int) -> int:
	if cel<0:return GROUP[frame]
	if id in KEY_GROUPS:return KEY_GROUPS[id][cel]
	return REACH if cel==2 else LOW

func wardrobe(id:String) -> void:
	# 头带、长发和硬甲对同一惯性轨的响应不同。
	_id=id
	_pressure=0.
	match id:
		"minato":_drape=Vector2(1.12,1.1)
		"naruto","naruto_fy":_drape=Vector2(1.14,.15)
		"mightgai","mightgai_gate":_drape=Vector2(.32,.08)
		"sasuke","sakura","sakura_fy":_drape=Vector2(.68,.41)
		"sasuke2","shisui","shisui_new","izuna":_drape=Vector2(.72,.66)
		"edohashirama","warden":_drape=Vector2(.96,.22)
		"hashirama","caster","herta":_drape=Vector2(1.09,.91)
		"oberon","big_herta":_drape=Vector2(.48,1.06)
		"xiye","emiya":_drape=Vector2(.53,1.08)
		_:_drape=Vector2.ONE
	_idle_step=-1

func bind_model(model:MeshInstance3D) -> void:
	name="PoseRig"
	model.add_child(self)
	for i in NAMES.size():
		add_bone(NAMES[i])
		if i!=ROOT:
			set_bone_parent(i,PARENT[i])
			var p:Vector2=REST[i]-REST[PARENT[i]]
			set_bone_rest(i,Transform3D(Basis.IDENTITY,Vector3(p.x,p.y,0)))
	reset_bone_poses()
	model.skeleton=model.get_path_to(self)
	model.skin=create_skin_from_rest_transforms()

func detach() -> void:
	var model:=get_parent() as MeshInstance3D
	model.skin=null
	model.skeleton=NodePath()
	model.mesh=QuadMesh.new()
	queue_free()

# 站姿的低拳可能落在腰带下方，腕部权重沿袖口延伸，在膝盖前完全收回。
static func _low_fist(x:float,y:float) -> float:
	return .9*smoothstep(.083,.183,x)*(1.-smoothstep(.274,.379,x))*(1.-smoothstep(.56,.742,y))

# 上半身在颈下交接，头部内部不分配腕部权重。伸掌时单独放开前臂一侧。
static func _upper(group:int,x:float,y:float) -> Array:
	var width:=absf(x)
	var fore:=x>=0.
	# 俯身时下巴已压到原图腰线。让颈骨和髋骨直接过渡，避免眼口受前臂拉动。
	if group==LOW and fore:
		var drop:=smoothstep(.34,.495,x)
		var bend:=smoothstep(.567-.18*drop,.667,y)
		var arm:=drop*smoothstep(.282,.5,y)*(1.-smoothstep(.42,.667,y))
		return [HEAD,HIPS,ARM_F,WRIST_F,(1.-arm)*(1.-bend),(1.-arm)*bend,arm*.53,arm*.47]
	var a:=HIPS
	var b:=SPINE
	var c:=ARM_F if fore else ARM_B
	var d:=c+1
	var outer:=smoothstep(.221,.456,width)
	var jaw:=smoothstep(.01,.063,x)*(1.-smoothstep(.213,.352,x)) if group in [1,2,REACH] else .0
	# 伸臂时，腰侧的后手与短刃要完整落在同一侧，避免扭身把手掌拉扁。
	var rear:=.142*smoothstep(.075,.212,-x) if group in [REACH,SPREAD] else .0
	var seam:=.509-.061*outer+.022*jaw-rear
	var blend:=1.-smoothstep(seam,.667-rear,y)
	var reach:=0.
	var part:=0.
	var collar:=(.426 if group in [1,LOW,REACH] else .379)-.117*outer-rear
	collar+=jaw*(.036 if group==1 else .058)
	if y<seam:
		a=SPINE
		b=HEAD
		blend=1.-smoothstep(collar,seam,y)
	if x<-.17 and y<.49 and group!=SPREAD:
		c=HEAD
		d=HAIR
		reach=smoothstep(.177,.36,width)*(1.-smoothstep(.16,.415,y))
		part=smoothstep(.18,.54,width)
	else:
		var upper:=.0
		if group==SPREAD:
			# 双手同时抬起时，后掌和长袖不能跟随后发。
			reach=.91*smoothstep(.138,.288,width)
			upper=smoothstep(-.22,.27,y+.138*smoothstep(.26,.42,width))
		elif fore and group==HIGH:
			# 举掌时手指高过头顶，眼睛留在另一侧的刚性区。
			reach=.76*smoothstep(.04,.172,x)
			upper=1.-smoothstep(.3,.62,y)
		elif fore and group==REACH:
			# 整只手随腕骨转动，混合带放在袖口内，避开食指与下颌。
			reach=.92*smoothstep(.272,.35,width)
			upper=smoothstep(.164,.31,y)
		elif fore and group==2:
			# 高举掌心也沿前臂走，发梢和眼睛仍由头骨控制。
			reach=smoothstep(.187,.285,width)
			upper=lerpf(smoothstep(.26,.383,y),1.,.46*smoothstep(.195,.389,width)*smoothstep(.0,.18,y))
		else:
			reach=smoothstep(.02,.154,width)*(1.-smoothstep(.205,.359,width))
			upper=smoothstep(collar,.59,y)
		var drop:=.115 if group==SPREAD else .055
		var cuff:=.515-drop*smoothstep(.36,.5,width)-rear
		if group==SPREAD and not fore:cuff=.2
		var tuck:=smoothstep(cuff,.667-rear,y)
		reach*=upper*(1.-tuck)
		if group==0 and x>.083:reach=lerpf(reach,_low_fist(x,y),smoothstep(.46,.603,y))
		part=.25 if fore and group==HIGH else smoothstep(.128,.254,width+maxf(0.,y-.47)*.3)
	return [a,b,c,d,(1.-blend)*(1.-reach),blend*(1.-reach),(1.-part)*reach,part*reach]

static func _mesh(group:int) -> ArrayMesh:
	if _meshes.has(group):return _meshes[group]
	var w:=X.size()-1
	var h:=Y.size()-1
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var uvs:=PackedVector2Array()
	var weights:=PackedFloat32Array()
	var bones:=PackedInt32Array()
	var indices:=PackedInt32Array()
	for row in h+1:
		var y:float=Y[row]
		for col in w+1:
			var x:float=X[col]
			var width:=absf(x)
			var fore:=x>=0.
			var depth:=.0
			if group==LOWERED_BLADE or group==BRACE:
				var tuck:float
				var split:float
				var plant:float
				if group==BRACE:
					# 抱持与俯身收势时沿肩线交接，双膝之间的手掌避开腿部扭转。
					var collar:=.13*smoothstep(-.128,.19,x)
					var sleeve:=.04*smoothstep(.12,.39,-x)
					var flank:=smoothstep(.128,.239,width)
					tuck=smoothstep(.36+collar-sleeve,.44+collar+sleeve,y)
					split=.5+.5*signf(x)*flank
					plant=smoothstep(lerpf(.72,.82 if fore else .75,flank),lerpf(.782,.918,flank),y)
					depth=.017*smoothstep(.32,.50,y)*(1.-smoothstep(.7,.855,y))
				else:
					# 收刀横过膝盖时，刀背至刃尖须在同一个刚性区内。
					var flank:=smoothstep(.195,.34,width)
					tuck=smoothstep(.546-.281*flank,.667-.206*flank,y)
					split=smoothstep(-.245,-.026,x)
					plant=smoothstep(lerpf(.79,.667,split),lerpf(.909,.754,split),y)
					depth=.017*flank*smoothstep(.28,.48,y)*(1.-smoothstep(.58,.742,y))
				bones.append_array([HEAD,HIPS,FOOT_B,FOOT_F])
				weights.append_array([(1.-tuck)*(1.-plant),tuck*(1.-plant),(1.-split)*plant,split*plant])
			elif y<.667:
				var influence:=_upper(group,x,y)
				bones.append_array(influence.slice(0,4))
				weights.append_array(influence.slice(4))
				depth=(influence[6]+influence[7])*(.022 if fore else -.012)
			else:
				var thigh:=THIGH_F if fore else THIGH_B
				var foot:=FOOT_F if fore else FOOT_B
				var a:=HIPS
				var b:=thigh
				var blend:=smoothstep(.667,.745,y)
				if y>.745:
					a=thigh
					b=thigh+1
					blend=smoothstep(.746,.847,y)
				if y>.847:
					a=thigh+1
					b=foot
					blend=smoothstep(.847,.918,y)
				var weight:=smoothstep(.16,.32,width)
				var c:=HIPS
				var d:=HIPS if fore else CAPE
				var part:=clampf((y-.667)/.083,0.,1.)
				if y>.75:
					c=d
					d=foot
					part=smoothstep(.75,.918,y)
				if width<.11:
					c=HIPS
					d=ROOT
					part=smoothstep(.67,.918,y)
					weight=1.-smoothstep(0.,.11,width)
				elif group==0 and fore and y<.742:
					blend*=1.-weight
					c=ARM_F
					d=WRIST_F
					weight=_low_fist(x,y)
					part=smoothstep(.128,.254,width+(y-.47)*.3)
					depth=.022*weight
				bones.append_array([a,b,c,d])
				weights.append_array([(1.-blend)*(1.-weight),blend*(1.-weight),(1.-part)*weight,part*weight])
				if not fore:depth=-.02*weight*(1.-smoothstep(.76,.918,y))
			# 前臂略高于衣身，后发和外摆略低。分区法线随骨骼旋转，脚底保持在原平面。
			var head:=1.-smoothstep(.35,.56,y)
			var nx:=x-.035*head
			if y>.71:nx-=signf(x)*(.132 if group==0 else .212)
			var ny:=lerpf(.594,.23,head)-y
			vertices.append(Vector3(x,.5-y,depth))
			normals.append(Vector3(clampf(nx*2.8,-.65,.65),clampf(ny*2.6,-.47,.56),1.).normalized())
			uvs.append(Vector2(x+.5,y))
			if row<h and col<w:
				var i:=row*(w+1)+col
				indices.append_array([i,i+1,i+w+1,i+1,i+w+2,i+w+1])
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=vertices
	data[Mesh.ARRAY_NORMAL]=normals
	data[Mesh.ARRAY_TEX_UV]=uvs
	data[Mesh.ARRAY_BONES]=bones
	data[Mesh.ARRAY_WEIGHTS]=weights
	data[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	_meshes[group]=mesh
	_bindings[group]=[vertices,bones,weights]
	return mesh

# 两段腿的长度由原绑定点确定，髋部重心移动时先求膝盖，再回解小腿，踝部固定。
func _leg(bone:int,foot:int,side:float,shift:Vector2,spread:float,roll:float) -> void:
	var hip:Vector2=REST[bone]
	var thigh:Vector2=REST[bone+1]-hip
	var calf:Vector2=REST[foot]-REST[bone+1]
	var span:=thigh+calf-shift+Vector2(spread*side,0.)
	if roll!=0.:
		var offset:Vector2=hip-REST[HIPS]
		span+=offset-offset.rotated(roll)
	set_bone_pose_position(foot,Vector3(REST[foot].x+spread*side,REST[foot].y,0.))
	var along:=(thigh.length_squared()-calf.length_squared()+span.length_squared())/(2.*span.length())
	var axis:=span.normalized()
	var knee:=axis*along+Vector2(-axis.y,axis.x)*side*sqrt(maxf(0.,thigh.length_squared()-along*along))
	var angle:=thigh.angle_to(knee)
	set_bone_pose_rotation(bone,Quaternion(Vector3.BACK,angle-roll))
	set_bone_pose_rotation(bone+1,Quaternion(Vector3.BACK,calf.angle_to(span-knee)-angle))

func _turn(bone:int,degrees:float) -> void:
	set_bone_pose_rotation(bone,Quaternion(Vector3.FORWARD,deg_to_rad(degrees)))

func pose(frame:int,values:PackedFloat32Array,idle_step:int,step:Vector2,cel:=-1) -> void:
	var group:=group_for(_id,frame,cel)
	if _group!=group:
		_group=group
		(get_parent() as MeshInstance3D).mesh=_mesh(group)
	if idle_step>=0 and idle_step==_idle_step:return
	_idle_step=idle_step
	var shift:=Vector2(values[0],values[1])*.001
	# 跪地时头已低至腰线，胸、颈和撑地前臂随骨盆转动，双腿按新的髋位回解。
	var kneel:=frame==7
	var roll:=-deg_to_rad(values[2]*.55) if kneel else .0
	var lift:=.0 if kneel else step.y
	set_bone_pose_position(HIPS,Vector3(shift.x,REST[HIPS].y+shift.y,0.))
	set_bone_pose_rotation(HIPS,Quaternion(Vector3.BACK,roll))
	set_bone_pose_position(SPINE,Vector3(0,REST[SPINE].y-REST[HIPS].y+lift,0))
	_leg(THIGH_F,FOOT_F,1.,shift,step.x,roll)
	_leg(THIGH_B,FOOT_B,-1.,shift,step.x,roll)
	_turn(SPINE,.0 if kneel else values[2])
	_turn(HEAD,.0 if kneel else values[3])
	_turn(ARM_F,.0 if kneel else values[4]*.61)
	_turn(WRIST_F,.0 if kneel else values[4]*.39)
	_turn(ARM_B,values[5]*.57)
	_turn(WRIST_B,values[5]*.43)
	_inertia=values[6]
	_cloth()

# 冲击中心向身后压，旁侧顺风偏转。施法者和辅助效果不传递冲击。
func deflect(foot:Vector3,forward:Vector3,wave:Vector3) -> void:
	var push:=.0
	if wave.z>.35:
		var delta:=Vector3(foot.x-wave.x,0.,foot.z-wave.y)
		var r:=delta.length_squared()
		var side:=lerpf(-1.,clampf(delta.dot(forward),-1.,1.),smoothstep(.0,.45,r))
		push=4.*side*smoothstep(.35,1.9,wave.z)*(1.-smoothstep(.25,6.25,r))
	if push!=_pressure:
		_pressure=push
		_cloth()

func _cloth() -> void:
	var gust:=_pressure*maxf(.0,1.-.15*absf(_inertia))
	_turn(CAPE,(_inertia-gust)*.8*_drape.y)
	_turn(HAIR,-(_inertia+gust)*.83*_drape.x)

func _vertex(i:int,data:Array) -> Vector2:
	var v:Vector3=data[0][i]
	var result:=Vector2.ZERO
	for k in range(4*i,4*i+4):
		var weight:float=data[2][k]
		if weight>0.:result+=anchor(data[1][k],Vector2(v.x,v.y))*weight
	return result

# 低手、伸掌、飞踢的接点取自相同的蒙皮三角形，包括 hero 材质 0.5% 的裁边。
func palm(point:Vector2,group:int=_group) -> Vector2:
	var data:Array=_bindings[group]
	point=point/.99
	var y:=.5-point.y
	var col:=clampi(X.bsearch(point.x)-1,0,X.size()-2)
	var row:=clampi(Y.bsearch(y)-1,0,Y.size()-2)
	var u:=inverse_lerp(X[col],X[col+1],point.x)
	var v:=inverse_lerp(Y[row],Y[row+1],y)
	var base:=row*X.size()+col
	var step:=1
	if u+v>1.:
		base+=X.size()+1
		step=-1
		u=1.-u
		v=1.-v
	return _vertex(base,data)*(1.-u-v)+_vertex(base+step,data)*u+_vertex(base+X.size()*step,data)*v

func anchor(bone:int,point:Vector2) -> Vector2:
	var offset:Vector2=point-REST[bone]
	var transformed:=get_bone_global_pose(bone)*Vector3(offset.x,offset.y,0.)
	return Vector2(transformed.x,transformed.y)
