## 构建网页时由原生骨架采样蒙皮矩阵，浏览器与游戏不各维护一份关节角度。
extends RefCounted

const Rig=SkyActor.Rig
const KeyArt=SkyActor.KeyArt
const HZ:=60

static func _cells(actor:SkyActor,extra:bool) -> Array:
	var cells:=[]
	for i in (4 if extra else 8):
		if extra:actor.cel=i
		else:actor.frame=i
		var dim:=actor.sheet.get_size()
		var rect:=actor.frame_rect()
		cells.append([rect.position.x/dim.x,rect.position.y/dim.y,rect.size.x/dim.x,rect.size.y/dim.y])
	actor.reset_motion()
	return cells

# 骨骼矩阵与镜像无关。二维旋转和位移用带符号的 16 位定点数，姿势相同则共享编号。
static func _pose(rig:Rig,bind:Array[Transform3D],poses:Dictionary) -> int:
	var row:=PackedByteArray()
	row.resize(bind.size()*8)
	for i in bind.size():
		var m:=rig.get_bone_global_pose(i)*bind[i]
		row.encode_s16(i*8,roundi(m.basis.x.x*32767.))
		row.encode_s16(i*8+2,roundi(m.basis.x.y*32767.))
		row.encode_s16(i*8+4,roundi(m.origin.x*32767.))
		row.encode_s16(i*8+6,roundi(m.origin.y*32767.))
	if not poses.has(row):poses[row]=poses.size()
	return poses[row]

# 插值不能穿过原画切换。除常规采样外，收录每个关键时刻和补画切换点。
static func _times(id:String,clip:String,extra:bool) -> Array:
	var keys:=SkyActor.Motion.track(id,clip) if clip!="idle" else [[0,0],[3200,0]]
	var duration:int=keys.back()[0]
	var hz:=30 if clip=="idle" else HZ
	var times:={}
	for i in ceili(duration*hz*.001):times[roundi(i*1000./hz)]=true
	var frame:int=keys.front()[1]
	for key in keys:
		if frame!=key[1]:times[key[0]-1]=true
		times[key[0]]=true
		frame=key[1]
	if clip in ["attack","cast","rush","ultimate","ultimate_rush"]:
		times[212]=true
		times[380]=true
	if extra:
		var k:=0
		var last:=-1
		for t in duration+1:
			if k+1<keys.size() and keys[k+1][0]<=t:k+=1
			var cel:=KeyArt.cel(keys[k][1],t,clip,id)
			if cel!=last:
				if t>0:times[t-1]=true
				times[t]=true
			last=cel
	var sorted:=times.keys()
	sorted.sort()
	return sorted

static func _clip(file:FileAccess,actor:SkyActor,model:MeshInstance3D,clip:String,bind:Array[Transform3D],poses:Dictionary,weapon:Dictionary) -> Array:
	actor.reset_motion()
	actor._idle=0.
	var extra:=actor._action_sheet!=null and clip in ["attack","cast","rush","ultimate","ultimate_rush","finish"]
	var times:=_times(actor._art_id,clip,extra)
	var offset:=file.get_position()/2
	if clip=="finish":
		actor.play("rush")
		actor._process(.38)
	if clip!="idle":actor.play(clip)
	var prev:=0
	var salute:=actor.weapon!=null and clip in ["idle","finish"]
	if actor.weapon:
		weapon[clip]=[]
		if extra:weapon["action_"+clip]=[]
		if salute:weapon["victory_"+clip]=[]
	for t:int in times:
		actor._process((t-prev)*.001)
		prev=t
		actor.sync_rig(model)
		var palm:=actor.anchor("front_hand")
		if actor.weapon:
			var base:=SkyActor.Item.pose(actor)
			for value in [base.x,base.y,base.z]:weapon[clip].append(roundi(value*4096.))
		var cel:=KeyArt.cel(actor.frame,t,clip,actor._art_id) if extra else -1
		var point:=Vector2.ZERO
		if cel>=0:
			actor.cel=cel
			actor.sync_rig(model)
			point=actor.anchor("front_hand")
		if actor.weapon and extra:
			var held:=SkyActor.Item.pose(actor)
			for value in [held.x,held.y,held.z]:weapon["action_"+clip].append(roundi(value*4096.))
		if salute:
			# 胜姿绘在站姿网格上，但沿用终结与呼吸的骨骼矩阵。
			var mark:Array=KeyArt.VICTORS[actor._art_id][4]
			var grip:=actor._rig.palm((Vector2(mark[2],mark[3])/627.-Vector2(.5,.5))*Vector2(1.,-1.),Rig.GROUP[0])
			for value in [grip.x,grip.y,-2. if actor._art_id=="ruined_king" else -.04]:
				weapon["victory_"+clip].append(roundi(value*4096.))
		actor.cel=-1
		# 每帧八个 16 位数：毫秒、姿势编号、原画帧、补画帧、两种蒙皮后的掌心。
		file.store_16(t)
		file.store_16(_pose(actor._rig,bind,poses))
		file.store_16(actor.frame)
		file.store_16(cel)
		for v in [palm.x,palm.y,point.x,point.y]:file.store_16(roundi(v*32767.))
	return [offset,times.size()-1,times.back()]

static func bake(parent:Node,folder:String) -> Dictionary:
	var file:=FileAccess.open(folder.path_join("motion.bin"),FileAccess.WRITE)
	var actor:=SkyActor.new()
	parent.add_child(actor)
	actor.set_process(false)
	var model:=MeshInstance3D.new()
	var material:=ShaderMaterial.new()
	material.shader=preload("res://ui/court/hero.gdshader")
	model.material_override=material
	parent.add_child(model)
	# 所有分区共用拓扑。UV、骨骼索引、四个权重每顶点 10 个浮点数。
	var meshes:=[]
	var indices:=PackedInt32Array()
	for group in Rig.GROUP_COUNT:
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
	var bind:Array[Transform3D]=[]
	var poses:={}
	var tracks:={}
	var cells:={}
	var actions:={}
	var items:={}
	var x:={}
	var pad:={}
	var blink:={}
	for id in SkyActor.ALIGNMENT:
		if id in SkyActor.TOWER_CAST.values():
			actor.setup(load("res://resources/characters/tower/"+SkyActor.TOWER_CAST.find_key(id)+".tres"))
		else:
			var gate:bool=id=="mightgai_gate"
			actor.setup(CharacterRegistry.get_character("mightgai" if gate else id),false,gate)
		actor.sync_rig(model)
		if bind.is_empty():
			for bone in actor._rig.get_bone_count():bind.append(actor._rig.get_bone_global_rest(bone).affine_inverse())
		cells[id]=_cells(actor,false)
		if actor._action_sheet:
			var groups:=[]
			for cel in 4:groups.append(Rig.group_for(id,5,cel))
			actions[id]={"image":"action-"+id,"skills":KeyArt.SKILLS[id],"marks":KeyArt.MARKS[id],
				"groups":groups,"cells":_cells(actor,true)}
		tracks[id]={}
		var weapon:={}
		if actor.weapon:
			var item:Dictionary=SkyActor.Item.DATA[id]
			var cell:Vector4=item.cell
			items[id]={"image":item.image,"height":item.height,"pivot":item.pivot,"emit":item.emit,"tint":item.tint,"tracks":weapon,"frames":[],
				"cell":[cell.x,cell.y,cell.z,cell.w],"aspect":cell.z*actor.weapon.get_size().aspect()}
			for p:Vector3 in item.frames:
				items[id].frames.append([p.x/444.,p.y/444.,p.z])
		for clip in ["idle"]+SkyActor.MOTION.keys():
			tracks[id][clip]=_clip(file,actor,model,clip,bind,poses,weapon)
		var marks:Array=SkyActor.ALIGNMENT[id]
		x[id]=marks[0]
		pad[id]=marks[1]
		if marks.size()>2:blink[id]=marks[2]
	var offset:=file.get_position()/2
	assert(poses.size()<=65536,"网页姿势索引超过 16 位")
	# 同一骨骼的数据连续保存，静止骨与重复值可由已有的 HTTP gzip 合并。
	var column:=PackedByteArray()
	column.resize(poses.size()*8)
	for bone in bind.size():
		for row:PackedByteArray in poses:
			column.encode_s64(poses[row]*8,row.decode_s64(bone*8))
		file.store_buffer(column)
	file.close()
	actor.free()
	model.free()
	return {"meshes":meshes,"indices":faces,"groups":Rig.GROUP,"clips":tracks.minato,"bones":bind.size(),
		"tracks":tracks,"poses":offset,"poseCount":poses.size(),"cells":cells,"actions":actions,
		"victors":KeyArt.VICTORS,"items":items,"x":x,"pad":pad,"blink":blink}
