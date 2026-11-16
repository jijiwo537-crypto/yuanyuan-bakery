extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)

func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	game.state.save_path = "user://reward_visual_only.json"
	game.state.data.tutorial = true
	root.add_child(game)
	await create_timer(1.0).timeout
	game.close_sheet()
	game.fx.number_pop(Vector2(480,320),128,Color("f8c85e"),"coin_still",46)
	game.fx.number_pop(Vector2(1000,320),42,Color("8fdcff"),"",34,"+"," EXP")
	game.fx.number_pop(Vector2(450,540),3,Color("ff7d98"),"heart",34)
	game.fx.float_text(Vector2(950,540),"下一份！",Color("f8c85e"),32)
	game.fx.dish_pop(game.recipe_icons[0],Vector2(750,440),"完美出爐！",3,Color("f8c85e"))
	game.fx.xp_bar.show = 2.0
	game.fx.xp_bar.k = 0.62
	await create_timer(0.36).timeout
	await capture("res://docs/reward_visual.png")
	game.ceremony.play("open","開店囉！","",true)
	await create_timer(1.1).timeout
	await capture("res://docs/open_visual.png")
	print("REWARD VISUAL CAPTURED")
	quit()
