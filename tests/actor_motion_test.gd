## 用引擎实际的绑定矩阵和四权重重建每个关键姿势，检查足底锁定和网格翻转。
extends Node

const Rig = SkyActor.Rig
var actor:=SkyActor.new()
var model:=MeshInstance3D.new()
var passed:=0
var failed:=0
var meshes:={}
var min_area:=INF
var max_area:=0.
var triangles:=0

func check(ok:bool,msg:String) -> void:
	if ok:passed+=1
	else:
		failed+=1
		print("FAIL: ",msg)

func _skin(rig:Rig) -> bool:
	var skin:=model.skin
	if not skin or skin.get_bind_count()!=rig.get_bone_count():return false
	if not meshes.has(model.mesh):
		meshes[model.mesh]=model.mesh.surface_get_arrays(0)
	var arrays:Array=meshes[model.mesh]
	var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var bones:PackedInt32Array=arrays[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=arrays[Mesh.ARRAY_WEIGHTS]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var bind:Array[Transform3D]=[]
	for i in skin.get_bind_count():
		bind.append(rig.get_bone_global_pose(i)*skin.get_bind_pose(i))
	for foot in [Rig.FOOT_B,Rig.FOOT_F]:
		var ankle:Vector2=Rig.REST[foot]
		var shin:=Rig.SHIN_B if foot==Rig.FOOT_B else Rig.SHIN_F
		if rig.anchor(shin,ankle).distance_to(rig.anchor(foot,ankle))>.002:return false
	var points:=PackedVector3Array()
	for i in vertices.size():
		var v:=Vector3.ZERO
		for j in 4:
			var k:=4*i+j
			v+=(bind[bones[k]]*vertices[i])*weights[k]
		if vertices[i].y<-.42 and absf(v.y-vertices[i].y)>.0002:return false
		points.append(v)
	for i in range(0,indices.size(),3):
		var a:=indices[i]
		var b:=indices[i+1]
		var c:=indices[i+2]
		var rest:=(vertices[b]-vertices[a]).cross(vertices[c]-vertices[a]).z
		var ratio:=(points[b]-points[a]).cross(points[c]-points[a]).z/rest
		min_area=minf(min_area,ratio)
		max_area=maxf(max_area,ratio)
		triangles+=1
		if ratio<.35 or ratio>1.65:return false
	return true

func _atlas(cd:CharacterData,gate:=false) -> void:
	actor.setup(cd,false,gate)
	actor.sync_rig(model)
	var id:=actor._art_id
	var marks:Array=SkyActor.ALIGNMENT.get(id,[])
	var complete:bool=marks.size()>=2 and marks[0].size()==8 and marks[1].size()==8
	check(actor.sheet!=null and complete,"registered "+id)
	if complete:
		for i in 8:
			actor.frame=i
			check(actor.frame_offset()==Vector2(marks[0][i],marks[1][i])/444.,"foot alignment %s/%d"%[id,i])
		check(actor._blink_shift==(marks[2] if marks.size()>2 else 0),"blink alignment "+id)
	actor.play("rush")
	actor._process(.38)
	actor.sync_rig(model)
	check(actor.frame==5 and actor.anchor("front_hand").x>.22 and actor.anchor("head").y>.5,"release "+id)

func _ready() -> void:
	var reduced:=SettingsManager.reduced_fx
	SettingsManager.reduced_fx=false
	add_child(actor)
	actor.set_process(false)
	add_child(model)
	var material:=ShaderMaterial.new()
	material.shader=load("res://ui/court/hero.gdshader")
	model.material_override=material
	for item in CharacterRegistry.list():_atlas(item.resource)
	_atlas(CharacterRegistry.get_character("mightgai"),true)
	for key in SkyActor.TOWER_CAST:_atlas(load("res://resources/characters/tower/"+key+".tres"))
	var cd:=CharacterRegistry.get_character("minato")
	actor.setup(cd)
	check(actor.frame_offset()==Vector2(-19,4)/444. and actor._blink_shift==12,"Minato registration")
	actor.sync_rig(model)
	# 当前帧仍为眨眼帧时换装，不能沿用前一张脸的横偏。
	actor.frame=2
	for key in ["minato","mightgai","caster"]:
		actor.set_identity(CharacterRegistry.get_character(key),false)
		actor.sync_rig(model)
		var offset:=Vector2(actor._blink_shift/444.,.42)
		check(material.get_shader_parameter("blink")==offset,"blink registration after same-frame swap "+key)
	actor.setup(cd)
	actor.sync_rig(model)
	check(model.get_node(model.skeleton) is Skeleton3D and actor._rig.get_bone_count()==16,"skeleton bound")
	for action in SkyActor.MOTION:
		actor.reset_motion()
		if action=="finish":
			actor.play("rush")
			actor._process(.38)
		actor.play(action)
		var at:=0
		for key in SkyActor.MOTION[action]:
			actor._process((key[0]-at)*.001)
			at=key[0]
			actor.sync_rig(model)
			check(actor.frame==key[1] and _skin(actor._rig),"%s %d ms"%[action,at])
	check(meshes.size()==3,"shared meshes for ready, lowered and release poses")
	for speed in [.5,1.,1.5,2.,3.]:
		for move in ["cast","attack","rush"]:
			actor.reset_motion()
			actor.play(move,speed,-1.)
			actor._process(ArenaFX.IMPACT/speed)
			actor.sync_rig(model)
			check(actor.frame==5 and actor.left and actor.anchor("front_hand").x<-.22,"%s at %s×"%[move,speed])
			actor.left=false
			actor.play("finish",speed,-1.)
			actor._process(.06/speed)
			check(actor.left and actor.frame==5,"hold contact through handoff")
			actor._process(.61/speed)
			check(not actor.left and actor._move.is_empty() and actor.frame==0,"release direction after recovery")
	actor.play("finish")
	check(actor.frame==0,"late finish does not replay the attack")
	actor.play("fall")
	actor._process(.41)
	actor.setup(cd)
	check(actor._move=="revive" and actor.frame==7,"rise begins on the kneeling frame")
	actor._process(.55)
	check(actor.frame==0 and not actor._down,"rise recovers")
	actor.setup(load("res://resources/characters/tower/破败王者（怒）.tres"))
	var contact:=ArenaFX.contact("普攻",1)
	actor.play("attack",1.,1.,contact,"普攻")
	actor._process(contact+.152)
	check(actor.frame==5,"greatsword follows through the bonus impact")
	actor._process(.15)
	check(actor.frame==0 and actor._move=="","greatsword recovers on time")
	# 未绑定图集的同名角色应保留自己的头像；强化副本应沿用模板骨架。
	var medic:CharacterData=load("res://resources/characters/tower/医疗兵.tres")
	var copy:CharacterData=medic.duplicate()
	copy.template_path=medic.resource_path
	copy.character_name="强化医疗兵"
	actor.setup(copy)
	actor.sync_rig(model)
	check(actor._art_id=="medic" and actor.sheet and model.skin,"boosted tower template uses the same rig")
	var portrait:CharacterData=load("res://resources/characters/tower/术师.tres").duplicate()
	actor.setup(portrait)
	actor.sync_rig(model)
	check(actor._portrait==portrait.portrait and actor._portrait!=null,"unregistered namesake retains its own portrait")
	check(not actor.sheet and model.mesh is QuadMesh and not model.skin,"restore a portrait without skinning")
	check(actor.frame_offset()==Vector2(0,10./444.) and actor._blink_shift==0.,"portrait clears previous alignment")
	actor.setup(cd)
	actor.sync_rig(model)
	check(actor.sheet!=null and model.mesh is ArrayMesh and model.skin!=null,"rebind after portrait")
	SettingsManager.reduced_fx=reduced
	print("TRIANGLES ",triangles," area ratios ",min_area," to ",max_area)
	print("PASS=%d FAIL=%d"%[passed,failed])
	get_tree().quit(1 if failed else 0)
