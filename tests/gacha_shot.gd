extends SceneTree
## Captures the gacha stage idle and after a prize reveal (GACHA_OUT dir).
func _initialize() -> void:
	call_deferred("run")
func capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)
func run() -> void:
	var out = OS.get_environment("GACHA_OUT")
	var game = load("res://scenes/main.tscn").instantiate()
	game.state.save_path = "user://gacha_shot_only.json"
	root.add_child(game)
	await create_timer(1.5).timeout
	game.close_sheet()
	game.show_gacha()
	await create_timer(2.0).timeout
	await capture(out+"/g_idle.png")
	var it = game.state.catalog.recipes[3].duplicate()
	it.rarity = 3
	game.play_gacha(it,true)
	for i in range(40):
		await create_timer(0.5).timeout
		var g = game.gacha
		var k = InputEventKey.new()
		k.keycode = KEY_SPACE
		k.pressed = true
		Input.parse_input_event(k)
		if g.phase == "done" and g.pt > 1.5: break
	await create_timer(2.5).timeout
	await capture(out+"/g_done.png")
	print("GACHA SHOT ", game.gacha.phase)
	quit()
