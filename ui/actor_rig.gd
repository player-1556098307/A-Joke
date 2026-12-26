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
static var _meshes:={}
var _group:=-1
var _idle_step:=-1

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

# 上半身的核心与附肢分别两权重混合，脸部只跟随颈骨。掌心出手和抱拳时使用不同的分区。
static func _mesh(group:int) -> ArrayMesh:
	const W:=20
	const H:=24
	var vertices:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var uvs:=PackedVector2Array()
	var weights:=PackedFloat32Array()
	var bones:=PackedInt32Array()
	var indices:=PackedInt32Array()
	for row in H+1:
		var y:=float(row)/H
		for col in W+1:
			var x:=float(col)/W-.5
			var width:=absf(x)
			var fore:=x>=0.
			var a:=HIPS
			var b:=SPINE
			var c:=ARM_F if fore else ARM_B
			var d:=c+1
			var blend:=1.-smoothstep(.47,.656,y)
			var part:=0.
			var weight:=0.
			if y<.65:
				var collar:=.43 if group==1 else .386
				if y<.47:
					a=SPINE
					b=HEAD
					blend=1.-smoothstep(collar-.075,.47,y)
				if x<-.17 and y<.42:
					c=HEAD
					d=HAIR
					weight=smoothstep(.177,.31,width)*(1.-smoothstep(.235,.42,y))
					part=smoothstep(.18,.42,width)
				else:
					var cast:=fore and group==2
					var reach:=smoothstep(.126,.232,width) if cast else smoothstep(.043,.153,width)*(1.-smoothstep(.178,.328,width))
					var upper:=smoothstep(.225,.365,y) if cast else smoothstep(collar,.57,y)
					weight=reach*upper*(1.-smoothstep(.44,.65,y))
					part=smoothstep(.123,.254,width+maxf(0.,y-.47)*.3)
			else:
				var thigh:=THIGH_F if fore else THIGH_B
				var foot:=FOOT_F if fore else FOOT_B
				b=thigh
				blend=smoothstep(.65,.745,y)
				if y>.745:
					a=thigh
					b=thigh+1
					blend=smoothstep(.746,.847,y)
				if y>.847:
					a=thigh+1
					b=foot
					blend=smoothstep(.847,.918,y)
				weight=smoothstep(.14,.31,width)
				c=HIPS
				d=HIPS if fore else CAPE
				part=smoothstep(.65,.75,y)
				if y>.75:
					c=d
					d=foot
					part=smoothstep(.75,.918,y)
				if width<.14:
					c=HIPS
					d=ROOT
					part=smoothstep(.67,.918,y)
					weight=1.-smoothstep(0.,.14,width)
			vertices.append(Vector3(x,.5-y,0))
			normals.append(Vector3.BACK)
			uvs.append(Vector2(x+.5,y))
			bones.append_array([a,b,c,d])
			weights.append_array([(1.-blend)*(1.-weight),blend*(1.-weight),(1.-part)*weight,part*weight])
			if row<H and col<W:
				var i:=row*(W+1)+col
				indices.append_array([i,i+1,i+W+1,i+1,i+W+2,i+W+1])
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
	return mesh

# 两段腿的长度由原绑定点确定，髋部重心移动时先求膝盖，再回解小腿，踝部固定。
func _leg(bone:int,foot:int,side:float,shift:Vector2,spread:float) -> void:
	var hip:Vector2=REST[bone]
	var thigh:Vector2=REST[bone+1]-hip
	var calf:Vector2=REST[foot]-REST[bone+1]
	var span:=thigh+calf-shift+Vector2(spread*side,0.)
	set_bone_pose_position(foot,Vector3(REST[foot].x+spread*side,REST[foot].y,0.))
	var along:=(thigh.length_squared()-calf.length_squared()+span.length_squared())/(2.*span.length())
	var axis:=span.normalized()
	var knee:=axis*along+Vector2(-axis.y,axis.x)*side*sqrt(maxf(0.,thigh.length_squared()-along*along))
	var angle:=thigh.angle_to(knee)
	set_bone_pose_rotation(bone,Quaternion(Vector3.BACK,angle))
	set_bone_pose_rotation(bone+1,Quaternion(Vector3.BACK,calf.angle_to(span-knee)-angle))

func _turn(bone:int,degrees:float) -> void:
	set_bone_pose_rotation(bone,Quaternion(Vector3.FORWARD,deg_to_rad(degrees)))

func pose(frame:int,values:PackedFloat32Array,idle_step:int,step:Vector2) -> void:
	if _group!=GROUP[frame]:
		_group=GROUP[frame]
		if not _meshes.has(_group):_meshes[_group]=_mesh(_group)
		(get_parent() as MeshInstance3D).mesh=_meshes[_group]
	if idle_step>=0 and idle_step==_idle_step:return
	_idle_step=idle_step
	var shift:=Vector2(values[0],values[1])*.001
	set_bone_pose_position(HIPS,Vector3(shift.x,REST[HIPS].y+shift.y,0.))
	set_bone_pose_position(SPINE,Vector3(0,REST[SPINE].y-REST[HIPS].y+step.y,0))
	_leg(THIGH_F,FOOT_F,1.,shift,step.x)
	_leg(THIGH_B,FOOT_B,-1.,shift,step.x)
	_turn(SPINE,values[2])
	_turn(HEAD,values[3])
	_turn(ARM_F,values[4]*.61)
	_turn(WRIST_F,values[4]*.39)
	_turn(ARM_B,values[5]*.57)
	_turn(WRIST_B,values[5]*.43)
	_turn(CAPE,values[6]*.8)
	_turn(HAIR,-values[6]*.83)

func anchor(bone:int,point:Vector2) -> Vector2:
	var offset:Vector2=point-REST[bone]
	var transformed:=get_bone_global_pose(bone)*Vector3(offset.x,offset.y,0.)
	return Vector2(transformed.x,transformed.y)
