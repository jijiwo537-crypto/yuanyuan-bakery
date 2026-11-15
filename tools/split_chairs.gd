extends SceneTree
## Cuts the 16 bentwood chairs out of the merged shop mesh so each chair can be
## pulled out by guests. Writes:
##   assets/models/bakery_shell.scn  shop without chairs (same materials)
##   assets/models/chair.scn          one chair, facing +X (towards its table)
##   data/layout.json                 chair positions, sides and seat heights
## Run: godot --headless --path . -s res://tools/split_chairs.gd
const TABLES = [Vector2(-2.5,1.4),Vector2(2.1,1.55),Vector2(-5.2,1.65),Vector2(-4.65,4.65),Vector2(0,4.65),Vector2(4.65,4.65),Vector2(5.2,1.15),Vector2(-5.1,-1.15)]
const CHAIR_R = 0.48
const TABLE_GUARD = 0.74
const FLOOR = 0.135
## The oven is cut out too, so it can glow and bounce when upgraded.
const OVEN = AABB(Vector3(2.3,0.135,-1.75),Vector3(1.45,1.4,1.4))
## The chalkboard easel blocked the path from the door; it moves outside.
const SIGN = AABB(Vector3(-3.98,0.14,2.85),Vector3(0.66,1.0,0.62))

func _initialize() -> void: call_deferred("run")

func root_of(p: PackedInt32Array, i: int) -> int:
	while p[i] != i:
		p[i] = p[p[i]]
		i = p[i]
	return i

## Returns, per triangle, the chair index its connected piece belongs to (or -1).
func component_owners(verts: PackedVector3Array, idx: PackedInt32Array, xf: Transform3D, chairs: Array) -> PackedInt32Array:
	var parent = PackedInt32Array()
	parent.resize(verts.size())
	var seen = {}
	for i in verts.size():
		var k = Vector3i((verts[i]*2000.0).round())
		parent[i] = seen.get(k,i)
		if not seen.has(k): seen[k] = i
	for t in range(0,idx.size(),3):
		var r0 = root_of(parent,idx[t])
		var r1 = root_of(parent,idx[t+1])
		parent[r1] = r0
		var r2 = root_of(parent,idx[t+2])
		parent[r2] = r0
	var boxes = {}
	for t in range(0,idx.size(),3):
		var r = root_of(parent,idx[t])
		for j in 3:
			var w = xf*verts[idx[t+j]]
			if not boxes.has(r): boxes[r] = AABB(w,Vector3.ZERO)
			else: boxes[r] = boxes[r].expand(w)
	var owner_of = {}
	for r in boxes:
		var box: AABB = boxes[r]
		var c = box.get_center()
		owner_of[r] = -1
		if SIGN.encloses(box): owner_of[r] = -3; continue
		if box.end.y < 0.16 or c.y > 1.3 or maxf(box.size.x,box.size.z) > 0.8: continue
		for ci in range(chairs.size()):
			if Vector2(c.x,c.z).distance_to(Vector2(chairs[ci].x,chairs[ci].z)) < CHAIR_R:
				owner_of[r] = ci
				break
	var out = PackedInt32Array()
	out.resize(idx.size()/3)
	for t in range(0,idx.size(),3): out[t/3] = owner_of[root_of(parent,idx[t])]
	return out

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
	var oven_root = Node3D.new()
	oven_root.name = "Oven"
	var sign_root = Node3D.new()
	sign_root.name = "Sign"
	for m in meshes:
		var new_mesh = ArrayMesh.new()
		var xf: Transform3D = m.global_transform
		for s in m.mesh.get_surface_count():
			var arr = m.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			if idx.is_empty():
				idx = PackedInt32Array(range(verts.size()))
			var mat = m.mesh.surface_get_material(s)
			var keep = PackedInt32Array()
			var take = PackedInt32Array()
			var oven_take = PackedInt32Array()
			var sign_take = PackedInt32Array()
			# Whole connected pieces (a leg, a backrest arc, a cushion) go with
			# the nearest chair, so nothing is sliced and tables stay intact.
			var comp_owner = component_owners(verts,idx,xf,chairs)
			for t in range(0,idx.size(),3):
				var a = xf*verts[idx[t]]; var b = xf*verts[idx[t+1]]; var cc = xf*verts[idx[t+2]]
				var c = (a+b+cc)/3.0
				var owner = int(comp_owner[t/3])
				var mname = mat.resource_name if mat else ""
				# The round rug in the middle of the room is removed entirely.
				# It shares the window-pane material, so floor-level pieces of it go.
				var rug_area = Vector2(c.x/2.5,(c.z-1.1)/2.0).length() < 1.0
				if owner < 0 and maxf(a.y,maxf(b.y,cc.y)) < 0.2 and rug_area and ("Canvas linen" in mname or "Sage painted timber" in mname):
					removed += 1
					continue
				if owner == -3:
					sign_take.append_array([idx[t],idx[t+1],idx[t+2]])
					continue
				if owner < 0 and OVEN.has_point(a) and OVEN.has_point(b) and OVEN.has_point(cc):
					oven_take.append_array([idx[t],idx[t+1],idx[t+2]])
				elif owner < 0: keep.append_array([idx[t],idx[t+1],idx[t+2]])
				else:
					removed += 1
					if owner == template_index: take.append_array([idx[t],idx[t+1],idx[t+2]])
			if keep.size() > 0:
				var a2 = arr.duplicate()
				a2[Mesh.ARRAY_INDEX] = keep
				new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a2)
				new_mesh.surface_set_material(new_mesh.get_surface_count()-1,mat)
			if oven_take.size() > 0:
				var ost = SurfaceTool.new()
				ost.begin(Mesh.PRIMITIVE_TRIANGLES)
				var on = arr[Mesh.ARRAY_NORMAL]; var ou = arr[Mesh.ARRAY_TEX_UV]; var oc = arr[Mesh.ARRAY_COLOR]
				for k in oven_take:
					if on is PackedVector3Array and on.size() > 0: ost.set_normal(xf.basis*on[k])
					if ou is PackedVector2Array and ou.size() > 0: ost.set_uv(ou[k])
					if oc is PackedColorArray and oc.size() > 0: ost.set_color(oc[k])
					ost.add_vertex(xf*verts[k]-OVEN.get_center()*Vector3(1,0,1))
				var oven_piece = MeshInstance3D.new()
				oven_piece.mesh = ost.commit()
				oven_piece.mesh.surface_set_material(0,mat)
				oven_piece.name = mat.resource_name if mat else "part"
				oven_root.add_child(oven_piece)
				oven_piece.owner = oven_root
			if sign_take.size() > 0:
				var sst = SurfaceTool.new()
				sst.begin(Mesh.PRIMITIVE_TRIANGLES)
				var sn = arr[Mesh.ARRAY_NORMAL]; var su = arr[Mesh.ARRAY_TEX_UV]; var sc = arr[Mesh.ARRAY_COLOR]
				for k in sign_take:
					if sn is PackedVector3Array and sn.size() > 0: sst.set_normal(xf.basis*sn[k])
					if su is PackedVector2Array and su.size() > 0: sst.set_uv(su[k])
					if sc is PackedColorArray and sc.size() > 0: sst.set_color(sc[k])
					sst.add_vertex(xf*verts[k]-SIGN.get_center()*Vector3(1,0,1)-Vector3(0,0.135,0))
				var sign_piece = MeshInstance3D.new()
				sign_piece.mesh = sst.commit()
				sign_piece.mesh.surface_set_material(0,mat)
				sign_piece.name = mat.resource_name if mat else "part"
				sign_root.add_child(sign_piece)
				sign_piece.owner = sign_root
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
	var sign_scene = PackedScene.new()
	sign_scene.pack(sign_root)
	ResourceSaver.save(sign_scene,"res://assets/models/sign.scn",ResourceSaver.FLAG_COMPRESS)
	var oven_scene = PackedScene.new()
	oven_scene.pack(oven_root)
	ResourceSaver.save(oven_scene,"res://assets/models/oven.scn",ResourceSaver.FLAG_COMPRESS)
	var out = []
	for ch in chairs: out.append({"x":snappedf(ch.x,0.001),"z":snappedf(ch.z,0.001),"table":ch.table,"side":ch.side,"top":snappedf(ch.top,0.001)})
	var tables = []
	for t in TABLES: tables.append([t.x,t.y])
	var f = FileAccess.open("res://data/layout.json",FileAccess.WRITE)
	var oc = OVEN.get_center()
	f.store_string(JSON.stringify({"tables":tables,"chairs":out,"template_side":tc.side,"template_facing":[0,1],"oven":[oc.x,0,oc.z]},"  "))
	f.close()
	print("SPLIT: removed %d chair triangles; template chair side %d" % [removed,tc.side])
	quit()
