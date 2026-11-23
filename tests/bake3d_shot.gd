extends SceneTree
## Renders 3D making scenes at chosen states, for checking their look.
## SHOTS="tea:pour:0.6:1,latte:pour:1:0" OUT=/dir/ (id:verb:k:holding[:over])
## xvfb-run -a godot --path . --resolution 1240x828 --script res://tests/bake3d_shot.gd

func _initialize() -> void: call_deferred("run")

func run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var out = OS.get_environment("OUT")
	if out.is_empty(): out = "/tmp/b3d/"
	DirAccess.make_dir_recursive_absolute(out)
	var cat = JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
	var bg = ColorRect.new()
	bg.color = Color("fff7e8")
	bg.size = Vector2(root.size)
	root.add_child(bg)
	var stage = BakeStage.new()
	stage.position = Vector2.ZERO
	stage.size = Vector2(root.size)
	root.add_child(stage)
	await process_frame
	stage.fit()
	for shot in OS.get_environment("SHOTS").split(","):
		var p = shot.split(":")
		var dish = {}
		for r in cat.recipes:
			if str(r.id) == p[0]: dish = r
		if p[1] == "model":
			stage.clear()
			stage.set_root = Node3D.new()
			stage.world_root.add_child(stage.set_root)
			BakeFood3D.build_model(stage.set_root,p[0])
			stage.cam.position = Vector3(0,3.0,5.2)
			stage.cam.fov = 28
			stage.cam.look_at(Vector3(0,0.75,0))
		elif not stage.build(dish,p[1]):
			print("NO SCENE ",shot)
			continue
		stage.show_3d(true)
		var st = {"k":float(p[2]),"holding":p.size() > 3 and p[3] == "1","over":float(p[4]) if p.size() > 4 else 0.0,"d":float(p[2]),"shake":0.0,"t":0.0}
		for f in range(40):
			st.t = f/60.0+1.0
			if p.size() > 3 and p[3] == "1" and p[1] == "shake": st.shake = 1.0
			stage.update(st)
			await process_frame
		await RenderingServer.frame_post_draw
		var img = stage.vp.get_texture().get_image()
		img.save_png(out+shot.replace(":","_").replace(".","")+".png")
		print("SHOT ",shot)
	quit()
