extends SceneTree
## Floor-plan checks: at every expansion level each seat can be reached from
## the door, every leg of every route stays a body's width clear of furniture,
## and Yuanyuan can reach her stations. Run:
## godot --headless --path . -s res://tests/layout_test.gd [-- map]
var failures = 0
func check(value: bool, message: String) -> void:
	if value: print("PASS ",message)
	else: failures += 1; printerr("FAIL ",message)

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.state.save_path = "user://layout_test_only.json"
	game.state.data.tutorial = true
	root.add_child(game)
	await process_frame
	var w: BakeryWorld = game.world
	var show_map = OS.get_cmdline_user_args().has("map")
	for level in range(0,6):
		w.build_dining(level)
		var seats_ok = true
		var clear_ok = true
		var longest = 0.0
		var tightest = INF
		for c in w.chairs:
			var route = w.npc_route(w.ENTRANCE,c.approach)
			if route.is_empty() or Vector2(route.back().x-c.approach.x,route.back().z-c.approach.z).length() > 0.3: seats_ok = false
			var length = 0.0
			for i in range(route.size()):
				if not w.walkable(route[i]): clear_ok = false
				if i > 0:
					length += route[i-1].distance_to(route[i])
					if not w.clear_line(route[i-1],route[i]): clear_ok = false
				var cell = w.cell_of(route[i])
				tightest = minf(tightest,w.nav_dist[cell.y*w.nav_size.x+cell.x])
			longest = maxf(longest,length)
			if not w.walkable(c.approach): seats_ok = false
		check(seats_ok,"level %d: all %d seats reachable from the door" % [level,w.chairs.size()])
		check(clear_ok and tightest >= BakeryWorld.WALK_R,"level %d: routes keep %.2f m clear (need %.2f), longest walk %.1f m" % [level,tightest,BakeryWorld.WALK_R,longest])
		check(w.chairs.size() >= (3+level),"level %d: %d seats for %d order slots" % [level,w.chairs.size(),3+level])
	for spot in [Vector3(2.9,0.12,0.07),Vector3(1.95,0.12,-3.3),Vector3(4.1,0.12,-3.5),Vector3(-1.5,0.12,0.2)]:
		var r = w.route_between(Vector3(0,0.12,0.4),spot)
		check(not r.is_empty() and r.back().distance_to(spot) < 0.6,"Yuanyuan reaches %s" % str(spot))
	if show_map:
		for y in range(w.nav_size.y):
			var line = ""
			for x in range(w.nav_size.x):
				var i = y*w.nav_size.x+x
				line += "#" if w.nav_dist[i] <= 0.0 else ("+" if w.navigation.is_point_solid(Vector2i(x,y)) else ".")
			print("%5.2f " % (w.nav_origin.y+(y+0.5)*w.nav_cell),line)
	print("LAYOUT TESTS: ",failures," failures")
	quit(1 if failures else 0)
