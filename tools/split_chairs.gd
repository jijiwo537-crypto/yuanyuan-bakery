extends SceneTree
## Cuts the 16 bentwood chairs out of the merged shop mesh so each chair can be
## pulled out by guests. Writes:
##   assets/models/bakery_shell.scn  shop without chairs (same materials)
##   assets/models/chair.scn          one chair, facing +X (towards its table)
##   data/layout.json                 chair positions, sides and seat heights
## Run: godot --headless --path . -s res://tools/split_chairs.gd
const TABLES = [Vector2(-2.5,1.4),Vector2(2.1,1.55),Vector2(-5.2,1.65),Vector2(-4.65,4.65),Vector2(0,4.65),Vector2(4.65,4.65),Vector2(5.2,1.15),Vector2(-5.1,-1.15)]
const CHAIR_R = 0.43
const TABLE_GUARD = 0.74

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var room = load("res://assets/models/bakery.glb").instantiate()
	root.add_child(room)
	var meshes = room.find_children("*","MeshInstance3D",true,false)
	# 1. Find each chair from its cushion.
	var chairs = []
	for ti in range(TABLES.size()):
		for side in [-1,1]:
			var guess = TABLES[ti]+Vector2(side*1.0,0)
			var sum = Vector2.ZERO
			var n = 0
			var top = 0.0
			for m in meshes:
				for s in m.mesh.get_surface_count():
					var mat = m.mesh.surface_get_material(s)
					if mat == null or not "Raspberry" in mat.resource_name: continue
					for v in m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
						var w = m.global_transform*v
						if w.y < 0.3 or w.y > 0.75: continue
						if Vector2(w.x,w.z).distance_to(guess) < 0.5:
							sum += Vector2(w.x,w.z); n += 1; top = maxf(top,w.y)
			if n > 0: chairs.append({"x":sum.x/n,"z":sum.y/n,"table":ti,"side":side,"top":top})
	print("chairs found: ",chairs.size())
	# 2. Split triangles.
	var template_index = 0
	for i in range(chairs.size()):
		if chairs[i].table == 4 and chairs[i].side == -1: template_index = i
	var tc = chairs[template_index]
	var chair_root = Node3D.new()
	chair_root.name = "Chair"
	var shell = Node3D.new()
	shell.name = "BakeryShell"
	var removed = 0
	for m in meshes:
		var new_mesh = ArrayMesh.new()
		var xf: Transform3D = m.global_transform
		for s in m.mesh.get_surface_count():
			var arr = m.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			if idx.is_empty():
				idx = PackedInt32Array(range(verts.size()))
			var keep = PackedInt32Array()
			var take = PackedInt32Array()
			for t in range(0,idx.size(),3):
				var c = (xf*verts[idx[t]]+xf*verts[idx[t+1]]+xf*verts[idx[t+2]])/3.0
				var p = Vector2(c.x,c.z)
				var owner = -1
				if c.y < 1.45:
					for ci in range(chairs.size()):
						var ch = chairs[ci]
						if p.distance_to(Vector2(ch.x,ch.z)) < CHAIR_R and p.distance_to(TABLES[ch.table]) > TABLE_GUARD:
							owner = ci; break
				if owner < 0: keep.append_array([idx[t],idx[t+1],idx[t+2]])
				else:
					removed += 1
					if owner == template_index: take.append_array([idx[t],idx[t+1],idx[t+2]])
			var mat = m.mesh.surface_get_material(s)
			if keep.size() > 0:
				var a2 = arr.duplicate()
				a2[Mesh.ARRAY_INDEX] = keep
				new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a2)
				new_mesh.surface_set_material(new_mesh.get_surface_count()-1,mat)
			if take.size() > 0:
				var st = SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				var normals = arr[Mesh.ARRAY_NORMAL]
				var uvs = arr[Mesh.ARRAY_TEX_UV]
				var colors = arr[Mesh.ARRAY_COLOR]
				for k in take:
					if normals is PackedVector3Array and normals.size() > 0: st.set_normal(xf.basis*normals[k])
					if uvs is PackedVector2Array and uvs.size() > 0: st.set_uv(uvs[k])
					if colors is PackedColorArray and colors.size() > 0: st.set_color(colors[k])
					st.add_vertex(xf*verts[k]-Vector3(tc.x,0,tc.z))
				var piece = MeshInstance3D.new()
				piece.mesh = st.commit()
				piece.mesh.surface_set_material(0,mat)
				piece.name = mat.resource_name if mat else "part"
				chair_root.add_child(piece)
				piece.owner = chair_root
		var inst = MeshInstance3D.new()
		inst.mesh = new_mesh
		inst.name = m.name
		inst.transform = Transform3D.IDENTITY
		shell.add_child(inst)
		inst.owner = shell
		# Shell vertices stay in mesh space: keep the original transform.
		inst.transform = xf
	var scene = PackedScene.new()
	scene.pack(shell)
	ResourceSaver.save(scene,"res://assets/models/bakery_shell.scn",ResourceSaver.FLAG_COMPRESS)
	var chair_scene = PackedScene.new()
	chair_scene.pack(chair_root)
	ResourceSaver.save(chair_scene,"res://assets/models/chair.scn",ResourceSaver.FLAG_COMPRESS)
	var out = []
	for ch in chairs: out.append({"x":snappedf(ch.x,0.001),"z":snappedf(ch.z,0.001),"table":ch.table,"side":ch.side,"top":snappedf(ch.top,0.001)})
	var tables = []
	for t in TABLES: tables.append([t.x,t.y])
	var f = FileAccess.open("res://data/layout.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"tables":tables,"chairs":out,"template_side":tc.side},"  "))
	f.close()
	print("SPLIT: removed %d chair triangles; template chair side %d" % [removed,tc.side])
	quit()
