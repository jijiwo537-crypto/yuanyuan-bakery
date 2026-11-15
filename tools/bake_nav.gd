extends SceneTree
## Bakes data/navgrid.json: every triangle of the shop that passes through the
## ankle-to-knee band marks its grid cells as solid, so all modelled furniture,
## plants, counters and walls block walking.
## Run: godot --headless --path . -s res://tools/bake_nav.gd
const ORIGIN = Vector2(-7.2,-5.95)
const CELL = 0.15
const W = 97
const H = 82
const BAND = Vector2(0.24,1.05)
## The chalkboard easel is moved outside at runtime (see split_chairs.gd).
const SIGN = AABB(Vector3(-3.98,0.14,2.85),Vector3(0.66,1.0,0.62))

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var solid = PackedByteArray()
	solid.resize(W*H)
	var sources = [["res://assets/models/bakery.glb",""],["res://assets/models/conservatory.glb","Kitchen joinery"]]
	var triangles = 0
	for src in sources:
		var scene = load(src[0]).instantiate()
		root.add_child(scene)
		for m in scene.find_children("*","MeshInstance3D",true,false):
			if src[1] != "" and not src[1] in str(m.name): continue
			var xf: Transform3D = m.global_transform
			for s in m.mesh.get_surface_count():
				var arr = m.mesh.surface_get_arrays(s)
				var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				var count = idx.size() if idx.size() > 0 else verts.size()
				for t in range(0,count,3):
					var a = xf*verts[idx[t] if idx.size() > 0 else t]
					var b = xf*verts[idx[t+1] if idx.size() > 0 else t+1]
					var c = xf*verts[idx[t+2] if idx.size() > 0 else t+2]
					if SIGN.has_point(a) and SIGN.has_point(b) and SIGN.has_point(c): continue
					if maxf(a.y,maxf(b.y,c.y)) < BAND.x or minf(a.y,minf(b.y,c.y)) > BAND.y: continue
					triangles += 1
					rasterize(solid,a,b,c)
		scene.queue_free()
	var out = ""
	for v in solid: out += "1" if v else "0"
	var f = FileAccess.open("res://data/navgrid.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"origin":[ORIGIN.x,ORIGIN.y],"cell":CELL,"width":W,"height":H,"solid":out}))
	f.close()
	print("NAV BAKE: %d triangles, %d solid cells of %d" % [triangles,out.count("1"),W*H])
	quit()

func rasterize(solid: PackedByteArray, a: Vector3, b: Vector3, c: Vector3) -> void:
	var longest = maxf(a.distance_to(b),maxf(b.distance_to(c),c.distance_to(a)))
	var steps = clampi(int(ceil(longest/0.06)),1,400)
	for i in range(steps+1):
		for j in range(steps+1-i):
			var u = float(i)/steps
			var v = float(j)/steps
			var p = a*(1.0-u-v)+b*u+c*v
			if p.y < BAND.x or p.y > BAND.y: continue
			var cx = int(floor((p.x-ORIGIN.x)/CELL))
			var cy = int(floor((p.z-ORIGIN.y)/CELL))
			if cx >= 0 and cy >= 0 and cx < W and cy < H: solid[cy*W+cx] = 1
