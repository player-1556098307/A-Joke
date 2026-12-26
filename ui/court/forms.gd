## 把一组固定的构件合并成一个网格，树、靶子和石灯各自以局部坐标建模。
extends RefCounted

var st := SurfaceTool.new()
var rng := RandomNumberGenerator.new()

func _init(seed_value := 118) -> void:
	rng.seed = seed_value
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

func quad(a: Vector3,b: Vector3,c: Vector3,d: Vector3,n: Vector3,color: Color,uv := Rect2(0,0,1,1)) -> void:
	var points := [a,b,c,d]
	var coords := [uv.position,Vector2(uv.end.x,uv.position.y),uv.end,Vector2(uv.position.x,uv.end.y)]
	var order := [0,1,2,0,2,3] if (b-a).cross(c-a).dot(n)<0 else [0,2,1,0,3,2]
	if a==d:order.resize(3) # 端盖每扇只有一个三角形。
	st.set_normal(n)
	st.set_color(color)
	for i in order:
		st.set_uv(coords[i])
		st.add_vertex(points[i])

func block(center: Vector3, dims: Vector3, color: Color, basis := Basis.IDENTITY) -> void:
	var h := dims*.5
	var axes := [basis.x*h.x,basis.y*h.y,basis.z*h.z]
	for i in 3:
		var u: Vector3=axes[(i+1)%3]
		var v: Vector3=axes[(i+2)%3]
		for sign_ in [-1,1]:
			var offset: Vector3=axes[i]*sign_
			var p:=center+offset
			quad(p-u+v,p+u+v,p+u-v,p-u-v,offset.normalized(),color)

func pole(a: Vector3,b: Vector3,r: float,top: float,color: Color,sides := 10) -> void:
	var axis := a.direction_to(b)
	var u := axis.cross(Vector3.FORWARD if absf(axis.z)<.95 else Vector3.RIGHT).normalized()
	var v := axis.cross(u)
	var first := u
	var slope := axis*((r-top)/a.distance_to(b))
	for i in sides:
		var angle := (i+1)*TAU/sides
		var last := u*cos(angle)+v*sin(angle)
		var normal := ((first+last).normalized()+slope).normalized()
		var tint := color.darkened(rng.randf_range(0,.075))
		var p := a+first*r
		var q := a+last*r
		var s := b+first*top
		var t := b+last*top
		quad(p,q,t,s,normal,tint)
		quad(b,s,t,b,axis,color)
		quad(a,q,p,a,-axis,color)
		first=last

func post(base: Vector3,height: float,r: float,top: float,color: Color,sides := 10) -> void:
	pole(base,base+Vector3.UP*height,r,top,color,sides)

func ring(center: Vector3,radius: float,width: float,color: Color,normal := Vector3.UP,segments := 48) -> void:
	var u := normal.cross(Vector3.FORWARD if absf(normal.z)<.95 else Vector3.RIGHT).normalized()
	var v := normal.cross(u)
	var a := u
	for i in segments:
		var ang := TAU*(i+1)/segments
		var b := u*cos(ang)+v*sin(ang)
		quad(center+a*radius,center+b*radius,center+b*(radius-width),center+a*(radius-width),normal,color)
		a=b

func finish(parent: Node3D,title: String,material: Material=null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name=title
	st.index()
	node.mesh=st.commit()
	if not material:
		var mat:=StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo=true
		mat.vertex_color_is_srgb=true
		mat.roughness=.82
		material=mat
	node.material_override=material
	parent.add_child(node)
	return node
