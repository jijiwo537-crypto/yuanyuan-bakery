extends SceneTree
## Smooths 圓圓's silhouette without touching the rig:
##  - fills the dip between the back of the head and the back (main 圓圓 only)
##  - softens the crease where the trunk meets the face (圓圓 and the minis)
## It fits soft ellipsoids to the head, body and trunk root from the skin
## weights, then moves every vertex out to a smooth union of those shapes
## where the original hard union creases. Fur fibres and blend shapes move
## with the same offsets, so nothing tears.
## Writes assets/models/yuanyuan_refined.res and yuanyuan_mini_refined.res.
## Run: godot --headless --path . -s res://tools/refine_yuanyuan.gd

func _initialize() -> void: call_deferred("run")

func percentile(values: Array, q: float) -> float:
	values.sort()
	return values[clampi(int(values.size()*q),0,values.size()-1)]

## Ellipsoid from vertices dominated by one bone: median centre, robust radii.
func fit(verts: PackedVector3Array, bones: PackedInt32Array, weights: PackedFloat32Array, bone: int, min_w: float) -> Dictionary:
	var xs = []; var ys = []; var zs = []
	for i in range(verts.size()):
		for k in range(4):
			if bones[i*4+k] == bone and weights[i*4+k] >= min_w:
				xs.append(verts[i].x); ys.append(verts[i].y); zs.append(verts[i].z)
				break
	var c = Vector3(percentile(xs.duplicate(),0.5),percentile(ys.duplicate(),0.5),percentile(zs.duplicate(),0.5))
	var dx = []; var dy = []; var dz = []
	for i in range(xs.size()):
		dx.append(absf(xs[i]-c.x)); dy.append(absf(ys[i]-c.y)); dz.append(absf(zs[i]-c.z))
	return {"c":c,"r":Vector3(percentile(dx,0.8),percentile(dy,0.8),percentile(dz,0.8))*1.08,"n":xs.size()}

func sd(p: Vector3, e: Dictionary) -> float:
	var q = (p-e.c)/e.r
	var r = minf(e.r.x,minf(e.r.y,e.r.z))
	return (q.length()-1.0)*r

func smin(a: float, b: float, k: float) -> float:
	var h = maxf(k-absf(a-b),0.0)/k
	return minf(a,b)-h*h*k*0.25

func fillet_offset(p: Vector3, a: Dictionary, b: Dictionary, k: float) -> Vector3:
	var da = sd(p,a)
	var db = sd(p,b)
	var push = minf(da,db)-smin(da,db,k)
	if push <= 0.0001: return Vector3.ZERO
	var e = 0.01
	var g = Vector3(
		smin(sd(p+Vector3(e,0,0),a),sd(p+Vector3(e,0,0),b),k)-smin(sd(p-Vector3(e,0,0),a),sd(p-Vector3(e,0,0),b),k),
		smin(sd(p+Vector3(0,e,0),a),sd(p+Vector3(0,e,0),b),k)-smin(sd(p-Vector3(0,e,0),a),sd(p-Vector3(0,e,0),b),k),
		smin(sd(p+Vector3(0,0,e),a),sd(p+Vector3(0,0,e),b),k)-smin(sd(p-Vector3(0,0,e),a),sd(p-Vector3(0,0,e),b),k))
	if g.length() < 0.0001: return Vector3.ZERO
	return g.normalized()*push

func refine(src: String, dst: String, neck: bool) -> void:
	var scene = load(src).instantiate()
	root.add_child(scene)
	var mi: MeshInstance3D = scene.find_children("*","MeshInstance3D",true,false)[0]
	var mesh: ArrayMesh = mi.mesh
	var a0 = mesh.surface_get_arrays(0)
	var head = fit(a0[Mesh.ARRAY_VERTEX],a0[Mesh.ARRAY_BONES],a0[Mesh.ARRAY_WEIGHTS],2,0.9)
	var body = fit(a0[Mesh.ARRAY_VERTEX],a0[Mesh.ARRAY_BONES],a0[Mesh.ARRAY_WEIGHTS],1,0.9)
	var trunk = fit(a0[Mesh.ARRAY_VERTEX],a0[Mesh.ARRAY_BONES],a0[Mesh.ARRAY_WEIGHTS],8,0.6)
	print("head ",head," body ",body," trunk ",trunk)
	var out = ArrayMesh.new()
	out.blend_shape_mode = mesh.blend_shape_mode
	for b in range(mesh.get_blend_shape_count()): out.add_blend_shape(mesh.get_blend_shape_name(b))
	var moved = 0
	for s in range(mesh.get_surface_count()):
		var arrays = mesh.surface_get_arrays(s)
		var blends = mesh.surface_get_blend_shape_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var deltas = PackedVector3Array()
		deltas.resize(verts.size())
		for i in range(verts.size()):
			var p = verts[i]
			var d = Vector3.ZERO
			# Back of the head into the back: only behind and above the shoulders.
			if neck and p.z < head.c.z+0.05 and p.y > body.c.y:
				var w = smoothstep(head.c.z+0.05,head.c.z-0.1,p.z)*smoothstep(0.42,0.16,absf(p.x))
				d += fillet_offset(p,head,body,0.34)*w
			# Trunk root into the face.
			if p.distance_to(trunk.c) < 0.5:
				d += fillet_offset(p,head,trunk,0.16)
			deltas[i] = d
			if d.length() > 0.002: moved += 1
		for i in range(verts.size()): verts[i] += deltas[i]
		arrays[Mesh.ARRAY_VERTEX] = verts
		for bs in blends:
			var bv: PackedVector3Array = bs[Mesh.ARRAY_VERTEX]
			for i in range(bv.size()): bv[i] += deltas[i]
			bs[Mesh.ARRAY_VERTEX] = bv
		var flags = mesh.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,blends,{},flags)
		out.surface_set_material(s,mesh.surface_get_material(s))
		out.surface_set_name(s,mesh.surface_get_name(s))
	var err = ResourceSaver.save(out,dst,ResourceSaver.FLAG_COMPRESS)
	print("REFINED ",dst," moved verts ",moved," ",error_string(err))
	scene.queue_free()

func run() -> void:
	refine("res://assets/models/yuanyuan_mobile.glb","res://assets/models/yuanyuan_refined.res",true)
	refine("res://assets/models/yuanyuan_mobile.glb","res://assets/models/yuanyuan_mini_refined.res",false)
	quit()
