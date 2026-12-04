extends SceneTree
## Every guest side by side (for checking new models). OUT=/dir
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var world = BakeryWorld.new()
	var vp = SubViewport.new()
	vp.size = Vector2i(1600,700)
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
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("fff1da")
	env.environment.ambient_light_energy = 0.55
	stage.add_child(env)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35,-25 if not OS.has_environment("FRONTLIGHT") else 160,0)
	sun.light_energy = 1.4
	stage.add_child(sun)
	var cam = Camera3D.new()
	cam.position = Vector3(0,1.3,float(OS.get_environment("CAMZ")) if OS.has_environment("CAMZ") else 6.2)
	cam.fov = 40
	stage.add_child(cam)
	cam.look_at(Vector3(0,0.7,0))
	BakeryWorld.InkCamera.install(cam,false,1.15)
	var kinds = OS.get_environment("KINDS").split(",") if OS.has_environment("KINDS") else PackedStringArray(["riceball","naidan","naishu"])
	var x = -(kinds.size()-1)*0.65
	for k in kinds:
		var m = world.character(k,"")
		world.paint_model(m)
		m.position = Vector3(x,0,0)
		m.rotation.y = float(OS.get_environment("TURN")) if OS.has_environment("TURN") else 0.0
		stage.add_child(m)
		x += 1.3
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(OS.get_environment("OUT")+"lineup.png")
	print("CAPTURE lineup")
	quit()
