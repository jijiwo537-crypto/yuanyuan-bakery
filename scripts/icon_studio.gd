class_name IconStudio
extends SubViewport
## One small 3D stage that renders every HUD icon side by side, so coins, stars,
## gifts and desserts are real, lit, ink-outlined models that turn in place.
## Each icon is an AtlasTexture region of this single render target.

const CELL = 192
const EXTRAS = ["coin","star","gift","heart","coin_still","star_still","gold_star","gold_star_dim"]
const COLS = 8
## Two studios share one registry: the dish icons render once and stay put
## (re-rendering a big atlas every other frame made frame times uneven), and
## the six HUD icons keep turning in a small atlas of their own.
static var RECIPE_IDS: Array = []
static var registry := {}
static var instance: IconStudio
var NAMES: Array = []
var spinners: Array[Node3D] = []
var textures := {}
var t = 0.0
var moving = true
var still_frames = 0

static func tex(name: String) -> Texture2D:
	return registry.get(name)

static func recipe(index: int) -> Texture2D:
	return tex(RECIPE_IDS[clampi(index,0,RECIPE_IDS.size()-1)])

## kind "recipes": every dish, rendered once. kind "hud": the turning icons.
func build(world: BakeryWorld, kind: String = "hud") -> void:
	if kind == "hud": instance = self
	NAMES = []
	if kind == "recipes":
		RECIPE_IDS = []
		for r in JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json")).recipes: RECIPE_IDS.append(str(r.id))
		NAMES = RECIPE_IDS.duplicate()
		moving = false
		still_frames = 3
	else:
		NAMES = EXTRAS.duplicate()
	var recipe_count = NAMES.size() if kind == "recipes" else 0
	var rows = int(ceil(float(NAMES.size())/COLS))
	size = Vector2i(CELL*COLS,CELL*rows)
	transparent_bg = true
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	# Redrawn at 30 fps (see _process): the turning icons stay smooth while the
	# GPU gets half the work back for the shop itself.
	render_target_update_mode = SubViewport.UPDATE_ONCE
	var root = Node3D.new()
	add_child(root)
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0,0,0,0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("fff1da")
	e.ambient_light_energy = 0.7
	# Linear keeps the candy colours saturated; AgX would grey them out.
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	root.add_child(env)
	var light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-40,-35,0)
	light.light_energy = 1.35
	root.add_child(light)
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = float(rows)
	camera.rotation_degrees.x = -18
	camera.position = Vector3(0,0.5+sin(deg_to_rad(18))*4.0,cos(deg_to_rad(18))*4.0)
	root.add_child(camera)
	BakeryWorld.InkCamera.install(camera,false,1.15)
	for i in range(NAMES.size()):
		var holder = Node3D.new()
		var col = i%COLS
		var row = i/COLS
		var up = Basis(Vector3.RIGHT,deg_to_rad(-18)).y
		holder.position = Vector3(col-(COLS-1)*0.5,0.5,0)+up*((rows-1)*0.5-row)
		root.add_child(holder)
		var spin = Node3D.new()
		holder.add_child(spin)
		spinners.append(spin)
		if i < recipe_count:
			var tall = i >= 3
			var d = world.dessert(spin,Vector3(0,-0.36 if tall else -0.3,0),i,0.84 if tall else 0.98)
			d.rotation.y = 0.5
		match NAMES[i]:
			"coin","coin_still": make_coin(world,spin)
			"star","star_still": make_star(world,spin)
			"gift": make_gift(world,spin)
			"heart": make_heart(world,spin)
			"gold_star": make_gold_star(spin,false)
			"gold_star_dim": make_gold_star(spin,true)
		var atlas = AtlasTexture.new()
		atlas.atlas = get_texture()
		atlas.region = Rect2((i%COLS)*CELL,(i/COLS)*CELL,CELL,CELL)
		textures[NAMES[i]] = atlas
		registry[NAMES[i]] = atlas
	# Each icon turns as one piece: draw its parts per material in one go
	# (a coin alone was over forty boxes), rendered thirty times a second.
	for spin in spinners: world.batch_static_meshes(spin)

## Gold coin: reeded edge, raised rim, recessed field and an embossed "$".
func make_coin(world: BakeryWorld, spin: Node3D) -> void:
	var face = Node3D.new()
	face.rotation_degrees.x = 90
	spin.add_child(face)
	var body = world.cylinder(face,Vector3.ZERO,0.37,0.11,"ffc93c")
	body.mesh.radial_segments = 48
	body.material_override = gloss("f7b52c")
	for i in range(40):
		var a = TAU*i/40.0
		var ridge = world.box(face,Vector3(cos(a)*0.372,0,sin(a)*0.372),Vector3(0.018,0.1,0.03),"e09a1c")
		ridge.rotation.y = -a
		ridge.material_override = gloss("e8a01f")
	var rim = world.ring(face,Vector3.ZERO,0.33,"ffe27a")
	rim.mesh.ring_segments = 10
	rim.mesh.rings = 48
	rim.scale = Vector3(1,1.75,1)
	rim.material_override = gloss("ffe48a")
	var field = world.cylinder(face,Vector3.ZERO,0.29,0.096,"ffd35c")
	field.mesh.radial_segments = 48
	field.material_override = gloss("ffcf4d")
	for side in [1,-1]:
		var mark = MeshInstance3D.new()
		var text = TextMesh.new()
		text.text = "$"
		text.font = UIKit.bold()
		text.font_size = 64
		text.pixel_size = 0.0068
		text.depth = 0.03
		text.curve_step = 1.0
		mark.mesh = text
		mark.material_override = gloss("fff1a6")
		mark.position = Vector3(0,0.0,0.06*side)
		mark.rotation.y = 0.0 if side == 1 else PI
		spin.add_child(mark)

## The diamond (the game's rare currency): a round brilliant cut — table,
## star and kite facets on the crown, a girdle, and a deep pavilion — with
## flat facets so every face flashes on its own.
func make_star(world: BakeryWorld, spin: Node3D) -> void:
	var gem = MeshInstance3D.new()
	gem.mesh = brilliant_mesh()
	var m = ShaderMaterial.new()
	m.shader = preload("res://shaders/diamond.gdshader")
	gem.material_override = m
	# Mostly side-on, so the crown, girdle and pointed pavilion all read.
	gem.rotation = Vector3(0.06,0.3,0.0)
	gem.position.y = 0.04
	gem.scale = Vector3.ONE*0.92
	spin.add_child(gem)

static var _brilliant: ArrayMesh
static func brilliant_mesh() -> ArrayMesh:
	if _brilliant: return _brilliant
	var n = 8
	var table_r = 0.25
	var table_y = 0.2
	var crown_r = 0.37
	var crown_y = 0.1
	var girdle_r = 0.44
	var girdle_top = 0.02
	var girdle_bot = -0.02
	var pav_mid_r = 0.22
	var pav_mid_y = -0.24
	var culet = Vector3(0,-0.46,0)
	var ring = func(r: float, y: float, count: int, offset: float) -> Array:
		var out = []
		for i in range(count): out.append(Vector3(cos(TAU*(i+offset)/count)*r,y,sin(TAU*(i+offset)/count)*r))
		return out
	var table: Array = ring.call(table_r,table_y,n,0.0)
	var crown: Array = ring.call(crown_r,crown_y,n,0.5)
	var g_top: Array = ring.call(girdle_r,girdle_top,2*n,0.0)
	var g_bot: Array = ring.call(girdle_r,girdle_bot,2*n,0.0)
	var pav: Array = ring.call(pav_mid_r,pav_mid_y,n,0.5)
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri = func(a: Vector3, b: Vector3, c: Vector3):
		var nrm = (b-a).cross(c-a).normalized()
		var centre = (a+b+c)/3.0
		if nrm.dot(centre) < 0.0:
			var tmp = b; b = c; c = tmp
			nrm = -nrm
		# Godot treats clockwise (seen from outside) as the front face.
		for p in [a,c,b]:
			st.set_normal(nrm)
			st.add_vertex(p)
	var top_c = Vector3(0,table_y,0)
	for i in range(n):
		var a: Vector3 = table[i]
		var b: Vector3 = table[(i+1)%n]
		tri.call(top_c,a,b)                         # table
		tri.call(a,b,crown[i])                      # star facets
		var g0: Vector3 = g_top[2*i]
		var g1: Vector3 = g_top[(2*i+1)%(2*n)]
		var g2: Vector3 = g_top[(2*i+2)%(2*n)]
		tri.call(crown[i],g0,g1)                    # upper girdle facets
		tri.call(crown[i],g1,g2)
		tri.call(a,crown[i],g0)                     # kite facets
		tri.call(a,g0,crown[(i+n-1)%n])
	for i in range(2*n):
		var a: Vector3 = g_top[i]; var b: Vector3 = g_top[(i+1)%(2*n)]
		var c: Vector3 = g_bot[i]; var d: Vector3 = g_bot[(i+1)%(2*n)]
		tri.call(a,c,d); tri.call(a,d,b)            # girdle band
	for i in range(n):
		var p: Vector3 = pav[i]
		var b0: Vector3 = g_bot[2*i]; var b1: Vector3 = g_bot[(2*i+1)%(2*n)]; var b2: Vector3 = g_bot[(2*i+2)%(2*n)]
		tri.call(p,b0,b1); tri.call(p,b1,b2)        # lower girdle facets
		tri.call(culet,p,b2); tri.call(culet,b2,pav[(i+1)%n])   # pavilion mains
	_brilliant = st.commit()
	return _brilliant

## The review star: a faceted gem cut like the diamond, in gold (earned) or
## frosted silver (not yet).
func make_gold_star(spin: Node3D, dim: bool) -> void:
	var rim: Array[Vector3] = []
	for i in range(10):
		var r = 0.46 if i%2 == 0 else 0.22
		var a = -PI/2+i*PI/5
		rim.append(Vector3(cos(a)*r,-sin(a)*r,0))
	var star = pillow(rim,0.2,"ffc93c")
	var m = ShaderMaterial.new()
	m.shader = preload("res://shaders/diamond.gdshader")
	m.set_shader_parameter("body_tint",Color("c9c2d6") if dim else Color("ffbe2e"))
	m.set_shader_parameter("brilliance",0.85 if dim else 1.45)
	m.set_shader_parameter("dispersion",0.04 if dim else 0.12)
	star.material_override = m
	star.rotation = Vector3(0.12,-0.25,0)
	spin.add_child(star)

func make_gift(world: BakeryWorld, spin: Node3D) -> void:
	var g = Node3D.new()
	g.position.y = -0.2
	g.scale = Vector3.ONE*0.95
	spin.add_child(g)
	var parts = [
		[world.box(g,Vector3(0,0.2,0),Vector3(0.52,0.4,0.52),"f49aae"),"ff8fa8"],
		[world.box(g,Vector3(0,0.43,0),Vector3(0.6,0.12,0.6),"f7b0bf"),"ffa9bb"],
		[world.box(g,Vector3(0,0.24,0),Vector3(0.12,0.5,0.535),"fff3d8"),"fff6e2"],
		[world.box(g,Vector3(0,0.24,0),Vector3(0.535,0.5,0.12),"fff3d8"),"fff6e2"],
		[world.ball(g,Vector3(0,0.53,0),Vector3.ONE*0.09,"f0b94c"),"ffc93c"],
	]
	for side in [-1,1]:
		var loop = world.ball(g,Vector3(0.11*side,0.56,0),Vector3(0.2,0.16,0.1),"f8c85e")
		loop.rotation.z = -0.5*side
		parts.append([loop,"ffd25e"])
	for entry in parts: entry[0].material_override = gloss(entry[1])

func make_heart(world: BakeryWorld, spin: Node3D) -> void:
	var outline: Array[Vector3] = []
	for i in range(40):
		var t = TAU*i/40.0
		var x = 16*pow(sin(t),3)
		var y = 13*cos(t)-5*cos(2*t)-2*cos(3*t)-cos(4*t)
		outline.append(Vector3(x,y+2.0,0)*0.024)
	spin.add_child(pillow(outline,0.16,"f7506e"))

## Puffs a closed 2D outline into a faceted, gem-like solid.
func pillow(outline: Array[Vector3], depth: float, hex: String) -> MeshInstance3D:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center = Vector3.ZERO
	for p in outline: center += p
	center /= outline.size()
	for side in [1.0,-1.0]:
		var tip = center+Vector3(0,0,depth*side)
		for i in range(outline.size()):
			var a = outline[i]
			var b = outline[(i+1)%outline.size()]
			var mid_a = a.lerp(tip,0.45)+Vector3(0,0,depth*0.35*side)
			var mid_b = b.lerp(tip,0.45)+Vector3(0,0,depth*0.35*side)
			var tris = [[mid_a,a,b],[mid_a,b,mid_b],[tip,mid_a,mid_b]]
			for tri in tris:
				if side > 0:
					st.add_vertex(tri[0]); st.add_vertex(tri[2]); st.add_vertex(tri[1])
				else:
					st.add_vertex(tri[0]); st.add_vertex(tri[1]); st.add_vertex(tri[2])
	st.generate_normals()
	var node = MeshInstance3D.new()
	node.mesh = st.commit()
	node.material_override = gloss(hex)
	return node

func gloss(hex: String) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = preload("res://shaders/icon_toon.gdshader")
	m.set_shader_parameter("pigment",Color(hex))
	return m

var redraw_wait = 0.0

func _process(delta: float) -> void:
	# The still atlas renders a few frames after it is built, then never again.
	if still_frames > 0:
		still_frames -= 1
		render_target_update_mode = SubViewport.UPDATE_ONCE
	if not moving: return
	t += delta
	redraw_wait -= delta
	if redraw_wait > 0.0: return
	redraw_wait = 1.0/30.0
	render_target_update_mode = SubViewport.UPDATE_ONCE
	for i in range(spinners.size()):
		var s = spinners[i]
		match NAMES[i]:
			"coin": s.rotation.y = t*2.2
			"coin_still": s.rotation.y = -0.35+sin(t*1.2)*0.12
			"star_still": s.rotation.y = sin(t*1.4)*0.2
			"gold_star": s.rotation.y = sin(t*1.5)*0.35
			"gold_star_dim": s.rotation.y = 0.0
			"star":
				s.rotation.y = sin(t*1.6)*0.6
				s.rotation.z = sin(t*1.1)*0.12
			"gift":
				s.rotation.y = 0.6+sin(t*1.3)*0.35
			"heart":
				s.rotation.y = sin(t*1.8)*0.5
				s.scale = Vector3.ONE*(1.0+0.06*maxf(0,sin(t*5.0)))
			_: s.rotation.y = t*0.7
