extends SceneTree
## Second pass on the riceball guest, after tools/round_riceball.gd:
##  * the whole bird is made smaller, closer to the other guests (once);
##  * the beak, a flat black plate that stood a few centimetres in front of
##    the face, is rebuilt as a small three-sided pyramid: its base sits on
##    the face along the same triangle, its tip points out of it (every run;
##    the footprint is read from the current beak, so it is repeatable).
## Run: godot --headless --path . -s res://tools/refine_riceball.gd
const MODEL = "res://assets/models/guest_riceball.glb"
const SIZE = 0.84
## A rounded top above this height means the size change is still to come.
const UNSCALED_TOP = 1.3

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var scene: Node3D = load(MODEL).instantiate()
	root.add_child(scene)
	var inst: MeshInstance3D = scene.find_children("*","MeshInstance3D",true,false)[0]
	var old: ArrayMesh = inst.mesh
	var top = 0.0
	for v in old.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]: top = maxf(top,v.y)
	var size = 1.0 if top < UNSCALED_TOP else SIZE
	# The face: white body vertices on the front, near the middle.
	var face: Array = []
	for v in old.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if v.z > 0.2 and absf(v.x) < 0.25 and v.y > 0.55: face.append(v)
	var mesh = ArrayMesh.new()
	for s in old.get_surface_count():
		var arrays = old.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var mat = old.surface_get_material(s)
		if mat and mat.resource_name == "Black beak":
			arrays = beak(verts,face,size)
			verts = arrays[Mesh.ARRAY_VERTEX]
		if not (mat and mat.resource_name == "Black beak"):
			for i in verts.size(): verts[i] *= size
		arrays[Mesh.ARRAY_VERTEX] = verts
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(s,mat)
		mesh.surface_set_name(s,old.surface_get_name(s))
	mesh.resource_name = old.resource_name
	inst.mesh = mesh
	var doc = GLTFDocument.new()
	var state = GLTFState.new()
	var err = doc.append_from_scene(scene,state)
	if err == OK: err = doc.write_to_filesystem(state,ProjectSettings.globalize_path(OS.get_environment("OUT") if OS.has_environment("OUT") else MODEL))
	print("saved: ",err)
	quit()

## Front of the face (largest z) near a point, from the white body.
func surface_z(face: Array, x: float, y: float) -> float:
	var best = -INF
	var reach = 0.03
	while best == -INF and reach < 0.2:
		for f in face:
			if Vector2(f.x-x,f.y-y).length() < reach: best = maxf(best,f.z)
		reach *= 1.5
	return best

## A three-sided pyramid on the beak's triangle footprint, tip out of the face.
func beak(old: PackedVector3Array, face: Array, size: float) -> Array:
	var lo = Vector2(INF,INF)
	var hi = Vector2(-INF,-INF)
	for v in old:
		lo = lo.min(Vector2(v.x,v.y))
		hi = hi.max(Vector2(v.x,v.y))
	# The original footprint: a downward triangle, two corners on top.
	var base2 = [Vector2(lo.x,hi.y),Vector2(hi.x,hi.y),Vector2((lo.x+hi.x)*0.5,lo.y)]
	var base: Array = []
	for b in base2: base.append(Vector3(b.x,b.y,surface_z(face,b.x,b.y)-0.006))
	var mid = (base[0]+base[1]+base[2])/3.0
	var tip = Vector3(mid.x,mid.y-0.004,surface_z(face,mid.x,mid.y)+0.045)
	var verts = PackedVector3Array()
	var normals = PackedVector3Array()
	var tangents = PackedFloat32Array()
	var uvs = PackedVector2Array()
	for tri in [[base[0],base[1],tip],[base[1],base[2],tip],[base[2],base[0],tip],[base[1],base[0],base[2]]]:
		var n = (tri[1]-tri[0]).cross(tri[2]-tri[0]).normalized()
		if n.z < 0.0 and tri[2] == tip: tri = [tri[1],tri[0],tri[2]]; n = -n
		for p in tri:
			verts.append(p*size)
			normals.append(n)
			var tg = (tri[1]-tri[0]).normalized()
			tangents.append_array([tg.x,tg.y,tg.z,1.0])
			uvs.append(Vector2(0.5,0.5))
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = tangents
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	return arrays
