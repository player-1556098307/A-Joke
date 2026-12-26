## 叶片与尖塔余烬在 GPU 上持续积分，CPU 只提交这帧的新冲量和场地风。
extends GPUParticles3D

const CAPACITY:=32
var clock:=0.
var cinders:=false
var count:=144 if OS.has_feature("mobile") else 224
var serial:=0
var forces:=PackedVector4Array()
var solver:=ShaderMaterial.new()
var pending:=false

func _ready() -> void:
	var mesh_builder:=SurfaceTool.new()
	mesh_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 用倾斜的叶片边缘承接日光。
	var shape:=[Vector2(0,-1.),Vector2(.16,-.29),Vector2(.68,-.69),Vector2(.4,-.012),Vector2(.98,-.17),Vector2(.46,.29),Vector2(.7,.52),Vector2(.066,.46),Vector2(.036,.97),Vector2(-.048,.97),Vector2(-.074,.46),Vector2(-.66,.44),Vector2(-.46,.238),Vector2(-.96,-.144),Vector2(-.4,-.05),Vector2(-.62,-.7),Vector2(-.145,-.315)]
	for i in shape.size():
		var v:Vector2=shape[i]
		var u:Vector2=shape[(i+1)%shape.size()]
		var a:=Vector3(v.x,.37*absf(v.x),v.y)
		var b:=Vector3(u.x,.37*absf(u.x),u.y)
		var normal:=b.cross(a).normalized()
		for vertex in [Vector3.ZERO,a,b]:
			mesh_builder.set_normal(normal)
			mesh_builder.add_vertex(vertex)
	draw_pass_1=mesh_builder.commit()
	var mat:=StandardMaterial3D.new()
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.diffuse_mode=BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
	material_override=mat
	amount=count
	lifetime=3600.
	explosiveness=1.
	fixed_fps=0
	local_coords=true
	visibility_aabb=AABB(Vector3(-14.,-1.,-12.),Vector3(28.,16.,24.))
	forces.resize(CAPACITY)
	solver.shader=preload("res://ui/court/drifting.gdshader")
	solver.set_shader_parameter("cinders",cinders)
	process_material=solver

func blast(source:Vector3,power:float,radius:float) -> void:
	forces[serial%CAPACITY]=Vector4(source.x,source.z,power,radius)
	serial+=1
	pending=true

func reset() -> void:
	# 不重建粒子。保留当前位置，截断旧速度和旧波次，下一帧仍可接收新的事件。
	serial+=1
	pending=false
	speed_scale=0.
	forces.fill(Vector4.ZERO)
	solver.set_shader_parameter("pulses",forces)
	solver.set_shader_parameter("serial",serial)
	solver.set_shader_parameter("barrier",serial)
	solver.set_shader_parameter("swirl",Vector4.ZERO)

func advance(dt:float,gust:float,center:Vector3,force:float) -> void:
	clock+=dt
	var delta:=get_process_delta_time()
	if pending:
		solver.set_shader_parameter("pulses",forces)
		solver.set_shader_parameter("serial",serial)
		pending=false
	if delta>0.:speed_scale=clampf(dt/delta,0.,3.)
	solver.set_shader_parameter("flow",Vector2(clock,gust))
	solver.set_shader_parameter("swirl",Vector4(center.x,center.y,center.z,force))
