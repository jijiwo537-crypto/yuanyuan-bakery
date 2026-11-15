class_name Ambience
extends Node3D
## Evening atmosphere: no big lamps, just many small warm lights.
## Every table gets a candle jar with a flickering flame and a soft light,
## and strings of fairy bulbs swag along the walls and the counter.

var level = 0.0
var target = 0.0
var candles: Array = []
var bulb_mat: ShaderMaterial
var halos: MultiMesh
var halo_points: Array = []
var t = 0.0

func build(world: BakeryWorld) -> void:
	for table in world.tables:
		var jar = Node3D.new()
		jar.position = table+Vector3(0.24,0.68,0.16)
		add_child(jar)
		var glass = world.cylinder(jar,Vector3(0,0.05,0),0.055,0.1,"f3b46a")
		var gm = StandardMaterial3D.new()
		gm.albedo_color = Color(1.0,0.78,0.5,0.55)
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.emission_enabled = true
		gm.emission = Color(1.0,0.6,0.3)
		gm.emission_energy_multiplier = 0.0
		glass.material_override = gm
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var flame = MeshInstance3D.new()
		var fs = SphereMesh.new()
		fs.radius = 0.022
		fs.height = 0.07
		flame.mesh = fs
		flame.position = Vector3(0,0.11,0)
		var fm = StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.albedo_color = Color(1.0,0.85,0.5)
		flame.material_override = fm
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jar.add_child(flame)
		var light = OmniLight3D.new()
		light.position = Vector3(0,0.22,0)
		light.light_color = Color("ffb46b")
		light.omni_range = 2.6
		light.omni_attenuation = 1.4
		light.light_energy = 0.0
		light.shadow_enabled = false
		jar.add_child(light)
		candles.append({"jar":jar,"glass":gm,"flame":flame,"fmat":fm,"light":light,"seed":randf()*10.0})
	build_strings()

## Catenary swags between anchor points, sampled into bulbs.
func build_strings() -> void:
	var strands = [
		[Vector3(-6.6,3.05,-5.2),Vector3(6.4,3.05,-5.2),5,0.35],
		[Vector3(-6.85,2.95,-5.0),Vector3(-6.85,2.95,5.6),5,0.3],
		[Vector3(-3.9,1.42,0.12),Vector3(4.1,1.42,0.12),6,0.08],
	]
	var points: Array = []
	for s in strands:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var swags: int = s[2]
		var sag: float = s[3]
		var per = 11
		for w in range(swags):
			for i in range(per):
				var k = float(i)/per
				var p = a.lerp(b,(w+k)/swags)
				p.y -= sin(k*PI)*sag
				points.append(p)
	var mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var bulb = SphereMesh.new()
	bulb.radius = 0.035
	bulb.height = 0.08
	bulb.radial_segments = 8
	bulb.rings = 4
	mm.mesh = bulb
	mm.instance_count = points.size()
	for i in range(points.size()):
		mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,points[i]))
		mm.set_instance_custom_data(i,Color(randf(),0,0,0))
	var inst = MultiMeshInstance3D.new()
	inst.multimesh = mm
	bulb_mat = ShaderMaterial.new()
	bulb_mat.shader = preload("res://shaders/fairy_bulb.gdshader")
	inst.material_override = bulb_mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	# Soft halos around the bulbs (camera-facing glow sprites).
	halos = MultiMesh.new()
	halos.transform_format = MultiMesh.TRANSFORM_3D
	halos.use_colors = true
	halos.use_custom_data = true
	var q = QuadMesh.new()
	halos.mesh = q
	halos.instance_count = points.size()
	for i in range(points.size()):
		halos.set_instance_transform(i,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*0.42),points[i]))
		halos.set_instance_custom_data(i,Color(WorldFX.MOTE,0,0,0))
		halos.set_instance_color(i,Color(1,0.75,0.4,0))
	halo_points = points
	var hi = MultiMeshInstance3D.new()
	hi.multimesh = halos
	var hm = ShaderMaterial.new()
	hm.shader = preload("res://shaders/fx_sprite.gdshader")
	hi.material_override = hm
	hi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hi.custom_aabb = AABB(Vector3(-10,-1,-10),Vector3(20,8,20))
	add_child(hi)

func set_level(v: float) -> void:
	target = clampf(v,0,1)

func _process(delta: float) -> void:
	t += delta
	# Lights warm up gradually rather than switching on.
	level = move_toward(level,target,delta*0.25)
	bulb_mat.set_shader_parameter("level",level)
	for c in candles:
		var flicker = 0.85+0.1*sin(t*9.0+c.seed)+0.05*sin(t*23.0+c.seed*3.0)
		c.light.light_energy = level*1.05*flicker
		c.light.visible = level > 0.01
		c.glass.emission_energy_multiplier = level*1.6*flicker
		c.flame.visible = level > 0.05
		c.flame.scale = Vector3(1.0,0.9+0.25*flicker,1.0)*maxf(0.01,level)
		c.fmat.albedo_color = Color(1.0,0.8,0.45)*(1.0+2.5*level*flicker)
	if level > 0.001 or target > 0.0:
		for i in range(halo_points.size()):
			var tw = 0.75+0.25*sin(t*(1.1+fmod(i*0.37,1.0)*2.0)+i)
			halos.set_instance_color(i,Color(1,0.72,0.38,0.55*level*tw))
