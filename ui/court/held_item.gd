## 刃面与法杖单独握持，复用角色的掌心蒙皮坐标和当前镜头朝向。
extends MeshInstance3D

const Forms=preload("res://ui/court/forms.gd")
# 每件兵器使用同一组休息、蓄势、攻防、退场握点。前两分量是画格像素，z 是持握角。
const DATA:={
	"ruined_king":{"image":"ruined_blade","height":1.07,"pivot":.793,"emit":.746,"cell":Vector4(0.,0.,1.,1.),
		"tint":"#64ffcf","frames":[Vector3(151,315,-2.37),Vector3(152,316,-2.37),Vector3(151,315,-2.37),
		Vector3(238,287,-.69),Vector3(103,277,-1.34),Vector3(318,245,1.54),Vector3(202,297,-1.80),Vector3(232,309,1.823)]},
	"medic":{"image":"staves","height":.91,"pivot":.695,"emit":.526,"cell":Vector4(.05,0.,.45,1.),
		"cast":[Vector3(178,343,-.23),Vector3(123,333,-.12),Vector3(154,315,-.32),Vector3(115,304,-.24)],
		"tint":"#ffdb84","frames":[Vector3(171,298,-.56),Vector3(113,258,-.34),Vector3(171,298,-.56),
		Vector3(204,273,-.83),Vector3(104,235,-1.15),Vector3(173,248,-.79),Vector3(192,217,-1.04),Vector3(160,396,-1.42)]},
	"sorcerer":{"image":"staves","height":.95,"pivot":.68,"emit":.582,"cell":Vector4(.50,0.,.45,1.),
		"cast":[Vector3(114,321,-.32),Vector3(91,333,-.19),Vector3(137,360,-.50),Vector3(143,362,-.38)],
		"tint":"#bd93ff","frames":[Vector3(191,287,-.64),Vector3(117,258,-.41),Vector3(191,287,-.64),
		Vector3(214,286,-.94),Vector3(116,245,-1.24),Vector3(144,265,-.73),Vector3(185,223,-1.23),Vector3(206,399,-1.47)]}
}
var paint:=ShaderMaterial.new()
var contact:MeshInstance3D
var _edge:ImmediateMesh
var _arc:Array[Dictionary]=[]

static func pose(actor,flat:=false) -> Vector3:
	var i:int=actor.frame
	var mark:Vector3=DATA[actor._art_id].frames[i]
	var p:=(Vector2(mark.x,mark.y)/444.-Vector2(.5,.5))*Vector2(1.,-1.)
	# 持杖者用后手握杖、前手施法。胜姿与剑招的主手本身就是握点。
	if actor.cel>=0 and DATA[actor._art_id].has("cast"):
		mark=DATA[actor._art_id].cast[actor.cel]
		p=(Vector2(mark.x,mark.y)/627.-Vector2(.5,.5))*Vector2(1.,-1.)
	elif actor.cel>=0 or actor._victory:
		var hand:Array=actor._key_mark()
		p=(Vector2(hand[2],hand[3])/627.-Vector2(.5,.5))*Vector2(1.,-1.)
	if not flat and is_instance_valid(actor._rig):p=actor._rig.palm(p)
	var tilt:=mark.z
	var t:float=actor._time
	if actor._art_id=="ruined_king":
		if actor._move=="attack":
			match actor.cel:
				0:tilt=-1.72+.48*smoothstep(65.,155.,t)
				1:tilt=.68+.44*smoothstep(233.,288.,t)
				2:tilt=1.56+.24*smoothstep(542.,590.,t)
				3:tilt=-1.62-.75*smoothstep(590.,665.,t)
				_:
					if i==0:tilt+=.65*smoothstep(.0,65.,t)*(1.-smoothstep(471.,568.,t))
					elif i==4:tilt+=1.84*smoothstep(166.,226.,t)
					elif i==5:tilt=1.12+.486*smoothstep(288.,368.,t)+.093*sin(PI*smoothstep(380.,542.,t))
		if flat:
			var limit:=acos(-clampf((.5+p.y-actor.frame_offset().y)/(.793*1.07),0.,1.))
			tilt=clampf(tilt,-limit,limit)
	elif actor._victory:tilt=-.04
	elif actor.cel<0 and actor._move in ["cast","attack"] and i==5:
		tilt-=.22*sin(PI*smoothstep(168.,510.,t))
	return Vector3(p.x,p.y,tilt)

func _init(actor) -> void:
	name=actor._art_id
	var detail:Dictionary=DATA[name]
	var height:float=detail.height
	var pivot:float=detail.pivot
	var cell:Vector4=detail.cell
	# 握柄中段从手掌后穿过，护手和刃面在掌前。刀尖和把尾保持刚性。
	var f:=Forms.new()
	var bands:=[Vector2(0.,.0),Vector2(pivot-.058,.04),Vector2(pivot-.042,-.04),
		Vector2(pivot+.046,-.04),Vector2(pivot+.06,.04),Vector2(1.,.04)]
	var w:float=height*cell.z*actor.weapon.get_width()/(2.*actor.weapon.get_height())
	for j in bands.size()-1:
		var a:Vector2=bands[j]
		var b:Vector2=bands[j+1]
		var hi:=(pivot-a.x)*height
		var lo:=(pivot-b.x)*height
		f.quad(Vector3(-w,hi,a.y),Vector3(w,hi,a.y),Vector3(w,lo,b.y),Vector3(-w,lo,b.y),
			Vector3.BACK,Color.WHITE,Rect2(0.,a.x,1.,b.x-a.x))
	mesh=f.st.commit()
	paint.shader=preload("res://ui/court/hero.gdshader")
	paint.set_shader_parameter("sheet",actor.weapon)
	paint.set_shader_parameter("cell",cell)
	paint.set_shader_parameter("source",Vector4(.45,.72,.25,.36))
	paint.set_shader_parameter("light_tint",Color(detail.tint))
	material_override=paint
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	if actor._art_id=="ruined_king":
		contact=MeshInstance3D.new()
		contact.mesh=PlaneMesh.new()
		contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		contact.top_level=true
		var ink:=ShaderMaterial.new()
		ink.shader=preload("res://ui/court/contact.gdshader")
		ink.set_shader_parameter("tip",true)
		contact.material_override=ink
		add_child(contact)
		contact.hide()
		_edge=ImmediateMesh.new()
		var sweep:=MeshInstance3D.new()
		sweep.mesh=_edge
		sweep.top_level=true
		sweep.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fog:=StandardMaterial3D.new()
		fog.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		fog.cull_mode=BaseMaterial3D.CULL_DISABLED
		fog.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
		fog.vertex_color_use_as_albedo=true
		sweep.material_override=fog
		add_child(sweep)

# 只在换手上挑与前刺时取样实际刃锋。约三帧的弧光不跟随下一次转身。
func _trace(t:float,start:Vector3,blade:Vector3) -> void:
	if _arc:
		_edge.clear_surfaces()
		if t<_arc.back().t or t>421.:_arc.clear()
	if t<151. or t>421.:return
	while _arc and t-_arc[0].t>62.:_arc.pop_front()
	if _arc.size()>1 and t-_arc[-2].t<9.:_arc.pop_back()
	_arc.append({"t":t,"base":start,"blade":blade})
	if _arc.size()<2:return
	_edge.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(1,_arc.size()):
		var a:=_arc[i-1]
		var b:=_arc[i]
		for j in range(0 if i==1 else 1,4):
			var u:=float(j)/3.
			var light:=(1.-smoothstep(0.,62.,t-lerpf(a.t,b.t,u)))*(1.-smoothstep(334.,421.,t))
			var h:Vector3=a.base.lerp(b.base,u)
			var ray:Vector3=a.blade.slerp(b.blade,u)
			_edge.surface_set_color(Color(.01,.26,.24,0.))
			_edge.surface_add_vertex(h+ray*.51)
			_edge.surface_set_color(Color(.17,1.,.78,.43*light))
			_edge.surface_add_vertex(h+ray*.99)
	_edge.surface_end()

func place(actor,side:float) -> void:
	var key:=pose(actor)
	var behind:bool=actor.frame==7 or (contact and actor.frame in [3,4] and absf(key.z)<.66)
	var grip:=Vector3(key.x*side,key.y,-.091 if behind else 0.)
	var axes:=Basis(Vector3.BACK,-key.z*side)
	# 单手垂剑的刃尖与石板接触。由当前握点高度和剑长反求纵深，肩膀呼吸不抬剑。
	if contact:
		contact.hide()
		var model:=get_parent() as Node3D
		var up:=model.global_basis.orthonormalized().inverse()*Vector3.UP
		var span:=model.global_basis.y.length()
		var length:float=DATA.ruined_king.height*DATA.ruined_king.pivot
		var start:=model.to_global(grip)
		var drop:=clampf((start.y-.012)/(span*length),0.,.99)
		var front:=Vector3.RIGHT.cross(up).normalized()
		if actor._victory:front=-front
		var blade:=axes.y
		if actor.frame<=2 or actor.cel==2:
			# 胜姿机位更低，剑脊转向画面外缘，避免刃面沿视线缩成短刀。
			var lateral:=minf(.90 if actor._victory else .57,sqrt(1.-drop*drop))
			var tucked:=Vector3.LEFT*side
			if actor.cel==2 and actor.left!=actor.seat_left:tucked=-tucked
			var rest:=tucked*lateral-up*drop+front*sqrt(maxf(0.,1.-drop*drop-lateral*lateral))
			var rise:=.0
			if actor._move=="attack":
				rise=smoothstep(0.,65.,actor._time)*(1.-smoothstep(547.,604.,actor._time))
			blade=rest.slerp(blade,rise)
		# 回腕和跪地时握点低于待机。沿石板转出余量，剑身长度不变。
		if blade.dot(up)<-drop:
			blade=blade.slide(up).normalized()*sqrt(1.-drop*drop)-up*drop
		var right:=blade.cross(Vector3.BACK).normalized()
		axes=Basis(right,blade,right.cross(blade))
		if absf(blade.dot(up)+drop)<.002:
			contact.global_position=start+model.global_basis*blade*length
			contact.scale=Vector3.ONE*span*.066
			contact.show()
		_trace(actor._time if actor._move=="attack" and not SettingsManager.reduced_fx else 0.,start,model.global_basis*blade*length)
	transform=Transform3D(axes,grip)

static func draw_flat(actor,side:float) -> void:
	var key:=pose(actor,true)
	var at:Vector2=actor.frame_offset()+Vector2(key.x,-key.y-.5)
	var flip:=-1. if actor.left else 1.
	actor.draw_set_transform(Vector2(actor.size.x*.5,actor.size.y)+at*Vector2(flip,1.)*side,key.z*flip)
	var def:Dictionary=DATA[actor._art_id]
	var h:float=side*def.height
	var pivot:float=def.pivot
	var uv:Vector4=def.cell
	var dims:Vector2=actor.weapon.get_size()
	var w:=h*uv.z*dims.x/dims.y
	for part in [Vector2(0.,pivot-.04),Vector2(pivot+.04,1.)]:
		var dst:=Rect2(-w*.5,(part.x-pivot)*h,w,(part.y-part.x)*h)
		actor.draw_texture_rect_region(actor.weapon,dst,Rect2(dims.x*uv.x,part.x*dims.y,dims.x*uv.z,(part.y-part.x)*dims.y))
