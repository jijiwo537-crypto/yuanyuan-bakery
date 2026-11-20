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
	# Centre of the machine's dome, in the backdrop's UV space.
	back_mat.set_shader_parameter("center",Vector2(0.5,(450.0+330.0)/1800.0))
	backdrop.material = back_mat
	add_child(backdrop)
	build_stage()
	view = TextureRect.new()
	view.texture = vp.get_texture()
	# The 3D view fills this stage exactly (fixed offsets used to push the
	# picture off centre on some screens).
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

## The wishing cake: a three-tier celebration cake on a filigree gold stand.
## Lathe-turned tiers with glossy glaze drips, piped rosettes, gold pearls,
## strawberries, a satin ribbon and a striped candle. The diamond lights the
## candle; taps turn the flame to the tier's colour; the top tier lifts like a
## music-box lid and the prize rises out of the light.
var turntable: Node3D
var lid: Node3D
var candle: Node3D
var flame: MeshInstance3D
var steam: Array = []    # sparks drifting up from the flame

func lathe_mesh(profile: Array, segments: int = 64) -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(profile.size()-1):
		for j in range(segments):
			var a0 = TAU*j/segments
			var a1 = TAU*(j+1)/segments
			for q in [[i,a0],[i+1,a1],[i+1,a0],[i,a0],[i,a1],[i+1,a1]]:
				var r: float = profile[q[0]][0]
				var y: float = profile[q[0]][1]
				st.add_vertex(Vector3(cos(q[1])*r,y,sin(q[1])*r))
	st.index()
	st.generate_normals()
	return st.commit()

## One cake tier: a softly bulged drum with a rounded top edge.
func tier_mesh(r: float, h: float) -> ArrayMesh:
	var prof = [[0.001,0.0],[r*0.96,0.0],[r,h*0.06]]
	for k in range(1,8):
		var y = h*0.06+(h*0.84)*k/8.0
		prof.append([r*(1.0+0.025*sin(PI*k/8.0)),y])
	prof.append_array([[r*0.985,h*0.95],[r*0.94,h*0.995],[r*0.8,h],[0.001,h]])
	return lathe_mesh(prof)

## Glaze running over a tier's top edge: rounded drips of varied length.
func drips(parent: Node3D, r: float, top: float, count: int, mat: Material, seed_n: int) -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_n
	var ring = MeshInstance3D.new()
	ring.mesh = cyl(r+0.012,r+0.012,0.045,64)
	ring.position = Vector3(0,top-0.02,0)
	ring.material_override = mat
	parent.add_child(ring)
	for i in range(count):
		var a = TAU*i/count+rng.randf()*0.15
		var len = rng.randf_range(0.06,0.17)
		var d = mesh(parent,capsule_mesh(0.03,len),Vector3(cos(a)*(r+0.012),top-0.02-len*0.42,sin(a)*(r+0.012)),mat)
		d.scale = Vector3(1,1,0.6)
		d.rotation.y = -a

## A piped rosette: a swirl ring with a soft peak.
func rosette(parent: Node3D, at: Vector3, s: float, mat: Material) -> void:
	var t1 = mesh(parent,torus(0.025*s,0.06*s),at,mat)
	t1.scale = Vector3(1,1.4,1)
	mesh(parent,sphere(0.04*s,false,12),at+Vector3(0,0.035*s,0),mat)

func capsule_mesh(r: float, h: float) -> CapsuleMesh:
	var c = CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h,r*2.0)
	c.radial_segments = 16
	c.rings = 6
	return c

func build_machine() -> void:
	var gold = toon("f6c453",1.0)
	var cream = toon("fff6ea")
	var pearl = toon("fff1d6",0.6)
	# Round dais with chasing lights.
	mesh(machine,cyl(1.62,1.7,0.14,64),Vector3(0,0.07,0),toon("7a5a8c"))
	mesh(machine,torus(1.58,1.67),Vector3(0,0.145,0),gold)
	for i in range(24):
		var a = TAU*i/24.0
		bulbs.append(mesh(machine,sphere(0.045,false,12),Vector3(cos(a)*1.5,0.18,sin(a)*1.5),toon("fff1c9",0.0,0.6)))
	# Filigree gold cake stand: foot, fluted stem, plate with a pearl rim.
	mesh(machine,lathe_mesh([[0.001,0.14],[0.5,0.14],[0.52,0.17],[0.4,0.22],[0.16,0.3],[0.12,0.45],[0.14,0.55],[0.24,0.62],[0.9,0.66],[0.94,0.7],[0.001,0.7]]),Vector3.ZERO,gold)
	for i in range(36):
		var a = TAU*i/36.0
		mesh(machine,sphere(0.035,false,10),Vector3(cos(a)*0.93,0.69,sin(a)*0.93),pearl)
	# The cake turns on its stand.
	turntable = Node3D.new()
	machine.add_child(turntable)
	crank = turntable
	var tiers = [[0.78,0.46,"f8c4d0","f590a0"],[0.58,0.4,"fff4e4","f2d39a"],[0.4,0.34,"cfeadf","8fd1b8"]]
	var y = 0.7
	var tier_nodes = []
	for k in range(3):
		var r: float = tiers[k][0]
		var h: float = tiers[k][1]
		var node = Node3D.new()
		node.position = Vector3(0,y,0)
		turntable.add_child(node)
		tier_nodes.append(node)
		mesh(node,tier_mesh(r,h),Vector3.ZERO,toon(tiers[k][2]))
		var glaze = toon(tiers[k][3],0.0,0.0)
		glaze.set_shader_parameter("gloss",0.6)
		drips(node,r,h,18+k*2,glaze,7+k)
		# Pearls round the base, rosettes round the top.
		for i in range(int(28*r)):
			var a = TAU*i/int(28*r)
			mesh(node,sphere(0.026,false,10),Vector3(cos(a)*(r+0.01),0.03,sin(a)*(r+0.01)),pearl)
		for i in range(int(14*r)):
			var a = TAU*i/int(14*r)+0.2
			rosette(node,Vector3(cos(a)*(r*0.86),h+0.01,sin(a)*(r*0.86)),1.0,cream)
		y += h
	# Satin ribbon and bow on the bottom tier.
	var ribbon = toon("f36f9f")
	ribbon.set_shader_parameter("gloss",0.5)
	mesh(tier_nodes[0],cyl(0.795,0.795,0.07,64),Vector3(0,0.2,0),ribbon)
	var bow = Node3D.new()
	bow.position = Vector3(0,0.2,0.8)
	tier_nodes[0].add_child(bow)
	for side in [-1,1]:
		var loop = mesh(bow,torus(0.05,0.1),Vector3(side*0.1,0.02,0),ribbon)
		loop.rotation = Vector3(0,0,side*0.4)
		loop.scale = Vector3(1,1,0.5)
		var tail = mesh(bow,capsule_mesh(0.025,0.2),Vector3(side*0.06,-0.1,0.01),ribbon)
		tail.rotation.z = side*0.35
	mesh(bow,sphere(0.045,false,12),Vector3.ZERO,ribbon)
	# Strawberries round the middle tier's top.
	for i in range(7):
		var a = TAU*i/7.0
		var berry = Node3D.new()
		berry.position = Vector3(cos(a)*0.4,0.43,sin(a)*0.4)
		tier_nodes[1].add_child(berry)
		var body = CylinderMesh.new()
		body.top_radius = 0.055
		body.bottom_radius = 0.008
		body.height = 0.1
		body.radial_segments = 14
		mesh(berry,body,Vector3(0,0.05,0),toon("e2475a"))
		mesh(berry,sphere(0.055,false,12),Vector3(0,0.1,0),toon("e2475a")).scale = Vector3(1,0.4,1)
		mesh(berry,sphere(0.05,false,8),Vector3(0,0.12,0),toon("5fa04a")).scale = Vector3(1,0.25,1)
	# The top tier is the lid: it lifts away at the reveal.
	lid = tier_nodes[2]
	# A striped candle with a wick and flame on top.
	candle = Node3D.new()
	candle.position = Vector3(0,0.34,0)
	lid.add_child(candle)
	mesh(candle,cyl(0.05,0.05,0.42,24),Vector3(0,0.21,0),toon("fff6ea"))
	for k in range(5):
		var stripe = mesh(candle,torus(0.045,0.058),Vector3(0,0.06+k*0.08,0),toon("f590a0"))
		stripe.rotation.z = 0.35
	mesh(candle,cyl(0.006,0.006,0.05,8),Vector3(0,0.445,0),toon("3a2420"))
	cap_mat = toon("ffb36b",0.0,0.9)
	cap_mat.set_shader_parameter("glow_color",TIER_COLORS[0])
	flame = mesh(candle,sphere(0.07,false,16),Vector3(0,0.52,0),cap_mat)
	flame.scale = Vector3(0.75,1.5,0.75)
	flame.visible = false
	for i in range(8):
		var sp = mesh(machine,sphere(0.02,false,8),Vector3.ZERO,toon("fff1c9",0.0,1.0))
		sp.visible = false
		steam.append(sp)
	# The diamond that lights the wish.
	coin = Node3D.new()
	var gem = MeshInstance3D.new()
	gem.mesh = IconStudio.brilliant_mesh()
	var gm = ShaderMaterial.new()
	gm.shader = preload("res://shaders/diamond.gdshader")
	gem.material_override = gm
	gem.scale = Vector3.ONE*0.3
	coin.add_child(gem)
	coin.visible = false
	machine.add_child(coin)

func build_capsule() -> void:
	capsule = Node3D.new()
	capsule.visible = false
	stage.add_child(capsule)
	cap_halves = [lid,candle]
	prize_beam = MeshInstance3D.new()
	prize_beam.mesh = cyl(0.55,0.75,4.0,32)
	var beam = ShaderMaterial.new()
	beam.shader = preload("res://shaders/light_beam.gdshader")
	beam.render_priority = 4
	prize_beam.material_override = beam
	prize_beam.position = LAND+Vector3(0,1.6,-0.3)
	prize_beam.visible = false
	stage.add_child(prize_beam)

const CAKE_TOP = Vector3(0,2.24,0)
const LID_REST = Vector3(0,1.56,0)

## The prize as a model, scaled to fit a fixed box so nothing leaves the frame.
func prize_model(parent: Node3D, it: Dictionary) -> void:
	var holder = Node3D.new()
	parent.add_child(holder)
	match str(it.get("prize","")):
		"recipe", "ticket":
			world.dessert(holder,Vector3.ZERO,int(it.get("recipe",0)),1.0)
			if it.get("prize","") == "ticket":
				var star = Label3D.new()
				star.text = "★"
				star.font = UIKit.bold()
				star.font_size = 120
				star.outline_size = 20
				star.modulate = Color("ffd34d")
				star.outline_modulate = Color("4a2f27")
				star.pixel_size = 0.004
				star.position = Vector3(0.38,0.75,0.1)
				star.shaded = false
				holder.add_child(star)
		"gems":
			for k in range(3):
				var g = MeshInstance3D.new()
				g.mesh = IconStudio.brilliant_mesh()
				var gm = ShaderMaterial.new()
				gm.shader = preload("res://shaders/diamond.gdshader")
				g.material_override = gm
				g.position = [Vector3(0,0.5,0),Vector3(-0.42,0.22,0.1),Vector3(0.42,0.22,0.1)][k]
				g.rotation = Vector3(0.08,k*0.9,0)
				g.scale = Vector3.ONE*(1.0 if k == 0 else 0.7)
				holder.add_child(g)
		"xp":
			# A wrapped candy, glowing blue.
			mesh(holder,sphere(0.3,false,24),Vector3(0,0.35,0),toon("6fc3ff",0.0,0.4)).scale = Vector3(1.3,1,1)
			for side in [-1,1]:
				var w = mesh(holder,cyl(0.0,0.22,0.3,16),Vector3(side*0.52,0.35,0),toon("bfe6ff"))
				w.rotation.z = -side*PI*0.5
			mesh(holder,sphere(0.08,false,12),Vector3(-0.1,0.48,0.25),toon("ffffff",0.0,0.6))
		_:
			# A sack of coins, tied with a ribbon, coins spilling out.
			mesh(holder,sphere(0.36,false,24),Vector3(0,0.32,0),toon("d9a35c")).scale = Vector3(1,0.95,1)
			mesh(holder,cyl(0.12,0.2,0.16,20),Vector3(0,0.7,0),toon("d9a35c"))
			mesh(holder,torus(0.1,0.15),Vector3(0,0.64,0),toon("f36f9f"))
			for k in range(6):
				var c = mesh(holder,cyl(0.11,0.11,0.035,24),Vector3(-0.4+k*0.16,0.03+0.035*(k%2),0.35-0.05*k),toon("f6c453",1.0))
				c.rotation = Vector3(0.2*(k%3),0,0.1*k)
			mesh(holder,cyl(0.12,0.12,0.04,24),Vector3(0,0.82,0.02),toon("f6c453",1.0)).rotation.x = 1.1
	# Fit inside a 0.95 box, resting on y = 0.
	var lo = Vector3.INF
	var hi = -Vector3.INF
	for m in holder.find_children("*","MeshInstance3D",true,false):
		var a: AABB = holder.global_transform.affine_inverse()*m.global_transform*m.get_aabb()
		lo = lo.min(a.position)
		hi = hi.max(a.end)
	if lo.x < INF:
		var size = hi-lo
		var k = 0.72/maxf(maxf(size.x,size.y),size.z)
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
	lid.position = LID_REST
	lid.rotation = Vector3.ZERO
	turntable.rotation = Vector3.ZERO
	flame.visible = false
	capsule.visible = false
	prize_beam.visible = false
	if is_instance_valid(prize): prize.queue_free()
	machine.visible = true
	machine.scale = Vector3.ONE
	machine.position = Vector3.ZERO

	set_capsule_tier(0)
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
		if phase == "tap" and pt > 0.35: tap()
		elif phase == "ready" and pt > 0.3: open_capsule()
		accept_event()

## One tap: maybe climb a tier. The schedule guarantees the decided prize is
## reached by the last tap, and sometimes jumps two tiers at once.
func tap() -> void:
	taps_left -= 1
	pt = 0.0
	idle_tap = 0.0
	var remaining = final_tier-tier
	var up = 0
	if remaining > 0:
		if remaining > taps_left: up = remaining-taps_left if randf() < 0.5 else remaining
		elif randf() < 0.55: up = 1
		up = mini(maxi(up,1 if remaining > taps_left else 0),remaining)
	charge = 1.0
	tap_tiers.append(tier+up)
	tap_pop = 1.0
	if up > 0: upgrade(up)
	else:
		banner = "…"
		banner_sub = ""
		banner_t = 0.7
		banner_tier = tier
		shake = 0.06
		rings2d.append({"r":60.0,"life":0.3,"max":0.3,"c":Color(1,1,1)})
		if feedback:
			feedback.sound("capsule_shake")
			feedback.buzz(0.3,12)
	if taps_left <= 0:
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
	PopText.spawn(self,Vector2(800,190),("JUMP!! " if steps > 1 else "UP! ")+TIER_WORDS[tier],58+tier*8,"gold",null,0.0,1.3,style,kind)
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
	stage.add_child(prize)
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
	position = Vector2(randf_range(-1,1),randf_range(-1,1))*shake*40.0
	if tier == 4: cap_mat.set_shader_parameter("pigment",Color("2c3488").lerp(Color("5b55c8"),0.5+0.5*sin(t*1.6)))
	elif tier == 0: cap_mat.set_shader_parameter("pigment",Color("ffc46b"))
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
	# Sparks rising from the lit candle, more as the wish charges.
	var heat = 0.3+0.25*tier+0.6*charge
	var lit = flame.visible
	if lit:
		var fl = 1.0+0.12*sin(t*23.0)+0.08*sin(t*37.0)+0.5*charge+0.15*tier
		flame.scale = Vector3(0.75,1.5,0.75)*fl
	var flame_at = turntable.global_transform*Vector3.ZERO+lid.position+candle.position+Vector3(0,0.55,0)
	for i in range(steam.size()):
		var sp: MeshInstance3D = steam[i]
		var life = fposmod(t*(0.6+0.4*heat)+i/float(steam.size()),1.0)
		sp.visible = lit
		sp.position = flame_at+Vector3(sin(life*7.0+i*2.0)*0.12*life,life*0.7*(0.6+heat),cos(life*5.0+i)*0.08*life)
		sp.scale = Vector3.ONE*(1.0-life)*(0.8+heat)
	machine.rotation.y = lerpf(machine.rotation.y,sin(t*0.5)*0.12 if phase == "idle" else 0.0,delta*3.0)
	match phase:
		"idle":
			turntable.rotation.y += delta*0.15
			cam_goal_pos = Vector3(sin(t*0.25)*0.35,1.9,9.0)
			cam_goal_look = Vector3(0,1.25,0)
		"coin":
			# The diamond floats in and settles on the wick: the candle lights.
			coin.visible = true
			var k = clampf(pt/0.7,0,1)
			var from = Vector3(1.4,2.9,1.6)
			var to = CAKE_TOP+Vector3(0,0.3,0)
			coin.position = from.lerp(to,ShopCeremony.out_cubic(k))+Vector3(0,sin(k*PI)*0.35,0)
			coin.rotation = Vector3(0.1,k*TAU*2.0,0)
			coin.scale = Vector3.ONE*(1.0-0.8*maxf(0,k-0.7)/0.3)
			cam_goal_pos = Vector3(0,2.0,7.6)
			cam_goal_look = Vector3(0,1.5,0)
			if pt > 0.7:
				coin.visible = false
				flame.visible = true
				flash = 0.6
				flash_col = Color(1,0.85,0.5)
				if feedback: feedback.sound("coin",-5.0,-4.0)
				phase = "crank"
				pt = 0.0
		"crank":
			# The cake turns a third at a time, like a music box.
			var tick = int(pt/0.3)
			var sub = fposmod(pt,0.3)/0.3
			var turn = tick+ShopCeremony.out_back(clampf(sub/0.6,0,1),2.0)
			turntable.rotation.y = -turn*TAU/3.0
			if tick > ticks_done and tick <= 3:
				ticks_done = tick
				if feedback:
					feedback.sound("crank_tick",ticks_done*2.0)
					feedback.buzz(0.5,18)
				shake = maxf(shake,0.04)
			if pt > 0.95:
				phase = "drop"
				pt = 0.0
				if feedback: feedback.play("capsule_drop")
		"drop":
			cam_goal_pos = Vector3(0,2.3,7.2)
			cam_goal_look = Vector3(0,1.55,0.2)
			if pt > 0.5:
				phase = "tap"
				pt = 0.0
		"tap","ready","kakutei":
			idle_tap += delta
			# Anticipation: the cake hums, the flame leaps with every charge.
			var wob = shake*0.15+0.004*tier
			machine.position = Vector3(randf_range(-wob,wob),0,randf_range(-wob,wob))
			turntable.rotation.y += delta*(0.2+0.3*tier)
			cam_goal_pos = Vector3(0,2.3,7.2)
			cam_goal_look = Vector3(0,1.55,0.2)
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
					bolts.append({"a":randf()*TAU,"life":0.3,"len":randf_range(500,900)})
					if feedback: feedback.buzz(0.9,40)
				if pt > 2.6: phase = "ready"; pt = 2.0
		"open":
			# The top tier lifts and turns away; the prize rises from the light.
			machine.position = machine.position.lerp(Vector3.ZERO,delta*8.0)
			var k = clampf(pt/0.6,0,1)
			lid.position = LID_REST+Vector3(-0.9*k,2.2*ShopCeremony.out_cubic(k),-0.6*k)
			lid.rotation = Vector3(-0.6*k,k*2.5,0.4*k)
			var e = clampf((pt-0.2)/0.7,0,1)
			prize_beam.scale = Vector3(ShopCeremony.out_back(e),1,ShopCeremony.out_back(e))
			if is_instance_valid(prize):
				prize.scale = Vector3.ONE*maxf(0.01,ShopCeremony.out_elastic(e))*1.25
				prize.position = Vector3(0,1.6,0).lerp(LAND+Vector3(0,0.27,0.1),ShopCeremony.out_cubic(e))
				prize.rotation.y += delta*(10.0*(1.0-e)+0.7)
			cam_goal_pos = Vector3(0,1.6,6.6)
			cam_goal_look = Vector3(0,1.15,1.0)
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
