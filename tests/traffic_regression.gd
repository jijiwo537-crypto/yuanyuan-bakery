extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func can_follow(world: BakeryWorld, from: Vector3, target: Vector3) -> bool:
	var route = world.route_between(from,target)
	if route.is_empty(): return false
	var pos = from
	var steps = 0
	for waypoint in route:
		while pos.distance_to(waypoint) > 0.06 and steps < 1800:
			var next = pos.move_toward(waypoint,0.05)
			if world.walkable(pos) and not world.walkable(next):
				print("WALL ",pos," -> ",next," toward ",waypoint)
				return false
			pos = next
			steps += 1
		pos = waypoint
	return steps < 1800

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.state.save_path = "user://traffic_regression_only.json"
	game.state.data.tutorial = true
	root.add_child(game)
	await create_timer(0.4).timeout
	var world: BakeryWorld = game.world
	var bad = 0
	var checked = 0
	for expansion in [0,5]:
		if expansion > 0: world.build_dining(expansion)
		var points: Array[Vector3] = []
		for y in range(4,world.nav_size.y-4,7):
			for x in range(4,world.nav_size.x-4,7):
				var cell = Vector2i(x,y)
				if world.navigation.is_point_solid(cell): continue
				var p = world.navigation.get_point_position(cell)
				points.append(Vector3(p.x,0.12,p.y))
		for i in range(points.size()):
			var j = (i*37+17)%points.size()
			if points[i].distance_to(points[j]) < 2.0: continue
			checked += 1
			if not can_follow(world,points[i],points[j]):
				if bad < 8: print("BLOCKED expansion ",expansion," ",points[i]," -> ",points[j]," path ",world.route_between(points[i],points[j]))
				bad += 1
	print("TRAFFIC ROUTES ",checked," blocked ",bad)
	quit(1 if bad > 0 else 0)
