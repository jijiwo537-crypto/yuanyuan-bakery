extends SceneTree
## Takes the merged shop mesh apart so the dining room can be laid out freely.
## Whole connected pieces are moved, never sliced:
##   assets/models/bakery_shell.scn  the room itself (walls, counters, kitchen)
##   assets/models/chair.scn         one bentwood chair, seat facing +Z
##   assets/models/table.scn         one round table with its vase
##   assets/models/oven.scn          the oven (glows and bounces when upgraded)
##   assets/models/sign.scn, gacha.scn, pedestal.scn, plant.scn   movable props
##   data/layout.json                the new floor plan (tables, chairs, props)
## Run: godot --headless --path . -s res://tools/split_chairs.gd
## then: godot --headless --path . -s res://tools/bake_nav.gd

## Where the modelled tables stand inside bakery.glb (all are removed).
const OLD_TABLES = [Vector2(-2.5,1.4),Vector2(2.1,1.55),Vector2(-5.2,1.65),Vector2(-4.65,4.65),Vector2(0,4.65),Vector2(4.65,4.65),Vector2(5.2,1.15),Vector2(-5.1,-1.15)]
const TEMPLATE_TABLE = 4
const CHAIR_R = 0.48
const OVEN = AABB(Vector3(2.3,0.135,-1.75),Vector3(1.45,1.4,1.4))
## Props lifted out of the room; each is saved centred on its box (x, z).
const PROPS = {
	"sign": AABB(Vector3(-3.98,0.0,2.85),Vector3(0.66,1.2,0.62)),
	"gacha": AABB(Vector3(3.0,0.04,2.58),Vector3(0.9,1.6,0.9)),
	"pedestal": AABB(Vector3(3.45,0.06,0.55),Vector3(1.1,1.0,1.1)),
	"plant": AABB(Vector3(-4.4,-0.02,2.2),Vector3(0.7,1.2,0.8)),
}

## The new floor plan. Two staggered rows with aisles of a metre or more,
## a clear lobby by the door and a service lane in front of the counter.
## `unlock` is the expansion level that brings the table into the shop.
const TABLES = [
	{"x":0.3,"z":1.75,"unlock":0},
	{"x":-2.7,"z":4.5,"unlock":0},
	{"x":1.2,"z":4.5,"unlock":0},
	{"x":-3.6,"z":1.75,"unlock":1},
	{"x":4.2,"z":1.75,"unlock":2},
	{"x":5.0,"z":4.5,"unlock":3},
]
const CHAIR_OFFSET = 1.0
const PROP_SPOTS = {
	"gacha": [-6.0,5.15,90.0],
	"pedestal": [6.0,0.35,0.0],
	"plant": [-6.25,0.3,0.0],
}

func _initialize() -> void: call_deferred("run")

func root_of(p: PackedInt32Array, i: int) -> int:
	while p[i] != i:
		p[i] = p[p[i]]
		i = p[i]
	return i

## Splits one surface into connected pieces: per-triangle root and each piece's box.
func components(verts: PackedVector3Array, idx: PackedInt32Array, xf: Transform3D) -> Dictionary:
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
	var tri_root = PackedInt32Array()
	tri_root.resize(idx.size()/3)
	for t in range(0,idx.size(),3):
		var r = root_of(parent,idx[t])
		tri_root[t/3] = r
		for j in 3:
			var w = xf*verts[idx[t+j]]
			if not boxes.has(r): boxes[r] = AABB(w,Vector3.ZERO)
			else: boxes[r] = boxes[r].expand(w)
	return {"tri_root":tri_root,"boxes":boxes}

func flat(v: Vector3) -> Vector2:
	return Vector2(v.x,v.z)

func run() -> void:
	var room = load("res://assets/models/bakery.glb").instantiate()
	root.add_child(room)
	var meshes = room.find_children("*","MeshInstance3D",true,false)
	# 1. Find every chair from its cushion.
	var chairs = []
	for ti in range(OLD_TABLES.size()):
		for side in [-1,1]:
			var guess = OLD_TABLES[ti]+Vector2(side*1.0,0)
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
			if n > 0: chairs.append({"c":sum/n,"table":ti,"side":side,"top":top})
	print("chairs found: ",chairs.size())
	var template_index = 0
	for i in range(chairs.size()):
		if chairs[i].table == TEMPLATE_TABLE and chairs[i].side == -1: template_index = i
	var tc: Dictionary = chairs[template_index]
	# 2. Connected pieces of every surface.
	var surfaces = []
	for m in meshes:
		var xf: Transform3D = m.global_transform
		for s in m.mesh.get_surface_count():
			var arr = m.mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			if idx.is_empty(): idx = PackedInt32Array(range(verts.size()))
			var mat = m.mesh.surface_get_material(s)
			var comp = components(verts,idx,xf)
			surfaces.append({"mesh":m,"arr":arr,"verts":verts,"idx":idx,"xf":xf,"mat":mat,"mname":mat.resource_name if mat else "","tri_root":comp.tri_root,"boxes":comp.boxes})
	# 3. The template chair's pieces are the signature every other chair must match,
	#    so a neighbouring prop is never mistaken for part of a chair.
	var signatures = []
	for surf in surfaces:
		for r in surf.boxes:
			var box: AABB = surf.boxes[r]
			var c = box.get_center()
			if box.end.y < 0.16 or c.y > 1.3 or maxf(box.size.x,box.size.z) > 0.8: continue
			if flat(c).distance_to(tc.c) < CHAIR_R:
				signatures.append({"mname":surf.mname,"rel":Vector3(c.x-tc.c.x,c.y,c.z-tc.c.y),"size":box.size})
	print("chair signature pieces: ",signatures.size())
	# 4. Classify every piece.
	var prop_names = PROPS.keys()
	var counts = {}
	for surf in surfaces:
		var owner = {}
		for r in surf.boxes:
			var box: AABB = surf.boxes[r]
			var c = box.get_center()
			var code = "keep"
			if box.end.y >= 0.16 and c.y < 1.3 and maxf(box.size.x,box.size.z) <= 0.8:
				for ci in range(chairs.size()):
					var rel = Vector3(c.x-chairs[ci].c.x,c.y,c.z-chairs[ci].c.y)
					if Vector2(rel.x,rel.z).length() > CHAIR_R: continue
					for sig in signatures:
						if sig.mname != surf.mname or (sig.size-box.size).length() > 0.06: continue
						if (sig.rel-rel).length() < 0.06 or (Vector3(-sig.rel.x,sig.rel.y,-sig.rel.z)-rel).length() < 0.06:
							code = "chair_template" if ci == template_index else "drop"
							break
					if code != "keep": break
			if code == "keep" and box.end.y >= 0.16 and c.y < 1.7 and maxf(box.size.x,box.size.z) <= 1.7:
				for ti in range(OLD_TABLES.size()):
					if flat(c).distance_to(OLD_TABLES[ti]) < 0.25:
						code = "table_template" if ti == TEMPLATE_TABLE else "drop"
						break
			if code == "keep":
				for name in prop_names:
					if PROPS[name].encloses(box): code = name; break
			owner[r] = code
			counts[code] = counts.get(code,0)+1
		surf["owner"] = owner
	print("pieces: ",counts)
	# 5. Emit the triangles.
	var outputs = {"chair_template":Node3D.new(),"table_template":Node3D.new(),"oven":Node3D.new()}
	for name in prop_names: outputs[name] = Node3D.new()
	var origins = {"chair_template":Vector3(tc.c.x,0,tc.c.y),"table_template":Vector3(OLD_TABLES[TEMPLATE_TABLE].x,0,OLD_TABLES[TEMPLATE_TABLE].y),"oven":OVEN.get_center()*Vector3(1,0,1)}
	for name in prop_names: origins[name] = PROPS[name].get_center()*Vector3(1,0,1)
	var shell = Node3D.new()
	shell.name = "BakeryShell"
	var shell_meshes = {}
	for surf in surfaces:
		var verts: PackedVector3Array = surf.verts
		var idx: PackedInt32Array = surf.idx
		var xf: Transform3D = surf.xf
		var keep = PackedInt32Array()
		var taken = {}
		for t in range(0,idx.size(),3):
			var code: String = surf.owner[surf.tri_root[t/3]]
			if code == "drop": continue
			var a = xf*verts[idx[t]]; var b = xf*verts[idx[t+1]]; var cc = xf*verts[idx[t+2]]
			if code == "keep":
				var c = (a+b+cc)/3.0
				# The round rug in the middle of the room is removed entirely.
				var rug_area = Vector2(c.x/2.5,(c.z-1.1)/2.0).length() < 1.0
				if maxf(a.y,maxf(b.y,cc.y)) < 0.2 and rug_area and ("Canvas linen" in surf.mname or "Sage painted timber" in surf.mname): continue
				if OVEN.has_point(a) and OVEN.has_point(b) and OVEN.has_point(cc): code = "oven"
			if code == "keep": keep.append_array([idx[t],idx[t+1],idx[t+2]])
			else:
				if not taken.has(code): taken[code] = PackedInt32Array()
				taken[code].append_array([idx[t],idx[t+1],idx[t+2]])
		if keep.size() > 0:
			var m: MeshInstance3D = surf.mesh
			if not shell_meshes.has(m):
				var inst = MeshInstance3D.new()
				inst.mesh = ArrayMesh.new()
				inst.name = m.name
				shell.add_child(inst)
				inst.owner = shell
				inst.transform = xf
				shell_meshes[m] = inst
			var a2 = surf.arr.duplicate()
			a2[Mesh.ARRAY_INDEX] = keep
			var target: ArrayMesh = shell_meshes[m].mesh
			target.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a2)
			target.surface_set_material(target.get_surface_count()-1,surf.mat)
		for code in taken:
			var st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var normals = surf.arr[Mesh.ARRAY_NORMAL]
			var uvs = surf.arr[Mesh.ARRAY_TEX_UV]
			var colors = surf.arr[Mesh.ARRAY_COLOR]
			for k in taken[code]:
				if normals is PackedVector3Array and normals.size() > 0: st.set_normal(xf.basis*normals[k])
				if uvs is PackedVector2Array and uvs.size() > 0: st.set_uv(uvs[k])
				if colors is PackedColorArray and colors.size() > 0: st.set_color(colors[k])
				st.add_vertex(xf*verts[k]-origins[code])
			var piece = MeshInstance3D.new()
			piece.mesh = st.commit()
			piece.mesh.surface_set_material(0,surf.mat)
			piece.name = surf.mname if surf.mname != "" else "part"
			outputs[code].add_child(piece,true)
			piece.owner = outputs[code]
	save(shell,"bakery_shell")
	save(outputs.chair_template,"chair")
	save(outputs.table_template,"table")
	save(outputs.oven,"oven")
	for name in prop_names: save(outputs[name],name)
	# 6. The floor plan.
	var tables = []
	var seats = []
	for i in range(TABLES.size()):
		var t: Dictionary = TABLES[i]
		tables.append({"x":t.x,"z":t.z,"unlock":t.unlock})
		for side in [-1,1]:
			seats.append({"x":snappedf(t.x+side*CHAIR_OFFSET,0.001),"z":t.z,"table":i,"side":side,"top":snappedf(tc.top,0.001)})
	var oc = OVEN.get_center()
	var f = FileAccess.open("res://data/layout.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"tables":tables,"chairs":seats,"props":PROP_SPOTS,"oven":[oc.x,0,oc.z]},"  "))
	f.close()
	print("SPLIT done: ",tables.size()," tables, ",seats.size()," seats")
	quit()

func save(node: Node3D, name: String) -> void:
	node.name = name.capitalize()
	var scene = PackedScene.new()
	scene.pack(node)
	var err = ResourceSaver.save(scene,"res://assets/models/%s.scn" % name,ResourceSaver.FLAG_COMPRESS)
	print("saved ",name,": ",node.get_child_count()," parts ",error_string(err))
