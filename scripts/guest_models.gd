class_name GuestModels
extends RefCounted
## Guests modelled in code rather than imported: 奶蛋 (a butter-yellow egg
## bird with green eyes and a little beak) and 奶鼠 (a yellow mouse with big
## round ears, waving one paw). Bodies are smooth surfaces of revolution with
## proper normals; every part uses a StandardMaterial3D so the shop's
## storybook paint applies to it like the imported plush guests.

const KINDS = ["naidan","naishu","abai"]
## 奶蛋 and 奶鼠 share one warm butter yellow.
const SKIN = "f4c74e"
static var meshes := {}

static func mat(hex: String, rough: float = 0.75, spec: float = 0.3) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = rough
	m.metallic_specular = spec
	return m

static func part(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3 = Vector3.ZERO, name: String = "") -> MeshInstance3D:
	var n = MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = material
	n.position = pos
	if not name.is_empty(): n.name = name
	parent.add_child(n)
	return n

## A smooth surface of revolution from a profile of [radius, height] pairs,
## bottom to top. `squash` scales depth (z) for slightly flattened bodies.
static func lathe(key: String, profile: Array, segments: int = 56, squash: float = 1.0) -> ArrayMesh:
	if meshes.has(key): return meshes[key]
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings = profile.size()
	for i in range(rings-1):
		for j in range(segments):
			var a0 = TAU*j/segments
			var a1 = TAU*(j+1)/segments
			var quad = [[i,a0],[i+1,a1],[i+1,a0],[i,a0],[i,a1],[i+1,a1]]
			for q in quad:
				var r: float = profile[q[0]][0]
				var y: float = profile[q[0]][1]
				var p = Vector3(cos(q[1])*r,y,sin(q[1])*r*squash)
				st.set_uv(Vector2(q[1]/TAU,float(q[0])/(rings-1)))
				st.add_vertex(p)
	st.generate_normals()
	var m = st.commit()
	meshes[key] = m
	return m

## Radius profile of an egg (wider low, rounder top), height h, width w.
static func egg_profile(h: float, w: float, rings: int = 40, bottom_flat: float = 0.12) -> Array:
	var out = []
	for i in range(rings+1):
		var t = float(i)/rings            # 0 bottom .. 1 top
		var ang = PI*t
		var y = (1.0-cos(ang))*0.5*h
		var r = sin(ang)*w*0.5
		# Egg: fuller below the middle, a softer dome on top.
		r *= 1.0+0.12*cos(ang)-0.04*cos(2.0*ang)
		out.append([maxf(r,0.0001),y])
	out[0] = [0.0001,out[0][1]]
	out[rings] = [0.0001,out[rings][1]]
	return out

## A tube along a list of points (tails), tapering from r0 to r1.
static func tube(key: String, pts: Array, r0: float, r1: float, sides: int = 10) -> ArrayMesh:
	if meshes.has(key): return meshes[key]
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings = []
	for i in range(pts.size()):
		var p: Vector3 = pts[i]
		var fwd: Vector3 = ((pts[mini(i+1,pts.size()-1)] as Vector3)-(pts[maxi(i-1,0)] as Vector3)).normalized()
		var side = fwd.cross(Vector3.UP)
		if side.length() < 0.01: side = fwd.cross(Vector3.RIGHT)
		side = side.normalized()
		var up = side.cross(fwd).normalized()
		var r = lerpf(r0,r1,float(i)/(pts.size()-1))
		var ring = []
		for k in range(sides):
			var a = TAU*k/sides
			ring.append(p+(side*cos(a)+up*sin(a))*r)
		rings.append(ring)
	for i in range(rings.size()-1):
		for k in range(sides):
			var k1 = (k+1)%sides
			for v in [rings[i][k],rings[i+1][k1],rings[i+1][k],rings[i][k],rings[i][k1],rings[i+1][k1]]: st.add_vertex(v)
	st.generate_normals()
	var m = st.commit()
	meshes[key] = m
	return m

static func sphere(r: float, h: float = -1.0) -> SphereMesh:
	var s = SphereMesh.new()
	s.radius = r
	s.height = h if h > 0 else r*2.0
	s.radial_segments = 32
	s.rings = 16
	return s

## A glossy eye: coloured iris dome, black pupil, two highlights.
static func eye(parent: Node3D, pos: Vector3, r: float, iris: String, facing: Vector3, ring_hex: String = "") -> Node3D:
	var e = Node3D.new()
	e.position = pos
	parent.add_child(e)
	e.look_at_from_position(pos,pos+facing,Vector3.UP)
	e.rotate_object_local(Vector3.UP,PI)   # look_at faces -Z; parts sit on +Z
	if not ring_hex.is_empty():
		var rim = part(e,sphere(r*1.18),mat(ring_hex,0.4,0.5))
		rim.scale = Vector3(1,1,0.45)
	var ball = part(e,sphere(r),mat(iris,0.25,0.6),Vector3(0,0,0.0))
	ball.scale = Vector3(1,1,0.55)
	var pupil = part(e,sphere(r*0.52),mat("15110f",0.2,0.6),Vector3(0,0,r*0.36))
	pupil.scale = Vector3(1,1,0.4)
	var glint = part(e,sphere(r*0.17),mat("ffffff",0.1,0.8),Vector3(r*0.28,r*0.3,r*0.56))
	glint.scale = Vector3(1,1,0.4)
	return e

static func build(kind: String) -> Node3D:
	match kind:
		"naidan": return naidan()
		"naishu": return scaled(naishu(),NAISHU_SCALE,"Naishu")
		"abai": return scaled(abai(),0.78,"Abai")
	return Node3D.new()

## 奶鼠 is half the size she was modelled at.
const NAISHU_SCALE = 0.5

## The walk and idle poses drive the returned root's own scale, so a size
## change lives on an inner node that every pose and foot lookup inherits.
static func scaled(model: Node3D, k: float, label: String) -> Node3D:
	var outer = Node3D.new()
	outer.name = label
	model.scale = Vector3.ONE*k
	outer.add_child(model)
	return outer

## 奶蛋: one smooth egg, wide-set green eyes, a soft brow bump running down
## into a small pale beak.
static func naidan() -> Node3D:
	var root = Node3D.new()
	root.name = "Naidan"
	var skin = mat(SKIN,0.6,0.35)
	var h = 1.18
	var w = 0.98
	var body = part(root,lathe("naidan_body",egg_profile(h,w),64,0.94),skin,Vector3.ZERO,"Body")
	body.position.y = 0.0
	# Eyes sit on the upper front of the egg, wide apart and level.
	var eye_y = h*0.66
	for side in [-1.0,1.0]:
		var dir = Vector3(side*0.36,0.1,0.93).normalized()
		var p = Vector3(side*0.19,eye_y,0.0)+Vector3(0,0,0)
		# Project onto the egg surface (radius at that height).
		var rr = radius_at(egg_profile(h,w),eye_y)
		p.z = sqrt(maxf(0.0,rr*rr-p.x*p.x))*0.94-0.012
		eye(root,p,0.082,"6aa84f",dir,"")
	# Brow-to-beak ridge: a soft bump that flows into the beak.
	var rr2 = radius_at(egg_profile(h,w),h*0.58)
	var ridge = part(root,sphere(0.07),skin,Vector3(0,h*0.6,rr2*0.94-0.035),"Brow")
	ridge.scale = Vector3(0.7,1.0,0.42)
	# Beak: a pale, flattened lozenge with a gentle smile.
	# Just a gentle smile line under the brow.
	var smile_r = radius_at(egg_profile(h,w),h*0.54)
	var smile = part(root,tube("naidan_smile",arc_points(0.085,0.016,11),0.0075,0.0075,6),mat("b98a5c",0.5,0.2),Vector3(0,h*0.54,smile_r*0.94-0.002),"Smile")
	smile.rotation.x = -0.25
	return root

## 奶鼠: a pear-shaped yellow mouse with huge round ears (pink inside),
## a tiny smile, one paw raised in a wave, a long thin tail and two feet.
static func naishu() -> Node3D:
	var root = Node3D.new()
	root.name = "Naishu"
	var skin = mat(SKIN,0.65,0.3)
	var pink = mat("eaa98a",0.65,0.3)
	var h = 1.12
	# Pear body: wide hips, narrowing into a round head (one surface).
	var prof = []
	var rings = 44
	for i in range(rings+1):
		var t = float(i)/rings
		var y = t*h
		var r = 0.0
		if t < 0.5: r = 0.43*sin(PI*0.5*minf(1.0,t/0.12))*(1.0-0.1*pow((t-0.32)/0.32,2.0))
		else: r = lerpf(0.39,0.315,smoothstep(0.5,0.68,t))
		if t > 0.74: r = 0.315*sqrt(maxf(0.0,1.0-pow((t-0.74)/0.26,2.0)))+0.0001
		out_push(prof,[maxf(r,0.0001),y])
	prof[0] = [0.0001,0.0]
	var body = part(root,lathe("naishu_body",smooth_profile(prof),64,0.92),skin,Vector3(0,0.08,0),"Body")
	# Ears: big flat discs with a pink inner bowl, set wide on the head.
	for side in [-1.0,1.0]:
		var ear = Node3D.new()
		ear.position = Vector3(side*0.3,h*1.0+0.06,-0.03)
		ear.rotation = Vector3(-0.08,side*-0.25,side*-0.32)
		root.add_child(ear)
		var outer = part(ear,sphere(0.25),skin,Vector3.ZERO,"Ear")
		outer.scale = Vector3(1,1,0.22)
		var inner = part(ear,sphere(0.2),pink,Vector3(0,-0.005,0.035),"Ear inside")
		inner.scale = Vector3(1,1,0.12)
	# Face: pale green-rimmed eyes, a fine smile.
	var face_y = h*0.84+0.08
	var fr = 0.3
	for side in [-1.0,1.0]:
		var p = Vector3(side*0.115,face_y,0.0)
		p.z = sqrt(maxf(0.0,fr*fr-p.x*p.x))*0.92-0.005
		eye(root,p,0.052,"15110f",Vector3(side*0.35,0.05,1).normalized(),"d8e6b0")
	var smile = part(root,tube("naishu_smile",arc_points(0.075,0.02,9),0.009,0.009,6),mat("6b4a2a",0.5,0.2),Vector3(0,face_y-0.085,fr*0.93),"Smile")
	smile.rotation.x = -0.15
	# Arms hang naturally at the sides, paws just off the hips.
	for side in [-1.0,1.0]:
		var arm = Node3D.new()
		arm.name = "Arm "+("R" if side > 0 else "L")
		arm.position = Vector3(side*0.4,0.66,0.04)
		arm.rotation = Vector3(0.08,0,side*0.3)
		root.add_child(arm)
		part(arm,capsule(0.07,0.3),skin,Vector3(0,-0.13,0))
		var paw = part(arm,sphere(0.075),skin,Vector3(side*0.01,-0.29,0.01))
		paw.scale = Vector3(0.95,1.0,0.75)
	# Feet as real nodes so the actor can step with them.
	for side in [-1.0,1.0]:
		var foot = Node3D.new()
		foot.name = "Foot "+("R" if side > 0 else "L")
		foot.position = Vector3(side*0.15,0.05,0.05)
		root.add_child(foot)
		var f = part(foot,capsule(0.085,0.18),skin,Vector3(0,0.0,0.0))
		var toe = part(foot,sphere(0.09),skin,Vector3(0,-0.02,0.06))
		toe.scale = Vector3(1,0.6,1.1)
	# Tail: a long thin curve that sweeps out and up behind.
	var tail_pts = []
	for i in range(18):
		var t = float(i)/17
		tail_pts.append(Vector3(0.18+t*0.42,0.18+0.12*sin(t*PI*1.2)+t*0.06,-0.32-t*0.12))
	part(root,tube("naishu_tail",tail_pts,0.03,0.012,8),skin,Vector3.ZERO,"Tail")
	return root

## 阿白: a chibi shoebill plush. Soft blue-grey felt, a big round head with a
## little crest tuft, the famous clog beak in pale butter-grey with a tiny
## hooked tip and a stitched seam, big gentle eyes, a round belly with a
## paler bib, stubby wings and long legs on wide webbed feet.
static func abai() -> Node3D:
	var root = Node3D.new()
	root.name = "Abai"
	var felt = mat("a9b8c4",0.95,0.12)
	var felt_dark = mat("8d9daa",0.95,0.12)
	var bib = mat("c3ced6",0.95,0.1)
	var beak = mat("e8dcb6",0.7,0.25)
	var beak_line = mat("b9a57a",0.6,0.2)
	var leg = mat("6f7c86",0.85,0.15)
	# Body: a soft upright egg sitting on long legs.
	var bh = 0.78
	var body = part(root,lathe("abai_body",egg_profile(bh,0.92),56,0.9),felt,Vector3(0,0.26,0),"Body")
	var belly = part(root,sphere(0.32),bib,Vector3(0,0.56,0.2),"Bib")
	belly.scale = Vector3(1.0,1.15,0.55)
	# Head: big and round (chibi), sitting low on the body.
	var head_c = Vector3(0,1.3,0.04)
	var head = part(root,sphere(0.48),felt,head_c,"Head")
	head.scale = Vector3(1.0,0.96,0.95)
	# Crest tuft: three soft felt teardrops at the back of the head.
	for i in range(3):
		var tuft = part(root,sphere(0.07),felt_dark,head_c+Vector3((i-1)*0.07,0.4-absf(i-1)*0.03,-0.27),"Tuft")
		tuft.scale = Vector3(0.7,1.5,0.7)
		tuft.rotation = Vector3(-0.7,0,(i-1)*-0.45)
	# The clog beak, true to a real shoebill: as broad as the face, deep and
	# boat-shaped with a central keel, horn-grey with darker mottling, and a
	# sharp hooked nail at the tip. Upper mandible overhangs the lower.
	var horn = mat("cfc7ab",0.62,0.3)
	var horn_dark = mat("9c8f72",0.6,0.3)
	var bk = Node3D.new()
	bk.name = "Beak"
	bk.position = head_c+Vector3(0,-0.12,0.3)
	bk.rotation.x = 0.22
	root.add_child(bk)
	part(bk,loft("abai_upper",0.5,func(t): return 0.6*(1.0-0.5*t*t),func(t): return 0.19*(1.0-0.4*t)+0.02,func(t): return -0.02*t*t,true),horn)
	part(bk,loft("abai_lower",0.46,func(t): return 0.56*(1.0-0.5*t*t),func(t): return 0.14*(1.0-0.5*t),func(t): return -0.005,false),horn)
	# Dark gape line where the mandibles meet, following the beak's edge.
	var gape = []
	for i in range(15):
		var t = float(i)/14
		var u = absf(t*2.0-1.0)
		var z = 0.45*(1.0-u*u)
		var half = 0.6*(1.0-0.5*pow(z/0.5,2))*0.5
		gape.append(Vector3((t*2.0-1.0)*half*1.0,-0.004,z))
	part(bk,tube("abai_gape",gape,0.009,0.009,6),horn_dark)
	# Keel ridge and a few mottled freckles.
	part(bk,tube("abai_keel",[Vector3(0,0.2,0.02),Vector3(0,0.2,0.18),Vector3(0,0.16,0.34),Vector3(0,0.1,0.46)],0.02,0.012,8),horn)
	for f in [[0.12,0.15,0.16],[-0.14,0.14,0.22],[0.08,0.12,0.32],[-0.07,0.17,0.08],[0.18,0.1,0.26]]:
		var spot = part(bk,sphere(0.022),horn_dark,Vector3(f[0],f[1],f[2]))
		spot.scale = Vector3(1,0.35,1)
	# Hooked nail curling down over the tip.
	var nail = part(bk,tube("abai_nail",[Vector3(0,0.1,0.44),Vector3(0,0.09,0.51),Vector3(0,0.03,0.55),Vector3(0,-0.05,0.53)],0.04,0.014,10),horn_dark)
	# Eyes as on the real bird: small, pale yellow-grey iris with a dark pupil,
	# set high under a heavy feathered brow (the famous calm stare), softened
	# with a fine eyelid rim and a bright catch-light.
	for side in [-1.0,1.0]:
		var p = head_c+Vector3(side*0.26,0.1,0.36)
		var facing = Vector3(side*0.55,0.0,1).normalized()
		var e = eye(root,p,0.045,"e6dfae",facing,"6f7f8c")
		var pupil_dot = part(e,sphere(0.02),mat("1a1614",0.2,0.6),Vector3(0,0,0.03))
		pupil_dot.scale = Vector3(1,1,0.4)
		var brow = part(root,sphere(0.09),felt_dark,p+Vector3(side*0.01,0.06,-0.02),"Brow")
		brow.scale = Vector3(1.25,0.42,0.75)
		brow.rotation = Vector3(0.1,side*0.5,side*0.18)
	# Stubby wings folded at the sides.
	for side in [-1.0,1.0]:
		var wing = Node3D.new()
		wing.name = "Arm "+("R" if side > 0 else "L")
		wing.position = Vector3(side*0.42,0.72,-0.02)
		wing.rotation = Vector3(0.15,0,side*0.22)
		root.add_child(wing)
		var w = part(wing,sphere(0.2),felt_dark,Vector3(0,-0.14,0))
		w.scale = Vector3(0.45,1.25,0.9)
	# Short tail feathers.
	var tail = part(root,sphere(0.12),felt_dark,Vector3(0,0.42,-0.42),"Tail")
	tail.scale = Vector3(1.2,0.5,0.9)
	tail.rotation.x = 0.5
	# Long legs on wide webbed feet (Foot nodes step with the walk).
	for side in [-1.0,1.0]:
		var foot = Node3D.new()
		foot.name = "Foot "+("R" if side > 0 else "L")
		foot.position = Vector3(side*0.16,0.03,0.04)
		root.add_child(foot)
		part(foot,capsule(0.045,0.32),leg,Vector3(0,0.15,0))
		for k in [-1.0,0.0,1.0]:
			var toe = part(foot,capsule(0.03,0.2),leg,Vector3(k*0.06,0.0,0.08))
			toe.rotation = Vector3(PI*0.5,k*-0.45,0)
		var web = part(foot,sphere(0.1),leg,Vector3(0,-0.005,0.09))
		web.scale = Vector3(1.1,0.18,0.9)
	return root

## A boat-shaped hull along +z of length `length`: superellipse sections of
## width w(t), height h(t) and centre y(t); `top` keeps the upper half
## (upper mandible), else the lower half. Closed at both ends.
static func loft(key: String, length: float, w: Callable, h: Callable, y: Callable, top: bool) -> ArrayMesh:
	if meshes.has(key): return meshes[key]
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings = 24
	var sides = 28
	var grid = []
	for i in range(rings+1):
		var t = float(i)/rings
		var z = t*length
		var taper = sqrt(maxf(0.0,1.0-pow(maxf(0.0,t-0.82)/0.18,2.0)))
		var row = []
		for k in range(sides+1):
			var a = PI*float(k)/sides
			if not top: a += PI
			var c = cos(a)
			var sn = sin(a)
			var sx = signf(c)*pow(absf(c),0.55)
			var sy = signf(sn)*pow(absf(sn),0.8)
			row.append(Vector3(sx*w.call(t)*0.5*taper,y.call(t)+sy*h.call(t)*taper,z))
		grid.append(row)
	for i in range(rings):
		for k in range(sides):
			var a = grid[i][k]; var b = grid[i][k+1]; var c2 = grid[i+1][k]; var d = grid[i+1][k+1]
			if top: for v in [a,c2,b,b,c2,d]: st.add_vertex(v)
			else: for v in [a,b,c2,b,d,c2]: st.add_vertex(v)
	# Flat seam face closing the hull along the mouth line.
	for i in range(rings):
		var a = grid[i][0]; var b = grid[i][sides]; var c2 = grid[i+1][0]; var d = grid[i+1][sides]
		if top: for v in [a,b,c2,b,d,c2]: st.add_vertex(v)
		else: for v in [a,c2,b,b,c2,d]: st.add_vertex(v)
	st.generate_normals()
	var m = st.commit()
	meshes[key] = m
	return m

static func out_push(a: Array, v) -> void:
	a.append(v)

## Light smoothing so the lathe silhouette has no kinks.
static func smooth_profile(p: Array) -> Array:
	var out = p.duplicate(true)
	for pass_i in range(3):
		var next = out.duplicate(true)
		for i in range(1,out.size()-1):
			next[i][0] = (out[i-1][0]+out[i][0]*2.0+out[i+1][0])*0.25
		out = next
	return out

static func radius_at(profile: Array, y: float) -> float:
	for i in range(profile.size()-1):
		var a = profile[i]
		var b = profile[i+1]
		if y >= a[1] and y <= b[1]: return lerpf(a[0],b[0],(y-a[1])/maxf(0.0001,b[1]-a[1]))
	return 0.0

static func capsule(r: float, h: float) -> CapsuleMesh:
	var c = CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h,r*2.0)
	c.radial_segments = 20
	c.rings = 8
	return c

static func arc_points(half_w: float, depth: float, n: int) -> Array:
	var pts = []
	for i in range(n):
		var t = float(i)/(n-1)
		var x = lerpf(-half_w,half_w,t)
		pts.append(Vector3(x,-depth*sin(t*PI),0))
	return pts
