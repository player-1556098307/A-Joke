## 验证实际裁切后的掌点、近景面部刚性、接地与 Web 共用的索引。
extends Node

const Rig=SkyActor.Rig
const Figure=preload("res://ui/court/figure.gd")
var actor:=SkyActor.new()
var figure:=Figure.new()
var passed:=0
var failed:=0

func check(ok:bool,label:String) -> void:
	if ok:passed+=1
	else:
		failed+=1
		print("FAIL ",label)

func atlas(cd:CharacterData,gate:=false) -> void:
	actor.setup(cd,false,gate)
	var id:=actor._art_id
	check(actor.sheet!=null and SkyActor.MARKS.has(id),"calibration "+id)
	if not actor.sheet or id not in SkyActor.MARKS:return
	var original:=actor.sheet
	var image:=original.get_image()
	for frame in 6:
		actor.frame=frame
		actor.sync_rig(figure.model)
		var hand:=actor.anchor("front_hand")
		var raw:Vector2=SkyActor.MARKS[id][SkyActor.PALM_INDEX[frame]]/444.
		var rect:=actor.frame_rect()
		if frame==2:rect.position.x=0. # 眨眼时手和躯干取原站姿。
		var pixel:=Vector2i(rect.position+rect.size*raw)
		check(image.get_pixelv(pixel).a>.9,"palm on ink %s/%d"%[id,frame])
		var expected:=(raw-Vector2(.5,.5))*Vector2(1.,-1.)/.99
		var pad:=actor.frame_offset()
		check(hand.distance_to(expected+Vector2(pad.x,.5-pad.y))<.0001,"bind position "+id)
		if id in SkyActor.TOWER_CAST.values() and frame in [0,1,3,5]:
			# 接触影的中心应落在靴底，不能把披风或裙摆当成鞋跟。
			for foot in ["front_foot","rear_foot"]:
				var uv:=Vector2(.5+actor.anchor(foot).x-pad.x,1.-pad.y-12./444.)
				var heel:=Vector2i(rect.position+rect.size*uv)
				check(image.get_pixelv(heel).a>.5,"sole on ink %s/%d %s"%[id,frame,foot])
		actor.left=true
		check(actor.anchor("front_hand").is_equal_approx(hand*Vector2(-1.,1.)),"mirror "+id)
		actor.left=false
		if frame in [0,1]:
			var flex:=actor._pose.duplicate()
			flex[4]=8.
			actor._rig.pose(frame,flex,-1,Vector2.ZERO)
			check(actor.anchor("front_hand").distance_to(hand)>.001,"independent low wrist "+id)
	if id not in SkyActor.KeyArt.SKILLS:return
	check(actor._action_sheet!=null,"extra poses "+id)
	if not actor._action_sheet:return
	# 素材格号可以变化而原骨架轨的帧号不变，缓存必须识别两者。
	for i in 4:
		actor.cel=i
		actor.sync_rig(figure.model)
		figure.update_art(actor,actor.sheet,1.)
		var mark:Array=SkyActor.KeyArt.MARKS[id][i]
		var point:=(Vector2(mark[2],mark[3])/627.-Vector2(.5,.5))*Vector2(1.,-1.)/.99
		var rect:=actor.frame_rect()
		var corner:=rect.position/actor.sheet.get_size()
		var span:=rect.size/actor.sheet.get_size()
		var cell:=Vector4(corner.x,corner.y,span.x,span.y)
		check(figure.mat.get_shader_parameter("cell").is_equal_approx(cell),"action crop %s/%d"%[id,i])
		var expected:=point+Vector2(mark[0]/627.,.5-mark[1]/627.)
		check(actor.anchor("front_hand").distance_to(expected)<.0001,"action contact %s/%d"%[id,i])
		if actor._rig._group in [Rig.HIGH,Rig.SPREAD]:
			var raised:=actor._pose.duplicate()
			raised[4]=6.
			actor._rig.pose(actor.frame,raised,-1,Vector2.ZERO,i)
			check(actor.anchor("front_hand").distance_to(expected)>.007,"raised hand clears head "+id)
	actor.reset_motion()
	actor.sync_rig(figure.model)
	figure.update_art(actor,actor.sheet,1.)
	check(figure.mat.get_shader_parameter("sheet")==original,"restore original "+id)

# 截取眼睛两侧与下颌，检查前臂是否带动面部宽高和剪切。
func face(id:String,at:float,eyes:Vector2) -> void:
	actor.setup(CharacterRegistry.get_character(id))
	actor.play("rush",1.,1.,.38,SkyActor.KeyArt.SKILLS[id][0])
	actor._process(at)
	actor.sync_rig(figure.model)
	check(actor.cel>=0,"key art "+id)
	check_face(id,eyes/627.)

func check_face(id:String,uv:Vector2) -> void:
	var p:=(uv-Vector2(.5,.5))*Vector2(1.,-1.)
	var rig:=actor._rig
	var across:=(rig.palm(p+Vector2(.046,0.))-rig.palm(p-Vector2(.046,0.)))*.99/.092
	var down:=(rig.palm(p-Vector2(0.,.061))-rig.palm(p+Vector2(0.,.025)))*.99/.086
	check(absf(across.length()-1.)<.025 and absf(down.length()-1.)<.025 and absf(across.dot(down))<.03,
		"face preserves proportions "+id)

# 伸指与托掌的上下轮廓不能在回腕时被头骨和手腕分别拉开。
func palm(id:String,action:String,rear:=Vector2.ZERO,cel:=2) -> void:
	actor.setup(CharacterRegistry.get_character(id))
	actor.play(action,1.,1.,.38,SkyActor.KeyArt.SKILLS[id][0])
	var mark:Array=SkyActor.KeyArt.MARKS[id][cel]
	var pixel:=Vector2(mark[2],mark[3]) if rear==Vector2.ZERO else rear
	var p:=(pixel/627.-Vector2(.5,.5))*Vector2(1.,-1.)
	for time in ([.12,.142] if cel==1 else [.176,.38]):
		actor._process(time-actor._elapsed*.001)
		actor.sync_rig(figure.model)
		var rig:=actor._rig
		var x:=rig.palm(p+Vector2(.041,0.))-rig.palm(p-Vector2(.041,0.))
		var y:=rig.palm(p+Vector2(0.,.022))-rig.palm(p-Vector2(0.,.022))
		var area:=x.cross(y)*.99*.99/(.082*.044)
		check(actor.cel==cel and absf(area-1.)<.065,"palm volume %s at %.3f"%[id,time])

func check_sword() -> void:
	var king:=load(CharacterRegistry.TOWER_DIR+"破败王者（怒）.tres") as CharacterData
	var length:float=SkyActor.Item.DATA.ruined_king.height*SkyActor.Item.DATA.ruined_king.pivot
	for reversed in [false,true]:
		for pitch in [.16,.41]:
			actor.setup(king)
			actor.play("attack",1.,-1. if reversed else 1.,.274,"普攻")
			var cells:={}
			var airborne:=false
			var clipped:=false
			var drift:=0.
			var basis:=Basis(Vector3.RIGHT,-pitch).scaled(Vector3.ONE*1.8)
			for n in 65:
				actor._process(1./60.)
				actor.sync_rig(figure.model)
				figure.model.transform=Transform3D(basis,basis.y*(.5-actor.frame_offset().y)/.99)
				figure.update_art(actor,actor.sheet,-1. if actor.left else 1.)
				var sword:=figure.item
				var tip:=sword.to_global(Vector3.UP*length)
				clipped=clipped or tip.y<.011
				airborne=airborne or tip.y>1.
				if actor.cel>=0:cells[actor.cel]=true
				if n>=36:
					drift=maxf(drift,absf(tip.y-.012))
					drift=maxf(drift,sword.contact.global_position.distance_to(tip))
			check(cells.keys()==[0,1,2,3],"draw, two-hand raise, brake, release")
			check(not clipped and airborne,"sword clears the floor during the whole swing")
			check(drift<.00001 and figure.item.contact.visible,"resting tip stays on its contact shadow")
			check(figure.item._arc.is_empty(),"swing ribbon drains on return")
	actor.setup(CharacterRegistry.get_character("minato"))
	actor.sync_rig(figure.model)
	figure.update_art(actor,actor.sheet,1.)
	check(figure.item==null and not actor.weapon,"no weapon survives an identity change")

func _ready() -> void:
	add_child(actor)
	actor.set_process(false)
	add_child(figure)
	var indices:PackedInt32Array=Rig._mesh(0).surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	for group in Rig.GROUP_COUNT:
		var data:=Rig._mesh(group).surface_get_arrays(0)
		check(data[Mesh.ARRAY_INDEX]==indices,"shared indices %d"%group)
		var relief:=false
		for v:Vector3 in data[Mesh.ARRAY_VERTEX]:
			if v.z>.01:relief=true
		check(relief,"forearm depth %d"%group)
	for row in CharacterRegistry.list():atlas(row.resource)
	atlas(CharacterRegistry.get_character("mightgai"),true)
	for key in SkyActor.TOWER_CAST:atlas(load("res://resources/characters/tower/"+key+".tres"))
	# 后撤前最后一个屈膝姿势最容易将眼睛带进肩关节的混合区。
	actor.setup(load("res://resources/characters/tower/狂战士.tres"))
	actor.play("evade")
	actor._process(.06499)
	actor.sync_rig(figure.model)
	var eye:=Vector2(1620,191)*actor.sheet.get_width()/1774.
	var crop:=actor.frame_rect()
	check_face("berserker",(eye-crop.position)/crop.size)
	face("sasuke",.249,Vector2(468,291))
	face("sasuke2",.212,Vector2(281,144))
	face("minato",.354,Vector2(439,202))
	palm("herta","attack")
	palm("big_herta","cast")
	palm("caster","cast")
	palm("oberon","ultimate")
	palm("shisui","cast",Vector2(102,352))
	palm("sasuke2","cast",Vector2(80,341))
	palm("hashirama","ultimate")
	palm("edohashirama","cast",Vector2.ZERO,1)
	palm("sasuke2","ultimate",Vector2.ZERO,1)
	palm("naruto_fy","cast",Vector2.ZERO,1)
	palm("emiya","cast",Vector2.ZERO,1)
	for clip in ["fall","revive"]:
		actor.reset_motion()
		actor.play(clip)
		actor._process(.166 if clip=="fall" else .13299)
		actor.sync_rig(figure.model)
		var rig:=actor._rig
		var cheek:=Vector2(.126,-.096)
		check(actor.frame==7 and rig.palm(cheek*.99).distance_to(rig.anchor(Rig.HIPS,cheek))<.0002,
			"folded torso supports face "+clip)
	actor.reset_motion()
	actor.sync_rig(figure.model)
	var rig:=actor._rig
	var hair:=rig.get_bone_pose(Rig.HAIR)
	var head:=rig.get_bone_global_pose(Rig.HEAD)
	rig.deflect(Vector3.ZERO,Vector3.RIGHT,Vector3(0,0,.28))
	check(rig.get_bone_pose(Rig.HAIR)==hair,"support has no pressure")
	rig.deflect(Vector3.ZERO,Vector3.RIGHT,Vector3(0,0,2))
	check(rig.get_bone_pose(Rig.HAIR)!=hair and rig.get_bone_global_pose(Rig.HEAD)==head,"gust only moves loose ends")
	rig.deflect(Vector3(3,0,0),Vector3.RIGHT,Vector3(0,0,2))
	check(rig.get_bone_pose(Rig.HAIR)==hair,"distant pressure clears")
	figure.model.position=Vector3.UP*(.5-actor.frame_offset().y)
	figure.update_art(actor,actor.sheet,1.)
	var soles:Vector4=figure.contact.material_override.get_shader_parameter("soles")
	check(soles.x>0. and soles.y<0. and soles.z<.001,"both shoes grounded")
	figure.model.position.y+=.16
	figure.update_art(actor,actor.sheet,1.)
	soles=figure.contact.material_override.get_shader_parameter("soles")
	check(soles.z>.15,"airborne contact fades")
	var decal:=figure.contact.material_override
	figure.mark(-1.,true)
	check(decal.get_shader_parameter("ring")==Vector2(-1.,1.) and decal.get_shader_parameter("brush") is Texture2D,"marked ring leaves badge clearance")
	figure.mark(0.,false)
	check(decal.get_shader_parameter("ring")==Vector2.ZERO,"ground marker clears")
	figure.update_source(Vector3.LEFT,Color.RED,.8)
	check(figure.mat.get_shader_parameter("source").x<0.,"light faces cast")
	figure.update_source(Vector3.RIGHT,Color.RED,0.)
	check(figure.mat.get_shader_parameter("source").w==0.,"light decays")
	check_sword()
	print("PASS=%d FAIL=%d"%[passed,failed])
	get_tree().quit(1 if failed else 0)
