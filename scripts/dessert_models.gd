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

static func build(w: BakeryWorld, root: Node3D, kind: String, flavor: String) -> void:
	match kind:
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
		"toast":
			# Thick-cut milk toast with a domed top crust.
			w.box(root,Vector3(0,0.17,0),Vector3(0.5,0.22,0.46),"c98a45")
			w.box(root,Vector3(0,0.175,0),Vector3(0.46,0.215,0.47),"f7e2b5")
			var dome = w.cylinder(root,Vector3(0,0.17,-0.06),0.25,0.47,"c98a45")
			dome.rotation.x = PI/2
			dome.scale = Vector3(1,1,0.55)
			var top_y = 0.29
			match flavor:
				"choco":
					var spread = w.box(root,Vector3(0,top_y,0),Vector3(0.44,0.03,0.42),"4a2416")
					spread.material_override = gloss(w,"4a2416")
					for k in range(4):
						var line = w.box(root,Vector3(-0.15+k*0.1,top_y+0.025,0),Vector3(0.015,0.015,0.4),"fff3dc")
						line.rotation.y = 0.5
					w.ball(root,Vector3(0.1,top_y+0.06,0.08),Vector3(0.14,0.1,0.14),"fff3dc")
				"crumble":
					# Milk crumble baked golden, cut into a crosshatch.
					w.box(root,Vector3(0,top_y,0),Vector3(0.44,0.04,0.42),"f2c66d")
					var cuts = []
					for k in range(4):
						cuts.append([Vector3(-0.15+k*0.1,0,0),Vector3(0.016,0.02,0.42)])
						cuts.append([Vector3(0,0,-0.15+k*0.1),Vector3(0.44,0.02,0.016)])
					w.part(root,merged_boxes("toast_cuts",cuts),Vector3(0,top_y+0.016,0),"d89a3c")
					w.box(root,Vector3(0.02,top_y+0.05,0),Vector3(0.1,0.05,0.1),"fff0a8")
				_:
					var jam = w.box(root,Vector3(0,top_y,0),Vector3(0.44,0.03,0.42),"e2475a")
					jam.material_override = gloss(w,"e2475a",0.5)
					for k in range(4): strawberry(w,root,Vector3(-0.13+k*0.09,top_y+0.07,0.08*sin(k*2.0)),0.85,PI/2)
					cream(w,root,Vector3(0.04,top_y+0.02,-0.1),0.7)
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
