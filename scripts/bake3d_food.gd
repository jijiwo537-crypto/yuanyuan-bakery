class_name BakeFood3D
extends "res://scripts/bake3d.gd"
## The 3D making scenes for food (the drinks live in bake3d.gd). Baked
## things sit on a rack in a glowing oven and brown in their material:
## raw → the ideal golden exactly as the PERFECT window opens, held through
## it, then darker and smoking. Fried, griddled and ironed things work the
## same way in their pan, pot or iron; held steps (piping, drizzling,
## glazing, layering, wrapping) finish exactly at the gold band's centre.

const PERFECT = 0.62

const FOOD_SCENES = {
	"creampuff": ["bake","fill"], "pudding": ["bake"], "strawberry": ["bake","pipe"], "cheesecake": ["bake","ladle"], "prism": ["bake","glaze"], "macaron": ["pipe"],
	"roll": ["bake","spread"], "castella": ["bake"], "matcha": ["bake","pipe"], "tart": ["bake","ladle"], "cupcake": ["bake","pipe"],
	"cookie": ["bake"], "souffle": ["bake"], "souffle_matcha": ["bake"], "lava": ["bake"], "redbean_bun": ["knead","bake"],
	"waffle_honey": ["waffle","drizzle"], "waffle_choco": ["waffle","drizzle"], "waffle_berry": ["waffle","pipe"],
	"dorayaki": ["griddle"], "fluffy": ["griddle","pipe"],
	"mille_berry": ["crepe","layer"], "mille_matcha": ["crepe","layer"], "mille_choco": ["crepe","layer"],
	"donut": ["fry","dip"], "donut_plain": ["knead","fry","dust"], "donut_choco": ["knead","fry","dip"], "donut_milk": ["knead","fry","drizzle"],
	"mochi": ["knead","wrap"],
	"toast_crumble": ["spread","toast"], "toast_choco": ["spread","toast"], "toast_berry": ["spread","toast"],
	"toast_peanut": ["spread","toast"], "toast_matcha": ["spread","toast"],
	"brownie": ["bake"], "eggtart": ["bake"],
}
## Dishes whose first step whisks a batter in the glass mixing bowl.
const WHISKED = ["pudding","strawberry","matcha","macaron","cookie","cupcake","roll","tart","creampuff","cheesecake","prism",
	"waffle_honey","waffle_choco","waffle_berry","brownie","souffle","souffle_matcha","lava","fluffy","castella","dorayaki","eggtart"]

static func supports(d: Dictionary, v: String) -> bool:
	var id = str(d.get("id",""))
	if FOOD_SCENES.has(id) and v in FOOD_SCENES[id]: return true
	if v == "whisk" and id in WHISKED: return true
	return DRINK_SCENES.has(id) and v in DRINK_SCENES[id]

static func has_model(id: String) -> bool:
	return id in MODELS or id in FOOD_MODELS

const FOOD_MODELS = ["dorayaki","redbean_bun","souffle","souffle_matcha","lava","creampuff","mille_berry","mille_matcha","mille_choco"]

static func build_model(holder: Node3D, id: String) -> void:
	K.instance_model(holder,id,func(t: Node3D) -> void:
		var b = BakeFood3D.new()
		b.root = t
		if id in FOOD_MODELS: b.food_model(id)
		else: b.model(id))

func build(s: BakeStage, d: Dictionary, v: String) -> bool:
	var id = str(d.get("id",""))
	if not (FOOD_SCENES.has(id) and v in FOOD_SCENES[id]) and not (v == "whisk" and id in WHISKED): return super.build(s,d,v)
	stage = s
	root = s.set_root
	dish = d
	verb = v
	match v:
		"bake": build_bake(id)
		"whisk": build_whisk(id)
		"waffle": build_waffle(id)
		"griddle": build_griddle(id)
		"crepe": build_crepe(id)
		"fry": build_fry(id)
		"knead": build_knead(id)
		"wrap": build_wrap()
		"pipe": build_pipe_food(id)
		"drizzle": build_drizzle(id)
		"dip": build_dip(id)
		"dust": build_dust()
		"spread": build_spread_toast(id) if id.begins_with("toast_") else build_spread_roll()
		"toast": build_toast(id)
		"layer": build_layer_mille(id)
		"ladle": build_ladle(id)
		"glaze": build_glaze()
		"fill": build_fill_puff()
		_: return false
	return true

func food_model(id: String) -> void:
	food_model_impl(id)

# ================================================================== doneness
static func cooked(d: float, zone: float) -> float:
	return smoothstep(0.0,PERFECT-zone,d)

static func overdone(d: float, zone: float) -> float:
	return smoothstep(PERFECT+zone,1.0,d)

## The browning parameter for the food shader: 1 is the ideal colour.
static func brown_of(d: float, zone: float) -> float:
	return cooked(d,zone)+overdone(d,zone)

func set_brown(mats: Array, d: float, zone: float) -> void:
	var b = brown_of(d,zone)
	for m in mats: (m as ShaderMaterial).set_shader_parameter("brown",b)

## Batter, dough and pastry: raw colour, ideal golden, burnt.
func bake_mat(raw: Color, gold: Color, opt: Dictionary = {}) -> ShaderMaterial:
	var o = {"gloss":0.25,"shine":24.0,"wrap":0.35,"rim":0.25,"grain":0.12,"grain_color":raw.darkened(0.12),"grain_scale":26.0,
		"gold":gold,"burnt":opt.get("burnt",Color("2a170c")),"brown_top":0.8}
	o.merge(opt,true)
	return K.food(raw,o)

# ===================================================================== oven
## Inside the oven: dark enamel, glowing elements top and bottom, a rack,
## and a warm light that comes up as it heats.
func oven_cavity() -> Dictionary:
	var enamel = K.food(Color("3b2c27"),{"gloss":0.45,"shine":20.0,"rim":0.1,"line":false,"shade":Color(0.5,0.4,0.42)})
	var cav = Node3D.new()
	root.add_child(cav)
	K.put(cav,K.rounded_box(Vector3(5.2,3.2,0.12),0.05,2),enamel,Vector3(0,1.1,-1.35))
	K.put(cav,K.rounded_box(Vector3(5.2,0.12,3.2),0.05,2),enamel,Vector3(0,-0.42,0.2))
	K.put(cav,K.rounded_box(Vector3(5.2,0.12,3.2),0.05,2),enamel,Vector3(0,2.55,0.2))
	for x in [-2.55,2.55]: K.put(cav,K.rounded_box(Vector3(0.12,3.2,3.2),0.05,2),enamel,Vector3(x,1.1,0.2))
	var coil_mat = K.food(Color("ff6a2a"),{"glow":0.6,"gloss":0.6,"line":false})
	for y in [2.3,-0.3]:
		var path = PackedVector3Array()
		for i in range(41):
			var u = i/40.0
			path.append(Vector3(-2.2+u*4.4,y,-0.9+0.9*(0.5+0.5*sin(u*TAU*5.0))))
		var radii = PackedFloat32Array()
		for i in range(41): radii.append(0.035)
		K.put(cav,K.sweep(path,K.circle_section(8),radii,0.0,true),coil_mat)
	var steel = K.steel()
	for i in range(7):
		var z = -1.0+i*0.34
		K.put(cav,K.sweep(PackedVector3Array([Vector3(-2.4,-0.02,z),Vector3(2.4,-0.02,z)]),K.circle_section(8),PackedFloat32Array([0.022,0.022]),0.0,true),steel)
	for x in [-2.0,2.0]:
		K.put(cav,K.sweep(PackedVector3Array([Vector3(x,-0.02,-1.1),Vector3(x,-0.02,1.1)]),K.circle_section(8),PackedFloat32Array([0.026,0.026]),0.0,true),steel)
	var lamp = OmniLight3D.new()
	lamp.position = Vector3(0,1.9,0.6)
	lamp.omni_range = 6.0
	lamp.light_color = Color(1.0,0.82,0.62)
	lamp.light_energy = 0.15
	cav.add_child(lamp)
	stage.backdrop.visible = false
	frame(Vector3(0,1.9,4.4),Vector3(0,0.3,0),31)
	return {"coil":coil_mat,"lamp":lamp}

func heat_oven(ov: Dictionary, d: float) -> void:
	var on = smoothstep(0.0,0.2,d)
	(ov.coil as ShaderMaterial).set_shader_parameter("glow",0.5+1.6*on*(0.85+0.15*sin(t*6.0)))
	ov.lamp.light_energy = 0.15+0.35*on

func tray(at: Vector3, size: Vector2) -> Node3D:
	var tr = Node3D.new()
	tr.position = at
	root.add_child(tr)
	var steel = K.steel()
	K.put(tr,K.rounded_box(Vector3(size.x,0.05,size.y),0.02,2),steel,Vector3(0,0.025,0))
	for s in [-1,1]:
		K.put(tr,K.rounded_box(Vector3(size.x,0.1,0.05),0.02,2),steel,Vector3(0,0.06,s*size.y*0.5))
		K.put(tr,K.rounded_box(Vector3(0.05,0.1,size.y),0.02,2),steel,Vector3(s*size.x*0.5,0.06,0))
	return tr

func steam_cards(count: int, at: Vector3, spread: float) -> Array:
	var out = []
	for i in range(count):
		var q = MeshInstance3D.new()
		q.mesh = QuadMesh.new()
		(q.mesh as QuadMesh).size = Vector2(0.9,1.5)
		q.material_override = K.steam_mat(i*1.9+0.4)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.position = at+Vector3((i-(count-1)*0.5)*spread,0,0)
		root.add_child(q)
		out.append(q)
	return out

func set_steam(cards: Array, amount: float, smoke: float = 0.0) -> void:
	for q in cards:
		var m: ShaderMaterial = q.material_override
		m.set_shader_parameter("amount",amount+smoke)
		m.set_shader_parameter("color",Color(1,1,1).lerp(Color(0.45,0.4,0.4),clampf(smoke,0.0,1.0)))

# ===================================================================== bake
func build_bake(id: String) -> void:
	var ov = oven_cavity()
	var item: Dictionary
	match id:
		"pudding": item = pudding_bath()
		"strawberry","cheesecake","prism": item = round_cake(id)
		"roll": item = sheet_sponge()
		"castella": item = castella_frame()
		"matcha","tart": item = tart_shells()
		"cupcake": item = cupcakes()
		"cookie": item = cookies()
		"souffle","souffle_matcha","lava": item = ramekins(id)
		"redbean_bun": item = buns()
		"creampuff": item = choux_item()
		"brownie": item = brownie_tin()
		"eggtart": item = egg_tarts()
	var steam = steam_cards(3,Vector3(0,1.25,0.2),0.7)
	updater = func(s: Dictionary) -> void:
		var d: float = s.get("d",0.0)
		var z: float = s.get("zone",0.07)
		heat_oven(ov,d)
		item.update.call(d,z)
		set_steam(steam,0.0,overdone(d,z)*1.1)

## Showa pudding cups steaming in a hot water bath.
func pudding_bath() -> Dictionary:
	var bath = tray(Vector3(0,0,0),Vector2(3.0,1.3))
	var steel = K.steel()
	for s in [-1,1]:
		K.put(bath,K.rounded_box(Vector3(3.0,0.42,0.05),0.02,2),steel,Vector3(0,0.21,s*0.65))
		K.put(bath,K.rounded_box(Vector3(0.05,0.42,1.3),0.02,2),steel,Vector3(s*1.5,0.21,0))
	var water = ShaderMaterial.new()
	water.shader = K.GLASS
	water.set_shader_parameter("tint",Color(0.75,0.9,1.0))
	water.set_shader_parameter("body",0.35)
	water.render_priority = 1
	K.put(bath,K.rounded_box(Vector3(2.9,0.02,1.2),0.01,2),water,Vector3(0,0.3,0))
	var cups = []
	for i in range(3):
		var g = glass("tumbler",Vector3(-0.95+i*0.95,0.04,0),bath)
		g.node.scale = Vector3(0.78,0.36,0.78)
		var dr = drink(g,Color("f9d77a"),Color("f3c55c"),0.35,Color("fbe39a"))
		var mat: ShaderMaterial = dr.mat
		mat.set_shader_parameter("layer_color",Color("8a3c12"))
		mat.set_shader_parameter("layer_above",0.0)
		mat.set_shader_parameter("layer_y",0.42)
		mat.set_shader_parameter("layer_soft",0.03)
		set_level(dr,0.8)
		cups.append(dr)
	return {"update":func(d: float, z: float) -> void:
		var c = cooked(d,z)
		var o = overdone(d,z)
		for dr in cups:
			var top: ShaderMaterial = dr.top_mat
			top.set_shader_parameter("ripple",2.2*(1.0-c))
			top.set_shader_parameter("color",Color("fbe7a8").lerp(Color("f8d27a"),c).lerp(Color("c8873a"),o))
			top.set_shader_parameter("highlight",0.3+0.6*c)
			top.set_shader_parameter("fizz",o*0.9)
			(dr.mat as ShaderMaterial).set_shader_parameter("top_color",Color("fbe39a").lerp(Color("f6cf68"),c).lerp(Color("d89b48"),o))
	}

## A round cake tin: the batter rises into a dome and browns on top.
func round_cake(id: String) -> Dictionary:
	var tin = Node3D.new()
	root.add_child(tin)
	var steel = K.steel()
	K.put(tin,K.lathe(profile([[0,0],[0.86,0],[0.88,0.02],[0.88,0.52],[0.9,0.54],[0.86,0.55],[0.85,0.52],[0.85,0.04],[0,0.03]]),80),steel)
	var raw = {"cheesecake":Color("fbf1d8"),"prism":Color("e9dcff")}.get(id,Color("fbe3a2"))
	var gold = {"cheesecake":Color("dfae6a"),"prism":Color("c9a0e8")}.get(id,Color("cf9550"))
	var mat = bake_mat(raw,gold,{"brown_top":0.95,"grain":0.18})
	var cake = K.put(tin,K.lathe(profile([[0,0.03],[0.845,0.03],[0.845,0.36],[0.82,0.42],[0.66,0.47],[0.36,0.495],[0,0.5]]),80),mat)
	return {"update":func(d: float, z: float) -> void:
		var r = cooked(d,z)-0.15*overdone(d,z)
		cake.scale = Vector3(1.0,lerpf(0.62,1.08,r),1.0)
		set_brown([mat],d,z)
	}

## A shallow sheet pan of sponge for the Swiss roll.
func sheet_sponge() -> Dictionary:
	var pan = tray(Vector3.ZERO,Vector2(3.0,1.9))
	var paper = K.food(Color("fffaf0"),{"wrap":0.5,"line":false})
	K.put(pan,K.rounded_box(Vector3(2.92,0.02,1.82),0.01,2),paper,Vector3(0,0.06,0))
	var mat = bake_mat(Color("fbe6a8"),Color("cf8a3e"),{"brown_top":1.0,"grain":0.2})
	var sponge = K.put(pan,K.rounded_box(Vector3(2.8,0.2,1.72),0.06,4),mat,Vector3(0,0.15,0))
	return {"update":func(d: float, z: float) -> void:
		var r = cooked(d,z)
		sponge.scale = Vector3(1,lerpf(0.55,1.0,r),1)
		sponge.position.y = 0.07+0.1*lerpf(0.55,1.0,r)
		set_brown([mat],d,z)
	}

## Castella in its wooden frame, lined with paper; the top goes deep brown.
func castella_frame() -> Dictionary:
	var fr = Node3D.new()
	root.add_child(fr)
	var wood = K.food(Color("e6c79a"),{"grain":0.45,"grain_color":Color("b98c56"),"grain_scale":5.0,"gloss":0.15,"wrap":0.3})
	var paper = K.food(Color("fffaf0"),{"wrap":0.5,"gloss":0.1})
	for s in [-1,1]:
		K.put(fr,K.rounded_box(Vector3(2.3,0.62,0.12),0.03,2),wood,Vector3(0,0.31,s*0.62))
		K.put(fr,K.rounded_box(Vector3(0.12,0.62,1.36),0.03,2),wood,Vector3(s*1.15,0.31,0))
		K.put(fr,K.rounded_box(Vector3(2.08,0.72,0.02),0.005,1),paper,Vector3(0,0.36,s*0.55))
		K.put(fr,K.rounded_box(Vector3(0.02,0.72,1.1),0.005,1),paper,Vector3(s*1.04,0.36,0))
	var mat = bake_mat(Color("fbe08a"),Color("7a3a12"),{"brown_top":1.0,"grain":0.1,"burnt":Color("1e0d06")})
	var cake = K.put(fr,K.rounded_box(Vector3(2.06,0.5,1.08),0.04,3),mat,Vector3(0,0.25,0))
	return {"update":func(d: float, z: float) -> void:
		var r = cooked(d,z)
		cake.scale = Vector3(1,lerpf(0.7,1.1,r),1)
		cake.position.y = 0.25*lerpf(0.7,1.1,r)
		set_brown([mat],d,z)
	}

## Fluted tart shells blind-baking under ceramic baking beans.
func tart_shells() -> Dictionary:
	tray(Vector3.ZERO,Vector2(3.0,1.6))
	var mat = bake_mat(Color("f8e2b0"),Color("d99a4c"),{"brown_top":0.5,"grain":0.25})
	var mats = [mat]
	var shell_prof = profile([[0,0.05],[0.62,0.05],[0.67,0.07],[0.71,0.11],[0.73,0.3],[0.75,0.32],[0.72,0.34],[0.69,0.31],[0.67,0.13],[0.61,0.11],[0,0.11]])
	var shell_mesh = K.fluted(shell_prof,20,0.035,96,0.08,0.33)
	var bean = K.food(Color("e8dccb"),{"gloss":0.6,"shine":30.0,"line":Color(0.62,0.55,0.48)})
	var bean_mesh = SphereMesh.new()
	bean_mesh.radius = 0.055
	bean_mesh.height = 0.11
	bean_mesh.radial_segments = 12
	bean_mesh.rings = 6
	for i in range(2):
		var sh = Node3D.new()
		sh.position = Vector3(-0.78+i*1.56,0.0,0)
		root.add_child(sh)
		K.put(sh,shell_mesh,mat)
		for j in range(34):
			var a = j*2.399
			var r = sqrt(fposmod(j*0.618,1.0))*0.55
			K.put(sh,bean_mesh,bean,Vector3(cos(a)*r,0.16+0.03*(j%3),sin(a)*r))
	return {"update":func(d: float, z: float) -> void: set_brown(mats,d,z)}

## Three cupcakes in pleated paper cases, domes rising.
func cupcakes() -> Dictionary:
	tray(Vector3.ZERO,Vector2(3.0,1.4))
	var cols = [Color("f7b6c8"),Color("bfe6d3"),Color("fde3a8")]
	var mat = bake_mat(Color("fbe4a8"),Color("d4904a"),{"brown_top":0.9,"grain":0.18})
	var domes = []
	var liner_prof = profile([[0,0.05],[0.3,0.05],[0.31,0.06],[0.38,0.44],[0.39,0.45],[0.38,0.455],[0.37,0.44],[0.3,0.075],[0,0.07]])
	var liner = K.fluted(liner_prof,22,0.05,88,0.06,0.46)
	var dome_mesh = K.lathe(profile([[0,0.4],[0.37,0.4],[0.41,0.46],[0.39,0.54],[0.28,0.62],[0.12,0.66],[0,0.67]]),64)
	for i in range(3):
		var c = Node3D.new()
		c.position = Vector3(-0.95+i*0.95,0,0)
		root.add_child(c)
		K.put(c,liner,K.food(cols[i],{"gloss":0.5,"shine":30.0,"wrap":0.3}))
		var dm = K.put(c,dome_mesh,mat)
		domes.append(dm)
	return {"update":func(d: float, z: float) -> void:
		var r = cooked(d,z)
		for dm in domes:
			dm.scale = Vector3(1.0+0.04*r,lerpf(0.86,1.12,r),1.0+0.04*r)
		set_brown([mat],d,z)
	}

## Piped butter rosettes on parchment, colouring from the ridges in.
func cookies() -> Dictionary:
	var pan = tray(Vector3.ZERO,Vector2(3.2,2.0))
	K.put(pan,K.rounded_box(Vector3(3.1,0.01,1.9),0.005,1),K.food(Color("fffaf0"),{"line":false}),Vector3(0,0.06,0))
	var mat = bake_mat(Color("fbe7b8"),Color("d6913e"),{"brown_top":0.2,"grain":0.15,"gloss":0.35})
	var ring = K.rosette_ring(0.17,0.085)
	var all = []
	for i in range(8):
		var ck = K.put(root,ring,mat,Vector3(-1.1+(i%4)*0.73,0.1,-0.42+(i/4)*0.84),Vector3(0,i*0.8,0),Vector3(1,0.55,1))
		all.append(ck)
	return {"update":func(d: float, z: float) -> void:
		var r = cooked(d,z)
		for ck in all: ck.scale = Vector3(1.0+0.07*r,0.55-0.06*r,1.0+0.07*r)
		set_brown([mat],d,z)
	}

## White fluted ramekins: soufflés climb out in a straight-sided hat and
## brown on top; a lava cake barely rises and cracks.
func ramekins(id: String) -> Dictionary:
	var lava = id == "lava"
	var matcha = id == "souffle_matcha"
	var count = 1 if lava else 2
	var raw = Color("5a2c18") if lava else (Color("dfeab0") if matcha else Color("fbe8b8"))
	var gold = Color("3e1d0e") if lava else (Color("98b05a") if matcha else Color("c98234"))
	var mat = bake_mat(raw,gold,{"brown_top":1.0,"grain":0.25 if lava else 0.12,"burnt":Color("150a05")})
	var cakes = []
	for i in range(count):
		var r = ramekin(root,Vector3((-0.62+i*1.24) if count == 2 else 0.0,0,0))
		var col = K.put(r,K.lathe(profile([[0,0.05],[0.42,0.05],[0.42,0.5],[0.43,0.6],[0.425,0.7],[0.37,0.78],[0.2,0.81],[0,0.82]]),72),mat)
		cakes.append(col)
	return {"update":func(d: float, z: float) -> void:
		var c = cooked(d,z)
		var o = overdone(d,z)
		for col in cakes:
			var h = lerpf(0.62,0.7,c) if lava else lerpf(0.62,1.14,c)-0.12*o
			col.scale = Vector3(1,h,1)
		set_brown([mat],d,z)
	}

func ramekin(parent: Node3D, at: Vector3) -> Node3D:
	var r = Node3D.new()
	r.position = at
	parent.add_child(r)
	var ceramic = K.food(Color("fbf8f2"),{"gloss":1.1,"shine":60.0,"rim":0.2,"wrap":0.3})
	var prof = profile([[0,0],[0.42,0],[0.45,0.02],[0.46,0.05],[0.46,0.5],[0.47,0.52],[0.45,0.535],[0.43,0.52],[0.43,0.07],[0,0.05]])
	K.put(r,K.fluted(prof,28,0.022,112,0.04,0.505),ceramic)
	return r

## Red bean buns, egg-washed: they swell, turn glossy brown, black sesame on top.
func buns() -> Dictionary:
	tray(Vector3.ZERO,Vector2(3.0,1.6))
	var mat = bake_mat(Color("f6e3be"),Color("b8662a"),{"brown_top":0.9,"grain":0.08})
	var all = []
	for i in range(2):
		var b = bun(root,Vector3(-0.72+i*1.44,0.05,0),mat)
		all.append(b)
	return {"update":func(d: float, z: float) -> void:
		var c = cooked(d,z)
		for b in all: b.scale = Vector3.ONE*lerpf(0.9,1.04,c)
		set_brown([mat],d,z)
		mat.set_shader_parameter("gloss",0.25+1.0*c)
		mat.set_shader_parameter("shine",24.0+30.0*c)
	}

## An anpan: a round dome with a navel pressed in the top, black sesame in it.
func bun(parent: Node3D, at: Vector3, mat: Material) -> Node3D:
	var b = Node3D.new()
	b.position = at
	parent.add_child(b)
	var m = K.blob(0.52,0.025,0.9,4,0.62,32)
	var arr = m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in range(v.size()):
		var p = v[i]
		if p.y < 0.0: p.y *= 0.25
		var rr = Vector2(p.x,p.z).length()
		if p.y > 0.0: p.y -= 0.09*exp(-rr*rr/0.012)
		v[i] = p+Vector3(0,0.0,0)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = null
	var st = SurfaceTool.new()
	st.create_from_arrays(arr)
	st.generate_normals()
	K.put(b,st.commit(),mat,Vector3(0,0.06,0))
	# Black sesame, a little scatter of seeds pressed into the navel: each
	# seed small, flat and tear-shaped, lying on the dough at its own angle.
	var sesame = K.food(Color("2a2423"),{"gloss":1.3,"shine":60.0,"line":false,"rim":0.2})
	var seed_mesh = SphereMesh.new()
	seed_mesh.radius = 0.013
	seed_mesh.height = 0.026
	seed_mesh.radial_segments = 8
	seed_mesh.rings = 4
	var rng = RandomNumberGenerator.new()
	rng.seed = 11
	for i in range(26):
		var a = i*2.399+rng.randf_range(-0.3,0.3)
		var r = sqrt((i+0.5)/26.0)*0.085+rng.randf_range(-0.006,0.006)
		var dome = 0.52*0.62*sqrt(maxf(0.0,1.0-pow(r/0.52,2.0)))
		var y = 0.06+dome-0.09*exp(-r*r/0.012)+0.004
		# Tilt with the slope of the navel's dip.
		var slope = 0.09*2.0*r/0.012*exp(-r*r/0.012)-0.62*r/0.52
		K.put(b,seed_mesh,sesame,Vector3(cos(a)*r,y,sin(a)*r),Vector3(0,rng.randf()*TAU,0).rotated(Vector3.UP,0)+Vector3(atan(slope)*0.6*sin(a),0,-atan(slope)*0.6*cos(a)),Vector3(1.5,0.45,0.85))
	return b

# ================================================================ irons & pans
func build_waffle(id: String) -> void:
	stage.backdrop.visible = true
	var iron = Node3D.new()
	root.add_child(iron)
	var black = K.food(Color("3a3537"),{"gloss":0.9,"shine":40.0,"rim":0.3})
	var plate = K.food(Color("2a2628"),{"gloss":0.6,"shine":30.0,"line":false})
	K.put(iron,K.lathe(profile([[0,0],[1.2,0],[1.26,0.05],[1.28,0.22],[1.22,0.3],[1.14,0.32],[0,0.32]]),80),black)
	K.put(iron,K.lathe(profile([[0,0.31],[1.08,0.31],[1.1,0.34],[0,0.34]]),80),plate)
	contact_shadow(iron,Vector3.ZERO,1.3)
	var wood = K.food(Color("c98f57"),{"grain":0.4,"grain_color":Color("9a6a3a"),"grain_scale":6.0,"gloss":0.3})
	K.put(iron,K.rounded_box(Vector3(0.9,0.14,0.18),0.06,3),wood,Vector3(-1.62,0.18,0),Vector3(0,0,0))
	# The lid, swung up on its hinge at the back, grid plate facing us.
	var hinge = Node3D.new()
	hinge.position = Vector3(0,0.36,-1.15)
	iron.add_child(hinge)
	var lid = Node3D.new()
	hinge.add_child(lid)
	lid.position = Vector3(0,0,1.15)
	K.put(lid,K.lathe(profile([[0,0],[1.2,0],[1.26,0.05],[1.28,0.2],[1.18,0.28],[0,0.3]]),80),black,Vector3.ZERO,Vector3(PI,0,0))
	K.put(lid,waffle_mesh(0.9,0.05),plate,Vector3(0,-0.02,0),Vector3(PI,0,0))
	K.put(lid,K.rounded_box(Vector3(0.18,0.14,0.7),0.06,3),wood,Vector3(0,-0.12,1.55))
	hinge.rotation.x = -1.25
	for mi in lid.find_children("*","MeshInstance3D",true,false): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var raw = Color("fbe8b8")
	var mat = bake_mat(raw,Color("cf8b3c"),{"brown_top":0.5,"grain":0.25,"grain_color":Color("b87430"),"grain_scale":30.0,"gloss":0.45,"wrap":0.2})
	K.put(iron,waffle_mesh(0.82,0.18),mat,Vector3(0,0.33,0))
	var steam = steam_cards(4,Vector3(0,1.0,0.6),0.6)
	frame(Vector3(0,4.3,3.3),Vector3(0,0.4,-0.1),31)
	updater = func(s: Dictionary) -> void:
		var d: float = s.get("d",0.0)
		var z: float = s.get("zone",0.07)
		set_brown([mat],d,z)
		# Steam pours out while the batter is wet and dwindles as it crisps.
		set_steam(steam,1.1*(1.0-cooked(d,z)*0.85),overdone(d,z)*1.2)

## Height of a round Belgian waffle's top at (x, z): deep rounded-square
## pockets with flat floors on a square grid, ridges between them, and a
## solid rim that rounds over and down to the plate.
static func waffle_height(x: float, z: float, r: float, h: float) -> float:
	# Square with softly rounded corners, five pockets a side: the same
	# shape as the waffle served on the plate.
	var rr = pow(pow(absf(x),6.0)+pow(absf(z),6.0),1.0/6.0)/r
	var period = r*0.33
	var u = fposmod(x/period+0.5,1.0)-0.5
	var v = fposmod(z/period+0.5,1.0)-0.5
	var u2 = u*u
	var v2 = v*v
	var d = sqrt(sqrt(u2*u2+v2*v2))
	var pocket = smoothstep(0.44,0.3,d)*smoothstep(0.86,0.8,rr)
	var e = clampf((rr-0.87)/0.13,0.0,1.0)
	return h*sqrt(maxf(0.0,1.0-e*e))-h*0.62*pocket

static var waffle_cache = {}

## The waffle as a fine height field over a disc (a square grid mapped onto
## the circle, so the rim is smooth), normals taken from the surface itself.
## Built once per size and shared.
static func waffle_mesh(r: float, h: float, n: int = 144) -> ArrayMesh:
	var key = "%.3f_%.3f_%d" % [r,h,n]
	if waffle_pending.has(key):
		# Normally finished long ago, during the whisking step.
		WorkerThreadPool.wait_for_task_completion(waffle_pending[key])
		waffle_pending.erase(key)
	waffle_lock.lock()
	var hit = waffle_cache.get(key)
	waffle_lock.unlock()
	if hit: return hit
	return waffle_store(key,waffle_mesh_build(r,h,n))

static var waffle_pending := {}
static var waffle_lock := Mutex.new()

static func waffle_store(key: String, mesh: ArrayMesh) -> ArrayMesh:
	waffle_lock.lock()
	waffle_cache[key] = mesh
	waffle_lock.unlock()
	return mesh

## Called when a dish is chosen: the waffle's fine mesh is built on a worker
## thread during the first (whisking) step, so the iron opens without a hitch.
static func prewarm(dish: Dictionary) -> void:
	if not "waffle" in dish.get("steps",[]): return
	for sz in [[0.82,0.18],[0.9,0.05],[1.0,0.18]]:
		var key = "%.3f_%.3f_%d" % [sz[0],sz[1],144]
		if waffle_cache.has(key) or waffle_pending.has(key): continue
		waffle_pending[key] = WorkerThreadPool.add_task(func() -> void: waffle_store(key,waffle_mesh_build(sz[0],sz[1],144)),false,"waffle mesh")

static func waffle_mesh_build(r: float, h: float, n: int) -> ArrayMesh:
	var w = n+1
	var verts = PackedVector3Array()
	verts.resize(w*w)
	var uvs = PackedVector2Array()
	uvs.resize(w*w)
	for j in range(w):
		var b = float(j)/n*2.0-1.0
		for i in range(w):
			var a = float(i)/n*2.0-1.0
			var x = a*r
			var z = b*r
			var sq = pow(pow(absf(x),6.0)+pow(absf(z),6.0),1.0/6.0)/r
			if sq > 1.0:
				x /= sq; z /= sq
			verts[j*w+i] = Vector3(x,waffle_height(x,z,r,h),z)
			uvs[j*w+i] = Vector2(x,z)
	var norms = PackedVector3Array()
	norms.resize(w*w)
	for j in range(w):
		for i in range(w):
			var dx = verts[j*w+mini(i+1,n)]-verts[j*w+maxi(i-1,0)]
			var dz = verts[mini(j+1,n)*w+i]-verts[maxi(j-1,0)*w+i]
			var nn = dz.cross(dx)
			if nn.y < 0.0: nn = -nn
			norms[j*w+i] = nn.normalized() if nn.length() > 0.0000001 else Vector3.UP
	var idx = PackedInt32Array()
	idx.resize(n*n*6)
	var c = 0
	for j in range(n):
		for i in range(n):
			var a0 = j*w+i
			var b0 = a0+w
			idx[c] = a0; idx[c+1] = a0+1; idx[c+2] = b0
			idx[c+3] = a0+1; idx[c+4] = b0+1; idx[c+5] = b0
			c += 6
	return K.commit(verts,norms,uvs,idx)

func cast_pan(r: float, at: Vector3 = Vector3.ZERO) -> Node3D:
	var pan = Node3D.new()
	pan.position = at
	root.add_child(pan)
	var iron = K.food(Color("38363a"),{"gloss":0.8,"shine":40.0,"rim":0.3})
	K.put(pan,K.lathe(profile([[0,0],[r,0],[r+0.06,0.03],[r+0.1,0.16],[r+0.08,0.18],[r+0.03,0.06],[0,0.05]]),80),iron)
	K.put(pan,K.rounded_box(Vector3(1.3,0.08,0.18),0.04,3),K.food(Color("2a2628"),{"gloss":0.6}),Vector3(r+0.75,0.12,0),Vector3(0,0,0.08))
	contact_shadow(pan,Vector3.ZERO,r+0.1)
	return pan

## Dorayaki on the griddle: bubbles rise through the batter, then the
## rounds are flipped to show their even, glossy brown. Soufflé pancakes
## instead rise tall under a glass dome.
func build_griddle(id: String) -> void:
	var fluffy = id == "fluffy"
	var pan = cast_pan(1.5)
	var cakes = []
	var under = bake_mat(Color("fbe8c0"),Color("b8692c"),{"brown_top":1.0,"heat_dir":Vector3.DOWN,"grain":0.08,"gloss":0.6,"shine":35.0})
	under.set_shader_parameter("heat_object",true)
	var count = 3 if fluffy else 2
	for i in range(count):
		var c = Node3D.new()
		c.position = Vector3((-0.72+i*0.72) if fluffy else (-0.62+i*1.24),0.06,0.05*(i%2))
		pan.add_child(c)
		var prof = profile([[0,0],[0.4,0],[0.43,0.04],[0.43,0.26],[0.38,0.3],[0,0.31]]) if fluffy else profile([[0,0],[0.52,0],[0.57,0.025],[0.58,0.055],[0.5,0.09],[0.25,0.11],[0,0.115]])
		var body = K.put(c,K.lathe(prof,72),under)
		var bubbles = Node3D.new()
		c.add_child(bubbles)
		if not fluffy:
			var pore = K.food(Color("d9a868"),{"line":false,"gloss":0.2})
			var pm = SphereMesh.new()
			pm.radius = 0.028
			pm.height = 0.012
			pm.radial_segments = 8
			pm.rings = 4
			for j in range(18):
				var a = j*2.399
				var rr = sqrt(fposmod(j*0.618,1.0))*0.42
				K.put(bubbles,pm,pore,Vector3(cos(a)*rr,0.113-0.022*(rr/0.42)*(rr/0.42),sin(a)*rr))
		cakes.append({"node":c,"body":body,"bubbles":bubbles})
	var dome = null
	if fluffy:
		var mats = K.glass_pair()
		dome = Node3D.new()
		pan.add_child(dome)
		var dp = PackedVector2Array()
		for i in range(13):
			var a = PI*0.5*i/12.0
			dp.append(Vector2(cos(a)*1.45,0.05+sin(a)*1.1))
		K.put(dome,K.lathe(dp,72),mats[0])
		K.put(dome,K.lathe(profile([[0,1.15],[0.12,1.15],[0.12,1.3],[0,1.32]]),24),K.food(Color("38363a"),{"gloss":0.8}))
	var steam = steam_cards(3,Vector3(0,0.9,0.3),0.8)
	frame(Vector3(0,3.3,3.9),Vector3(0.1,0.35,0),31)
	updater = func(s: Dictionary) -> void:
		var d: float = s.get("d",0.0)
		var z: float = s.get("zone",0.07)
		set_brown([under],d,z)
		# Flip once the first side has set (bubbles popped).
		var flip = smoothstep(0.42,0.5,d)
		for c in cakes:
			var nd: Node3D = c.node
			var h = (0.62+0.55*cooked(d,z)) if fluffy else 1.0
			nd.scale = Vector3(1,h,1)
			nd.rotation.x = PI*flip
			nd.position.y = 0.06+(0.31*h if fluffy else 0.115)*flip+sin(PI*flip)*0.4
			c.bubbles.visible = not fluffy and flip < 0.5
			for b in c.bubbles.get_children():
				var i = b.get_index()
				b.visible = smoothstep(0.1,0.42,d) > float(i)/18.0
		set_steam(steam,0.45,overdone(d,z)*1.1)

## Crêpes for the mille crêpe: a thin layer of batter that sets, goes
## matte and lacy, and colours lightly.
func build_crepe(id: String) -> void:
	var pan = cast_pan(1.45)
	var flavor = str(dish.get("flavor",""))
	var raw = {"matcha":Color("d6e6a8"),"choco":Color("b08060")}.get(flavor,Color("fbe7b8"))
	var gold = {"matcha":Color("bcd08a"),"choco":Color("8a5a3e")}.get(flavor,Color("f3d89c"))
	var lace = {"matcha":Color("8aa850"),"choco":Color("5a3420")}.get(flavor,Color("d49a4c"))
	var mat = bake_mat(raw,gold,{"brown_top":0.0,"grain":0.4,"grain_color":lace,"grain_scale":11.0,"gloss":0.8,"shine":40.0})
	var crepe = K.put(pan,K.lathe(profile([[0,0.05],[1.38,0.05],[1.42,0.07],[1.36,0.075],[0,0.075]]),96),mat)
	var steam = steam_cards(3,Vector3(0,0.8,0.3),0.8)
	frame(Vector3(0,3.6,3.6),Vector3(0.2,0.15,0),32)
	updater = func(s: Dictionary) -> void:
		var d: float = s.get("d",0.0)
		var z: float = s.get("zone",0.07)
		var c = cooked(d,z)
		set_brown([mat],d,z)
		mat.set_shader_parameter("gloss",lerpf(1.2,0.25,c))
		mat.set_shader_parameter("grain",lerpf(0.05,0.75,c))
		set_steam(steam,0.4,overdone(d,z)*1.1)

## Donuts frying in a pot of oil: they colour to golden with the pale ring
## round their middle, bubbling all the while.
func build_fry(id: String) -> void:
	var pot = Node3D.new()
	root.add_child(pot)
	var enamel = K.food(Color("e8564f"),{"gloss":1.1,"shine":50.0,"rim":0.25})
	var inside = K.food(Color("f6efe6"),{"gloss":0.8,"line":false})
	K.put(pot,K.lathe(profile([[0,0],[1.5,0],[1.6,0.06],[1.65,0.7],[1.7,0.76],[1.62,0.78],[1.58,0.72]]),96),enamel)
	K.put(pot,K.lathe(profile([[1.58,0.72],[1.53,0.1],[1.45,0.06],[0,0.05]]),96),inside)
	contact_shadow(pot,Vector3.ZERO,1.7)
	var oil = K.liquid_top(Color("e8a640"),Color("ffd27a"))
	oil.set_shader_parameter("fizz",0.6)
	oil.set_shader_parameter("ripple",1.6)
	K.put(pot,K.disc(1.0,96),oil,Vector3(0,0.55,0),Vector3.ZERO,Vector3(1.55,1,1.55))
	var mat = bake_mat(Color("f8e4c2"),Color("c98a3e"),{"brown_band":1.0,"brown_top":0.0,"grain":0.15,"gloss":0.5})
	var dmesh = donut_mesh(0.44,0.19)
	var donuts = []
	for i in range(2):
		var dn = K.put(pot,dmesh,mat,Vector3(-0.62+i*1.24,0.6,0.1*(i%2)))
		donuts.append(dn)
	var bub = []
	var bm = SphereMesh.new()
	bm.radius = 0.03
	bm.height = 0.04
	bm.radial_segments = 8
	bm.rings = 4
	var bmat = StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.albedo_color = Color(1,0.96,0.8,0.8)
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in range(30):
		var b = K.put(pot,bm,bmat)
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bub.append(b)
	var steam = steam_cards(3,Vector3(0,1.4,0.3),0.9)
	frame(Vector3(0,3.6,4.2),Vector3(0,0.45,0),31)
	updater = func(s: Dictionary) -> void:
		var d: float = s.get("d",0.0)
		var z: float = s.get("zone",0.07)
		set_brown([mat],d,z)
		for i in range(donuts.size()):
			donuts[i].position.y = 0.6+sin(t*2.2+i)*0.012
			donuts[i].rotation.y = t*0.2*(1 if i == 0 else -1)
		for i in range(bub.size()):
			var b: MeshInstance3D = bub[i]
			var life = fposmod(t*2.0+i*0.137,1.0)
			var dn = donuts[i%2]
			var a = i*0.7+floor(t*2.0+i*0.137)*1.3
			var rr = 0.66+0.08*fposmod(i*0.618,1.0)
			b.position = dn.position+Vector3(cos(a)*rr,-0.04+0.02*life,sin(a)*rr*0.9)
			b.scale = Vector3.ONE*(0.5+life)*(1.0-life*0.6)
		set_steam(steam,0.5,overdone(d,z)*1.1)

## A donut: a torus lathed from a slightly flattened circle.
func donut_mesh(r: float, tube: float) -> ArrayMesh:
	var prof = PackedVector2Array()
	for i in range(33):
		var a = -PI*0.5+TAU*i/32.0
		prof.append(Vector2(r+cos(a)*tube*1.05,sin(a)*tube*0.86))
	return K.lathe(prof,72)

# ==================================================================== knead
## Dough worked on a floured board: shaggy and lumpy at first, smoother with
## every press until it is a soft, satiny ball (mochi: glossy and stretchy).
func build_knead(id: String) -> void:
	var mochi = id == "mochi"
	var wood = K.food(Color("e3bf8e"),{"grain":0.4,"grain_color":Color("c49a64"),"grain_scale":4.0,"gloss":0.2,"wrap":0.3})
	K.put(root,K.rounded_box(Vector3(3.4,0.16,2.2),0.08,4),wood,Vector3(0,0.08,0))
	contact_shadow(root,Vector3.ZERO,1.9)
	for i in range(3):
		var fp = ShaderMaterial.new()
		fp.shader = preload("res://shaders/bake/dust_patch.gdshader")
		fp.set_shader_parameter("seed",i*3.7)
		var patch = K.put(root,K.disc(1.0,40),fp,Vector3(-0.5+i*0.55,0.162+i*0.001,0.1*(i-1)),Vector3(0,i,0),Vector3(1.1-i*0.15,1,0.75))
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var dough_c = Color("fffaf6") if mochi else Color("f6e3c4")
	var dough = K.food(dough_c,{"wrap":0.55,"gloss":1.1 if mochi else 0.35,"shine":30.0,"rim":0.35,"translucency":0.15 if mochi else 0.0,"grain":0.0 if mochi else 0.12,"grain_color":dough_c.darkened(0.1)})
	var ball = K.put(root,K.blob(0.55,0.22,1.6,3,0.62,28),dough,Vector3(0,0.16,0))
	n.last_k = -1.0
	bake_keyframes("knead",KNEAD_KEYS+1,func(i: int) -> ArrayMesh:
		var kk = float(i)/KNEAD_KEYS
		return K.blob_build(0.55,lerpf(0.22,0.02,kk),lerpf(1.6,0.8,kk),3+int(kk*6.0),0.62,28))
	frame(Vector3(0,3.4,3.9),Vector3(0,0.4,0),30)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var sh: float = s.get("shake",0.0)
		if absf(k-float(n.last_k)) > 0.01:
			n.last_k = k
			var km = keyframe("knead",roundi(k*KNEAD_KEYS))
			if km: ball.mesh = km
		# Each press flattens it, and it is folded over a quarter turn.
		ball.scale = Vector3(1.0+0.3*sh,1.0-0.38*sh,1.0+0.22*sh)
		ball.rotation.y = float(s.get("taps",0))*0.9+sh*0.3

# ===================================================================== wrap
## Ichigo daifuku: the soft mochi skin gathered up round red bean paste and a
## whole strawberry until it closes into a smooth, starch-dusted dome.
func build_wrap() -> void:
	var board = K.food(Color("e3bf8e"),{"grain":0.4,"grain_color":Color("c49a64"),"grain_scale":4.0,"gloss":0.2})
	K.put(root,K.rounded_box(Vector3(2.6,0.12,1.8),0.06,3),board,Vector3(0,0.06,0))
	contact_shadow(root,Vector3.ZERO,1.5)
	var skin_mat = K.food(Color("fff6f6"),{"wrap":0.75,"gloss":0.5,"shine":22.0,"rim":0.45,"translucency":0.25,"dust_color":Color(1,1,1),"line":Color(0.82,0.72,0.74),"line_scale":0.7})
	var skin = K.put(root,ArrayMesh.new(),skin_mat,Vector3(0,0.12,0))
	var anko = K.food(Color("5a2620"),{"gloss":0.8,"shine":30.0,"grain":0.3,"grain_color":Color("3a1612")})
	var paste = K.put(root,K.blob(0.3,0.06,1.4,2,0.8,20),anko,Vector3(0,0.36,0))
	var red = K.food(Color("e02a44"),{"gloss":1.1,"shine":45.0,"translucency":0.25})
	var berry = strawberry(root,red)
	berry.scale = Vector3.ONE*2.2
	berry.rotation = Vector3(PI,0,0)
	berry.position = Vector3(0,0.68,0)
	n.last_c = -1.0
	skin.mesh = mochi_skin(0.0)
	bake_keyframes("wrap",WRAP_KEYS+1,func(i: int) -> ArrayMesh: return mochi_skin(float(i)/WRAP_KEYS))
	frame(Vector3(0,2.8,3.4),Vector3(0,0.45,0),30)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var c = smoothstep(0.0,1.0,k)
		if absf(c-float(n.last_c)) > 0.5/WRAP_KEYS:
			var wm = keyframe("wrap",roundi(c*WRAP_KEYS))
			if wm:
				n.last_c = c
				skin.mesh = wm
		skin_mat.set_shader_parameter("dust",0.5*smoothstep(0.9,1.0,k))
		paste.visible = c < 0.97
		berry.visible = c < 0.97

# ============================================================ keyframes
## Shapes that change as you play (kneaded dough, the mochi skin closing)
## are baked once as keyframes on a worker thread while the step opens,
## instead of being rebuilt every frame; kept for the rest of the session.
const KNEAD_KEYS = 12
const WRAP_KEYS = 40
static var keyframes := {}
static var keyframe_tasks := {}

func bake_keyframes(id: String, count: int, make: Callable) -> void:
	if keyframes.has(id) or keyframe_tasks.has(id): return
	var out = []
	out.resize(count)
	keyframes[id+"_pending"] = out
	keyframe_tasks[id] = WorkerThreadPool.add_group_task(func(i: int) -> void: out[i] = make.call(i),count,-1,false,"bake keyframes "+id)

func keyframe(id: String, i: int) -> ArrayMesh:
	if not keyframes.has(id):
		if not keyframe_tasks.has(id): return null
		if not WorkerThreadPool.is_group_task_completed(keyframe_tasks[id]): return null
		WorkerThreadPool.wait_for_group_task_completion(keyframe_tasks[id])
		keyframes[id] = keyframes[id+"_pending"]
		keyframes.erase(id+"_pending")
		keyframe_tasks.erase(id)
	var arr: Array = keyframes[id]
	return arr[clampi(i,0,arr.size()-1)]

## The skin: a flat round at 0, its edge rising and folding over to close at 1.
func mochi_skin(c: float) -> ArrayMesh:
	var prof = PackedVector2Array()
	var r0 = 0.95
	var reach = lerpf(0.0,PI*0.98,c)
	var radius = lerpf(r0,0.55,c)
	prof.append(Vector2(0,0))
	var flat = radius*(1.0-0.55*c)
	for i in range(1,7): prof.append(Vector2(flat*i/6.0,0.02*sin(PI*i/6.0)))
	for i in range(1,15):
		var a = reach*i/14.0
		prof.append(Vector2(flat+sin(a)*radius*0.55*(1.0+0.3*c)-(1.0-cos(a))*flat*0.02,(1.0-cos(a))*radius*0.62))
	var top = prof[prof.size()-1]
	prof.append(Vector2(maxf(0.0,top.x-0.05),top.y+0.01))
	if c > 0.95: prof.append(Vector2(0.0,top.y+0.02))
	var thick = PackedVector2Array()
	for i in range(prof.size()-1,-1,-1): thick.append(prof[i]+Vector2(-0.04,0.03) if prof[i].x > 0.05 else prof[i]+Vector2(0,0.04))
	var full = prof.duplicate()
	full.append_array(thick)
	var m = K.lathe(full,72)
	# Gathered pleats: the rising edge ripples as it is pulled together.
	var arr = m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in range(v.size()):
		var q = v[i]
		var a = atan2(q.z,q.x)
		var up = clampf(q.y/0.6,0.0,1.0)*(1.0-c*0.6)
		var f = 1.0+0.07*sin(a*7.0)*up
		v[i] = Vector3(q.x*f,q.y+0.03*sin(a*7.0+1.0)*up,q.z*f)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = null
	var st = SurfaceTool.new()
	st.create_from_arrays(arr)
	st.generate_normals()
	return st.commit()

# ================================================================== shared
func plate(at: Vector3 = Vector3.ZERO, r: float = 1.2, parent: Node3D = null) -> Node3D:
	var p = Node3D.new()
	p.position = at
	(parent if parent else root).add_child(p)
	var ceramic = K.food(Color("fffaf2"),{"gloss":1.1,"shine":60.0,"rim":0.2,"wrap":0.35})
	K.put(p,K.lathe(profile([[0,0],[r*0.45,0],[r*0.5,0.02],[r*0.55,0.05],[r*0.88,0.08],[r,0.14],[r*1.02,0.16],[r*0.98,0.165],[r*0.86,0.11],[r*0.52,0.08],[0,0.08]]),96),ceramic)
	contact_shadow(p,Vector3.ZERO,r)
	return p

func sauce_mat(kind: String) -> ShaderMaterial:
	match kind:
		"honey": return K.food(Color("e8920f"),{"gloss":2.6,"shine":130.0,"translucency":0.7,"rim":0.7,"wrap":0.25,"line":Color("b0620a")})
		"choco": return K.food(Color("4a2416"),{"gloss":2.2,"shine":100.0,"rim":0.45,"line":Color("2a120a")})
		"milk": return K.food(Color("fffaf0"),{"gloss":1.6,"shine":80.0,"rim":0.35,"wrap":0.4,"line":Color("d9cbb4")})
		"berry": return K.food(Color("d8203c"),{"gloss":2.0,"shine":90.0,"translucency":0.4,"rim":0.4})
		"blue": return K.food(Color("4a2a7a"),{"gloss":2.0,"shine":90.0,"translucency":0.3,"rim":0.4})
	return K.food(Color("f8d84a"),{"gloss":2.0,"shine":90.0,"translucency":0.45,"rim":0.4})

func set_reveal(mat: ShaderMaterial, k: float) -> void:
	mat.set_shader_parameter("reveal",k)
	if mat.next_pass: (mat.next_pass as ShaderMaterial).set_shader_parameter("reveal",k)

## A ribbon of sauce laid in a zigzag over a surface at height y, revealed
## as it is poured (UV.x along the ribbon).
func zigzag_sauce(parent: Node3D, y: float, width: float, rows: int, thick: float, kind: String, surface: Callable = Callable()) -> Dictionary:
	var path = PackedVector3Array()
	var radii = PackedFloat32Array()
	var steps = rows*(90 if surface.is_valid() else 24)
	for i in range(steps+1):
		var u = float(i)/steps
		var z = lerpf(-width*0.42,width*0.42,u)
		var x = sin(u*PI*rows)*width*0.42*sqrt(maxf(0.0,1.0-pow(z/(width*0.5),2)))
		# Syrup settles onto what it lands on: it dips over the pockets
		# and thins a little where the hand moved fast.
		var yy = y+thick*0.4
		if surface.is_valid(): yy = surface.call(x,z)+thick*0.3
		path.append(Vector3(x,yy,z))
		var speed = absf(cos(u*PI*rows))
		radii.append(thick*(1.12-0.3*speed)*(1.0+0.08*sin(u*53.0)))
	if surface.is_valid():
		# Syrup flows: no sharp steps where it meets a ridge.
		for pass_i in range(3):
			var sm = path.duplicate()
			for i in range(2,path.size()-2):
				sm[i].y = (path[i-2].y+path[i-1].y*2.0+path[i].y*2.0+path[i+1].y*2.0+path[i+2].y)/8.0
			path = sm
	var mat = sauce_mat(kind)
	var mi = K.put(parent,K.sweep(path,K.circle_section(12,0.42),radii,0.0,true),mat)
	return {"mat":mat,"path":path,"node":mi}

func path_point(path: PackedVector3Array, u: float) -> Vector3:
	var f = clampf(u,0.0,1.0)*(path.size()-1)
	var i = int(f)
	return path[mini(i,path.size()-1)].lerp(path[mini(i+1,path.size()-1)],f-i)

func sprinkles(parent: Node3D, center: Vector3, r_in: float, r_out: float, count: int, y_of: Callable) -> Node3D:
	var node = Node3D.new()
	parent.add_child(node)
	var cols = [Color("ff8fb0"),Color("8fd0ff"),Color("ffe28a"),Color("fffaf0"),Color("a8e6a0")]
	var mesh = K.sweep(PackedVector3Array([Vector3(-0.035,0,0),Vector3(0.035,0,0)]),K.circle_section(6),PackedFloat32Array([0.014,0.014]),0.0,true)
	var mats = []
	for c in cols: mats.append(K.food(c,{"gloss":1.0,"line":false}))
	for i in range(count):
		var a = i*2.399
		var r = lerpf(r_in,r_out,fposmod(i*0.618,1.0))
		var p = center+Vector3(cos(a)*r,0,sin(a)*r)
		p.y = y_of.call(r)
		K.put(node,mesh,mats[i%mats.size()],p,Vector3(0,i*1.7,0.3))
	return node

func round_cake_model(parent: Node3D, r: float, h: float, cream: Color) -> Node3D:
	var c = Node3D.new()
	parent.add_child(c)
	var mat = K.food(cream,{"wrap":0.55,"gloss":0.5,"shine":24.0,"rim":0.25})
	K.put(c,K.lathe(profile([[0,0],[r,0],[r+0.02,0.03],[r+0.02,h-0.04],[r-0.02,h],[0,h]]),96),mat)
	return c

func waffle_on_plate(at: Vector3) -> Node3D:
	var pl = plate(at,1.35)
	var w = Node3D.new()
	w.position = Vector3(0,0.09,0)
	pl.add_child(w)
	var mat = bake_mat(Color("fbe8b8"),Color("cf8b3c"),{"brown_top":0.5,"grain":0.25,"grain_color":Color("b87430"),"grain_scale":30.0,"gloss":0.45})
	mat.set_shader_parameter("brown",1.0)
	K.put(w,waffle_mesh(1.0,0.18),mat)
	return pl

func donut_glazed(parent: Node3D, at: Vector3) -> Node3D:
	var d = Node3D.new()
	d.position = at
	parent.add_child(d)
	var mat = bake_mat(Color("f8e4c2"),Color("c98a3e"),{"brown_band":1.0,"brown_top":0.0,"grain":0.15,"gloss":0.5})
	mat.set_shader_parameter("brown",1.0)
	K.put(d,donut_mesh(0.44,0.19),mat,Vector3(0,0.165,0))
	return d

func top_of_donut(r: float) -> float:
	var x = (r-0.44)/(0.19*1.05)
	return 0.165+0.19*0.86*sqrt(maxf(0.0,1.0-x*x))

# ===================================================================== pipe
func build_pipe_food(id: String) -> void:
	var bag = piping_bag()
	var cream = K.food(Color("fffaf2"),{"wrap":0.6,"gloss":0.5,"shine":22.0,"rim":0.3})
	var parts = []          # [node, start, end] in progress, appearing in turn
	var tip_of = []          # tip position for each part
	var dust_mat: ShaderMaterial = null
	var dust_mats = []       # other surfaces sugar settles on
	var swirl = []           # [base, radius, turns, height] of a single big swirl
	var reveal_mats = []
	var late = []            # set on after the cream (strawberries)
	match id:
		"strawberry":
			var pl = plate(Vector3.ZERO,1.25)
			var cake = round_cake_model(pl,0.85,0.62,Color("fffaf2"))
			cake.position.y = 0.08
			var red = K.food(Color("e02a44"),{"gloss":1.1,"shine":45.0,"translucency":0.25})
			for i in range(8):
				var a = PI*0.5+TAU*i/8.0
				var at = Vector3(cos(a)*0.66,0.7,sin(a)*0.66)
				var ro = Node3D.new()
				pl.add_child(ro)
				ro.position = at
				K.put(ro,piped_swirl(Vector3.ZERO,0.11,1.7,0.14,0.055),cream)
				if i%2 == 0:
					var b = strawberry(ro,red)
					b.position = Vector3(0,0.2,0)
					b.scale = Vector3.ONE*1.25
				parts.append(ro)
				tip_of.append(pl.global_transform*(at+Vector3(0,0.2,0)))
			frame(Vector3(0,3.4,3.9),Vector3(0,0.45,0),30)
		"matcha","waffle_berry","fluffy","cupcake":
			var base_y = 0.0
			var spots = []
			var col = Color("fffaf2")
			if id == "matcha":
				var pl2 = plate(Vector3.ZERO,1.2)
				var shell = Node3D.new()
				shell.position = Vector3(0,0.08,0)
				pl2.add_child(shell)
				var crust = bake_mat(Color("f8e2b0"),Color("d99a4c"),{"grain":0.25})
				crust.set_shader_parameter("brown",1.0)
				K.put(shell,K.fluted(profile([[0,0.0],[0.82,0.0],[0.88,0.03],[0.93,0.08],[0.95,0.32],[0.97,0.34],[0.94,0.36],[0.9,0.33],[0.87,0.13],[0.8,0.1],[0,0.1]]),22,0.035,96,0.03,0.35),crust)
				K.put(shell,K.disc(0.86,64),K.food(Color("9cbf6a"),{"gloss":0.6,"line":false}),Vector3(0,0.3,0))
				base_y = 0.38
				col = Color("cfe2a8")
				spots = [Vector3(-0.38,0,-0.1),Vector3(0.36,0,-0.12),Vector3(0.0,0,0.32),Vector3(0.02,0,-0.42)]
				dust_mat = K.food(col,{"wrap":0.6,"gloss":0.45,"shine":20.0,"dust_color":Color("6f9a3a")})
				cream = dust_mat
			elif id == "cupcake":
				var c3 = Node3D.new()
				root.add_child(c3)
				contact_shadow(c3,Vector3.ZERO,0.5)
				var liner = K.fluted(profile([[0,0.0],[0.3,0.0],[0.31,0.01],[0.38,0.4],[0.39,0.41],[0.38,0.415],[0.37,0.4],[0.3,0.025],[0,0.02]]),22,0.05,88,0.01,0.41)
				K.put(c3,liner,K.food(Color("f7b6c8"),{"gloss":0.5,"shine":30.0}))
				var dome = bake_mat(Color("fbe4a8"),Color("d4904a"),{"brown_top":0.9})
				dome.set_shader_parameter("brown",1.0)
				K.put(c3,K.lathe(profile([[0,0.36],[0.37,0.36],[0.41,0.42],[0.39,0.5],[0.28,0.58],[0,0.62]]),64),dome)
				base_y = 0.55
				col = Color("ffdbe4")
				cream = K.food(col,{"wrap":0.6,"gloss":0.5,"shine":22.0,"rim":0.3})
				spots = [Vector3.ZERO]
			elif id == "waffle_berry":
				waffle_on_plate(Vector3.ZERO)
				base_y = 0.27
				spots = [Vector3(0,0,0),Vector3(-0.5,0,0.05),Vector3(0.48,0,-0.05),Vector3(-0.15,0,0.48),Vector3(0.2,0,-0.48)]
			else:
				# Three soufflé pancakes, tall and soft: domed tops, bellied
				# sides, each settling a little onto the one below.
				var pl3 = plate(Vector3.ZERO,1.25)
				# Browned on both griddled faces, pale round the side.
				var mat3 = bake_mat(Color("fdeec8"),Color("c07a36"),{"brown_band":1.0,"brown_top":0.0,"grain":0.12,"grain_color":Color("e8c88a"),"gloss":0.45,"dust_color":Color(1,1,1)})
				mat3.set_shader_parameter("brown",1.0)
				dust_mats.append(mat3)
				var y3 = 0.08
				for i in range(3):
					var sq = [0.9,0.95,1.0][i]
					K.put(pl3,soft_pancake(i+3),mat3,Vector3(sin(i*2.1)*0.05,y3,cos(i*2.1)*0.04),Vector3(0,i*1.3,(i-1)*0.025),Vector3(1.0+(1.0-sq)*0.4,sq,1.0+(1.0-sq)*0.4))
					y3 += 0.335*sq-0.02
				base_y = y3+0.06
				spots = [Vector3.ZERO]
				dust_mat = K.food(Color("fffaf2"),{"wrap":0.6,"gloss":0.5,"shine":22.0,"dust_color":Color(1,1,1)})
				cream = dust_mat
				# Strawberries set on after the cream: one crowning the swirl,
				# more round the stack on the plate.
				var red3 = K.food(Color("e02a44"),{"gloss":1.1,"shine":45.0,"translucency":0.25})
				var top_b = strawberry(root,red3)
				top_b.position = Vector3(0.02,base_y+0.5,0.0)
				top_b.rotation = Vector3(0.2,0.6,0.15)
				top_b.scale = Vector3.ONE*1.35
				late.append(top_b)
				for j in range(4):
					var a = 0.5+j*0.62
					var b3 = strawberry(pl3,red3)
					b3.position = Vector3(cos(a)*0.78,0.13,sin(a)*0.78)
					b3.rotation = Vector3(PI*0.5,-a+0.4*j,0.0)
					b3.scale = Vector3.ONE*1.3
					late.append(b3)
			var red2 = K.food(Color("e02a44"),{"gloss":1.1,"shine":45.0,"translucency":0.25})
			for i in range(spots.size()):
				var ro2 = Node3D.new()
				root.add_child(ro2)
				ro2.position = spots[i]+Vector3(0,base_y,0)
				var big = id in ["cupcake","fluffy"]
				if big:
					# One big swirl, piped round and up as you hold.
					swirl = [ro2.position,0.36,3.0,0.42,cream_bead(root,cream,0.1)]
					K.put(ro2,piped_swirl(Vector3.ZERO,0.36,3.0,0.42,0.1),cream)
					reveal_mats.append(cream)
					continue
				K.put(ro2,piped_swirl(Vector3.ZERO,0.17,2.0,0.2,0.07),cream)
				if id == "waffle_berry":
					var b2 = strawberry(ro2,red2)
					b2.position = Vector3(0.12,0.12,0.1)
					b2.rotation = Vector3(0.5,i,0.9)
					b2.scale = Vector3.ONE*1.3
				parts.append(ro2)
				tip_of.append(ro2.position+Vector3(0,0.25,0))
			match id:
				"cupcake": frame(Vector3(0,2.1,2.6),Vector3(0,0.6,0),30)
				"fluffy": frame(Vector3(0,3.0,3.6),Vector3(0,0.75,0),30)
				_: frame(Vector3(0,3.2,3.9),Vector3(0,base_y*0.7,0),30)
		"macaron":
			var stand = plate(Vector3.ZERO,1.0)
			var cols = [Color("f7b6c8"),Color("bfe6d3"),Color("fde3a8"),Color("c9b6f0"),Color("f9c8a6")]
			var rows = [6,5,4,3,2,1]
			var idx = 0
			for r in range(rows.size()):
				for j in range(rows[r]):
					var a = TAU*j/rows[r]+r*0.4
					var rad = 0.12*(rows[r]-1)
					var m = macaron3d(stand,cols[(idx+r)%5])
					m.position = Vector3(cos(a)*rad,0.12+r*0.2,sin(a)*rad)
					m.rotation = Vector3(0.15,-a,0)
					parts.append(m)
					tip_of.append(m.position+Vector3(0,0.2,0))
					idx += 1
			frame(Vector3(0,2.9,4.0),Vector3(0,0.65,0),30)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var sq = 1.0+(0.05*sin(t*20.0) if s.get("holding",false) else 0.0)
		bag.rotation = Vector3(0,0,0.25)
		bag.scale = Vector3(sq,2.0-sq,sq)
		if not swirl.is_empty():
			# Cream first (to 0.8), then the berries go on, then sugar.
			var pipe_end = 0.8 if not late.is_empty() else 0.97
			var cr = clampf(k/pipe_end,0.0,1.0)
			for m in reveal_mats:
				m.set_shader_parameter("reveal",cr)
				(m.next_pass as ShaderMaterial).set_shader_parameter("reveal",cr)
			var su = swirl_u_at(swirl[1],swirl[2],swirl[3],cr)
			var at = swirl_point(swirl[0],swirl[1],swirl[2],swirl[3],su)
			bag.position = at+Vector3(0,0.03,0)
			swirl[4].position = at
			swirl[4].scale = Vector3.ONE*swirl_tube(1.0,su)
			swirl[4].visible = cr > 0.01 and cr < 0.97
			bag.visible = cr < 0.999
			for j in range(late.size()):
				var g = smoothstep(0.8+j*0.03,0.86+j*0.03,k)
				late[j].visible = g > 0.01
				late[j].scale = Vector3.ONE*1.3*lerpf(0.6,1.0,g)
		else:
			var count = parts.size()
			var shown = k*count
			for i in range(count):
				var g = clampf(shown-i,0.0,1.0)
				parts[i].visible = g > 0.02
				parts[i].scale = Vector3.ONE*lerpf(0.4,1.0,g)
			var next = mini(int(shown),count-1)
			bag.position = tip_of[next]+Vector3(0,0.12,0)
			bag.visible = k < 0.995
		var dust = 0.5*smoothstep(0.92,1.0,k)
		if dust_mat: dust_mat.set_shader_parameter("dust",dust)
		for m in dust_mats: m.set_shader_parameter("dust",dust*0.8)

## A soufflé pancake: tall and airy, the top domed, the sides bellied and
## a touch uneven, the way a ring-less pancake rises on the griddle.
func soft_pancake(seed_n: int) -> ArrayMesh:
	var m = K.lathe(profile([[0,0],[0.36,0],[0.42,0.012],[0.448,0.045],[0.458,0.1],[0.46,0.17],[0.456,0.245],[0.44,0.29],[0.4,0.318],[0.3,0.336],[0.15,0.344],[0,0.347]]),64)
	var arr = m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var noise = FastNoiseLite.new()
	noise.seed = seed_n
	noise.frequency = 2.2
	for i in range(v.size()):
		var p = v[i]
		var r = Vector2(p.x,p.z).length()
		if r > 0.001:
			var f = 1.0+0.035*noise.get_noise_3d(p.x*2.0,p.y*3.0,p.z*2.0)
			p.x *= f
			p.z *= f
		v[i] = p
	arr[Mesh.ARRAY_VERTEX] = v
	var out = ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return out

## A macaron: two domed shells with ruffled feet and a band of filling.
func macaron3d(parent: Node3D, c: Color) -> Node3D:
	var m = Node3D.new()
	parent.add_child(m)
	var shell = K.food(c,{"gloss":0.55,"shine":30.0,"wrap":0.4,"rim":0.3})
	var foot = K.food(c.lightened(0.15),{"grain":0.6,"grain_color":c.darkened(0.15),"grain_scale":60.0,"line":false})
	var fill = K.food(Color("fff6e6"),{"wrap":0.6,"gloss":0.4,"line":false})
	var dome = K.lathe(profile([[0,0],[0.16,0],[0.175,0.015],[0.17,0.035],[0.13,0.065],[0,0.078]]),40)
	K.put(m,dome,shell,Vector3(0,0.06,0))
	K.put(m,dome,shell,Vector3(0,0.0,0),Vector3(PI,0,0))
	K.put(m,K.lathe(profile([[0.15,0.012],[0.17,0.012],[0.17,0.03],[0.15,0.03]]),40),foot,Vector3(0,0.0,0))
	K.put(m,K.lathe(profile([[0.15,0.012],[0.17,0.012],[0.17,0.03],[0.15,0.03]]),40),foot,Vector3(0,0.018,0))
	K.put(m,K.lathe(profile([[0,0.0],[0.15,0.0],[0.155,0.02],[0.15,0.04],[0,0.04]]),40),fill,Vector3(0,0.012,0))
	return m

# ================================================================== drizzle
func build_drizzle(id: String) -> void:
	var flavor = str(dish.get("flavor",""))
	var on_donut = str(dish.get("kind","")) == "donut"
	var y = 0.0
	var width = 1.8
	var butter: MeshInstance3D = null
	var sp: Node3D = null
	if on_donut:
		var pl = plate(Vector3.ZERO,1.0)
		donut_glazed(pl,Vector3(0,0.08,0))
		y = 0.08+top_of_donut(0.44)
		width = 1.0
		sp = sprinkles(pl,Vector3(0,0.08,0),0.3,0.58,60,func(r): return 0.08+top_of_donut(r)+0.02)
	else:
		waffle_on_plate(Vector3.ZERO)
		y = 0.27
		if flavor == "honey":
			butter = K.put(root,K.rounded_box(Vector3(0.34,0.14,0.3),0.05,3),K.food(Color("fff3b0"),{"gloss":1.2,"shine":45.0,"wrap":0.4,"translucency":0.2}),Vector3(0.05,0.33,0.05),Vector3(0,0.4,0))
	var kind = {"honey":"honey","choco":"choco","milk":"milk"}.get(flavor,"honey")
	var surface = Callable()
	if on_donut:
		# Across a ring: on the dough it lies on top, over the hole it sags.
		surface = func(x: float, z: float) -> float:
			var r = sqrt(x*x+z*z)
			return 0.08+top_of_donut(clampf(r,0.3,0.58))-0.09*smoothstep(0.3,0.2,r)
	else:
		surface = func(x: float, z: float) -> float:
			var top = waffle_height(x,z,1.0,0.18)
			# Bridges the pockets rather than filling them to the floor.
			return 0.09+maxf(top,0.18-0.035)
	var zz = zigzag_sauce(root,y,width,5 if not on_donut else 4,0.05 if not on_donut else 0.035,kind,surface)
	# Syrup seeping into the pockets it crosses, each filling in turn.
	var pools = []
	var pool_at = []
	if not on_donut and kind in ["honey","choco"]:
		var pm = sauce_mat(kind)
		pm.next_pass = null
		var period = 0.27
		for gi in range(-4,5):
			for gj in range(-4,5):
				var pc = Vector2(gi*period,gj*period)
				if pc.length() > 0.7: continue
				var best = 9.0
				var best_u = 0.0
				for pi in range(0,zz.path.size(),3):
					var q = Vector2(zz.path[pi].x,zz.path[pi].z)
					var dd = q.distance_to(pc)
					if dd < best:
						best = dd
						best_u = float(pi)/(zz.path.size()-1)
				if best > 0.11: continue
				var floor_y = 0.09+0.18*0.38
				var pdl = K.put(root,K.disc(0.43*period,28),pm,Vector3(pc.x,floor_y+0.18*0.62*0.5,pc.y))
				pdl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				pdl.visible = false
				pools.append(pdl)
				pool_at.append(best_u)
	var melt: MeshInstance3D = null
	if butter:
		var mm = K.food(Color("fff0a0"),{"gloss":1.6,"shine":60.0,"translucency":0.4,"line":false})
		melt = K.put(root,K.disc(0.3,32),mm,Vector3(0.05,0.275,0.05))
		melt.scale = Vector3(0.01,1,0.01)
	# The thin thread of syrup falling from the dipper or bottle.
	var thread_m = sauce_mat(kind)
	thread_m.next_pass = null
	var thread = K.put(root,K.sweep(PackedVector3Array([Vector3.ZERO,Vector3(0,-0.5,0),Vector3(0,-1,0)]),K.circle_section(8),PackedFloat32Array([0.016,0.011,0.014]),0.0,false),thread_m)
	thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tool = Node3D.new()
	root.add_child(tool)
	if kind == "honey":
		var wood = K.food(Color("e3b07a"),{"grain":0.3,"grain_color":Color("b9804a"),"gloss":0.4})
		var dp = PackedVector2Array()
		for i in range(13):
			var yy = i*0.03
			dp.append(Vector2(0.09+0.03*absf(sin(i*PI*0.5)),yy))
		dp.insert(0,Vector2(0,0))
		dp.append(Vector2(0,0.36))
		K.put(tool,K.lathe(dp,24),wood)
		K.put(tool,K.sweep(PackedVector3Array([Vector3(0,0.36,0),Vector3(0.4,1.2,0)]),K.circle_section(8),PackedFloat32Array([0.035,0.04]),0.0,true),wood)
	else:
		var bottle = K.food(Color("4a2416") if kind == "choco" else Color("eef4fa"),{"gloss":0.8,"shine":40.0})
		K.put(tool,K.lathe(profile([[0,0.0],[0.03,0.0],[0.05,0.12],[0.17,0.22],[0.2,0.3],[0.2,0.85],[0.16,0.92],[0,0.93]]),32),bottle)
	frame(Vector3(0,3.3,3.6),Vector3(0,y*0.8,0),30)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		set_reveal(zz.mat,k)
		var tip = path_point(zz.path,k)
		var lift = 0.35 if kind == "honey" else 0.12
		tool.position = tip+Vector3(0,lift,0)
		tool.visible = k < 0.995
		thread.position = tip+Vector3(0,lift,0)
		thread.scale = Vector3(1,lift,1)
		thread.visible = k > 0.005 and k < 0.995 and s.get("holding",false)
		if butter:
			butter.scale = Vector3(1.0+0.25*k,lerpf(1.0,0.5,k),1.0+0.25*k)
			melt.scale = Vector3.ONE*maxf(0.01,k)
		for i in range(pools.size()):
			var g = clampf((k-pool_at[i])/0.06,0.0,1.0)
			pools[i].visible = g > 0.01
			pools[i].scale = Vector3(lerpf(0.5,1.0,g),1,lerpf(0.5,1.0,g))
		if sp: sp.visible = k > 0.85

# ====================================================================== dip
## Glazing a donut on a wire rack: the glaze goes on round the ring, then
## sprinkles (or freeze-dried strawberry) shower over it.
func build_dip(id: String) -> void:
	var flavor = str(dish.get("flavor",""))
	var steel = K.steel()
	for i in range(9): K.put(root,K.sweep(PackedVector3Array([Vector3(-1.3,0.12,-0.9+i*0.22),Vector3(1.3,0.12,-0.9+i*0.22)]),K.circle_section(6),PackedFloat32Array([0.012,0.012]),0.0,true),steel)
	contact_shadow(root,Vector3.ZERO,1.2)
	var dn = donut_glazed(root,Vector3(0,0.0,0))
	var gc = Color("4a2416") if flavor == "choco" else Color("f59fb5")
	var glaze = K.food(gc,{"gloss":2.0,"shine":90.0,"rim":0.4,"wrap":0.3,"translucency":0.15})
	var prof = PackedVector2Array()
	for i in range(21):
		var a = PI*i/20.0
		prof.append(Vector2(0.44+cos(a)*0.19*1.12,0.165+sin(a)*0.19*0.95+0.015*sin(a*6.0)))
	var shell = K.put(dn,K.lathe(prof,72,false),glaze)
	var sp: Node3D
	if flavor == "choco":
		sp = sprinkles(dn,Vector3.ZERO,0.32,0.58,70,func(r): return top_of_donut(r)+0.03)
	else:
		var fd = K.food(Color("e03a52"),{"gloss":0.3,"grain":0.4,"grain_color":Color("b82038"),"line":false})
		sp = Node3D.new()
		dn.add_child(sp)
		for i in range(26):
			var a = i*2.399
			var r = 0.32+0.26*fposmod(i*0.618,1.0)
			K.put(sp,K.blob(0.03,0.4,3.0,i,0.6,6),fd,Vector3(cos(a)*r,top_of_donut(r)+0.03,sin(a)*r))
	var ladle = Node3D.new()
	root.add_child(ladle)
	K.put(ladle,K.lathe(profile([[0,0],[0.14,0.01],[0.2,0.08],[0.21,0.12],[0.19,0.125],[0,0.11]]),32),steel)
	K.put(ladle,K.sweep(PackedVector3Array([Vector3(0.2,0.1,0),Vector3(0.7,0.7,0)]),K.circle_section(8),PackedFloat32Array([0.025,0.025]),0.0,true),steel)
	frame(Vector3(0,3.0,3.2),Vector3(0,0.2,0),30)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		set_reveal(glaze,minf(1.0,k*1.05))
		var a = k*TAU
		ladle.position = Vector3(cos(a)*0.44,0.75,sin(a)*0.44)
		ladle.rotation = Vector3(0,-a,0.5)
		ladle.visible = k < 0.97
		sp.visible = k > 0.82
		for c in sp.get_children(): c.visible = smoothstep(0.82,1.0,k) > float(c.get_index())/sp.get_child_count()

# ===================================================================== dust
## Powdered sugar tapped through a sieve over a plain donut.
func build_dust() -> void:
	var pl = plate(Vector3.ZERO,1.0)
	var dn = Node3D.new()
	dn.position = Vector3(0,0.08,0)
	pl.add_child(dn)
	var mat = bake_mat(Color("f8e4c2"),Color("c98a3e"),{"brown_band":1.0,"brown_top":0.0,"grain":0.15,"gloss":0.5,"dust_color":Color(1,1,1)})
	mat.set_shader_parameter("brown",1.0)
	K.put(dn,donut_mesh(0.44,0.19),mat,Vector3(0,0.165,0))
	var sieve = Node3D.new()
	root.add_child(sieve)
	var steel = K.steel()
	var mesh_m = K.food(Color("c9d2d8"),{"gloss":0.5,"grain":0.7,"grain_color":Color("6a747a"),"grain_scale":90.0,"line":false})
	K.put(sieve,K.lathe(profile([[0,0],[0.3,0.06],[0.45,0.2],[0.48,0.28],[0,0.27]]),40),mesh_m)
	K.put(sieve,K.lathe(profile([[0.46,0.26],[0.5,0.26],[0.5,0.31],[0.46,0.31]]),40),steel)
	K.put(sieve,K.sweep(PackedVector3Array([Vector3(0.5,0.29,0),Vector3(1.2,0.4,0)]),K.circle_section(8),PackedFloat32Array([0.03,0.03]),0.0,true),steel)
	var flakes = []
	var fm = SphereMesh.new()
	fm.radius = 0.012
	fm.height = 0.024
	fm.radial_segments = 6
	fm.rings = 3
	var white = K.food(Color(1,1,1),{"line":false,"glow":0.3})
	for i in range(40):
		var f = K.put(root,fm,white)
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flakes.append(f)
	frame(Vector3(0,2.9,3.0),Vector3(0,0.35,0),30)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var holding: bool = s.get("holding",false)
		mat.set_shader_parameter("dust",0.95*k)
		sieve.position = Vector3(sin(t*2.0)*0.25,1.1+(0.03*sin(t*30.0) if holding else 0.0),0)
		for i in range(flakes.size()):
			var f: MeshInstance3D = flakes[i]
			var life = fposmod(t*1.6+i*0.071,1.0)
			var a = i*2.399
			f.position = sieve.position+Vector3(cos(a)*0.3*fposmod(i*0.618,1.0),0.05-life*0.85,sin(a)*0.3*fposmod(i*0.618,1.0))
			f.visible = holding and k < 0.999

# =================================================================== spread
## Swiss roll: cream spread over the sponge with a palette knife, then the
## sheet rolled up into a log, its spiral showing at the end.
func build_spread_roll() -> void:
	# The baked sheet turned out onto parchment, golden skin up.
	var paper = K.food(Color("f6f0e4"),{"wrap":0.5,"gloss":0.15,"line":false})
	K.put(root,K.rounded_box(Vector3(3.3,0.01,2.15),0.004,1),paper,Vector3(0,0.006,0))
	contact_shadow(root,Vector3.ZERO,1.8)
	var sponge = bake_mat(Color("fbe9b4"),Color("d9aa66"),{"brown_top":1.0,"grain":0.55,"grain_color":Color("c08446"),"grain_scale":26.0,"gloss":0.2})
	sponge.set_shader_parameter("brown",1.0)
	var sheet = K.put(root,K.rounded_box(Vector3(2.8,0.13,1.7),0.05,4),sponge,Vector3(0,0.075,0))
	# Fresh cream laid on with an offset spatula: thick at the near edge where
	# the roll starts, thinner toward the far edge, a margin left bare, the
	# spatula's sweeps leaving soft ridges. Revealed from left to right.
	# A shade under white so the lit ridges don't clip flat.
	var cream_m = K.food(Color("f3ece2"),{"wrap":0.25,"gloss":0.8,"shine":26.0,"rim":0.15,"shade":Color(0.8,0.79,0.86)})
	var w = 2.6
	var dz = 1.52
	var cream = K.put(root,cream_bed(w,dz,0.2,0.07),cream_m,Vector3(0,0.14,0))
	# The roll of cream pushed ahead of the spatula, used up as it spreads.
	var mound_path = PackedVector3Array()
	var mound_r = PackedFloat32Array()
	for i in range(25):
		var u = float(i)/24.0
		mound_path.append(Vector3(sin(u*9.0)*0.025,0.0,lerpf(-dz*0.5+0.05,dz*0.5-0.05,u)))
		mound_r.append(0.2*sqrt(sin(u*PI))*(1.0+0.1*sin(u*17.0)))
	var mound = K.put(root,K.sweep(mound_path,K.circle_section(16,0.62),mound_r,0.0,true),cream_m,Vector3(-w*0.5,0.16,0))
	# Offset spatula: long round-tipped steel blade, a bent neck, wood handle.
	var spat = Node3D.new()
	root.add_child(spat)
	var steel = K.steel()
	K.put(spat,K.rounded_box(Vector3(0.13,0.01,1.0),0.004,1),steel)
	K.put(spat,K.rounded_box(Vector3(0.05,0.012,0.18),0.004,1),steel,Vector3(0,0.05,0.56),Vector3(0.55,0,0))
	var wood = K.food(Color("c98f57"),{"gloss":0.35,"grain":0.3,"grain_color":Color("a86e3a"),"grain_scale":10.0})
	K.put(spat,K.lathe(profile([[0,0],[0.045,0],[0.055,0.05],[0.058,0.5],[0.05,0.56],[0,0.57]]),20),wood,Vector3(0,0.1,0.62),Vector3(PI*0.5-0.28,0,0))
	# The finished roll: thin golden sponge round a thick cream core.
	var log = Node3D.new()
	root.add_child(log)
	var skin = K.food(Color("dcaa66"),{"grain":0.3,"grain_color":Color("c99252"),"grain_scale":12.0,"gloss":0.35,"wrap":0.4})
	K.put(log,K.sweep(PackedVector3Array([Vector3(-1.2,0.42,0),Vector3(1.2,0.42,0)]),K.circle_section(48),PackedFloat32Array([0.42,0.42]),0.0,false),skin)
	# Cut ends: golden skin round the edge, pale crumb, a big core of cream.
	var crumb = K.food(Color("fbecc0"),{"grain":0.45,"grain_color":Color("ead097"),"grain_scale":40.0,"wrap":0.5,"line":false})
	var core = K.food(Color("fbf6ee"),{"wrap":0.6,"gloss":0.4,"line":false})
	for e in [-1.2,1.2]:
		var sgn = 1.0 if e > 0 else -1.0
		var rot = Vector3(0,0,-PI*0.5*sgn)
		K.put(log,K.disc(0.42,48),skin,Vector3(e,0.42,0),rot)
		K.put(log,K.disc(0.395,48),crumb,Vector3(e+0.003*sgn,0.42,0),rot)
		K.put(log,K.disc(0.25,40),core,Vector3(e+0.006*sgn,0.45,0.0),rot)
	log.visible = false
	log.rotation.y = -0.95
	log.position = Vector3(-0.35,0,-0.25)
	# One slice cut off and laid flat, showing the cream core.
	var slice = Node3D.new()
	log.add_child(slice)
	slice.position = Vector3(1.75,0.0,0.15)
	K.put(slice,K.lathe(profile([[0,0],[0.42,0],[0.42,0.22],[0,0.22]]),48),skin)
	K.put(slice,K.disc(0.395,48),crumb,Vector3(0,0.222,0))
	K.put(slice,K.disc(0.25,40),core,Vector3(0.02,0.224,0.03))
	frame(Vector3(0,2.3,3.5),Vector3(0,0.15,0.1),31)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var cover = clampf(k/0.94,0.0,1.0)
		var front = -w*0.5+w*cover
		cream_m.set_shader_parameter("reveal",cover)
		(cream_m.next_pass as ShaderMaterial).set_shader_parameter("reveal",cover)
		var done = k >= 0.97
		cream.visible = cover > 0.005 and not done
		sheet.visible = not done
		log.visible = done
		mound.visible = not done and cover < 0.985
		var left = lerpf(1.1,0.3,cover)
		mound.scale = Vector3(left,left,1.0)
		mound.position = Vector3(front+0.06*left,0.14+lerpf(0.2,0.07,cover)*0.5,0)
		var wig = sin(t*7.0)*0.18 if s.get("holding",false) else 0.0
		spat.position = Vector3(front-0.06,0.14+lerpf(0.2,0.07,cover)+0.02,wig)
		spat.rotation = Vector3(0,0,-0.32)
		spat.visible = not done

## The cream layer as a height field over the sheet: UV.x runs left to
## right for the reveal, thickness tapers from near to far, soft edges.
func cream_bed(w: float, d: float, thick0: float, thick1: float) -> ArrayMesh:
	var mkey = hash(["cream_bed",w,d,thick0,thick1])
	var hit = K.memo_get(mkey)
	if hit: return hit
	return K.memo_put(mkey,cream_bed_build(w,d,thick0,thick1))

func cream_bed_build(w: float, d: float, thick0: float, thick1: float) -> ArrayMesh:
	var nx = 96
	var nz = 44
	var noise = FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 1.6
	var verts = PackedVector3Array()
	var uvs = PackedVector2Array()
	var idx = PackedInt32Array()
	for j in range(nz+1):
		for i in range(nx+1):
			var u = float(i)/nx
			var v = float(j)/nz
			var x = -w*0.5+w*u
			var z = -d*0.5+d*v
			# Soft, uneven borders: spread cream never stops in a straight line.
			var wob = 0.05*noise.get_noise_2d(x*2.2,z*2.2+7.0)
			var edge = smoothstep(0.0,0.12,minf(v,1.0-v)*d+wob)*smoothstep(0.0,0.08,minf(u,1.0-u)*w+wob*0.6)
			var ridge = 0.036*sin(x*10.0+sin(z*2.3)*1.6)+0.016*noise.get_noise_2d(x*3.0,z*3.0)
			var h = (lerpf(thick0,thick1,u)+ridge)*edge
			verts.append(Vector3(x,maxf(0.002,h),z))
			uvs.append(Vector2(u,v))
	for j in range(nz):
		for i in range(nx):
			var a0 = j*(nx+1)+i
			var a1 = a0+1
			var b0 = a0+nx+1
			var b1 = b0+1
			idx.append_array([a0,a1,b0,a1,b1,b0])
	var arr = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	var st = SurfaceTool.new()
	st.create_from_arrays(arr)
	st.generate_normals()
	return st.commit()

# ==================================================================== layer
func mille_layers(flavor: String) -> Array:
	var crepe = {"matcha":Color("b8d07a"),"choco":Color("7a4a32")}.get(flavor,Color("efc985"))
	var fill = {"berry":Color("fbd3dc"),"matcha":Color("eef4dc"),"choco":Color("ecd8c8")}.get(flavor,Color("fff6e6"))
	return [crepe,fill]

## A slice (or the whole, with a slice cut away) of mille crêpe: thin crêpes
## and cream stacked into fine stripes on the cut faces.
func mille_cake(parent: Node3D, flavor: String, layers: int, a0: float, a1: float, r: float = 0.95) -> Node3D:
	var node = Node3D.new()
	parent.add_child(node)
	var cols = mille_layers(flavor)
	var mats = [K.food(cols[0],{"wrap":0.4,"grain":0.25,"grain_color":cols[0].darkened(0.15),"line":false}),K.food(cols[1],{"wrap":0.6,"gloss":0.3,"line":false})]
	var y = 0.0
	for i in range(layers):
		var th = 0.032 if i%2 == 0 else 0.026
		var m = mats[i%2]
		# Built at the origin and lifted into place: two shapes serve every layer.
		var prof = profile([[0,0],[r,0],[r,th],[0,th]])
		K.put(node,K.lathe(prof,64,true,a0,a1),m,Vector3(0,y,0))
		if a1-a0 < TAU-0.001:
			for a in [a0,a1]:
				var quad = K.rounded_box(Vector3(r,th,0.002),0.0005,1)
				var q = K.put(node,quad,m,Vector3(cos(a)*r*0.5,y+th*0.5,sin(a)*r*0.5),Vector3(0,-a,0))
		y += th
	# One outline round the whole stack.
	var hull = K.lathe(profile([[0,0],[r,0],[r,y],[0,y]]),64,true,a0,a1)
	var ghost = ShaderMaterial.new()
	ghost.shader = K.OUTLINE
	ghost.set_shader_parameter("line_color",K.ink_for(cols[0]))
	ghost.set_shader_parameter("width",K.line_width)
	K.put(node,hull,ghost)
	node.set_meta("height",y)
	return node

func mille_top(parent: Node3D, flavor: String, y: float, a0: float, a1: float, r: float = 0.95) -> void:
	var tc = {"berry":Color("e2475a"),"matcha":Color("7da35a"),"choco":Color("3b2014")}.get(flavor,Color("f3d39a"))
	var glaze = K.food(tc,{"gloss":1.6 if flavor != "matcha" else 0.2,"shine":70.0,"grain":0.5 if flavor == "matcha" else 0.0,"grain_color":tc.darkened(0.2),"grain_scale":60.0})
	K.put(parent,K.lathe(profile([[0,y],[r,y],[r,y+0.03],[0,y+0.035]]),64,true,a0,a1),glaze)
	var mid = (a0+a1)*0.5
	match flavor:
		"berry":
			var red = K.food(Color("e02a44"),{"gloss":1.1,"shine":45.0,"translucency":0.25})
			for i in range(3):
				var a = lerpf(a0,a1,(i+0.5)/3.0)
				var b = strawberry(parent,red)
				b.position = Vector3(cos(a)*r*0.65,y+0.1,sin(a)*r*0.65)
				b.scale = Vector3.ONE*1.3
		"choco":
			var curl = K.food(Color("5a3322"),{"gloss":0.8})
			for i in range(4):
				var a = lerpf(a0,a1,(i+0.5)/4.0)
				K.put(parent,K.sweep(PackedVector3Array([Vector3(0,0,0),Vector3(0.2,0,0)]),K.circle_section(8),PackedFloat32Array([0.03,0.03]),0.0,true),curl,Vector3(cos(a)*r*0.6,y+0.06,sin(a)*r*0.6),Vector3(0,-a,0))
	var whip = K.food(Color("fffaf2"),{"wrap":0.6,"gloss":0.5})
	K.put(parent,piped_swirl(Vector3.ZERO,0.09,1.6,0.12,0.045),whip,Vector3(cos(mid)*r*0.8,y+0.03,sin(mid)*r*0.8))

func build_layer_mille(id: String) -> void:
	var flavor = str(dish.get("flavor",""))
	var pl = plate(Vector3.ZERO,1.3)
	var stacks = []
	for i in range(18):
		var cake = mille_cake(pl,flavor,i+1,0.0,TAU)
		cake.position.y = 0.08
		cake.visible = false
		stacks.append(cake)
	var finished = Node3D.new()
	pl.add_child(finished)
	finished.position.y = 0.08
	var whole = mille_cake(finished,flavor,18,0.75,TAU)
	mille_top(finished,flavor,whole.get_meta("height"),0.75,TAU)
	var slice = mille_cake(finished,flavor,18,0.0,0.75)
	mille_top(finished,flavor,whole.get_meta("height"),0.0,0.75)
	finished.visible = false
	var knife = Node3D.new()
	root.add_child(knife)
	K.put(knife,K.rounded_box(Vector3(0.12,0.012,1.0),0.005,1),K.steel())
	frame(Vector3(0,3.3,3.8),Vector3(0,0.3,0),30)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var n_l = clampi(int(k/0.95*18.0),0,17)
		for i in range(stacks.size()): stacks[i].visible = i == n_l and k < 0.96
		finished.visible = k >= 0.96
		# The finished cake is cut and a slice drawn out.
		var pull = smoothstep(0.96,1.0,k)
		for c in [slice]:
			c.position = Vector3(cos(0.375),0,sin(0.375))*0.35*pull
		var h = 0.08+(n_l+1)*0.029
		knife.position = Vector3(sin(t*6.0)*(0.3 if s.get("holding",false) else 0.0),h+0.06,0)
		knife.visible = k < 0.96

# ==================================================================== ladle
func build_ladle(id: String) -> void:
	var lemon = str(dish.get("kind","")) == "tart"
	var pl = plate(Vector3.ZERO,1.25)
	var sauce: ShaderMaterial
	var surf: MeshInstance3D
	var berries = Node3D.new()
	if lemon:
		var crust = bake_mat(Color("f8e2b0"),Color("d99a4c"),{"grain":0.25})
		crust.set_shader_parameter("brown",1.0)
		K.put(pl,K.fluted(profile([[0,0.0],[0.82,0.0],[0.88,0.03],[0.93,0.08],[0.95,0.32],[0.97,0.34],[0.94,0.36],[0.9,0.33],[0.87,0.13],[0.8,0.1],[0,0.1]]),22,0.035,96,0.03,0.35),crust,Vector3(0,0.08,0))
		var curd = K.liquid_top(Color("f8d84a"),Color("fff1a0"))
		curd.set_shader_parameter("highlight",1.0)
		surf = K.put(pl,K.disc(0.88,72),curd,Vector3(0,0.2,0))
	else:
		var cheese = K.food(Color("fbf1d8"),{"wrap":0.5,"gloss":0.3,"brown_top":1.0,"gold":Color("e8b878")})
		cheese.set_shader_parameter("brown",0.7)
		K.put(pl,K.lathe(profile([[0,0],[0.85,0],[0.87,0.03],[0.87,0.5],[0.84,0.54],[0,0.55]]),80),cheese,Vector3(0,0.08,0))
		sauce = sauce_mat("blue")
		surf = K.put(pl,K.blob(0.85,0.08,2.0,3,0.06,30),sauce,Vector3(0,0.64,0))
		pl.add_child(berries)
		var bm = K.food(Color("3a2a7a"),{"gloss":1.2,"shine":50.0,"rim":0.4})
		for i in range(14):
			var a = i*2.399
			var r = 0.65*sqrt(fposmod(i*0.618,1.0))
			K.put(berries,K.blob(0.06,0.05,1.0,i,0.9,10),bm,Vector3(cos(a)*r,0.69,sin(a)*r))
	var pan = Node3D.new()
	root.add_child(pan)
	var steel = K.steel()
	K.put(pan,K.lathe(profile([[0,0],[0.3,0],[0.32,0.03],[0.33,0.26],[0.36,0.29],[0.33,0.3],[0.31,0.27],[0.3,0.04],[0,0.03]]),40),steel)
	var lip = Vector3(-0.36,0.3,0)
	frame(Vector3(0,3.2,3.6),Vector3(0,0.35,0),30)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var holding: bool = s.get("holding",false)
		var y = 0.0
		if lemon:
			y = lerpf(0.2,0.4,k)
			surf.position.y = y
			surf.scale = Vector3.ONE*lerpf(0.86,1.0,k)
			surf.visible = k > 0.01
		else:
			surf.scale = Vector3(maxf(0.05,k),1,maxf(0.05,k))
			surf.visible = k > 0.01
			y = 0.66
			for c in berries.get_children(): c.visible = k > 0.4+0.04*c.get_index()
		var cur = pan.get_meta("tilt",0.0)
		cur = move_toward(cur,1.0 if holding else 0.0,0.12)
		pan.set_meta("tilt",cur)
		pan.position = Vector3(0.75,1.05+0.1*cur,0)
		pan.rotation = Vector3(0,0,1.0*cur)
		var lp = pan.global_transform*lip
		if holding and cur > 0.6: pour_stream(lp,y,Color("f8d84a") if lemon else Color("4a2a7a"),0.04,"stream",0.3)
		elif n.has("stream"): n.stream.visible = false

# ==================================================================== glaze
func build_glaze() -> void:
	var steel = K.steel()
	for i in range(9): K.put(root,K.sweep(PackedVector3Array([Vector3(-1.3,0.12,-0.9+i*0.22),Vector3(1.3,0.12,-0.9+i*0.22)]),K.circle_section(6),PackedFloat32Array([0.012,0.012]),0.0,true),steel)
	contact_shadow(root,Vector3.ZERO,1.2)
	var dome_prof = PackedVector2Array()
	for i in range(17):
		var a = PI*0.5*i/16.0
		dome_prof.append(Vector2(cos(a)*0.85,0.14+0.3+sin(a)*0.55))
	dome_prof.insert(0,Vector2(0.85,0.14))
	dome_prof.insert(0,Vector2(0,0.14))
	var cake = K.food(Color("fbe7d0"),{"wrap":0.5})
	K.put(root,K.lathe(dome_prof,80),cake)
	var gp = PackedVector2Array()
	for i in range(dome_prof.size()): gp.append(dome_prof[i]+(Vector2(0.025,0.02) if dome_prof[i].x > 0.0 else Vector2(0,0.025)))
	var gm = ShaderMaterial.new()
	gm.shader = preload("res://shaders/bake/galaxy.gdshader")
	gm.next_pass = K.outline_mat(Color("2a2050"))
	K.put(root,K.lathe(gp,96),gm)
	var jug = pitcher(Color("ece6f8"))
	frame(Vector3(0,2.6,3.9),Vector3(0,0.55,0),30)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var holding: bool = s.get("holding",false)
		gm.set_shader_parameter("cover",lerpf(1.05,0.1,k))
		var cur = jug.node.get_meta("tilt",0.0)
		cur = move_toward(cur,1.0 if holding else 0.0,0.12)
		jug.node.set_meta("tilt",cur)
		jug.node.position = Vector3(0.65,1.35+0.1*cur,0)
		jug.node.rotation = Vector3(0,0,0.95*cur)
		var lip = jug.node.global_transform*jug.lip
		if holding and cur > 0.6: pour_stream(lip,1.05,Color("3a2a8a"),0.05,"stream",0.3)
		elif n.has("stream"): n.stream.visible = false

# ============================================================ finished models
func food_model_impl(id: String) -> void:
	match id:
		"dorayaki":
			# Two dorayaki stacked: glossy brown faces with the pale rim,
			# a thick layer of red bean paste between each pair.
			var pl = plate(Vector3.ZERO,1.15)
			var face = bake_mat(Color("fbe8c0"),Color("b8692c"),{"brown_top":1.0,"heat_dir":Vector3.DOWN,"grain":0.06,"gloss":0.8,"shine":40.0})
			face.set_shader_parameter("heat_object",true)
			face.set_shader_parameter("brown",1.0)
			var anko = K.food(Color("5a2620"),{"gloss":0.8,"shine":30.0,"grain":0.3,"grain_color":Color("3a1612")})
			var cake = K.lathe(profile([[0,0],[0.52,0],[0.57,0.025],[0.58,0.055],[0.5,0.09],[0.25,0.11],[0,0.115]]),72)
			for j in range(2):
				var d = Node3D.new()
				d.position = Vector3(0.1*j,0.08+j*0.32,-0.05*j)
				d.rotation = Vector3(0.06*j,0.6*j,0.05*j)
				pl.add_child(d)
				K.put(d,cake,face,Vector3(0,0.0,0))
				K.put(d,K.blob(0.5,0.05,1.4,j+2,0.14,28),anko,Vector3(0,0.12,0))
				K.put(d,cake,face,Vector3(0,0.3,0),Vector3(PI,0,0))
		"redbean_bun":
			var pl2 = plate(Vector3.ZERO,1.0)
			var mat = bake_mat(Color("f6e3be"),Color("b8662a"),{"brown_top":0.9,"grain":0.08,"gloss":1.25,"shine":54.0})
			mat.set_shader_parameter("brown",1.0)
			bun(pl2,Vector3(0,0.08,0),mat)
		"souffle","souffle_matcha":
			var matcha = id == "souffle_matcha"
			var pl3 = plate(Vector3.ZERO,0.85)
			var rk = ramekin(pl3,Vector3(0,0.08,0))
			var mat2 = bake_mat(Color("dfeab0") if matcha else Color("fbe8b8"),Color("98b05a") if matcha else Color("c98234"),{"brown_top":1.0,"grain":0.12,"dust_color":Color(1,1,1)})
			mat2.set_shader_parameter("brown",1.0)
			mat2.set_shader_parameter("dust",0.7)
			K.put(rk,K.lathe(profile([[0,0.05],[0.42,0.05],[0.42,0.5],[0.43,0.6],[0.425,0.7],[0.37,0.78],[0.2,0.81],[0,0.82]]),72),mat2,Vector3.ZERO,Vector3.ZERO,Vector3(1,1.14,1))
		"lava":
			# A chocolate fondant turned out and cut: the molten centre runs
			# out over the plate; vanilla ice cream, raspberries and mint.
			var pl4 = plate(Vector3.ZERO,1.25)
			var cake2 = K.food(Color("4a2618"),{"grain":0.3,"grain_color":Color("2a140a"),"gloss":0.3,"dust_color":Color(1,1,1)})
			cake2.set_shader_parameter("dust",0.6)
			K.put(pl4,K.lathe(profile([[0,0],[0.46,0],[0.47,0.03],[0.44,0.42],[0.38,0.5],[0.2,0.53],[0,0.535]]),64),cake2,Vector3(-0.15,0.08,-0.05))
			var lava = sauce_mat("choco")
			K.put(pl4,K.blob(0.42,0.12,1.6,6,0.14,28),lava,Vector3(0.05,0.11,0.32),Vector3.ZERO,Vector3(1.2,1,0.9))
			K.put(pl4,K.blob(0.16,0.06,1.4,4,0.9,18),lava,Vector3(-0.02,0.28,0.25))
			var sc = ice_cream(pl4,Color("fff6e6"),0.26)
			sc.position = Vector3(0.6,0.08,-0.25)
			var rasp = K.food(Color("d8304e"),{"gloss":0.9,"grain":0.6,"grain_color":Color("a81838"),"grain_scale":40.0})
			for i in range(3): K.put(pl4,K.blob(0.07,0.15,3.0,i,1.0,12),rasp,Vector3(0.45+i*0.12,0.15,0.45-i*0.08))
			var mint = K.food(Color("4fae5a"),{"gloss":0.6})
			K.put(pl4,K.blob(0.08,0.15,2.0,4,0.2,10),mint,Vector3(0.6,0.43,-0.25),Vector3(0.2,0.5,0.1),Vector3(1.4,1,0.8))
		"creampuff":
			# A big Japanese shu cream: crackled craquelin crust, the top cut
			# and lifted on a bed of custard and cream, dusted with sugar.
			var pl5 = plate(Vector3.ZERO,1.1)
			var crust = K.food(Color("e6a75a"),{"grain":0.6,"grain_color":Color("b8722c"),"grain_scale":18.0,"gloss":0.3,"wrap":0.35,"dust_color":Color(1,1,1)})
			var lid_m = crust.duplicate()
			lid_m.set_shader_parameter("dust",0.8)
			var base = K.blob(0.62,0.08,2.2,7,0.55,32,true)
			var arr = base.surface_get_arrays(0)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			for i in range(v.size()):
				if v[i].y > 0.12: v[i].y = 0.12+(v[i].y-0.12)*0.15
				if v[i].y < -0.1: v[i].y = -0.1+(v[i].y+0.1)*0.4
			arr[Mesh.ARRAY_VERTEX] = v
			arr[Mesh.ARRAY_NORMAL] = null
			var st = SurfaceTool.new()
			st.create_from_arrays(arr)
			st.generate_normals()
			K.put(pl5,st.commit(),crust,Vector3(0,0.14,0))
			var custard = K.food(Color("f9da6a"),{"wrap":0.6,"gloss":0.8,"shine":30.0})
			var whip = K.food(Color("fffaf2"),{"wrap":0.6,"gloss":0.5})
			K.put(pl5,K.blob(0.54,0.08,2.0,3,0.32,28),custard,Vector3(0,0.3,0))
			K.put(pl5,piped_swirl(Vector3.ZERO,0.38,2.6,0.22,0.09),whip,Vector3(0,0.34,0))
			K.put(pl5,K.blob(0.58,0.1,2.2,9,0.5,30),lid_m,Vector3(0.06,0.68,-0.04),Vector3(0.25,0,0.12),Vector3(1,0.85,1))
		"mille_berry","mille_matcha","mille_choco":
			var flavor = id.substr(6)
			var pl6 = plate(Vector3.ZERO,1.0)
			var slice = Node3D.new()
			slice.position = Vector3(-0.45,0.08,-0.3)
			slice.rotation.y = 0.35
			pl6.add_child(slice)
			var cake3 = mille_cake(slice,flavor,22,0.0,0.8,1.0)
			mille_top(slice,flavor,cake3.get_meta("height"),0.0,0.8,1.0)

# ================================================================ cream puff
## One big choux under its craquelin: it puffs up in the oven, the crackled
## crust colouring to deep gold.
func choux_item() -> Dictionary:
	tray(Vector3.ZERO,Vector2(2.4,1.6))
	var paper = K.food(Color("fffaf0"),{"line":false})
	K.put(root,K.rounded_box(Vector3(2.3,0.01,1.5),0.005,1),paper,Vector3(0,0.06,0))
	var crust = bake_mat(Color("f3d7a0"),Color("e0a050"),{"brown_top":0.6,"grain":0.55,"grain_color":Color("b8722c"),"grain_scale":18.0})
	var puff = K.put(root,K.blob(0.62,0.08,2.2,7,0.62,32,true),crust,Vector3(0,0.06,0))
	return {"update":func(d: float, z: float) -> void:
		var c = cooked(d,z)
		puff.scale = Vector3(lerpf(0.62,1.0,c),lerpf(0.35,1.0,c),lerpf(0.62,1.0,c))
		puff.position.y = 0.06+0.38*lerpf(0.35,1.0,c)*0.62
		set_brown([crust],d,z)
	}

## Cut open, filled: custard piped in, a crown of cream, the lid set on top
## and dusted with sugar: the finished shu cream.
func build_fill_puff() -> void:
	var pl = plate(Vector3.ZERO,1.1)
	var crust = K.food(Color("e6a75a"),{"grain":0.6,"grain_color":Color("b8722c"),"grain_scale":18.0,"gloss":0.3,"wrap":0.35,"dust_color":Color(1,1,1)})
	var lid_m = crust.duplicate()
	var base = K.blob(0.62,0.08,2.2,7,0.55,32,true)
	var arr = base.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in range(v.size()):
		if v[i].y > 0.12: v[i].y = 0.12+(v[i].y-0.12)*0.15
		if v[i].y < -0.1: v[i].y = -0.1+(v[i].y+0.1)*0.4
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = null
	var st = SurfaceTool.new()
	st.create_from_arrays(arr)
	st.generate_normals()
	K.put(pl,st.commit(),crust,Vector3(0,0.14,0))
	var custard_m = K.food(Color("f9da6a"),{"wrap":0.6,"gloss":0.8,"shine":30.0})
	var whip = K.food(Color("fffaf2"),{"wrap":0.6,"gloss":0.5})
	var custard = K.put(pl,K.blob(0.54,0.08,2.0,3,0.32,28),custard_m,Vector3(0,0.3,0))
	var swirl = piped_swirl(Vector3.ZERO,0.38,2.6,0.22,0.09)
	var cream = K.put(pl,swirl,whip,Vector3(0,0.34,0))
	var bead = cream_bead(pl,whip,0.09)
	# The cut-off cap: a dome, waiting on the table behind the plate.
	var cap = K.blob(0.58,0.1,2.2,9,0.5,30,true)
	var ca = cap.surface_get_arrays(0)
	var cv: PackedVector3Array = ca[Mesh.ARRAY_VERTEX]
	for i in range(cv.size()):
		if cv[i].y < -0.04: cv[i].y = -0.04+(cv[i].y+0.04)*0.25
	ca[Mesh.ARRAY_VERTEX] = cv
	ca[Mesh.ARRAY_NORMAL] = null
	var cst = SurfaceTool.new()
	cst.create_from_arrays(ca)
	cst.generate_normals()
	var lid_from = Vector3(1.32,0.02,-1.12)
	var lid = K.put(pl,cst.commit(),lid_m,lid_from,Vector3(0,0.5,0),Vector3(1,0.85,1))
	var bag = piping_bag()
	frame(Vector3(0,3.0,3.6),Vector3(0,0.4,0),30)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var cu = clampf(k/0.5,0.0,1.0)
		custard.scale = Vector3(maxf(0.05,cu),maxf(0.05,cu),maxf(0.05,cu))
		custard.visible = k > 0.01
		var cr = clampf((k-0.5)/0.4,0.0,1.0)
		whip.set_shader_parameter("reveal",cr)
		(whip.next_pass as ShaderMaterial).set_shader_parameter("reveal",cr)
		cream.visible = cr > 0.01
		var lk = smoothstep(0.9,1.0,k)
		# Lifted in an arc from the table onto the cream.
		lid.position = lid_from.lerp(Vector3(0.04,0.62,-0.04),lk)+Vector3(0,sin(lk*PI)*0.5,0)
		lid.rotation = Vector3(0,0.5,0).lerp(Vector3(0.18,0.2,0.1),lk)
		lid_m.set_shader_parameter("dust",0.8*lk)
		var su = swirl_u_at(0.38,2.6,0.22,cr)
		var tip = pl.global_transform*(Vector3(0,0.45,0) if k < 0.5 else swirl_point(Vector3(0,0.34,0),0.38,2.6,0.22,su))
		bag.position = tip+Vector3(0,0.03,0)
		bead.position = swirl_point(Vector3(0,0.34,0),0.38,2.6,0.22,su)
		bead.scale = Vector3.ONE*swirl_tube(1.0,su)
		bead.visible = cr > 0.01 and cr < 0.97
		bag.rotation = Vector3(0,0,0.25)
		bag.visible = k < 0.9

# ====================================================================== whisk
## [raw mix colour, finished batter colour, how airy it whips (foam), extras]
func batter_spec(id: String) -> Dictionary:
	match id:
		"pudding","eggtart","tart": return {"raw":Color("f6d36a"),"done":Color("f8dc86"),"foam":0.15,"yolks":3,"flour":false}
		"strawberry": return {"raw":Color("f3dc9a"),"done":Color("f9e7c4"),"foam":0.7,"yolks":2,"flour":true,"bits":Color("e8405e")}
		"matcha","souffle_matcha": return {"raw":Color("e9df9c"),"done":Color("b8cf86"),"foam":0.6,"yolks":2,"flour":true,"powder":Color("7fa83e")}
		"macaron": return {"raw":Color("f7f1e6"),"done":Color("f9c4d2"),"foam":0.9,"yolks":0,"flour":true}
		"cookie": return {"raw":Color("f0d9a8"),"done":Color("e3bd84"),"foam":0.05,"yolks":1,"flour":true,"bits":Color("4a2616"),"thick":true}
		"cupcake","castella","roll","fluffy","dorayaki": return {"raw":Color("f3d98c"),"done":Color("f8e3ae"),"foam":0.65,"yolks":2,"flour":true}
		"creampuff": return {"raw":Color("f3d68e"),"done":Color("f2d39a"),"foam":0.1,"yolks":2,"flour":true,"thick":true}
		"cheesecake": return {"raw":Color("faf3e2"),"done":Color("f8efd8"),"foam":0.25,"yolks":1,"flour":false}
		"prism": return {"raw":Color("f8ecd6"),"done":Color("f6c6dc"),"foam":0.6,"yolks":1,"flour":true}
		"waffle_honey","waffle_berry": return {"raw":Color("f2d48a"),"done":Color("f3d79a"),"foam":0.3,"yolks":2,"flour":true}
		"waffle_choco","brownie","lava": return {"raw":Color("8a5a3a"),"done":Color("4a2616"),"foam":0.0,"yolks":2,"flour":true,"choco":true}
		"souffle": return {"raw":Color("f4d690"),"done":Color("f6dfb0"),"foam":0.85,"yolks":2,"flour":false}
	return {"raw":Color("f3d98c"),"done":Color("f8e3ae"),"foam":0.4,"yolks":2,"flour":true}

## Batter whisked in a glass mixing bowl: yolks, flour and the dish's own
## colour fold in under a steel balloon whisk until smooth (and airy, for
## sponges and meringue).
func build_whisk(id: String) -> void:
	var spec = batter_spec(id)
	# Linen mat under the bowl.
	var mat_cloth = K.food(Color("f4e6d2"),{"wrap":0.5,"gloss":0.1,"grain":0.15,"grain_color":Color("e2cfb4"),"grain_scale":40.0,"line":false})
	K.put(root,K.rounded_box(Vector3(3.6,0.04,2.6),0.02,2),mat_cloth,Vector3(0,-0.02,0))
	var g = glass("mixbowl",Vector3.ZERO)
	var level = 0.58 if not spec.get("thick",false) else 0.5
	# The batter body, seen through the glass, follows the inner wall.
	var body = PackedVector2Array()
	for p in g.inner:
		if p.y <= level+0.001: body.append(Vector2(maxf(0.0,p.x-0.012),p.y+0.004))
	var top_r = radius_at(g.inner,level)-0.012
	body.insert(0,Vector2(top_r,level))
	var raw: Color = spec.raw
	var done: Color = spec.done
	var batter_m = K.food(raw,{"wrap":0.5,"gloss":0.7,"shine":30.0,"line":false})
	var col = K.put(g.node,K.lathe(body,64),batter_m)
	col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var surf_m = K.liquid_top(raw,raw.lightened(0.25))
	surf_m.set_shader_parameter("meniscus",0.4)
	surf_m.set_shader_parameter("swirl",0.6)
	surf_m.set_shader_parameter("swirl_color",done.lightened(0.3))
	surf_m.set_shader_parameter("mix_color",done)
	var surf = K.put(g.node,K.disc(1.0,96),surf_m,Vector3(0,level+0.004,0),Vector3.ZERO,Vector3(top_r,1,top_r))
	surf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# What still has to be folded in: yolks, a mound of flour, chips or powder.
	var bits = []
	var yolk_m = K.food(Color("f7a823"),{"gloss":1.6,"shine":70.0,"wrap":0.4,"translucency":0.3})
	for i in range(int(spec.get("yolks",0))):
		var a = 0.9+i*2.1
		bits.append(K.put(g.node,K.blob(0.13,0.008,2.0,i+1,0.55,16),yolk_m,Vector3(cos(a)*0.45,level+0.03,sin(a)*0.4)))
	if spec.get("flour",false):
		var fm = K.food(Color("fbf7ee"),{"wrap":0.7,"gloss":0.05,"line":false})
		var mound = K.lathe(profile([[0,0.16],[0.12,0.14],[0.24,0.07],[0.32,0.0],[0,0.0]]),32)
		bits.append(K.put(g.node,mound,fm,Vector3(-0.35,level,0.15)))
	if spec.has("powder"):
		var pm = K.food(spec.powder,{"wrap":0.7,"gloss":0.05,"line":false})
		bits.append(K.put(g.node,K.lathe(profile([[0,0.1],[0.14,0.06],[0.22,0.0],[0,0.0]]),28),pm,Vector3(0.35,level,-0.25)))
	if spec.get("choco",false):
		var cm = K.food(Color("3a1a0e"),{"gloss":1.2,"shine":50.0})
		for i in range(5):
			var a = i*1.3
			bits.append(K.put(g.node,K.rounded_box(Vector3(0.16,0.07,0.12),0.025,3),cm,Vector3(cos(a)*0.5,level+0.03,sin(a)*0.45),Vector3(0,a,0)))
	var chips = []
	if spec.has("bits"):
		var bm = K.food(spec.bits,{"gloss":1.0,"shine":40.0})
		for i in range(9):
			var a = i*0.7+0.3
			var rr = 0.25+0.45*fposmod(i*0.37,1.0)
			var c = K.put(g.node,K.rounded_box(Vector3(0.07,0.05,0.06),0.02,2),bm,Vector3(cos(a)*rr,level+0.015,sin(a)*rr*0.9),Vector3(0,a,0))
			c.visible = false
			chips.append(c)
	for b in bits: (b as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A steel balloon whisk: eight bowed wires gathered into a long handle.
	var whisk = Node3D.new()
	g.node.add_child(whisk)
	var steel = K.steel()
	K.put(whisk,K.lathe(profile([[0,0.0],[0.06,0.0],[0.07,0.06],[0.075,0.9],[0.09,1.0],[0.08,1.06],[0,1.07]]),24),steel)
	for i in range(8):
		var a = TAU*i/8.0
		var wire = PackedVector3Array()
		var radii = PackedFloat32Array()
		for j in range(13):
			var u = j/12.0
			var rr = 0.3*pow(sin(PI*u),0.75)+0.05*(1.0-u)
			wire.append(Vector3(cos(a)*rr,-u*0.95,sin(a)*rr))
			radii.append(0.011)
		K.put(whisk,K.sweep(wire,K.circle_section(6),radii,0.0,true,Vector3.FORWARD),steel)
	whisk.rotation = Vector3(0,0,0.4)
	frame(Vector3(0.0,3.5,4.3),Vector3(0,0.55,0),31)
	var foam: float = spec.foam
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var sh: float = s.get("shake",0.0)
		var c = raw.lerp(done,smoothstep(0.0,0.85,k))
		batter_m.set_shader_parameter("base_color",c)
		surf_m.set_shader_parameter("color",c)
		surf_m.set_shader_parameter("mix_amount",clampf(k*1.2,0.0,1.0))
		surf_m.set_shader_parameter("swirl_speed",2.0+6.0*sh+3.0*k)
		surf_m.set_shader_parameter("foam",foam*smoothstep(0.3,1.0,k))
		surf_m.set_shader_parameter("ripple",0.6+2.0*sh)
		# Whipped batters rise a little as they take in air.
		var rise = 1.0+0.12*foam*k
		col.scale = Vector3(1,rise,1)
		surf.position.y = (level+0.004)*rise
		for i in range(bits.size()):
			var b: MeshInstance3D = bits[i]
			var left = clampf(1.0-k*1.4+i*0.05,0.0,1.0)
			b.scale = Vector3(1,left,1)*maxf(0.02,sqrt(left))
			b.position.y = surf.position.y+0.01
			b.visible = left > 0.03
		for i in range(chips.size()):
			var ch: MeshInstance3D = chips[i]
			ch.visible = k > 0.45+i*0.04
			ch.position.y = surf.position.y+0.012
		var wa = t*(2.5+8.0*sh)
		whisk.position = Vector3(cos(wa)*0.38,level+0.82,sin(wa)*0.3)
		whisk.rotation = Vector3(sin(wa)*0.25,wa*0.5,0.35+cos(wa)*0.12)

# ====================================================================== toast
## [spread colour, gloss, finish bits colour] for each thick toast.
func toast_spec(id: String) -> Dictionary:
	match id:
		"toast_choco": return {"spread":Color("4a2416"),"gloss":1.4,"bits":Color("6b3a22")}
		"toast_berry": return {"spread":Color("d63650"),"gloss":1.6,"bits":Color("e8405e")}
		"toast_peanut": return {"spread":Color("c98a45"),"gloss":0.9,"bits":Color("e8c27e")}
		"toast_matcha": return {"spread":Color("8fb36a"),"gloss":0.9,"bits":Color("6e2f34")}
	return {"spread":Color("f0c464"),"gloss":0.5,"bits":Color("e9b04a"),"crumble":true}

## The thick-cut toast of the finished dish: a golden crust box, pale crumb
## top cut into four squares, and the spread over it. Returns its parts.
func thick_toast(parent: Node3D, id: String) -> Dictionary:
	var spec = toast_spec(id)
	var t_node = Node3D.new()
	parent.add_child(t_node)
	var crust = bake_mat(Color("e9c48a"),Color("c98a44"),{"brown_top":0.3,"grain":0.3,"grain_color":Color("b8803e"),"grain_scale":16.0})
	var crumb = bake_mat(Color("fbecc6"),Color("e8b464"),{"brown_top":1.0,"grain":0.5,"grain_color":Color("ecd49c"),"grain_scale":46.0,"wrap":0.5})
	K.put(t_node,K.rounded_box(Vector3(1.6,0.62,1.6),0.14,5),crust,Vector3(0,0.31,0))
	K.put(t_node,K.rounded_box(Vector3(1.42,0.04,1.42),0.03,3),crumb,Vector3(0,0.61,0))
	var cut_m = K.food(Color("c69a5e"),{"line":false,"gloss":0.1})
	K.put(t_node,K.rounded_box(Vector3(0.025,0.02,1.38),0.008,1),cut_m,Vector3(0,0.625,0))
	K.put(t_node,K.rounded_box(Vector3(1.38,0.02,0.025),0.008,1),cut_m,Vector3(0,0.625,0))
	var sp_m: ShaderMaterial
	if spec.get("crumble",false):
		sp_m = bake_mat(spec.spread,Color("d99a3c"),{"brown_top":1.0,"gloss":0.4,"grain":0.4,"grain_scale":30.0})
	else:
		sp_m = K.food(spec.spread,{"gloss":spec.gloss,"shine":60.0,"wrap":0.35,"rim":0.2})
	var layer = Node3D.new()
	t_node.add_child(layer)
	layer.position = Vector3(-0.68,0.64,0)
	K.put(layer,K.rounded_box(Vector3(1.36,0.05,1.36),0.024,3),sp_m,Vector3(0.68,0.0,0))
	# What sits on the spread in the finished dish.
	var bits = Node3D.new()
	t_node.add_child(bits)
	var bm = K.food(spec.bits,{"gloss":0.8,"shine":40.0})
	if spec.get("crumble",false):
		var cm = bake_mat(Color("f6d488"),Color("d99a3c"),{"brown_top":1.0,"grain":0.3})
		for i in range(30):
			var a = i*2.399
			var rr = sqrt((i+0.5)/30.0)*0.6
			var sc = 0.8+0.5*fposmod(i*0.37,1.0)
			K.put(bits,K.blob(0.075,0.015,6.0,i%3+1,0.7,10),cm,Vector3(cos(a)*rr,0.68,sin(a)*rr),Vector3(0,i*1.3,0),Vector3.ONE*sc)
		var butter = K.food(Color("fff0a8"),{"gloss":1.4,"shine":60.0,"translucency":0.2})
		K.put(bits,K.rounded_box(Vector3(0.26,0.12,0.26),0.04,3),butter,Vector3(0.12,0.75,0.1),Vector3(0,0.5,0))
		sp_m.set_meta("extra",cm)
	else:
		for i in range(14 if id != "toast_berry" else 6):
			var a = i*2.399+0.4
			var rr = 0.12+sqrt((i+0.5)/14.0)*0.48
			var sz = 0.06 if id != "toast_berry" else 0.13
			K.put(bits,K.blob(sz,sz*0.15,5.0,i%5+1,0.8,12),bm,Vector3(cos(a)*rr,0.68+sz*0.4,sin(a)*rr))
		if id in ["toast_choco","toast_berry"]:
			var cr = K.food(Color("fbf6ee"),{"wrap":0.6,"gloss":0.5,"line":false})
			K.put(bits,K.rosette_ring(0.16,0.08),cr,Vector3(0,0.72,0),Vector3.ZERO,Vector3(1,1.1,1))
	bits.visible = false
	return {"node":t_node,"layer":layer,"bits":bits,"mats":[crust,crumb]+([sp_m,sp_m.get_meta("extra")] if sp_m.has_meta("extra") else [])}

## Spreading the topping over the thick toast with a butter knife, left to
## right; the finishing touches land as it is done.
func build_spread_toast(id: String) -> void:
	var wood = K.food(Color("d8a46a"),{"grain":0.45,"grain_color":Color("b07a44"),"grain_scale":5.0,"gloss":0.25,"wrap":0.3})
	K.put(root,K.rounded_box(Vector3(3.0,0.14,2.2),0.06,3),wood,Vector3(0,0.07,0))
	contact_shadow(root,Vector3.ZERO,1.6)
	var holder = Node3D.new()
	holder.position = Vector3(0,0.14,0)
	holder.rotation.y = 0.12
	root.add_child(holder)
	var tt = thick_toast(holder,id)
	var spec = toast_spec(id)
	# The dollop pushed along ahead of the knife.
	var dm = K.food(spec.spread,{"gloss":spec.gloss,"shine":60.0,"wrap":0.35})
	var dollop = K.put(holder,K.blob(0.22,0.03,3.0,3,0.55,16),dm,Vector3(-0.5,0.7,0))
	var knife = Node3D.new()
	root.add_child(knife)
	var steel = K.steel()
	K.put(knife,K.rounded_box(Vector3(0.16,0.012,0.9),0.006,1),steel)
	K.put(knife,K.lathe(profile([[0,0],[0.05,0],[0.06,0.05],[0.062,0.55],[0.05,0.6],[0,0.61]]),20),K.food(Color("f4ede2"),{"gloss":0.6,"shine":40.0}),Vector3(0,0.07,0.5),Vector3(PI*0.5-0.25,0,0))
	frame(Vector3(0,3.1,3.4),Vector3(0,0.55,0),31)
	updater = func(s: Dictionary) -> void:
		var k: float = s.get("k",0.0)
		var cover = clampf(k/0.94,0.0,1.0)
		tt.layer.scale = Vector3(maxf(0.001,cover),1,1)
		tt.layer.visible = cover > 0.005
		tt.bits.visible = k >= 0.97
		var front = -0.68+1.36*cover
		var left = lerpf(1.0,0.25,cover)
		dollop.visible = k < 0.97
		dollop.scale = Vector3.ONE*left
		dollop.position = Vector3(front+0.12*left,0.68,0.0)
		var wig = sin(t*7.0)*0.25 if s.get("holding",false) else 0.0
		knife.position = holder.transform*Vector3(front-0.02,0.72,wig)
		knife.rotation = Vector3(0,0.12,-0.3)
		knife.visible = k < 0.97

## The spread toast browning in the oven.
func build_toast(id: String) -> void:
	var ov = oven_cavity()
	tray(Vector3.ZERO,Vector2(2.4,2.0))
	var tt = thick_toast(root,id)
	tt.node.position = Vector3(0,0.06,0)
	tt.node.rotation.y = 0.2
	tt.bits.visible = true
	var mats: Array = tt.mats
	var steam = steam_cards(3,Vector3(0,1.25,0.2),0.7)
	updater = func(s: Dictionary) -> void:
		var d: float = s.get("d",0.0)
		var z: float = s.get("zone",0.07)
		heat_oven(ov,d)
		set_brown(mats,d,z)
		set_steam(steam,0.0,overdone(d,z)*1.1)

# ============================================================ brownie, egg tart
## A square tin of brownie: the batter sets, a glossy crackled crust forms.
func brownie_tin() -> Dictionary:
	var tin = tray(Vector3.ZERO,Vector2(2.4,2.0))
	var steel = K.steel()
	for sg in [-1,1]:
		K.put(tin,K.rounded_box(Vector3(2.4,0.42,0.05),0.02,2),steel,Vector3(0,0.21,sg*1.0))
		K.put(tin,K.rounded_box(Vector3(0.05,0.42,2.0),0.02,2),steel,Vector3(sg*1.2,0.21,0))
	var mat = bake_mat(Color("6b3a22"),Color("3e1f10"),{"brown_top":1.0,"gloss":1.0,"shine":50.0,"grain":0.5,"grain_color":Color("8a5a3a"),"grain_scale":12.0,"burnt":Color("140804")})
	var slab = K.put(tin,K.rounded_box(Vector3(2.3,0.3,1.9),0.05,3),mat,Vector3(0,0.2,0))
	var nut = K.food(Color("c69a5e"),{"gloss":0.4})
	for i in range(10):
		var a = i*2.399
		var rr = sqrt((i+0.5)/10.0)*0.8
		K.put(slab,K.blob(0.07,0.015,6.0,i%5+1,0.6,10),nut,Vector3(cos(a)*rr*1.1,0.15,sin(a)*rr*0.9))
	return {"update":func(d: float, z: float) -> void:
		var r = cooked(d,z)
		slab.scale = Vector3(1,lerpf(0.85,1.05,r),1)
		set_brown([mat],d,z)
	}

## Portuguese egg tarts: flaky fluted shells of custard that set and take
## caramelised spots.
func egg_tarts() -> Dictionary:
	tray(Vector3.ZERO,Vector2(3.0,2.0))
	var shell = bake_mat(Color("f6dca6"),Color("d99a4c"),{"brown_top":0.6,"grain":0.4,"grain_scale":22.0})
	var custard = bake_mat(Color("fbe58a"),Color("f2b640"),{"brown_top":1.0,"gloss":1.2,"shine":50.0,"grain":0.6,"grain_color":Color("b8641e"),"grain_scale":7.0,"burnt":Color("2a1206")})
	var prof = profile([[0,0.05],[0.36,0.05],[0.4,0.07],[0.46,0.32],[0.5,0.36],[0.47,0.38],[0.43,0.34],[0.37,0.11],[0,0.11]])
	var mesh = K.fluted(prof,18,0.03,72,0.06,0.37)
	var fills = []
	var spots = []
	var spot_m = K.food(Color("8a4a1c"),{"gloss":1.0,"shine":40.0,"line":false})
	for i in range(4):
		var c = Node3D.new()
		c.position = Vector3(-0.65+(i%2)*1.3,0,-0.5+(i/2)*1.0)
		root.add_child(c)
		K.put(c,mesh,shell)
		var f = K.put(c,K.lathe(profile([[0,0.11],[0.37,0.11],[0.43,0.27],[0.42,0.3],[0.3,0.31],[0,0.315]]),48),custard)
		fills.append(f)
		for j in range(6):
			var a = j*1.7+i
			var rr = 0.08+0.2*fposmod(j*0.41+i*0.2,1.0)
			var sp = K.put(f,K.blob(0.07,0.01,4.0,j+1,0.2,10),spot_m,Vector3(cos(a)*rr,0.31,sin(a)*rr))
			sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			spots.append(sp)
	return {"update":func(d: float, z: float) -> void:
		var r = cooked(d,z)
		for f in fills: f.scale = Vector3(1,lerpf(0.9,1.06,r),1)
		for i in range(spots.size()):
			var sp: MeshInstance3D = spots[i]
			var g = clampf(brown_of(d,z)*1.4-0.35-0.05*(i%4),0.0,1.0)
			sp.visible = g > 0.02
			sp.scale = Vector3(g,1,g)
		set_brown([shell,custard],d,z)
	}
