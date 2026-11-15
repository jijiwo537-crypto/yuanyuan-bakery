extends Node
# Explicitly armed, one-shot device QA with isolated game state. Compare actual
# timestamps of process ticks, including missed frames, across a normal service.
var game
var start_us: int
var previous: int
var intervals: Array[float] = []
var ordered := false
var second := false
var active_window := true

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		active_window = false
	elif what == NOTIFICATION_APPLICATION_RESUMED or what == NOTIFICATION_APPLICATION_FOCUS_IN:
		active_window = true
		start_us = Time.get_ticks_usec()
		previous = start_us
		intervals.clear()


func start(root: Node) -> void:
	game=root
	start_us=Time.get_ticks_usec()
	previous=start_us

func _process(_delta: float) -> void:
	if not active_window: return
	var now=Time.get_ticks_usec()
	var elapsed=(now-start_us)/1000000.0
	if elapsed>=6.0: intervals.append((now-previous)/1000.0)
	previous=now
	if elapsed>12.0 and not ordered and game.world.people[0].get_meta("seated",false):
		ordered=true
		game.request_order(0)
	if elapsed>27.0 and not second and game.world.people[1].get_meta("seated",false):
		second=true
		game.request_order(1)
	if elapsed<42.0 or intervals.is_empty(): return
	set_process(false)
	var total=intervals.reduce(func(x,y): return x+y,0.0)
	intervals.sort()
	var report={"model":OS.get_model_name(),"sample_seconds":total/1000.0,"frames":intervals.size(),"average_fps":intervals.size()*1000./total,"p50_ms":intervals[int(intervals.size()*.50)],"p95_ms":intervals[int(intervals.size()*.95)],"p99_ms":intervals[int(intervals.size()*.99)],"slowest_ms":intervals.back(),"served":game.state.data.served,"render_width":game.viewport.size.x,"render_height":game.viewport.size.y,"msaa":game.viewport.msaa_3d}
	var file=FileAccess.open("user://frame_sample.json",FileAccess.WRITE)
	if file: file.store_string(JSON.stringify(report,"  ")); file.close()
	await RenderingServer.frame_post_draw
	game.viewport.get_texture().get_image().save_png("user://frame_sample.png")
	# Restore the real restaurant immediately after the one-shot QA route.
	get_tree().call_deferred("reload_current_scene")
