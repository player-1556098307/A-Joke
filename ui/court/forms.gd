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

# 每件法器只有一个顶点色表面，所有场地复用。
func relic(form:String) -> ArrayMesh:
	var ink:=Color("#242241")
	var brass:=Color("#f8b841")
	var light:=Color("#fff4ae")
	match form:
		"stone":
			# 不等高的石棱与偏心顶点，让投石翻转时有明暗面变化。
			var belt:=[Vector3(-.34,.16,.29),Vector3(.14,.05,.46),Vector3(.48,.04,-.01),
				Vector3(.19,-.13,-.49),Vector3(-.21,.1,-.41),Vector3(-.46,-.09,-.13)]
			for apex:Vector3 in [Vector3(.11,.43,.05),Vector3(-.16,-.38,.08)]:
				for i in belt.size():
					var a:Vector3=belt[i]
					var b:Vector3=belt[(i+1)%belt.size()]
					var n:=(a-apex).cross(b-apex).normalized()*signf(apex.y)
					quad(apex,a,b,apex,n,Color("#afa090") if n.y>0. else Color("#655569"))
		"shuttle":
			# 双锥长梭穿过套环，亮面随自转划过侧脊。
			pole(Vector3.LEFT*.61,Vector3.ZERO,.005,.19,Color("#863fcb"),4)
			pole(Vector3.ZERO,Vector3.RIGHT*.72,.19,.004,Color("#f1baff"),4)
			ring(Vector3.ZERO,.244,.044,brass,Vector3(.71,.52,.26).normalized(),12)
		"chime":
			post(Vector3.ZERO,.061,.507,.512,ink,16)
			post(Vector3.UP*.061,.098,.528,.387,brass,16)
			post(Vector3.UP*.15,.61,.397,.318,Color("#925231"),16)
			post(Vector3.UP*.76,.083,.324,.261,brass,16)
			post(Vector3.UP*.842,.058,.261,.131,light,16)
			for y:float in [.19,.66]:
				var radius:=.423-y*.101
				post(Vector3.UP*y,.064,radius,radius,ink,16)
				post(Vector3.UP*(y+.014),.037,radius+.009,radius+.009,light,16)
			ring(Vector3.UP*.97,.127,.041,brass,Vector3.BACK,20)
		"prism":
			var amethyst:=Color("#7726df")
			post(Vector3.DOWN*.51,.46,.007,.28,amethyst,6)
			post(Vector3.DOWN*.05,.21,.28,.25,Color("#bb6cff"),6)
			post(Vector3.UP*.16,.27,.25,.082,Color("#ffd1ff"),6)
			for h:float in [-1.,1.]:
				ring(Vector3.ZERO,.45,.021,light,Vector3(.37,h*.61,.41).normalized(),32)
		"forge":
			# 左右分面、细刃边与凸脊共用一条轮廓，侧视时仍有厚度。
			var profile:=[Vector2(.003,-.83),Vector2(.074,-.59),Vector2(.088,.04),Vector2(.124,.133),Vector2(.073,.254)]
			for i in profile.size()-1:
				var a:Vector2=profile[i]
				var b:Vector2=profile[i+1]
				for h:float in [-1.,1.]:
					var l:=Vector3(h*a.x,a.y,0.)
					var r:=Vector3(h*b.x,b.y,0.)
					for z:float in [-1.,1.]:
						var lower:=Vector3(0.,a.y,z*a.x*.53)
						var upper:=Vector3(0.,b.y,z*b.x*.53)
						var n:=Vector3(.49*h,0.,z).normalized()
						var steel:=Color("#2473b6") if h<0. else Color("#9cecfb")
						quad(lower,l.lerp(lower,.21),r.lerp(upper,.21),upper,n,steel)
						quad(l.lerp(lower,.21),l,r,r.lerp(upper,.21),n,Color("#efffff"))
			post(Vector3.UP*.23,.41,.049,.044,ink,8)
			post(Vector3.UP*.58,.061,.057,.073,brass,8)
			post(Vector3.UP*.64,.084,.073,.003,light,8)
			for h:float in [-1.,1.]:
				var joint:=Vector3(h*.21,.19,0.)
				pole(Vector3.UP*.26,joint,.087,.038,brass,6)
				pole(joint,Vector3(h*.353,.27,0),.042,.003,light,5)
				pole(Vector3(0,.18,0),Vector3(h*.193,-.025,0),.064,.003,brass,5)
			var tilt:=Basis(Vector3.BACK,PI*.25)
			block(Vector3(0,.23,.0),Vector3(.19,.19,.15),brass,tilt)
			block(Vector3(0,.23,.076),Vector3(.129,.129,.063),ink,tilt)
			block(Vector3(0,.23,.114),Vector3(.089,.089,.046),Color("#2bd6ff"),tilt)
	st.index()
	return st.commit()

func arsenal(sword:ArrayMesh) -> ArrayMesh:
	# 近侧双刃外倾，留出动作和双脚。七刃一次提交，提起和溶解在材质内处理。
	for i in 7:
		var a:=PI*.5+(i+.5)*TAU/7.
		var ray:=Vector3(cos(a),0.,sin(a))
		var scale:=1.-.36*ray.z
		var pose:=Basis(Vector3.BACK,-.29*ray.x)*Basis(Vector3.RIGHT,.19*ray.z)*Basis(Vector3.UP,.26*ray.x)
		var at:=ray*1.08+pose.y*scale*.76+Vector3.RIGHT*signf(ray.x)*maxf(.0,ray.z)*.27
		st.append_from(sword,0,Transform3D(pose.scaled(Vector3.ONE*scale),at))
	st.index()
	return st.commit()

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
