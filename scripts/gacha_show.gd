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
const CHUTE = Vector3(-0.27,0.58,0.62)
const LAND = Vector3(0,0.95,2.2)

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
	view.position = Vector2(-200,-60)
	view.size = Vector2(2000,1020)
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
	vp.size = Vector2i(1400,714) if OS.get_name() == "iOS" else Vector2i(2000,1020)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_2X if OS.get_name() == "iOS" else Viewport.MSAA_4X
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
	BakeryWorld.InkCamera.install(cam,false,1.6)
	machine = Node3D.new()
	stage.add_child(machine)
	build_machine()
	build_capsule()

func build_machine() -> void:
	var gold = toon("f6c453",1.0)
	var rose = toon("f590a0")
	var deep = toon("c9577a")
	var cream = toon("fff3dc")
	var ink = toon("4a2f27",0.0)
	ink.set_shader_parameter("gloss",0.2)
	# Round stage with a ring of chasing bulbs.
	mesh(machine,cyl(1.42,1.48,0.14,64),Vector3(0,0.07,0),toon("6b4a7a"))
	mesh(machine,torus(1.38,1.47),Vector3(0,0.145,0),gold)
	for i in range(18):
		var a = TAU*i/18.0
		bulbs.append(mesh(machine,sphere(0.045,false,12),Vector3(cos(a)*1.3,0.17,sin(a)*1.3),toon("fff1c9",0.0,0.6)))
	# Foot and moulded cabinet.
	mesh(machine,rounded_block(1.56,0.2,1.3,0.3,0.06),Vector3(0,0.14,0),deep)
	mesh(machine,rounded_block(1.38,1.08,1.14,0.26,0.07),Vector3(0,0.32,0),rose)
	# Front: gold frame, cream panel, chasing marquee bulbs.
	var frame = mesh(machine,rounded_block(1.14,0.05,0.92,0.14,0.02),Vector3(0,0.86,0.565),gold)
	frame.rotation.x = PI*0.5
	frame.position = Vector3(0,0.86-0.0,0.555)
	var panel = mesh(machine,rounded_block(1.04,0.05,0.82,0.11,0.015),Vector3(0,0.86,0.575),cream)
	panel.rotation.x = PI*0.5
	for i in range(16):
		var u = float(i)/16.0
		var p: Vector2
		if u < 0.3: p = Vector2(lerpf(-0.5,0.5,u/0.3),0.43)
		elif u < 0.5: p = Vector2(0.53,lerpf(0.38,-0.38,(u-0.3)/0.2))
		elif u < 0.8: p = Vector2(lerpf(0.5,-0.5,(u-0.5)/0.3),-0.43)
		else: p = Vector2(-0.53,lerpf(-0.38,0.38,(u-0.8)/0.2))
		bulbs.append(mesh(machine,sphere(0.032,false,12),Vector3(p.x,0.86+p.y,0.6),toon("fff1c9",0.0,0.6)))
	# Marquee title.
	var title = Label3D.new()
	title.text = "甜甜扭蛋"
	title.font = UIKit.bold()
	title.font_size = 80
	title.outline_size = 22
	title.modulate = Color("f36f9f")
	title.outline_modulate = Color("4a2f27")
	title.pixel_size = 0.0021
	title.position = Vector3(0,1.17,0.61)
	title.shaded = false
	title.render_priority = 2
	title.outline_render_priority = 1
	machine.add_child(title)
	# Prize chute: dark arched mouth with a clear flap.
	var mouth = mesh(machine,rounded_block(0.4,0.05,0.34,0.12,0.015),Vector3(-0.27,0.58,0.6),ink)
	mouth.rotation.x = PI*0.5
	var flap = MeshInstance3D.new()
	var quad = QuadMesh.new()
	quad.size = Vector2(0.36,0.2)
	flap.mesh = quad
	flap.position = Vector3(-0.27,0.64,0.63)
	var glass = ShaderMaterial.new()
	glass.shader = preload("res://shaders/glass_dome.gdshader")
	glass.render_priority = 3
	flap.material_override = glass
	machine.add_child(flap)
	# Coin slot plate.
	var plate = mesh(machine,rounded_block(0.16,0.05,0.2,0.06,0.015),Vector3(-0.27,0.92,0.6),gold)
	plate.rotation.x = PI*0.5
	var slot = BoxMesh.new()
	slot.size = Vector3(0.024,0.1,0.03)
	mesh(machine,slot,Vector3(-0.27,0.92,0.635),ink)
	# Crank: polished gold wheel with studs and a three-spoke handle.
	crank = Node3D.new()
	crank.position = Vector3(0.28,0.64,0.62)
	machine.add_child(crank)
	var wheel = mesh(crank,cyl(0.19,0.19,0.07,48),Vector3.ZERO,gold)
	wheel.rotation.x = PI*0.5
	mesh(crank,torus(0.17,0.21),Vector3(0,0,0.02),gold).rotation.x = PI*0.5
	for i in range(8):
		var a = TAU*i/8.0
		mesh(crank,sphere(0.022,false,10),Vector3(cos(a)*0.15,sin(a)*0.15,0.045),toon("fff1b8",1.0))
	for i in range(3):
		var a = TAU*i/3.0
		var spoke = BoxMesh.new()
		spoke.size = Vector3(0.3,0.05,0.05)
		var s = mesh(crank,spoke,Vector3(cos(a)*0.15,sin(a)*0.15,0.08),toon("ffe08a",1.0))
		s.rotation.z = a
		mesh(crank,sphere(0.06,false,16),Vector3(cos(a)*0.3,sin(a)*0.3,0.08),toon("f36f9f"))
	mesh(crank,sphere(0.07,false,16),Vector3(0,0,0.08),toon("fff1b8",1.0))
	# Side hearts.
	for side in [-1,1]:
		var heart = Node3D.new()
		heart.position = Vector3(side*0.695,0.86,0.0)
		heart.rotation.y = side*PI*0.5
		machine.add_child(heart)
		mesh(heart,sphere(0.11,false,16),Vector3(-0.07,0.04,0),toon("fff3dc"))
		mesh(heart,sphere(0.11,false,16),Vector3(0.07,0.04,0),toon("fff3dc"))
		var tip = mesh(heart,cyl(0.0,0.15,0.2,16),Vector3(0,-0.08,0),toon("fff3dc"))
		tip.rotation.z = PI
		heart.scale = Vector3(1,1,0.35)
	# Gold collar with a cream frill.
	mesh(machine,cyl(0.66,0.74,0.17),Vector3(0,1.48,0),gold)
	mesh(machine,torus(0.62,0.72),Vector3(0,1.565,0),toon("ffe08a",1.0))
	for i in range(30):
		var a = TAU*i/30.0
		mesh(machine,sphere(0.06,false,12),Vector3(cos(a)*0.75,1.41,sin(a)*0.75),cream)
	# Capsules piled inside the dome.
	var rng = RandomNumberGenerator.new()
	rng.seed = 2611
	var placed: Array = []
	var tries = 0
	while placed.size() < 26 and tries < 4000:
		tries += 1
		var p = Vector3(rng.randf_range(-0.6,0.6),rng.randf_range(1.62,2.3),rng.randf_range(-0.6,0.6))
		if p.distance_to(Vector3(0,2.2,0)) > 0.62: continue
		var ok = true
		for q in placed:
			if p.distance_to(q) < 0.27: ok = false; break
		if ok: placed.append(p)
	placed.sort_custom(func(a,b): return a.y < b.y)
	for i in range(placed.size()):
		var cap = Node3D.new()
		cap.position = placed[i]
		cap.rotation = Vector3(rng.randf()*TAU,rng.randf()*TAU,rng.randf()*TAU)
		var col = CAP_COLORS[i%CAP_COLORS.size()]
		mesh(cap,sphere(0.14,true,20),Vector3.ZERO,toon(col))
		var low = mesh(cap,sphere(0.14,true,20),Vector3.ZERO,toon("fff8ee"))
		low.rotation.x = PI
		mesh(cap,torus(0.13,0.148),Vector3.ZERO,toon("ffe48a",1.0))
		machine.add_child(cap)
		dome_caps.append(cap)
		cap_rest.append(placed[i])
	var dome = ShaderMaterial.new()
	dome.shader = preload("res://shaders/glass_dome.gdshader")
	dome.render_priority = 1
	mesh(machine,sphere(0.82,false,48),Vector3(0,2.22,0),dome)
	# Gold cap and a cherry on top.
	mesh(machine,cyl(0.2,0.34,0.17),Vector3(0,3.06,0),gold)
	mesh(machine,sphere(0.11,false,16),Vector3(0,3.18,0),gold)
	mesh(machine,sphere(0.13,false,20),Vector3(0,3.33,0),toon("e8384f"))
	var stem = mesh(machine,cyl(0.012,0.016,0.18,8),Vector3(0.04,3.48,0),toon("6b8f3a"))
	stem.rotation.z = -0.4
	mesh(machine,sphere(0.035,false,10),Vector3(-0.04,3.38,0.1),toon("ffffff"))
	# A coin that rolls into the slot.
	coin = Node3D.new()
	var face = mesh(coin,cyl(0.07,0.07,0.018,24),Vector3.ZERO,toon("f6c453",1.0))
	face.rotation.x = PI*0.5
	coin.visible = false
	machine.add_child(coin)

func build_capsule() -> void:
	capsule = Node3D.new()
	capsule.visible = false
	stage.add_child(capsule)
	cap_mat = toon("f4f1ea")
	cap_mat.set_shader_parameter("glow_color",TIER_COLORS[0])
	var upper = mesh(capsule,sphere(0.32,true),Vector3.ZERO,cap_mat)
	var lower = mesh(capsule,sphere(0.32,true),Vector3.ZERO,toon("fffaf2"))
	lower.rotation.x = PI
	mesh(capsule,torus(0.305,0.35),Vector3.ZERO,toon("ffe48a",1.0))
	var shine = mesh(capsule,sphere(0.07,false,12),Vector3(-0.12,0.21,0.18),toon("ffffff",0.0,0.4))
	shine.scale = Vector3(1,0.6,0.4)
	shine.reparent(upper)
	cap_halves = [upper,lower]
	prize_beam = MeshInstance3D.new()
	prize_beam.mesh = cyl(0.55,0.75,4.0,32)
	var beam = ShaderMaterial.new()
	beam.shader = preload("res://shaders/light_beam.gdshader")
	beam.render_priority = 4
	prize_beam.material_override = beam
	prize_beam.position = LAND+Vector3(0,1.6,-0.3)
	prize_beam.visible = false
	stage.add_child(prize_beam)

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
	for h in cap_halves:
		h.position = Vector3.ZERO
		h.rotation = Vector3.ZERO
	cap_halves[1].rotation.x = PI
	capsule.scale = Vector3.ONE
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
	banner = ("JUMP!! " if steps > 1 else "UP! ")+TIER_WORDS[tier]
	banner_sub = TIER_NAMES[tier]
	banner_t = 1.4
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
	if item.get("collectible",false):
		var shelf_item = world.make_collectible(prize,item)
		shelf_item.scale = Vector3.ONE*1.2
	else: world.dessert(prize,Vector3.ZERO,index,1.0)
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
	cap_mat.set_shader_parameter("glow",0.15*tier+0.6*charge+0.25*sin(t*6.0)*float(tier > 0))
	spot.light_energy = lerpf(spot.light_energy,0.5+0.5*tier if capsule.visible else 0.0,delta*4)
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
	for i in range(dome_caps.size()):
		var c: Node3D = dome_caps[i]
		var rest: Vector3 = cap_rest[i]
		var a = t*(2.2+i%3)*stir+i
		var swirl = Vector3(cos(a),0,sin(a))*0.08*stir
		var bob = sin(t*(1.4+0.2*(i%4))+i)*0.012
		c.position = rest+swirl+Vector3(0,bob+absf(sin(t*14.0+i))*0.06*stir,0)
		c.rotation += Vector3(0.6,1.0,0.3)*delta*(0.2+stir*5.0)
	machine.rotation.y = lerpf(machine.rotation.y,sin(t*0.5)*0.12 if phase == "idle" else 0.0,delta*3.0)
	match phase:
		"idle":
			capsule.visible = false
			cam_goal_pos = Vector3(sin(t*0.25)*0.35,1.9,10.2)
			cam_goal_look = Vector3(0,1.62,0)
		"coin":
			# The coin arcs in from the side and drops into the slot.
			coin.visible = true
			var k = clampf(pt/0.55,0,1)
			var from = Vector3(0.9,1.5,1.3)
			var to = Vector3(-0.27,0.92,0.64)
			coin.position = from.lerp(to,k)+Vector3(0,sin(k*PI)*0.35,0)
			coin.rotation = Vector3(0,0,k*TAU*2.0)
			coin.scale = Vector3.ONE*(1.0-0.5*maxf(0,k-0.8)/0.2)
			if pt > 0.55:
				coin.visible = false
				if feedback: feedback.sound("coin",-5.0,-4.0)
				phase = "crank"
				pt = 0.0
		"crank":
			# Three heavy ratchet clicks; the machine squashes on each.
			var tick = int(pt/0.32)
			var sub = fposmod(pt,0.32)/0.32
			var turn = tick+ShopCeremony.out_back(clampf(sub/0.6,0,1),2.0)
			crank.rotation.z = -turn*TAU/3.0
			var thump = maxf(0,1.0-sub*4.0)
			machine.scale = Vector3(1.0+0.025*thump,1.0-0.035*thump,1.0+0.025*thump)
			if tick > ticks_done and tick <= 3:
				ticks_done = tick
				if feedback:
					feedback.sound("crank_tick",ticks_done*2.0)
					feedback.buzz(0.5,18)
				shake = maxf(shake,0.05)
			if pt > 1.0:
				phase = "drop"
				pt = 0.0
				machine.scale = Vector3.ONE
				capsule.visible = true
				if feedback: feedback.play("capsule_drop")
		"drop":
			# Out of the chute, a big arc towards the camera, two bounces.
			capsule.visible = true
			var k = clampf(pt/0.62,0,1)
			capsule.position = CHUTE.lerp(LAND,k)+Vector3(0,sin(k*PI)*1.25,0)
			capsule.rotation = Vector3(k*8.0,k*3.0,k*1.5)
			capsule.scale = Vector3.ONE*lerpf(0.33,1.0,ShopCeremony.out_cubic(k))
			cam_goal_pos = Vector3(0,1.5,7.0)
			cam_goal_look = Vector3(0,1.05,1.0)
			machine.position.z = lerpf(machine.position.z,-2.2,delta*3.0)
			machine.position.y = lerpf(machine.position.y,-0.25,delta*3.0)
			if pt > 0.62:
				var b = pt-0.62
				capsule.position = LAND+Vector3(0,absf(sin(b*11.0))*0.3*exp(-b*5.5),0)
				var sq = exp(-b*7.0)*absf(cos(b*11.0))
				capsule.scale = Vector3(1.0+0.12*sq,1.0-0.15*sq,1.0+0.12*sq)
				if pt > 1.25:
					phase = "tap"
					pt = 0.0
					capsule.scale = Vector3.ONE
		"tap","ready","kakutei":
			idle_tap += delta
			# Anticipation: the capsule trembles harder the more it is charged.
			var wob = shake*0.25+0.01*tier
			var squash = 1.0+0.12*charge*sin(t*40.0)
			capsule.rotation = capsule.rotation.lerp(Vector3(0.25,t*(0.8+0.5*tier),sin(t*3)*0.1),delta*6)
			capsule.position = LAND+Vector3(randf_range(-wob,wob),sin(t*4.0)*0.04+randf_range(-wob,wob),0)
			capsule.scale = Vector3(squash,2.0-squash,squash)
			cam_goal_pos = Vector3(0,1.25,5.4)
			cam_goal_look = Vector3(0,1.0,1.4)
			machine.position.z = lerpf(machine.position.z,-2.6,delta*2.0)
			machine.position.y = lerpf(machine.position.y,-0.35,delta*2.0)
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
			var k = clampf(pt/0.6,0,1)
			cap_halves[0].position = Vector3(-k*0.9,k*1.5,0)
			cap_halves[0].rotation = Vector3(0,0,k*2.4)
			cap_halves[1].position = Vector3(k*0.9,-k*1.0,0)
			cap_halves[1].rotation.z = -k*1.8
			if k >= 1.0: capsule.visible = false
			machine.position.y = lerpf(machine.position.y,-6.0,delta*3.0)
			if machine.position.y < -3.0: machine.visible = false
			var e = clampf((pt-0.15)/0.7,0,1)
			prize_beam.scale = Vector3(ShopCeremony.out_back(e),1,ShopCeremony.out_back(e))
			if is_instance_valid(prize):
				prize.scale = Vector3.ONE*maxf(0.01,ShopCeremony.out_elastic(e))*1.25
				prize.position = LAND+Vector3(0,0.05+0.22*ShopCeremony.out_cubic(e),0.1)
				prize.rotation.y += delta*(10.0*(1.0-e)+0.7)
			cam_goal_pos = Vector3(0,1.6,6.6)
			cam_goal_look = Vector3(0,1.15,1.0)
			if pt > 1.1:
				phase = "done"
				machine.visible = false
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
