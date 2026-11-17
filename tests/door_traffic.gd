extends SceneTree
## Busy-day door test: guests are served the moment they sit, so arrivals
## and departures cross at the door all day. Fails if anyone walking in or
## out stands still for 6 s, or if a guest is still outside long after
## being booked.  godot --headless --path . --fixed-fps 60 --script res://tests/door_traffic.gd
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.state.save_path = "user://door_traffic_test_only.json"
	for path in [game.state.save_path,game.state.save_path+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	game.state.data.tutorial = true
	root.add_child(game)
	for i in 30: await process_frame
	game.close_sheet()
	game.state.data.expansion = 3
	game.start_day()
	game.state.patience_rate = 0.0
	var w = game.world
	var last_pos = {}
	var still = {}
	var stuck = []
	var served = 0
	for f in range(60*150):
		await process_frame
		game.day_time = minf(game.day_time,60.0)
		game.state.data.visits = {}
		for i in range(w.people.size()):
			var p = w.people[i]
			if is_instance_valid(p) and p.get_meta("seated",false) and not p.has_meta("served") and int(game.state.data.guests[i]) >= 0:
				p.set_meta("served",int(game.state.data.orders[i]))
				game.state.data.guests[i] = -1
				w.send_guest_home(p)
				p.meal_length = 1.5
				served += 1
		if f % 600 == 0:
			var st = []
			for c in w.customer_root.get_children(): if c is GuestActor: st.append("%s:%s@%.1f,%.1f" % [c.get_meta("kind","?"),c.state,c.position.x,c.position.z])
			print("t=%d guests %s busy %s dirty %d | %s" % [f/60,game.state.data.guests,game.state.busy_kinds,w.dirty_plates.size()," ".join(st)])
		for c in w.customer_root.get_children():
			if not c is GuestActor or c.state not in ["enter","exit"] or c.delay > 0.0 or c.route.is_empty(): continue
			var id = c.get_instance_id()
			if last_pos.has(id) and c.position.distance_to(last_pos[id]) < 0.002: still[id] = still.get(id,0)+1
			else: still[id] = 0
			last_pos[id] = c.position
			if still[id] == 60*6:
				stuck.append("%s %s at %s (route %d)" % [c.get_meta("kind","?"),c.state,c.position,c.route.size()])
	print("served %d, stuck %d" % [served,stuck.size()])
	for s in stuck: print("  STUCK ",s)
	print("DOOR TRAFFIC: ","PASS" if stuck.is_empty() and served >= 10 else "FAIL")
	for path in [game.state.save_path,game.state.save_path+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	quit()
