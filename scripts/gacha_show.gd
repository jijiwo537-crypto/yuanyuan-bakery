class_name GachaShow
extends Control
## Full-screen capsule theatre for the MENU capsule machine.
##
## The prize (a dish for the menu) is decided and saved before the show. The
## show: a coin rolls into the slot, the crank turns in three heavy ratchet
## clicks while the capsules swirl inside the glass, a capsule tumbles out of
## the chute and bounces to the front. It always lands WHITE; each tap can
## charge it up a tier (blue, purple, gold, starry night) with light pillars,
## energy rings and rising chords. Rainbow gets the full "確定" blackout.
## Opening pops the halves away and the dish rises out on a beam of light.
##
## The backdrop is one full-bleed shader rect (see gacha_backdrop.gdshader),
## so the machine's glow can never be clipped at the screen edges.
signal finished
signal tier_changed(tier: int)

const TIER_COLORS = [Color("f4f1ea"),Color("5fb4ff"),Color("b26bff"),Color("ffc93c"),Color("6f7dff")]
const TIER_WORDS = ["WHITE","BLUE","PURPLE","GOLD","STARRY NIGHT"]
const TIER_NAMES = ["日常","珍藏","夢幻","傳說","星夜"]
const CAP_COLORS = ["5fb4ff","b26bff","ffc93c","f590a0","7ccfaf","ffffff","ff9f6b"]

var main: Node
var world: BakeryWorld
var feedback: BakeryFeedback
var vp: SubViewport
var view: TextureRect
var stage: Node3D
var cam: Camera3D
var machine: Node3D
var crank: Node3D
var dome_caps: Array = []
var cap_rest: Array = []
var bulbs: Array = []
var capsule: Node3D
var cap_mat: ShaderMaterial
var cap_halves: Array = []
var coin: Node3D
var prize: Node3D
var prize_beam: MeshInstance3D
var spot: OmniLight3D
var backdrop: ColorRect
var back_mat: ShaderMaterial
var overlay: Control
var item: Dictionary = {}
var preview = false
var final_tier = 0
var tier = 0
var taps_left = 3
## One star under the capsule per tap; each keeps the colour of the tier the
## capsule reached with that tap, so every tap visibly moves one step on.
var tap_tiers: Array = []
var tap_pop = 0.0
var phase = "idle"
var t = 0.0
var pt = 0.0
var idle_tap = 0.0
var shake = 0.0
var flash = 0.0
var flash_col = Color.WHITE
var banner = ""
var banner_sub = ""
var banner_t = 0.0
var banner_tier = 0
var blackout = 0.0
var bolts: Array = []
var rings2d: Array = []
var motion = true
var stir = 0.0
var pillar = 0.0
var charge = 0.0
var cam_pos = Vector3(0,1.9,10.2)
var cam_look = Vector3(0,1.62,0)
var cam_goal_pos = Vector3(0,1.9,10.2)
var cam_goal_look = Vector3(0,1.62,0)
var ticks_done = 0
const CHUTE = Vector3(0,1.07,0)
const LAND = Vector3(0,1.0,2.3)

func setup(owner_main: Node, w: BakeryWorld, fb: BakeryFeedback, moving: bool) -> void:
	main = owner_main
	world = w
	feedback = fb
	motion = moving
	size = Vector2(1600,900)
	mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop = ColorRect.new()
	backdrop.size = Vector2(3200,1800)
	backdrop.position = Vector2(-800,-450)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back_mat = ShaderMaterial.new()
	back_mat.shader = preload("res://shaders/gacha_backdrop.gdshader")
	back_mat.set_shader_parameter("aspect",3200.0/1800.0)
	back_mat.set_shader_parameter("deep",Color("0b1c26"))
	back_mat.set_shader_parameter("mid",Color("1d3d47"))
	# Centre of the machine's dome, in the backdrop's UV space.
	back_mat.set_shader_parameter("center",Vector2(0.5,(450.0+330.0)/1800.0))
	backdrop.material = back_mat
	add_child(backdrop)
	build_stage()
	view = TextureRect.new()
	view.texture = vp.get_texture()
	# The 3D view fills this stage exactly (fixed offsets used to push the
	# picture off centre on some screens).
	# The texture is rendered larger than the stage; without ignoring its
	# size the rect grew to the texture and pushed the picture down-right.
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.position = Vector2.ZERO
	view.size = Vector2(1600,900)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view)
	overlay = Control.new()
	overlay.size = Vector2(1600,900)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(draw_overlay)
	add_child(overlay)

# ------------------------------------------------------------------ building
func toon(hex: String, gold: float = 0.0, glow: float = 0.0) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = preload("res://shaders/gacha_toon.gdshader")
	m.set_shader_parameter("pigment",Color(hex))
	m.set_shader_parameter("gold",gold)
	m.set_shader_parameter("glow",glow)
	return m

func mesh(parent: Node3D, m: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var n = MeshInstance3D.new()
	n.mesh = m
	n.position = pos
	n.material_override = mat
	parent.add_child(n)
	return n

func sphere(r: float, hemi: bool = false, seg: int = 32) -> SphereMesh:
	var s = SphereMesh.new()
	s.radius = r
	s.height = r*(1.0 if hemi else 2.0)
	s.is_hemisphere = hemi
	s.radial_segments = seg
	s.rings = seg/2
	return s

func cyl(top: float, bottom: float, h: float, seg: int = 48) -> CylinderMesh:
	var c = CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	return c

func torus(inner: float, outer: float) -> TorusMesh:
	var m = TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 48
	m.ring_segments = 12
	return m

## A rounded-rectangle block with bevelled top and bottom edges: the soft,
## moulded-plastic look of a real capsule machine. Height runs along Y.
func rounded_block(w: float, h: float, d: float, r: float, bevel: float) -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var levels = [[0.0,bevel],[bevel*0.3,bevel*0.35],[bevel,0.0],[h-bevel,0.0],[h-bevel*0.3,bevel*0.35],[h,bevel]]
	var per = 8
	var rings: Array = []
	for lv in levels:
		var inset: float = lv[1]
		var rr = maxf(0.005,r-inset)
		var hw = w*0.5-inset
		var hd = d*0.5-inset
		var ring = []
		for corner in range(4):
			var cx = (hw-rr)*(1 if corner in [0,3] else -1)
			var cz = (hd-rr)*(1 if corner in [0,1] else -1)
			for k in range(per+1):
				var a = corner*PI*0.5+PI*0.5*k/per
				ring.append(Vector3(cx+cos(a)*rr,lv[0],cz+sin(a)*rr))
		rings.append(ring)
	st.set_smooth_group(0)
	for j in range(rings.size()-1):
		var a: Array = rings[j]
		var b: Array = rings[j+1]
		for i in range(a.size()):
			var i2 = (i+1)%a.size()
			for v in [a[i],a[i2],b[i],a[i2],b[i2],b[i]]: st.add_vertex(v)
	st.set_smooth_group(-1)
	for cap in [[rings[0],false],[rings.back(),true]]:
		var ring: Array = cap[0]
		var c = Vector3(0,ring[0].y,0)
		for i in range(ring.size()):
			var i2 = (i+1)%ring.size()
			if cap[1]:
				for v in [c,ring[i2],ring[i]]: st.add_vertex(v)
			else:
				for v in [c,ring[i],ring[i2]]: st.add_vertex(v)
	st.generate_normals()
	return st.commit()

func build_stage() -> void:
	vp = SubViewport.new()
	# Render at the screen's real pixel density so outlines stay crisp.
	var density = clampf(float(DisplayServer.window_get_size().y)/900.0,1.0,1.5)
	vp.size = Vector2i(Vector2(1600,900)*density)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	stage = Node3D.new()
	vp.add_child(stage)
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0,0,0,0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("fff1da")
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.glow_enabled = true
	e.glow_intensity = 0.9
	e.glow_bloom = 0.08
	e.glow_hdr_threshold = 0.95
	env.environment = e
	stage.add_child(env)
	var key = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35,-25,0)
	stage.add_child(key)
	spot = OmniLight3D.new()
	spot.position = Vector3(0,1.6,3.4)
	spot.omni_range = 5
	spot.light_energy = 0.0
	stage.add_child(spot)
	cam = Camera3D.new()
	cam.fov = 34
	cam.position = cam_pos
	stage.add_child(cam)
	cam.look_at(cam_look)
	BakeryWorld.InkCamera.install(cam,false,1.6*clampf(float(DisplayServer.window_get_size().y)/900.0,1.0,1.5))
	machine = Node3D.new()
	stage.add_child(machine)
	build_machine()
	build_capsule()
	build_prize_layer(density)

## The prize is drawn in a layer of its own, above the beam, the tier words and
## every 2D sparkle: a second transparent viewport whose camera follows the
## stage camera, shown on top of everything.
var prize_vp: SubViewport
var prize_stage: Node3D
var prize_cam: Camera3D
var prize_view: TextureRect

func build_prize_layer(density: float) -> void:
	prize_vp = SubViewport.new()
	prize_vp.size = vp.size
	prize_vp.transparent_bg = true
	prize_vp.own_world_3d = true
	prize_vp.msaa_3d = Viewport.MSAA_4X
	prize_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(prize_vp)
	prize_stage = Node3D.new()
	prize_vp.add_child(prize_stage)
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0,0,0,0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("fff1da")
	e.ambient_light_energy = 0.65
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	prize_stage.add_child(env)
	var key = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35,-25,0)
	key.light_energy = 1.1
	prize_stage.add_child(key)
	var rim = DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20,150,0)
	rim.light_energy = 0.45
	prize_stage.add_child(rim)
	prize_cam = Camera3D.new()
	prize_cam.fov = cam.fov
	prize_stage.add_child(prize_cam)
	BakeryWorld.InkCamera.install(prize_cam,false,1.6*density)
	prize_view = TextureRect.new()
	prize_view.texture = prize_vp.get_texture()
	prize_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	prize_view.stretch_mode = TextureRect.STRETCH_SCALE
	prize_view.size = Vector2(1600,900)
	prize_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prize_view.z_as_relative = false
	prize_view.z_index = 150
	add_child(prize_view)

## The patisserie treasure chest, in pale mint lacquer, white piping and
## polished gold (a real metallic shader): tufted panels with pearl buttons,
## gold corner pillars and scroll feet, gem-set bands, an ornate lock plate
## with a cut diamond, a scalloped lid edge, a gold heart crest and a crown of
## macarons around a pink diamond finial. Light leaks from the seam in the
## tier colour; the lid's gems light up as the tier climbs.
var lid: Node3D
var clasp: Node3D
var seam: MeshInstance3D
var steam: Array = []    # sparkles escaping the seam
var tier_gems: Array = []
var shown_gems = -1
var sparkle_heat = 0.0
const LID_PIVOT = Vector3(0,1.02,-0.5)
const CHEST_MOUTH = Vector3(0,1.0,0.0)

func capsule_mesh(r: float, h: float) -> CapsuleMesh:
	var c = CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h,r*2.0)
	c.radial_segments = 16
	c.rings = 6
	return c

func metal() -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = preload("res://shaders/gold_metal.gdshader")
	return m

func gem_mat(tint: Color) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = preload("res://shaders/diamond.gdshader")
	m.set_shader_parameter("body_tint",tint)
	return m

func gem(parent: Node3D, at: Vector3, s: float, tint: Color, facing: Vector3 = Vector3.FORWARD) -> MeshInstance3D:
	var g = MeshInstance3D.new()
	g.mesh = IconStudio.brilliant_mesh()
	g.material_override = gem_mat(tint)
	g.scale = Vector3.ONE*s
	g.position = at
	# The table faces out of the surface it is set in.
	if facing == Vector3.FORWARD: g.rotation.x = PI*0.5
	parent.add_child(g)
	return g

## A gold filigree scroll: a tapering tube wound as a spiral, flat against a
## panel, curling towards (sx, sy).
static var scroll_mesh: ArrayMesh
func filigree(parent: Node3D, at: Vector3, s: float, sx: float, sy: float, rot: Vector3) -> void:
	if scroll_mesh == null:
		var st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var path = []
		var steps = 40
		# An S-scroll: a long sweep that ends in a tight curl.
		for i in range(steps+1):
			var k = i/float(steps)
			var th = k*PI*2.6
			var r = 1.0-0.78*k
			path.append(Vector3(cos(th)*r-1.0,sin(th)*r,0)*0.5+Vector3(0.5,0,0))
		var sides = 8
		for i in range(steps):
			for j in range(sides):
				var quad = []
				for q in [[i,j],[i+1,j+1],[i+1,j],[i,j],[i,j+1],[i+1,j+1]]:
					var p: Vector3 = path[q[0]]
					var nxt: Vector3 = path[mini(q[0]+1,steps)]
					var prv: Vector3 = path[maxi(q[0]-1,0)]
					var tan = (nxt-prv).normalized()
					var bin = Vector3(0,0,1)
					var nor = tan.cross(bin).normalized()
					var phi = TAU*q[1]/sides
					var thick = 0.07*(1.0-0.55*q[0]/float(steps))
					st.add_vertex(p+(nor*cos(phi)+bin*sin(phi)*0.6)*thick)
		st.index()
		st.generate_normals()
		scroll_mesh = st.commit()
	var n = MeshInstance3D.new()
	n.mesh = scroll_mesh
	n.material_override = metal()
	n.position = at
	n.rotation = rot
	n.scale = Vector3(s*sx,s*sy,s)
	parent.add_child(n)
	# A tiny pearl where the curl closes.
	var bead = MeshInstance3D.new()
	bead.mesh = sphere(0.018,false,10)
	bead.material_override = metal()
	n.add_child(bead)
	bead.position = Vector3.ZERO
	bead.scale = Vector3.ONE/maxf(0.01,s)

func build_machine() -> void:
	var gold = metal()
	var mint = toon("a6dccb")
	var mint_deep = toon("7cc6b0")
	var piping = toon("fffaf2")
	var pearl = toon("fff6e8",0.6)
	# Round dais with chasing lights.
	mesh(machine,cyl(1.62,1.7,0.14,64),Vector3(0,0.07,0),toon("1f3b45"))
	mesh(machine,torus(1.58,1.67),Vector3(0,0.145,0),gold)
	for i in range(24):
		var a = TAU*i/24.0
		bulbs.append(mesh(machine,sphere(0.045,false,12),Vector3(cos(a)*1.5,0.18,sin(a)*1.5),toon("fff1c9",0.0,0.6)))
	# Gold plinth on scroll feet.
	mesh(machine,rounded_block(1.74,0.08,1.2,0.12,0.03),Vector3(0,0.2,0),gold)
	for x in [-0.74,0.74]:
		for z in [-0.48,0.48]:
			mesh(machine,sphere(0.07,false,16),Vector3(x,0.2,z),gold)
			var curl = mesh(machine,torus(0.03,0.06),Vector3(x*1.04,0.2,z*1.06),gold)
			curl.rotation = Vector3(PI*0.5,0,atan2(z,x))
	# Body: mint lacquer with a deeper inset panel on every face.
	mesh(machine,rounded_block(1.5,0.76,1.0,0.1,0.04),Vector3(0,0.26,0),mint)
	for face in [[Vector3(0,0.64,0.5),Vector3(1.16,0.5,0.02),0.0],[Vector3(0,0.64,-0.5),Vector3(1.16,0.5,0.02),0.0],[Vector3(0.75,0.64,0),Vector3(0.02,0.5,0.7),0.0],[Vector3(-0.75,0.64,0),Vector3(0.02,0.5,0.7),0.0]]:
		var back = BoxMesh.new()
		back.size = face[1]+Vector3(0.04,0.04,0.04)*Vector3(1 if face[1].x > 0.1 else 0,1,1 if face[1].z > 0.1 else 0)
		mesh(machine,back,face[0],piping)
		var panel = BoxMesh.new()
		panel.size = face[1]
		mesh(machine,panel,face[0]*Vector3(1.012,1,1.012),mint_deep)
	# Quilting on the front panel: a gold lattice with a pearl at every cross.
	var knots = []
	for row in range(3):
		for col in range(5):
			var x = -0.46+col*0.23+(0.115 if row%2 == 1 else 0.0)
			if absf(x) > 0.55: continue
			var y = 0.48+row*0.16
			knots.append(Vector3(x,y,0.523))
			mesh(machine,sphere(0.03,false,12),Vector3(x,y,0.53),pearl)
	for a in knots:
		for b in knots:
			var d: Vector3 = b-a
			if d.y > 0.1 and d.y < 0.2 and absf(d.x) > 0.05 and absf(d.x) < 0.13:
				var rod = mesh(machine,cyl(0.007,0.007,d.length(),8),(a+b)*0.5,gold)
				rod.rotation.z = -atan2(d.x,d.y)
	# Gold filigree scrolls in the corners of every panel.
	for sx in [-1.0,1.0]:
		for sy in [-1.0,1.0]:
			filigree(machine,Vector3(sx*0.47,0.64+sy*0.16,0.526),0.2,sx,sy,Vector3.ZERO)
			for sz in [-1.0,1.0]:
				filigree(machine,Vector3(sx*0.766,0.64+sy*0.16,sz*0.25),0.16,sz*sx,sy,Vector3(0,sx*PI*0.5,0))
	# Gold moulding along the top and foot of the body.
	mesh(machine,rounded_block(1.56,0.045,1.06,0.1,0.015),Vector3(0,0.985,0),gold)
	mesh(machine,rounded_block(1.6,0.06,1.1,0.11,0.02),Vector3(0,0.255,0),gold)
	# A row of small diamonds set into the plinth front.
	for i in range(9):
		var gx = -0.64+i*0.16
		gem(machine,Vector3(gx,0.245,0.565),0.045,Color("ff7fae") if i%2 == 0 else Color("8fe0d0"))
	# Gold corner pillars with ball finials.
	for x in [-0.75,0.75]:
		for z in [-0.5,0.5]:
			mesh(machine,cyl(0.05,0.05,0.76,20),Vector3(x,0.64,z),gold)
			mesh(machine,sphere(0.07,false,16),Vector3(x,1.04,z),gold)
	# Gold bands over the body, with the seam where light escapes.
	for x in [-0.42,0.42]:
		var band = BoxMesh.new()
		band.size = Vector3(0.1,0.78,1.04)
		mesh(machine,band,Vector3(x,0.64,0),gold)
	cap_mat = toon("ffd98a",0.0,0.9)
	cap_mat.set_shader_parameter("glow_color",TIER_COLORS[0])
	var seam_box = BoxMesh.new()
	seam_box.size = Vector3(1.42,0.03,0.94)
	seam = mesh(machine,seam_box,Vector3(0,1.03,0),cap_mat)
	# Side handles.
	for x in [-0.78,0.78]:
		var ring = mesh(machine,torus(0.07,0.1),Vector3(x,0.72,0),gold)
		ring.rotation.z = PI*0.5
	# The lid: a gently domed barrel on a hinge at the back.
	lid = Node3D.new()
	lid.position = LID_PIVOT
	machine.add_child(lid)
	var barrel = mesh(lid,cyl(0.5,0.5,1.5,64),Vector3(0,0.0,0.5),mint)
	barrel.rotation.z = PI*0.5
	barrel.scale = Vector3(0.84,1,1)
	for x in [-0.42,0.42]:
		var bandl = mesh(lid,torus(0.47,0.53),Vector3(x,0.0,0.5),gold)
		bandl.rotation.z = PI*0.5
		bandl.scale = Vector3(0.84,1,1)
		# Gems set along each band, pink and blue in turn.
		for k in range(5):
			var a = PI*(0.15+0.175*k)
			var at = Vector3(x+0.0,sin(a)*0.43,0.5+cos(a)*0.51)
			var tint = Color("ff7fae") if k%2 == 0 else Color("8fb8ff")
			var g = gem(lid,at,0.11,tint,Vector3.ZERO)
			g.rotation = Vector3(-(a-PI*0.5),0,0)
			tier_gems.append(g)
	for x in [-0.76,0.76]:
		var cap = mesh(lid,cyl(0.5,0.5,0.03,64),Vector3(x,0.0,0.5),gold)
		cap.rotation.z = PI*0.5
		cap.scale = Vector3(0.84,1,1)
	# Quilted lid: pearl rows following the dome.
	for row in range(4):
		var a = PI*(0.22+0.16*row)
		for col in range(6):
			var x2 = -0.66+col*0.264
			if absf(absf(x2)-0.42) < 0.08: continue
			mesh(lid,sphere(0.026,false,10),Vector3(x2,sin(a)*0.43,0.5+cos(a)*0.51),pearl)
	# White piped scallops along the lid's front edge.
	for i in range(16):
		var x3 = -0.7+i*0.0933
		mesh(lid,sphere(0.04,false,12),Vector3(x3,0.02,1.0),piping).scale = Vector3(1,0.7,0.6)
	# The crest: a gold heart with a pink diamond.
	var crest = Node3D.new()
	crest.position = Vector3(0,0.3,0.92)
	crest.rotation.x = -0.6
	lid.add_child(crest)
	mesh(crest,sphere(0.08,false,16),Vector3(-0.055,0.03,0),gold).scale = Vector3(1,1,0.45)
	mesh(crest,sphere(0.08,false,16),Vector3(0.055,0.03,0),gold).scale = Vector3(1,1,0.45)
	var tip = mesh(crest,cyl(0.0,0.11,0.13,16),Vector3(0,-0.06,0),gold)
	tip.rotation.z = PI
	tip.scale = Vector3(1,1,0.45)
	gem(crest,Vector3(0,0.0,0.04),0.08,Color("ff7fae"))
	# A crown of macarons around a big pink diamond finial.
	var crown = Node3D.new()
	crown.position = Vector3(0,0.42,0.5)
	lid.add_child(crown)
	mesh(crown,cyl(0.16,0.2,0.06,32),Vector3.ZERO,gold)
	var mac_cols = ["f7b6c8","bfe6d3","fde3a8","c9b6f0","f9c8a6","f7b6c8"]
	for i in range(6):
		var a = TAU*i/6.0
		var mac = Node3D.new()
		mac.position = Vector3(cos(a)*0.17,0.07,sin(a)*0.17)
		mac.rotation = Vector3(0,-a,0.5)
		crown.add_child(mac)
		mesh(mac,sphere(0.06,false,16),Vector3(0,0.025,0),toon(mac_cols[i])).scale = Vector3(1,0.45,1)
		mesh(mac,sphere(0.06,false,16),Vector3(0,-0.012,0),toon(mac_cols[i])).scale = Vector3(1,0.45,1)
		mesh(mac,cyl(0.05,0.05,0.02,16),Vector3(0,0.006,0),piping)
	var finial = gem(crown,Vector3(0,0.2,0),0.22,Color("ff7fae"),Vector3.ZERO)
	finial.rotation = Vector3(0.05,0,0)
	finial.name = "Finial"
	# Ornate lock plate: a gold shield with a keyhole, and the diamond socket.
	clasp = Node3D.new()
	clasp.position = Vector3(0,0.9,0.53)
	machine.add_child(clasp)
	var shield = mesh(clasp,rounded_block(0.26,0.035,0.32,0.1,0.012),Vector3(0,-0.17,0),gold)
	shield.rotation.x = PI*0.5
	var keyhole = mesh(clasp,cyl(0.025,0.025,0.02,16),Vector3(0,-0.07,0.03),toon("1a1a1a"))
	keyhole.rotation.x = PI*0.5
	var slot = BoxMesh.new()
	slot.size = Vector3(0.02,0.06,0.02)
	mesh(clasp,slot,Vector3(0,-0.11,0.03),toon("1a1a1a"))
	mesh(clasp,torus(0.07,0.1),Vector3(0,0.05,0.03),gold).rotation.x = PI*0.5
	var socket_gem = gem(clasp,Vector3(0,0.05,0.05),0.17,Color("ff7fae"))
	socket_gem.name = "Gem"
	socket_gem.visible = false
	crank = clasp
	# Sparkles escaping the seam are drawn in 2D (a 3D speck that small would
	# be all outline); only their paths live here.
	for i in range(12): steam.append(Vector3.ZERO)
	# The diamond that unlocks the chest.
	coin = Node3D.new()
	var fly = MeshInstance3D.new()
	fly.mesh = IconStudio.brilliant_mesh()
	fly.material_override = gem_mat(Color("ff7fae"))
	fly.scale = Vector3.ONE*0.28
	coin.add_child(fly)
	coin.visible = false
	machine.add_child(coin)

func build_capsule() -> void:
	capsule = Node3D.new()
	capsule.visible = false
	stage.add_child(capsule)
	cap_halves = [lid,clasp]
	prize_beam = MeshInstance3D.new()
	prize_beam.mesh = cyl(0.55,0.75,9.0,32)
	var beam = ShaderMaterial.new()
	beam.shader = preload("res://shaders/light_beam.gdshader")
	beam.render_priority = 4
	prize_beam.material_override = beam
	# Tall enough to leave the top of the frame: no visible cut-off cap.
	prize_beam.position = LAND+Vector3(0,4.1,-0.3)
	prize_beam.visible = false
	stage.add_child(prize_beam)

## Surface-of-revolution helper (profile of [radius, height] pairs).
func lathe(profile: Array, segments: int = 48) -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(profile.size()-1):
		for j in range(segments):
			var a0 = TAU*j/segments
			var a1 = TAU*(j+1)/segments
			for q in [[i,a0],[i+1,a1],[i+1,a0],[i,a0],[i,a1],[i+1,a1]]:
				var r: float = profile[q[0]][0]
				st.add_vertex(Vector3(cos(q[1])*r,profile[q[0]][1],sin(q[1])*r))
	st.index()
	st.generate_normals()
	return st.commit()

## A polished coin with a raised rim and a reeded edge.
func gold_coin(parent: Node3D, at: Vector3, rot: Vector3) -> void:
	var c = Node3D.new()
	c.position = at
	c.rotation = rot
	parent.add_child(c)
	mesh(c,cyl(0.12,0.12,0.03,32),Vector3.ZERO,metal())
	mesh(c,torus(0.1,0.125),Vector3(0,0.012,0),metal()).scale = Vector3(1,0.6,1)
	mesh(c,cyl(0.05,0.05,0.035,24),Vector3(0,0.002,0),metal())

## A star medal in polished gold, with ribbon tails.
func medal_star(parent: Node3D, at: Vector3, s: float) -> void:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim = []
	for i in range(10):
		var r = 0.47 if i%2 == 0 else 0.22
		var a = -PI/2+i*PI/5
		rim.append(Vector3(cos(a)*r,-sin(a)*r,0))
	for side in [1.0,-1.0]:
		var tip = Vector3(0,0,0.16*side)
		for i in range(10):
			var a2: Vector3 = rim[i]
			var b2: Vector3 = rim[(i+1)%10]
			if side > 0: st.add_vertex(a2); st.add_vertex(tip); st.add_vertex(b2)
			else: st.add_vertex(a2); st.add_vertex(b2); st.add_vertex(tip)
	st.generate_normals()
	var star = MeshInstance3D.new()
	star.mesh = st.commit()
	star.material_override = metal()
	star.position = at
	star.scale = Vector3.ONE*s
	parent.add_child(star)
	for side in [-1,1]:
		var tail = BoxMesh.new()
		tail.size = Vector3(0.08,0.3,0.02)
		var t2 = mesh(parent,tail,at+Vector3(side*0.08,-0.25*s*2.0,-0.02),toon("f36f9f" if side < 0 else "7fb4ff"))
		t2.rotation.z = side*0.25

## The velvet display cushion every prize sits on (tier colour, gold piping,
## four tassels).
func cushion(parent: Node3D, tint: Color) -> void:
	var prof = [[0.001,0.0],[0.5,0.0],[0.6,0.05],[0.64,0.1],[0.6,0.15],[0.45,0.19],[0.001,0.2]]
	var velvet = toon(tint.darkened(0.25).to_html(false))
	mesh(parent,lathe(prof),Vector3.ZERO,velvet)
	mesh(parent,torus(0.6,0.66),Vector3(0,0.1,0),metal()).scale = Vector3(1,0.5,1)
	for i in range(4):
		var a = TAU*i/4.0+PI*0.25
		var tassel = Node3D.new()
		tassel.position = Vector3(cos(a)*0.64,0.08,sin(a)*0.64)
		parent.add_child(tassel)
		mesh(tassel,sphere(0.035,false,10),Vector3.ZERO,metal())
		mesh(tassel,cyl(0.02,0.045,0.12,12),Vector3(0,-0.08,0),metal())

## The prize as a model on its cushion, fitted to a fixed box so nothing ever
## leaves the frame.
func prize_model(parent: Node3D, it: Dictionary) -> void:
	var holder = Node3D.new()
	parent.add_child(holder)
	var tier_col = TIER_COLORS[clampi(int(it.get("rarity",0)),0,4)]
	cushion(holder,tier_col if int(it.get("rarity",0)) > 0 else Color("e9c6d4"))
	var on_top = Vector3(0,0.2,0)
	match str(it.get("prize","")):
		"recipe":
			# The dish on a gold-rimmed display plate.
			mesh(holder,cyl(0.5,0.44,0.04,48),on_top+Vector3(0,0.02,0),toon("fffaf2"))
			mesh(holder,torus(0.47,0.51),on_top+Vector3(0,0.04,0),metal()).scale = Vector3(1,0.4,1)
			world.dessert(holder,on_top+Vector3(0,0.02,0),int(it.get("recipe",0)),1.0)
		"ticket":
			world.dessert(holder,on_top,int(it.get("recipe",0)),1.0)
			medal_star(holder,on_top+Vector3(0.42,0.75,0.15),0.42)
		"gems":
			gem(holder,on_top+Vector3(0,0.42,0),0.95,Color("ff7fae"),Vector3.ZERO)
			var left = gem(holder,on_top+Vector3(-0.38,0.26,0.08),0.62,Color("8fb8ff"),Vector3.ZERO)
			left.rotation = Vector3(0.1,0.4,0.35)
			var right = gem(holder,on_top+Vector3(0.38,0.26,0.08),0.62,Color("ffd27a"),Vector3.ZERO)
			right.rotation = Vector3(0.1,-0.4,-0.35)
		"xp":
			# A swirled lollipop with a ribbon bow.
			var pop = Node3D.new()
			pop.position = on_top+Vector3(0,0.62,0)
			holder.add_child(pop)
			var cols = ["6fc3ff","ffffff","b9a6ff","ffffff"]
			for k in range(8):
				var ring = mesh(pop,torus(0.03+k*0.04,0.07+k*0.04),Vector3.ZERO,toon(cols[k%4]))
				ring.rotation.x = PI*0.5
				ring.scale = Vector3(1,1.6,1)
			mesh(pop,cyl(0.36,0.36,0.05,48),Vector3(0,0,-0.005),toon("8fd0ff")).rotation.x = PI*0.5
			mesh(pop,sphere(0.07,false,12),Vector3(-0.12,0.14,0.05),toon("ffffff",0.0,0.6)).scale = Vector3(1.4,0.7,0.4)
			mesh(holder,cyl(0.025,0.025,0.6,12),on_top+Vector3(0,0.3,0),toon("fffaf2"))
			for side in [-1,1]:
				var loop = mesh(holder,torus(0.04,0.08),on_top+Vector3(side*0.08,0.28,0.02),toon("f36f9f"))
				loop.rotation.z = side*0.5
				loop.scale = Vector3(1,1,0.5)
		_:
			# A silk drawstring pouch with a gold rope and emblem, coins spilling.
			var prof = [[0.001,0.0],[0.22,0.02],[0.34,0.1],[0.38,0.22],[0.34,0.36],[0.22,0.46],[0.12,0.52],[0.1,0.56],[0.16,0.62],[0.2,0.68],[0.16,0.7],[0.001,0.66]]
			var pouch = mesh(holder,lathe(prof),on_top,toon("c9415d"))
			pouch.scale = Vector3(1,1,0.92)
			mesh(holder,torus(0.1,0.14),on_top+Vector3(0,0.55,0),metal()).scale = Vector3(1,0.7,1)
			for side in [-1,1]:
				var cord = mesh(holder,cyl(0.015,0.015,0.22,8),on_top+Vector3(side*0.08,0.45,0.13),metal())
				cord.rotation.z = side*0.5
				mesh(holder,sphere(0.03,false,10),on_top+Vector3(side*0.13,0.36,0.14),metal())
			var emblem = mesh(holder,cyl(0.09,0.09,0.02,32),on_top+Vector3(0,0.26,0.35),metal())
			emblem.rotation.x = PI*0.5
			gold_coin(holder,on_top+Vector3(0.36,0.03,0.22),Vector3(0,0,0))
			gold_coin(holder,on_top+Vector3(0.36,0.065,0.22),Vector3(0,0.3,0))
			gold_coin(holder,on_top+Vector3(0.36,0.1,0.22),Vector3(0,0.7,0))
			gold_coin(holder,on_top+Vector3(-0.34,0.06,0.26),Vector3(0.9,0,0.3))
			gold_coin(holder,on_top+Vector3(0.12,0.03,0.42),Vector3(0.2,0.5,0.1))
	# Fit inside a box, resting on y = 0.
	var lo = Vector3.INF
	var hi = -Vector3.INF
	for m in holder.find_children("*","MeshInstance3D",true,false):
		var a: AABB = holder.global_transform.affine_inverse()*m.global_transform*m.get_aabb()
		lo = lo.min(a.position)
		hi = hi.max(a.end)
	if lo.x < INF:
		var size = hi-lo
		var k = 0.8/maxf(maxf(size.x,size.y),size.z)
		holder.scale = Vector3.ONE*k
		holder.position = -Vector3((lo.x+hi.x)*0.5,lo.y,(lo.z+hi.z)*0.5)*k

# ------------------------------------------------------------------ flow
func play(prize_item: Dictionary, is_preview: bool) -> void:
	item = prize_item
	preview = is_preview
	final_tier = clampi(int(item.rarity),0,4)
	tier = 0
	taps_left = 3
	tap_tiers = []
	phase = "coin" if motion else "drop"
	pt = 0.0
	ticks_done = 0
	charge = 0.0
	lid.position = LID_PIVOT
	lid.rotation = Vector3.ZERO
	clasp.rotation = Vector3.ZERO
	clasp.get_node("Gem").visible = false
	capsule.visible = false
	prize_beam.visible = false
	if is_instance_valid(prize): prize.queue_free()
	machine.visible = true
	machine.scale = Vector3.ONE
	machine.position = Vector3.ZERO

	set_capsule_tier(clampi(int(item.get("base",0)),0,final_tier))
	cam_goal_pos = Vector3(0.2,1.2,5.0)
	cam_goal_look = Vector3(0.0,0.82,0.6)
	if feedback: feedback.sound("riser",0.0,-8.0)

func set_capsule_tier(v: int) -> void:
	tier = v
	cap_mat.set_shader_parameter("pigment",TIER_COLORS[v])
	cap_mat.set_shader_parameter("glow_color",TIER_COLORS[v])
	back_mat.set_shader_parameter("tint",TIER_COLORS[v] if v > 0 else Color("ffd98a"))
	back_mat.set_shader_parameter("prism",1.0 if v == 4 else 0.0)
	spot.light_color = TIER_COLORS[v]
	tier_changed.emit(v)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if press(): accept_event()

## Space works like a click on the chest (desktop players).
func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE and is_visible_in_tree():
		if press(): get_viewport().set_input_as_handled()

func press() -> bool:
	if phase == "tap" and pt > 0.35: tap()
	elif phase == "ready" and pt > 0.3: open_capsule()
	else: return phase in ["coin","crank","drop","tap","ready","kakutei","open"]
	return true

## One tap: maybe climb a tier. The schedule guarantees the decided prize is
## reached by the last tap, and sometimes jumps two tiers at once.
func tap() -> void:
	taps_left -= 1
	pt = 0.0
	idle_tap = 0.0
	# Each tap replays its share of the path decided by the draw: a 30% chance
	# per tap of one tier up (old saves without a path fall back to climbing
	# evenly towards the decided tier).
	var path: Array = item.get("steps",[])
	var index = 2-taps_left
	var up = 0
	if not path.is_empty():
		up = 1 if index < path.size() and bool(path[index]) else 0
	elif tier < final_tier and (final_tier-tier > taps_left or randf() < 0.5):
		up = 1
	up = mini(up,final_tier-tier)
	charge = 1.0
	tap_tiers.append(tier+up)
	tap_pop = 1.0
	if up > 0: upgrade(up)
	else:
		shake = 0.06
		rings2d.append({"r":60.0,"life":0.3,"max":0.3,"c":Color(1,1,1)})
		if feedback:
			feedback.sound("capsule_shake")
			feedback.buzz(0.3,12)
	if taps_left <= 0:
		# Make sure the show lands exactly on the prize that was saved.
		if tier < final_tier: upgrade(final_tier-tier)
		phase = "ready" if final_tier < 4 else "kakutei"
		pt = 0.0

func upgrade(steps: int) -> void:
	set_capsule_tier(tier+steps)
	flash = 1.0
	flash_col = TIER_COLORS[tier]
	shake = 0.14+0.06*tier
	pillar = 1.0
	# Tier words in the same gradient lettering as the baking grades.
	var kind = ["grade_miss","grade_ok","grade_great","grade_perfect","grade_perfect"][tier]
	var style = "prism" if tier >= 3 else "candy"
	PopText.spawn(self,Vector2(800,190),"UP! "+TIER_WORDS[tier],58+tier*8,"gold",null,0.0,1.3,style,kind)
	PopText.spawn(self,Vector2(800,262),TIER_NAMES[tier],48,"gold",null,0.0,1.3,style,kind)
	banner = ""
	banner_t = 0.0
	banner_tier = tier
	if feedback:
		feedback.play("tier_up%d" % clampi(tier,1,4))
	if main and main.fx:
		main.fx.burst(Vector2(800,450),TIER_COLORS[tier],30+tier*15)
		main.fx.shockwave(Vector2(800,450),TIER_COLORS[tier],260+tier*40,26)
	for i in range(3): rings2d.append({"r":90.0+i*40,"life":0.5+i*0.1,"max":0.5+i*0.1,"c":TIER_COLORS[tier]})
	for i in range(2+tier*2): bolts.append({"a":randf()*TAU,"life":0.35,"len":randf_range(300,700)})

func open_capsule() -> void:
	phase = "open"
	pt = 0.0
	flash = 1.0
	flash_col = TIER_COLORS[tier] if tier < 4 else Color.WHITE
	shake = 0.22+0.08*tier
	if feedback:
		feedback.play("capsule_open")
		feedback.play("reveal%d" % final_tier)
	var index = int(item.get("recipe",0))
	prize = Node3D.new()
	prize_stage.add_child(prize)
	prize_model(prize,item)
	prize.position = LAND+Vector3(0,0.05,0.1)
	prize.scale = Vector3.ONE*0.01
	prize_beam.visible = true
	prize_beam.scale = Vector3(0.01,1,0.01)
	(prize_beam.material_override as ShaderMaterial).set_shader_parameter("tint",TIER_COLORS[final_tier].lightened(0.25))
	if main and main.fx:
		main.fx.burst(Vector2(800,430),TIER_COLORS[final_tier] if final_tier < 4 else rainbow(randi()%8),60+final_tier*25)
		main.fx.shockwave(Vector2(800,430),TIER_COLORS[final_tier],420,30)
		main.fx.rays(Vector2(800,430),TIER_COLORS[final_tier].lightened(0.2),520,2.5)

# ------------------------------------------------------------------ update
func _process(delta: float) -> void:
	t += delta
	pt += delta
	shake = move_toward(shake,0.0,delta*0.6)
	flash = maxf(0,flash-delta*2.5)
	banner_t = maxf(0,banner_t-delta)
	tap_pop = maxf(0.0,tap_pop-delta*4.0)
	pillar = maxf(0,pillar-delta*1.3)
	charge = maxf(0,charge-delta*2.0)
	blackout = move_toward(blackout,1.0 if phase == "kakutei" and pt < 1.2 else 0.0,delta*3.0)
	for b in bolts: b.life -= delta
	bolts = bolts.filter(func(b): return b.life > 0)
	for r in rings2d: r.life -= delta
	rings2d = rings2d.filter(func(r): return r.life > 0)
	# Camera glides towards its goal; shake on top.
	var follow = 1.0-exp(-delta*(5.0 if phase in ["drop","open"] else 3.0))
	cam_pos = cam_pos.lerp(cam_goal_pos,follow)
	cam_look = cam_look.lerp(cam_goal_look,follow)
	cam.position = cam_pos+Vector3(randf_range(-1,1),randf_range(-1,1),0)*shake*0.08
	cam.look_at(cam_look)
	if prize_cam:
		prize_cam.global_transform = cam.global_transform
		prize_cam.fov = cam.fov
		# The prize layer only renders while a prize is out.
		var showing = is_instance_valid(prize)
		prize_view.visible = showing
		var mode = SubViewport.UPDATE_ALWAYS if showing else SubViewport.UPDATE_DISABLED
		if prize_vp.render_target_update_mode != mode: prize_vp.render_target_update_mode = mode
	position = Vector2(randf_range(-1,1),randf_range(-1,1))*shake*40.0
	if tier == 4: cap_mat.set_shader_parameter("pigment",Color("2c3488").lerp(Color("5b55c8"),0.5+0.5*sin(t*1.6)))
	elif tier == 0: cap_mat.set_shader_parameter("pigment",Color("ffd98a"))
	cap_mat.set_shader_parameter("glow",0.15*tier+0.6*charge+0.25*sin(t*6.0)*float(tier > 0))
	spot.light_energy = lerpf(spot.light_energy,0.5+0.5*tier if phase in ["tap","ready","kakutei","open"] else 0.0,delta*4)
	var power = 0.45+0.22*tier+(0.7 if phase in ["open","done"] else 0.0)+charge*0.4
	back_mat.set_shader_parameter("power",power*(0.88+0.12*sin(t*6.0)))
	back_mat.set_shader_parameter("pillar",pillar+(0.6 if phase in ["open","done"] else 0.0))
	back_mat.set_shader_parameter("spin",t*0.2)
	# Bulbs chase around the frame; faster while cranking and charging.
	var rate = 6.0 if phase in ["idle","done"] else 16.0
	for i in range(bulbs.size()):
		var on = 0.5+0.5*sin(t*rate-i*0.9)
		(bulbs[i].material_override as ShaderMaterial).set_shader_parameter("glow",0.15+on*(0.9 if phase != "idle" else 0.55))
	stir = move_toward(stir,1.0 if phase in ["coin","crank"] else 0.0,delta*3.0)
	# Light leaking from the seam, brighter as the chest charges.
	var heat = 0.0 if phase in ["idle","coin"] else 0.35+0.25*tier+0.7*charge
	seam.visible = heat > 0.0
	seam.scale = Vector3(1,1.0+heat*2.0,1)
	sparkle_heat = heat if phase != "open" else 0.0
	for i in range(steam.size()):
		var life = fposmod(t*(0.35+0.35*heat)+i/float(steam.size()),1.0)
		var side = float(i%6)/5.0-0.5
		steam[i] = Vector3(side*1.3+sin(t*2.0+i)*0.05,1.04+life*0.9*(0.5+heat),0.45+sin(i*3.0)*0.1)
	# Gems along the lid bands light up one pair per tier.
	var lit_gems = tier*2+(2 if tier == 4 else 0)
	if lit_gems != shown_gems:
		shown_gems = lit_gems
		for i in range(tier_gems.size()):
			var order = (i%5)*2+i/5
			var on = order < lit_gems
			var gm: ShaderMaterial = tier_gems[i].material_override
			gm.set_shader_parameter("body_tint",TIER_COLORS[tier].lightened(0.15) if on else Color("cfe9e2"))
			gm.set_shader_parameter("brilliance",2.4 if on else 0.9)
	machine.rotation.y = lerpf(machine.rotation.y,sin(t*0.5)*0.12 if phase == "idle" else 0.0,delta*3.0)
	match phase:
		"idle":
			cam_goal_pos = Vector3(sin(t*0.25)*0.3,1.8,6.9)
			cam_goal_look = Vector3(0,0.9,0)
		"coin":
			# The diamond flies into the clasp.
			coin.visible = true
			var k = clampf(pt/0.65,0,1)
			var from = Vector3(1.4,2.6,1.6)
			var to = clasp.position+Vector3(0,0,0.06)
			coin.position = from.lerp(to,ShopCeremony.out_cubic(k))+Vector3(0,sin(k*PI)*0.35,0)
			coin.rotation = Vector3(0.1,k*TAU*2.0,0)
			coin.scale = Vector3.ONE*(1.0-0.3*maxf(0,k-0.7)/0.3)
			cam_goal_pos = Vector3(0,1.6,6.8)
			cam_goal_look = Vector3(0,0.95,0.3)
			if pt > 0.65:
				coin.visible = false
				clasp.get_node("Gem").visible = true
				flash = 0.5
				flash_col = Color(1,0.85,0.95)
				if feedback: feedback.sound("coin",-5.0,-4.0)
				phase = "crank"
				pt = 0.0
		"crank":
			# Three heavy clicks; the chest jolts each time. The clasp in the
			# middle stays still (it no longer turns).
			var tick = int(pt/0.3)
			var sub = fposmod(pt,0.3)/0.3
			var thump = maxf(0,1.0-sub*4.0)
			machine.scale = Vector3(1.0+0.02*thump,1.0-0.03*thump,1.0+0.02*thump)
			if tick > ticks_done and tick <= 3:
				ticks_done = tick
				if feedback:
					feedback.sound("crank_tick",ticks_done*2.0)
					feedback.buzz(0.5,18)
				shake = maxf(shake,0.05)
			if pt > 0.95:
				phase = "drop"
				pt = 0.0
				machine.scale = Vector3.ONE
				if feedback: feedback.play("capsule_drop")
		"drop":
			cam_goal_pos = Vector3(0,1.7,6.4)
			cam_goal_look = Vector3(0,0.95,0.3)
			if pt > 0.45:
				phase = "tap"
				pt = 0.0
		"tap","ready","kakutei":
			idle_tap += delta
			# The chest rattles and the lid peeks up a little with every charge.
			var wob = shake*0.18+0.004*tier
			machine.position = Vector3(randf_range(-wob,wob),randf_range(0,wob),0)
			lid.rotation.x = lerpf(lid.rotation.x,-(0.05+0.04*tier+0.12*charge),delta*12.0)
			cam_goal_pos = Vector3(0,1.7,6.4)
			cam_goal_look = Vector3(0,0.95,0.3)
			if phase == "tap" and idle_tap > 2.2: tap()
			if phase == "ready" and pt > 2.4: open_capsule()
			if phase == "kakutei":
				if pt < 0.05 and feedback:
					feedback.play("rainbow_confirm")
				if int(pt*10) != int((pt-delta)*10) and pt < 2.2:
					flash = 0.8
					flash_col = rainbow(randi()%8)
					shake = 0.25
					pillar = 1.0
					if feedback: feedback.buzz(0.9,40)
				if pt > 2.6: phase = "ready"; pt = 2.0
		"open":
			# The lid swings open and the prize rises out of the light.
			machine.position = machine.position.lerp(Vector3.ZERO,delta*8.0)
			var k = clampf(pt/0.5,0,1)
			lid.rotation.x = -ShopCeremony.out_back(k,1.4)*1.9
			var e = clampf((pt-0.2)/0.7,0,1)
			prize_beam.scale = Vector3(ShopCeremony.out_back(e),1,ShopCeremony.out_back(e))
			if is_instance_valid(prize):
				prize.scale = Vector3.ONE*maxf(0.01,ShopCeremony.out_elastic(e))*1.25
				prize.position = CHEST_MOUTH.lerp(LAND+Vector3(0,0.27,0.1),ShopCeremony.out_cubic(e))
				prize.rotation.y += delta*(10.0*(1.0-e)+0.7)
			# Framed high so the result card below never covers the prize.
			cam_goal_pos = Vector3(0,1.5,7.4)
			cam_goal_look = Vector3(0,0.72,1.0)
			if pt > 1.2:
				phase = "done"
				finished.emit()
		"done":
			if is_instance_valid(prize):
				prize.rotation.y += delta*0.7
				prize.position.y = LAND.y+0.27+sin(t*1.6)*0.05
			prize_beam.rotation.y += delta*0.3
	overlay.queue_redraw()

## The top tier's shimmer: champagne gold drifting to pearl, never a rainbow.
func rainbow(i: int) -> Color:
	var k = 0.5+0.5*sin(t*2.4+i*0.7)
	return Color("ffd77a").lerp(Color("eef0ff"),k)

func draw_overlay() -> void:
	var o = overlay
	var f = UIKit.bold()
	var c = Vector2(800,452)
	for r in rings2d:
		var k = 1.0-r.life/r.max
		o.draw_arc(c,r.r+k*320.0,0,TAU,96,Color(r.c,(1.0-k)*0.85),maxf(1.0,16.0*(1.0-k)),true)
	for b in bolts:
		var a: float = b.a
		var pts = PackedVector2Array([c])
		var p = c
		for i in range(7):
			p += Vector2(cos(a),sin(a))*b.len/7.0+Vector2(randf_range(-30,30),randf_range(-30,30))
			pts.append(p)
		var col = TIER_COLORS[tier] if tier < 4 else rainbow(randi()%8)
		o.draw_polyline(pts,Color(col,b.life*3.0),7,true)
		o.draw_polyline(pts,Color(1,1,1,b.life*3.0),2.5,true)
	if phase == "tap" or (phase == "ready" and final_tier < 4):
		var hint = "點擊充能！ 剩 %d 次" % taps_left if phase == "tap" else "點擊打開！"
		var fs = 32
		var hs = f.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,fs)
		var pulse = 1.0+0.06*sin(t*8.0)
		o.draw_set_transform(Vector2(800,808),0,Vector2.ONE*pulse)
		o.draw_string_outline(f,Vector2(-hs.x*0.5,0),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,11,UIKit.COCOA)
		o.draw_string(f,Vector2(-hs.x*0.5,0),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,UIKit.WHITE)
		o.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		# One star per tap: the next one lights up with every tap.
		var total = taps_left+tap_tiers.size()
		var x0 = 800-(total-1)*60
		for i in range(total-1):
			var lit_line = i < tap_tiers.size()-1
			var a0 = Vector2(x0+i*120+30,720)
			o.draw_line(a0,a0+Vector2(60,0),Color(0,0,0,0.35),10,true)
			if lit_line: o.draw_line(a0,a0+Vector2(60,0),TIER_COLORS[tap_tiers[i+1]] if tap_tiers[i+1] < 4 else rainbow(i),6,true)
		for i in range(total):
			var pc = Vector2(x0+i*120,720)
			var lit = i < tap_tiers.size()
			var col = Color(0.32,0.26,0.38)
			if lit: col = TIER_COLORS[tap_tiers[i]] if tap_tiers[i] < 4 else rainbow(i)
			var newest = lit and i == tap_tiers.size()-1
			var s = 1.0+(0.5*tap_pop if newest else 0.0)
			if lit:
				for g in range(3): o.draw_circle(pc,(32+g*9+4*sin(t*6+i))*s,Color(col,0.12))
			var gem = UIKit.star_points(pc,(26 if lit else 20)*s,(12 if lit else 9)*s,5,-PI*0.5+(t*0.8 if newest else 0.0))
			UIKit.inked_polygon(o,gem,col,3)
		if phase == "tap":
			# A finger-tap ripple on the capsule invites the touch.
			var ripple = fposmod(t*1.2,1.0)
			o.draw_arc(c,70+ripple*90,0,TAU,64,Color(1,1,1,(1.0-ripple)*0.5),4,true)
	if banner_t > 0 and not banner.is_empty():
		var k = 1.0-clampf(banner_t/1.4,0,1)
		var pop = 1.0+0.9*maxf(0,1.0-k*6.0)
		var fs = 58+banner_tier*8
		var bw = f.get_string_size(banner,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		o.draw_set_transform(Vector2(800,196),-0.06,Vector2.ONE*pop)
		var x = -bw*0.5
		for i in range(banner.length()):
			var ch = banner[i]
			var col = rainbow(i) if banner_tier == 4 else TIER_COLORS[banner_tier]
			var y = sin(t*10+i*0.7)*(6.0 if banner_tier >= 3 else 0.0)
			o.draw_string(f,Vector2(x+5,y+7),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color(0,0,0,0.35))
			o.draw_string_outline(f,Vector2(x,y),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,18,UIKit.COCOA)
			o.draw_string_outline(f,Vector2(x,y),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,7,Color(1,1,1,0.9))
			o.draw_string(f,Vector2(x,y),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,col)
			x += f.get_string_size(ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		if not banner_sub.is_empty():
			var ss = f.get_string_size(banner_sub,HORIZONTAL_ALIGNMENT_LEFT,-1,32)
			o.draw_string_outline(f,Vector2(-ss.x*0.5,54),banner_sub,HORIZONTAL_ALIGNMENT_LEFT,-1,32,10,UIKit.COCOA)
			o.draw_string(f,Vector2(-ss.x*0.5,54),banner_sub,HORIZONTAL_ALIGNMENT_LEFT,-1,32,UIKit.WHITE)
		o.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	# Twinkles rising from the glowing seam.
	if sparkle_heat > 0.0:
		var px = 1600.0/float(vp.size.x)
		for i in range(steam.size()):
			var sp: Vector3 = steam[i]
			var life = clampf((sp.y-1.04)/maxf(0.01,0.9*(0.5+sparkle_heat)),0.0,1.0)
			var at = cam.unproject_position(sp)*px+position*0.0
			var r = (1.0-life)*(9.0+7.0*sparkle_heat)*(0.8+0.3*sin(t*9.0+i))
			if r < 0.5: continue
			var col = TIER_COLORS[tier] if tier < 4 else rainbow(i)
			o.draw_circle(at,r*1.6,Color(col.lightened(0.4),0.22*(1.0-life)))
			var rot = t*1.5+i
			var star = PackedVector2Array()
			for k in range(8):
				var rr = r if k%2 == 0 else r*0.22
				star.append(at+Vector2(cos(rot+k*PI/4.0),sin(rot+k*PI/4.0))*rr)
			o.draw_colored_polygon(star,Color(1,1,0.96,0.95*(1.0-life*0.6)))
	var full = Rect2(Vector2(-800,-450),Vector2(3200,1800))
	if blackout > 0.01: o.draw_rect(full,Color(0,0,0,blackout*0.75))
	if phase == "kakutei":
		var txt = "星夜確定！！"
		var fs = 120
		var s = 1.0+0.5*maxf(0,1.0-pt*3.0)+0.04*sin(t*20)
		var tw = f.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		o.draw_set_transform(Vector2(800,450),sin(t*7)*0.03,Vector2.ONE*s)
		var x = -tw*0.5
		for i in range(txt.length()):
			var ch = txt[i]
			var y = sin(t*12+i)*14
			o.draw_string(f,Vector2(x+8,y+8),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color(0,0,0,0.5))
			o.draw_string_outline(f,Vector2(x,y),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,22,Color.WHITE)
			o.draw_string(f,Vector2(x,y),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,rainbow(i*2))
			x += f.get_string_size(ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		o.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if flash > 0.01: o.draw_rect(full,Color(flash_col,flash*0.55))
