extends SceneTree
func _initialize() -> void:
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for i in 30: await process_frame
	m.start_day()
	if OS.get_environment("NOSH") != "": m.world.sun.shadow_enabled = false
	if OS.get_environment("LOD") != "": m.viewport.mesh_lod_threshold = float(OS.get_environment("LOD"))
	for i in 60: await process_frame
	var s = 0.0; var o = 0.0; var p = 0.0
	for i in 10:
		await process_frame
		s += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		o += Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)
		p += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	print("draws=%d objects=%d prims=%d" % [s/10, o/10, p/10])
	if OS.get_environment("OUT") != "": root.get_texture().get_image().save_png(OS.get_environment("OUT"))
	quit()
