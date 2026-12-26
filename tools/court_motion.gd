## 构建网页时由原生骨架采样蒙皮矩阵，浏览器与游戏不各维护一份关节角度。
extends RefCounted

const Rig=preload("res://ui/actor_rig.gd")
const HZ:=60

static func bake(parent:Node,folder:String) -> Dictionary:
	var file:=FileAccess.open(folder.path_join("motion.bin"),FileAccess.WRITE)
	var clips:={}
	var actor:=SkyActor.new()
	parent.add_child(actor)
	actor.setup(CharacterRegistry.get_character("minato"))
	var model:=MeshInstance3D.new()
	var material:=ShaderMaterial.new()
	material.shader=preload("res://ui/court/hero.gdshader")
	model.material_override=material
	parent.add_child(model)
	actor.sync_rig(model)
	var rig:Skeleton3D=model.get_node("PoseRig")
	# 三组绑定共用拓扑。UV、骨骼索引、四个权重每顶点 10 个浮点数。
	var meshes:=[]
	var indices:=PackedInt32Array()
	for group in range(Rig.GROUP.max()+1):
		var data:=Rig._mesh(group).surface_get_arrays(0)
		var uvs:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
		var values:=PackedFloat32Array()
		for i in uvs.size():
			values.append_array([uvs[i].x,uvs[i].y])
			for attribute in [Mesh.ARRAY_BONES,Mesh.ARRAY_WEIGHTS]:
				for j in 4:values.append(data[attribute][i*4+j])
		meshes.append([file.get_position()/4,values.size()])
		file.store_buffer(values.to_byte_array())
		indices=data[Mesh.ARRAY_INDEX]
	var faces:=[file.get_position()/4,indices.size()]
	file.store_buffer(indices.to_byte_array())
	var bind:=[]
	for bone in rig.get_bone_count():bind.append(rig.get_bone_global_rest(bone).affine_inverse())
	for clip in ["idle"]+SkyActor.MOTION.keys():
		actor.reset_motion()
		actor._idle=0.
		var duration:=3200 if clip=="idle" else int(SkyActor.MOTION[clip].back()[0])
		var steps:=ceili(HZ*duration/1000.)
		clips[clip]=[file.get_position()/4,steps,duration]
		if clip=="finish":
			actor.play("rush")
			actor._process(.38)
		if clip!="idle":actor.play(clip)
		for i in steps+1:
			actor._process(0. if not i else duration/(steps*1000.))
			actor.sync_rig(model)
			file.store_float(actor.frame)
			for bone in bind.size():
				var transform:Transform3D=rig.get_bone_global_pose(bone)*bind[bone]
				file.store_float(transform.basis.x.x)
				file.store_float(transform.basis.x.y)
				file.store_float(transform.origin.x)
				file.store_float(transform.origin.y)
	file.close()
	actor.free()
	model.free()
	var x:={}
	var pad:={}
	var blink:={}
	for id in SkyActor.ALIGNMENT:
		var marks:Array=SkyActor.ALIGNMENT[id]
		x[id]=marks[0]
		pad[id]=marks[1]
		if marks.size()>2:blink[id]=marks[2]
	return {"meshes":meshes,"indices":faces,"groups":Rig.GROUP,"clips":clips,"bones":bind.size(),
		"x":x,"pad":pad,"blink":blink}
