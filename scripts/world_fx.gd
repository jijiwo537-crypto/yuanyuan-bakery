class_name WorldFX
extends Node3D
## Pooled 3D sprites (one MultiMesh, one draw call): footstep dust, sparkles,
## hearts, and the white destination ring.

const MAX = 384
enum {PUFF, SPARKLE, HEART, PETAL, LEAF, SNOW, RAIN, MOTE}
var mm: MultiMesh
var parts: Array = []
var ring: MeshInstance3D
var ring_mat: ShaderMaterial
var ring_age = 0.0
var ring_alive = 0.0
var ring_hold = false
var reduced = false

func _ready() -> void:
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var quad = QuadMesh.new()
	quad.size = Vector2(1,1)
	mm.mesh = quad
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	var inst = MultiMeshInstance3D.new()
	inst.multimesh = mm
	var m = ShaderMaterial.new()
	m.shader = preload("res://shaders/fx_sprite.gdshader")
	m.render_priority = 2
	inst.material_override = m
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.custom_aabb = AABB(Vector3(-40,-5,-40),Vector3(80,30,80))
	add_child(inst)
	ring = MeshInstance3D.new()
	var plane = PlaneMesh.new()
	plane.size = Vector2(1.4,1.4)
	ring.mesh = plane
	ring_mat = ShaderMaterial.new()
	ring_mat.shader = preload("res://shaders/fx_ring.gdshader")
	ring_mat.render_priority = 1
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.visible = false
	add_child(ring)

func spawn(kind: int, pos: Vector3, vel: Vector3, life: float, size: float, color: Color, grav: float = 0.0, grow: float = 0.0, spin: float = 0.0) -> void:
	if parts.size() >= MAX: parts.pop_front()
	parts.append({"k":kind,"p":pos,"v":vel,"life":life,"max":life,"s":size,"c":color,"g":grav,"grow":grow,"rot":randf()*TAU,"spin":spin})

func footstep(pos: Vector3) -> void:
	# A small soft contact cloud and one glint, all in the pooled draw call.
	var count = 1 if reduced else 3
	for i in range(count):
		var angle = randf()*TAU
		var radius = randf_range(0.025,0.09)
		var drift = Vector3(cos(angle),0,sin(angle))
		spawn(PUFF,pos+drift*radius+Vector3.UP*0.035,drift*0.11+Vector3.UP*0.10,0.40,randf_range(0.08,0.13),Color(0.94,0.82,0.69,0.42),0.0,0.22)
	if not reduced:
		spawn(SPARKLE,pos+Vector3(randf_range(-0.08,0.08),0.08,randf_range(-0.08,0.08)),Vector3.UP*0.28,0.33,0.08,Color(1.0,0.91,0.72,0.56),0.0,-0.07)

func dust(pos: Vector3, amount: int = 4) -> void:
	if reduced: amount = 1
	for i in range(amount):
		var a = randf()*TAU
		spawn(PUFF,pos+Vector3(cos(a)*0.1,0.06,sin(a)*0.1),Vector3(cos(a)*0.35,0.25+randf()*0.2,sin(a)*0.35),randf_range(0.45,0.7),randf_range(0.14,0.22),Color(0.98,0.93,0.84,0.65),0.0,0.35)

func sparkle(pos: Vector3, amount: int = 10, color: Color = Color(1,0.9,0.55)) -> void:
	for i in range(amount):
		var dir = Vector3(randf_range(-1,1),randf_range(0.3,1.4),randf_range(-1,1)).normalized()
		spawn(SPARKLE,pos,dir*randf_range(1.0,2.6),randf_range(0.5,0.9),randf_range(0.14,0.26),color,-3.0,-0.1,randf_range(-4,4))

func hearts(pos: Vector3, amount: int = 5, big: float = 1.0) -> void:
	for i in range(amount):
		spawn(HEART,pos+Vector3(randf_range(-0.3,0.3),0,randf_range(-0.2,0.2)),Vector3(randf_range(-0.3,0.3),randf_range(0.9,1.5),0),randf_range(1.0,1.5),randf_range(0.2,0.32)*big,Color("ff6f8e"),0.0,0.05,randf_range(-1,1))

func burst(pos: Vector3, color: Color, amount: int = 18) -> void:
	sparkle(pos,amount,color)
	for i in range(int(amount/3)):
		var a = randf()*TAU
		spawn(PUFF,pos,Vector3(cos(a),0.4,sin(a))*1.4,0.5,0.3,Color(1,1,1,0.5),0.0,0.8)

func mark_destination(pos: Vector3) -> void:
	ring.position = pos+Vector3(0,0.03,0)
	ring.visible = true
	ring_age = 0.0
	ring_alive = 1.0
	ring_hold = true
	for i in range(6):
		var a = TAU*i/6.0
		spawn(SPARKLE,pos+Vector3(cos(a)*0.45,0.1,sin(a)*0.45),Vector3(cos(a)*0.4,1.2,sin(a)*0.4),0.6,0.16,Color(1,1,1),-1.5,-0.1,3)

func clear_destination() -> void:
	ring_hold = false

func _process(delta: float) -> void:
	ring_age += delta
	if not ring_hold: ring_alive = maxf(0,ring_alive-delta*3.0)
	ring.visible = ring_alive > 0.01
	if ring.visible:
		ring_mat.set_shader_parameter("age",ring_age)
		ring_mat.set_shader_parameter("alive",ring_alive)
	var n = 0
	var keep: Array = []
	for p in parts:
		p.life -= delta
		if p.life <= 0: continue
		p.v.y += p.g*delta
		p.p += p.v*delta
		p.v *= 1.0-delta*1.5
		p.rot += p.spin*delta
		keep.append(p)
		var k = p.life/p.max
		var size = p.s*(1.0+p.grow*(1.0-k))
		var c: Color = p.c
		c.a *= minf(1.0,k*2.5)
		mm.set_instance_transform(n,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*size),p.p))
		mm.set_instance_color(n,c)
		mm.set_instance_custom_data(n,Color(p.k,p.rot,0,0))
		n += 1
	parts = keep
	mm.visible_instance_count = n
