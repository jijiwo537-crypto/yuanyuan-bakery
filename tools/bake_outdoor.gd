extends SceneTree
## Samples the painted garden (vertex colours) into data/outdoor.json:
##   grass  – points on upward green ground for swaying blades
##   canopy – points high in tree crowns (pink blossom or green) for falling petals/leaves
##   paths  – points on paved ground outside the shop, for strolling neighbours
## Run: godot --headless --path . -s res://tools/bake_outdoor.gd
const VIEW = Rect2(-17,-13,34,28)
const ROOM = Rect2(-7.35,-6.1,14.7,12.5)

func _initialize() -> void: call_deferred("run")

func inside(p: Vector3, r: Rect2) -> bool: return r.has_point(Vector2(p.x,p.z))

func run() -> void:
	var garden = load("res://assets/models/conservatory.glb").instantiate()
	root.add_child(garden)
	var grass = []
	var canopy = []
	var paths = []
	var rng = RandomNumberGenerator.new()
	rng.seed = 7
	var stats = {}
	for m in garden.find_children("*","MeshInstance3D",true,false):
		var xf: Transform3D = m.global_transform
		for s in m.mesh.get_surface_count():
			var a = m.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var col: PackedColorArray = a[Mesh.ARRAY_COLOR]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			if idx.is_empty(): idx = PackedInt32Array(range(v.size()))
			for t in range(0,idx.size(),3):
				var p0 = xf*v[idx[t]]; var p1 = xf*v[idx[t+1]]; var p2 = xf*v[idx[t+2]]
				var c: Color = (col[idx[t]]+col[idx[t+1]]+col[idx[t+2]])/3.0
				var n = (p1-p0).cross(p2-p0)
				var area = n.length()*0.5
				if area < 1e-6: continue
				n = n.normalized()
				if n.y < 0: n = -n
				var center = (p0+p1+p2)/3.0
				if not inside(center,VIEW) or inside(center,ROOM): continue
				var green = c.g > c.r*1.05 and c.g > c.b*1.1
				var pink = c.r > c.g*1.12 and c.r > 0.6 and c.b > c.g*0.85
				if n.y > 0.85 and center.y < 2.6:
					# Ground: sample, then classify each sample by its blended colour.
					var want = area*10.0
					while want > 0:
						if rng.randf() < want:
							var u = rng.randf(); var w = rng.randf()
							if u+w > 1: u = 1-u; w = 1-w
							var p = p0+(p1-p0)*u+(p2-p0)*w
							var pc: Color = col[idx[t]]*(1-u-w)+col[idx[t+1]]*u+col[idx[t+2]]*w
							if inside(p,ROOM) or not inside(p,VIEW): pass
							elif pc.g >= pc.r*0.88 and pc.g > pc.b*1.12 and pc.g > 0.12:
								grass.append([snappedf(p.x,0.01),snappedf(p.y,0.01),snappedf(p.z,0.01),snappedf(pc.r,0.01),snappedf(pc.g,0.01),snappedf(pc.b,0.01)])
							elif pc.r > pc.g*1.04 and pc.r > 0.45 and rng.randf() < 0.08:
								paths.append([snappedf(p.x,0.01),snappedf(p.y,0.01),snappedf(p.z,0.01)])
						want -= 1.0
				elif center.y > 1.8 and (green or pink) and rng.randf() < area*0.6:
					canopy.append([snappedf(center.x,0.01),snappedf(center.y,0.01),snappedf(center.z,0.01),1 if pink else 0])
	grass.shuffle()
	if grass.size() > 16000: grass.resize(16000)
	canopy.shuffle()
	if canopy.size() > 260: canopy.resize(260)
	var f = FileAccess.open("res://data/outdoor.json",FileAccess.WRITE)
	f.store_string(JSON.stringify({"grass":grass,"canopy":canopy,"paths":paths}))
	f.close()
	var pink_count = 0
	for c in canopy: pink_count += c[3]
	print("OUTDOOR: grass %d, canopy %d (pink %d), paths %d" % [grass.size(),canopy.size(),pink_count,paths.size()])
	# path histogram to pick strolling lanes
	var hist = {}
	for p in paths:
		var k = "%d,%d" % [int(floor(p[0]/2.0)),int(floor(p[2]/2.0))]
		hist[k] = hist.get(k,0)+1
	var keys = hist.keys()
	keys.sort_custom(func(a,b): return hist[a] > hist[b])
	print("path cells (x/2,z/2): ",keys.slice(0,40).map(func(k): return k+"="+str(hist[k])))
	quit()
