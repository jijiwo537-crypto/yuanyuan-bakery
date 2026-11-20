extends SceneTree
## Turns off one visual system at a time during service and measures what it
## costs the 3D picture (GPU and CPU render time, draw calls), at phone size.
## xvfb-run godot --path . --resolution 2556x1179 --script res://tests/gpu_audit.gd
var game

func _initialize() -> void: call_deferred("run")

func sample(label: String, frames: int = 16) -> Array:
	var vp = game.viewport.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp,true)
	for i in 12: await process_frame
	var cpu = 0.0
	var gpu = 0.0
	var draws = 0.0
	var prims = 0.0
	for i in frames:
		await process_frame
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	print("%-26s gpu %7.2f ms  cpu %6.2f ms  draws %5.0f  prims %7.0f" % [label,gpu/frames,cpu/frames,draws/frames,prims/frames])
	return [gpu/frames,cpu/frames,draws/frames]

func toggle(label: String, off: Callable, on: Callable) -> void:
	off.call()
	await sample(label)
	on.call()

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.state.save_path = "user://gpu_audit_test_only.json"
	game.state.data.tutorial = true
	root.add_child(game)
	for i in 60: await process_frame
	game.close_sheet()
	game.start_day()
	game.state.patience_rate = 0.0
	for i in 240: await process_frame
	print("viewport ",game.viewport.size)
	var w = game.world
	await sample("BASELINE")
	var ink: MeshInstance3D = null
	for c in w.camera.get_children(): if c is MeshInstance3D: ink = c
	await toggle("- ink outline pass",func(): ink.visible = false,func(): ink.visible = true)
	await toggle("- sun shadow",func(): w.sun.shadow_enabled = false,func(): w.sun.shadow_enabled = true)
	await toggle("- msaa",func(): game.viewport.msaa_3d = Viewport.MSAA_DISABLED,func(): game.viewport.msaa_3d = Viewport.MSAA_2X)
	await toggle("- glow",func(): w.env.glow_enabled = false,func(): w.env.glow_enabled = true)
	await toggle("- ssao/ssil/sdfgi",func(): w.env.ssao_enabled = false,func(): pass)
	await toggle("- evening lights node",func(): w.ambience.visible = false,func(): w.ambience.visible = true)
	await toggle("- outdoor",func(): w.outdoor.visible = false,func(): w.outdoor.visible = true)
	await toggle("- river",func(): w.river.visible = false,func(): w.river.visible = true)
	await toggle("- lake",func(): w.lake.visible = false,func(): w.lake.visible = true)
	await toggle("- guests",func(): w.customer_root.visible = false,func(): w.customer_root.visible = true)
	await toggle("- world fx",func(): w.fx.visible = false,func(): w.fx.visible = true)
	var size = game.viewport.size
	await toggle("half resolution (info)",func(): game.viewport.size = size/2,func(): game.viewport.size = size)
	print("env: glow ",w.env.glow_enabled," ssao ",w.env.ssao_enabled," ssil ",w.env.ssil_enabled," sdfgi ",w.env.sdfgi_enabled," fog ",w.env.fog_enabled," volumetric ",w.env.volumetric_fog_enabled)
	print("sun shadow splits ",w.sun.directional_shadow_mode," max dist ",w.sun.directional_shadow_max_distance," blur ",w.sun.shadow_blur)
	print("shadow atlas ",ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/size"), " soft quality ",ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality"))
	var lights = 0
	for n in w.find_children("*","Light3D",true,false): if n.visible: lights += 1
	print("lights visible ",lights)
	quit()
