## 一席一材质。姿势、朝向、受光独立更新，摄像机移动不重复提交整套参数。
extends Node3D

static var footprint:=PlaneMesh.new()
var contact:=MeshInstance3D.new()
var model:=MeshInstance3D.new()
var mat:=ShaderMaterial.new()
var sheet:Texture2D
var frame:=-1
var light:=Vector4.INF
var face:=0.
var glow:=-1.
var fire:=false

func _init() -> void:
	model.name="Actor"
	model.mesh=QuadMesh.new()
	model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	mat.shader=preload("res://ui/court/hero.gdshader")
	model.material_override=mat
	add_child(model)
	if not footprint.material:
		var shade:=ShaderMaterial.new()
		shade.shader=preload("res://ui/court/contact.gdshader")
		footprint.size=Vector2(1.02,.49)
		footprint.material=shade
	contact.mesh=footprint
	contact.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	contact.position.y=.009
	add_child(contact)

func update_art(actor:SkyActor,art:Texture2D,sign_x:float) -> void:
	if sign_x!=face:
		face=sign_x
		mat.set_shader_parameter("face",face)
	if sheet==art and frame==actor.frame:return
	if sheet!=art:
		sheet=art
		mat.set_shader_parameter("sheet",art)
		mat.set_shader_parameter("medallion",not actor.sheet)
	frame=actor.frame
	var dim:=art.get_size()
	var square:=Vector2.ONE*minf(dim.x,dim.y)
	var src:=actor.frame_rect() if actor.sheet else Rect2((dim-square)*.5,square)
	mat.set_shader_parameter("cell",Vector4(src.position.x/dim.x,src.position.y/dim.y,src.size.x/dim.x,src.size.y/dim.y))

func update_light(levels:Vector4,radiance:float,burning:bool,phase:float,medallion:bool) -> void:
	if levels!=light:
		light=levels
		mat.set_shader_parameter("levels",light)
	if glow!=radiance:
		glow=radiance
		mat.set_shader_parameter("radiance",glow)
	if fire!=burning:
		fire=burning
		mat.set_shader_parameter("fire",fire)
	if fire or medallion:mat.set_shader_parameter("phase",phase)
