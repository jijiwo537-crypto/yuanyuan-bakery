extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var vp = SubViewport.new()
	vp.size = Vector2i(1000,1000)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	root.add_child(vp)
	var stage = Node3D.new()
	vp.add_child(stage)
	var hero = load("res://assets/models/yuanyuan.glb").instantiate()
	stage.add_child(hero)
	var paint=BakeryWorld.new()
	paint.paint_model(hero)
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("ddd1bd")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("ebe5dd")
	e.ambient_light_energy = 0.5
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.06
	e.glow_enabled = true
	env.environment = e
	stage.add_child(env)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-20.1,-108.3,0)
	sun.light_energy = 1.78
	sun.light_color=Color("fff3df")
	sun.shadow_enabled = true
	stage.add_child(sun)
	var fill=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-30,140,0)
	fill.light_color=Color("dce9ed")
	fill.light_energy=.19
	stage.add_child(fill)
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.4
	camera.position = Vector3(3.5,1.1,0)
	stage.add_child(camera)
	camera.look_at(Vector3(0,0.98,0))
	BakeryWorld.InkCamera.install(camera,false,1.24)
	await create_timer(1).timeout
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png("res://docs/hero_profile.png")
	print("HERO PROFILE CAPTURED")
	paint.free()
	quit()
