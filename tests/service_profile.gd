extends SceneTree
## Frame-time profile of a whole service with the dummy renderer, so what is
## measured is the CPU side (scripts, scene changes, canvas building). Lists
## the slowest frames and what happened just before each.
## godot --headless --path . --fixed-fps 60 --script res://tests/service_profile.gd
var game
var events: Array = []
var frame = 0

func _initialize() -> void: call_deferred("run")

func note(what: String) -> void:
	events.append([frame,what])

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.state.save_path = "user://service_profile_test_only.json"
	for path in [game.state.save_path,game.state.save_path+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	game.state.data.tutorial = true
	root.add_child(game)
	game.world.guest_arrived.connect(func(s): note("guest %d arrives" % s))
	for i in 60: await process_frame
	game.close_sheet()
	game.state.upgrade("staff")
	game.start_day()
	note("start day")
	var times: Array = []
	var last = Time.get_ticks_usec()
	var served = 0
	for f in range(60*70):
		frame = f
		await process_frame
		var now = Time.get_ticks_usec()
		times.append([(now-last)/1000.0,f,Performance.get_monitor(Performance.TIME_PROCESS)*1000.0,Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.0,Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		last = now
		if int(game.state.data.served) != served:
			served = int(game.state.data.served)
			note("served #%d" % served)
		# Order for every seated guest now and then, as a player would.
		if f % 240 == 120:
			for s in range(game.world.people.size()):
				if is_instance_valid(game.world.people[s]) and game.world.people[s].get_meta("seated",false):
					game.request_order(s)
					note("order %d" % s)
					break
		if game.minigame.visible and f % 50 == 0:
			game.minigame.grade(4)
			note("bake step")
	var sorted = times.duplicate()
	sorted.sort_custom(func(a,b): return a[0] > b[0])
	var total = 0.0
	for t in times: total += t[0]
	print("frames %d  average %.2f ms  served %d" % [times.size(),total/times.size(),served])
	for i in range(12):
		var fr = sorted[i][1]
		var near = []
		for e in events: if e[0] <= fr and e[0] > fr-3: near.append(e[1])
		print("  %6.2f ms at frame %d  (process %.2f, physics %.2f, nodes %d)  %s" % [sorted[i][0],fr,sorted[i][2],sorted[i][3],sorted[i][4],", ".join(near)])
	for path in [game.state.save_path,game.state.save_path+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	quit()
