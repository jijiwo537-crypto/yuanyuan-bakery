extends SceneTree
## Script CPU per frame during a running day (no rendering cost).
func _initialize() -> void:
	var m = load("res://scenes/main.tscn").instantiate()
	root.add_child(m)
	for i in 120: await process_frame
	m.start_day()
	for i in 300: await process_frame
	var s = []
	var t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 25000:
		await process_frame
		s.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	s.sort()
	print("frames=%d avg=%.2fms p50=%.2f p95=%.2f p99=%.2f max=%.2f" % [s.size(), s.reduce(func(a,b):return a+b)/s.size(), s[s.size()/2], s[int(s.size()*0.95)], s[int(s.size()*0.99)], s[-1]])
	quit()
