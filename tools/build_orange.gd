extends SceneTree
## Builds 橘子 (an orange tabby plush cat) from soft primitives and writes
## assets/models/guest_orange.glb. Run: godot --headless --path . -s res://tools/build_orange.gd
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

func blob(parent: Node3D, name: String, pos: Vector3, size: Vector3, material: StandardMaterial3D, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var s = SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 32
	s.rings = 16
	var n = MeshInstance3D.new()
	n.name = name
	n.mesh = s
	n.set_surface_override_material(0,material)
	s.material = material
	n.position = pos
	n.scale = size
	n.rotation = rot
	parent.add_child(n)
	return n

func cone(parent: Node3D, name: String, pos: Vector3, radius: float, height: float, material: StandardMaterial3D, rot: Vector3) -> MeshInstance3D:
	var c = CylinderMesh.new()
	c.top_radius = 0.02
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 20
	c.material = material
	var n = MeshInstance3D.new()
	n.name = name
	n.mesh = c
	n.position = pos
	n.rotation = rot
	parent.add_child(n)
	return n

func on_head(center: Vector3, radius: Vector3, yaw: float, pitch: float, inset: float = 0.0) -> Vector3:
	var d = Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	return center+d*(radius*(1.0-inset))

func run() -> void:
	var orange = mat("Orange tabby plush","f39a3d")
	var stripe = mat("Ginger stripe plush","d9702a")
	var cream = mat("Cream bib plush","fff3e0")
	var pink = mat("Rose nose","f28ca0",0.5)
	var inner = mat("Ear pink plush","f7b6bf")
	var ink = mat("Cat ink eyes","2a1c1a",0.25)
	var gleam = mat("Eye gleam","ffffff",0.2)
	var blush = mat("Peach blush","f6a48f")
	var cat = Node3D.new()
	cat.name = "Orange"
	# Body: a soft pear with a cream bib.
	blob(cat,"Body",Vector3(0,0.38,0),Vector3(0.66,0.6,0.58),orange)
	blob(cat,"Bib",Vector3(0,0.42,0.17),Vector3(0.42,0.44,0.3),cream)
	for side in [-1,1]:
		blob(cat,"Foot",Vector3(0.17*side,0.08,0.12),Vector3(0.2,0.14,0.27),orange)
		blob(cat,"Arm",Vector3(0.27*side,0.42,0.16),Vector3(0.15,0.27,0.16),orange,Vector3(0.35,0,-0.25*side))
		blob(cat,"Paw",Vector3(0.25*side,0.3,0.25),Vector3(0.14,0.11,0.13),orange)
		blob(cat,"Side stripe",Vector3(0.3*side,0.46,-0.04),Vector3(0.06,0.24,0.2),stripe,Vector3(0,0,0.25*side))
	# Head.
	var hc = Vector3(0,0.98,0.02)
	var hr = Vector3(0.46,0.4,0.42)
	blob(cat,"Head",hc,hr*2,orange)
	blob(cat,"Muzzle",hc+Vector3(0,-0.12,0.31),Vector3(0.34,0.2,0.18),cream)
	blob(cat,"Chin",hc+Vector3(0,-0.2,0.27),Vector3(0.2,0.1,0.12),cream)
	blob(cat,"Nose",hc+Vector3(0,-0.06,0.41),Vector3(0.07,0.045,0.04),pink)
	for side in [-1,1]:
		var eye = on_head(hc,hr,0.34*side,0.02,0.1)
		blob(cat,"Eye",eye,Vector3(0.12,0.15,0.06),ink,Vector3(0,0.34*side,0))
		blob(cat,"Gleam",eye+Vector3(0.025*side,0.035,0.035),Vector3(0.045,0.05,0.02),gleam)
		blob(cat,"Gleam small",eye+Vector3(-0.02*side,-0.03,0.035),Vector3(0.02,0.022,0.012),gleam)
		blob(cat,"Blush",on_head(hc,hr,0.62*side,-0.22,0.08),Vector3(0.11,0.06,0.05),blush,Vector3(0,0.6*side,0))
		var ear = cone(cat,"Ear",hc+Vector3(0.26*side,0.31,-0.02),0.15,0.27,orange,Vector3(-0.1,0,-0.42*side))
		cone(cat,"Ear inner",hc+Vector3(0.255*side,0.3,0.035),0.09,0.18,inner,Vector3(-0.1,0,-0.42*side))
		blob(cat,"Mouth",hc+Vector3(0.035*side,-0.135,0.398),Vector3(0.05,0.012,0.012),ink,Vector3(0,0,0.5*side))
		blob(cat,"Cheek stripe",on_head(hc,hr,1.05*side,-0.05,0.02),Vector3(0.03,0.04,0.14),stripe,Vector3(0,0.9*side,0.2*side))
	for i in range(3):
		var yaw = (i-1)*0.24
		blob(cat,"Brow stripe",on_head(hc,hr,yaw,0.72,0.03),Vector3(0.05,0.03,0.17),stripe,Vector3(-0.75,yaw,0))
	# Curled tail with darker rings.
	var prev = Vector3(0,0.24,-0.28)
	for i in range(9):
		var k = float(i)/8.0
		var p = Vector3(0.18*sin(k*2.6),0.24+k*0.55,-0.3-0.22*sin(k*PI*0.9))
		var r = lerpf(0.1,0.075,k)
		blob(cat,"Tail",p,Vector3.ONE*r*2.0,stripe if i in [2,4,6] else orange)
		prev = p
	blob(cat,"Tail tip",prev+Vector3(0.02,0.06,0),Vector3.ONE*0.15,orange)
	root.add_child(cat)
	var doc = GLTFDocument.new()
	var state = GLTFState.new()
	var err = doc.append_from_scene(cat,state)
	if err == OK: err = doc.write_to_filesystem(state,"res://assets/models/guest_orange.glb")
	print("ORANGE BUILD: ",error_string(err))
	quit()
