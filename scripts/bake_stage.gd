class_name BakeStage
extends Control
## The 3D window inside the making card: its own small world, lit like a
## product photo (a seamless cream sweep, one warm key light with soft
## shadows, cool fill), showing whatever the current step builds. Drawn
## behind the card's 2D chips, gauges and prompts; renders only while shown.

var vp: SubViewport
var view: TextureRect
var world_root: Node3D
var set_root: Node3D
var cam: Camera3D
var key: DirectionalLight3D
var scene: Bake3D
var density := 1.0
var built_for := ""
var backdrop: MeshInstance3D

const BACKDROP = Color("f7ecdc")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.positional_shadow_atlas_size = 0
	add_child(vp)
	world_root = Node3D.new()
	vp.add_child(world_root)
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = BACKDROP
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.9,0.9,1.0)
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.glow_enabled = not OS.has_feature("web")
	e.glow_intensity = 0.35
	e.glow_bloom = 0.0
	e.glow_hdr_threshold = 1.05
	env.environment = e
	world_root.add_child(env)
	key = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-46,-34,0)
	key.light_color = Color(1.0,0.97,0.92)
	key.light_energy = 1.05
	key.shadow_enabled = not OS.has_feature("web")
	key.shadow_blur = 2.2
	key.shadow_bias = 0.03
	key.shadow_normal_bias = 1.2
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 14.0
	world_root.add_child(key)
	cam = Camera3D.new()
	cam.fov = 30
	world_root.add_child(cam)
	build_backdrop()
	view = TextureRect.new()
	view.texture = vp.get_texture()
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mask = ShaderMaterial.new()
	mask.shader = preload("res://shaders/bake/rounded_view.gdshader")
	view.material = mask
	add_child(view)
	resized.connect(fit)

## A seamless studio sweep: floor curving up into the back wall.
func build_backdrop() -> void:
	var prof = PackedVector2Array()
	# (z, y) profile, extruded along X.
	for i in range(13):
		var a = PI*0.5*i/12.0
		prof.append(Vector2(-2.6+sin(a)*1.6-1.6,1.6-cos(a)*1.6))
	var pts = PackedVector2Array([Vector2(6.0,0.0),Vector2(2.0,0.0)])
	for i in range(prof.size()): pts.append(Vector2(prof[i].x+1.6,prof[i].y))
	pts.append(Vector2(-4.2,7.0))
	var verts = PackedVector3Array()
	var norms = PackedVector3Array()
	var uvs = PackedVector2Array()
	var idx = PackedInt32Array()
	var w = 12.0
	for i in range(pts.size()):
		var t = pts[mini(i+1,pts.size()-1)]-pts[maxi(i-1,0)]
		var n2 = Vector2(-t.y,t.x).normalized()
		if n2.y < 0: n2 = -n2
		for s in [-1.0,1.0]:
			verts.append(Vector3(s*w,pts[i].y,pts[i].x))
			norms.append(Vector3(0,n2.y,n2.x).normalized())
			uvs.append(Vector2(0.5+s*0.5,float(i)/pts.size()))
	for i in range(pts.size()-1):
		var a = i*2
		idx.append_array([a,a+2,a+1,a+1,a+2,a+3])
	var mesh = BakeKit.commit(verts,norms,uvs,idx)
	var mat = BakeKit.food(BACKDROP,{"line":false,"gloss":0.0,"rim":0.0,"wrap":1.0,"shade":Color(0.97,0.93,0.92)})
	var n = BakeKit.put(world_root,mesh,mat)
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	backdrop = n

func fit() -> void:
	view.size = size
	var s = get_global_transform_with_canvas().get_scale().x
	var vs = get_viewport().get_final_transform().get_scale().x if get_viewport() else 1.0
	density = clampf(s*vs,1.0,2.4)
	vp.size = Vector2i(maxi(8,int(size.x*density)),maxi(8,int(size.y*density)))
	BakeKit.line_width = 1.7*density
	# Rendered at 2x or more of the screen's points, 2x MSAA already gives
	# 8+ samples per visible pixel: 4x would cost twice the fill for nothing.
	vp.msaa_3d = Viewport.MSAA_2X if density >= 1.9 else Viewport.MSAA_4X
	(view.material as ShaderMaterial).set_shader_parameter("size",size)

## Builds the scene for a step (once per step), returns false when this
## dish/step has no 3D scene so the caller falls back to the 2D drawing.
func build(dish: Dictionary, verb: String) -> bool:
	var key_s = str(dish.get("id",""))+"/"+verb
	if key_s == built_for and scene != null: return true
	clear()
	if not BakeFood3D.supports(dish,verb): return false
	fit()
	set_root = Node3D.new()
	world_root.add_child(set_root)
	backdrop.visible = true
	scene = BakeFood3D.new()
	if not scene.build(self,dish,verb):
		clear()
		return false
	built_for = key_s
	return true

func clear() -> void:
	if is_instance_valid(set_root): set_root.queue_free()
	set_root = null
	scene = null
	built_for = ""

func show_3d(on: bool) -> void:
	visible = on
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED

func update(state: Dictionary) -> void:
	if scene: scene.update(state)
