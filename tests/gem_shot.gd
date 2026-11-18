extends SceneTree
## The diamond icon, large (for checking the gem). OUT=/dir
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var vp = SubViewport.new()
	vp.size = Vector2i(900,500)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var stage = Node3D.new()
	vp.add_child(stage)
	var env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("f3e6cf")
	stage.add_child(env)
	var cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.2
	cam.rotation_degrees.x = -18
	cam.position = Vector3(0,0.5+sin(deg_to_rad(18))*4.0,cos(deg_to_rad(18))*4.0)
	stage.add_child(cam)
	BakeryWorld.InkCamera.install(cam,false,1.15)
	for k in range(3):
		var spin = Node3D.new()
		spin.position = Vector3(-1.0+k*1.0,0.5,0)
		spin.rotation.y = k*0.45
		stage.add_child(spin)
		var gem = MeshInstance3D.new()
		gem.mesh = IconStudio.brilliant_mesh()
		var m = ShaderMaterial.new()
		m.shader = load("res://shaders/diamond.gdshader")
		gem.material_override = m
		gem.rotation = Vector3(0.42,0,0)
		spin.add_child(gem)
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(OS.get_environment("OUT")+"gem.png")
	print("CAPTURE gem")
	quit()
