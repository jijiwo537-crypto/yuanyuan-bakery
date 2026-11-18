class_name DessertModels
extends RefCounted
## The café menu added with the shop: grid waffles, soufflés, mille crêpes,
## thick toast, Showa-style floats and foam teas. Built from the same toon
## primitives as the rest of the shop; repeated detail (waffle grids, crêpe
## layers, ramekin ridges) is merged into one mesh per colour so a dish costs
## only a handful of draws.

static var cache := {}

## One mesh made of many boxes (each [position, size, rotation_y]).
static func merged_boxes(key: String, boxes: Array) -> ArrayMesh:
	if cache.has(key): return cache[key]
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in boxes:
		var m = BoxMesh.new()
		m.size = b[1]
		var xf = Transform3D(Basis(Vector3.UP,b[2] if b.size() > 2 else 0.0),b[0])
		st.append_from(m,0,xf)
	var mesh = st.commit()
	cache[key] = mesh
	return mesh

static func merged_cylinders(key: String, discs: Array, segments: int = 32) -> ArrayMesh:
	if cache.has(key): return cache[key]
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for d in discs:   # [y, radius, height, top_radius]
		var m = CylinderMesh.new()
		m.bottom_radius = d[1]
		m.top_radius = d[3] if d.size() > 3 else d[1]
		m.height = d[2]
		m.radial_segments = segments
		st.append_from(m,0,Transform3D(Basis(),Vector3(0,d[0],0)))
	var mesh = st.commit()
	cache[key] = mesh
	return mesh

static func mesh_part(w: BakeryWorld, parent: Node3D, mesh: Mesh, pos: Vector3, color: String) -> MeshInstance3D:
	return w.part(parent,mesh,pos,color)

static func strawberry(w: BakeryWorld, parent: Node3D, pos: Vector3, s: float = 1.0, tilt: float = 0.0) -> Node3D:
	var b = Node3D.new()
	b.position = pos
	b.rotation.z = tilt
	b.scale = Vector3.ONE*s
	parent.add_child(b)
	var body = CylinderMesh.new()
	body.top_radius = 0.075
	body.bottom_radius = 0.012
	body.height = 0.13
	body.radial_segments = 16
	w.part(b,body,Vector3(0,0,0),"e2475a")
	w.ball(b,Vector3(0,0.06,0),Vector3(0.15,0.06,0.15),"e2475a")
	for k in range(5):
		var a = k*TAU/5
		var leaf = w.ball(b,Vector3(cos(a)*0.035,0.09,sin(a)*0.035),Vector3(0.07,0.018,0.035),"5fa04a")
		leaf.rotation.y = -a
	return b

static func cream(w: BakeryWorld, parent: Node3D, pos: Vector3, s: float = 1.0, color: String = "fffaf0") -> void:
	# A piped swirl: three shrinking tiers and a peak.
	w.ball(parent,pos+Vector3(0,0.03,0)*s,Vector3(0.2,0.08,0.2)*s,color)
	w.ball(parent,pos+Vector3(0,0.08,0)*s,Vector3(0.15,0.07,0.15)*s,color)
	w.ball(parent,pos+Vector3(0,0.125,0)*s,Vector3(0.09,0.06,0.09)*s,color)
	var tip = CylinderMesh.new()
	tip.top_radius = 0.0
	tip.bottom_radius = 0.03*s
	tip.height = 0.06*s
	w.part(parent,tip,pos+Vector3(0,0.17,0)*s,color)

static func cherry(w: BakeryWorld, parent: Node3D, pos: Vector3) -> void:
	w.ball(parent,pos,Vector3.ONE*0.085,"d42a3c")
	w.ball(parent,pos+Vector3(-0.015,0.015,0.03),Vector3.ONE*0.025,"ff8a96")
	var stem = w.cylinder(parent,pos+Vector3(0.025,0.07,0),0.006,0.1,"6d8a3a")
	stem.rotation.z = -0.35

## A golden Belgian waffle: the pocket floor and the raised grid are two
## merged meshes so the grid reads crisply under the ink outline.
static func waffle(w: BakeryWorld, parent: Node3D, pos: Vector3, tilt: float) -> Node3D:
	var root = Node3D.new()
	root.position = pos
	root.rotation = Vector3(tilt,0.25,0)
	parent.add_child(root)
	var size = 0.56
	var n = 5
	var cell = size/n
	var walls = []
	for i in range(n+1):
		var o = -size*0.5+i*cell
		var thick = 0.05 if i == 0 or i == n else 0.032
		walls.append([Vector3(o,0.055,0),Vector3(thick,0.06,size+0.02)])
		walls.append([Vector3(0,0.055,o),Vector3(size+0.02,0.06,thick)])
	w.part(root,merged_boxes("waffle_grid",walls),Vector3.ZERO,"e7b15e")
	w.box(root,Vector3(0,0.02,0),Vector3(size,0.05,size),"c78738")
	return root


## A torus patch: u around the ring, v around the tube between v0 and v1
## (radians, 0 = outer equator, PI/2 = top). `edge` lets the v1 edge wave
## (glaze drips). Returns one smooth mesh.
static func torus_patch(key: String, R: float, r: float, v0: float, v1: float, flat: float = 0.78, grow: float = 0.0, drips: int = 0, drip_amp: float = 0.0, segs_u: int = 64, segs_v: int = 18) -> ArrayMesh:
	if cache.has(key): return cache[key]
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts = []
	for i in range(segs_u+1):
		var u = TAU*i/segs_u
		var row = []
		for j in range(segs_v+1):
			var k = float(j)/segs_v
			var lo = v0
			var hi = v1
			if drips > 0:
				# The lower edge sags in rounded drips.
				var w = pow(maxf(0.0,sin(u*drips+sin(u*3.0)*1.3)),3.0)
				lo = v0-drip_amp*w
			var v = lerpf(lo,hi,k)
			var rr = r+grow
			var p = Vector3((R+rr*cos(v))*cos(u),rr*sin(v)*flat,(R+rr*cos(v))*sin(u))
			row.append(p)
		pts.append(row)
	for i in range(segs_u):
		for j in range(segs_v):
			var a = pts[i][j]; var b = pts[i+1][j]; var c = pts[i+1][j+1]; var d = pts[i][j+1]
			for q in [a,c,b,a,d,c]: st.add_vertex(q)
	st.index()
	st.generate_normals()
	var m = st.commit()
	cache[key] = m
	return m

## Sprinkles scattered on the glaze: thin capsules lying on the surface,
## merged into one mesh per colour.
static func sprinkles(key: String, R: float, r: float, flat: float, count: int, seed_n: int) -> ArrayMesh:
	if cache.has(key): return cache[key]
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_n
	for n in range(count):
		var u = rng.randf()*TAU
		var v = rng.randf_range(0.7,2.2)
		var rr = r+0.012
		var p = Vector3((R+rr*cos(v))*cos(u),rr*sin(v)*flat+0.004,(R+rr*cos(v))*sin(u))
		var c = CapsuleMesh.new()
		c.radius = 0.008
		c.height = 0.045
		c.radial_segments = 6
		c.rings = 2
		var basis = Basis(Vector3.UP,rng.randf()*TAU)*Basis(Vector3.RIGHT,PI/2)
		st.append_from(c,0,Transform3D(basis,p))
	var m = st.commit()
	cache[key] = m
	return m

static func donut(w: BakeryWorld, root: Node3D, flavor: String) -> void:
	var R = 0.2
	var r = 0.12
	var flat = 0.8
	var d = Node3D.new()
	d.position = Vector3(0,0.065+r*flat,0)
	d.rotation = Vector3(0.12,0.4,0.05)
	root.add_child(d)
	# Fried dough, with the pale band a donut gets where it floats in the oil.
	w.part(d,torus_patch("donut_dough",R,r,-PI,PI,flat),Vector3.ZERO,"cf8a45")
	w.part(d,torus_patch("donut_band",R,r,-0.22,0.22,flat,0.0015,0,0.0,64,4),Vector3.ZERO,"f2d39a")
	match flavor:
		"plain":
			# A thin sugar glaze over the whole top, shiny and slightly see-through.
			var glaze = w.part(d,torus_patch("donut_glaze_thin",R,r,0.3,PI-0.3,flat,0.004,9,0.25),Vector3.ZERO,"e9b071")
			glaze.material_override = gloss(w,"e6ad6c",0.15)
			for k in range(10):
				var u = k*0.63
				w.ball(d,Vector3((R+0.02)*cos(u),r*flat+0.006,(R+0.02)*sin(u)),Vector3(0.02,0.006,0.012),"fff6e6")
		"milk":
			# Condensed milk: a thick white ribbon drizzled back and forth.
			var base_glaze = w.part(d,torus_patch("donut_glaze_milkbase",R,r,0.3,PI-0.3,flat,0.003,9,0.2),Vector3.ZERO,"e3a565")
			base_glaze.material_override = gloss(w,"e3a565",0.2)
			var pts = []
			for i in range(60):
				var t = float(i)/59.0
				var u = t*TAU*1.0
				var v = PI*0.5+0.6*sin(t*TAU*6.0)
				var rr = r+0.012
				pts.append(Vector3((R+rr*cos(v))*cos(u),rr*sin(v)*flat+0.006,(R+rr*cos(v))*sin(u)))
			var ribbon = w.part(d,GuestModels.tube("donut_milk_ribbon",pts,0.009,0.009,8),Vector3.ZERO,"fffaf0")
			ribbon.material_override = gloss(w,"fffaf0",0.3)
		_:
			var icing_col = {"choco":"4a2414","berry":"f48aa8"}.get(flavor,"f48aa8")
			var icing = w.part(d,torus_patch("donut_icing",R,r,0.18,PI-0.18,flat,0.006,7,0.32),Vector3.ZERO,icing_col)
			icing.material_override = gloss(w,icing_col,0.2 if flavor == "choco" else 0.3)
			var cols = ["fffaf0","7ccfaf","f8c85e","8fb6f0"] if flavor == "choco" else ["fffaf0","e2475a","f8c85e"]
			for i in range(cols.size()):
				w.part(d,sprinkles("sprinkle_%s_%d" % [flavor,i],R,r+0.006,flat,14,i*31+(7 if flavor == "choco" else 3)),Vector3.ZERO,cols[i])
			if flavor == "berry":
				for k in range(5):
					var u = k*1.26+0.3
					w.ball(d,Vector3((R+0.03)*cos(u),r*flat+0.012,(R+0.03)*sin(u)),Vector3(0.035,0.016,0.03),"c8203c")

## Thick-cut toast lying flat: a loaf-shaped slab (square base, domed top),
## golden crust round the edge, soft crumb on top cut into four squares.
static func loaf_outline(w: float, d: float, dome: float, n: int = 12) -> PackedVector2Array:
	var out = PackedVector2Array()
	var cr = 0.035
	# Bottom edge (square end of the slice), rounded corners.
	out.append(Vector2(-w*0.5+cr,d*0.5))
	out.append(Vector2(w*0.5-cr,d*0.5))
	out.append(Vector2(w*0.5,d*0.5-cr))
	# Sides up to the dome.
	out.append(Vector2(w*0.5,-d*0.5+dome*0.6))
	# Mushroom top: wider than the sides, a soft arch.
	for i in range(n+1):
		var a = PI*float(i)/n
		out.append(Vector2(cos(a)*(w*0.5+0.025),-d*0.5+dome*0.4-sin(a)*dome))
	out.append(Vector2(-w*0.5,-d*0.5+dome*0.6))
	out.append(Vector2(-w*0.5,d*0.5-cr))
	return out

static func extrude(key: String, outline: PackedVector2Array, y0: float, y1: float) -> ArrayMesh:
	if cache.has(key): return cache[key]
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n = outline.size()
	for i in range(n):
		var a = outline[i]
		var b = outline[(i+1)%n]
		var q = [Vector3(a.x,y0,a.y),Vector3(b.x,y0,b.y),Vector3(b.x,y1,b.y),Vector3(a.x,y1,a.y)]
		for v in [q[0],q[2],q[1],q[0],q[3],q[2]]: st.add_vertex(v)
	var tris = Geometry2D.triangulate_polygon(outline)
	for i in range(0,tris.size(),3):
		var a = outline[tris[i]]; var b = outline[tris[i+1]]; var c = outline[tris[i+2]]
		for v in [Vector3(a.x,y1,a.y),Vector3(c.x,y1,c.y),Vector3(b.x,y1,b.y)]: st.add_vertex(v)
		for v in [Vector3(a.x,y0,a.y),Vector3(b.x,y0,b.y),Vector3(c.x,y0,c.y)]: st.add_vertex(v)
	st.generate_normals()
	var m = st.commit()
	cache[key] = m
	return m

static func inset(outline: PackedVector2Array, by: float) -> PackedVector2Array:
	var res = Geometry2D.offset_polygon(outline,-by,Geometry2D.JOIN_ROUND)
	return res[0] if not res.is_empty() else outline

static func toast(w: BakeryWorld, root: Node3D, flavor: String) -> void:
	var slab = Node3D.new()
	slab.position = Vector3(0,0.065,0)
	slab.rotation.y = 0.35
	root.add_child(slab)
	var outline = loaf_outline(0.46,0.46,0.12)
	var y_top = 0.2
	w.part(slab,extrude("toast_crust",outline,0.0,y_top-0.012),Vector3.ZERO,"cf9a58")
	var crumb_shape = inset(outline,0.028)
	var crumb = w.part(slab,extrude("toast_crumb",crumb_shape,y_top-0.03,y_top),Vector3.ZERO,"f6e2b6")
	# Four squares: two shallow cross cuts.
	var cuts = merged_boxes("toast_cross",[[Vector3(0,y_top+0.001,0),Vector3(0.012,0.006,0.44)],[Vector3(0,y_top+0.001,0),Vector3(0.44,0.006,0.012)]])
	match flavor:
		"choco":
			var spread = w.part(slab,extrude("toast_choco_spread",inset(crumb_shape,0.012),y_top,y_top+0.018),Vector3.ZERO,"4a2416")
			spread.material_override = gloss(w,"4a2416",0.18)
			w.part(slab,cuts,Vector3(0,0.018,0),"2e160c")
			var pts = []
			for i in range(40):
				var t = float(i)/39
				pts.append(Vector3(lerpf(-0.17,0.17,t),y_top+0.03,0.15*sin(t*TAU*2.5)))
			var drizzle = w.part(slab,GuestModels.tube("toast_choco_drizzle",pts,0.009,0.009,6),Vector3.ZERO,"fff3dc")
			drizzle.material_override = gloss(w,"fff3dc",0.3)
			cream(w,slab,Vector3(0.09,y_top+0.02,0.08),0.55)
			for k in range(6): w.box(slab,Vector3(-0.12+k*0.045,y_top+0.03,-0.1+0.03*sin(k*1.7)),Vector3(0.03,0.012,0.018),"6b3a22")
		"crumble":
			# Milk crumble: a golden, bumpy crust baked on top, cut in four.
			w.part(slab,extrude("toast_crumble_base",inset(crumb_shape,0.012),y_top,y_top+0.016),Vector3.ZERO,"f0c464")
			w.part(slab,crumbles("toast_crumbles",0.16,90,5),Vector3(0,y_top+0.016,0),"e9b04a")
			w.part(slab,cuts,Vector3(0,0.03,0),"b4782c")
			var butter = w.box(slab,Vector3(0.05,y_top+0.055,0.04),Vector3(0.075,0.04,0.075),"fff0a8")
			butter.material_override = gloss(w,"fff0a8",0.3)
		"peanut":
			var pb = w.part(slab,extrude("toast_peanut",inset(crumb_shape,0.012),y_top,y_top+0.018),Vector3.ZERO,"c98a45")
			pb.material_override = gloss(w,"c98a45",0.35)
			w.part(slab,cuts,Vector3(0,0.018,0),"8a5a2c")
			w.part(slab,crumbles("toast_peanut_bits",0.15,26,9),Vector3(0,y_top+0.02,0),"e8c27e")
		"matcha":
			var mt = w.part(slab,extrude("toast_matcha",inset(crumb_shape,0.012),y_top,y_top+0.018),Vector3.ZERO,"8fb36a")
			mt.material_override = gloss(w,"8fb36a",0.35)
			w.part(slab,cuts,Vector3(0,0.018,0),"5f8a44")
			w.part(slab,crumbles("toast_redbean",0.13,22,13),Vector3(0,y_top+0.022,0),"6e2f34")
		_:
			var jam = w.part(slab,extrude("toast_jam",inset(crumb_shape,0.014),y_top,y_top+0.014),Vector3.ZERO,"e2475a")
			jam.material_override = gloss(w,"d63650",0.15)
			w.part(slab,cuts,Vector3(0,0.014,0),"a5223a")
			for k in range(4):
				var a = k*PI*0.5+PI*0.25
				strawberry(w,slab,Vector3(cos(a)*0.1,y_top+0.06,sin(a)*0.1),0.85,PI/2)
			cream(w,slab,Vector3(0,y_top+0.015,0),0.7)

## Little crumble lumps over a square, merged into one mesh.
static func crumbles(key: String, half: float, count: int, seed_n: int) -> ArrayMesh:
	if cache.has(key): return cache[key]
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng = RandomNumberGenerator.new()
	rng.seed = seed_n
	for n in range(count):
		var s = SphereMesh.new()
		var r = rng.randf_range(0.012,0.022)
		s.radius = r
		s.height = r*1.4
		s.radial_segments = 8
		s.rings = 4
		st.append_from(s,0,Transform3D(Basis(),Vector3(rng.randf_range(-half,half),r*0.3,rng.randf_range(-half,half))))
	var m = st.commit()
	cache[key] = m
	return m

static func build(w: BakeryWorld, root: Node3D, kind: String, flavor: String) -> void:
	match kind:
		"donut": donut(w,root,flavor)
		"waffle":
			var top = waffle(w,root,Vector3(0,0.09,0),0.0)
			var lid = waffle(w,root,Vector3(0.05,0.2,0.03),0.12)
			lid.rotation.y = 1.0
			var surface = Vector3(0.05,0.3,0.03)
			match flavor:
				"choco":
					# Glossy chocolate sauce in a zigzag, pooling at the edge.
					for k in range(5):
						var bar = w.cylinder(root,surface+Vector3(-0.2+k*0.1,0.0,0),0.018,0.5,"4a2416")
						bar.rotation = Vector3(PI/2,0,0.5 if k%2 == 0 else -0.5)
						bar.material_override = gloss(w,"4a2416")
					var pool = w.ball(root,Vector3(0.22,0.13,0.24),Vector3(0.16,0.04,0.12),"4a2416")
					pool.material_override = gloss(w,"4a2416")
					w.ball(root,surface+Vector3(-0.06,0.05,-0.04),Vector3(0.2,0.15,0.2),"fff3dc")
					for k in range(4): w.box(root,surface+Vector3(-0.1+k*0.06,0.13,-0.04+k*0.02),Vector3(0.05,0.012,0.02),"6b3a22")
				"berry":
					cream(w,root,surface+Vector3(0,0.0,0),1.0)
					for k in range(5):
						var a = k*TAU/5
						strawberry(w,root,surface+Vector3(cos(a)*0.17,0.04,sin(a)*0.17),0.9,0.5*cos(a))
					for k in range(8): w.ball(root,surface+Vector3(sin(k*2.4)*0.21,0.0,cos(k*1.7)*0.21),Vector3.ONE*0.02,"ffffff")
				_:
					# Butter melting under honey.
					w.box(root,surface+Vector3(0,0.03,0),Vector3(0.12,0.07,0.12),"fff0a8")
					var glaze = w.ball(root,surface+Vector3(0,-0.005,0),Vector3(0.5,0.035,0.46),"f3a62c")
					glaze.material_override = gloss(w,"f3a62c",0.55)
					for k in range(3):
						var drip = w.ball(root,Vector3(-0.2+k*0.18,0.16-k*0.02,0.29),Vector3(0.06,0.11,0.05),"f3a62c")
						drip.material_override = gloss(w,"f3a62c",0.55)
					var dipper = w.cylinder(root,Vector3(0.3,0.18,-0.2),0.012,0.3,"c89060")
					dipper.rotation.z = 0.9
		"souffle":
			# A fluted white ramekin, a risen golden crown and powdered sugar.
			var ridges = []
			for k in range(28):
				var a = k*TAU/28
				ridges.append([Vector3(cos(a)*0.24,0.16,sin(a)*0.24),Vector3(0.03,0.26,0.03),-a])
			w.part(root,merged_boxes("ramekin",ridges),Vector3.ZERO,"fbf8f2")
			w.cylinder(root,Vector3(0,0.16,0),0.235,0.26,"fbf8f2")
			var crust = {"matcha":"8fb36a","choco":"5a3322"}.get(flavor,"d9963f")
			w.cylinder(root,Vector3(0,0.34,0),0.25,0.14,crust,0.23)
			w.ball(root,Vector3(0,0.41,0),Vector3(0.46,0.18,0.46),crust)
			w.ball(root,Vector3(0,0.48,0),Vector3(0.3,0.06,0.3),"fffdf8")
			if flavor == "matcha": w.ball(root,Vector3(0.1,0.52,0.06),Vector3(0.1,0.05,0.1),"fff3dc")
			else: cherry(w,root,Vector3(0.06,0.55,0.04))
		"fluffy":
			# Japanese soufflé pancakes: three wobbly, tall stacks.
			for k in range(3):
				var y = 0.12+k*0.13
				var off = Vector3(sin(k*2.1)*0.03,0,cos(k*2.1)*0.02)
				w.cylinder(root,Vector3(0,y,0)+off,0.27,0.13,"f6dfa8",0.255)
				w.ball(root,Vector3(0,y+0.065,0)+off,Vector3(0.5,0.05,0.5),"e2a95a")
			cream(w,root,Vector3(0,0.45,0),0.95)
			for k in range(3): strawberry(w,root,Vector3(cos(k*2.2)*0.13,0.47,sin(k*2.2)*0.13),0.85,0.4)
			var syrup = w.ball(root,Vector3(0.16,0.12,0.2),Vector3(0.16,0.03,0.12),"c0392b")
			syrup.material_override = gloss(w,"c0392b",0.5)
		"mille":
			var crepe = "efc985"
			var fill = {"berry":"fbd3dc","matcha":"cfe2b0","choco":"7a4a32"}.get(flavor,"fff6e6")
			var a = []
			var b = []
			for k in range(7):
				a.append([0.09+k*0.05,0.3,0.02])
				b.append([0.115+k*0.05,0.295,0.03])
			w.part(root,merged_cylinders("mille_crepe",a),Vector3.ZERO,crepe)
			w.part(root,merged_cylinders("mille_fill",b),Vector3.ZERO,fill)
			var top = {"berry":"e2475a","matcha":"7da35a","choco":"3b2014"}.get(flavor,"f3d39a")
			var glaze = w.cylinder(root,Vector3(0,0.45,0),0.305,0.03,top)
			glaze.material_override = gloss(w,top,0.5)
			match flavor:
				"berry":
					for k in range(6): strawberry(w,root,Vector3(cos(k*TAU/6)*0.2,0.5,sin(k*TAU/6)*0.2),0.8,0.0)
					cream(w,root,Vector3(0,0.46,0),0.8)
				"matcha":
					for k in range(5): w.ball(root,Vector3(cos(k*1.3)*0.16,0.48,sin(k*1.3)*0.16),Vector3(0.07,0.05,0.07),"6d3b2c")
					cream(w,root,Vector3(0,0.46,0),0.7)
				_:
					for k in range(6):
						var curl = w.cylinder(root,Vector3(cos(k*1.1)*0.15,0.49,sin(k*1.1)*0.15),0.018,0.09,"5a3322")
						curl.rotation = Vector3(PI/2,k*0.9,0)
					cream(w,root,Vector3(0,0.46,0),0.7)
		"lava":
			w.cylinder(root,Vector3(0,0.19,0),0.24,0.26,"3a1d12",0.21)
			w.ball(root,Vector3(0,0.32,0),Vector3(0.42,0.08,0.42),"4a2618")
			w.ball(root,Vector3(0,0.36,0),Vector3(0.3,0.03,0.3),"fffdf8")
			var lava = w.ball(root,Vector3(0.18,0.09,0.2),Vector3(0.3,0.05,0.24),"5a2a14")
			lava.material_override = gloss(w,"5a2a14",0.3)
			w.ball(root,Vector3(-0.22,0.11,0.16),Vector3(0.18,0.16,0.18),"fff3dc")
			w.ball(root,Vector3(0.05,0.4,0),Vector3.ONE*0.07,"c2304a")
			w.ball(root,Vector3(0.09,0.42,0.03),Vector3(0.06,0.015,0.03),"5fa04a")
		"brownie":
			for k in range(2):
				var piece = Node3D.new()
				piece.position = Vector3(-0.1+k*0.22,0.13+k*0.1,0.04*k)
				piece.rotation = Vector3(0,0.4*k,0.12*k)
				root.add_child(piece)
				w.box(piece,Vector3.ZERO,Vector3(0.3,0.14,0.3),"4a2718")
				w.box(piece,Vector3(0,0.075,0),Vector3(0.28,0.02,0.28),"6b3a22")
				for j in range(3): w.ball(piece,Vector3(-0.08+j*0.08,0.09,0.05*(j-1)),Vector3(0.06,0.03,0.04),"c69a5e")
			w.ball(root,Vector3(0.15,0.42,0.06),Vector3(0.2,0.16,0.2),"fff3dc")
			var sauce = w.ball(root,Vector3(0.15,0.48,0.06),Vector3(0.14,0.04,0.14),"4a2416")
			sauce.material_override = gloss(w,"4a2416")
		"toast": toast(w,root,flavor)
		"bun":
			# A glossy round bun with a sesame dimple; one is torn open.
			var whole = w.ball(root,Vector3(-0.1,0.17,-0.04),Vector3(0.4,0.26,0.38),"c98a45")
			whole.material_override = gloss(w,"c98a45",0.5)
			w.ball(root,Vector3(-0.1,0.3,-0.04),Vector3(0.07,0.025,0.07),"8a5a2c")
			for k in range(5): w.ball(root,Vector3(-0.1+cos(k*1.3)*0.035,0.305,-0.04+sin(k*1.3)*0.035),Vector3(0.02,0.008,0.012),"fff3dc")
			var half = Node3D.new()
			half.position = Vector3(0.17,0.14,0.12)
			half.rotation = Vector3(-0.9,0.4,0)
			root.add_child(half)
			w.ball(half,Vector3.ZERO,Vector3(0.3,0.2,0.28),"c98a45")
			w.cylinder(half,Vector3(0,0.0,0),0.13,0.06,"f6e4c4")
			w.ball(half,Vector3(0,0.03,0),Vector3(0.18,0.06,0.17),"6e2f34")
		"jelly":
			# A wobbly grape jelly turned out of its mould, with grapes and mint.
			var body = w.cylinder(root,Vector3(0,0.2,0),0.25,0.26,"7b4fa8",0.19)
			body.material_override = gloss(w,"7b4fa8",0.15)
			var cap = w.ball(root,Vector3(0,0.33,0),Vector3(0.38,0.12,0.38),"8c5cbc")
			cap.material_override = gloss(w,"8c5cbc",0.15)
			for k in range(3): w.ball(root,Vector3(cos(k*2.1)*0.06,0.4,sin(k*2.1)*0.06),Vector3.ONE*0.08,"5b2f86")
			w.ball(root,Vector3(0.03,0.45,0.0),Vector3(0.1,0.02,0.05),"6fae4f")
			for k in range(4):
				var g = w.ball(root,Vector3(0.3+0.04*(k%2),0.08,-0.05+k*0.06),Vector3.ONE*0.07,"6b3a99")
				g.material_override = gloss(w,"6b3a99",0.2)
		"castella":
			# Honey castella: golden sponge, a dark caramelised top, paper below.
			for k in range(2):
				var piece = Node3D.new()
				piece.position = Vector3(-0.1+k*0.21,0.065,0.03*k)
				piece.rotation.y = 0.15-0.3*k
				root.add_child(piece)
				w.box(piece,Vector3(0,0.012,0),Vector3(0.2,0.024,0.3),"f6ead6")
				w.box(piece,Vector3(0,0.13,0),Vector3(0.18,0.21,0.28),"f6cf5e")
				var top = w.box(piece,Vector3(0,0.245,0),Vector3(0.18,0.025,0.28),"7a3f1c")
				top.material_override = gloss(w,"7a3f1c",0.4)
				w.box(piece,Vector3(0,0.024,0),Vector3(0.18,0.02,0.28),"8a4f22")
		"dorayaki":
			# Two soft pancakes with a thick red bean filling showing at the side.
			var dr = Node3D.new()
			dr.position = Vector3(0,0.07,0)
			dr.rotation = Vector3(0.0,0.3,0.25)
			root.add_child(dr)
			for k in [0,1]:
				var cake = w.cylinder(dr,Vector3(0,0.04+k*0.11,0),0.22,0.07,"b8652c",0.2 if k == 0 else 0.22)
				w.ball(dr,Vector3(0,0.08+k*0.07,0),Vector3(0.44,0.06,0.44),"c97a3a")
			w.ball(dr,Vector3(0,0.1,0),Vector3(0.43,0.07,0.43),"5c2328")
			for k in range(8): w.ball(dr,Vector3(cos(k*0.8)*0.2,0.1,sin(k*0.8)*0.2),Vector3.ONE*0.03,"6e2f34")
		"eggtart":
			# Portuguese egg tart: flaky fluted shell, glossy custard with
			# caramelised spots.
			var ridges = []
			for k in range(20):
				var ang = k*TAU/20
				ridges.append([Vector3(cos(ang)*0.2,0.11,sin(ang)*0.2),Vector3(0.05,0.1,0.04),-ang])
			w.part(root,merged_boxes("tart_flutes",ridges),Vector3.ZERO,"e4a85a")
			w.cylinder(root,Vector3(0,0.11,0),0.2,0.1,"e4a85a",0.22)
			var custard = w.cylinder(root,Vector3(0,0.16,0),0.18,0.03,"f9d65c")
			custard.material_override = gloss(w,"f9d65c",0.25)
			w.ball(root,Vector3(0,0.17,0),Vector3(0.34,0.05,0.34),"f9d65c")
			for k in range(6): w.ball(root,Vector3(cos(k*1.1)*0.09,0.19,sin(k*1.1)*0.09),Vector3(0.06,0.015,0.05),"8a4a1c")
		"drink_float":
			# A footed Showa soda glass: soda, ice, a scoop and a cherry.
			w.cylinder(root,Vector3(0,0.02,0),0.16,0.03,"e8f4f8")
			w.cylinder(root,Vector3(0,0.1,0),0.03,0.14,"e8f4f8")
			var soda = {"blue":"3d9be0","melon":"5fcf5a","coffee":"5a3626"}.get(flavor,"3d9be0")
			var liquid = w.cylinder(root,Vector3(0,0.36,0),0.19,0.4,soda,0.13)
			liquid.material_override = gloss(w,soda,0.25)
			w.cylinder(root,Vector3(0,0.175,0),0.135,0.03,"e8f4f8")
			var rim = w.ring(root,Vector3(0,0.565,0),0.19,"eef8fb")
			rim.mesh.inner_radius = 0.175
			rim.mesh.outer_radius = 0.2
			# Bubbles rising in the soda.
			if flavor != "coffee":
				for k in range(5): w.ball(root,Vector3(cos(k*2.3)*0.12,0.25+k*0.06,sin(k*2.3)*0.12+0.06),Vector3.ONE*0.035,"ffffff")
			for k in range(3):
				var ice = w.box(root,Vector3(0.06*(k-1),0.5,0.04*(k%2)),Vector3(0.08,0.08,0.08),"eaf6fb")
				ice.rotation = Vector3(0.3*k,0.5*k,0.2)
			w.ball(root,Vector3(0,0.6,0),Vector3(0.28,0.2,0.28),"fff6e6")
			if flavor == "coffee": cream(w,root,Vector3(0,0.66,0),0.6)
			else: cherry(w,root,Vector3(0.07,0.71,0.03))
			var straw = w.cylinder(root,Vector3(-0.08,0.7,0),0.016,0.42,"f590a0" if flavor != "melon" else "ff8a96")
			straw.rotation.z = 0.25
			var spoon = w.cylinder(root,Vector3(0.12,0.68,-0.06),0.01,0.4,"d9dde0")
			spoon.rotation.z = -0.3
		"drink_foam":
			var tea = {"matcha":"7fae5a"}.get(flavor,"b4602a")
			var body = w.cylinder(root,Vector3(0,0.24,0),0.165,0.42,tea,0.14)
			body.material_override = gloss(w,tea,0.3)
			w.cylinder(root,Vector3(0,0.5,0),0.168,0.12,"fff4e2",0.166)
			w.ball(root,Vector3(0,0.56,0),Vector3(0.32,0.05,0.32),"fff4e2")
			var rim2 = w.ring(root,Vector3(0,0.57,0),0.17,"eef8fb")
			rim2.mesh.inner_radius = 0.16
			rim2.mesh.outer_radius = 0.18
			w.ball(root,Vector3(0,0.59,0),Vector3(0.1,0.015,0.1),"8a5a3c" if flavor != "matcha" else "6f9a4a")
			var straw = w.cylinder(root,Vector3(-0.06,0.66,0),0.018,0.34,"f590a0")
			straw.rotation.z = 0.22
		"drink_vienna":
			w.cylinder(root,Vector3(0,0.025,0),0.32,0.05,"fff2dc")
			w.cylinder(root,Vector3(0,0.21,0),0.19,0.32,"fff8ee",0.22)
			var handle = w.ring(root,Vector3(0.24,0.21,0),0.08,"fff8ee")
			handle.rotation.x = PI/2
			w.cylinder(root,Vector3(0,0.37,0),0.2,0.02,"5a3322")
			cream(w,root,Vector3(0,0.37,0),1.0)
			for k in range(6): w.box(root,Vector3(cos(k)*0.06,0.52-k*0.01,sin(k)*0.06),Vector3(0.025,0.01,0.012),"5a3322")

static func gloss(w: BakeryWorld, hex: String, roughness: float = 0.35) -> Material:
	var key = "gloss_"+hex+str(roughness)
	if cache.has(key): return cache[key]
	var base = StandardMaterial3D.new()
	base.albedo_color = Color(hex)
	base.roughness = roughness
	base.metallic_specular = 0.5
	var m = w.story_material(base)
	cache[key] = m
	return m
