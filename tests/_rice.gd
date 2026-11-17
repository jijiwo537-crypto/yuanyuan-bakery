extends SceneTree
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var vp=SubViewport.new(); vp.size=Vector2i(1500,560); vp.own_world_3d=true; vp.msaa_3d=Viewport.MSAA_4X
	vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS; root.add_child(vp)
	var paint=BakeryWorld.new()
	var stage=Node3D.new(); vp.add_child(stage)
	var env=WorldEnvironment.new(); env.environment=Environment.new(); env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("efdfc9"); env.environment.tonemap_mode=Environment.TONE_MAPPER_ACES; stage.add_child(env)
	var sun=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-40,32,0); sun.light_energy=1.65; stage.add_child(sun)
	var cam=Camera3D.new(); cam.projection=Camera3D.PROJECTION_ORTHOGONAL; cam.size=1.9; cam.position=Vector3(0,.85,6); stage.add_child(cam)
	BakeryWorld.InkCamera.install(cam,false,1.12)
	var path = OS.get_environment("GLB") if OS.has_environment("GLB") else ""
	for i in 4:
		var g: Node3D
		if path != "":
			var doc = GLTFDocument.new(); var st = GLTFState.new(); doc.append_from_file(path,st); g = doc.generate_scene(st)
		else: g = paint.character("riceball","")
		g.position.x=-2.1+i*1.4
		g.rotation.y=[0.0,PI/2,0.6,PI][i]
		paint.paint_model(g); stage.add_child(g)
	await create_timer(.6).timeout
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(OS.get_environment("OUTPNG"))
	paint.free(); quit()
