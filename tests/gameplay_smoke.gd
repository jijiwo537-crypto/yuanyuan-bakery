extends SceneTree

var failures = 0
func check(value: bool, message: String) -> void:
	if value: print("PASS ",message)
	else: failures += 1; printerr("FAIL ",message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.state.save_path = "user://gameplay_test_only.json"
	for path in [game.state.save_path,game.state.save_path+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	game.state.data.tutorial = true
	root.add_child(game)
	await create_timer(0.3).timeout
	game.allow_reorder = false
	game.start_day()
	check(game.world.animator != null and game.world.animator.has_animation("walk"),"rigged protagonist with walk animation")
	var saw_door_open = false
	for frame in range(250):
		await create_timer(.1).timeout
		game.day_time = 0.0
		if absf(game.world.door.rotation.y)>.3: saw_door_open = true
		if game.world.people[0].get_meta("seated",false): break
	check(saw_door_open,"entrance door opens for customer")
	check(game.world.people[0].get_meta("seated",false),"customer navigates from entrance to seat")
	var start: Vector3 = game.world.manager.position
	game.request_order(0)
	var saw_cargo = false
	var saw_walk = false
	for frame in range(250):
		await create_timer(.1).timeout
		game.day_time = 0.0
		if not game.state.data.cargo.is_empty(): saw_cargo = true
		if game.world.current_animation == "walk": saw_walk = true
		if game.state.data.served > 0: break
	check(saw_walk and game.world.manager.position.distance_to(start)>.5,"store manager walks in the restaurant")
	check(saw_cargo,"physical tray picks up inventory")
	check(game.state.data.served == 1 and game.state.data.cargo.is_empty(),"walk, pickup and delivery award once")
	var saw_eating = false
	var dessert_on_table = false
	for frame in range(320):
		await create_timer(.1).timeout
		game.day_time = 0.0
		for d in game.world.diners:
			if d.state == "eating":
				saw_eating = true
				if is_instance_valid(d.meal) and d.meal.global_position.y > 1.10: dessert_on_table = true
		if not game.world.dirty_plates.is_empty(): break
	check(saw_eating and dessert_on_table,"dessert remains visible on top of the dining table")
	check(not game.world.dirty_plates.is_empty() and game.world.dirty_plates[0].dirty.global_position.y > 1.10,"guest leaves a visible used plate before closing")
	check(game.world.departing.size()>0,"served customer departs through restaurant")
	var xp_before = int(game.state.data.xp)
	game.world_tap("dirty",game.world.dirty_plates[0].index)
	for frame in range(200):
		await create_timer(.1).timeout
		game.day_time = 0.0
		if game.world.dirty_plates.is_empty(): break
	check(game.world.dirty_plates.is_empty() and int(game.state.data.xp) > xp_before,"manager clears the table and earns experience")
	game.state.data.stock = game.state.empty_stock()
	game.world.people[1].set_meta("seated",true)
	game.request_order(1)
	var saw_bake = false
	for frame in range(300):
		await create_timer(.1).timeout
		game.day_time = 0.0
		if game.minigame.visible and not game.minigame.done and game.minigame.intro <= 0.0:
			saw_bake = true
			game.minigame.resolve(true,true)
		if game.state.data.served > 1: break
	check(saw_bake and game.state.data.served == 2,"empty inventory triggers hands-on baking and delivery")
	check(game.state.data.coins > 300,"service and perfect baking generate income")
	# A dish nobody is waiting for never stays on the tray.
	var unwanted = -1
	for i in game.state.unlocked_recipes():
		if not game.state.data.orders.has(i) and not game.state.data.orders.has(float(i)): unwanted = i
	if unwanted >= 0:
		var stock_before = int(game.state.data.stock[unwanted])
		game.state.data.cargo = [unwanted]
		game.refresh()
		check(game.world.carry_root.visible,"tray shows a carried dish")
		game.reconcile_cargo()
		check(game.state.data.cargo.is_empty() and not game.world.carry_root.visible and int(game.state.data.stock[unwanted]) == stock_before+1,"orphaned dish returns to the display and the tray hides")
	# Staff standing in a walkway must never prevent player movement.
	game.world.sync_minis(2)
	var traffic_start = game.world.manager.position
	var target_cell = game.world.nearest_cell(traffic_start+Vector3(1.5,0,0.3))
	var target_flat = game.world.navigation.get_point_position(target_cell)
	var target = Vector3(target_flat.x,0.12,target_flat.y)
	for m in game.world.minis:
		m.job = {"kind":"test"}
		m.route = []
		m.position = traffic_start.lerp(target,0.5)
	game.world.walk_to(target)
	for frame in range(40):
		await create_timer(0.1).timeout
		if game.world.manager.position.distance_to(target) < 0.1: break
	check(game.world.manager.position.distance_to(target) < 0.1,"manager passes stationary helpers and reaches the destination")
	for m in game.world.minis: m.job = {}
	game.day_time = game.day_length - 24.1
	for frame in range(420):
		await create_timer(0.1).timeout
		if not game.day_running: break
	check(not game.day_running and game.world.closed,"day closes at closing time")
	check(int(game.state.data.day) == 2,"closing advances to the next day")
	game.close_sheet()
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://docs/restaurant.png")
	print("GAMEPLAY TESTS: ",failures," failures; FPS ",Engine.get_frames_per_second())
	for path in [game.state.save_path,game.state.save_path+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	quit(1 if failures else 0)
