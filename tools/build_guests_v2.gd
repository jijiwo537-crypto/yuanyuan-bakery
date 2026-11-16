extends SceneTree
## Builds the plush guests from soft primitives and writes GLB files:
##   guest_anthony.glb  安東尼 – grey elephant plush, floppy ears, long trunk
##   guest_mimi.glb     咪咪熊 – dark chocolate teddy bear with a satin bow
##   guest_riceball.glb 飯糰   – chubby onigiri-shaped long-tailed tit
##   guest_laide.glb    萊得   – round, droopy-eyed, grumpy frog
## Each has separate "Foot" nodes so the game can make them walk on two feet.
## Run: godot --headless --path . -s res://tools/build_guests_v2.gd
var mats = {}

func _initialize() -> void: call_deferred("run")

func mat(name: String, hex: String, rough: float = 0.85) -> StandardMaterial3D:
	if mats.has(name): return mats[name]
	var m = StandardMaterial3D.new()
	m.resource_name = name
	m.albedo_color = Color(hex)
	m.roughness = rough
	mats[name] = m
	return m

func blob(parent: Node3D, name: String, pos: Vector3, size: Vector3, m: StandardMaterial3D, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var s = SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 32
	s.rings = 16
	s.material = m
	var n = MeshInstance3D.new()
	n.name = name
	n.mesh = s
	n.position = pos
	n.scale = size
	n.rotation = rot
	parent.add_child(n)
	return n

func prism(parent: Node3D, name: String, pts: Array, depth: float, pos: Vector3, m: StandardMaterial3D, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var front = []
	var back = []
	for p in pts:
		front.append(Vector3(p.x,p.y,depth*0.5))
		back.append(Vector3(p.x,p.y,-depth*0.5))
	for i in range(1,pts.size()-1):
		st.add_vertex(front[0]); st.add_vertex(front[i]); st.add_vertex(front[i+1])
		st.add_vertex(back[0]); st.add_vertex(back[i+1]); st.add_vertex(back[i])
	for i in range(pts.size()):
		var j = (i+1)%pts.size()
		st.add_vertex(front[i]); st.add_vertex(back[i]); st.add_vertex(front[j])
		st.add_vertex(front[j]); st.add_vertex(back[i]); st.add_vertex(back[j])
	st.generate_normals()
	var n = MeshInstance3D.new()
	n.name = name
	n.mesh = st.commit()
	n.mesh.surface_set_material(0,m)
	n.position = pos
	n.rotation = rot
	parent.add_child(n)
	return n

func eyes(root: Node3D, center: Vector3, spread: float, size: float, forward: float) -> void:
	var ink = mat("Bead eyes","1f1715",0.2)
	var gleam = mat("Eye gleam","ffffff",0.2)
	for side in [-1,1]:
		var e = blob(root,"Eye",center+Vector3(spread*side,0,forward),Vector3(size,size*1.15,size*0.6),ink)
		blob(root,"Gleam",e.position+Vector3(size*0.18*side,size*0.25,size*0.28),Vector3.ONE*size*0.12,gleam)

func save(root: Node3D, path: String) -> void:
	self.root.add_child(root)
	var doc = GLTFDocument.new()
	var state = GLTFState.new()
	var err = doc.append_from_scene(root,state)
	if err == OK: err = doc.write_to_filesystem(state,path)
	print("BUILT ",path," ",error_string(err))

# Smooth loft through measured horizontal sections (height, centre depth, half width, half depth).
func loft(parent: Node3D, label: String, sections: Array, material: Material) -> void:
	var rings = []
	for i in range(sections.size()-1):
		var a: Vector4 = sections[maxi(i-1,0)]
		var b: Vector4 = sections[i]
		var c: Vector4 = sections[i+1]
		var d: Vector4 = sections[mini(i+2,sections.size()-1)]
		for step in range(4):
			var t = step/4.0
			rings.append((2*b+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t*t*t)*0.5)
	rings.append(sections.back())
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(rings.size()):
		var section: Vector4 = rings[j]
		for k in range(48):
			var angle = TAU*k/48.0
			st.add_vertex(Vector3(section.z*cos(angle),section.x,section.y+section.w*sin(angle)))
			if j > 0:
				var n = j*48+k
				var m = j*48+(k+1)%48
				for index in [n-48,m-48,n,m-48,m,n]: st.add_index(index)
	st.generate_normals()
	var part = MeshInstance3D.new()
	part.name = label
	part.mesh = st.commit()
	part.material_override = material
	parent.add_child(part)

func anthony() -> Node3D:
	var grey = mat("Warm grey velour","a49f98")
	var fold = mat("Ear lining","948f88")
	var r = Node3D.new()
	r.name = "Anthony"
	blob(r,"Body",Vector3(0,0.48,-0.06),Vector3(0.8,0.88,0.73),grey)
	blob(r,"Head",Vector3(0,1.02,0.06),Vector3(0.73,0.76,0.66),grey)
	eyes(r,Vector3(0,1.10,0.348),0.183,0.067,0.0)
	for side in [-1,1]:
		var foot = blob(r,"Foot",Vector3(0.32*side,0.17,0.14),Vector3(0.32,0.34,0.52),grey,Vector3(-0.25,0.35*side,0))
		blob(foot,"Pad",Vector3(0,0,0.43),Vector3(0.77,0.77,0.18),fold)
		blob(r,"Foreleg",Vector3(0.208*side,0.40,0.29),Vector3(0.24,0.67,0.26),grey,Vector3(-0.32,0,-0.12*side))
		var ear = blob(r,"Folded ear",Vector3(0.40*side,1,0.015),Vector3(0.40,0.65,0.21),grey,Vector3(0.12,0.38*side,0.20*side))
		blob(ear,"Inset fold",Vector3(0.04*side,0.12,0.32),Vector3(0.77,0.65,0.30),fold)
		blob(ear,"Rolled hem",Vector3(0.03*side,0.28,0.36),Vector3(0.89,0.20,0.37),grey,Vector3(0,0,-0.34*side))
		var tusk = Node3D.new()
		r.add_child(tusk)
		tusk.position = Vector3(0.105*side,0.87,0.32)
		tusk.rotation.z = -side*1.10
		loft(tusk,"Ivory", [Vector4(0,0,0.045,0.045),Vector4(0.11,0.05,0.049,0.048),Vector4(0.20,0.078,0.030,0.028),Vector4(0.255,0.08,0.001,0.001)],mat("Ivory plush","ede8dd"))
	var sections = []
	for i in range(33):
		var t = i/32.0
		var radius = (0.082+0.047*t)*(1+0.045*cos(t*TAU*6))
		if i == 0: radius = 0.002
		sections.append(Vector4(0.20+0.90*t,0.47-0.16*t*t+0.043*sin(PI*t),radius,radius*0.92))
	loft(r,"Pleated trunk",sections,grey)
	return r

# Seeded velvet pile follows each sewn panel, including moving paws.
func add_teddy_pile(panel: MeshInstance3D, rng: RandomNumberGenerator, count: int, fur: Material) -> void:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(count):
		var y = rng.randf_range(-1,1)
		var a = rng.randf()*TAU
		var ring = sqrt(1-y*y)
		var n = Vector3(ring*cos(a),y,ring*sin(a))
		var tangent = n.cross(Vector3.UP).normalized()
		var centre = n*0.498
		var width = rng.randf_range(0.005,0.010)
		for point in [centre-tangent*width, centre+n*rng.randf_range(0.012,0.024)+Vector3.DOWN*0.009, centre+tangent*width]:
			st.set_normal(n)
			st.add_vertex(point)
	var fuzz = MeshInstance3D.new()
	fuzz.name = "Velvet pile"
	fuzz.mesh = st.commit()
	fuzz.mesh.surface_set_material(0,fur)
	panel.add_child(fuzz)

func mimi() -> Node3D:
	# A classic, slightly dark teddy bear: chocolate mohair, jointed limbs with
	# suede paw pads, a short sewn snout, stitched nose and a satin neck bow.
	var fur = mat("Chocolate teddy mohair","5b3a27")
	var suede = mat("Teddy suede pads","b48a62")
	var snout = mat("Teddy snout plush","8a6243")
	var nose = mat("Teddy stitched nose","1d1410",0.35)
	var bow = mat("Teddy satin bow","9e2f3c",0.4)
	var seam = mat("Teddy seam thread","3c2619",0.6)
	var r = Node3D.new(); r.name = "Mimi"
	blob(r,"Body",Vector3(0,0.42,-0.01),Vector3(0.66,0.8,0.56),fur)
	blob(r,"Tummy",Vector3(0,0.38,0.2),Vector3(0.36,0.4,0.2),snout)
	for side in [-1,1]:
		var foot = blob(r,"Foot",Vector3(0.19*side,0.1,0.07),Vector3(0.27,0.24,0.38),fur)
		blob(foot,"Pad",Vector3(0,0,0.42),Vector3(0.68,0.64,0.18),suede)
		var arm = blob(r,"Arm",Vector3(0.33*side,0.5,0.1),Vector3(0.2,0.46,0.22),fur,Vector3(0.35,0,-0.38*side))
		blob(arm,"Paw pad",Vector3(0,-0.36,0.3),Vector3(0.62,0.3,0.25),suede)
		blob(r,"Shoulder joint",Vector3(0.27*side,0.66,0.0),Vector3.ONE*0.05,seam)
	var hc = Vector3(0,1.0,0.03)
	blob(r,"Head",hc,Vector3(0.78,0.7,0.7),fur)
	blob(r,"Cheek",hc+Vector3(0,-0.08,0.12),Vector3(0.66,0.48,0.5),fur)
	blob(r,"Snout",hc+Vector3(0,-0.13,0.32),Vector3(0.32,0.24,0.24),snout)
	blob(r,"Nose",hc+Vector3(0,-0.075,0.44),Vector3(0.12,0.075,0.06),nose)
	blob(r,"Nose stitch",hc+Vector3(0,-0.14,0.435),Vector3(0.012,0.07,0.012),nose)
	for side in [-1,1]:
		blob(r,"Ear",hc+Vector3(0.29*side,0.28,-0.04),Vector3(0.27,0.26,0.13),fur)
		blob(r,"Ear inner",hc+Vector3(0.29*side,0.27,0.015),Vector3(0.15,0.14,0.05),suede)
		blob(r,"Mouth",hc+Vector3(0.035*side,-0.18,0.41),Vector3(0.05,0.012,0.012),nose,Vector3(0,0,0.55*side))
	eyes(r,hc+Vector3(0,0.02,0.32),0.145,0.06,0.0)
	# Centre head seam, like a sewn teddy.
	for k in range(7):
		var a = -0.2+k*0.14
		blob(r,"Head seam",hc+Vector3(0,0.36*cos(a)-0.02,0.36*sin(a)-0.02),Vector3(0.012,0.012,0.05),seam,Vector3(-a,0,0))
	# Satin bow at the neck.
	blob(r,"Neck ribbon",Vector3(0,0.74,0.02),Vector3(0.6,0.07,0.52),bow)
	blob(r,"Bow",Vector3(0.1,0.76,0.29),Vector3(0.16,0.11,0.07),bow,Vector3(0,0,0.45))
	blob(r,"Bow",Vector3(-0.1,0.76,0.29),Vector3(0.16,0.11,0.07),bow,Vector3(0,0,-0.45))
	blob(r,"Bow knot",Vector3(0,0.755,0.31),Vector3.ONE*0.065,bow)
	for side in [-1,1]: blob(r,"Bow tail",Vector3(0.05*side,0.67,0.3),Vector3(0.05,0.13,0.03),bow,Vector3(0,0,0.25*side))
	blob(r,"Tail",Vector3(0,0.28,-0.3),Vector3.ONE*0.1,fur)
	var rng = RandomNumberGenerator.new()
	rng.seed = 1971
	var pile = mat("Chocolate teddy pile","6e4730")
	pile.cull_mode = BaseMaterial3D.CULL_DISABLED
	for panel in r.get_children():
		if panel.mesh.material == fur:
			add_teddy_pile(panel,rng,roundi(6200*panel.scale.x*panel.scale.y),pile)
	return r

func riceball() -> Node3D:
	var white = mat("Snow feather","fbfaf6")
	var black = mat("Graphite flight feathers","2a2626")
	var rose = mat("Rose scapulars","d9a59c")
	var beak = mat("Tiny slate beak","2f2b2b",0.3)
	var foot = mat("Twig feet","4a3a33",0.5)
	var r = Node3D.new(); r.name = "Riceball"
	# Onigiri silhouette: a wide round base rising to a softer, narrower top.
	blob(r,"Body",Vector3(0,0.52,0),Vector3(1.02,0.86,0.9),white)
	blob(r,"Crown",Vector3(0,0.9,0.0),Vector3(0.72,0.6,0.7),white)
	blob(r,"Cap",Vector3(0,1.12,-0.02),Vector3(0.42,0.32,0.44),white)
	# Long-tailed tit markings: dark brow bands, dark back, rosy shoulders.
	for side in [-1,1]:
		blob(r,"Brow band",Vector3(0.26*side,0.98,-0.06),Vector3(0.1,0.12,0.5),black,Vector3(0.3,0.25*side,0))
		blob(r,"Wing",Vector3(0.42*side,0.56,-0.12),Vector3(0.16,0.44,0.56),black,Vector3(0.1,0,0.18*side))
		blob(r,"Shoulder",Vector3(0.4*side,0.72,-0.08),Vector3(0.14,0.2,0.32),rose,Vector3(0.1,0,0.18*side))
		var f = Node3D.new(); f.name = "Foot"; f.position = Vector3(0.14*side,0.06,0.12); r.add_child(f)
		blob(f,"Toe",Vector3.ZERO,Vector3(0.1,0.04,0.14),foot)
	blob(r,"Back",Vector3(0,0.82,-0.32),Vector3(0.5,0.42,0.22),black)
	for k in range(4):
		blob(r,"Tail",Vector3(0,0.42-k*0.03,-0.48-k*0.18),Vector3(0.12,0.06,0.28),black,Vector3(-0.15,0,0))
	blob(r,"Tail edge",Vector3(0,0.36,-0.9),Vector3(0.14,0.04,0.3),white,Vector3(-0.15,0,0))
	eyes(r,Vector3(0,0.9,0.36),0.13,0.06,0.0)
	# Flat inverted-triangle beak.
	prism(r,"Beak",[Vector2(-0.067,0.045),Vector2(0.067,0.045),Vector2(0,-0.058)],0.005,Vector3(0,0.8,0.455),mat("Black beak","171716",0.85))
	return r

func laide() -> Node3D:
	var green = mat("Moss plush","92b75d")
	var ink = mat("Charcoal embroidery","29271e")
	var r = Node3D.new()
	r.name = "Laide"
	loft(r,"Pear shaped plush",[Vector4(0.034,-0.02,0.01,0.01),Vector4(0.06,-0.025,0.33,0.31),Vector4(0.17,-0.04,0.45,0.405),Vector4(0.40,-0.048,0.49,0.45),Vector4(0.63,-0.018,0.45,0.412),Vector4(0.81,0.015,0.375,0.34),Vector4(0.98,0.033,0.245,0.24),Vector4(1.045,0.035,0.115,0.12),Vector4(1.06,0.035,0.001,0.001)],green)
	for side in [-1,1]:
		blob(r,"Brow",Vector3(0.164*side,0.835,0.272),Vector3(0.19,0.145,0.15),green)
		blob(r,"Eye",Vector3(0.162*side,0.839,0.337),Vector3(0.054,0.057,0.038),ink)
		blob(r,"Nostril",Vector3(0.043*side,0.791,0.369),Vector3(0.018,0.025,0.018),ink)
		blob(r,"Arm",Vector3(0.442*side,0.462,0.134),Vector3(0.158,0.29,0.184),green,Vector3(-0.54,0,0.33*side))
		var foot = blob(r,"Foot",Vector3(0.337*side,0.131,0.287),Vector3(0.235,0.22,0.34),green,Vector3(-0.25,0.33*side,0))
		for toe in range(-1,2):
			blob(foot,"Toe",Vector3(toe*0.265,0.16,0.32),Vector3(0.39,0.66,0.39),green)
	var previous = Vector3.ZERO
	for i in range(25):
		var u = (i-12)/12.0
		var point = Vector3(0.263*u,0.716-0.077*u*u,0.389-0.085*u*u)
		if i > 0:
			var stitch = blob(r,"Mouth stitch",(point+previous)*0.5,Vector3(0.014,0.014,point.distance_to(previous)+0.009),ink)
			stitch.rotation.y = atan2(point.x-previous.x,point.z-previous.z)
			stitch.rotation.x = -asin((point-previous).normalized().y)
		previous = point
	return r

func run() -> void:
	if OS.get_cmdline_user_args().has("riceball-only"):
		save(riceball(),"res://assets/models/guest_riceball.glb")
		quit()
		return
	if OS.get_cmdline_user_args().has("mimi-only"):
		save(mimi(),"res://assets/models/guest_mimi.glb")
		quit()
		return
	save(anthony(),"res://assets/models/guest_anthony.glb")
	save(laide(),"res://assets/models/guest_laide.glb")
	if not OS.get_cmdline_user_args().has("reference-pair"): save(mimi(),"res://assets/models/guest_mimi.glb")
	quit()
