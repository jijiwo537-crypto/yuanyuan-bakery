extends SceneTree
## Builds the plush guests from soft primitives and writes GLB files:
##   guest_anthony.glb  安東尼 – grey elephant plush, floppy ears, long trunk
##   guest_mimi.glb     咪咪熊 – caramel bear with a pink bow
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
		blob(root,"Gleam",e.position+Vector3(size*0.18*side,size*0.25,size*0.28),Vector3.ONE*size*0.32,gleam)

func save(root: Node3D, path: String) -> void:
	self.root.add_child(root)
	var doc = GLTFDocument.new()
	var state = GLTFState.new()
	var err = doc.append_from_scene(root,state)
	if err == OK: err = doc.write_to_filesystem(state,path)
	print("BUILT ",path," ",error_string(err))

func anthony() -> Node3D:
	var grey = mat("Elephant grey plush","9aa1a8")
	var inner = mat("Elephant inner ear plush","c9bcc0")
	var pale = mat("Elephant pale plush","b9c0c6")
	var r = Node3D.new(); r.name = "Anthony"
	blob(r,"Body",Vector3(0,0.42,0),Vector3(0.7,0.66,0.62),grey)
	blob(r,"Belly",Vector3(0,0.42,0.16),Vector3(0.48,0.48,0.32),pale)
	for side in [-1,1]:
		blob(r,"Foot",Vector3(0.18*side,0.1,0.06),Vector3(0.24,0.2,0.28),grey)
		blob(r,"Sole",Vector3(0.18*side,0.06,0.18),Vector3(0.17,0.08,0.06),pale)
		blob(r,"Arm",Vector3(0.32*side,0.46,0.14),Vector3(0.17,0.3,0.18),grey,Vector3(0.3,0,-0.3*side))
	var hc = Vector3(0,1.0,0.06)
	blob(r,"Head",hc,Vector3(0.82,0.74,0.74),grey)
	for side in [-1,1]:
		# Big, flat, floppy ears hanging a little back.
		blob(r,"Ear",hc+Vector3(0.44*side,-0.04,-0.06),Vector3(0.12,0.62,0.54),grey,Vector3(0,0.35*side,0.18*side))
		blob(r,"Ear inner",hc+Vector3(0.425*side,-0.04,0.0),Vector3(0.06,0.48,0.4),inner,Vector3(0,0.35*side,0.18*side))
	eyes(r,hc+Vector3(0,0.06,0.34),0.17,0.075,0.0)
	# Long trunk: starts mid-face, hangs down and curls forward at the tip.
	var prev = hc+Vector3(0,-0.06,0.36)
	for i in range(8):
		var k = float(i)/7.0
		var p = hc+Vector3(0,-0.08-k*0.52,0.38+0.06*sin(k*PI*1.2)+k*k*0.14)
		blob(r,"Trunk",p,Vector3.ONE*lerpf(0.22,0.12,k),grey)
		prev = p
	blob(r,"Trunk tip",prev+Vector3(0,-0.02,0.05),Vector3(0.13,0.1,0.08),pale)
	blob(r,"Tail",Vector3(0,0.38,-0.32),Vector3(0.06,0.14,0.06),grey,Vector3(0.7,0,0))
	return r

func mimi() -> Node3D:
	var fur = mat("Caramel bear plush","c98f5c")
	var cream = mat("Bear cream plush","f4e2c6")
	var nose = mat("Bear nose","3a2620",0.3)
	var bow = mat("Ribbon pink","f590a0",0.5)
	var blush = mat("Bear blush","f4a08f")
	var r = Node3D.new(); r.name = "Mimi"
	blob(r,"Body",Vector3(0,0.4,0),Vector3(0.66,0.64,0.58),fur)
	blob(r,"Belly",Vector3(0,0.4,0.17),Vector3(0.42,0.44,0.3),cream)
	for side in [-1,1]:
		blob(r,"Foot",Vector3(0.18*side,0.09,0.08),Vector3(0.22,0.18,0.28),fur)
		blob(r,"Pad",Vector3(0.18*side,0.08,0.21),Vector3(0.14,0.12,0.04),cream)
		blob(r,"Arm",Vector3(0.3*side,0.46,0.14),Vector3(0.16,0.28,0.17),fur,Vector3(0.3,0,-0.3*side))
	var hc = Vector3(0,0.98,0.03)
	blob(r,"Head",hc,Vector3(0.8,0.72,0.72),fur)
	blob(r,"Muzzle",hc+Vector3(0,-0.12,0.3),Vector3(0.32,0.24,0.2),cream)
	blob(r,"Nose",hc+Vector3(0,-0.06,0.4),Vector3(0.1,0.07,0.06),nose)
	for side in [-1,1]:
		blob(r,"Ear",hc+Vector3(0.28*side,0.3,-0.02),Vector3(0.24,0.24,0.12),fur)
		blob(r,"Ear inner",hc+Vector3(0.28*side,0.29,0.04),Vector3(0.14,0.14,0.05),cream)
		blob(r,"Blush",hc+Vector3(0.24*side,-0.12,0.28),Vector3(0.1,0.06,0.04),blush,Vector3(0,0.5*side,0))
		blob(r,"Mouth",hc+Vector3(0.03*side,-0.16,0.395),Vector3(0.05,0.012,0.012),nose,Vector3(0,0,0.5*side))
	eyes(r,hc+Vector3(0,0.03,0.33),0.14,0.065,0.0)
	blob(r,"Bow",hc+Vector3(0.34,0.36,0.02),Vector3(0.14,0.1,0.08),bow,Vector3(0,0,0.5))
	blob(r,"Bow",hc+Vector3(0.22,0.4,0.02),Vector3(0.14,0.1,0.08),bow,Vector3(0,0,-0.5))
	blob(r,"Bow knot",hc+Vector3(0.28,0.38,0.04),Vector3.ONE*0.06,bow)
	blob(r,"Tail",Vector3(0,0.3,-0.3),Vector3.ONE*0.1,fur)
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
	prism(r,"Beak",[Vector2(-0.06,0.03),Vector2(0.06,0.03),Vector2(0,-0.06)],0.03,Vector3(0,0.8,0.44),beak)
	return r

func laide() -> Node3D:
	var green = mat("Leaf green skin","7fae4f")
	var olive = mat("Frog olive folds","6a9443")
	var belly = mat("Soft green lower lip","d9e7a8")
	var ink = mat("Frog dark eyes and mouth","1f1a17",0.3)
	var lid = mat("Sleepy lids","74a249")
	var r = Node3D.new(); r.name = "Laide"
	# Round dumpling body with the head merged in, the classic plush frog lump.
	blob(r,"Body",Vector3(0,0.5,0),Vector3(1.0,0.88,0.82),green)
	blob(r,"Belly",Vector3(0,0.42,0.24),Vector3(0.64,0.52,0.34),belly)
	for side in [-1,1]:
		var e = blob(r,"Eye bump",Vector3(0.24*side,0.96,0.12),Vector3(0.3,0.28,0.28),green)
		blob(r,"Eye",e.position+Vector3(0,0.0,0.12),Vector3(0.11,0.12,0.06),ink)
		# Droopy lids give the lonely, unimpressed look.
		blob(r,"Lid",e.position+Vector3(0,0.05,0.1),Vector3(0.2,0.1,0.12),lid,Vector3(0.3,0,-0.12*side))
		blob(r,"Arm",Vector3(0.34*side,0.4,0.24),Vector3(0.16,0.28,0.16),green,Vector3(0.6,0,-0.25*side))
		blob(r,"Fingers",Vector3(0.3*side,0.24,0.34),Vector3(0.16,0.07,0.12),olive)
		var f = Node3D.new(); f.name = "Foot"; f.position = Vector3(0.22*side,0.07,0.12); r.add_child(f)
		blob(f,"Flipper",Vector3.ZERO,Vector3(0.3,0.08,0.34),olive)
	# A wide, downturned mouth.
	var pts = []
	for i in range(13):
		var a = float(i)/12.0
		pts.append(Vector3(lerpf(-0.24,0.24,a),0.72-0.05*sin(a*PI)+0.0,0.39+0.03*sin(a*PI)))
	for i in range(pts.size()-1):
		var seg = blob(r,"Mouth",(pts[i]+pts[i+1])*0.5,Vector3(0.05,0.018,0.018),ink)
		seg.look_at_from_position(seg.position,pts[i+1],Vector3.UP)
		seg.scale = Vector3(0.018,0.018,0.05)
	return r

func run() -> void:
	save(anthony(),"res://assets/models/guest_anthony.glb")
	save(mimi(),"res://assets/models/guest_mimi.glb")
	save(riceball(),"res://assets/models/guest_riceball.glb")
	save(laide(),"res://assets/models/guest_laide.glb")
	quit()
