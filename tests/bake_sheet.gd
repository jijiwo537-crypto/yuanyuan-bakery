extends SceneTree
## Contact sheets of every making step of every dish, frozen mid-step, for
## reviewing the illustrations. Twelve cards a sheet.
## OUT=/tmp/x/ [ONLY=id,id] [HEAT=0.62] [FILL=0.7] [TAPK=0.6]
## xvfb-run godot --path . --resolution 1600x900 --script res://tests/bake_sheet.gd

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var cat = JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
	var only = OS.get_environment("ONLY")
	var verbs = OS.get_environment("VERBS")
	var frames = []
	for r in cat.recipes:
		if not only.is_empty() and not (str(r.id) in only.split(",")): continue
		for i in range(r.steps.size()):
			if not verbs.is_empty() and not (str(r.steps[i]) in verbs.split(",")): continue
			frames.append([r,i])
	var out = OS.get_environment("OUT")
	if out.is_empty(): out = "/tmp/"
	var heat = float(OS.get_environment("HEAT")) if OS.has_environment("HEAT") else 0.62
	var fillv = float(OS.get_environment("FILL")) if OS.has_environment("FILL") else 0.7
	var tapk = float(OS.get_environment("TAPK")) if OS.has_environment("TAPK") else 0.6
	var bg = ColorRect.new()
	bg.color = Color("8a6a52")
	bg.size = Vector2(1600,900)
	root.add_child(bg)
	var per = 12
	var sheets = int(ceil(frames.size()/float(per)))
	for sheet in range(sheets):
		var nodes = []
		for j in range(per):
			var idx = sheet*per+j
			if idx >= frames.size(): break
			var r: Dictionary = frames[idx][0]
			var mg = MiniGame.new()
			mg.size = Vector2(620,414)
			mg.scale = Vector2.ONE*0.6
			mg.position = Vector2(26+(j%4)*392,40+(j/4)*292)
			root.add_child(mg)
			mg.dish = r
			mg.start(r.steps,{"whisk":0,"oven":0,"piping":0},Color(str(r.color)))
			mg.step = frames[idx][1]
			mg.begin_step()
			mg.intro = 0.0
			mg.t = 1.3+j*0.37
			match mg.mech():
				"tap":
					mg.taps = int(round(mg.need*tapk))
					mg.shake = 0.6
				"time": mg.heat = heat
				"hold":
					mg.fill = fillv
					mg.holding = true
			mg.set_process(false)
			mg.sync_stage()
			mg.queue_redraw()
			var lab = Label.new()
			lab.text = "%s · %s" % [r.name,r.steps[frames[idx][1]]]
			lab.position = mg.position+Vector2(0,-30)
			lab.add_theme_font_size_override("font_size",18)
			root.add_child(lab)
			nodes.append(mg)
			nodes.append(lab)
		for i in range(4): await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out+"bake_%02d.png" % sheet)
		print("CAPTURE bake_%02d" % sheet)
		for n in nodes: n.queue_free()
		await process_frame
	quit()
