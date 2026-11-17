class_name River
extends Node3D
## A small stream winding down the lawn west of the shop: flowing water,
## stones along the banks, reeds and cattails, lily pads, petals floating
## downstream, and a little arched bridge where the path meets the door.

const COURSE = [Vector3(-22,0,-13.5),Vector3(-16.5,0,-9.2),Vector3(-12.8,0,-5.4),Vector3(-11.5,0,-2.2),Vector3(-11.0,0,1.0),Vector3(-11.3,0,3.0),Vector3(-12.6,0,7.0),Vector3(-16,0,12.0),Vector3(-20,0,16)]
const WATER_Y = 0.06
var curve: Curve3D
var water_mat: ShaderMaterial
var floaters: Array = []
var world: BakeryWorld
var length = 1.0

func width_at(k: float) -> float:
	return 1.45+0.4*sin(k*9.0)+0.2*sin(k*23.0)

func build(w: BakeryWorld) -> void:
	world = w
	curve = Curve3D.new()
	for i in range(COURSE.size()):
		var p: Vector3 = COURSE[i]
		var prev: Vector3 = COURSE[maxi(i-1,0)]
		var next: Vector3 = COURSE[mini(i+1,COURSE.size()-1)]
		var tan = (next-prev)*0.25
		curve.add_point(p,-tan,tan)
	curve.bake_interval = 0.25
	length = curve.get_baked_length()
	build_water()
	build_banks()
	build_lilies()
	build_bridge()
	world.batch_static_meshes(self)
	for i in range(10): floaters.append(make_floater(randf()))

func frame_at(offset: float) -> Array:
	var p = curve.sample_baked(offset)
	var ahead = curve.sample_baked(minf(length,offset+0.3))
	var dir = (ahead-p)
	if dir.length() < 0.001: dir = Vector3(0,0,1)
	dir = dir.normalized()
	var side = Vector3(-dir.z,0,dir.x)
	return [p,dir,side]

func build_water() -> void:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps = int(length/0.35)
	var rows = []
	for i in range(steps+1):
		var off = length*i/steps
		var f = frame_at(off)
		var w = width_at(off/length)
		rows.append([f[0]-f[2]*w*0.5+Vector3(0,WATER_Y,0),f[0]+f[2]*w*0.5+Vector3(0,WATER_Y,0),off])
	var cols = 6
	for i in range(steps):
		var a = rows[i]; var b = rows[i+1]
		for c in range(cols):
			var u0 = float(c)/cols; var u1 = float(c+1)/cols
			var a0 = a[0].lerp(a[1],u0); var a1 = a[0].lerp(a[1],u1)
			var b0 = b[0].lerp(b[1],u0); var b1 = b[0].lerp(b[1],u1)
			for v in [[a0,u0,a[2]],[a1,u1,a[2]],[b1,u1,b[2]],[a0,u0,a[2]],[b1,u1,b[2]],[b0,u0,b[2]]]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(v[1],v[2]))
				st.add_vertex(v[0])
	var bed = SurfaceTool.new()
	bed.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(steps):
		var a = rows[i]; var b = rows[i+1]
		var lift = Vector3(0,-0.04,0)
		for v in [a[0],a[1],b[1],a[0],b[1],b[0]]:
			bed.set_normal(Vector3.UP)
			bed.add_vertex(v+lift)
	var bed_inst = MeshInstance3D.new()
	bed_inst.mesh = bed.commit()
	bed_inst.material_override = world.story_material(world.material("8c7a5a"))
	add_child(bed_inst)
	var inst = MeshInstance3D.new()
	inst.mesh = st.commit()
	water_mat = ShaderMaterial.new()
	water_mat.shader = preload("res://shaders/river_water.gdshader")
	inst.material_override = water_mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)

func build_banks() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 21
	var stones = MultiMesh.new()
	stones.transform_format = MultiMesh.TRANSFORM_3D
	stones.use_colors = true
	var rock = SphereMesh.new()
	rock.radius = 0.5
	rock.height = 1.0
	rock.radial_segments = 10
	rock.rings = 6
	stones.mesh = rock
	var xforms = []
	var off = 0.0
	while off < length:
		var f = frame_at(off)
		var w = width_at(off/length)
		for side in [-1.0,1.0]:
			var s = rng.randf_range(0.18,0.42)
			var p = f[0]+f[2]*side*(w*0.5+rng.randf_range(-0.05,0.15))+Vector3(0,WATER_Y+s*0.05,0)
			var b = Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(s,s*rng.randf_range(0.35,0.6),s*rng.randf_range(0.8,1.2)))
			xforms.append([Transform3D(b,p),Color.from_hsv(rng.randf_range(0.07,0.12),rng.randf_range(0.08,0.2),rng.randf_range(0.62,0.82))])
		if rng.randf() < 0.18:
			var s2 = rng.randf_range(0.2,0.32)
			var mid = f[0]+f[2]*rng.randf_range(-0.3,0.3)*w+Vector3(0,WATER_Y,0)
			xforms.append([Transform3D(Basis.IDENTITY.scaled(Vector3(s2,s2*0.5,s2)),mid),Color("8d8a80")])
		off += rng.randf_range(0.28,0.45)
	stones.instance_count = xforms.size()
	for i in range(xforms.size()):
		stones.set_instance_transform(i,xforms[i][0])
		stones.set_instance_color(i,xforms[i][1])
	var si = MultiMeshInstance3D.new()
	si.multimesh = stones
	var sm = ShaderMaterial.new()
	sm.shader = preload("res://shaders/storybook.gdshader")
	sm.set_shader_parameter("pigment",Color.WHITE)
	sm.set_shader_parameter("painted_vertices",true)
	si.material_override = sm
	add_child(si)
	# Reeds and cattails in clumps along the outer bends.
	for c in range(16):
		var offc = rng.randf()*length
		var f = frame_at(offc)
		var side = -1.0 if rng.randf() < 0.5 else 1.0
		var base = f[0]+f[2]*side*(width_at(offc/length)*0.5+0.25)
		for k in range(rng.randi_range(4,8)):
			var p = base+Vector3(rng.randf_range(-0.25,0.25),0,rng.randf_range(-0.25,0.25))
			var h = rng.randf_range(0.5,1.0)
			var reed = world.cylinder(self,p+Vector3(0,h*0.5,0),0.012,h,"7f9f52",0.006)
			reed.rotation = Vector3(rng.randf_range(-0.15,0.15),0,rng.randf_range(-0.15,0.15))
			reed.set_meta("sway",rng.randf()*TAU)
			if rng.randf() < 0.4:
				world.cylinder(reed,Vector3(0,h*0.42,0),0.03,0.14,"7a4a2c")

func build_lilies() -> void:
	var rng = RandomNumberGenerator.new()
	rng.seed = 5
	for i in range(12):
		var off = rng.randf_range(0.1,0.9)*length
		var f = frame_at(off)
		var p = f[0]+f[2]*rng.randf_range(-0.35,0.35)*width_at(off/length)+Vector3(0,WATER_Y+0.012,0)
		var pad = world.cylinder(self,p,rng.randf_range(0.13,0.22),0.01,"6f9c4c")
		pad.rotation.y = rng.randf()*TAU
		if rng.randf() < 0.45:
			for k in range(5):
				var a = k*TAU/5
				world.ball(pad,Vector3(cos(a)*0.05,0.03,sin(a)*0.05),Vector3(0.06,0.03,0.04),"fbd3dd")
			world.ball(pad,Vector3(0,0.04,0),Vector3.ONE*0.035,"f8c85e")

## Arched wooden footbridge where the path to the door crosses the stream.
func build_bridge() -> void:
	var off = curve.get_closest_offset(Vector3(-11.3,0,3.0))
	var f = frame_at(off)
	var root = Node3D.new()
	root.position = f[0]
	root.look_at_from_position(f[0],f[0]+f[2],Vector3.UP)
	add_child(root)
	var span = width_at(off/length)+1.2
	var planks = 11
	for i in range(planks):
		var k = float(i)/(planks-1)
		var z = lerpf(-span*0.5,span*0.5,k)
		var y = WATER_Y+0.12+sin(k*PI)*0.32
		var plank = world.box(root,Vector3(0,y,z),Vector3(1.1,0.06,span/planks*0.92),"b98a5e" if i%2 == 0 else "a87a50")
		plank.rotation.x = -cos(k*PI)*0.55*(0.32*PI/span)
	for side in [-1,1]:
		for i in range(5):
			var k = float(i)/4.0
			var z = lerpf(-span*0.5,span*0.5,k)
			var y = WATER_Y+0.12+sin(k*PI)*0.32
			world.cylinder(root,Vector3(0.5*side,y+0.25,z),0.03,0.5,"8a6040")
		for i in range(4):
			var k0 = float(i)/4.0; var k1 = float(i+1)/4.0
			var z0 = lerpf(-span*0.5,span*0.5,k0); var z1 = lerpf(-span*0.5,span*0.5,k1)
			var y0 = WATER_Y+0.12+sin(k0*PI)*0.32+0.48; var y1 = WATER_Y+0.12+sin(k1*PI)*0.32+0.48
			var rail = world.box(root,Vector3(0.5*side,(y0+y1)*0.5,(z0+z1)*0.5),Vector3(0.05,0.05,Vector2(z1-z0,y1-y0).length()+0.04),"9a6c46")
			rail.rotation.x = -atan2(y1-y0,z1-z0)

func make_floater(start: float) -> Dictionary:
	var node = Node3D.new()
	add_child(node)
	var leaf = world.ball(node,Vector3.ZERO,Vector3(0.12,0.015,0.07),["ffc4d6","f7b0c4","b8c95a","e3b453"].pick_random())
	leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"node":node,"off":start*length,"lane":randf_range(-0.3,0.3),"spin":randf_range(-1,1)}

func _process(delta: float) -> void:
	var t = Time.get_ticks_msec()/1000.0
	for fl in floaters:
		fl.off += delta*0.45*(0.8+0.4*absf(fl.lane))
		if fl.off >= length: fl.off = 0.0; fl.lane = randf_range(-0.3,0.3)
		var f = frame_at(fl.off)
		fl.node.position = f[0]+f[2]*fl.lane*width_at(fl.off/length)+Vector3(0,WATER_Y+0.02+sin(t*2.0+fl.off)*0.01,0)
		fl.node.rotation.y += delta*fl.spin
	for child in get_children():
		if child.has_meta("sway"): child.rotation.z = sin(t*1.3+float(child.get_meta("sway")))*0.08

func set_light(sky_col: Color, night: float) -> void:
	water_mat.set_shader_parameter("sky",sky_col)
	water_mat.set_shader_parameter("night",night)
