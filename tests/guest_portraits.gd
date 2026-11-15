extends SceneTree
func _initialize() -> void: call_deferred("photograph")

func photograph() -> void:
	var vp=SubViewport.new()
	vp.size=Vector2i(1100,570)
	vp.own_world_3d=true
	vp.msaa_3d=Viewport.MSAA_4X
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var paint=BakeryWorld.new()
	var stage=Node3D.new()
	vp.add_child(stage)
	var environment=WorldEnvironment.new()
	environment.environment=Environment.new()
	environment.environment.background_mode=Environment.BG_COLOR
	environment.environment.background_color=Color("efdfc9")
	environment.environment.tonemap_mode=Environment.TONE_MAPPER_ACES
	stage.add_child(environment)
	var sun=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-40,32,0)
	sun.light_energy=1.65
	stage.add_child(sun)
	var camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=1.8
	camera.position=Vector3(0,.99,4)
	stage.add_child(camera)
	camera.look_at(Vector3(0,.77,0))
	BakeryWorld.InkCamera.install(camera,false,1.12)
	for i in 2:
		var guest=paint.character(["riceball","laide"][i],"")
		guest.position.x=[-.85,.85][i]
		paint.paint_model(guest)
		stage.add_child(guest)
	await create_timer(.7).timeout
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png("res://docs/named_guests.png")
	paint.free()
	quit()
