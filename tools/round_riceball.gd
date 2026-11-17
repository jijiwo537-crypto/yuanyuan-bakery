extends SceneTree
## Reshapes the riceball (long-tailed tit) guest: rounder front to back, a
## broader, softer dome instead of a pointed crown, and a little lower, closer
## to the reference drawing. tools/build_named_guests.py modelled the body as
## a stack of elliptical rings; this measures that body slice by slice and
## maps every vertex onto the rings in NEW. Points inside the body scale with the rings; parts outside
## it (wings, tail, toes) move with the patch of body surface they sit on, so
## they stay attached and keep their own shape.
## Run once on the original model:
##   godot --headless --path . -s res://tools/round_riceball.gd
const MODEL = "res://assets/models/guest_riceball.glb"
## Height, half width, half depth (Godot axes: y up, +z is the face). The
## original rings were [.13,.20,.19] … [.67,.605,.47] … [1.44,.23,.205],
## [1.49,.014,.014]: narrow front to back and drawn up to a point.
const NEW = [[.13,.22,.21],[.17,.46,.43],[.38,.635,.59],[.60,.665,.62],[.82,.63,.585],[1.02,.545,.51],[1.20,.43,.405],[1.30,.32,.30],[1.36,.205,.195],[1.39,.095,.09],[1.40,.015,.015]]
const BASE = .13
## Below this height everything keeps its shape (toes, the soft underside).
const FEET = .2
const OLD_TOP = 1.49
const NEW_TOP = 1.40

func _initialize() -> void: call_deferred("run")

## Catmull-Rom through the rings: a smooth silhouette with no ripples.
func radii(profile: Array, h: float) -> Vector2:
	if h <= profile[0][0]: return Vector2(profile[0][1],profile[0][2])
	var n = profile.size()
	for i in range(n-1):
		var b: Array = profile[i+1]
		if h <= b[0]:
			var a: Array = profile[i]
			var a0: Array = profile[maxi(i-1,0)]
			var b1: Array = profile[mini(i+2,n-1)]
			var k = (h-a[0])/(b[0]-a[0])
			var out = Vector2.ZERO
			for c in [1,2]:
				var p0 = a0[c]; var p1 = a[c]; var p2 = b[c]; var p3 = b1[c]
				var v = 0.5*((2.0*p1)+(-p0+p2)*k+(2.0*p0-5.0*p1+4.0*p2-p3)*k*k+(-p0+3.0*p1-3.0*p2+p3)*k*k*k)
				if c == 1: out.x = v
				else: out.y = v
			return out.max(Vector2(0.004,0.004))
	var last: Array = profile.back()
	return Vector2(last[1],last[2])

## The body as actually modelled (after subdivision), measured from the
## snow-white body in thin slices: half width and half depth.
var measured: Array = []
func measure(mesh: ArrayMesh) -> void:
	var arrays = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	# The white surface also holds the wing stripes and the outer tail
	# feathers; keep only the largest connected piece, the body itself.
	var parent = PackedInt32Array()
	parent.resize(verts.size())
	var seen = {}
	for i in verts.size():
		var k = Vector3i((verts[i]*2000.0).round())
		parent[i] = seen.get(k,i)
		if not seen.has(k): seen[k] = i
	for t in range(0,idx.size(),3):
		var a = find(parent,idx[t])
		parent[find(parent,idx[t+1])] = a
		parent[find(parent,idx[t+2])] = a
	var count = {}
	for i in verts.size():
		var r = find(parent,i)
		count[r] = count.get(r,0)+1
	var body = count.keys()[0]
	for r in count: if count[r] > count[body]: body = r
	var bins = {}
	for i in verts.size():
		if find(parent,i) != body: continue
		var v = verts[i]
		var b = int(round(v.y/0.01))
		var r: Vector2 = bins.get(b,Vector2.ZERO)
		bins[b] = Vector2(maxf(r.x,absf(v.x)),maxf(r.y,absf(v.z)))
	var keys = bins.keys()
	keys.sort()
	for b in keys: measured.append([b*0.01,bins[b].x,bins[b].y])

func find(p: PackedInt32Array, i: int) -> int:
	while p[i] != i:
		p[i] = p[p[i]]
		i = p[i]
	return i

func old_radii(h: float) -> Vector2:
	if h <= measured[0][0]: return Vector2(measured[0][1],measured[0][2])
	for i in range(measured.size()-1):
		var a: Array = measured[i]
		var b: Array = measured[i+1]
		if h <= b[0]:
			var k = (h-a[0])/(b[0]-a[0])
			return Vector2(lerpf(a[1],b[1],k),lerpf(a[2],b[2],k))
	var last: Array = measured.back()
	return Vector2(last[1],last[2])

func new_height(h: float) -> float:
	return BASE+(h-BASE)*(NEW_TOP-BASE)/(OLD_TOP-BASE) if h > BASE else h

## Where a point goes, and the local scale at that point (for normals).
func move(p: Vector3) -> Array:
	var h2 = new_height(p.y)
	var r0 = old_radii(p.y).max(Vector2(0.012,0.012))
	var r1 = radii(NEW,h2)
	var rho = sqrt(pow(p.x/r0.x,2)+pow(p.z/r0.y,2))
	var s = Vector3(r1.x/r0.x,(NEW_TOP-BASE)/(OLD_TOP-BASE),r1.y/r0.y)
	if p.y < FEET:
		# Feet and the underside move sideways with the base, without
		# being squashed, so the toes keep their round shape.
		var rf0 = old_radii(FEET)
		var rf1 = radii(NEW,new_height(FEET))
		var rf = sqrt(pow(p.x/rf0.x,2)+pow(p.z/rf0.y,2))
		if rf < 0.0001: return [p,Vector3.ONE]
		var edge = Vector3(p.x/rf,0,p.z/rf)
		var d = Vector3(edge.x*(rf1.x/rf0.x-1.0),new_height(FEET)-FEET,edge.z*(rf1.y/rf0.y-1.0))
		return [p+Vector3(d.x*minf(1.0,rf),d.y,d.z*minf(1.0,rf)),Vector3.ONE]
	if rho <= 1.0:
		return [Vector3(p.x*s.x,h2,p.z*s.z),s]
	# Outside: carry the point with the body surface beneath it.
	var on = Vector3(p.x/rho,p.y,p.z/rho)
	var moved = Vector3(on.x*s.x,h2,on.z*s.z)
	return [p+(moved-on),Vector3(1,s.y,1)]

func run() -> void:
	var scene: Node3D = load(MODEL).instantiate()
	root.add_child(scene)
	var inst: MeshInstance3D = scene.find_children("*","MeshInstance3D",true,false)[0]
	var old: ArrayMesh = inst.mesh
	var top = 0.0
	for s in old.get_surface_count():
		for v in old.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]: top = maxf(top,v.y)
	measure(old)
	if top < OLD_TOP-0.03:
		print("already reshaped (top at %.3f); nothing to do" % top)
		quit()
		return
	var mesh = ArrayMesh.new()
	for s in old.get_surface_count():
		var arrays = old.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var tangents = arrays[Mesh.ARRAY_TANGENT]
		for i in verts.size():
			var r = move(verts[i])
			var sc: Vector3 = r[1]
			verts[i] = r[0]
			if normals.size() > i: normals[i] = (normals[i]/sc).normalized()
			if tangents != null and tangents.size() >= i*4+4:
				var t = (Vector3(tangents[i*4],tangents[i*4+1],tangents[i*4+2])*sc).normalized()
				tangents[i*4] = t.x; tangents[i*4+1] = t.y; tangents[i*4+2] = t.z
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		if tangents != null: arrays[Mesh.ARRAY_TANGENT] = tangents
		arrays[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		mesh.surface_set_material(s,old.surface_get_material(s))
		mesh.surface_set_name(s,old.surface_get_name(s))
	mesh.resource_name = old.resource_name
	inst.mesh = mesh
	var doc = GLTFDocument.new()
	var state = GLTFState.new()
	var err = doc.append_from_scene(scene,state)
	if err == OK: err = doc.write_to_filesystem(state,ProjectSettings.globalize_path(OS.get_environment("OUT") if OS.has_environment("OUT") else MODEL))
	print("saved: ",err)
	quit()
