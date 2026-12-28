## 一席一材质。姿势、朝向、受光独立更新，摄像机移动不重复提交整套参数。
extends Node3D

static var footprint:=PlaneMesh.new()
var contact:=MeshInstance3D.new()
var model:=MeshInstance3D.new()
var item:SkyActor.Item
var mat:=ShaderMaterial.new()
var _shade:=ShaderMaterial.new()
var _ground:=Vector4.INF
var _ring:=Vector2.ZERO
var sheet:Texture2D
var frame:=-1
var light:=Vector4.INF
var face:=0.
var glow:=-1.
var fire:=false
var _power:=0.
var _tint:=Color.TRANSPARENT

func _init() -> void:
	model.name="Actor"
	model.mesh=QuadMesh.new()
	model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	mat.shader=preload("res://ui/court/hero.gdshader")
	model.material_override=mat
	add_child(model)
	footprint.size=Vector2(1.02,.49)
	_shade.shader=preload("res://ui/court/contact.gdshader")
	_shade.set_shader_parameter("brush",preload("res://assets/sky/court/mofeng.svg"))
	contact.material_override=_shade
	contact.extra_cull_margin=.7
	contact.mesh=footprint
	contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	contact.position.y=.009
	add_child(contact)

func mark(value:float,compact:bool) -> void:
	var ring:=Vector2(value,float(compact))
	if _ring==ring:return
	_ring=ring
	_shade.set_shader_parameter("ring",ring)

func update_art(actor:SkyActor,art:Texture2D,sign_x:float) -> void:
	if item and item.name!=actor._art_id:
		item.queue_free()
		item=null
	if actor.weapon:
		if not item:
			item=SkyActor.Item.new(actor)
			model.add_child(item)
		item.place(actor,sign_x)
	# 接触影投在石板上，始终跟随镜头横轴和双脚的步幅，跃起时淡出紧贴鞋底的一层。
	var right:=model.basis.x
	contact.rotation.y=atan2(-right.z,right.x)
	var soles:=Vector4(0.,0.,.14,-1.)
	if actor.sheet:
		var rise:=model.position.dot(model.basis.y)/maxf(.0001,model.basis.y.length_squared())-(.5-actor.frame_offset().y)/.99
		if actor.cel==2 and actor.identity=="mightgai_gate":rise+=.154
		var units:=Vector2(right.x,right.z).length()*sign_x*(-1. if actor.left else 1.)/maxf(.0001,contact.scale.x)
		var lifted:=actor.frame==4 or (actor._art_id=="courier" and actor.cel in [1,2]) or (actor.cel==1 and actor._art_id in ["gargoyle","naruto_sage","sunrunner","berserker","warden"])
		soles=Vector4(actor.anchor("front_foot").x*units,actor.anchor("rear_foot").x*units,
			maxf(.0,rise),.0 if lifted else 1.)
	if not soles.is_equal_approx(_ground):
		_ground=soles
		_shade.set_shader_parameter("soles",soles)
	if sign_x!=face:
		face=sign_x
		mat.set_shader_parameter("face",face)
	var index:=8+actor.cel if actor.cel>=0 else actor.frame
	if sheet==art and frame==index:return
	if actor._art_id=="warden" or sheet!=art:
		mat.set_shader_parameter("shield_lift",12./444. if actor._art_id=="warden" and index==7 else 0.)
	if sheet!=art:
		sheet=art
		mat.set_shader_parameter("sheet",art)
		mat.set_shader_parameter("crest",.175 if actor._art_id=="ruined_king" else 0.)
		mat.set_shader_parameter("edge_bias",.26 if actor._art_id in ["sorcerer","gargoyle"] else (-.44 if actor._art_id=="oberon" else 0.))
		mat.set_shader_parameter("medallion",not actor.sheet)
	frame=index
	var dim:=art.get_size()
	var square:=Vector2.ONE*minf(dim.x,dim.y)
	var src:=actor.frame_rect() if actor.sheet else Rect2((dim-square)*.5,square)
	mat.set_shader_parameter("cell",Vector4(src.position.x/dim.x,src.position.y/dim.y,src.size.x/dim.x,src.size.y/dim.y))

func update_light(levels:Vector4,radiance:float,burning:bool,phase:float,medallion:bool) -> void:
	if item:item.paint.set_shader_parameter("levels",levels)
	if levels!=light:
		if light.x!=levels.x:_shade.set_shader_parameter("opacity",levels.x)
		light=levels
		mat.set_shader_parameter("levels",light)
	if glow!=radiance:
		glow=radiance
		mat.set_shader_parameter("radiance",glow)
	if fire!=burning:
		fire=burning
		mat.set_shader_parameter("fire",fire)
	if fire or medallion:mat.set_shader_parameter("phase",phase)

func update_source(local:Vector3,tint:Color,strength:float) -> void:
	if strength<=0. and _power<=0.:return
	_power=clampf(strength,0.,1.)
	var ray:=local.normalized()
	mat.set_shader_parameter("source",Vector4(ray.x,ray.y,ray.z,_power))
	if _tint!=tint:
		_tint=tint
		mat.set_shader_parameter("light_tint",_tint)
