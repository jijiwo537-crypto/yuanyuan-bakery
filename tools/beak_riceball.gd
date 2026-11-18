extends SceneTree
## Third pass on the riceball guest's beak (after refine_riceball.gd): the
## little pyramid becomes about 30% larger with rounded corners and a soft
## tip, built as smooth rings from the face out to the point.
## Run: godot --headless --path . -s res://tools/beak_riceball.gd
const MODEL = "res://assets/models/guest_riceball.glb"
const GROW = 1.3
const CORNER = 0.32   # corner rounding, as a share of the distance to the centre

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var scene: Node3D = load(MODEL).instantiate()
	root.add_child(scene)
	var inst: MeshInstance3D = scene.find_children("*","MeshInstance3D",true,false)[0]
	var old: ArrayMesh = inst.mesh
	var face: Array = []
	for v in old.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if v.z > 0.15 and absf(v.x) < 0.25 and v.y > 0.4: face.append(v)
	var mesh = ArrayMesh.new()
	for s in old.get_surface_count():
		var arrays = old.surface_get_arrays(s)
		var mat = old.surface_get_material(s)
		if mat and mat.resource_name == "Black beak": arrays = beak(arrays[Mesh.ARRAY_VERTEX],face)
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

func surface_z(face: Array, x: float, y: float) -> float:
	var best = -INF
	var reach = 0.02
	while best == -INF and reach < 0.3:
		for f in face:
			if Vector2(f.x-x,f.y-y).length() < reach: best = maxf(best,f.z)
		reach *= 1.5
	return best

func beak(old: PackedVector3Array, face: Array) -> Array:
	# Current beak: the tip is the point furthest out; the rest is the base.
	var tip = old[0]
	for v in old:
		if v.z > tip.z: tip = v
	var corners: Array = []
	for v in old:
		if v.is_equal_approx(tip): continue
		var seen = false
		for c in corners:
			if c.is_equal_approx(v): seen = true
		if not seen: corners.append(v)
	corners = corners.slice(0,3)
	var mid2 = Vector2.ZERO
	for c in corners: mid2 += Vector2(c.x,c.y)
	mid2 /= 3.0
	# Bigger footprint, rounded corners: each corner becomes a short arc.
	var outline: Array = []
	var pts2: Array = []
	for c in corners: pts2.append(mid2+(Vector2(c.x,c.y)-mid2)*GROW)
	# Order corners around the centre.
	pts2.sort_custom(func(a,b): return (a-mid2).angle() < (b-mid2).angle())
	for i in range(3):
		var p = pts2[i]
		var prev = pts2[(i+2)%3]
		var next = pts2[(i+1)%3]
		var a = p.lerp(prev,CORNER*0.5)
		var b = p.lerp(next,CORNER*0.5)
		for k in range(6):
			var t = k/5.0
			# Quadratic Bézier through the corner: a rounded tip.
			outline.append(a.lerp(p,t).lerp(p.lerp(b,t),t))
	var height = (tip.z-surface_z(face,mid2.x,mid2.y))*1.2
	var tip2 = Vector2(tip.x,tip.y).lerp(mid2,0.0)
	var rings: Array = []
	for level in [[0.0,1.0],[0.35,0.78],[0.65,0.5],[0.86,0.24],[0.97,0.08]]:
		var ring = []
		for o in outline:
			var p2: Vector2 = mid2+(o-mid2)*level[1]
			p2 = p2.lerp(tip2+(o-mid2)*level[1],level[0])
			var base_z = surface_z(face,p2.x,p2.y)-0.006
			ring.append(Vector3(p2.x,p2.y,base_z+height*level[0]))
		rings.append(ring)
	var apex = Vector3(tip2.x,tip2.y-0.002,surface_z(face,tip2.x,tip2.y)+height)
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n = outline.size()
	for r in range(rings.size()-1):
		for k in range(n):
			var k1 = (k+1)%n
			for v in [rings[r][k],rings[r+1][k],rings[r+1][k1],rings[r][k],rings[r+1][k1],rings[r][k1]]: st.add_vertex(v)
	for k in range(n):
		for v in [rings[-1][k],apex,rings[-1][(k+1)%n]]: st.add_vertex(v)
	st.index()
	st.generate_normals()
	st.generate_tangents() if false else null
	var arrays = st.commit_to_arrays()
	# Make sure the faces point out of the face (towards +z on average).
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var avg = Vector3.ZERO
	for nn in normals: avg += nn
	if avg.z < 0.0:
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0,idx.size(),3):
			var tmp = idx[i+1]; idx[i+1] = idx[i+2]; idx[i+2] = tmp
		arrays[Mesh.ARRAY_INDEX] = idx
		for i in normals.size(): normals[i] = -normals[i]
		arrays[Mesh.ARRAY_NORMAL] = normals
	var uvs = PackedVector2Array()
	uvs.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	return arrays
