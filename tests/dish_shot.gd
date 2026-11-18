extends SceneTree
## Chosen dishes large on one sheet (for checking models). IDS=a,b,c OUT=/dir
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var world = BakeryWorld.new()
	var vp = SubViewport.new()
	vp.size = Vector2i(1600,900)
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
	sun.rotation_degrees = Vector3(-45,-30,0)
	sun.light_energy = 1.35
	stage.add_child(sun)
	var cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.6
	cam.position = Vector3(0,3.2,4.2)
	stage.add_child(cam)
	cam.look_at(Vector3(0,0.15,0))
	BakeryWorld.InkCamera.install(cam,false,1.15)
	var cat = JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
	var ids = OS.get_environment("IDS").split(",")
	var cols = 4
	for k in range(ids.size()):
		var idx = -1
		for i in range(cat.recipes.size()):
			if cat.recipes[i].id == ids[k]: idx = i
		if idx < 0: continue
		var d = world.dessert(stage,Vector3((k%cols-(cols-1)*0.5)*1.05,0,(k/cols)*1.0-0.5),idx,1.0)
		d.rotation.y = 0.4
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(OS.get_environment("OUT")+"dishes.png")
	print("CAPTURE dishes")
	quit()
