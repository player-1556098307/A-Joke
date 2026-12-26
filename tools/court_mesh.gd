## 从原生场景导出网页 WebGL 使用的静态网格。世界坐标、法线、UV、顶点色，末尾为三角形索引。
extends RefCounted

static func bake(parent:Node,folder:String) -> void:
	for temple in [false,true]:
		var yard:=preload("res://ui/court/garden.gd").new()
		yard.temple=temple
		yard.mobile=true
		parent.add_child(yard)
		var file:=FileAccess.open(folder.path_join("sanctum.bin" if temple else "garden.bin"),FileAccess.WRITE)
		for piece in yard.get_children():
			if not piece is MeshInstance3D:continue
			if piece.name in [&"StoneCourt",&"MistValley",&"RoseWindow"] or piece in yard.clouds:continue
			var kind:=0
			if piece.material_override==yard.leaves:kind=1
			elif piece.material_override==yard.fabric:kind=2
			elif piece.material_override==yard.lantern_mat or piece.material_override==yard.candle:kind=3
			elif piece==yard.pendulum:kind=4
			var data:Array=piece.mesh.surface_get_arrays(0)
			var verts:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
			var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
			var uv:PackedVector2Array=data[Mesh.ARRAY_TEX_UV]
			var index:PackedInt32Array=data[Mesh.ARRAY_INDEX]
			var buffer:=PackedFloat32Array()
			for i in verts.size():
				var pos:Vector3=piece.transform*verts[i]
				var n:Vector3=piece.transform.basis*normals[i]
				var c:Color=data[Mesh.ARRAY_COLOR][i] if data[Mesh.ARRAY_COLOR]!=null else Color.WHITE
				buffer.append_array([pos.x,pos.y,pos.z,n.x,n.y,n.z,uv[i].x,uv[i].y,c.r,c.g,c.b])
			file.store_32(kind)
			file.store_32(verts.size())
			file.store_32(index.size())
			file.store_buffer(buffer.to_byte_array())
			file.store_buffer(index.to_byte_array())
		file.close()
		yard.free()
