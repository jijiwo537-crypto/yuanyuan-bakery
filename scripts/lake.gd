class_name Lake
extends Node3D
## A wide, calm lake on the east side of the shop: still water that ripples
## gently, a ring of shore stones, reeds and lily pads, a wooden dock, a pair
## of ducks drifting about, and a bench on the bank facing the water.

const CENTER = Vector3(16.0,0,-2.5)
const WATER_Y = 0.05
var world: BakeryWorld
var water_mat: ShaderMaterial
var ducks: Array = []
var t = 0.0

func radius_at(a: float) -> float:
	return 6.2+0.9*sin(a*2.0+0.6)+0.6*sin(a*3.0+2.1)+0.35*sin(a*5.0)

func shore(a: float, inset: float = 0.0) -> Vector3:
	var r = radius_at(a)-inset
	return CENTER+Vector3(cos(a)*r*0.85,0,sin(a)*r*1.15)

func build(w: BakeryWorld) -> void:
	world = w
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg = 72
	var rings = 6
	for i in range(seg):
		var a0 = TAU*i/seg
		var a1 = TAU*(i+1)/seg
		for r in range(rings):
			var k0 = float(r)/rings
			var k1 = float(r+1)/rings
			var p00 = CENTER.lerp(shore(a0),k0); var p01 = CENTER.lerp(shore(a1),k0)
			var p10 = CENTER.lerp(shore(a0),k1); var p11 = CENTER.lerp(shore(a1),k1)
			for v in [[p00,k0],[p10,k1],[p11,k1],[p00,k0],[p11,k1],[p01,k0]]:
				var pos: Vector3 = v[0]
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(0.5+0.5*v[1],pos.x*0.6+pos.z*0.25))
				st.add_vertex(pos+Vector3(0,WATER_Y,0))
	var lake = MeshInstance3D.new()
	lake.mesh = st.commit()
	water_mat = ShaderMaterial.new()
	water_mat.shader = preload("res://shaders/water.gdshader")
	water_mat.set_shader_parameter("speed",0.05)
	water_mat.set_shader_parameter("deep",Color("1d5568"))
	water_mat.set_shader_parameter("shallow",Color("5f9f96"))
	lake.material_override = water_mat
	lake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lake)
	var rng = RandomNumberGenerator.new()
	rng.seed = 33
	# Shore stones.
	var a = 0.0
	while a < TAU:
		var s = rng.randf_range(0.2,0.5)
		var p = shore(a,rng.randf_range(-0.1,0.2))+Vector3(0,WATER_Y,0)
		var stone = world.ball(self,p,Vector3(s,s*rng.randf_range(0.35,0.55),s*rng.randf_range(0.8,1.2)),["a9a397","bdb6a8","978f84","c7c0b1"][rng.randi()%4])
		stone.rotation.y = rng.randf()*TAU
		a += rng.randf_range(0.05,0.11)
	# Reeds in clumps, mostly on the far side.
	for c in range(14):
		var ca = rng.randf_range(-0.6,4.2)
		var base = shore(ca,-0.25)
		for k in range(rng.randi_range(5,9)):
			var h = rng.randf_range(0.6,1.2)
			var reed = world.cylinder(self,base+Vector3(rng.randf_range(-0.3,0.3),h*0.5,rng.randf_range(-0.3,0.3)),0.014,h,"7f9f52",0.006)
			reed.rotation = Vector3(rng.randf_range(-0.15,0.15),0,rng.randf_range(-0.15,0.15))
			reed.set_meta("sway",rng.randf()*TAU)
			if rng.randf() < 0.4: world.cylinder(reed,Vector3(0,h*0.42,0),0.035,0.16,"7a4a2c")
	# Lily pads with a few flowers.
	for i in range(20):
		var la = rng.randf()*TAU
		var p = CENTER.lerp(shore(la),rng.randf_range(0.45,0.88))+Vector3(0,WATER_Y+0.012,0)
		var pad = world.cylinder(self,p,rng.randf_range(0.16,0.3),0.012,"6f9c4c")
		pad.rotation.y = rng.randf()*TAU
		if rng.randf() < 0.4:
			for k in range(6):
				var fa = k*TAU/6
				world.ball(pad,Vector3(cos(fa)*0.06,0.035,sin(fa)*0.06),Vector3(0.07,0.035,0.045),"fbd3dd")
			world.ball(pad,Vector3(0,0.05,0),Vector3.ONE*0.04,"f8c85e")
	# Wooden dock reaching into the water from the near bank.
	var dock_start = shore(PI,-0.3)
	var dock = Node3D.new()
	dock.position = dock_start
	add_child(dock)
	for i in range(9):
		world.box(dock,Vector3(0.3+i*0.32,0.22,0),Vector3(0.28,0.06,1.0),"b98a5e" if i%2 == 0 else "a87a50")
	for x in [0.2,1.4,2.7]:
		for z in [-0.48,0.48]:
			world.cylinder(dock,Vector3(x,0.1,z),0.05,0.4,"7d5638")
	# A bench on the bank, looking out over the lake.
	var bench = Node3D.new()
	bench.position = shore(PI+0.55,-1.1)
	add_child(bench)
	bench.look_at_from_position(bench.position,CENTER,Vector3.UP)
	bench.rotate_y(PI)
	for i in range(4): world.box(bench,Vector3(0,0.48,-0.12+i*0.11),Vector3(1.6,0.05,0.09),"b98a5e")
	for i in range(3): world.box(bench,Vector3(0,0.72+i*0.12,0.26),Vector3(1.6,0.08,0.04),"b98a5e")
	for x in [-0.7,0.7]:
		world.box(bench,Vector3(x,0.24,0.05),Vector3(0.07,0.48,0.5),"3b4a44")
		world.box(bench,Vector3(x,0.62,0.27),Vector3(0.07,0.36,0.05),"3b4a44")
	# Two ducks paddling slow circles.
	for i in range(2):
		var duck = Node3D.new()
		add_child(duck)
		world.ball(duck,Vector3(0,0.12,0),Vector3(0.36,0.24,0.5),"fbf6ea")
		world.ball(duck,Vector3(0,0.32,0.18),Vector3(0.2,0.2,0.2),"fbf6ea" if i == 0 else "6f8f6a")
		var beak = world.ball(duck,Vector3(0,0.3,0.31),Vector3(0.08,0.04,0.12),"f0a43a")
		for side in [-1,1]: world.ball(duck,Vector3(0.07*side,0.36,0.25),Vector3.ONE*0.03,"1f1714")
		ducks.append({"node":duck,"phase":i*PI+0.4,"r":2.6+i*1.2})

func set_light(sky_col: Color, night: float) -> void:
	water_mat.set_shader_parameter("sky",sky_col)
	water_mat.set_shader_parameter("night",night)

func _process(delta: float) -> void:
	t += delta
	for d in ducks:
		d.phase += delta*0.08
		var p = CENTER+Vector3(cos(d.phase)*d.r*0.85,WATER_Y,sin(d.phase)*d.r*1.1)
		var ahead = CENTER+Vector3(cos(d.phase+0.05)*d.r*0.85,WATER_Y,sin(d.phase+0.05)*d.r*1.1)
		d.node.position = p+Vector3(0,sin(t*2.0+d.r)*0.015,0)
		d.node.look_at(ahead,Vector3.UP)
		d.node.rotate_y(PI)
	for child in get_children():
		if child.has_meta("sway"): child.rotation.z = sin(t*1.2+float(child.get_meta("sway")))*0.07
