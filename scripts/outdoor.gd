class_name Outdoor
extends Node3D
## Everything outside the shop window, plus the light of the day:
## grass that sways blade by blade, petals and leaves drifting down from the
## real tree crowns, butterflies, hopping birds, neighbours strolling past,
## rain, snow, sunbeam motes and evening fireflies. `set_daytime` and
## `set_weather` drive the sun, ambient light, sky and the window view.

var world: BakeryWorld
var data: Dictionary
var grass_mat: ShaderMaterial
var drift: MultiMesh
var drifters: Array = []
var butterflies: Array = []
var birds: Array = []
var strollers: Array = []
var stroll_timer = 3.0
var daytime = 0.3
var weather = "sunny"
var weather_amount = 0.0
var t = 0.0
var light_tick = 0.0
var reduced = false
var lanes: Array = []
var overlay: ColorRect
var fireflies: Array = []
var night_level = 0.0

## Fireflies drift over the lawns the camera can see and along the stream.
func random_firefly_spot() -> Vector3:
	var zones = [Rect2(-14.5,-7,5,9),Rect2(-16,-12,8,5),Rect2(8,-13,6,6),Rect2(7.6,-8,2.6,14)]
	var z: Rect2 = zones.pick_random()
	return Vector3(randf_range(z.position.x,z.end.x),randf_range(0.3,1.6),randf_range(z.position.y,z.end.y))
const DRIFT_MAX = 700

func build(w: BakeryWorld) -> void:
	world = w
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/outdoor.json"))
	build_drift()
	for i in range(4): butterflies.append(make_butterfly(i))
	for i in range(46): fireflies.append({"p":random_firefly_spot(),"v":Vector3.ZERO,"phase":randf()*TAU,"seed":randf()})
	for i in range(4): birds.append(make_bird(i))
	# Neighbours stroll along the lawn behind the shop, clear of the stream
	# on the left; the right side is kept clear so nobody walks through the railing.
	lanes = [
		[Vector3(-16.0,0.0,-11.6),Vector3(14.0,0.0,-12.4)],
	]
	for lane in lanes:
		for p in lane: p.y = ground_at(p)

func ground_at(p: Vector3) -> float:
	var best = 0.05
	var d = INF
	for q in data.paths:
		var dd = Vector2(q[0]-p.x,q[2]-p.z).length_squared()
		if dd < d: d = dd; best = q[1]
	return best+0.02

# ---------------------------------------------------------------- grass
func blade_tuft() -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in range(4):
		var yaw = b*1.7
		var lean = Vector3(cos(yaw),0,sin(yaw))*0.06
		var side = Vector3(-sin(yaw),0,cos(yaw))
		var height = 0.42+0.22*((b*37)%5)/4.0
		var width = 0.06
		var off = Vector3(cos(yaw*2.3),0,sin(yaw*2.3))*0.05
		var pts = []
		for k in range(4):
			var h = float(k)/3.0
			var w = width*(1.0-h*0.85)
			pts.append([off+lean*h*h+Vector3(0,height*h,0)-side*w,h])
			pts.append([off+lean*h*h+Vector3(0,height*h,0)+side*w,h])
		for k in range(3):
			var a = pts[k*2]; var b2 = pts[k*2+1]; var c = pts[k*2+2]; var d = pts[k*2+3]
			for v in [a,b2,c,b2,d,c]:
				st.set_uv(Vector2(0,v[1]))
				st.set_normal(Vector3.UP)
				st.add_vertex(v[0])
	return st.commit()

func build_grass() -> void:
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = blade_tuft()
	var pts: Array = data.grass
	var per = 5
	mm.instance_count = pts.size()*per
	var rng = RandomNumberGenerator.new()
	rng.seed = 11
	var palette = [Color("78ad55"),Color("8fbf5f"),Color("6a9f4f"),Color("a3c96a")]
	var n = 0
	for p in pts:
		for k in range(per):
			var pos = Vector3(p[0]+rng.randf_range(-0.22,0.22),p[1]-0.01,p[2]+rng.randf_range(-0.22,0.22))
			var s = rng.randf_range(0.75,1.35)
			var basis = Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3.ONE*s)
			mm.set_instance_transform(n,Transform3D(basis,pos))
			var ground = Color(p[3],p[4],p[5])
			mm.set_instance_color(n,palette[rng.randi()%palette.size()].lerp(ground*1.8,0.2))
			n += 1
	var inst = MultiMeshInstance3D.new()
	inst.multimesh = mm
	grass_mat = ShaderMaterial.new()
	grass_mat.shader = preload("res://shaders/grass.gdshader")
	inst.material_override = grass_mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)

# ---------------------------------------------------------------- drifting sprites
func build_drift() -> void:
	drift = MultiMesh.new()
	drift.transform_format = MultiMesh.TRANSFORM_3D
	drift.use_colors = true
	drift.use_custom_data = true
	var q = QuadMesh.new()
	q.size = Vector2(1,1)
	drift.mesh = q
	drift.instance_count = DRIFT_MAX
	drift.visible_instance_count = 0
	var inst = MultiMeshInstance3D.new()
	inst.multimesh = drift
	var m = ShaderMaterial.new()
	m.shader = preload("res://shaders/fx_sprite.gdshader")
	inst.material_override = m
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.custom_aabb = AABB(Vector3(-40,-5,-40),Vector3(80,30,80))
	add_child(inst)

func add_drift(kind: int, pos: Vector3, vel: Vector3, life: float, size: float, color: Color, extra: Dictionary = {}) -> void:
	if drifters.size() >= DRIFT_MAX: return
	var d = {"k":kind,"p":pos,"v":vel,"life":life,"max":life,"s":size,"c":color,"axis":Vector3(randf_range(-1,1),randf_range(-1,1),randf_range(-1,1)).normalized(),"spin":randf_range(1.5,4.0),"phase":randf()*TAU,"rot":0.0}
	d.merge(extra,true)
	drifters.append(d)

func spawn_ambient(delta: float) -> void:
	var canopy: Array = data.canopy
	var calm = 1.0 if weather == "sunny" else 0.4
	# Petals and leaves from real tree crowns.
	if not canopy.is_empty() and randf() < delta*7.0*calm:
		var c = canopy.pick_random()
		var pink = int(c[3]) == 1
		var color = [Color("ffc4d6"),Color("ffb0c8"),Color("fff0f4")].pick_random() if pink else [Color("8fbf5f"),Color("b8c95a"),Color("e3b453")].pick_random()
		add_drift(WorldFX.PETAL if pink else WorldFX.LEAF,Vector3(c[0],c[1],c[2]),Vector3(0.25,-0.45,0.05),9.0,0.11 if pink else 0.15,color,{"ground":0.05})
	match weather:
		"rain":
			for i in range(int(delta*260*weather_amount)+1):
				var p = random_outdoor(5.0)
				add_drift(WorldFX.RAIN,p,Vector3(0.6,-11.0,0.2),0.8,0.16,Color(0.85,0.9,1.0,0.55),{"ground":0.05,"splash":true})
		"snow":
			for i in range(int(delta*70*weather_amount)+1):
				var p = random_outdoor(5.0)
				add_drift(WorldFX.SNOW,p,Vector3(0.2,-0.6,0.05),12.0,randf_range(0.06,0.11),Color(1,1,1,0.95),{"ground":0.05,"float_snow":true})

func random_outdoor(height: float) -> Vector3:
	for i in range(8):
		var p = Vector3(randf_range(-15,15),height+randf()*2.0,randf_range(-10,12))
		if absf(p.x) > 7.4 or p.z < -6.2 or p.z > 6.5: return p
	return Vector3(9,height,0)

func step_drift(delta: float) -> void:
	var n = 0
	var keep: Array = []
	var wind = Vector3(0.35+0.25*sin(t*0.4),0,0.08)
	for d in drifters:
		d.life -= delta
		if d.life <= 0: continue
		d.phase += delta
		match d.k:
			WorldFX.PETAL,WorldFX.LEAF:
				if d.p.y > d.ground:
					d.p += (d.v+wind+Vector3(sin(d.phase*1.7)*0.35,sin(d.phase*2.3)*0.12,cos(d.phase*1.3)*0.2))*delta
					d.rot += d.spin*delta
				else:
					d.life = minf(d.life,1.2)
			WorldFX.RAIN:
				d.p += d.v*delta
				if d.p.y < d.ground:
					d.life = 0
					if randf() < 0.3: add_drift(WorldFX.PUFF,Vector3(d.p.x,d.ground+0.03,d.p.z),Vector3(0,0.3,0),0.25,0.1,Color(0.9,0.95,1,0.4))
			WorldFX.SNOW:
				if d.p.y > d.ground:
					d.p += (d.v+wind*0.6+Vector3(sin(d.phase*1.2+d.s*50)*0.25,0,cos(d.phase)*0.15))*delta
				else: d.life = minf(d.life,2.0)
			_:
				d.p += (d.v+Vector3(sin(d.phase*0.9)*0.05,sin(d.phase*1.3)*0.04,0))*delta
		keep.append(d)
		var k = d.life/d.max
		var c: Color = d.c
		c.a *= minf(1.0,k*3.0)*minf(1.0,(d.max-d.life)*3.0)
		if d.has("blink"): c.a *= 0.4+0.6*maxf(0,sin(d.phase*3.0))
		var basis: Basis
		if d.k == WorldFX.PETAL or d.k == WorldFX.LEAF: basis = Basis(d.axis,d.rot).scaled(Vector3.ONE*d.s)
		else: basis = Basis.IDENTITY.scaled(Vector3.ONE*d.s)
		drift.set_instance_transform(n,Transform3D(basis,d.p))
		drift.set_instance_color(n,c)
		drift.set_instance_custom_data(n,Color(d.k,d.rot,0,0))
		n += 1
	drifters = keep
	# Fireflies: a soft yellow-green glow that pulses slowly as they wander.
	night_level = move_toward(night_level,smoothstep(0.8,0.95,daytime)*(0.3 if weather == "rain" else 1.0),delta*0.3)
	if night_level > 0.01:
		for f in fireflies:
			if n >= DRIFT_MAX: break
			f.phase += delta
			var wander = Vector3(sin(f.phase*0.7+f.seed*20.0),sin(f.phase*1.1+f.seed*9.0)*0.5,cos(f.phase*0.6+f.seed*13.0))
			f.v = f.v.lerp(wander*0.45,delta*0.8)
			f.p += f.v*delta
			f.p.y = clampf(f.p.y,0.25,2.2)
			if randf() < delta*0.05: f.p = random_firefly_spot()
			var glow = pow(maxf(0.0,sin(f.phase*(1.4+f.seed)+f.seed*30.0)),3.0)
			drift.set_instance_transform(n,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*(0.16+0.12*glow)),f.p))
			drift.set_instance_color(n,Color(0.85,1.0,0.45,night_level*(0.25+0.75*glow)))
			drift.set_instance_custom_data(n,Color(WorldFX.MOTE,0,0,0))
			n += 1
	drift.visible_instance_count = n

# ---------------------------------------------------------------- creatures
func toon(hex: String) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = preload("res://shaders/storybook.gdshader")
	m.set_shader_parameter("pigment",Color(hex))
	return m

func make_butterfly(i: int) -> Dictionary:
	var root = Node3D.new()
	add_child(root)
	var colors = ["ffd1e1","fff0a8","cfe8ff","ffffff","e9d4ff"]
	var wing_mat = ShaderMaterial.new()
	wing_mat.shader = preload("res://shaders/fx_sprite.gdshader")
	var wings = []
	for side in [-1,1]:
		var pivot = Node3D.new()
		root.add_child(pivot)
		var mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		var q = QuadMesh.new()
		mm.mesh = q
		mm.instance_count = 1
		mm.set_instance_transform(0,Transform3D(Basis(Vector3.UP,0).rotated(Vector3.RIGHT,-PI/2).scaled(Vector3.ONE*0.16),Vector3(0.08*side,0,0)))
		mm.set_instance_color(0,Color(colors[i%colors.size()]))
		mm.set_instance_custom_data(0,Color(WorldFX.HEART,PI*0.5*side,0,0))
		var inst = MultiMeshInstance3D.new()
		inst.multimesh = mm
		inst.material_override = wing_mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(inst)
		wings.append([pivot,side])
	root.position = random_firefly_spot()
	return {"node":root,"wings":wings,"target":root.position,"phase":randf()*TAU,"rest":0.0}

func make_bird(i: int) -> Dictionary:
	var root = Node3D.new()
	add_child(root)
	var body = Node3D.new()
	root.add_child(body)
	var tones = [["8b6a4f","f0d9bd"],["5f6f7f","f2e6d4"],["a0533d","f6e2c8"],["6d7a4d","efe6c2"]][i%4]
	var parts = []
	for spec in [[Vector3(0,0.1,0),Vector3(0.16,0.13,0.2),tones[0]],[Vector3(0,0.09,0.03),Vector3(0.12,0.1,0.12),tones[1]],[Vector3(0,0.2,0.08),Vector3(0.11,0.1,0.1),tones[0]],[Vector3(0,0.06,-0.12),Vector3(0.06,0.03,0.12),tones[0]]]:
		var s = SphereMesh.new(); s.radius = 0.5; s.height = 1.0; s.radial_segments = 10; s.rings = 6
		var m = MeshInstance3D.new(); m.mesh = s; m.position = spec[0]; m.scale = spec[1]; m.material_override = toon(spec[2]); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(m)
	var beak = CylinderMesh.new(); beak.top_radius = 0.0; beak.bottom_radius = 0.018; beak.height = 0.05
	var b = MeshInstance3D.new(); b.mesh = beak; b.rotation_degrees.x = 90; b.position = Vector3(0,0.2,0.15); b.material_override = toon("f0a43a")
	body.add_child(b)
	for side in [-1,1]:
		var eye = SphereMesh.new(); eye.radius = 0.012; eye.height = 0.024
		var e = MeshInstance3D.new(); e.mesh = eye; e.position = Vector3(0.04*side,0.215,0.115); e.material_override = toon("1f1714")
		body.add_child(e)
	var g = data.grass.pick_random() if not data.grass.is_empty() else [-9,0,2]
	root.position = Vector3(g[0],g[1],g[2])
	root.scale = Vector3.ONE*1.3
	return {"node":root,"body":body,"timer":randf_range(0.5,2.0),"mode":"idle","from":root.position,"to":root.position,"k":0.0}

func step_creatures(delta: float) -> void:
	var active = weather == "sunny" and daytime < 0.82
	for b in butterflies:
		var node: Node3D = b.node
		node.visible = active
		if not active: continue
		b.phase += delta
		var flap = sin(b.phase*(18.0 if b.rest <= 0 else 3.0))
		for w in b.wings: w[0].rotation.z = (0.2+0.9*(flap*0.5+0.5))*w[1]
		if b.rest > 0:
			b.rest -= delta
			continue
		var dir: Vector3 = b.target-node.position
		if dir.length() < 0.3:
			var spot = random_firefly_spot()
			b.target = Vector3(spot.x,randf_range(0.4,1.4),spot.z)
			if randf() < 0.3: b.rest = randf_range(1,3)
		node.position += dir.normalized()*delta*0.9+Vector3(0,sin(b.phase*7.0)*0.6*delta,0)
		node.rotation.y = lerp_angle(node.rotation.y,atan2(dir.x,dir.z),delta*3)
	for b in birds:
		var node: Node3D = b.node
		b.timer -= delta
		match b.mode:
			"idle":
				b.body.rotation.x = lerpf(b.body.rotation.x,0.0,delta*8)
				if b.timer <= 0:
					var r = randf()
					if r < 0.45:
						b.mode = "peck"; b.timer = 0.5
					elif r < 0.9:
						b.mode = "hop"; b.k = 0.0; b.from = node.position
						var a = randf()*TAU
						b.to = node.position+Vector3(cos(a),0,sin(a))*randf_range(0.2,0.45)
					else:
						b.mode = "fly"; b.k = 0.0; b.from = node.position
						var g = data.grass.pick_random()
						b.to = Vector3(g[0],g[1],g[2])
			"peck":
				b.body.rotation.x = 0.7*absf(sin((0.5-b.timer)*PI*4.0))
				if b.timer <= 0: b.mode = "idle"; b.timer = randf_range(0.4,2.0)
			"hop":
				b.k += delta*3.5
				var k = minf(b.k,1.0)
				node.position = b.from.lerp(b.to,k)+Vector3(0,sin(k*PI)*0.12,0)
				var d: Vector3 = b.to-b.from
				node.rotation.y = atan2(d.x,d.z)
				if b.k >= 1.0: b.mode = "idle"; b.timer = randf_range(0.3,1.5)
			"fly":
				b.k += delta*0.35
				var k = minf(b.k,1.0)
				var dist = b.from.distance_to(b.to)
				node.position = b.from.lerp(b.to,k)+Vector3(0,sin(k*PI)*minf(3.0,dist*0.4),0)
				var d: Vector3 = b.to-b.from
				node.rotation.y = atan2(d.x,d.z)
				b.body.rotation.z = sin(t*30.0)*0.3
				if b.k >= 1.0: b.mode = "idle"; b.timer = randf_range(0.5,2.0); b.body.rotation.z = 0

func step_strollers(delta: float) -> void:
	stroll_timer -= delta
	strollers = strollers.filter(func(s): return is_instance_valid(s))
	# 橘子 can't resist a butterfly: stop, reach up and jump. Never catches one.
	for actor in strollers:
		if actor.get_meta("kind","") != "orange" or actor.chase_time > 0 or actor.get_meta("chase_cool",0.0) > 0:
			actor.set_meta("chase_cool",maxf(0,actor.get_meta("chase_cool",0.0)-delta))
			continue
		for b in butterflies:
			var bp: Vector3 = b.node.global_position
			if b.node.visible and Vector2(bp.x-actor.position.x,bp.z-actor.position.z).length() < 1.8:
				actor.chase(b.node)
				actor.set_meta("chase_cool",6.0)
				# The butterfly flutters up and away just in time.
				b.target = bp+Vector3(randf_range(-2.5,2.5),1.4,randf_range(-2.5,2.5))
				b.rest = 0.0
				break
	# Every so often a butterfly drifts toward the lane where neighbours walk.
	if randf() < delta*0.08 and not butterflies.is_empty():
		var lane: Array = lanes[0]
		butterflies.pick_random().target = lane[0].lerp(lane[1],randf())+Vector3(randf_range(-0.6,0.6),1.0,0)
	if stroll_timer <= 0 and strollers.size() < 3:
		stroll_timer = randf_range(5.0,11.0)
		var lane: Array = lanes.pick_random()
		var a: Vector3 = lane[0]
		var b: Vector3 = lane[1]
		if randf() < 0.5: var tmp = a; a = b; b = tmp
		# Never someone who is already in the shop or already out walking.
		var taken: Array = world.kinds_on_screen()
		for other in strollers: if is_instance_valid(other): taken.append(other.get_meta("kind",""))
		for g in world.game_state_guests(): taken.append(g)
		var kinds = world.guest_kinds().filter(func(k): return not taken.has(k))
		if kinds.is_empty(): return
		var kind: String = kinds.pick_random()
		var model = world.character(kind,"")
		world.paint_model(model)
		var actor = GuestActor.new()
		actor.setup(world,model,kind)
		actor.set_meta("kind",kind)
		actor.stroll = true
		actor.ground_y = a.y
		actor.position = a
		actor.scale = Vector3.ONE*0.92
		actor.footstep.connect(func(at): if is_instance_valid(world.fx) and weather != "snow": world.fx.dust(at,2))
		add_child(actor)
		actor.enter([b],{},0.0)
		strollers.append(actor)

# ---------------------------------------------------------------- light & weather
func set_weather(kind: String) -> void:
	weather = kind
	weather_amount = 0.0

func set_daytime(v: float) -> void:
	daytime = clampf(v,0,1)

## Light keyframes across the working day (0 = opening, 1 = closing):
## [time, sun colour, sun energy, pitch, yaw, ambient colour, ambient energy, sky top, sky horizon]
const LIGHT_KEYS = [
	[0.00,Color("ffd9b8"),1.35,-13.0,-97.0, Color("e6dbe4"),0.50,Color("9fc6e8"),Color("ffe2c4")],
	[0.22,Color("fff2df"),1.75,-26.0,-102.0,Color("dfe7e4"),0.50,Color("8ec3e6"),Color("fdeccf")],
	[0.45,Color("fff7ea"),1.90,-36.0,-108.0,Color("e2ebe8"),0.50,Color("86bfe6"),Color("fbf0dc")],
	[0.62,Color("ffe2ac"),1.75,-24.0,-113.0,Color("efe2cd"),0.48,Color("9cc2de"),Color("ffdcaa")],
	[0.74,Color("ffac66"),1.40,-11.0,-118.0,Color("f3cdb4"),0.44,Color("e9a58c"),Color("ffb26a")],
	[0.83,Color("ff8a5c"),0.55,-4.0,-122.0, Color("c8b4d8"),0.38,Color("7b7ec6"),Color("f29a86")],
	[0.91,Color("8c9cf0"),0.10,-1.0,-125.0, Color("7088c8"),0.33,Color("3f4f9a"),Color("7d86c9")],
	[1.00,Color("5e6cc0"),0.00,0.0,-127.0,  Color("4a5a98"),0.28,Color("1a2456"),Color("33407a")],
]
var light_state := {}
## Set while the mini-game or an achievement plays: the day light waits.
var hold_light = false
var WEB := OS.has_feature("web")

func sample_keys(d: float) -> Array:
	var i = 0
	while i < LIGHT_KEYS.size()-2 and d > LIGHT_KEYS[i+1][0]: i += 1
	var a = LIGHT_KEYS[i]
	var b = LIGHT_KEYS[i+1]
	var k = clampf((d-a[0])/(b[0]-a[0]),0,1)
	# Browsers: ease in and out of every keyframe, so the light never turns
	# a corner (dusk used to change course abruptly at each key).
	if WEB: k = k*k*(3.0-2.0*k)
	var out = [d]
	for j in range(1,a.size()):
		if a[j] is Color: out.append((a[j] as Color).lerp(b[j],k))
		else: out.append(lerpf(a[j],b[j],k))
	return out

## Eases every lit value toward the keyframes so the day drifts imperceptibly.
const WEB_EASE = 0.45
func eased(key: String, value, delta: float, rate: float = 1.2):
	if WEB: rate = minf(rate,WEB_EASE)
	if not light_state.has(key): light_state[key] = value
	var w = 1.0-exp(-delta*rate)
	light_state[key] = light_state[key].lerp(value,w) if value is Color else lerpf(light_state[key],value,w)
	return light_state[key]

## Values sent to the renderer last time. A light, sky or shader value is only
## re-sent when it has changed by a visible amount: re-sending ~30 of them
## ten times a second (sun angle included, which re-renders its shadows) made
## the day's light changes cost frames for no visible difference.
var sent := {}

func changed(key: String, value, eps: float) -> bool:
	if sent.has(key):
		var old = sent[key]
		var diff = 0.0
		if value is Color: diff = maxf(maxf(absf(value.r-old.r),absf(value.g-old.g)),maxf(absf(value.b-old.b),absf(value.a-old.a)))
		elif value is Vector3 or value is Vector4: diff = (value-old).abs()[(value-old).abs().max_axis_index()]
		elif value is bool: diff = 0.0 if value == old else 1.0
		else: diff = absf(float(value)-float(old))
		if diff < eps: return false
	sent[key] = value
	return true

func put(obj: Object, prop: String, value) -> void:
	if obj == null: return
	var eps = 0.15 if prop == "rotation_degrees" else 0.004
	# Browsers: every frame, in steps too small to see; the sun (and so the
	# shadows) glide instead of ticking.
	if WEB: eps = 0.004 if prop == "rotation_degrees" else 0.0015
	if changed(str(obj.get_instance_id())+prop,value,eps): obj.set(prop,value)

func put_param(mat: Object, param: String, value) -> void:
	if mat == null: return
	if changed(str(mat.get_instance_id())+param,value,0.0015 if WEB else 0.004): mat.set_shader_parameter(param,value)

func apply_light(delta: float) -> void:
	weather_amount = move_toward(weather_amount,1.0,delta*0.3)
	var d = daytime
	var key = sample_keys(d)
	var sun_col: Color = key[1]
	var energy: float = key[2]
	var pitch: float = key[3]
	var yaw: float = key[4]
	var amb: Color = key[5]
	var amb_e: float = key[6]
	var sky_top: Color = key[7]
	var sky_h: Color = key[8]
	var gloom = 0.0 if weather == "sunny" else 0.45*weather_amount
	if weather == "rain":
		sun_col = sun_col.lerp(Color("b9c6d6"),gloom); sky_top = sky_top.lerp(Color("8d9aab"),gloom*1.4); sky_h = sky_h.lerp(Color("aeb8c4"),gloom*1.4)
	if weather == "snow":
		sun_col = sun_col.lerp(Color("e6eefc"),gloom); amb = amb.lerp(Color("e6eef8"),gloom*0.6); sky_top = sky_top.lerp(Color("cfd9e6"),gloom*1.4); sky_h = sky_h.lerp(Color("eef2f7"),gloom*1.4)
	energy *= 1.0-gloom*0.55
	sun_col = eased("sun_col",sun_col,delta)
	energy = eased("energy",energy,delta)
	pitch = eased("pitch",pitch,delta)
	yaw = eased("yaw",yaw,delta)
	amb = eased("amb",amb,delta)
	amb_e = eased("amb_e",amb_e,delta)
	sky_top = eased("sky_top",sky_top,delta)
	sky_h = eased("sky_h",sky_h,delta)
	put(world.sun,"light_color",sun_col)
	# Web: lit areas a touch softer, shade a touch lifted.
	put(world.sun,"light_energy",energy*(0.93 if WEB else 1.0))
	# The sun stays on at night (energy 0): toggling it rebuilt pipelines.
	put(world.sun,"rotation_degrees",Vector3(pitch,yaw,0))
	put(world.env,"ambient_light_color",amb)
	put(world.env,"ambient_light_energy",(amb_e+gloom*0.12)*(1.1 if WEB else 1.0))
	put(world.env,"background_color",sky_h.lerp(sky_top,0.5).darkened(0.3))
	# Window beams use the sun's real direction, colour and height.
	# Sunbeams are real geometry swept along the sun's own direction; the old
	# screen-space haze is switched off.
	if world.atmosphere: put_param(world.atmosphere,"sun_strength",0.0)
	# Sunlight still enters through the windows (real shadows); no fake beams.
	if world.shafts: world.shafts.visible = false
	var night = smoothstep(0.8,1.0,d)
	var water = sky_h.lerp(sky_top,0.4)
	if changed("water",Vector4(water.r,water.g,water.b,night),0.004):
		if world.river: world.river.set_light(water,night)
		if world.lake: world.lake.set_light(water,night)
	var wm: ShaderMaterial = world.window_material
	if wm:
		put_param(wm,"sky_top",sky_top)
		put_param(wm,"sky_horizon",sky_h)
		put_param(wm,"lawn",Color("82b85a").lerp(Color("3d4f6e"),night*0.85).lerp(Color("c98a52"),smoothstep(0.66,0.8,d)*(1.0-night)*0.35))
		put_param(wm,"light_tint",sun_col.lerp(Color.WHITE,0.4).lerp(Color("8a9ae0"),night))
		put_param(wm,"brightness",lerpf(1.0,0.5,night))
		put_param(wm,"night",night)
		put_param(wm,"rain",weather_amount if weather == "rain" else 0.0)
		put_param(wm,"snow",weather_amount if weather == "snow" else 0.0)
	# Colour grade: golden afternoon warms, blue hour cools, rain mutes.
	var golden = smoothstep(0.58,0.74,d)*(1.0-smoothstep(0.8,0.9,d))
	var blue = smoothstep(0.82,0.95,d)
	put(world.env,"adjustment_enabled",true)
	put(world.env,"adjustment_saturation",eased("sat",1.0+0.2*golden+0.08*blue-0.25*(gloom if weather == "rain" else 0.0),delta))
	put(world.env,"adjustment_contrast",eased("con",1.0+0.05*golden+0.05*blue,delta))
	put(world.env,"adjustment_brightness",eased("bri",1.0-0.2*blue-0.12*(gloom if weather == "rain" else 0.0)+0.05*(gloom if weather == "snow" else 0.0),delta))
	if overlay:
		put_param(overlay.material,"rain",weather_amount if weather == "rain" else 0.0)
		put_param(overlay.material,"snow",weather_amount if weather == "snow" else 0.0)
	# Evening: lots of small warm lights instead of the big pendants.
	if world.ambience: world.ambience.set_level(smoothstep(0.7,0.92,d)+(0.35*gloom if weather == "rain" else 0.0))
	# The pendant shades glow when the evening lights come on.
	var lights_on = smoothstep(0.7,0.92,d)
	if changed("lamps",lights_on,0.003):
		for lamp in world.lamp_materials: lamp.set_shader_parameter("lamp",float(lamp.get_meta("base_lamp",0.6))+1.4*lights_on)

func _process(delta: float) -> void:
	t += delta
	light_tick += delta
	# Browsers keep the light moving while baking too: holding it made the
	# shop jump to a later hour the moment a dish was done.
	if WEB and light_tick > 0.0:
		apply_light(light_tick)
		light_tick = 0.0
	elif light_tick >= 0.1 and not hold_light:
		apply_light(light_tick)
		light_tick = 0.0
	if not reduced: spawn_ambient(delta)
	step_drift(delta)
	step_creatures(delta)
	step_strollers(delta)
