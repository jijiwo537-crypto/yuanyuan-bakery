extends SceneTree
## Repairs the cabinet doors that were left hanging in mid-air between the
## prep island and the display counter when the back counter moved to the wall.
## Five door fronts (jade frame, sage panel, brass pull) stood at z = -2.1 with
## no cabinet behind them. The two that fit the visible run of the back counter
## are hung on its front; the three that would sit behind the island are removed.
## Whole connected pieces are moved or removed, never sliced.
## Run once: godot --headless --path . -s res://tools/fix_work_area.gd
const SHELL = "res://assets/models/bakery_shell.scn"
const MATERIALS = ["Deep glazed jade","Sage painted timber","Aged brushed brass"]
## Stray pieces all sit in this box (world space).
const STRAY = AABB(Vector3(-1.5,0.1,-2.2),Vector3(5.7,1.1,0.3))
## Back counter front is at z = -4.03; the doors' backs were at z = -2.15.
const PUSH = Vector3(0,0,-1.88)
const KEEP_FROM_X = 1.9

func _initialize() -> void: call_deferred("run")

func root_of(p: PackedInt32Array, i: int) -> int:
	while p[i] != i:
		p[i] = p[p[i]]
		i = p[i]
	return i

func run() -> void:
	var room: Node3D = load(SHELL).instantiate()
	root.add_child(room)
	await process_frame
	var moved = 0
	var removed = 0
	for inst in room.find_children("*","MeshInstance3D",true,false):
		var mesh: ArrayMesh = inst.mesh
		if mesh.get_surface_count() != 1: continue
		var mat = mesh.surface_get_material(0)
		if mat == null or not MATERIALS.has(mat.resource_name): continue
		var xf: Transform3D = inst.global_transform
		var arrays = mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var parent = PackedInt32Array()
		parent.resize(verts.size())
		var seen = {}
		for i in verts.size():
			var k = Vector3i((verts[i]*2000.0).round())
			parent[i] = seen.get(k,i)
			if not seen.has(k): seen[k] = i
		for t in range(0,idx.size(),3):
			var a = root_of(parent,idx[t])
			var b = root_of(parent,idx[t+1])
			var c = root_of(parent,idx[t+2])
			parent[b] = a
			parent[root_of(parent,c)] = a
		var boxes = {}
		for i in verts.size():
			var r = root_of(parent,i)
			var p = xf*verts[i]
			if boxes.has(r): boxes[r] = boxes[r].expand(p)
			else: boxes[r] = AABB(p,Vector3.ZERO)
		var action = {}
		for r in boxes:
			var box: AABB = boxes[r]
			if box.size.length() < 0.05 or not STRAY.encloses(box): continue
			action[r] = "move" if box.get_center().x > KEEP_FROM_X else "remove"
			if action[r] == "move": moved += 1
			else: removed += 1
		if action.is_empty(): continue
		var local_push = xf.basis.inverse()*PUSH
		for i in verts.size():
			if action.get(root_of(parent,i),"") == "move": verts[i] += local_push
		var kept = PackedInt32Array()
		for t in range(0,idx.size(),3):
			if action.get(root_of(parent,idx[t]),"") != "remove":
				kept.append(idx[t]); kept.append(idx[t+1]); kept.append(idx[t+2])
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_INDEX] = kept
		var fixed = ArrayMesh.new()
		fixed.resource_name = mesh.resource_name
		fixed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		fixed.surface_set_material(0,mat)
		fixed.surface_set_name(0,mesh.surface_get_name(0))
		inst.mesh = fixed
		print(mat.resource_name,": ",idx.size()/3," -> ",kept.size()/3," triangles")
	print("pieces hung on the back counter: ",moved,"; removed: ",removed)
	if moved+removed == 0:
		print("nothing to repair")
		quit()
		return
	root.remove_child(room)
	var packed = PackedScene.new()
	packed.pack(room)
	print("save: ",ResourceSaver.save(packed,SHELL,ResourceSaver.FLAG_COMPRESS))
	quit()
