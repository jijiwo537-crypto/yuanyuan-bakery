extends SceneTree
## Renders every making step of every dish as a 60 fps video, straight from
## the game's own MiniGame drawing, for the review site. Each step plays its
## touch the way the game does (taps one by one, doneness rising until it
## burns, a hold filling past the gold band), and dishes.json records the
## timing so the site can replay it interactively and grade it like the game.
## OUT=/tmp/x/ [ONLY=id,id] xvfb-run -a godot --path . --resolution 972x690 --script res://tests/bake_frames.gd

const FPS = 60
const SCALE = 1.5
const W = 972
const H = 690
const STAGE = Color("8d6447")
const LEAD = {"tap":0.3,"time":0.4,"hold":0.25}
const TAP_SEG = 0.35

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var out = OS.get_environment("OUT")
	if out.is_empty(): out = "/tmp/bake_frames/"
	DirAccess.make_dir_recursive_absolute(out+"v")
	var cat = JSON.parse_string(FileAccess.get_file_as_string("res://data/catalog.json"))
	var only = OS.get_environment("ONLY")
	root.size = Vector2i(W,H)
	# Draw at true pixels: no stretching to the game's 1600x900 layout.
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg = ColorRect.new()
	bg.color = STAGE
	bg.size = Vector2(W,H)
	root.add_child(bg)
	var meta = []
	for r in cat.recipes:
		if not only.is_empty() and not (str(r.id) in only.split(",")): continue
		var entry = {"id":r.id,"name":r.name,"kind":r.get("kind",""),"flavor":r.get("flavor",""),"color":r.color,"desc":r.get("desc",""),"steps":[]}
		for i in range(r.steps.size()):
			var info = await render_step(r,i,out)
			entry.steps.append(info)
		meta.append(entry)
		print("DONE ",r.id)
	var f = FileAccess.open(out+"dishes.json",FileAccess.WRITE)
	f.store_string(JSON.stringify(meta))
	f.close()
	quit()

func render_step(r: Dictionary, index: int, out: String) -> Dictionary:
	var mg = MiniGame.new()
	mg.size = Vector2(620,414)
	mg.scale = Vector2.ONE*SCALE
	mg.position = Vector2((W-620*SCALE)*0.5,48)
	root.add_child(mg)
	mg.dish = r
	mg.start(r.steps,{"whisk":0,"oven":0,"piping":0},Color(str(r.color)))
	mg.step = index
	mg.begin_step()
	mg.intro = 0.0
	mg.set_process(false)
	var mech = mg.mech()
	var verb = str(r.steps[index])
	var lead: float = LEAD[mech]
	var dt = 1.0/FPS
	var info = {"verb":verb,"mech":mech,"name":mg.step_name(verb),"hint":mg.hint_for(verb),"lead":lead,"fps":FPS,"file":"v/%s_%d.mp4" % [r.id,index]}
	var duration = 0.0
	match mech:
		"tap":
			info.need = mg.need
			info.seg = TAP_SEG
			duration = lead+mg.need*TAP_SEG+0.3
		"time":
			info.perfect = MiniGame.PERFECT_HEAT
			info.zone = mg.zone_half()
			info.rate = 0.42
			# Time from the start of heating to burnt (slower below 0.15).
			duration = lead+0.15/(0.42*0.6)+0.85/0.42+0.6
		"hold":
			var b = mg.band()
			info.band = [b.x,b.y]
			info.rate = 0.55
			duration = lead+1.05/0.55+0.3
	info.duration = duration
	var frames = int(ceil(duration*FPS))
	var path = out+info.file
	var raw_path = out+"frames.raw"
	var io = FileAccess.open(raw_path,FileAccess.WRITE)
	var heat = 0.0
	var fill = 0.0
	var last_taps = 0
	mg.t = 0.6
	for fi in range(frames):
		var tau = fi*dt
		mg.t += dt
		match mech:
			"tap":
				var k = 0
				var local = 0.0
				if tau >= lead:
					k = mini(mg.need,int((tau-lead)/TAP_SEG)+1)
					local = (tau-lead)-(k-1)*TAP_SEG
				mg.taps = k
				mg.shake = maxf(0.0,1.0-local*6.0) if k > 0 else 0.0
				mg.st = maxf(0.0,tau-lead)
				if k != last_taps and verb == "whisk":
					for s in range(3): mg.splash.append({"p":Vector2(mg.size.x*0.5,mg.size.y*0.44),"v":Vector2(randf_range(-160,160),randf_range(-220,-90)),"life":0.5})
				last_taps = k
				for s in mg.splash:
					s.p += s.v*dt
					s.v.y += 600*dt
					s.life -= dt
				mg.splash = mg.splash.filter(func(s): return s.life > 0)
			"time":
				if tau >= lead and heat < 1.0:
					heat = minf(1.0,heat+dt*0.42*(0.6 if heat < 0.15 else 1.0))
				mg.heat = heat
			"hold":
				if tau >= lead and fill < 1.05:
					fill = minf(1.05,fill+dt*0.55)
				mg.fill = fill
				mg.holding = tau >= lead and fill < 1.05
		mg.sync_stage()
		mg.queue_redraw()
		await RenderingServer.frame_post_draw
		var img = root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		io.store_buffer(img.get_data())
	io.close()
	var args = ["-y","-loglevel","error","-f","rawvideo","-pix_fmt","rgb24","-s","%dx%d" % [W,H],"-r",str(FPS),"-i",raw_path,
		"-c:v","libx264","-preset","slow","-crf","23","-pix_fmt","yuv420p","-g","12","-movflags","+faststart","-an",path]
	OS.execute("ffmpeg",args)
	DirAccess.remove_absolute(raw_path)
	mg.queue_free()
	await process_frame
	return info
