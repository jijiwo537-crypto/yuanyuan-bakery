class_name BakeKit
extends RefCounted
## Geometry and materials for the 3D making scenes.
##
## Shapes are built properly rather than from stock primitives: containers
## are lathed from real profiles (wall thickness, rounded lips, thick glass
## bases), piped cream and sauces are swept along their path with a real
## nozzle cross-section, and everything gets smooth normals so the soft
## lighting and the complete, tinted outlines read cleanly.

const COCOA = Color("4a2f27")
const FOOD = preload("res://shaders/bake/food.gdshader")
const OUTLINE = preload("res://shaders/bake/outline.gdshader")
const GLASS = preload("res://shaders/bake/glass.gdshader")
const LIQUID = preload("res://shaders/bake/liquid.gdshader")
const LIQUID_TOP = preload("res://shaders/bake/liquid_top.gdshader")
const STREAM = preload("res://shaders/bake/stream.gdshader")
const STEAM = preload("res://shaders/bake/steam.gdshader")

## Outline width in pixels of the rendered view (set by the stage from its
## pixel density so lines stay the same weight on every screen).
static var line_width := 2.0

# ---------------------------------------------------------------- mesh memo
## Every procedural mesh is built once and shared: the same plate, glass or
## crêpe layer is never rebuilt when a step or a dish comes round again,
## which is what made step changes hitch. Only the main thread uses the
## memo (keyframes baked on worker threads build their own).
static var memo := {}

static func memo_get(key: int) -> ArrayMesh:
	if OS.get_thread_caller_id() != OS.get_main_thread_id(): return null
	return memo.get(key)

static func memo_put(key: int, mesh: ArrayMesh) -> ArrayMesh:
	if OS.get_thread_caller_id() != OS.get_main_thread_id(): return mesh
	if memo.size() > 1500: memo.clear()
	memo[key] = mesh
	return mesh

static func lathe(profile: PackedVector2Array, seg: int = 48, uv_v: bool = true, a_from: float = 0.0, a_to: float = TAU) -> ArrayMesh:
	var key = hash(["lathe",profile,seg,uv_v,a_from,a_to])
	var hit = memo_get(key)
	if hit: return hit
	return memo_put(key,lathe_build(profile,seg,uv_v,a_from,a_to))

static func sweep(path: PackedVector3Array, section: PackedVector2Array, radii: PackedFloat32Array, twist: float = 0.0, cap: bool = true, up_hint: Vector3 = Vector3.UP) -> ArrayMesh:
	var key = hash(["sweep",path,section,radii,twist,cap,up_hint])
	var hit = memo_get(key)
	if hit: return hit
	return memo_put(key,sweep_build(path,section,radii,twist,cap,up_hint))

static func rounded_box(size: Vector3, r: float, seg: int = 6) -> ArrayMesh:
	var key = hash(["rounded_box",size,r,seg])
	var hit = memo_get(key)
	if hit: return hit
	return memo_put(key,rounded_box_build(size,r,seg))

static func disc(radius: float, seg: int = 64, rx: float = -1.0) -> ArrayMesh:
	var key = hash(["disc",radius,seg,rx])
	var hit = memo_get(key)
	if hit: return hit
	return memo_put(key,disc_build(radius,seg,rx))

static func blob(radius: float, lump: float, freq: float, seed_n: int = 1, squash: float = 1.0, rings: int = 24, no_poles: bool = false) -> ArrayMesh:
	var key = hash(["blob",radius,lump,freq,seed_n,squash,rings,no_poles])
	var hit = memo_get(key)
	if hit: return hit
	return memo_put(key,blob_build(radius,lump,freq,seed_n,squash,rings,no_poles))

static func fluted(profile: PackedVector2Array, flutes: int, depth: float, seg: int = 96, from_y: float = -1e9, to_y: float = 1e9) -> ArrayMesh:
	var key = hash(["fluted",profile,flutes,depth,seg,from_y,to_y])
	var hit = memo_get(key)
	if hit: return hit
	return memo_put(key,fluted_build(profile,flutes,depth,seg,from_y,to_y))


# ======================================================================
# Geometry
# ======================================================================

## Lathe a profile of (radius, height) points around the Y axis. The
## profile's order sets which way the surface faces: bottom → top for an
## outside surface, top → bottom for an inside one.
static func lathe_build(profile: PackedVector2Array, seg: int = 48, uv_v: bool = true, a_from: float = 0.0, a_to: float = TAU) -> ArrayMesh:
	var verts = PackedVector3Array()
	var norms = PackedVector3Array()
	var uvs = PackedVector2Array()
	var idx = PackedInt32Array()
	var n = profile.size()
	var lengths = [0.0]
	for i in range(1,n): lengths.append(lengths[i-1]+profile[i].distance_to(profile[i-1]))
	var total = maxf(0.0001,lengths[n-1])
	for i in range(n):
		var t = profile[mini(i+1,n-1)]-profile[maxi(i-1,0)]
		var nn = Vector2(t.y,-t.x).normalized()
		for j in range(seg+1):
			var a = lerpf(a_from,a_to,float(j)/seg)
			var ca = cos(a)
			var sa = sin(a)
			verts.append(Vector3(ca*profile[i].x,profile[i].y,sa*profile[i].x))
			norms.append(Vector3(ca*nn.x,nn.y,sa*nn.x).normalized())
			uvs.append(Vector2(float(j)/seg,lengths[i]/total) if uv_v else Vector2(lengths[i]/total,float(j)/seg))
	for i in range(n-1):
		for j in range(seg):
			var a0 = i*(seg+1)+j
			var a1 = a0+1
			var b0 = a0+seg+1
			var b1 = b0+1
			idx.append_array([a0,b1,b0,a0,a1,b1])
	return commit(verts,norms,uvs,idx)

static func commit(verts: PackedVector3Array, norms: PackedVector3Array, uvs: PackedVector2Array, idx: PackedInt32Array) -> ArrayMesh:
	var arrays = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var m = ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return m

## Sweep a closed cross-section along a path. `radii` scales the section at
## each path point; `twist` turns it along the way (piped cream twists as it
## leaves the nozzle). UV.x runs 0 → 1 along the path, so a shader can reveal
## the shape as it is piped or poured.
static func sweep_build(path: PackedVector3Array, section: PackedVector2Array, radii: PackedFloat32Array, twist: float = 0.0, cap: bool = true, up_hint: Vector3 = Vector3.UP) -> ArrayMesh:
	var verts = PackedVector3Array()
	var norms = PackedVector3Array()
	var uvs = PackedVector2Array()
	var idx = PackedInt32Array()
	var count = path.size()
	if count < 2: return ArrayMesh.new()
	var lengths = [0.0]
	for i in range(1,count): lengths.append(lengths[i-1]+path[i].distance_to(path[i-1]))
	var total = maxf(0.0001,lengths[count-1])
	var sn = section.size()
	# Section normals (the section is a closed loop, counter-clockwise).
	var snorm = []
	for k in range(sn):
		var t = section[(k+1)%sn]-section[(k-1+sn)%sn]
		snorm.append(Vector2(t.y,-t.x).normalized())
	# Parallel-transport frames along the path.
	var tangent = (path[1]-path[0]).normalized()
	var normal = up_hint.cross(tangent)
	if normal.length() < 0.01: normal = Vector3.RIGHT.cross(tangent)
	normal = normal.normalized()
	for i in range(count):
		var t = (path[mini(i+1,count-1)]-path[maxi(i-1,0)]).normalized()
		if i > 0:
			var axis = tangent.cross(t)
			if axis.length() > 0.00001:
				var ang = asin(clampf(axis.length(),-1.0,1.0))
				if tangent.dot(t) < 0.0: ang = PI-ang
				normal = normal.rotated(axis.normalized(),ang)
			tangent = t
		var binormal = tangent.cross(normal).normalized()
		var tw = twist*lengths[i]/total
		var r = radii[mini(i,radii.size()-1)]
		for k in range(sn+1):
			var s = section[k%sn].rotated(tw)
			var sm = snorm[k%sn].rotated(tw)
			verts.append(path[i]+(normal*s.x+binormal*s.y)*r)
			norms.append((normal*sm.x+binormal*sm.y).normalized())
			uvs.append(Vector2(lengths[i]/total,float(k)/sn))
	for i in range(count-1):
		for k in range(sn):
			var a0 = i*(sn+1)+k
			var a1 = a0+1
			var b0 = a0+sn+1
			var b1 = b0+1
			idx.append_array([a0,b1,a1,a0,b0,b1])
	if cap:
		for end in [0,count-1]:
			var center_i = verts.size()
			var dir = (path[mini(1,count-1)]-path[0]).normalized() if end == 0 else (path[count-1]-path[count-2]).normalized()
			if end == 0: dir = -dir
			verts.append(path[end]+dir*radii[mini(end,radii.size()-1)]*0.35)
			norms.append(dir)
			uvs.append(Vector2(lengths[end]/total,0.5))
			for k in range(sn):
				var a = end*(sn+1)+k
				if end == 0: idx.append_array([center_i,a,a+1])
				else: idx.append_array([center_i,a+1,a])
	return commit(verts,norms,uvs,idx)

## A rounded star: the cross-section of cream from a star nozzle.
static func star_section(points: int = 8, inner: float = 0.72, detail: int = 4) -> PackedVector2Array:
	var p = PackedVector2Array()
	var n = points*detail
	for i in range(n):
		var a = TAU*i/n
		var k = 0.5+0.5*cos(a*points)
		var r = lerpf(inner,1.0,pow(k,0.7))
		p.append(Vector2(cos(a),sin(a))*r)
	return p

static func circle_section(n: int = 14, squash: float = 1.0) -> PackedVector2Array:
	var p = PackedVector2Array()
	for i in range(n): p.append(Vector2(cos(TAU*i/n),sin(TAU*i/n)*squash))
	return p

## A box with rounded edges and corners, smooth normals throughout.
static func rounded_box_build(size: Vector3, r: float, seg: int = 6) -> ArrayMesh:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half = size*0.5
	var inner = (half-Vector3.ONE*r).max(Vector3.ZERO)
	var faces = [[Vector3.RIGHT,Vector3.UP,Vector3.BACK],[Vector3.LEFT,Vector3.UP,Vector3.FORWARD],[Vector3.UP,Vector3.BACK,Vector3.RIGHT],
		[Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT],[Vector3.BACK,Vector3.UP,Vector3.LEFT],[Vector3.FORWARD,Vector3.UP,Vector3.RIGHT]]
	var res = seg*2+2
	for f in faces:
		var nrm: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		var grid = []
		for i in range(res+1):
			var row = []
			for j in range(res+1):
				var cube = nrm+u*(float(i)/res*2.0-1.0)+v*(float(j)/res*2.0-1.0)
				var p = cube*half
				var c = p.clamp(-inner,inner)
				var d = (p-c)
				var dn = d.normalized() if d.length() > 0.00001 else nrm
				row.append([c+dn*r,dn])
			grid.append(row)
		for i in range(res):
			for j in range(res):
				var q = [grid[i][j],grid[i+1][j],grid[i+1][j+1],grid[i][j+1]]
				for tri in [[0,2,1],[0,3,2]]:
					for k in tri:
						st.set_normal(q[k][1])
						st.set_uv(Vector2(float(i)/res,float(j)/res))
						st.add_vertex(q[k][0])
	st.index()
	return st.commit()

## A flat disc facing up, UVs spanning 0..1 across it (for drink surfaces).
static func disc_build(radius: float, seg: int = 64, rx: float = -1.0) -> ArrayMesh:
	var verts = PackedVector3Array([Vector3.ZERO])
	var norms = PackedVector3Array([Vector3.UP])
	var uvs = PackedVector2Array([Vector2(0.5,0.5)])
	var idx = PackedInt32Array()
	var ry = radius
	var rxx = radius if rx < 0.0 else rx
	for i in range(seg+1):
		var a = TAU*i/seg
		verts.append(Vector3(cos(a)*rxx,0,sin(a)*ry))
		norms.append(Vector3.UP)
		uvs.append(Vector2(0.5+cos(a)*0.5,0.5+sin(a)*0.5))
	# Clockwise seen from above: the face looks up (+Y).
	for i in range(seg): idx.append_array([0,i+1,i+2])
	return commit(verts,norms,uvs,idx)

## A lumpy ball: a sphere pushed in and out by noise (dough, ice cream).
static func blob_build(radius: float, lump: float, freq: float, seed_n: int = 1, squash: float = 1.0, rings: int = 24, no_poles: bool = false) -> ArrayMesh:
	var noise = FastNoiseLite.new()
	noise.seed = seed_n
	noise.frequency = freq
	var arr: Array
	if no_poles:
		arr = cube_sphere(radius,maxi(4,rings/2))
	else:
		var sph = SphereMesh.new()
		sph.radius = radius
		sph.height = radius*2.0
		sph.radial_segments = rings*2
		sph.rings = rings
		arr = sph.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in range(v.size()):
		var p = v[i]
		var d = noise.get_noise_3dv(p.normalized()*3.0)
		var q = p*(1.0+d*lump)
		q.y *= squash
		v[i] = q
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = null
	arr[Mesh.ARRAY_TANGENT] = null
	var st = SurfaceTool.new()
	st.create_from_arrays(arr)
	st.generate_normals()
	return st.commit()

## A sphere made from a subdivided cube: even quads everywhere, no pole
## fans to pinch the shading on top of a puff or bun. Vertices are shared
## across the cube's edges so normals stay smooth there.
static func cube_sphere(radius: float, n: int) -> Array:
	var verts = PackedVector3Array()
	var uvs = PackedVector2Array()
	var idx = PackedInt32Array()
	var lookup = {}
	var axes = [[Vector3.RIGHT,Vector3.UP,Vector3.BACK],[Vector3.LEFT,Vector3.UP,Vector3.FORWARD],
		[Vector3.UP,Vector3.BACK,Vector3.RIGHT],[Vector3.DOWN,Vector3.FORWARD,Vector3.RIGHT],
		[Vector3.BACK,Vector3.UP,Vector3.LEFT],[Vector3.FORWARD,Vector3.UP,Vector3.RIGHT]]
	for f in axes:
		var nrm: Vector3 = f[0]
		var u: Vector3 = f[1]
		var w: Vector3 = f[2]
		var ids = []
		for j in range(n+1):
			for i in range(n+1):
				# Integer key: the same grid point on two faces maps to one vertex.
				var a = float(i)/n*2.0-1.0
				var b = float(j)/n*2.0-1.0
				var c = nrm+w*a+u*b
				var key = Vector3i(roundi(c.x*n),roundi(c.y*n),roundi(c.z*n))
				if not lookup.has(key):
					# Spherified cube mapping: evenly sized cells.
					var x2 = c.x*c.x
					var y2 = c.y*c.y
					var z2 = c.z*c.z
					var s = Vector3(c.x*sqrt(1.0-y2*0.5-z2*0.5+y2*z2/3.0),c.y*sqrt(1.0-z2*0.5-x2*0.5+z2*x2/3.0),c.z*sqrt(1.0-x2*0.5-y2*0.5+x2*y2/3.0))
					lookup[key] = verts.size()
					verts.append(s*radius)
					uvs.append(Vector2(atan2(s.x,s.z)/TAU+0.5,acos(clampf(s.y,-1.0,1.0))/PI))
				ids.append(lookup[key])
		for j in range(n):
			for i in range(n):
				var a0 = ids[j*(n+1)+i]
				var a1 = ids[j*(n+1)+i+1]
				var b0 = ids[(j+1)*(n+1)+i]
				var b1 = ids[(j+1)*(n+1)+i+1]
				idx.append_array([a0,a1,b0,a1,b1,b0])
	var arr = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	return arr

# ======================================================================
# Materials
# ======================================================================

static func ink_for(c: Color) -> Color:
	# A darker, slightly warmer shade of the object's own colour.
	return c.darkened(0.5).lerp(COCOA,0.35)

static func outline_mat(c: Color, width_scale: float = 1.0) -> ShaderMaterial:
	var o = ShaderMaterial.new()
	o.shader = OUTLINE
	o.set_shader_parameter("line_color",c)
	o.set_shader_parameter("width",line_width*width_scale)
	return o

## Painterly food/prop material. Options: gloss, shine, rim, wrap, grain,
## grain_color, grain_scale, translucency, glow, shade, line (false = no
## outline, or a Color), line_scale, brown colours.
static func food(c: Color, opt: Dictionary = {}) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = FOOD
	m.set_shader_parameter("base_color",c)
	for key in ["gloss","shine","rim","wrap","grain","grain_scale","translucency","glow","brown_top","brown_band","dust"]:
		if opt.has(key): m.set_shader_parameter(key,opt[key])
	if opt.has("grain_color"): m.set_shader_parameter("grain_color",opt.grain_color)
	if opt.has("shade"): m.set_shader_parameter("shade_color",opt.shade)
	if opt.has("gold"): m.set_shader_parameter("gold_color",opt.gold)
	if opt.has("burnt"): m.set_shader_parameter("burnt_color",opt.burnt)
	if opt.has("dust_color"): m.set_shader_parameter("dust_color",opt.dust_color)
	if opt.has("heat_dir"): m.set_shader_parameter("heat_dir",opt.heat_dir)
	var line = opt.get("line",true)
	if line is bool and line == false: return m
	var lc: Color = line if line is Color else ink_for(c)
	m.next_pass = outline_mat(lc,opt.get("line_scale",1.0))
	return m

## Brushed stainless steel: cool, high-contrast highlights and a bright rim.
static func steel() -> ShaderMaterial:
	return food(Color("a9b4bc"),{"gloss":2.2,"shine":110.0,"rim":0.65,"wrap":0.0,"shade":Color(0.5,0.56,0.66)})

static func glass_pair(tint: Color = Color(0.93,0.97,1.0), frost: float = 0.0) -> Array:
	var front = ShaderMaterial.new()
	front.shader = GLASS
	front.set_shader_parameter("tint",tint)
	front.set_shader_parameter("frost",frost)
	front.render_priority = 2
	front.next_pass = outline_mat(Color(0.56,0.66,0.74),0.85)
	var back = ShaderMaterial.new()
	back.shader = GLASS
	back.set_shader_parameter("tint",tint)
	back.set_shader_parameter("body",0.03)
	back.set_shader_parameter("edge",0.25)
	back.set_shader_parameter("reflections",0.35)
	back.set_shader_parameter("frost",frost)
	back.render_priority = -2
	return [front,back]

static func liquid(top: Color, bottom: Color, y0: float, y1: float, clarity: float = 0.7) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = LIQUID
	m.set_shader_parameter("top_color",top)
	m.set_shader_parameter("bottom_color",bottom)
	m.set_shader_parameter("y0",y0)
	m.set_shader_parameter("y1",y1)
	m.set_shader_parameter("clarity",clarity)
	return m

static func liquid_top(c: Color, edge: Color = Color(1,1,1)) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = LIQUID_TOP
	m.set_shader_parameter("color",c)
	m.set_shader_parameter("edge_color",edge)
	return m

static func stream_mat(c: Color, clarity: float = 0.4) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = STREAM
	m.set_shader_parameter("color",c)
	m.set_shader_parameter("clarity",clarity)
	m.next_pass = outline_mat(ink_for(c).lerp(c,0.35),0.7)
	return m

static func steam_mat(seed_n: float) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = STEAM
	m.set_shader_parameter("seed",seed_n)
	return m

# ======================================================================
# Nodes
# ======================================================================

## Merges a finished, static model's pieces into one mesh per material, so
## a dessert on a table costs a handful of draw calls instead of dozens.
## Only pieces that look exactly the same after merging are touched: plain
## food surfaces, unscaled (their crumb and seed texture is sized in object
## space) and not browned by their own orientation. Glass, liquids and
## anything else keep their own node.
static func merge_static(root: Node3D) -> void:
	var groups = {}
	for mi in root.find_children("*","MeshInstance3D",true,false):
		var m = mi.material_override as ShaderMaterial
		if m == null or m.shader != FOOD or mi.mesh == null: continue
		if not mi.visible or mi.get_child_count() > 0 or mi.mesh.get_surface_count() != 1: continue
		if m.get_shader_parameter("heat_object"): continue
		var xf = Transform3D.IDENTITY
		var p: Node = mi
		var ok = true
		while p != root:
			if not (p is Node3D) or not (p as Node3D).visible: ok = false; break
			xf = (p as Node3D).transform*xf
			p = p.get_parent()
		if not ok: continue
		var sc = xf.basis.get_scale()
		var unscaled = absf(sc.x-1.0) < 0.01 and absf(sc.y-1.0) < 0.01 and absf(sc.z-1.0) < 0.01
		# Untextured pieces may be scaled, as long as evenly (normals stay true).
		var even = absf(sc.x-sc.y) < 0.01*sc.x and absf(sc.x-sc.z) < 0.01*sc.x
		var g = m.get_shader_parameter("grain")
		var du = m.get_shader_parameter("dust")
		var textured = (g != null and float(g) > 0.0) or (du != null and float(du) > 0.0)
		if not unscaled and (textured or not even): continue
		var fmt = mi.mesh.surface_get_format(0) & (Mesh.ARRAY_FORMAT_VERTEX|Mesh.ARRAY_FORMAT_NORMAL|Mesh.ARRAY_FORMAT_TEX_UV|Mesh.ARRAY_FORMAT_INDEX)
		var key = [m,mi.cast_shadow,fmt]
		if not groups.has(key): groups[key] = []
		groups[key].append([mi,xf])
	for key in groups:
		var list: Array = groups[key]
		if list.size() < 2: continue
		var st = SurfaceTool.new()
		for e in list: st.append_from(e[0].mesh,0,e[1])
		var n = MeshInstance3D.new()
		n.mesh = st.commit()
		n.material_override = key[0]
		n.cast_shadow = key[1]
		root.add_child(n)
		for e in list:
			e[0].get_parent().remove_child(e[0])
			e[0].free()

## Static models are built once per dish and copied after that: meshes and
## materials are shared between every plate on every table.
static var model_templates := {}

static func instance_model(holder: Node3D, id: String, build: Callable) -> void:
	if not model_templates.has(id):
		var t = Node3D.new()
		build.call(t)
		merge_static(t)
		model_templates[id] = t
	for c in (model_templates[id] as Node3D).get_children():
		holder.add_child(c.duplicate())

static func put(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var n = MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = pos
	n.rotation = rot
	n.scale = scl
	parent.add_child(n)
	return n


## A lathe whose wall is fluted (tart tins, ramekins, paper liners).
static func fluted_build(profile: PackedVector2Array, flutes: int, depth: float, seg: int = 96, from_y: float = -1e9, to_y: float = 1e9) -> ArrayMesh:
	var m = lathe(profile,seg)
	var arr = m.surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in range(v.size()):
		var p = v[i]
		if p.y < from_y or p.y > to_y: continue
		var a = atan2(p.z,p.x)
		var f = 1.0+depth*cos(a*flutes)
		v[i] = Vector3(p.x*f,p.y,p.z*f)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = null
	var st = SurfaceTool.new()
	st.create_from_arrays(arr)
	st.generate_normals()
	return st.commit()

## A ring of piped star-tip dough or cream (rosette cookies, rosettes).
static func rosette_ring(radius: float, tube: float, turns: float = 1.15, rise: float = 0.0) -> ArrayMesh:
	var path = PackedVector3Array()
	var radii = PackedFloat32Array()
	var steps = int(48*turns)
	for i in range(steps+1):
		var u = float(i)/steps
		var a = u*turns*TAU
		var r = radius*(1.0-0.18*maxf(0.0,u-0.85)/0.15*(1.0 if turns > 1.0 else 0.0))
		path.append(Vector3(cos(a)*r,u*rise,sin(a)*r))
		radii.append(tube*(1.0 if u < 0.9 else lerpf(1.0,0.4,(u-0.9)/0.1)))
	return sweep(path,star_section(8,0.72,4),radii,TAU*2.0,true)
