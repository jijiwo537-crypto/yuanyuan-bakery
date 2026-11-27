class_name Bake3D
extends RefCounted
## The 3D making scenes, one builder per kind of step, dressed per dish.
## A builder lays out the props and food under the stage's set root, frames
## the camera, and leaves an updater that poses everything from the step's
## live state each frame:
##   k     progress 0..1 (taps done, or fill: complete at the band's centre)
##   over  0..1 past the gold band (too much)
##   d     doneness for timed steps (0 raw, ideal through the golden window)
##   holding, shake, t
## Drinks come first: real glassware (thick bases, wall thickness, rounded
## rims), liquids that glow through the glass, layer and marble, pours that
## flow, ice, fizz, foam and latte art.

const K = preload("res://scripts/bake_kit.gd")

var stage: BakeStage
var root: Node3D
var dish: Dictionary
var verb := ""
var updater: Callable
var n := {}
var t := 0.0

# ----------------------------------------------------------------- table
const DRINK_SCENES = {
	"tea": ["pour","shake"], "strawberrymilk": ["mash","pour"], "matchalatte": ["chasen","pour"],
	"soda_melon": ["pour","scoop"], "soda_blue": ["pour","scoop"], "coffee_float": ["pour","scoop"],
	"foam_tea": ["pour","foam"], "foam_matcha": ["pour","foam"], "vienna": ["pour","pipe"],
	"latte": ["froth","pour"], "cocoa": ["stir","pour"], "grape_jelly": ["stir","pour"],
	"parfait": ["layer","scoop"], "parfait_matcha": ["layer","scoop"], "parfait_choco": ["layer","scoop"],
}
## Dishes whose finished model is built here (the same pieces as the making
## scenes, so what is made is what is served).
const MODELS = ["tea","strawberrymilk","matchalatte","soda_melon","soda_blue","coffee_float","foam_tea","foam_matcha",
	"vienna","latte","cocoa","grape_jelly","parfait","parfait_matcha","parfait_choco"]

static func supports(d: Dictionary, v: String) -> bool:
	var id = str(d.get("id",""))
	return DRINK_SCENES.has(id) and v in DRINK_SCENES[id]

func build(s: BakeStage, d: Dictionary, v: String) -> bool:
	stage = s
	root = s.set_root
	dish = d
	verb = v
	var id = str(d.get("id",""))
	match v:
		"pour": build_pour(id)
		"scoop": build_scoop(id)
		"foam": build_foam(id)
		"pipe": build_vienna_cream()
		"shake": build_shake()
		"mash": build_mash()
		"froth": build_froth()
		"stir": build_stir(id)
		"chasen": build_chasen()
		"layer": build_layer(id)
		_: return false
	return true

func update(state: Dictionary) -> void:
	t = float(state.get("t",0.0))
	if updater.is_valid(): updater.call(state)

func frame(pos: Vector3, look: Vector3, fov: float = 30.0) -> void:
	stage.cam.position = pos
	stage.cam.fov = fov
	stage.cam.look_at(look)

# =================================================================== glassware
## Glass and cup profiles (radius, height), outside bottom → top; the inside
## is listed top → bottom. Units are about a decimetre.
const GLASSES = {
	"mixbowl": {
		"outer":[[0,0],[0.48,0],[0.54,0.025],[0.62,0.08],[0.9,0.3],[1.12,0.58],[1.26,0.86],[1.3,1.0]],
		"inner":[[1.255,1.0],[1.215,0.87],[1.08,0.6],[0.87,0.33],[0.6,0.14],[0.47,0.085],[0,0.075]],
		"top":1.0,
	},
	"tumbler": {
		"outer":[[0,0],[0.36,0],[0.392,0.012],[0.402,0.04],[0.5,1.62]],
		"inner":[[0.478,1.62],[0.386,0.17],[0.372,0.14],[0.34,0.13],[0,0.13]],
		"top":1.62,
	},
	"soda": {
		"outer":[[0,0],[0.4,0],[0.42,0.015],[0.41,0.04],[0.24,0.06],[0.09,0.1],[0.058,0.16],[0.052,0.36],[0.075,0.42],[0.052,0.48],[0.07,0.56],[0.17,0.64],[0.32,0.76],[0.43,0.98],[0.465,1.26],[0.452,1.58],[0.43,1.84]],
		"inner":[[0.41,1.84],[0.432,1.58],[0.445,1.26],[0.41,1.0],[0.3,0.8],[0.15,0.69],[0.06,0.665],[0,0.66]],
		"top":1.84,
	},
	"mug": {
		"outer":[[0,0],[0.44,0],[0.47,0.015],[0.48,0.05],[0.5,1.2]],
		"inner":[[0.478,1.2],[0.458,0.15],[0.44,0.125],[0,0.12]],
		"top":1.2,
	},
	"parfait": {
		"outer":[[0,0],[0.36,0],[0.375,0.02],[0.36,0.045],[0.13,0.08],[0.072,0.13],[0.066,0.26],[0.1,0.31],[0.17,0.4],[0.25,0.62],[0.34,1.02],[0.43,1.5],[0.5,1.96]],
		"inner":[[0.478,1.96],[0.41,1.5],[0.322,1.03],[0.232,0.64],[0.15,0.44],[0.06,0.37],[0,0.36]],
		"top":1.96,
	},
	"goblet": {
		"outer":[[0,0],[0.38,0],[0.4,0.015],[0.38,0.04],[0.12,0.07],[0.07,0.12],[0.065,0.3],[0.09,0.34],[0.2,0.4],[0.4,0.52],[0.54,0.72],[0.58,0.95],[0.58,1.12]],
		"inner":[[0.558,1.12],[0.558,0.95],[0.52,0.74],[0.38,0.55],[0.18,0.44],[0,0.42]],
		"top":1.12,
	},
	"coupe": {
		"outer":[[0,0],[0.4,0],[0.415,0.02],[0.4,0.045],[0.13,0.08],[0.1,0.16],[0.16,0.24],[0.36,0.36],[0.56,0.52],[0.64,0.66]],
		"inner":[[0.62,0.66],[0.54,0.53],[0.35,0.39],[0.16,0.3],[0,0.28]],
		"top":0.66,
	},
}

static func profile(points: Array, scale: float = 1.0) -> PackedVector2Array:
	var p = PackedVector2Array()
	for q in points: p.append(Vector2(q[0],q[1])*scale)
	return p

## A glass: outer shell with a rounded rim, the inner wall behind the drink,
## both in clear glass. Returns the node and what the drink needs.
func glass(kind: String, at: Vector3, parent: Node3D = null) -> Dictionary:
	var spec = GLASSES[kind]
	var holder = Node3D.new()
	holder.position = at
	(parent if parent else root).add_child(holder)
	var outer = profile(spec.outer)
	var inner = profile(spec.inner)
	# Rim: a half round from the outer lip over to the inner lip.
	var o_top = outer[outer.size()-1]
	var i_top = inner[0]
	var rc = (o_top+i_top)*0.5
	var rr = o_top.distance_to(i_top)*0.5
	var with_rim = outer.duplicate()
	for k in range(1,9):
		var a = PI*k/8.0
		with_rim.append(rc+Vector2(cos(a)*rr,sin(a)*rr*1.2))
	var mats = K.glass_pair()
	var front = K.put(holder,K.lathe(with_rim,64),mats[0])
	front.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var back = K.put(holder,K.lathe(inner,64),mats[1])
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Soft contact shadow under the glass.
	contact_shadow(holder,Vector3.ZERO,o_top.x*1.0 if kind != "soda" and kind != "parfait" and kind != "coupe" else 0.46)
	var liq = PackedVector2Array()
	for i in range(inner.size()-1,-1,-1): liq.append(inner[i]+Vector2(-0.006 if inner[i].x > 0.01 else 0.0,0.004))
	return {"node":holder,"inner":inner,"liquid_profile":liq,"top":float(spec.top),"bottom":inner[inner.size()-1].y}

## Inside radius of a glass at height y.
static func radius_at(inner: PackedVector2Array, y: float) -> float:
	for i in range(inner.size()-1):
		var a = inner[i]
		var b = inner[i+1]
		if (y <= a.y and y >= b.y) or (y >= a.y and y <= b.y):
			var k = (y-a.y)/(b.y-a.y) if absf(b.y-a.y) > 0.0001 else 0.0
			return lerpf(a.x,b.x,k)
	return inner[0].x

func contact_shadow(parent: Node3D, at: Vector3, r: float) -> MeshInstance3D:
	var m = ShaderMaterial.new()
	m.shader = preload("res://shaders/bake/contact.gdshader")
	var s = K.put(parent,K.disc(r*1.25,40),m,at+Vector3(0,0.004,0))
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s

## The drink in a glass: a glowing column clipped at its level, and a surface.
func drink(g: Dictionary, top_c: Color, bottom_c: Color, clarity: float = 0.75, surface: Color = Color.TRANSPARENT) -> Dictionary:
	var mat = K.liquid(top_c,bottom_c,g.bottom,g.top,clarity)
	var col = K.put(g.node,K.lathe(g.liquid_profile,56),mat)
	col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var top_mat = K.liquid_top(surface if surface.a > 0.0 else top_c.lightened(0.12),top_c.lightened(0.45))
	var disc = K.put(g.node,K.disc(1.0,72),top_mat)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"col":col,"mat":mat,"top":disc,"top_mat":top_mat,"g":g}

## Pose a drink at a level 0..1 of its glass (to just under the rim).
func set_level(dr: Dictionary, k: float, fill_to: float = 0.9) -> float:
	var g = dr.g
	var y = lerpf(g.bottom+0.005,g.bottom+(g.top-g.bottom)*fill_to,clampf(k,0.0,1.0))
	(dr.mat as ShaderMaterial).set_shader_parameter("level",y)
	if dr.has("jelly") or dr.col.material_override != dr.mat: (dr.col.material_override as ShaderMaterial).set_shader_parameter("level",y)
	var r = radius_at(g.inner,y)-0.008
	dr.top.position = Vector3(0,y,0)
	dr.top.scale = Vector3(r,1,r)
	dr.top.visible = k > 0.004
	dr.col.visible = k > 0.004
	return y

## Rounded ice cubes, clear with frosted edges.
func ice_cubes(parent: Node3D, count: int, center_y: float, spread: float, size: float = 0.22) -> Array:
	var out = []
	var mesh = K.rounded_box(Vector3.ONE*size,size*0.22,3)
	for i in range(count):
		var m = ShaderMaterial.new()
		m.shader = K.GLASS
		m.set_shader_parameter("tint",Color(0.96,0.99,1.0))
		m.set_shader_parameter("body",0.22)
		m.set_shader_parameter("edge",0.75)
		m.set_shader_parameter("frost",0.25)
		m.render_priority = 0
		m.next_pass = K.outline_mat(Color(0.7,0.8,0.88),0.6)
		var a = i*2.399+0.6
		var r = spread*(0.35+0.5*fposmod(i*0.618,1.0))
		var c = K.put(parent,mesh,m,Vector3(cos(a)*r,center_y+(i%3)*size*0.75,sin(a)*r),Vector3(i*0.7,i*1.3,i*0.4))
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		out.append(c)
	return out

## Bubbles rising through a fizzy drink.
func fizz(parent: Node3D, count: int, r: float, y0: float) -> Array:
	var out = []
	var mesh = SphereMesh.new()
	mesh.radius = 0.012
	mesh.height = 0.024
	mesh.radial_segments = 8
	mesh.rings = 4
	var m = StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1,1,1,0.85)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in range(count):
		var b = K.put(parent,mesh,m)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.set_meta("seed",i*0.37)
		out.append(b)
	return out

func pose_fizz(bubbles: Array, r: float, y0: float, y1: float) -> void:
	for i in range(bubbles.size()):
		var b: MeshInstance3D = bubbles[i]
		var life = fposmod(t*(0.35+0.05*(i%5))+i*0.23,1.0)
		var a = i*2.399
		var rr = r*(0.2+0.7*fposmod(i*0.618,1.0))
		b.position = Vector3(cos(a)*rr+sin(t*2.0+i)*0.01,lerpf(y0,y1,life),sin(a)*rr)
		b.scale = Vector3.ONE*(0.6+0.8*life)
		b.visible = y1 > y0+0.05

# ================================================================ pouring tools
## A pitcher: lathed body with a pinched pouring lip, a handle, glazed.
func pitcher(color: Color, steel: bool = false) -> Dictionary:
	var holder = Node3D.new()
	root.add_child(holder)
	var body = Node3D.new()
	holder.add_child(body)
	var prof = profile([[0,0],[0.26,0],[0.285,0.02],[0.3,0.08],[0.31,0.32],[0.27,0.6],[0.245,0.74],[0.262,0.8]]) if not steel else profile([[0,0],[0.3,0],[0.32,0.02],[0.325,0.06],[0.3,0.5],[0.26,0.72],[0.275,0.78]])
	var inner = PackedVector2Array()
	for i in range(prof.size()-1,0,-1): inner.append(prof[i]+Vector2(-0.025,0.0))
	inner.append(Vector2(0,0.04))
	var full = prof.duplicate()
	var top = prof[prof.size()-1]
	for k in range(1,7):
		var a = PI*k/6.0
		full.append(Vector2(top.x-0.0125+cos(a)*0.0125,top.y+sin(a)*0.012))
	full.append_array(inner)
	var mesh = K.lathe(full,56)
	# Pinch a pouring lip towards -X near the top.
	var arr = mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var top_y = top.y
	for i in range(v.size()):
		var p = v[i]
		var ang = atan2(p.z,p.x)
		var toward = pow(maxf(0.0,cos(ang-PI)),5.0)
		var f = smoothstep(top_y-0.22,top_y,p.y)*toward
		p.x -= 0.15*f
		p.y += 0.05*f
		v[i] = p
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = null
	var st = SurfaceTool.new()
	st.create_from_arrays(arr)
	st.generate_normals()
	var mat = K.steel() if steel else K.food(color,{"gloss":0.9,"shine":50.0,"rim":0.2,"wrap":0.25})
	K.put(body,st.commit(),mat)
	# Handle: a loop on the far side.
	var path = PackedVector3Array()
	for i in range(13):
		var a = -PI*0.42+PI*0.84*i/12.0
		path.append(Vector3(0.28+cos(a)*0.17,0.42+sin(a)*0.22,0))
	var radii = PackedFloat32Array()
	for i in range(13): radii.append(0.034)
	K.put(body,K.sweep(path,K.circle_section(10,0.75),radii,0.0,true,Vector3.FORWARD),mat)
	return {"node":holder,"body":body,"lip":Vector3(-0.42,top_y+0.05,0),"top":top_y}

## The falling stream, rebuilt each frame from the lip to where it lands.
func pour_stream(from: Vector3, to_y: float, c: Color, width: float, n_key: String, clarity: float = 0.4) -> void:
	if not n.has(n_key):
		var mat = K.stream_mat(c,clarity)
		var mi = K.put(root,ArrayMesh.new(),mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n[n_key] = mi
	var mi: MeshInstance3D = n[n_key]
	if to_y >= from.y - 0.02:
		mi.visible = false
		return
	mi.visible = true
	var path = PackedVector3Array()
	var radii = PackedFloat32Array()
	var drop = from.y-to_y
	var steps = 14
	for i in range(steps+1):
		var u = float(i)/steps
		var y = from.y-drop*u
		# Leaves the lip moving sideways, then falls nearly straight.
		var x = from.x-0.06*sqrt(u)+sin(t*31.0+u*9.0)*0.003
		path.append(Vector3(x,y,from.z))
		radii.append(width*lerpf(1.25,0.8,sqrt(u)))
	mi.mesh = K.sweep(path,K.circle_section(12),radii,0.0,true,Vector3.FORWARD)

# =========================================================== drink definitions
## What each drink is poured into and what it looks like.
func drink_spec(id: String) -> Dictionary:
	match id:
		"tea": return {"glass":"tumbler","top":Color("c9622a"),"bottom":Color("8a3414"),"clarity":0.9,"ice":5,"jug":Color("f3ece2"),"stream":Color("c25a26")}
		"strawberrymilk": return {"glass":"tumbler","top":Color("f4a3b4"),"bottom":Color("e5536f"),"clarity":0.2,"jug":Color("fff6ee"),"stream":Color("fffaf4"),"puree":true}
		"matchalatte": return {"glass":"tumbler","top":Color("fbf8f0"),"bottom":Color("f3efe4"),"clarity":0.12,"ice":4,"jug":Color("eaf2dc"),"stream":Color("6f9d3a"),"matcha":true}
		"soda_melon": return {"glass":"soda","top":Color("7fe36a"),"bottom":Color("1fa84a"),"clarity":0.95,"ice":4,"jug":Color("e6f6ea"),"stream":Color("62d65a"),"fizz":true}
		"soda_blue": return {"glass":"soda","top":Color("7ac8ff"),"bottom":Color("1d6fd1"),"clarity":0.95,"ice":4,"jug":Color("e6f0fa"),"stream":Color("4aa8f0"),"fizz":true}
		"coffee_float": return {"glass":"tumbler","top":Color("6b3a22"),"bottom":Color("2c160b"),"clarity":0.7,"ice":5,"jug":Color("f3ece2"),"stream":Color("5a2f1a")}
		"foam_tea": return {"glass":"tumbler","top":Color("c9622a"),"bottom":Color("8a3414"),"clarity":0.9,"ice":5,"jug":Color("f3ece2"),"stream":Color("c25a26")}
		"foam_matcha": return {"glass":"tumbler","top":Color("b9d48a"),"bottom":Color("86ad52"),"clarity":0.3,"ice":5,"jug":Color("f3ece2"),"stream":Color("a8c878")}
		"vienna": return {"glass":"mug","top":Color("5a3020"),"bottom":Color("2a140a"),"clarity":0.55,"jug":Color("f3ece2"),"stream":Color("4a2616")}
		"grape_jelly": return {"glass":"goblet","top":Color("c8ec7a"),"bottom":Color("8cc63e"),"clarity":0.95,"jug":Color("eef6e2"),"stream":Color("b4e06a")}
	return {"glass":"tumbler","top":Color("c9622a"),"bottom":Color("8a3414"),"clarity":0.8,"jug":Color("f3ece2"),"stream":Color("c25a26")}

# ======================================================================= pour
func build_pour(id: String) -> void:
	if id == "latte": return build_latte()
	if id == "cocoa": return build_cocoa_pour()
	var spec = drink_spec(id)
	var g = glass(spec.glass,Vector3(-0.15,0,0))
	n.g = g
	var top_c: Color = spec.top
	var bot_c: Color = spec.bottom
	var dr = drink(g,top_c,bot_c,spec.clarity)
	n.dr = dr
	if spec.get("puree",false):
		# Strawberry purée already at the bottom: the milk marbles into it.
		var mat: ShaderMaterial = dr.mat
		# Pink strawberry milk below; the fresh milk floats on top and only
		# feathers a little into it.
		mat.set_shader_parameter("layer_color",Color("fff8f2"))
		mat.set_shader_parameter("layer_above",1.0)
		mat.set_shader_parameter("layer_soft",0.03)
		mat.set_shader_parameter("marble",0.1)
		berry_chunks(g)
	if spec.get("matcha",false):
		var mat2: ShaderMaterial = dr.mat
		mat2.set_shader_parameter("layer_color",Color("7aa83e"))
		mat2.set_shader_parameter("layer_above",1.0)
		mat2.set_shader_parameter("layer_soft",0.06)
		mat2.set_shader_parameter("marble",0.16)
	if spec.get("ice",0) > 0:
		n.ice = ice_cubes(g.node,spec.ice,g.bottom+0.12,radius_at(g.inner,g.bottom+0.4)*0.45)
	if spec.get("fizz",false): n.bubbles = fizz(g.node,22,radius_at(g.inner,g.top*0.7),g.bottom)
	if id == "grape_jelly":
		grapes(g)
		# The jelly is clear: the column shows as tinted glass, the grapes
		# visible through it.
		dr.col.material_override = jelly_mat()
		dr.top.material_override = jelly_top_mat()
		dr["jelly"] = true
	var jug = pitcher(spec.jug)
	n.jug = jug
	var gl_top = g.top
	frame(Vector3(0.35,gl_top*0.95+1.2,5.6),Vector3(0.1,gl_top*0.55,0),29)
	var level0 = 0.66 if spec.get("puree",false) else (0.5 if spec.get("matcha",false) else 0.0)
	if spec.get("puree",false): set_level(dr,0.66)
	if spec.get("matcha",false): set_level(dr,0.5)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var over: float = s.get("over",0.0)
		var holding: bool = s.get("holding",false)
		var lvl = lerpf(level0,1.0 if not spec.get("puree",false) else 0.92,k)+over*0.07
		var y = set_level(dr,lvl,0.9)
		var mat3: ShaderMaterial = dr.mat
		if spec.get("puree",false):
			mat3.set_shader_parameter("layer_y",g.bottom+(g.top-g.bottom)*0.9*0.66)
			# Slow, slight dissolve: the boundary softens as the milk settles.
			var age = n.get("settle",0.0)+(0.016 if k > 0.02 else 0.0)
			n.settle = age
			mat3.set_shader_parameter("layer_soft",0.02+0.05*clampf(age/3.0,0.0,1.0))
			(dr.top_mat as ShaderMaterial).set_shader_parameter("color",Color("f4a3b4").lerp(Color("fff6ee"),smoothstep(0.0,0.08,k)))
		if spec.get("matcha",false):
			mat3.set_shader_parameter("layer_y",g.bottom+(g.top-g.bottom)*0.9*0.5+0.02)
		(dr.top_mat as ShaderMaterial).set_shader_parameter("ripple",2.0 if holding else 0.4)
		if spec.get("matcha",false) and k > 0.02:
			(dr.top_mat as ShaderMaterial).set_shader_parameter("color",Color("8cb84c"))
		# Ice floats up with the drink.
		if n.has("ice"):
			for i in range(n.ice.size()):
				var c: MeshInstance3D = n.ice[i]
				var rest = g.bottom+0.13+(i%3)*0.17
				c.position.y = maxf(rest,y-0.1-(i%2)*0.08)+sin(t*1.7+i)*0.008
		if n.has("bubbles"): pose_fizz(n.bubbles,radius_at(g.inner,y)*0.85,g.bottom+0.05,y-0.02)
		# The pitcher tilts over the glass while the finger is down.
		var tilt = 1.0 if holding else 0.0
		var cur = jug.node.get_meta("tilt",0.0)
		cur = move_toward(cur,tilt,0.12)
		jug.node.set_meta("tilt",cur)
		jug.node.position = Vector3(g.node.position.x+0.78,gl_top+0.12+0.1*cur,0.05)
		jug.node.rotation = Vector3(0,0,0.95*cur)
		var lip = jug.node.global_transform*jug.lip
		var stream_on = holding and cur > 0.6
		if stream_on: pour_stream(lip,y,spec.stream,0.04,"stream",float(spec.clarity)*0.6)
		elif n.has("stream"): n.stream.visible = false

## Strawberry pieces sitting in the purée.
func berry_chunks(g: Dictionary) -> void:
	var red = K.food(Color("d7263f"),{"gloss":0.9,"shine":40.0,"translucency":0.3})
	for i in range(7):
		var a = i*2.4
		var r = 0.12+0.14*fposmod(i*0.618,1.0)
		var b = K.blob(0.075,0.25,1.6,i+3,0.8,10)
		K.put(g.node,b,red,Vector3(cos(a)*r,g.bottom+0.07+0.05*(i%3),sin(a)*r),Vector3(i,i*0.7,0))

## Whole green grapes set in the jelly.
func grapes(g: Dictionary) -> void:
	# Muscat grapes set into the jelly, their tops just breaking the surface.
	var mat = K.food(Color("9cc84e"),{"gloss":1.8,"shine":80.0,"translucency":0.45,"rim":0.5})
	var mesh = K.blob(0.085,0.03,1.0,7,1.12,16)
	var top = g.bottom+(g.top-g.bottom)*0.9
	for i in range(9):
		var a = i*2.399+0.3
		var r = 0.12+0.24*fposmod(i*0.618,1.0)
		var y = lerpf(g.bottom+0.12,top-0.06,fposmod(i*0.37,1.0))
		K.put(g.node,mesh,mat,Vector3(cos(a)*r,y,sin(a)*r),Vector3(0,a,0.3))

# ======================================================================= latte
## Latte art: steamed milk poured from a steel pitcher into espresso; the
## white bloom spreads and is pulled through into a heart.
func build_latte() -> void:
	var cup = Node3D.new()
	root.add_child(cup)
	latte_cup(cup)
	var surf_mat = K.liquid_top(Color("7a4524"),Color("b9804e"))
	surf_mat.set_shader_parameter("crema",1.0)
	surf_mat.set_shader_parameter("meniscus",0.5)
	var surf = K.put(cup,K.disc(1.0,96),surf_mat,Vector3(0,0.74,0),Vector3.ZERO,Vector3(0.68,1,0.68))
	surf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var jug = pitcher(Color("a9b4bc"),true)
	frame(Vector3(0.0,3.5,3.9),Vector3(0.1,0.55,0.1),28)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var holding: bool = s.get("holding",false)
		surf_mat.set_shader_parameter("art",k)
		surf_mat.set_shader_parameter("heart",k)
		surf_mat.set_shader_parameter("ripple",1.5 if holding else 0.3)
		var cur = jug.node.get_meta("tilt",0.0)
		cur = move_toward(cur,1.0 if holding else 0.0,0.12)
		jug.node.set_meta("tilt",cur)
		var lift = 0.16+0.32*smoothstep(0.85,1.0,k)
		jug.node.scale = Vector3.ONE*0.8
		jug.node.position = Vector3(0.78,0.82+lift,0.0)
		jug.node.rotation = Vector3(0,0,1.0*cur)
		var lip = jug.node.global_transform*jug.lip
		if holding and cur > 0.6: pour_stream(lip,0.75,Color("fffaf3"),0.03,"stream",0.2)
		elif n.has("stream"): n.stream.visible = false


## Hot cocoa poured from the milk pan into a glazed mug.
func build_cocoa_pour() -> void:
	# Hot cocoa poured from the milk pan into a glass mug; at the end a soft
	# cap of whipped cream, a dusting of cocoa and pastel marshmallows.
	var g = glass("mug",Vector3(-0.2,0,0))
	glass_handle(g)
	var dr = drink(g,Color("7a3f20"),Color("3e1c0c"),0.45,Color("8a4a28"))
	var top = cocoa_topping(g)
	var pan = Node3D.new()
	root.add_child(pan)
	var steel = K.steel()
	K.put(pan,K.lathe(profile([[0,0],[0.4,0],[0.42,0.03],[0.44,0.36],[0.47,0.39],[0.44,0.4],[0.42,0.37],[0.4,0.05],[0,0.04]]),48),steel)
	K.put(pan,K.rounded_box(Vector3(0.9,0.07,0.12),0.03,3),K.food(Color("2e2a2c"),{"gloss":0.6}),Vector3(0.85,0.33,0),Vector3(0,0,0.15))
	var lip_local = Vector3(-0.46,0.4,0)
	frame(Vector3(0.3,g.top+1.4,5.0),Vector3(0.05,g.top*0.6,0),30)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var holding: bool = s.get("holding",false)
		var y = set_level(dr,k*0.78,0.9)
		(dr.top_mat as ShaderMaterial).set_shader_parameter("ripple",2.0 if holding else 0.4)
		var fin = smoothstep(0.9,1.0,k)
		top.node.visible = fin > 0.01
		top.node.scale = Vector3(1,maxf(0.05,fin),1)
		var cur = pan.get_meta("tilt",0.0)
		cur = move_toward(cur,1.0 if holding else 0.0,0.12)
		pan.set_meta("tilt",cur)
		pan.position = Vector3(g.node.position.x+0.85,g.top+0.25+0.1*cur,0.05)
		pan.rotation = Vector3(0,0,0.9*cur)
		var lip = pan.global_transform*lip_local
		if holding and cur > 0.6: pour_stream(lip,y,Color("6b3418"),0.04,"stream",0.3)
		elif n.has("stream"): n.stream.visible = false

## Whipped cream, cocoa dust and marshmallows on a glass mug of cocoa.
func cocoa_topping(g: Dictionary) -> Dictionary:
	var node = Node3D.new()
	g.node.add_child(node)
	var y = g.bottom+(g.top-g.bottom)*0.9*0.78
	var cream = K.food(Color("fffaf2"),{"wrap":0.6,"gloss":0.45,"shine":20.0,"dust":0.6,"dust_color":Color("7a4528")})
	var cap = K.liquid(Color("fffaf2"),Color("f6ead8"),y,g.top,0.05)
	cap.set_shader_parameter("floor_level",y)
	cap.set_shader_parameter("level",g.top-0.02)
	K.put(node,K.lathe(g.liquid_profile,56),cap)
	K.put(node,K.blob(0.5,0.08,1.6,3,0.42,30),cream,Vector3(0,g.top-0.02,0))
	var cols = [Color("ffd6e2"),Color("fffaf4"),Color("ffe6b8"),Color("fffaf4"),Color("d8f0e6")]
	var mesh = K.lathe(profile([[0,0],[0.085,0],[0.1,0.015],[0.1,0.105],[0.085,0.12],[0,0.12]]),24)
	for i in range(5):
		var a = i*1.26+0.4
		var mm = K.food(cols[i],{"wrap":0.6,"gloss":0.3,"brown_top":1.0,"gold":Color("e8b878"),"rim":0.3})
		mm.set_shader_parameter("brown",0.35)
		K.put(node,mesh,mm,Vector3(cos(a)*0.26,g.top+0.12+0.03*(i%2),sin(a)*0.26),Vector3(0.4*(i%2),a,0.5*((i+1)%2)))
	return {"node":node}


# ================================================================= scoop/foam
## A full float glass gets its scoop of vanilla ice cream and a cherry.
func build_scoop(id: String) -> void:
	if id.begins_with("parfait"): return build_parfait_top(id)
	var spec = drink_spec(id)
	var g = glass(spec.glass,Vector3(0,0,0))
	var dr = drink(g,spec.top,spec.bottom,spec.clarity)
	var y = set_level(dr,0.92)
	var ice = ice_cubes(g.node,spec.get("ice",4),y-0.32,radius_at(g.inner,y-0.3)*0.45)
	var bubbles = fizz(g.node,22,radius_at(g.inner,g.top*0.7),g.bottom) if spec.get("fizz",false) else []
	var scoop = ice_cream(g.node,Color("fff6e6"),0.34)
	var cherry = cherry_node(g.node)
	var garnish = Node3D.new()
	g.node.add_child(garnish)
	straw(garnish,Vector3(-0.16,g.top-0.55,0.05),g.top+0.55,Color("f06a8a"),-0.18)
	if spec.glass == "soda": long_spoon(garnish,Vector3(0.18,g.top-0.6,-0.08),0.22)
	var tool = Node3D.new()
	root.add_child(tool)
	var steel = K.steel()
	var bowl = K.put(tool,K.lathe(profile([[0,0],[0.2,0.02],[0.3,0.12],[0.32,0.2],[0.3,0.21],[0,0.2]]),40),steel)
	bowl.rotation.x = PI
	var stick = PackedVector3Array([Vector3(0.2,0.1,0),Vector3(0.9,0.6,0)])
	K.put(tool,K.sweep(stick,K.circle_section(10),PackedFloat32Array([0.04,0.05]),0.0,true,Vector3.FORWARD),steel)
	frame(Vector3(0.2,g.top+1.4,5.2),Vector3(0,g.top*0.62,0),30)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		if bubbles.size() > 0: pose_fizz(bubbles,radius_at(g.inner,y)*0.85,g.bottom+0.05,y-0.02)
		var r = lerpf(0.15,1.0,k)
		var rim_y = g.top
		scoop.scale = Vector3.ONE*r
		scoop.position = Vector3(0,rim_y-0.06,0)
		scoop.visible = k > 0.02
		cherry.visible = k > 0.85
		cherry.position = Vector3(0.05,rim_y+0.36*r*1.35,0.02)
		tool.position = Vector3(0.45,rim_y+0.9-0.25*k,0.1)
		tool.rotation.z = 0.2
		tool.visible = k < 0.96
		garnish.visible = k >= 0.96

func cherry_node(parent: Node3D) -> Node3D:
	var c = Node3D.new()
	parent.add_child(c)
	K.put(c,K.blob(0.09,0.02,1.0,9,0.95,14),K.food(Color("d8122e"),{"gloss":1.8,"shine":70.0,"rim":0.4,"translucency":0.2}))
	var stem = PackedVector3Array([Vector3(0,0.07,0),Vector3(0.03,0.18,0),Vector3(0.09,0.28,0)])
	K.put(c,K.sweep(stem,K.circle_section(6),PackedFloat32Array([0.012,0.011,0.01]),0.0,true,Vector3.FORWARD),K.food(Color("5f8a2e"),{}))
	return c

## Cheese foam (or matcha cream) poured over iced tea: a thick cap builds up.
func build_foam(id: String) -> void:
	var spec = drink_spec(id)
	var g = glass("tumbler",Vector3(-0.15,0,0))
	var dr = drink(g,spec.top,spec.bottom,spec.clarity)
	var tea_y = set_level(dr,0.72)
	ice_cubes(g.node,5,tea_y-0.45,radius_at(g.inner,tea_y-0.3)*0.45)
	var foam_mat = K.liquid(Color("fffaf2"),Color("f4e6cf"),tea_y,g.top,0.05)
	foam_mat.set_shader_parameter("cloud",0.4)
	var foam_col = K.put(g.node,K.lathe(g.liquid_profile,56),foam_mat)
	foam_col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cap_mat = K.liquid_top(Color("fff8ee"),Color("fffdf8"))
	cap_mat.set_shader_parameter("foam",1.0)
	cap_mat.set_shader_parameter("meniscus",0.2)
	var cap = K.put(g.node,K.disc(1.0,72),cap_mat)
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Matcha powder sifted over the foam at the end.
	if id == "foam_matcha": cap_mat.set_shader_parameter("edge_color",Color("fffdf8"))
	var jug = pitcher(Color("f6efe6"))
	frame(Vector3(0.35,g.top+1.25,5.4),Vector3(0.1,g.top*0.6,0),29)
	# The foam floats on the tea: the tea line stays, the foam column grows.
	foam_mat.set_shader_parameter("y0",tea_y)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var holding: bool = s.get("holding",false)
		var top_y = tea_y+(g.top-0.04-tea_y)*k
		foam_mat.set_shader_parameter("level",top_y)
		foam_col.visible = k > 0.01
		# Clip the foam column from below at the tea line.
		foam_mat.set_shader_parameter("layer_y",tea_y)
		foam_mat.set_shader_parameter("layer_color",Color("fffaf2"))
		var r = radius_at(g.inner,top_y)-0.008
		cap.position.y = top_y+0.004
		cap.scale = Vector3(r,1,r)
		cap.visible = k > 0.01
		if id == "foam_matcha":
			cap_mat.set_shader_parameter("color",Color("fff8ee").lerp(Color("a9c46a"),smoothstep(0.75,1.0,k)*0.8))
		var cur = jug.node.get_meta("tilt",0.0)
		cur = move_toward(cur,1.0 if holding else 0.0,0.12)
		jug.node.set_meta("tilt",cur)
		jug.node.position = Vector3(g.node.position.x+0.78,g.top+0.12+0.1*cur,0.05)
		jug.node.rotation = Vector3(0,0,0.95*cur)
		var lip = jug.node.global_transform*jug.lip
		if holding and cur > 0.6: pour_stream(lip,top_y,Color("fff8ee"),0.06,"stream",0.1)
		elif n.has("stream"): n.stream.visible = false

## Vienna coffee: a tall crown of whipped cream piped onto the coffee.
func build_vienna_cream() -> void:
	# Vienna coffee: a generous cloud of whipped cream spooned and piped
	# over the coffee until it domes over the rim, dusted with cocoa.
	var spec = drink_spec("vienna")
	var g = glass("mug",Vector3(0,0,0))
	glass_handle(g)
	var dr = drink(g,spec.top,spec.bottom,spec.clarity,Color("7a4a2c"))
	var y = set_level(dr,0.8)
	var cl = vienna_cloud(g,y)
	var bag = piping_bag()
	frame(Vector3(0.1,g.top+1.6,4.8),Vector3(0,g.top*0.72,0),30)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		cl.body.scale = Vector3(lerpf(0.75,1.0,k),maxf(0.05,k),lerpf(0.75,1.0,k))
		cl.body.visible = k > 0.02
		cl.peak.visible = k > 0.7
		cl.peak.scale = Vector3.ONE*clampf((k-0.7)/0.3,0.05,1.0)
		(cl.mat as ShaderMaterial).set_shader_parameter("dust",0.55*smoothstep(0.85,1.0,k))
		bag.position = g.node.global_transform*Vector3(0.05,y+0.3+0.45*k,0)
		bag.rotation = Vector3(0,0,0.2)
		var sq = 1.0+(0.05*sin(t*20.0) if s.get("holding",false) else 0.0)
		bag.scale = Vector3(sq,2.0-sq,sq)

func vienna_cloud(g: Dictionary, y: float) -> Dictionary:
	var mat = K.food(Color("fffaf2"),{"wrap":0.6,"gloss":0.45,"shine":20.0,"rim":0.3,"dust_color":Color("8a5232")})
	var body = Node3D.new()
	body.position = Vector3(0,y,0)
	g.node.add_child(body)
	var cap = K.liquid(Color("fffaf2"),Color("f4e8d4"),y,g.top,0.05)
	cap.set_shader_parameter("floor_level",y)
	cap.set_shader_parameter("level",g.top)
	var col = K.put(g.node,K.lathe(g.liquid_profile,56),cap)
	col.reparent(body,false)
	col.position = Vector3(0,-y,0)
	K.put(body,K.blob(0.52,0.07,1.4,8,0.62,32),mat,Vector3(0,g.top-y+0.02,0))
	var peak = Node3D.new()
	body.add_child(peak)
	peak.position = Vector3(0,g.top-y+0.26,0)
	K.put(peak,piped_swirl(Vector3.ZERO,0.2,2.0,0.22,0.07),mat)
	return {"body":body,"peak":peak,"mat":mat}


func glass_handle(g: Dictionary) -> void:
	var path = PackedVector3Array()
	for i in range(15):
		var a = -PI*0.45+PI*0.9*i/14.0
		path.append(Vector3(0.48+cos(a)*0.24,0.62+sin(a)*0.36,0))
	var radii = PackedFloat32Array()
	for i in range(15): radii.append(0.05)
	var mats = K.glass_pair()
	K.put(g.node,K.sweep(path,K.circle_section(12,0.75),radii,0.0,true,Vector3.FORWARD),mats[0])

## A spiral of star-tip cream rising to a peak (reveal along UV.x).
func piped_swirl(base: Vector3, radius: float, turns: float, height: float, tube: float) -> ArrayMesh:
	var path = PackedVector3Array()
	var radii = PackedFloat32Array()
	var steps = int(turns*40)
	for i in range(steps+1):
		path.append(swirl_point(base,radius,turns,height,float(i)/steps))
		var u = float(i)/steps
		radii.append(tube*lerpf(1.15,0.55,u)*(1.0 if u < 0.97 else lerpf(1.0,0.2,(u-0.97)/0.03)))
	return K.sweep(path,K.star_section(8,0.74,4),radii,TAU*3.0,true)

static func swirl_point(base: Vector3, radius: float, turns: float, height: float, u: float) -> Vector3:
	var a = u*turns*TAU
	var r = radius*(1.0-u*0.92)
	return base+Vector3(cos(a)*r,u*height+0.03,sin(a)*r)

## The swirl parameter where a given fraction of its length has been piped
## (the reveal runs by length, the spiral tightens as it rises).
static func swirl_u_at(radius: float, turns: float, height: float, f: float) -> float:
	var n = 160
	var total = 0.0
	var lens = [0.0]
	var prev = swirl_point(Vector3.ZERO,radius,turns,height,0.0)
	for i in range(1,n+1):
		var p = swirl_point(Vector3.ZERO,radius,turns,height,float(i)/n)
		total += p.distance_to(prev)
		lens.append(total)
		prev = p
	var want = clampf(f,0.0,1.0)*total
	for i in range(1,n+1):
		if lens[i] >= want:
			var seg = maxf(0.00001,lens[i]-lens[i-1])
			return (i-1+(want-lens[i-1])/seg)/n
	return 1.0

## The rounded bead of cream at the nozzle, closing the open end of a swirl
## while it is being piped.
func cream_bead(parent: Node3D, cream: ShaderMaterial, tube: float) -> MeshInstance3D:
	var m = cream.duplicate(true) as ShaderMaterial
	m.set_shader_parameter("reveal",9.0)
	if m.next_pass: (m.next_pass as ShaderMaterial).set_shader_parameter("reveal",9.0)
	var b = K.put(parent,K.blob(tube,0.12,4.0,3,0.9,10),m)
	b.visible = false
	return b

static func swirl_tube(tube: float, u: float) -> float:
	return tube*lerpf(1.15,0.55,u)*(1.0 if u < 0.97 else lerpf(1.0,0.2,(u-0.97)/0.03))

## A cloth piping bag with a metal star nozzle, tip at the origin.
func piping_bag() -> Node3D:
	var bag = Node3D.new()
	root.add_child(bag)
	var cloth = K.food(Color("fbe3ea"),{"wrap":0.45,"gloss":0.25,"rim":0.3})
	var steel = K.steel()
	K.put(bag,K.lathe(profile([[0.0,0.0],[0.045,0.0],[0.06,0.05],[0.07,0.16],[0.0,0.17]]),24),steel)
	var prof = profile([[0.06,0.15],[0.14,0.35],[0.24,0.7],[0.27,0.95],[0.2,1.12],[0.06,1.2],[0.0,1.22]])
	K.put(bag,K.lathe(prof,32),cloth)
	return bag

# ======================================================================= shake
## Iced tea shaken in a clear shaker until a thick head of foam forms.
func build_shake() -> void:
	var holder = Node3D.new()
	root.add_child(holder)
	var g = glass("tumbler",Vector3.ZERO,holder)
	var dr = drink(g,Color("c9622a"),Color("8a3414"),0.9)
	var y = set_level(dr,0.62)
	var ice = ice_cubes(g.node,6,g.bottom+0.2,0.18)
	var foam_mat = K.liquid(Color("f6d7b0"),Color("e6b07a"),y,g.top,0.1)
	foam_mat.set_shader_parameter("cloud",0.5)
	var foam_col = K.put(g.node,K.lathe(g.liquid_profile,56),foam_mat)
	foam_col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cap = Node3D.new()
	g.node.add_child(cap)
	var steel = K.steel()
	K.put(cap,K.lathe(profile([[0.0,0.0],[0.52,0.0],[0.53,0.12],[0.42,0.32],[0.2,0.44],[0.2,0.52],[0.0,0.53]]),48),steel,Vector3(0,g.top-0.04,0))
	frame(Vector3(0.2,2.6,5.6),Vector3(0,1.0,0),31)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var sh: float = s.get("shake",0.0)
		holder.rotation.z = sin(t*34.0)*0.2*sh
		holder.position = Vector3(sin(t*34.0)*0.12*sh,0.06*sh,0)
		var head = y+(g.top-0.12-y)*k*0.75
		foam_mat.set_shader_parameter("level",head)
		foam_col.visible = k > 0.02
		for i in range(ice.size()):
			var c: MeshInstance3D = ice[i]
			c.rotation += Vector3(0.05,0.07,0.03)*sh*3.0
			c.position.y = g.bottom+0.2+(i%3)*0.2+absf(sin(t*30.0+i))*0.12*sh

# ======================================================================= mash
## Strawberries crushed with a wooden muddler into a juicy purée.
func build_mash() -> void:
	var g = glass("tumbler",Vector3.ZERO)
	var dr = drink(g,Color("e8405e"),Color("b81c38"),0.5,Color("ef5a72"))
	var berries = []
	var red = K.food(Color("e02a44"),{"gloss":1.0,"shine":40.0,"translucency":0.25})
	for i in range(5):
		var b = strawberry(g.node,red)
		b.position = Vector3(cos(i*1.3)*0.18,g.bottom+0.12+(i%2)*0.14,sin(i*1.3)*0.18)
		b.rotation = Vector3(i*0.5,i,i*0.3)
		berries.append(b)
	var chunks = Node3D.new()
	g.node.add_child(chunks)
	for i in range(9):
		var c = K.put(chunks,K.blob(0.06,0.3,1.8,i+20,0.7,10),red,Vector3(cos(i*2.4)*0.2,0,sin(i*2.4)*0.2),Vector3(i,i*2,0))
	var wood = K.food(Color("d9a066"),{"wrap":0.3,"gloss":0.3,"grain":0.35,"grain_color":Color("b87a40"),"grain_scale":9.0})
	var muddler = Node3D.new()
	root.add_child(muddler)
	K.put(muddler,K.lathe(profile([[0,0],[0.1,0],[0.12,0.05],[0.1,0.12],[0.06,0.2],[0.065,1.6],[0.075,1.7],[0,1.72]]),24),wood)
	frame(Vector3(0.2,2.9,5.2),Vector3(0,0.9,0),30)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var sh: float = s.get("shake",0.0)
		var lvl = 0.06+0.16*k
		var y = set_level(dr,lvl)
		for i in range(berries.size()):
			var b: Node3D = berries[i]
			var crushed = clampf(k*1.4-i*0.12,0.0,1.0)
			b.scale = Vector3(1.0+0.3*crushed,1.0-0.75*crushed,1.0+0.3*crushed)
			b.visible = crushed < 0.98
		chunks.position.y = y-0.04
		chunks.visible = k > 0.2
		muddler.position = Vector3(0.05,y+0.02+0.35*(1.0-sh),0.0)
		muddler.rotation.z = 0.06

func strawberry(parent: Node3D, red: Material) -> Node3D:
	# A real strawberry: broad shoulders tapering to a point, flecked with
	# seeds, a green calyx of pointed sepals spread over the top.
	var b = Node3D.new()
	parent.add_child(b)
	var prof = profile([[0,-0.13],[0.025,-0.115],[0.055,-0.08],[0.085,-0.035],[0.104,0.01],[0.108,0.045],[0.094,0.075],[0.06,0.093],[0,0.1]])
	var flesh = K.food(Color("e3263f"),{"gloss":1.3,"shine":55.0,"rim":0.35,"translucency":0.2,"grain":0.85,"grain_color":Color("ffd86a"),"grain_scale":95.0})
	K.put(b,K.lathe(prof,28),flesh)
	var leaf = K.food(Color("4f9e3a"),{"gloss":0.5,"wrap":0.3,"line":Color("2f6a24")})
	for i in range(6):
		var a = TAU*i/6.0
		var path = PackedVector3Array([Vector3(0,0.1,0),Vector3(cos(a)*0.05,0.105,sin(a)*0.05),Vector3(cos(a)*0.1,0.09,sin(a)*0.1)])
		K.put(b,K.sweep(path,K.circle_section(6,0.25),PackedFloat32Array([0.018,0.02,0.004]),0.0,true),leaf)
	K.put(b,K.sweep(PackedVector3Array([Vector3(0,0.1,0),Vector3(0.005,0.14,0)]),K.circle_section(6),PackedFloat32Array([0.008,0.007]),0.0,true),leaf)
	return b



# ===================================================================== garnish
## A paper straw with a stripe, leaning out of the glass.
func straw(parent: Node3D, base: Vector3, length: float, col: Color, lean: float) -> void:
	var path = PackedVector3Array([base,base+Vector3(sin(lean),cos(lean),0)*length])
	var mat = K.food(Color("fffaf2"),{"gloss":0.3})
	var stripe = K.food(col,{"gloss":0.3,"line":false})
	K.put(parent,K.sweep(path,K.circle_section(12),PackedFloat32Array([0.035,0.035]),0.0,true,Vector3.FORWARD),mat)
	for i in range(6):
		var u = 0.42+i*0.1
		var p0 = base+Vector3(sin(lean),cos(lean),0)*length*u
		var p1 = base+Vector3(sin(lean),cos(lean),0)*length*(u+0.045)
		K.put(parent,K.sweep(PackedVector3Array([p0,p1]),K.circle_section(12),PackedFloat32Array([0.037,0.037]),0.0,false,Vector3.FORWARD),stripe)

## The long soda spoon standing in a float.
func long_spoon(parent: Node3D, base: Vector3, lean: float) -> void:
	var steel = K.steel()
	var path = PackedVector3Array([base,base+Vector3(sin(lean),cos(lean),0)*1.3])
	K.put(parent,K.sweep(path,K.circle_section(8,0.5),PackedFloat32Array([0.022,0.022]),0.0,true,Vector3.FORWARD),steel)

## A lemon slice notched onto the rim.
func lemon_slice(parent: Node3D, at: Vector3) -> void:
	var w = Node3D.new()
	w.position = at
	w.rotation = Vector3(0.0,0.4,PI*0.5)
	parent.add_child(w)
	K.put(w,K.lathe(profile([[0,-0.02],[0.2,-0.02],[0.22,0.0],[0.2,0.02],[0,0.02]]),36),K.food(Color("f6d94a"),{"gloss":0.8,"translucency":0.4}))
	K.put(w,K.disc(0.17,36),K.food(Color("fff1a0"),{"gloss":0.6,"translucency":0.6,"line":false}),Vector3(0,0.021,0))

# ======================================================================= froth
## Steaming milk: the wand in a steel pitcher, the milk spinning into a
## whirlpool, rising and turning to glossy microfoam with every tap.
func build_froth() -> void:
	var steel = K.steel()
	var jug = Node3D.new()
	root.add_child(jug)
	var prof = profile([[0,0],[0.4,0],[0.42,0.02],[0.43,0.06],[0.4,0.7],[0.35,1.0],[0.37,1.06],[0.355,1.07],[0.33,1.0],[0.37,0.7],[0.395,0.08],[0,0.06]])
	K.put(jug,K.lathe(prof,64),steel)
	var path = PackedVector3Array()
	for i in range(13):
		var a = -PI*0.42+PI*0.84*i/12.0
		path.append(Vector3(0.4+cos(a)*0.2,0.55+sin(a)*0.3,0))
	var radii = PackedFloat32Array()
	for i in range(13): radii.append(0.04)
	K.put(jug,K.sweep(path,K.circle_section(10,0.7),radii,0.0,true,Vector3.FORWARD),steel)
	contact_shadow(jug,Vector3.ZERO,0.45)
	var milk = K.liquid_top(Color("fbf6ee"),Color("fffdf8"))
	milk.set_shader_parameter("swirl",0.8)
	milk.set_shader_parameter("swirl_color",Color("eee6da"))
	milk.set_shader_parameter("meniscus",0.3)
	var surf = K.put(jug,K.disc(1.0,72),milk,Vector3(0,0.55,0),Vector3.ZERO,Vector3(0.38,1,0.38))
	# The espresso machine's steam wand reaching down into the milk.
	var head = Node3D.new()
	root.add_child(head)
	K.put(head,K.rounded_box(Vector3(1.1,0.42,0.7),0.12,4),steel,Vector3(0.75,2.25,-0.1))
	var wand = PackedVector3Array([Vector3(0.45,2.05,0),Vector3(0.38,1.6,0),Vector3(0.18,1.0,0),Vector3(0.1,0.55,0)])
	K.put(head,K.sweep(wand,K.circle_section(10),PackedFloat32Array([0.035,0.033,0.03,0.028]),0.0,true,Vector3.FORWARD),steel)
	var puffs = []
	for i in range(3):
		var q = MeshInstance3D.new()
		q.mesh = QuadMesh.new()
		(q.mesh as QuadMesh).size = Vector2(0.7,1.2)
		q.material_override = K.steam_mat(i*1.7)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.position = Vector3(-0.15+i*0.18,1.6,0.2)
		root.add_child(q)
		puffs.append(q)
	frame(Vector3(-0.2,4.1,3.9),Vector3(0.25,0.95,0),32)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var sh: float = s.get("shake",0.0)
		surf.position.y = 0.55+0.22*k
		milk.set_shader_parameter("swirl_speed",4.0+6.0*k)
		milk.set_shader_parameter("foam",0.25+0.6*k)
		milk.set_shader_parameter("highlight",0.4+0.5*k)
		jug.rotation.z = sin(t*40.0)*0.012*sh
		for q in puffs: (q.material_override as ShaderMaterial).set_shader_parameter("amount",0.5+0.8*sh)

# ======================================================================== stir
## On the hob: chocolate melting into milk for cocoa, gelatine dissolving
## into green grape juice for jelly, stirred with a wooden spoon.
func build_stir(id: String) -> void:
	var jelly = id == "grape_jelly"
	var hob = K.food(Color("3b3a40"),{"gloss":0.6,"shine":40.0})
	K.put(root,K.lathe(profile([[0,0],[1.2,0],[1.22,0.06],[1.1,0.1],[0,0.1]]),64),hob)
	var ring_m = K.food(Color("ff6a2a"),{"glow":1.4,"line":false})
	var ring = TorusMesh.new()
	ring.inner_radius = 0.66
	ring.outer_radius = 0.72
	K.put(root,ring,ring_m,Vector3(0,0.1,0),Vector3.ZERO,Vector3(1,0.3,1))
	var steel = K.steel()
	var pan = profile([[0,0.12],[0.82,0.12],[0.86,0.15],[0.88,0.2],[0.9,0.62],[0.93,0.66],[0.9,0.68],[0.86,0.64],[0.85,0.24],[0.82,0.18],[0,0.17]])
	K.put(root,K.lathe(pan,72),steel)
	K.put(root,K.rounded_box(Vector3(1.4,0.1,0.18),0.05,3),K.food(Color("2e2a2c"),{"gloss":0.6}),Vector3(1.55,0.6,0),Vector3(0,0,0.12))
	var base_c = Color("5d9b2a") if jelly else Color("f6efe4")
	var mix_c = Color("a8d45c") if jelly else Color("6b3418")
	var surf_mat = K.liquid_top(base_c,base_c.lightened(0.3))
	surf_mat.set_shader_parameter("mix_color",mix_c)
	surf_mat.set_shader_parameter("swirl",0.5)
	surf_mat.set_shader_parameter("swirl_color",mix_c.lightened(0.25))
	var surf = K.put(root,K.disc(1.0,80),surf_mat,Vector3(0,0.46,0),Vector3.ZERO,Vector3(0.84,1,0.84))
	surf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# What is melting: chocolate chunks, or sheets of gelatine.
	var bits = []
	for i in range(7):
		var a = i*0.9
		var m: Material
		var mesh: Mesh
		if jelly:
			var gm = ShaderMaterial.new()
			gm.shader = K.GLASS
			gm.set_shader_parameter("tint",Color(0.95,1.0,0.9))
			gm.set_shader_parameter("body",0.35)
			gm.render_priority = 1
			m = gm
			mesh = K.rounded_box(Vector3(0.36,0.015,0.22),0.006,2)
		else:
			m = K.food(Color("4a2616"),{"gloss":1.2,"shine":50.0})
			mesh = K.rounded_box(Vector3(0.16,0.08,0.12),0.025,3)
		var b = K.put(root,mesh,m,Vector3(cos(a)*0.45,0.47,sin(a)*0.45),Vector3(0,a,0))
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bits.append(b)
	var wood = K.food(Color("d9a066"),{"wrap":0.3,"gloss":0.3,"grain":0.3,"grain_color":Color("b87a40"),"grain_scale":9.0})
	var spoon = Node3D.new()
	root.add_child(spoon)
	var bowl = K.lathe(profile([[0,0],[0.12,0.01],[0.17,0.05],[0.16,0.07],[0,0.05]]),24)
	K.put(spoon,bowl,wood,Vector3.ZERO,Vector3.ZERO,Vector3(1,1,1.4))
	K.put(spoon,K.sweep(PackedVector3Array([Vector3(0,0.05,0),Vector3(0.25,0.8,0),Vector3(0.45,1.5,0)]),K.circle_section(10,0.7),PackedFloat32Array([0.05,0.045,0.05]),0.0,true,Vector3.FORWARD),wood)
	var puffs = []
	for i in range(3):
		var q = MeshInstance3D.new()
		q.mesh = QuadMesh.new()
		(q.mesh as QuadMesh).size = Vector2(0.8,1.3)
		q.material_override = K.steam_mat(i*2.1)
		q.position = Vector3(-0.4+i*0.4,1.2,0.1)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(q)
		puffs.append(q)
	frame(Vector3(0.4,3.6,4.2),Vector3(0.3,0.4,0),31)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var sh: float = s.get("shake",0.0)
		surf_mat.set_shader_parameter("mix_amount",k)
		surf_mat.set_shader_parameter("swirl_speed",2.0+5.0*sh+3.0*k)
		surf_mat.set_shader_parameter("color",base_c.lerp(mix_c,k*0.85))
		for i in range(bits.size()):
			var b: MeshInstance3D = bits[i]
			var a = i*0.9+t*(0.6+1.4*sh)
			var left = clampf(1.0-k*1.15+i*0.02,0.0,1.0)
			b.position = Vector3(cos(a)*0.42,0.47,sin(a)*0.42)
			b.rotation.y = -a
			b.scale = Vector3.ONE*maxf(0.01,left)
			b.visible = left > 0.03
		var wa = t*(3.0+7.0*sh)
		spoon.position = Vector3(cos(wa)*0.35,0.4,sin(wa)*0.25)
		spoon.rotation = Vector3(0,0,-0.35)
		for q in puffs: (q.material_override as ShaderMaterial).set_shader_parameter("amount",0.6)

# ====================================================================== chasen
## Matcha whisked in a tea bowl with a bamboo chasen: a quick zigzag until a
## fine pale-green froth covers it.
func build_chasen() -> void:
	var glaze = K.food(Color("3f5363"),{"gloss":1.2,"shine":50.0,"rim":0.3})
	var bowl = profile([[0,0],[0.32,0],[0.34,0.02],[0.33,0.08],[0.42,0.12],[0.72,0.38],[0.86,0.7],[0.88,0.82],[0.86,0.84],[0.83,0.8],[0.8,0.68],[0.66,0.4],[0.38,0.2],[0,0.17]])
	K.put(root,K.lathe(bowl,80),glaze)
	contact_shadow(root,Vector3.ZERO,0.7)
	var tea = K.liquid_top(Color("3f6a1c"),Color("8fbf4a"))
	tea.set_shader_parameter("meniscus",0.5)
	var surf = K.put(root,K.disc(1.0,80),tea,Vector3(0,0.55,0),Vector3.ZERO,Vector3(0.74,1,0.74))
	surf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var chasen = Node3D.new()
	root.add_child(chasen)
	var bamboo = K.food(Color("e9d49a"),{"wrap":0.3,"gloss":0.5,"grain":0.25,"grain_color":Color("c9a860"),"grain_scale":12.0})
	K.put(chasen,K.lathe(profile([[0,0.42],[0.1,0.42],[0.11,0.5],[0.1,1.3],[0.11,1.4],[0,1.42]]),24),bamboo)
	for i in range(28):
		var a = TAU*i/28.0
		var curl = PackedVector3Array()
		for j in range(7):
			var u = j/6.0
			var r = lerpf(0.08,0.2,sin(u*PI*0.5))-0.04*u*u
			curl.append(Vector3(cos(a)*r,0.45-u*0.42+0.06*u*u,sin(a)*r))
		var radii = PackedFloat32Array([0.018,0.017,0.015,0.014,0.012,0.011,0.009])
		K.put(chasen,K.sweep(curl,K.circle_section(5),radii,0.0,true,Vector3.FORWARD),K.food(Color("f1e2b4"),{"gloss":0.4,"line":false}))
	frame(Vector3(0.0,3.4,3.6),Vector3(0,0.45,0),30)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var sh: float = s.get("shake",0.0)
		tea.set_shader_parameter("color",Color("3f6a1c").lerp(Color("9ccc5a"),k))
		tea.set_shader_parameter("foam",k*0.9)
		tea.set_shader_parameter("edge_color",Color("c8e690"))
		var zig = sin(t*(10.0+18.0*sh))
		chasen.position = Vector3(zig*0.3,0.48,sin(t*5.0)*0.1)
		chasen.rotation = Vector3(0.1,0,zig*0.15)

# ===================================================================== parfait
func parfait_layers(id: String) -> Array:
	# [from, to, colour, kind] in the parfait glass, bottom to top.
	match id:
		"parfait_matcha":
			return [[0.36,0.5,Color("5a2a22"),"bean"],[0.5,0.74,Color("e8c07a"),"flakes"],[0.74,1.0,Color("fbf6ea"),"cream"],[1.0,1.24,Color("7fae4c"),"jelly"],[1.24,1.56,Color("cfe0a0"),"cream"],[1.56,1.8,Color("fbf6ea"),"cream"]]
		"parfait_choco":
			return [[0.36,0.5,Color("3a1a0e"),"sauce"],[0.5,0.74,Color("e8c07a"),"flakes"],[0.74,1.0,Color("fbf6ea"),"cream"],[1.0,1.24,Color("4a2616"),"brownie"],[1.24,1.56,Color("b98a6a"),"cream"],[1.56,1.8,Color("fbf6ea"),"cream"]]
	return [[0.36,0.5,Color("d8203c"),"sauce"],[0.5,0.74,Color("e8c07a"),"flakes"],[0.74,1.0,Color("fbf6ea"),"cream"],[1.0,1.24,Color("e83a52"),"berries"],[1.24,1.56,Color("fbe4ea"),"cream"],[1.56,1.8,Color("fbf6ea"),"cream"]]

## Builds the layered parfait in its glass; returns the layer columns.
func parfait_glass(id: String, at: Vector3) -> Dictionary:
	var g = glass("parfait",at)
	var cols = []
	for L in parfait_layers(id):
		var c: Color = L[2]
		var mat = K.liquid(c.lightened(0.04),c.darkened(0.06),L[0],L[1],0.15)
		if L[3] == "flakes":
			mat.set_shader_parameter("cloud",1.0)
			mat.set_shader_parameter("clarity",0.35)
		mat.set_shader_parameter("floor_level",L[0])
		mat.set_shader_parameter("level",L[1])
		var col = K.put(g.node,K.lathe(g.liquid_profile,56),mat)
		col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pieces = Node3D.new()
		g.node.add_child(pieces)
		# What shows against the glass in each layer.
		var mid = (L[0]+L[1])*0.5
		var rr = radius_at(g.inner,mid)-0.02
		match L[3]:
			"flakes":
				var fm = K.food(Color("e3aa58"),{"gloss":0.4,"grain":0.4,"grain_color":Color("b8742c")})
				for i in range(14):
					var a = PI*0.15+i*0.44
					K.put(pieces,K.blob(0.07,0.5,2.5,i,0.35,8),fm,Vector3(cos(a)*rr*0.92,L[0]+0.04+fposmod(i*0.37,1.0)*(L[1]-L[0]-0.08),sin(a)*rr*0.92),Vector3(i,i*0.7,1.2))
			"berries":
				var red = K.food(Color("e02a44"),{"gloss":1.0,"shine":45.0,"translucency":0.25})
				for i in range(5):
					var a = PI*0.2+i*1.26
					var h = K.put(pieces,K.blob(0.11,0.08,1.2,i,0.9,12),red,Vector3(cos(a)*rr*0.86,mid,sin(a)*rr*0.86),Vector3(0,-a,0),Vector3(0.6,1.0,1.0))
			"jelly":
				var gm = K.food(Color("6f9e3c"),{"gloss":1.6,"shine":60.0,"translucency":0.6,"rim":0.4})
				for i in range(6):
					var a = i*1.05
					K.put(pieces,K.rounded_box(Vector3.ONE*0.13,0.03,2),gm,Vector3(cos(a)*rr*0.82,mid+((i%2)-0.5)*0.08,sin(a)*rr*0.82),Vector3(i,i,0))
			"brownie":
				var bm = K.food(Color("4a2616"),{"gloss":0.3,"grain":0.4,"grain_color":Color("2a140a")})
				for i in range(6):
					var a = i*1.05
					K.put(pieces,K.rounded_box(Vector3.ONE*0.14,0.02,2),bm,Vector3(cos(a)*rr*0.82,mid,sin(a)*rr*0.82),Vector3(i*0.3,i,0))
			"bean":
				var am = K.food(Color("6d2b26"),{"gloss":0.9,"shine":40.0})
				for i in range(10):
					var a = i*0.63
					K.put(pieces,K.blob(0.04,0.1,2.0,i,0.8,8),am,Vector3(cos(a)*rr*0.9,mid,sin(a)*rr*0.9))
		cols.append({"col":col,"mat":mat,"from":L[0],"to":L[1],"pieces":pieces})
	return {"g":g,"cols":cols}

## Layering a parfait: crunchy flakes, cream, fruit, cream, one by one.
func build_layer(id: String) -> void:
	var pg = parfait_glass(id,Vector3(-0.1,0,0))
	var g = pg.g
	var bag = piping_bag()
	frame(Vector3(0.3,2.9,5.4),Vector3(0,1.05,0),30)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var holding: bool = s.get("holding",false)
		var cols: Array = pg.cols
		var shown = k*cols.size()
		var top_y = g.bottom
		for i in range(cols.size()):
			var c = cols[i]
			var f = clampf(shown-i,0.0,1.0)
			var lvl = lerpf(c.from,c.to,f)
			(c.mat as ShaderMaterial).set_shader_parameter("level",lvl)
			c.col.visible = f > 0.01
			c.pieces.visible = f > 0.6
			if f > 0.0: top_y = lvl
		bag.position = g.node.position+Vector3(0.05,top_y+0.5+0.05*sin(t*3.0),0)
		bag.rotation = Vector3(0,0,0.15)
		var sq = 1.0+(0.05*sin(t*20.0) if holding else 0.0)
		bag.scale = Vector3(sq,2.0-sq,sq)*0.9

## Topping the parfait: a scoop of ice cream, whipped cream and garnish.
func build_parfait_top(id: String) -> void:
	var pg = parfait_glass(id,Vector3.ZERO)
	var g = pg.g
	var top = parfait_topping(id,g.node,g.top)
	frame(Vector3(0.2,3.2,5.0),Vector3(0,1.35,0),30)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		top.scoop.scale = Vector3.ONE*lerpf(0.15,1.0,k)
		top.scoop.visible = k > 0.02
		top.extra.visible = k > 0.85

func parfait_topping(id: String, parent: Node3D, rim: float) -> Dictionary:
	var flavor = {"parfait_matcha":Color("b9d48a"),"parfait_choco":Color("7a4a32")}.get(id,Color("fff3e2"))
	var scoop = ice_cream(parent,flavor,0.33)
	scoop.position = Vector3(0,rim-0.04,0)
	var extra = Node3D.new()
	parent.add_child(extra)
	var whip = K.food(Color("fffaf2"),{"wrap":0.55,"gloss":0.45,"shine":22.0})
	for i in range(3):
		var a = PI*0.25+i*2.1
		K.put(extra,piped_swirl(Vector3(cos(a)*0.32,rim-0.02,sin(a)*0.32),0.13,2.2,0.18,0.05),whip)
	var wafer = K.food(Color("efc27a"),{"grain":0.3,"grain_color":Color("c99448"),"gloss":0.2})
	K.put(extra,K.rounded_box(Vector3(0.12,0.75,0.05),0.02,2),wafer,Vector3(0.2,rim+0.42,-0.12),Vector3(0.1,0.3,-0.35))
	match id:
		"parfait_choco":
			var stick = K.food(Color("4a2616"),{"gloss":1.0})
			K.put(extra,K.sweep(PackedVector3Array([Vector3(-0.25,rim,0),Vector3(-0.45,rim+0.8,0.05)]),K.circle_section(8),PackedFloat32Array([0.03,0.03]),0.0,true,Vector3.FORWARD),stick)
		"parfait_matcha":
			var dango = K.food(Color("fbf6ee"),{"wrap":0.5,"gloss":0.6})
			for i in range(3): K.put(extra,K.blob(0.08,0.02,1.0,i,1.0,12),dango,Vector3(-0.3+i*0.05,rim+0.06+i*0.02,0.2))
		_:
			var red = K.food(Color("e02a44"),{"gloss":1.0,"shine":45.0,"translucency":0.25})
			for i in range(3):
				var b = strawberry(extra,red)
				b.position = Vector3(cos(i*2.1+1.0)*0.25,rim+0.12,sin(i*2.1+1.0)*0.25)
				b.rotation = Vector3(0.3,i,0.6)
	cherry_node(extra).position = Vector3(0.02,rim+0.5,0.02)
	return {"scoop":scoop,"extra":extra}


## A scoop of ice cream: a smooth, softly dented ball with the ruffled skirt
## the scoop leaves where it was pressed off.
func ice_cream(parent: Node3D, c: Color, r: float = 0.34) -> Node3D:
	var holder = Node3D.new()
	parent.add_child(holder)
	var mat = K.food(c,{"wrap":0.6,"gloss":0.55,"shine":16.0,"rim":0.3,"grain":0.08,"grain_color":c.darkened(0.08),"grain_scale":30.0})
	K.put(holder,K.blob(r,0.045,1.1,11,0.88,30),mat,Vector3(0,r*0.62,0))
	K.put(holder,K.blob(r*1.08,0.16,3.2,12,0.32,30),mat,Vector3(0,r*0.18,0))
	return holder


# ================================================================ finished models
static func has_model(id: String) -> bool:
	return id in MODELS

## Builds a finished dish under `holder` (used by the game world and icons):
## the same glasses, drinks and garnish the making scenes end with.
static func build_model(holder: Node3D, id: String) -> void:
	K.instance_model(holder,id,func(t: Node3D) -> void:
		var b = Bake3D.new()
		b.root = t
		b.model(id))

func model(id: String) -> void:
	match id:
		"latte":
			var cup = Node3D.new()
			root.add_child(cup)
			latte_cup(cup)
			var surf_mat = K.liquid_top(Color("7a4524"),Color("b9804e"))
			surf_mat.set_shader_parameter("crema",1.0)
			surf_mat.set_shader_parameter("art",1.0)
			surf_mat.set_shader_parameter("heart",1.0)
			K.put(cup,K.disc(1.0,96),surf_mat,Vector3(0,0.74,0),Vector3.ZERO,Vector3(0.68,1,0.68))
		"cocoa":
			var gc = glass("mug",Vector3.ZERO)
			glass_handle(gc)
			var drc = drink(gc,Color("7a3f20"),Color("3e1c0c"),0.45,Color("8a4a28"))
			set_level(drc,0.78)
			cocoa_topping(gc)
		"vienna":
			var spec = drink_spec("vienna")
			var g = glass("mug",Vector3.ZERO)
			glass_handle(g)
			var dr = drink(g,spec.top,spec.bottom,spec.clarity,Color("7a4a2c"))
			var y = set_level(dr,0.8)
			var cl = vienna_cloud(g,y)
			(cl.mat as ShaderMaterial).set_shader_parameter("dust",0.55)
		"grape_jelly":
			var spec2 = drink_spec("grape_jelly")
			var g2 = glass("goblet",Vector3.ZERO)
			var dr2 = drink(g2,spec2.top,spec2.bottom,spec2.clarity)
			dr2.col.material_override = jelly_mat()
			dr2.top.material_override = jelly_top_mat()
			set_level(dr2,0.9)
			grapes(g2)
			var mint = K.food(Color("4fae5a"),{"gloss":0.6})
			K.put(g2.node,K.blob(0.09,0.15,2.0,4,0.2,10),mint,Vector3(0.1,g2.top-0.02,0.05),Vector3(0.2,0.5,0.1),Vector3(1.4,1,0.8))
		"parfait","parfait_matcha","parfait_choco":
			var pg = parfait_glass(id,Vector3.ZERO)
			parfait_topping(id,pg.g.node,pg.g.top)
		_:
			drink_model(id)

func drink_model(id: String) -> void:
	var spec = drink_spec(id)
	var g = glass(spec.glass,Vector3.ZERO)
	var dr = drink(g,spec.top,spec.bottom,spec.clarity)
	var y = set_level(dr,0.9)
	var mat: ShaderMaterial = dr.mat
	if spec.get("puree",false):
		# Pink strawberry milk below; the fresh milk floats on top and only
		# feathers a little into it.
		mat.set_shader_parameter("layer_color",Color("fff8f2"))
		mat.set_shader_parameter("layer_above",1.0)
		mat.set_shader_parameter("layer_soft",0.03)
		mat.set_shader_parameter("marble",0.1)
		mat.set_shader_parameter("layer_y",g.bottom+(g.top-g.bottom)*0.9*0.66)
		mat.set_shader_parameter("layer_soft",0.07)
		(dr.top_mat as ShaderMaterial).set_shader_parameter("color",Color("fff6ee"))
		berry_chunks(g)
	if spec.get("matcha",false):
		mat.set_shader_parameter("layer_color",Color("7aa83e"))
		mat.set_shader_parameter("layer_above",1.0)
		mat.set_shader_parameter("layer_soft",0.06)
		mat.set_shader_parameter("marble",0.16)
		mat.set_shader_parameter("layer_y",g.bottom+(g.top-g.bottom)*0.9*0.55)
		(dr.top_mat as ShaderMaterial).set_shader_parameter("color",Color("8cb84c"))
	if spec.get("ice",0) > 0:
		var cubes = ice_cubes(g.node,spec.ice,y-0.42,radius_at(g.inner,y-0.3)*0.45)
	match id:
		"tea":
			var head = K.liquid(Color("f6d7b0"),Color("e6b07a"),y-0.12,y,0.1)
			head.set_shader_parameter("floor_level",y-0.12)
			head.set_shader_parameter("level",y)
			K.put(g.node,K.lathe(g.liquid_profile,56),head)
			(dr.top_mat as ShaderMaterial).set_shader_parameter("color",Color("f3dcc0"))
			(dr.top_mat as ShaderMaterial).set_shader_parameter("foam",0.9)
			lemon_slice(g.node,Vector3(0.42,g.top-0.05,0.18))
			straw(g.node,Vector3(-0.14,g.top-0.6,0.05),g.top+0.5,Color("f2a33a"),-0.16)
		"strawberrymilk":
			var red = K.food(Color("e02a44"),{"gloss":1.0,"shine":45.0,"translucency":0.25})
			var berry = strawberry(g.node,red)
			berry.position = Vector3(0.44,g.top+0.04,0.12)
			berry.rotation = Vector3(0,0,-0.7)
			straw(g.node,Vector3(-0.14,g.top-0.6,0.05),g.top+0.5,Color("f06a8a"),-0.16)
		"matchalatte":
			straw(g.node,Vector3(-0.14,g.top-0.6,0.05),g.top+0.5,Color("7aa83e"),-0.16)
		"soda_melon","soda_blue","coffee_float":
			var sc = ice_cream(g.node,Color("fff6e6"),0.34)
			sc.position = Vector3(0,g.top-0.06,0)
			cherry_node(g.node).position = Vector3(0.05,g.top+0.5,0.02)
			straw(g.node,Vector3(-0.16,g.top-0.55,0.05),g.top+0.55,Color("f06a8a"),-0.18)
			if spec.glass == "soda": long_spoon(g.node,Vector3(0.18,g.top-0.6,-0.08),0.22)
		"foam_tea","foam_matcha":
			var fm = K.liquid(Color("fffaf2"),Color("f4e6cf"),y,g.top,0.05)
			fm.set_shader_parameter("cloud",0.4)
			var cap_y = g.top-0.06
			fm.set_shader_parameter("floor_level",y-0.35)
			fm.set_shader_parameter("level",cap_y)
			(dr.mat as ShaderMaterial).set_shader_parameter("level",y-0.35)
			K.put(g.node,K.lathe(g.liquid_profile,56),fm)
			var cap = K.liquid_top(Color("fff8ee") if id == "foam_tea" else Color("b8cf7a"),Color("fffdf8"))
			cap.set_shader_parameter("foam",1.0)
			var r = radius_at(g.inner,cap_y)-0.008
			dr.top.position.y = cap_y+0.004
			dr.top.scale = Vector3(r,1,r)
			dr.top.material_override = cap

func latte_cup(cup: Node3D) -> void:
	# A latte bowl in sage glaze, white inside, on a matching saucer with a
	# white well; a teaspoon and a little shortbread heart beside it.
	var sage = K.food(Color("9fc2a9"),{"gloss":1.1,"shine":60.0,"rim":0.25,"wrap":0.3,"grain":0.12,"grain_color":Color("7fa68c"),"grain_scale":40.0})
	var white = K.food(Color("fffaf2"),{"gloss":1.2,"shine":70.0,"rim":0.15,"wrap":0.3})
	var saucer_out = profile([[0,0],[0.42,0],[0.46,0.015],[0.5,0.04],[0.88,0.08],[1.06,0.15],[1.09,0.17]])
	var saucer_in = profile([[1.09,0.17],[1.06,0.175],[0.88,0.115],[0.56,0.085],[0.5,0.075],[0,0.075]])
	K.put(cup,K.lathe(saucer_out,80),sage)
	K.put(cup,K.lathe(saucer_in,80),white)
	var bowl_out = profile([[0,0.075],[0.27,0.075],[0.29,0.09],[0.29,0.13],[0.33,0.16],[0.52,0.34],[0.66,0.58],[0.71,0.74],[0.725,0.79]])
	var bowl_in = profile([[0.725,0.79],[0.71,0.8],[0.69,0.77],[0.645,0.6],[0.5,0.38],[0.3,0.22],[0,0.2]])
	K.put(cup,K.lathe(bowl_out,80),sage)
	K.put(cup,K.lathe(bowl_in,80),white)
	var path = PackedVector3Array()
	for i in range(17):
		var a = -PI*0.55+PI*1.05*i/16.0
		path.append(Vector3(0.7+cos(a)*0.15,0.5+sin(a)*0.16,0))
	var radii = PackedFloat32Array()
	for i in range(17): radii.append(0.035+0.012*sin(PI*i/16.0))
	K.put(cup,K.sweep(path,K.circle_section(12,0.6),radii,0.0,true,Vector3.FORWARD),sage)
	# Teaspoon resting on the saucer.
	var steel = K.steel()
	var sp = Node3D.new()
	sp.position = Vector3(0.38,0.12,0.72)
	sp.rotation = Vector3(0,-0.5,0)
	cup.add_child(sp)
	K.put(sp,K.lathe(profile([[0,0],[0.07,0.005],[0.1,0.025],[0.095,0.03],[0,0.02]]),24),steel,Vector3.ZERO,Vector3.ZERO,Vector3(1,1,1.5))
	K.put(sp,K.sweep(PackedVector3Array([Vector3(0.1,0.02,0),Vector3(0.34,0.04,0),Vector3(0.62,0.07,0)]),K.circle_section(8,0.4),PackedFloat32Array([0.02,0.016,0.024]),0.0,true),steel)
	# A shortbread heart.
	var biscuit = K.food(Color("f0c57e"),{"grain":0.35,"grain_color":Color("d49a50"),"grain_scale":30.0,"gloss":0.2})
	var hb = Node3D.new()
	hb.position = Vector3(-0.62,0.11,0.6)
	hb.rotation = Vector3(0,0.6,0)
	cup.add_child(hb)
	var heart_pts = PackedVector2Array()
	for i in range(40):
		var a = -TAU*i/40.0
		heart_pts.append(Vector2(16.0*pow(sin(a),3),13.0*cos(a)-5.0*cos(2*a)-2.0*cos(3*a)-cos(4*a))/17.0*0.16)
	var hp = PackedVector3Array([Vector3(0,0,0),Vector3(0,0.05,0)])
	K.put(hb,K.sweep(hp,heart_pts,PackedFloat32Array([1.0,1.0]),0.0,true,Vector3.FORWARD),biscuit,Vector3.ZERO,Vector3(PI*0.5,0,0))
	contact_shadow(cup,Vector3.ZERO,1.05)


func cocoa_mug(parent: Node3D) -> Node3D:
	var mug = Node3D.new()
	parent.add_child(mug)
	var glaze = K.food(Color("f4b6c6"),{"gloss":1.0,"shine":55.0,"rim":0.2})
	var body = profile([[0,0],[0.42,0],[0.46,0.02],[0.48,0.08],[0.5,1.05],[0.505,1.12],[0.49,1.14],[0.47,1.12],[0.465,0.16],[0,0.13]])
	K.put(mug,K.lathe(body,64),glaze)
	var path = PackedVector3Array()
	for i in range(15):
		var a = -PI*0.45+PI*0.9*i/14.0
		path.append(Vector3(0.5+cos(a)*0.22,0.6+sin(a)*0.28,0))
	var radii = PackedFloat32Array()
	for i in range(15): radii.append(0.055)
	K.put(mug,K.sweep(path,K.circle_section(10,0.7),radii,0.0,true,Vector3.FORWARD),glaze)
	contact_shadow(mug,Vector3.ZERO,0.55)
	return mug


## Clear muscat jelly: a lightly tinted, glossy, see-through body.
func jelly_mat() -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = K.GLASS
	m.set_shader_parameter("tint",Color(0.52,0.82,0.22))
	m.set_shader_parameter("body",0.6)
	m.set_shader_parameter("edge",0.7)
	m.set_shader_parameter("reflections",1.2)
	m.render_priority = 0
	return m

func jelly_top_mat() -> ShaderMaterial:
	var m = jelly_mat()
	m.set_shader_parameter("body",0.5)
	m.render_priority = 1
	return m
