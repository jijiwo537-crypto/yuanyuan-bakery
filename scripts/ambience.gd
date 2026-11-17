class_name Ambience
extends Node3D
## Evening atmosphere, lit the way a cosy restaurant is: pendants over the
## counter, soft lights over the kitchen, the oven's glow, a candle on every
## table, standing floor lamps, and street lamps outside.

var level = 0.0
var target = 0.0
var candles: Array = []
var t = 0.0
var dark_state = false

var shop: BakeryWorld

func build(world: BakeryWorld) -> void:
	shop = world
	for table in world.tables: add_candle(table)
	build_lamps(world)

## A candle jar for one table (also called when an expansion adds a table).
func add_candle(table: Vector3) -> void:
	var world = shop
	if true:
		var jar = Node3D.new()
		jar.position = table+Vector3(0.24,0.68,0.16)
		add_child(jar)
		var glass = world.cylinder(jar,Vector3(0,0.05,0),0.055,0.1,"f3b46a")
		var gm = StandardMaterial3D.new()
		gm.albedo_color = Color(1.0,0.78,0.5,0.55)
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.emission_enabled = true
		gm.emission = Color(1.0,0.6,0.3)
		gm.emission_energy_multiplier = 0.0
		glass.material_override = gm
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var flame = MeshInstance3D.new()
		var fs = SphereMesh.new()
		fs.radius = 0.022
		fs.height = 0.07
		flame.mesh = fs
		flame.position = Vector3(0,0.11,0)
		var fm = StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color(1.0,0.85,0.5)
		flame.material_override = fm
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jar.add_child(flame)
		var light = OmniLight3D.new()
		light.position = Vector3(0,0.22,0)
		light.light_color = Color("ffb46b")
		light.omni_range = 2.6
		light.omni_attenuation = 1.4
		light.light_energy = 0.0
		light.shadow_enabled = false
		jar.add_child(light)
		candles.append({"jar":jar,"glass":gm,"flame":flame,"fmat":fm,"light":light,"seed":randf()*10.0})

var spots: Array = []
var lamp_glows: Array = []
var pools: Array = []
var oven_light: SpotLight3D

func spot(pos: Vector3, look: Vector3, color: Color, rng: float, angle: float, peak: float) -> SpotLight3D:
	var l = SpotLight3D.new()
	add_child(l)
	l.position = pos
	l.look_at_from_position(pos,look,Vector3.FORWARD if absf((look-pos).normalized().y) > 0.95 else Vector3.UP)
	l.light_color = color
	l.spot_range = rng
	l.spot_angle = angle
	l.spot_angle_attenuation = 0.8
	l.light_energy = 0.0
	l.shadow_enabled = false
	l.set_meta("peak",peak)
	spots.append(l)
	return l

func glow_mat(color: Color) -> StandardMaterial3D:
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = color
	return m

func build_lamps(world: BakeryWorld) -> void:
	# Pendants over the counter and soft task lights over the kitchen.
	# Pendants light the desserts only: no specular, so the display glass
	# under them shows no bright ring.
	for p in [Vector3(-1.9,2.45,-0.62),Vector3(0.62,2.45,-0.62)]:
		var pendant = spot(p,p+Vector3(0,-1,0),Color("ffc98a"),4.4,50.0,3.2)
		pendant.light_specular = 0.0
		pendant.light_cull_mask = 0xFFFFF & ~BakeryWorld.GLASS_LAYER
	# Wall sconces along the back of the work area.
	for x in [-4.6,-2.6,2.9,4.9]:
		var at = Vector3(x,2.25,-5.22)
		var sconce = Node3D.new()
		sconce.position = at
		add_child(sconce)
		world.box(sconce,Vector3(0,0,-0.02),Vector3(0.1,0.18,0.03),"b08a4a")
		var arm = world.cylinder(sconce,Vector3(0,0.02,0.08),0.015,0.16,"b08a4a")
		arm.rotation.x = PI/2
		var shade = world.cylinder(sconce,Vector3(0,0.06,0.17),0.07,0.13,"fff1d8",0.1)
		shade.material_override = glow_mat(Color("fff1d8"))
		lamp_glows.append(shade)
		# Every sconce washes its stretch of wall and shelves with warm light.
		var wash = MeshInstance3D.new()
		var quad = PlaneMesh.new()
		quad.size = Vector2(2.6,2.6)
		wash.mesh = quad
		wash.rotation.x = PI/2
		wash.position = at+Vector3(0,-0.25,0.05)
		var wm = ShaderMaterial.new()
		wm.shader = preload("res://shaders/light_pool.gdshader")
		wash.material_override = wm
		wash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(wash)
		pools.append(wm)
		if x in [-4.6,2.9]:
			var l = spot(at+Vector3(0,0.0,0.25),at+Vector3(0.5 if x < 0 else 0.0,-1.6,1.8),Color("ffcf96"),5.2,78.0,2.4)
			l.light_specular = 0.2
	# The far corner by the coffee counter gets its own hanging lantern.
	var corner = Vector3(5.75,2.55,-4.25)
	var corner_lamp = Node3D.new()
	corner_lamp.position = corner
	add_child(corner_lamp)
	world.cylinder(corner_lamp,Vector3(0,0.42,0),0.008,0.7,"3a2d28")
	world.cylinder(corner_lamp,Vector3(0,0.1,0),0.11,0.03,"b08a4a")
	var bulb = world.cylinder(corner_lamp,Vector3(0,-0.02,0),0.09,0.2,"fff1d8",0.07)
	bulb.material_override = glow_mat(Color("fff1d8"))
	lamp_glows.append(bulb)
	world.cylinder(corner_lamp,Vector3(0,-0.14,0),0.06,0.03,"b08a4a")
	var corner_light = spot(corner+Vector3(0,-0.1,0),corner+Vector3(-0.15,-1.6,0.1),Color("ffc98a"),4.6,88.0,2.7)
	corner_light.light_specular = 0.15
	pools.append(make_pool(world,Vector3(5.6,1.31,-4.3)-Vector3(0,0.03,0),2.2))
	# The oven's glow spills out across the floor in front of it.
	oven_light = spot(Vector3(3.0,0.75,-0.55),Vector3(3.0,0.0,1.4),Color("ff8a3c"),3.6,52.0,1.6)
	# Standing floor lamps.
	for p in BakeryWorld.FLOOR_LAMPS:
		var lamp = Node3D.new()
		lamp.position = p
		add_child(lamp)
		world.cylinder(lamp,Vector3(0,0.03,0),0.2,0.05,"3a2d28")
		world.cylinder(lamp,Vector3(0,0.85,0),0.02,1.65,"3a2d28")
		var shade = world.cylinder(lamp,Vector3(0,1.72,0),0.2,0.32,"fff1d8",0.13)
		shade.material_override = glow_mat(Color("fff1d8"))
		lamp_glows.append(shade)
		# Mobile allows eight spots per mesh: the lamp nearest the camera keeps
		# its glow and pool of light but lends its real light to the kitchen corner.
		if p.z < 5.0 or p.x < 0: spot(p+Vector3(0,1.62,0),p+Vector3(0,0,0.01),Color("ffc68a"),3.4,62.0,1.4)
		pools.append(make_pool(world,p,1.6 if p.z < 5.0 or p.x < 0 else 2.4))
	# Street lamps outside along the paths.
	for p in [Vector3(-9.3,0.0,1.6),Vector3(-9.3,0.0,4.6),Vector3(7.8,0.0,-3.0),Vector3(7.8,0.0,3.2)]:
		var post = Node3D.new()
		post.position = p
		add_child(post)
		world.cylinder(post,Vector3(0,0.1,0),0.12,0.2,"2f4a43")
		world.cylinder(post,Vector3(0,1.3,0),0.045,2.5,"2f4a43")
		world.cylinder(post,Vector3(0,2.62,0),0.16,0.08,"2f4a43",0.1)
		var lantern = world.cylinder(post,Vector3(0,2.42,0),0.12,0.3,"fff1d0",0.14)
		lantern.material_override = glow_mat(Color("fff1d0"))
		lamp_glows.append(lantern)
		world.cylinder(post,Vector3(0,2.24,0),0.15,0.06,"2f4a43")
		pools.append(make_pool(world,p,3.2))

func make_pool(world: BakeryWorld, at: Vector3, size: float) -> ShaderMaterial:
	var mi = MeshInstance3D.new()
	var plane = PlaneMesh.new()
	plane.size = Vector2(size,size)
	mi.mesh = plane
	mi.position = at+Vector3(0,0.03,0)
	var m = ShaderMaterial.new()
	m.shader = preload("res://shaders/light_pool.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return m

func update_lamps() -> void:
	for l in spots:
		var flick = 1.0
		if l == oven_light: flick = 0.85+0.1*sin(t*7.0)+0.05*sin(t*17.0)
		l.light_energy = level*float(l.get_meta("peak"))*flick
	# The glow colours only change with the level, not every frame.
	if absf(level-shown_level) < 0.002: return
	shown_level = level
	var on = Color("fff1d0").lerp(Color("ffd08a")*2.2,level)
	for g in lamp_glows: g.material_override.albedo_color = on
	for p in pools: p.set_shader_parameter("level",level)

var shown_level = -1.0

func set_level(v: float) -> void:
	target = clampf(v,0,1)

func _process(delta: float) -> void:
	t += delta
	# Lights warm up gradually rather than switching on.
	level = move_toward(level,target,delta*0.25)
	# Lights stay in the scene at all times and only their energy changes:
	# switching a light (or the first flame) on mid-day made the renderer
	# build new pipelines on the spot, a visible stutter on the phone.
	if level <= 0.001 and target <= 0.001:
		if not dark_state:
			update_lamps()
			for c in candles:
				c.light.light_energy = 0.0
				c.glass.emission_energy_multiplier = 0.0
				c.flame.scale = Vector3.ONE*0.001
			dark_state = true
		return
	dark_state = false
	update_lamps()
	for c in candles:
		var flicker = 0.85+0.1*sin(t*9.0+c.seed)+0.05*sin(t*23.0+c.seed*3.0)
		c.light.light_energy = level*1.05*flicker
		c.glass.emission_energy_multiplier = level*1.6*flicker
		c.flame.scale = Vector3(1.0,0.9+0.25*flicker,1.0)*maxf(0.001,smoothstep(0.03,0.2,level)*level)
		c.fmat.albedo_color = Color(1.0,0.8,0.45)*(1.0+2.5*level*flicker)
