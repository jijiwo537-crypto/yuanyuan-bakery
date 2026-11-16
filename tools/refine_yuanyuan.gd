extends SceneTree
## Smooths 圓圓's silhouette without touching the rig:
##  - makes the crown-to-back line one smooth convex curve (main 圓圓 only):
##    per vertical slice the back silhouette is filled out to its convex hull
##    and blurred, so there is no dip and no hump where head meets body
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

## Ellipsoid distance (Inigo Quilez's bound): accurate near the surface,
## so the blend follows the real shape instead of bulging.
func sd(p: Vector3, e: Dictionary) -> float:
	var q = p-e.c
	var k0 = (q/e.r).length()
	var k1 = (q/(e.r*e.r)).length()
	if k1 < 1e-6: return -minf(e.r.x,minf(e.r.y,e.r.z))
	return k0*(k0-1.0)/k1

## Ellipsoid from the extents of a bone's own vertices (1st–99th percentile).
func fit_extent(verts: PackedVector3Array, bones: PackedInt32Array, weights: PackedFloat32Array, bone: int, min_w: float) -> Dictionary:
	var per = bones.size()/verts.size()
	var xs = []; var ys = []; var zs = []
	for i in range(verts.size()):
		for k in range(per):
			if bones[i*per+k] == bone and weights[i*per+k] >= min_w:
				xs.append(verts[i].x); ys.append(verts[i].y); zs.append(verts[i].z)
				break
	var lo = Vector3(percentile(xs.duplicate(),0.01),percentile(ys.duplicate(),0.01),percentile(zs.duplicate(),0.01))
	var hi = Vector3(percentile(xs.duplicate(),0.99),percentile(ys.duplicate(),0.99),percentile(zs.duplicate(),0.99))
	return {"c":(lo+hi)*0.5,"r":(hi-lo)*0.5,"n":xs.size()}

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

# ------------------------------------------------------------- shell closing
## Radius map of the plush shell seen from a point between head and body,
## in a frame whose pole points sideways (+X) so the crown and the back lie
## on the map's equator. lon 0 = straight back, 90 = straight up.
const SC = Vector3(0.0,1.1,-0.08)
const BIN = 2.0
const LON0 = -90.0
const LON1 = 150.0
const LAT0 = -80.0
const LAT1 = 80.0
var map_w = 0
var map_h = 0
var shell_push := PackedFloat32Array()

func lonlat(p: Vector3) -> Vector2:
	var q = p-SC
	var r = q.length()
	return Vector2(rad_to_deg(atan2(q.y,-q.z)),rad_to_deg(asin(clampf(q.x/maxf(r,1e-6),-1,1))))

func build_shell_map(verts: PackedVector3Array, excluded: PackedByteArray) -> void:
	map_w = int((LON1-LON0)/BIN)+1
	map_h = int((LAT1-LAT0)/BIN)+1
	var R = PackedFloat32Array(); R.resize(map_w*map_h); R.fill(1e9)
	for i in range(verts.size()):
		if excluded[i]: continue
		var ll = lonlat(verts[i])
		if ll.x < LON0 or ll.x > LON1 or ll.y < LAT0 or ll.y > LAT1: continue
		var k = int(round((ll.y-LAT0)/BIN))*map_w+int(round((ll.x-LON0)/BIN))
		# The innermost point in each direction is the shell itself (fur tips stick out).
		R[k] = minf(R[k],(verts[i]-SC).length())
	var has = PackedByteArray(); has.resize(R.size())
	for k in R.size(): has[k] = 1 if R[k] < 1e8 else 0
	# Directions with no shell borrow from neighbours so the blur stays sane.
	for pass_i in 60:
		var changed = false
		var nr = R.duplicate()
		for y in map_h:
			for x in map_w:
				var k = y*map_w+x
				if R[k] < 1e8: continue
				var acc = 0.0; var n = 0
				for d in [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1)]:
					var xx = x+d.x; var yy = y+d.y
					if xx < 0 or yy < 0 or xx >= map_w or yy >= map_h: continue
					var v = R[yy*map_w+xx]
					if v < 1e8: acc += v; n += 1
				if n > 0: nr[k] = acc/n; changed = true
		R = nr
		if not changed: break
	for k in R.size(): if R[k] > 1e8: R[k] = 0.0
	# Closing: T = max(R, blur(T)) until it settles. Valleys fill, nothing shrinks.
	var T = R.duplicate()
	var kern = []
	var sigma = 5.0
	for i in range(-12,13): kern.append(exp(-float(i*i)/(2.0*sigma*sigma)))
	for it in 50:
		var tmp = PackedFloat32Array(); tmp.resize(T.size())
		for y in map_h:
			for x in map_w:
				var acc = 0.0; var ws = 0.0
				for i in range(-12,13):
					var xx = clampi(x+i,0,map_w-1)
					acc += T[y*map_w+xx]*kern[i+12]; ws += kern[i+12]
				tmp[y*map_w+x] = acc/ws
		for y in map_h:
			for x in map_w:
				var acc = 0.0; var ws = 0.0
				for i in range(-12,13):
					var yy = clampi(y+i,0,map_h-1)
					acc += tmp[yy*map_w+x]*kern[i+12]; ws += kern[i+12]
				var k = y*map_w+x
				T[k] = maxf(R[k],acc/ws)
	shell_push = PackedFloat32Array(); shell_push.resize(T.size())
	var mx = 0.0
	for y in map_h:
		for x in map_w:
			var k = y*map_w+x
			var lon = LON0+x*BIN
			var lat = LAT0+y*BIN
			# Back, crown and flanks only: fade out at the lower back/legs, the
			# face and the far sides where the ears hang.
			var w = smoothstep(-50.0,-15.0,lon)*smoothstep(140.0,105.0,lon)*smoothstep(80.0,45.0,absf(lat))
			shell_push[k] = (T[k]-R[k])*w if has[k] else 0.0
	# Soften the push field itself: fur strands span several map cells, and a
	# steep change in push would shear them into a ragged edge.
	for it in 4:
		var src = shell_push.duplicate()
		for y in map_h:
			for x in map_w:
				var acc = 0.0; var ws = 0.0
				for dy in range(-3,4):
					for dx in range(-3,4):
						var xx = clampi(x+dx,0,map_w-1); var yy = clampi(y+dy,0,map_h-1)
						var wt = exp(-float(dx*dx+dy*dy)/6.0)
						acc += src[yy*map_w+xx]*wt; ws += wt
				shell_push[y*map_w+x] = acc/ws
	for v in shell_push: mx = maxf(mx,v)
	print("shell closing: max push ",mx)

func shell_delta(p: Vector3) -> Vector3:
	if shell_push.is_empty(): return Vector3.ZERO
	var ll = lonlat(p)
	if ll.x < LON0 or ll.x > LON1-BIN or ll.y < LAT0 or ll.y > LAT1-BIN: return Vector3.ZERO
	var fx = (ll.x-LON0)/BIN
	var fy = (ll.y-LAT0)/BIN
	var x0 = int(floor(fx)); var y0 = int(floor(fy))
	var ax = fx-x0; var ay = fy-y0
	var v = lerpf(lerpf(shell_push[y0*map_w+x0],shell_push[y0*map_w+x0+1],ax),lerpf(shell_push[(y0+1)*map_w+x0],shell_push[(y0+1)*map_w+x0+1],ax),ay)
	return (p-SC).normalized()*v

# ---------------------------------------------------------------- back profile
const O = Vector2(-0.05,1.0)     # profile centre (z, y)
const TH_MIN = -28.0             # degrees: below this the back and legs stay as modelled
const TH_MAX = 105.0             # just past the crown
const TH_STEP = 1.5
const X_STEP = 0.035
const X_HALF = 0.42
var deltas_grid := []            # [x bin][theta bin] outward push in metres
var nx = 0
var nt = 0

func theta_of(p: Vector3) -> float:
	return rad_to_deg(atan2(p.y-O.y,-(p.z-O.x)))

func dir_of(th: float) -> Vector3:
	var a = deg_to_rad(th)
	return Vector3(0,sin(a),-cos(a))

## Skips ears, eyes, trunk and bow: only the body and head shells reshape.
func excluded_mask(a0: Array) -> PackedByteArray:
	var bones: PackedInt32Array = a0[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a0[Mesh.ARRAY_WEIGHTS]
	var n = a0[Mesh.ARRAY_VERTEX].size()
	var per = bones.size()/n
	var out = PackedByteArray()
	out.resize(n)
	for i in range(n):
		var other = 0.0
		for k in range(per):
			var b = bones[i*per+k]
			if b >= 3 and b <= 11: other += weights[i*per+k]
		out[i] = 1 if other > 0.2 else 0
	return out

## 1 for pure head/body shell, fading to 0 as ears, trunk, eyes or bow take over.
func shell_factor(a0: Array) -> PackedFloat32Array:
	var bones: PackedInt32Array = a0[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a0[Mesh.ARRAY_WEIGHTS]
	var n = a0[Mesh.ARRAY_VERTEX].size()
	var per = bones.size()/n
	var out = PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var other = 0.0
		for k in range(per):
			var b = bones[i*per+k]
			if b >= 3 and b <= 11: other += weights[i*per+k]
		out[i] = smoothstep(0.6,0.05,other)
	return out

func build_back_profile(a0: Array) -> PackedByteArray:
	var verts: PackedVector3Array = a0[Mesh.ARRAY_VERTEX]
	var excluded = excluded_mask(a0)
	nx = int(round(X_HALF*2/X_STEP))+1
	nt = int(round((TH_MAX-TH_MIN)/TH_STEP))+1
	var env := []
	for xi in range(nx):
		var row = PackedFloat32Array(); row.resize(nt); row.fill(-1.0)
		env.append(row)
	for i in range(verts.size()):
		if excluded[i]: continue
		var p = verts[i]
		if absf(p.x) > X_HALF+X_STEP*0.5 or p.z > O.x+0.15: continue
		var th = theta_of(p)
		if th < TH_MIN-TH_STEP or th > TH_MAX+TH_STEP: continue
		var xi = clampi(int(round((p.x+X_HALF)/X_STEP)),0,nx-1)
		var ti = clampi(int(round((th-TH_MIN)/TH_STEP)),0,nt-1)
		var r = Vector2(p.z-O.x,p.y-O.y).length()
		if r > env[xi][ti]: env[xi][ti] = r
	deltas_grid = []
	for xi in range(nx):
		var R: PackedFloat32Array = env[xi]
		# Fill empty bins from neighbours.
		for ti in range(nt):
			if R[ti] < 0:
				var lo = ti; var hi = ti
				while lo > 0 and R[lo] < 0: lo -= 1
				while hi < nt-1 and R[hi] < 0: hi += 1
				R[ti] = maxf(R[lo],R[hi]) if (R[lo] >= 0 or R[hi] >= 0) else 0.0
		# Convex hull of the polar profile (open chain, angular order).
		var pts: Array = []
		for ti in range(nt):
			var a = deg_to_rad(TH_MIN+ti*TH_STEP)
			pts.append(Vector2(-cos(a),sin(a))*R[ti])
		var hull: Array = []
		for ti in range(nt):
			while hull.size() >= 2:
				var a2: Vector2 = pts[hull[hull.size()-2]]
				var b2: Vector2 = pts[hull[hull.size()-1]]
				var c2: Vector2 = pts[ti]
				# Going counter-clockwise around O, a right turn means a dent.
				if (b2-a2).cross(c2-a2) < 0.0: hull.pop_back()
				else: break
			hull.append(ti)
		var H = PackedFloat32Array(); H.resize(nt)
		for h in range(hull.size()-1):
			var ia = hull[h]; var ib = hull[h+1]
			var pa: Vector2 = pts[ia]; var pb: Vector2 = pts[ib]
			for ti in range(ia,ib+1):
				var a = deg_to_rad(TH_MIN+ti*TH_STEP)
				var d = Vector2(-cos(a),sin(a))
				# Ray from O along d meets segment pa-pb.
				var e = pb-pa
				var den = d.cross(e)
				H[ti] = R[ti] if absf(den) < 1e-6 else maxf(R[ti],pa.cross(e)/den)
		H[nt-1] = maxf(H[nt-1],R[nt-1])
		# Soften the hull's corners, never cutting inside the model.
		var T = PackedFloat32Array(); T.resize(nt)
		for ti in range(nt):
			var acc = 0.0; var wsum = 0.0
			for k in range(-6,7):
				var j = clampi(ti+k,0,nt-1)
				var w = exp(-float(k*k)/18.0)
				acc += H[j]*w; wsum += w
			T[ti] = maxf(R[ti],acc/wsum)
		var D = PackedFloat32Array(); D.resize(nt)
		for ti in range(nt):
			# Fade in from the lower limit so the lower back joins smoothly.
			var fade = smoothstep(0.0,10.0,ti*TH_STEP)*smoothstep(0.0,6.0,(nt-1-ti)*TH_STEP)
			D[ti] = (T[ti]-R[ti])*fade
		deltas_grid.append(D)
	# Blur across slices and fade towards the flanks.
	var blurred := []
	for xi in range(nx):
		var D = PackedFloat32Array(); D.resize(nt)
		var x = -X_HALF+xi*X_STEP
		var side = smoothstep(X_HALF,X_HALF-0.12,absf(x))
		for ti in range(nt):
			var acc = 0.0; var wsum = 0.0
			for k in range(-2,3):
				var j = clampi(xi+k,0,nx-1)
				var w = exp(-float(k*k)/2.0)
				acc += deltas_grid[j][ti]*w; wsum += w
			D[ti] = acc/wsum*side
		blurred.append(D)
	deltas_grid = blurred
	var mx = 0.0
	for D in deltas_grid: for v in D: mx = maxf(mx,v)
	print("back profile: max push ",mx)
	return excluded

func back_delta(p: Vector3) -> Vector3:
	if deltas_grid.is_empty() or p.z > O.x+0.15 or absf(p.x) > X_HALF: return Vector3.ZERO
	var th = theta_of(p)
	if th < TH_MIN or th > TH_MAX: return Vector3.ZERO
	var fx = (p.x+X_HALF)/X_STEP
	var ft = (th-TH_MIN)/TH_STEP
	var x0 = clampi(int(floor(fx)),0,nx-1); var x1 = mini(x0+1,nx-1)
	var t0 = clampi(int(floor(ft)),0,nt-1); var t1 = mini(t0+1,nt-1)
	var ax = fx-floor(fx); var at = ft-floor(ft)
	var v = lerpf(lerpf(deltas_grid[x0][t0],deltas_grid[x0][t1],at),lerpf(deltas_grid[x1][t0],deltas_grid[x1][t1],at),ax)
	# Behind-the-centre falloff so the push never reaches the face side.
	v *= smoothstep(O.x+0.15,O.x-0.05,p.z)
	return dir_of(th)*v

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
	var excluded = excluded_mask(a0)
	var factor = shell_factor(a0)
	if neck: build_shell_map(a0[Mesh.ARRAY_VERTEX],excluded)
	for s in range(mesh.get_surface_count()):
		var arrays = mesh.surface_get_arrays(s)
		var blends = mesh.surface_get_blend_shape_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var deltas = PackedVector3Array()
		deltas.resize(verts.size())
		for i in range(verts.size()):
			var p = verts[i]
			var d = Vector3.ZERO
			# Head into back and shoulders: one wide rolling blend all round the
			# back and sides, fading out towards the face.
			if neck and s == 0 and factor[i] > 0.0: d += shell_delta(p)*factor[i]
			# Trunk root into the face.
			if p.distance_to(trunk.c) < 0.5:
				var width = 0.34 if neck else 0.16
				d += fillet_offset(p,head,trunk,width) * (1.0-smoothstep(0.40,0.50,p.distance_to(trunk.c)) if neck else 1.0)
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
	if not OS.get_cmdline_user_args().has("main-only"): refine("res://assets/models/yuanyuan_mobile.glb","res://assets/models/yuanyuan_mini_refined.res",false)
	quit()
