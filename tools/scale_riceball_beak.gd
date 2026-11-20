extends SceneTree
## Scales the riceball guest's beak around its own centre (kept on the face).
## Run: SCALE=1.12 godot --headless --path . -s res://tools/scale_riceball_beak.gd
const MODEL = "res://assets/models/guest_riceball.glb"
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var k = float(OS.get_environment("SCALE")) if OS.has_environment("SCALE") else 1.1
	var scene: Node3D = load(MODEL).instantiate()
	root.add_child(scene)
	var inst: MeshInstance3D = scene.find_children("*","MeshInstance3D",true,false)[0]
	var old: ArrayMesh = inst.mesh
	var mesh = ArrayMesh.new()
	for s in old.get_surface_count():
		var arrays = old.surface_get_arrays(s)
		var mat = old.surface_get_material(s)
		if mat and mat.resource_name == "Black beak":
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			# Anchor at the back of the beak (smallest z) so it stays on the face.
			var c = Vector3.ZERO
			var back = INF
			for p in v: c += p; back = minf(back,p.z)
			c /= v.size()
			c.z = back
			for i in v.size(): v[i] = c+(v[i]-c)*k
			arrays[Mesh.ARRAY_VERTEX] = v
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(s,mat)
		mesh.surface_set_name(s,old.surface_get_name(s))
	mesh.resource_name = old.resource_name
	inst.mesh = mesh
	var doc = GLTFDocument.new()
	var state = GLTFState.new()
	var err = doc.append_from_scene(scene,state)
	if err == OK: err = doc.write_to_filesystem(state,ProjectSettings.globalize_path(MODEL))
	print("saved: ",err)
	quit()
