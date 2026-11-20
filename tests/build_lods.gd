extends SceneTree
## Offline tool: gives the big hand-built meshes (the bakery shell, its sign,
## table and plant, and the two sculpted plush meshes) levels of detail, the
## way Godot's importer does for .glb files. The renderer then draws a
## simpler version only where the difference stays under a pixel (its mesh
## LOD threshold), in the main view and in the sun's shadow passes.
## godot --headless --path . --script res://tests/build_lods.gd

var MESHES = ["res://assets/models/yuanyuan_refined.res","res://assets/models/yuanyuan_mini_refined.res"]
var SCENES = ["res://assets/models/bakery_shell.scn","res://assets/models/sign.scn","res://assets/models/table.scn","res://assets/models/plant.scn"]

func _initialize() -> void:
	if OS.has_environment("ONLY"):
		var only = OS.get_environment("ONLY").split(",")
		MESHES = MESHES.filter(func(p): return p.get_file().get_basename() in only)
		SCENES = SCENES.filter(func(p): return p.get_file().get_basename() in only)
	for path in MESHES:
		var m: ArrayMesh = load(path)
		var out = with_lods(m)
		out.resource_name = m.resource_name
		print(path," ",report(out))
		ResourceSaver.save(out,path)
	for path in SCENES:
		var packed: PackedScene = load(path)
		var root = packed.instantiate()
		for n in root.find_children("*","MeshInstance3D",true,false):
			if n.mesh is ArrayMesh and triangles(n.mesh) > 2000:
				var out = with_lods(n.mesh)
				out.resource_name = n.mesh.resource_name
				n.mesh = out
				print(path," ",n.name," ",report(out))
		var again = PackedScene.new()
		again.pack(root)
		ResourceSaver.save(again,path)
		root.free()
	quit()

func triangles(m: Mesh) -> int:
	var t = 0
	for s in m.get_surface_count():
		var d = RenderingServer.mesh_get_surface(m.get_rid(),s)
		t += d.get("index_count",d.get("vertex_count",0))/3
	return t

func report(m: ArrayMesh) -> String:
	var parts = []
	for s in m.get_surface_count():
		var d = RenderingServer.mesh_get_surface(m.get_rid(),s)
		var lods = []
		for l in d.get("lods",[]): lods.append(int(l.index_data.size()/(4 if d.get("vertex_count",0) > 65535 else 2)/3))
		parts.append("%d tris → %s" % [d.get("index_count",0)/3,str(lods)])
	return ", ".join(parts)

func with_lods(m: ArrayMesh) -> ArrayMesh:
	var im = ImporterMesh.new()
	for b in m.get_blend_shape_count(): im.add_blend_shape(m.get_blend_shape_name(b))
	im.set_blend_shape_mode(m.blend_shape_mode)
	for s in m.get_surface_count():
		var flags = m.surface_get_format(s) & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS | Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE)
		var arrays = m.surface_get_arrays(s)
		if arrays[Mesh.ARRAY_INDEX] == null and m.get_blend_shape_count() == 0:
			# Simplifying needs shared vertices: weld the triangle soup first.
			var st = SurfaceTool.new()
			st.create_from(m,s)
			st.index()
			arrays = st.commit_to_arrays()
		im.add_surface(m.surface_get_primitive_type(s),arrays,m.surface_get_blend_shape_arrays(s),{},m.surface_get_material(s),m.surface_get_name(s),flags)
	im.generate_lods(60.0,25.0,[])
	var out = im.get_mesh()
	out.custom_aabb = m.custom_aabb
	return out
