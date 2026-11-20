extends SceneTree
## Measures the 3D picture's render time (CPU and GPU) at phone resolution,
## averaged over a steady stretch, for comparing changes that must not alter
## the image. godot --path . --resolution 2556x1179 --script res://tests/gpu_cost.gd
var game

func _initialize() -> void: call_deferred("run")

func sample(label: String, frames: int = 12) -> void:
	var vp = game.viewport.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp,true)
	for i in 20: await process_frame
	var cpu = 0.0
	var gpu = 0.0
	var draws = 0.0
	for i in frames:
		await process_frame
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	print("%-28s gpu %7.2f ms  cpu %6.2f ms  draws %5.0f  prims %8.0f  (%s)" % [label,gpu/frames,cpu/frames,draws/frames,Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),game.viewport.size])

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.state.save_path = "user://gpu_cost_test_only.json"
	game.state.data.tutorial = true
	root.add_child(game)
	for i in 60: await process_frame
	game.close_sheet()
	game.start_day()
	game.state.patience_rate = 0.0
	for i in 200: await process_frame
	await sample("service")
	if OS.has_environment("QUICK"):
		quit()
		return
	var sun = game.world.sun
	sun.shadow_enabled = false
	await sample("(no sun shadow)")
	sun.shadow_enabled = true
	game.world.atmosphere.set_shader_parameter("sunlight_enabled",false)
	await sample("(no window light)")
	game.world.atmosphere.set_shader_parameter("sunlight_enabled",true)
	game.world.env.glow_enabled = false
	await sample("(no glow)")
	game.world.env.glow_enabled = true
	game.viewport.msaa_3d = Viewport.MSAA_DISABLED
	await sample("(no msaa)")
	quit()
