extends SceneTree
## A portrait of every finished dish, the game's own 3D model on a clear
## background, for the review site. OUT=/dir/ [ONLY=id,id]
## xvfb-run -a godot --path . --script res://tests/dish_photos.gd

const SIZE = Vector2i(1280,960)

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var out = OS.get_environment("OUT")
	if out.is_empty(): out = "/tmp/dish_photos/"
	DirAccess.make_dir_recursive_absolute(out)
	var world = BakeryWorld.new()
	var vp = SubViewport.new()
	vp.size = SIZE
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var stage = Node3D.new()
	vp.add_child(stage)
	var env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0,0,0,0)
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
	stage.add_child(cam)
	BakeryWorld.InkCamera.install(cam,false,2.6)
	var cat = JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
	var only = OS.get_environment("ONLY")
	for i in range(cat.recipes.size()):
		var id = str(cat.recipes[i].id)
		if not only.is_empty() and not (id in only.split(",")): continue
		var holder = Node3D.new()
		stage.add_child(holder)
		var d = world.dessert(holder,Vector3.ZERO,i,1.0)
		d.rotation.y = 0.45
		await process_frame
		# Frame the model: fit its bounds, seen from a three-quarter angle.
		var lo = Vector3.INF
		var hi = -Vector3.INF
		for m in holder.find_children("*","GeometryInstance3D",true,false):
			var a: AABB = m.global_transform*m.get_aabb()
			lo = lo.min(a.position)
			hi = hi.max(a.end)
		var center = (lo+hi)*0.5
		var radius = (hi-lo).length()*0.5
		cam.size = radius*2.15
		cam.position = center+Vector3(0,0.62,0.79).normalized()*6.0
		cam.look_at(center)
		for f in 6: await process_frame
		await RenderingServer.frame_post_draw
		vp.get_texture().get_image().save_png(out+id+".png")
		print("PHOTO ",id)
		holder.queue_free()
		await process_frame
	quit()
