extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img = root.get_texture().get_image()
	img.save_png("res://docs/"+name+".png")
	print("CAPTURE ",name)

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.state.save_path = "user://visual_smoke_test_only.json"
	for path in [game.state.save_path,game.state.save_path+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	game.state.data.tutorial = true
	root.add_child(game)
	await create_timer(1.2).timeout
	await capture("landscape")
	game.show_bake()
	await create_timer(0.4).timeout
	await capture("baking")
	game.close_sheet()
	game.start_bake(0)
	game.state.tick(5)
	game.refresh()
	game.serve_or_bake(0)
	game.show_gacha()
	await create_timer(0.5).timeout
	await capture("gacha")
	game.state.data.pity_prism = 199
	game.draw_prize()
	for i in range(120):
		await create_timer(0.2).timeout
		if not game.reveal_locked: break
	if game.active_tab != "gacha" or game.reveal_locked or game.gacha.final_tier != 4:
		printerr("FAIL prism award did not remain on screen: ",game.active_tab)
		quit(1)
		return
	await capture("prism")
	game.show_collection()
	await create_timer(0.4).timeout
	await capture("collection")
	game.close_sheet()
	game.state.upgrade("staff")
	game.refresh()
	await create_timer(5).timeout
	print("VISUAL SMOKE: rendering, recipes, serving, pity reveal, collection, staff tick complete")
	print("Performance sample: ",Engine.get_frames_per_second()," FPS; draw calls ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	for path in [game.state.save_path,game.state.save_path+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	quit()
