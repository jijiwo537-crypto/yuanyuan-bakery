extends Node
# Explicitly armed, one-shot device QA with isolated game state. Compare actual
# timestamps of process ticks, including missed frames, across a normal service.
var game
var start_us: int
var previous: int
var intervals: Array[float] = []
var ordered := false
var second := false
var reward_stress := false
var ceremony_stress := false
var gacha_stress := false
var phase_intervals := {"service":[],"rewards":[],"gacha":[],"ceremony":[]}
var second_intervals := {}
var quality_by_second := {}
var monitor_samples := {"process_ms":[],"physics_ms":[],"draw_calls":[]}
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
	if elapsed>=6.0:
		var ms = (now-previous)/1000.0
		intervals.append(ms)
		var phase = "service" if elapsed < 18.0 else ("rewards" if elapsed < 27.0 else ("gacha" if elapsed < 34.0 else "ceremony"))
		phase_intervals[phase].append(ms)
		var second_key := int(elapsed)
		if not second_intervals.has(second_key): second_intervals[second_key] = []
		second_intervals[second_key].append(ms)
		# Record the quality tier alongside frame time to reveal whether a stall
		# persists after the 3D render target has stepped down.
		if not quality_by_second.has(second_key): quality_by_second[second_key] = []
		quality_by_second[second_key].append(game.quality_step)
		monitor_samples.process_ms.append(float(Performance.get_monitor(Performance.TIME_PROCESS))*1000.0)
		monitor_samples.physics_ms.append(float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))*1000.0)
		monitor_samples.draw_calls.append(float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
	previous=now
	if elapsed>12.0 and not ordered and game.world.people[0].get_meta("seated",false):
		ordered=true
		game.request_order(0)
	if elapsed>27.0 and not second and game.world.people[1].get_meta("seated",false):
		second=true
		game.request_order(1)
	if elapsed>27.0 and not gacha_stress:
		gacha_stress=true
		game.show_gacha()
		game.draw_prize()
	if elapsed>18.0 and not reward_stress:
		reward_stress=true
		var at=Vector2(800,420)
		game.fx.number_pop(at,128,Color("f8c85e"),"coin_still",46)
		game.fx.number_pop(at+Vector2(80,-80),42,Color("8fdcff"),"",34,"+"," EXP")
		game.fx.number_pop(at+Vector2(-100,-80),3,Color("ff7d98"),"heart",30)
		game.fx.dish_pop(game.recipe_icons[0],at+Vector2(120,60),"完美出爐！",3,Color("f8c85e"))
	if elapsed>34.0 and not ceremony_stress:
		ceremony_stress=true
		game.reveal_locked = false
		game.close_sheet()
		game.ceremony.play("close","打烊囉","",true)
	if elapsed<42.0 or intervals.is_empty(): return
	set_process(false)
	var total=intervals.reduce(func(x,y): return x+y,0.0)
	intervals.sort()
	var phase_report = {}
	var monitors = {}
	for key in monitor_samples:
		var values: Array = monitor_samples[key]
		values.sort()
		monitors[key] = {"p50":values[int(values.size()*0.50)],"p95":values[int(values.size()*0.95)]}
	var second_report = {}
	for sec in second_intervals:
		var values: Array = second_intervals[sec]
		values.sort()
		second_report[str(sec)] = {"frames":values.size(),"p95_ms":values[int(values.size()*0.95)],"quality":quality_by_second[sec].back()}
	for key in phase_intervals:
		var values: Array = phase_intervals[key]
		if values.is_empty(): continue
		values.sort()
		phase_report[key] = {"frames":values.size(),"p95_ms":values[int(values.size()*0.95)],"p99_ms":values[int(values.size()*0.99)],"max_ms":values.back()}
	var report={"model":OS.get_model_name(),"completed_unix":Time.get_unix_time_from_system(),"sample_seconds":total/1000.0,"frames":intervals.size(),"average_fps":intervals.size()*1000./total,"p50_ms":intervals[int(intervals.size()*.50)],"p95_ms":intervals[int(intervals.size()*.95)],"p99_ms":intervals[int(intervals.size()*.99)],"slowest_ms":intervals.back(),"served":game.state.data.served,"reward_stress":reward_stress,"gacha_stress":gacha_stress,"ceremony_stress":ceremony_stress,"phases":phase_report,"seconds":second_report,"monitors":monitors,"render_width":game.viewport.size.x,"render_height":game.viewport.size.y,"geometry_scale":game.viewport.scaling_3d_scale,"msaa":game.viewport.msaa_3d}
	var file=FileAccess.open("user://frame_sample.json",FileAccess.WRITE)
	if file: file.store_string(JSON.stringify(report,"  ")); file.close()
	await RenderingServer.frame_post_draw
	game.viewport.get_texture().get_image().save_png("user://frame_sample.png")
	# Restore the real restaurant immediately after the one-shot QA route.
	get_tree().call_deferred("reload_current_scene")
