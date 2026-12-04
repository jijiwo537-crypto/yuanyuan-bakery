extends SceneTree
## Screenshots the boot loading screen at a few moments.
func _initialize() -> void:
	var s = load("res://scenes/boot.tscn").instantiate()
	root.add_child(s)
	var marks = [0.5, 2.0, 6.0, 12.0, 25.0]
	var t0 = Time.get_ticks_msec()
	for m in marks:
		while (Time.get_ticks_msec() - t0) / 1000.0 < m: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(OS.get_environment("OUT") + "boot_%d.png" % int(m * 10))
		print("shot ", m, " loader=", root.get_children().map(func(n): return n.name))
	quit()
