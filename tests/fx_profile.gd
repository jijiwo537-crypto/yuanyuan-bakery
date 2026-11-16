extends SceneTree
## Frame-time profile of the reward effects with the dummy renderer, so what is
## measured is the CPU side: script, canvas draw building and glyph rasterising.
##   godot --headless --path . --fixed-fps 60 --script res://tests/fx_profile.gd
var game
var last = 0
var samples: Array = []
var label = "boot"

func _initialize() -> void:
	call_deferred("run")

func tick(frames: int) -> void:
	for i in range(frames):
		await process_frame
		var now = Time.get_ticks_usec()
		samples.append([label,(now-last)/1000.0])
		last = now

func section(name: String, frames: int) -> void:
	label = name
	await tick(frames)

func run() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	game.state.save_path = "user://fx_profile_test_only.json"
	for path in [game.state.save_path,game.state.save_path+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	game.state.data.tutorial = true
	root.add_child(game)
	last = Time.get_ticks_usec()
	await section("boot",90)
	game.modal.visible = false
	game.close_sheet()
	await section("idle",60)
	var fx = game.fx
	fx.number_pop(Vector2(330,330),128,game.GOLD,"coin_still",46)
	await section("coin number",100)
	fx.number_pop(Vector2(330,330),64,game.GOLD,"coin_still",46)
	await section("coin number again",100)
	game.reward_fly(game.coin_pill,"coin",Vector2(700,500),48)
	await section("coin fountain",150)
	fx.xp_gain(Vector2(700,500),12,3,0.2,0.62,false)
	await section("xp gain",160)
	fx.dish_pop(game.recipe_icons[0],Vector2(800,420),"完美出爐！",3,game.GOLD)
	fx.burst(Vector2(800,350),game.GOLD,54)
	await section("dish perfect",130)
	fx.dish_pop(game.recipe_icons[1],Vector2(800,420),"好吃！",2,game.GOLD)
	await section("dish good",130)
	fx.float_text(Vector2(500,500),"下一份！",game.GOLD,26)
	await section("next order",100)
	fx.number_pop(Vector2(500,400),2,Color("ff7d98"),"heart",30)
	await section("heart",100)
	game.combo_hit(3,Vector2(700,400))
	await section("combo",120)
	fx.level_up(4)
	await section("level up",160)
	var m = game.minigame
	m.start(["whisk","oven","piping"],{"whisk":0,"oven":0,"piping":0},Color("f8c85e"))
	await section("minigame open",80)
	m.grade(4)
	await section("minigame perfect",60)
	m.grade(2)
	await section("minigame good",60)
	m.visible = false
	var by = {}
	var order = []
	for s in samples:
		if not by.has(s[0]): by[s[0]] = []; order.append(s[0])
		by[s[0]].append(s[1])
	print("%-22s %8s %8s %8s  %s" % ["section","avg ms","p95 ms","worst","frames over 8 ms"])
	for name in order:
		var a: Array = by[name]
		var sum = 0.0
		var over = 0
		for v in a:
			sum += v
			if v > 8.0: over += 1
		var sorted = a.duplicate()
		sorted.sort()
		print("%-22s %8.2f %8.2f %8.2f  %d" % [name,sum/a.size(),sorted[int(a.size()*0.95)],sorted.back(),over])
	for path in [game.state.save_path,game.state.save_path+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	quit()
