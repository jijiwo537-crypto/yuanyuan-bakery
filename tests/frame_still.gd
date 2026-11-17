extends SceneTree
## Saves the 3D picture at a fixed frame of a fixed, guest-free scene, so two
## builds can be compared pixel for pixel (run with --fixed-fps 60).
func _initialize() -> void: call_deferred("run")
func run() -> void:
	seed(7)
	var game = load("res://scenes/main.tscn").instantiate()
	game.state.save_path = "user://frame_still_test_only.json"
	game.state.data.tutorial = true
	root.add_child(game)
	for i in 30: await process_frame
	game.close_sheet()
	for i in 90: await process_frame
	await RenderingServer.frame_post_draw
	game.viewport.get_texture().get_image().save_png(OS.get_environment("OUTPNG"))
	print("SAVED")
	quit()
