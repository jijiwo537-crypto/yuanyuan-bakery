extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.state.save_path = "user://beauty_test_only.json"
	for path in [game.state.save_path,game.state.save_path+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	game.state.data.tutorial = true
	root.add_child(game)
	await create_timer(18).timeout
	game.world.walk_to(Vector3(0.25,0.12,2.15))
	await create_timer(3).timeout
	game.world.manager.rotation.y = 1.1
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://docs/restaurant.png")
	print("BEAUTY: live restaurant, seated guests, two-legged plush manager; FPS ",Engine.get_frames_per_second())
	for path in [game.state.save_path,game.state.save_path+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	quit()
