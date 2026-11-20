extends SceneTree
## Captures reward lettering, the baking minigame and the level bar at chosen
## frames. Run with --fixed-fps 60 so every capture lands on the same frame.
##   SHOTS=text,mini,xp,kitchen  OUT=/path  godot --path . --fixed-fps 60 --script res://tests/fx_shots.gd
var game
var out_dir = "res://docs/"

func _initialize() -> void:
	call_deferred("run")

func wait(frames: int) -> void:
	for i in range(frames): await process_frame

func capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir+name+".png")
	print("CAPTURE ",name)

func run() -> void:
	if OS.has_environment("OUT"): out_dir = OS.get_environment("OUT")
	var shots = OS.get_environment("SHOTS").split(",") if OS.has_environment("SHOTS") else PackedStringArray(["text","mini","xp"])
	game = load("res://scenes/main.tscn").instantiate()
	game.state.save_path = "user://fx_shots_test_only.json"
	for path in [game.state.save_path,game.state.save_path+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	game.state.data.tutorial = true
	root.add_child(game)
	await wait(50)
	game.modal.visible = false
	game.close_sheet()
	await wait(10)
	if OS.has_environment("FREEZE"):
		# Hold the 3D picture so 2D-only captures render quickly.
		game.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for s in shots:
		if has_method("shot_"+s): await call("shot_"+s)
	for path in [game.state.save_path,game.state.save_path+".bak"]:
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)
	quit()

func shot_text() -> void:
	var fx = game.fx
	fx.number_pop(Vector2(330,330),128,game.GOLD,"coin_still",46)
	fx.number_pop(Vector2(330,470),12,fx.XP_BLUE,"",34,"+"," EXP")
	fx.number_pop(Vector2(330,590),2,Color("ff7d98"),"heart",30)
	fx.float_text(Vector2(330,700),"下一份！",game.GOLD,26)
	fx.dish_pop(game.recipe_icons[0],Vector2(800,420),"完美出爐！",3,game.GOLD)
	fx.dish_pop(game.recipe_icons[1],Vector2(1250,360),"完成！",1,game.GOLD)
	fx.dish_pop(game.recipe_icons[2],Vector2(1250,640),"好吃！",2,game.GOLD)
	fx.float_text(Vector2(800,700),"好感度 Lv.3",Color("ff7d98"),40)
	await wait(8)
	await capture("text_a")
	await wait(40)
	await capture("text_b")
	await wait(60)

func shot_mini() -> void:
	var m = game.minigame
	# Real dishes, each at one of its own steps: [recipe id, step index].
	var picks = [["pudding",0],["toast_crumble",0],["toast_crumble",1],["latte",1]]
	var names = ["whisk","spread","oven","pour"]
	for n in range(picks.size()):
		var index = 0
		for i in range(game.state.catalog.recipes.size()):
			if str(game.state.catalog.recipes[i].id) == picks[n][0]: index = i
		var r = game.state.recipe(index)
		m.dish = r
		m.start(r.steps,{"whisk":0,"oven":0,"piping":0},Color(str(r.color)))
		m.step = picks[n][1]
		m.begin_step()
		m.visible = true
		await wait(20)
		if n == 0: await capture("mini_ready")
		await wait(45)
		match m.mech():
			"tap": m.taps = 4
			"hold":
				m.fill = 0.58
				m.holding = true
		await wait(8)
		await capture("mini_"+names[n])
		m.holding = false
	for g in range(5):
		m.start(["oven","whisk"],{"whisk":0,"oven":0,"piping":0},Color("f8c85e"))
		await wait(62)
		m.grade(g)
		await wait(16)
		await capture("mini_grade%d" % g)
		await wait(34)
	m.visible = false

func shot_xp() -> void:
	game.fx.xp_gain(Vector2(700,500),12,3,0.2,0.62,false)
	await wait(56)
	await capture("xp_a")
	await wait(30)
	await capture("xp_b")
	game.fx.level_up(4)
	await wait(50)
	await capture("levelup")

## Close views of the work area from a few angles, to check nothing floats.
func shot_kitchen() -> void:
	var w = game.world
	w.set_process(false)
	var views = [[Vector3(1.0,5.2,3.6),Vector3(1.0,1.0,-2.6)],[Vector3(5.5,3.2,0.6),Vector3(1.5,1.0,-2.4)],[Vector3(-3.5,3.4,1.2),Vector3(0.5,1.0,-2.4)],[Vector3(1.2,2.4,1.6),Vector3(1.0,1.2,-0.8)]]
	for i in range(views.size()):
		w.camera.position = views[i][0]
		w.camera.look_at(views[i][1])
		w.camera.fov = 42
		await wait(3)
		await capture("kitchen%d" % i)
	w.set_process(true)

func reward_samples() -> void:
	var fx = game.fx
	fx.number_pop(Vector2(300,250),128,game.GOLD,"coin_still",46)
	fx.number_pop(Vector2(300,380),12,fx.XP_BLUE,"",34,"+"," EXP")
	fx.number_pop(Vector2(300,490),2,Color("ff7d98"),"heart",30)
	fx.float_text(Vector2(300,600),"下一份！",game.GOLD,26)
	fx.float_text(Vector2(300,720),"好感度 Lv.3",Color("ff7d98"),40)
	fx.dish_pop(game.recipe_icons[0],Vector2(800,330),"完美出爐！",3,game.GOLD)
	fx.dish_pop(game.recipe_icons[1],Vector2(1250,300),"完成！",1,game.GOLD)
	fx.dish_pop(game.recipe_icons[2],Vector2(1250,620),"好吃！",2,game.GOLD)

## The reward words on the left and centre, the five baking grades down the right.
func shot_styles() -> void:
	var only = OS.get_environment("STYLE") if OS.has_environment("STYLE") else ""
	for name in PopText.STYLES:
		if only != "" and not only.split(",").has(name): continue
		PopText.set_style(name)
		var fx = game.fx
		fx.number_pop(Vector2(250,250),128,game.GOLD,"coin_still",46)
		fx.number_pop(Vector2(250,370),12,fx.XP_BLUE,"",34,"+"," EXP")
		fx.number_pop(Vector2(250,480),2,Color("ff7d98"),"heart",30)
		fx.float_text(Vector2(250,590),"下一份！",game.GOLD,26)
		fx.float_text(Vector2(250,700),"好感度 Lv.3",Color("ff7d98"),40)
		fx.dish_pop(game.recipe_icons[0],Vector2(720,300),"完美出爐！",3,game.GOLD)
		fx.dish_pop(game.recipe_icons[2],Vector2(560,620),"好吃！",2,game.GOLD)
		fx.dish_pop(game.recipe_icons[1],Vector2(880,620),"完成！",1,game.GOLD)
		for g in range(5):
			var look: Dictionary = MiniGame.GRADE_LOOK[4-g]
			var w = PopText.spawn(fx,Vector2(1280,170+g*135),MiniGame.GRADES[4-g],look.size,look.palette,null,0.0,3.0,"ink")
			w.rise = 0.0
			w.mood = "sad" if g == 4 else "happy"
		await wait(60)
		await capture("style_"+name)
		await wait(140)

func shot_still() -> void:
	await wait(4)
	await capture("still")
	print("render ",game.viewport.size," scale ",game.render_scale," window ",DisplayServer.window_get_size())

## Every reward word in its own colours (data/lettering.json), as the game
## draws them; compared against the lettering studio's preview.
func shot_words() -> void:
	var fx = game.fx
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/lettering.json"))
	var i = 0
	for k in d.texts:
		var t = d.texts[k]
		var w = PopText.spawn(fx,Vector2(230+(i%4)*380,150+(i/4)*150),t.sample,58,"gold",null,0.0,4.0,t.style,k)
		w.rise = 0.0
		i += 1
	await wait(40)
	await capture("words")
	await wait(200)

## The pops of one served dish, placed as main.gd places them.
func shot_serve() -> void:
	var fx = game.fx
	var from = Vector2(800,520)
	fx.number_pop(from+Vector2(0,-60),12,game.GOLD,"coin_still",46)
	fx.number_pop(from+Vector2(20,-10)+Vector2(60,-100),1,game.PINK,"star_still",38)
	fx.xp_gain(from+Vector2(-70,-20),5,3,0.2,0.4,false)
	fx.number_pop(from+Vector2(110,-30),1,Color("ff7d98"),"heart",30)
	fx.float_text(from+Vector2(0,-110),"好感度 Lv.3",Color("ff7d98"),40,"","love")
	for f in [10,30,60]:
		await wait(f-(0 if f == 10 else (10 if f == 30 else 30)))
		await capture("serve_%d" % f)
	await wait(120)

func shot_combo() -> void:
	var b = game.combo_banner
	game.day_running = true
	for n in [3,8,12]:
		game.state.data.combo = n
		game.state.data.combo_remaining = 15.0
		b.hit(n)
		await wait(8)
		await capture("combo_%d_hit" % n)
		await wait(40)
		await capture("combo_%d" % n)
	game.day_running = false
	game.state.data.combo = 0
	await wait(20)

func shot_daystart() -> void:
	game.show_day_start()
	await wait(40)
	await capture("daystart")
	game.close_sheet()
	await wait(5)

func shot_gacha() -> void:
	game.state.data.stars = 20
	game.show_gacha()
	await wait(20)
	game.draw_prize()
	var g = game.gacha
	for i in range(400):
		await wait(1)
		if g.phase == "tap" and g.pt > 0.4: break
	await capture("gacha_tap0")
	for n in range(3):
		g.tap()
		await wait(30)
		await capture("gacha_tap%d" % (n+1))
	game.reveal_locked = false
	game.close_sheet()
	await wait(5)

func shot_goals() -> void:
	await wait(10)
	await capture("goals_hud")
	game.show_checkin(true)
	await wait(50)
	await capture("checkin_a")
	game.state.progress.record("serve",6)
	game.state.progress.record("bake",3)
	game.state.progress.record("perfect",2)
	for b in game.sheet.find_children("*","CandyButton",true,false):
		if b.text == "簽到領取": b.pressed.emit()
	await wait(40)
	await capture("checkin_b")
	game.show_quests("main")
	await wait(40)
	await capture("quest_main")
	game.show_quests("daily")
	await wait(40)
	await capture("quest_daily")
	game.show_quests("weekly")
	await wait(40)
	await capture("quest_weekly")
	game.show_quests("side")
	await wait(40)
	await capture("quest_side")

func shot_story() -> void:
	game.state.data.day = 3
	for c in game.state.catalog.characters: game.state.data.affection[c.id] = 10
	game.start_day()
	var slot = -1
	for i in range(600):
		await process_frame
		game.day_time = 0.0
		for s in range(game.world.people.size()):
			var p = game.world.people[s]
			if is_instance_valid(p) and p.get_meta("seated",false): slot = s
		if slot >= 0: break
	print("seated slot ",slot)
	await wait(30)
	var gid = game.guest_id_at(slot)
	var ev = ""
	for e in game.story.book.events:
		if e.guest == gid and ev.is_empty(): ev = e.id
	print("guest ",gid," event ",ev)
	game.story.offers[slot] = ev
	game.refresh()
	await wait(20)
	await capture("story_mark")
	game.play_story(slot)
	await wait(70)
	await capture("story_a")
	var player: StoryPlayer = null
	for c in game.ui.get_children():
		if c is StoryPlayer: player = c
	for k in range(4):
		player.text_label.visible_characters = player.full
		player.next()
		await wait(30)
	await capture("story_choice")
	player.skip_all()
	await wait(60)
	print("request ",game.story.request," order ",game.state.data.orders[slot])
	await capture("story_after")
	game.served_bonus(slot,0,{"coins":20,"guest":gid},false,true,ev,game.world.people[slot])
	await wait(70)
	await capture("story_ending")
	for c in game.ui.get_children():
		if c is StoryPlayer: c.skip_all()
	await wait(60)
	print("done ",game.story.is_done(ev))

func shot_store() -> void:
	game.state.data.coins = 3000
	game.state.data.xp = 400
	game.show_store("new")
	await wait(40)
	await capture("store_new")
	game.show_store("menu")
	await wait(30)
	await capture("store_menu")
	game.show_checkin(false)
	await wait(30)
	await capture("checkin_new")

## Every dish on one sheet, large, to check the models.
func shot_dishes() -> void:
	var vp = SubViewport.new()
	vp.size = Vector2i(1600,900)
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var stage = Node3D.new()
	vp.add_child(stage)
	var env = WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("f3e6cf")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("fff1da")
	env.environment.ambient_light_energy = 0.6
	stage.add_child(env)
	var sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40,-35,0)
	sun.light_energy = 1.3
	stage.add_child(sun)
	var cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 4.6
	cam.position = Vector3(0,2.2,6)
	stage.add_child(cam)
	cam.look_at(Vector3(0,0.3,0))
	BakeryWorld.InkCamera.install(cam,false,1.15)
	var first = int(OS.get_environment("FIRST")) if OS.has_environment("FIRST") else 19
	for k in range(24):
		var i = first+k
		if i >= game.state.catalog.recipes.size(): break
		var d = game.world.dessert(stage,Vector3((k%8-3.5)*1.0,0,(k/8-1)*1.1),i,0.95)
		d.rotation.y = 0.5
	await wait(10)
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png(out_dir+"dishes.png")
	print("CAPTURE dishes")

func shot_box() -> void:
	game.state.data.stars = 99
	game.state.data.pity_legend = 59
	game.show_gacha()
	await wait(30)
	await capture("box_idle")
	game.draw_prize()
	await wait(50)
	await capture("box_lift")
	await wait(60)
	await capture("box_tap")
	for k in range(3):
		if game.gacha.phase == "tap": game.gacha.tap()
		await wait(35)
	await capture("box_tier")
	print("phase ",game.gacha.phase," tier ",game.gacha.tier," item ",game.gacha.item)
	if game.gacha.phase != "open" and game.gacha.phase != "done": game.gacha.open_capsule()
	await wait(25)
	await capture("box_open")
	await wait(160)
	await capture("box_result")

func shot_tutorial() -> void:
	game.start_tutorial()
	var tour: Tutorial = null
	for c in game.ui.get_children():
		if c is Tutorial: tour = c
	await wait(60)
	await capture("tut_1")
	tour.next_step()
	await wait(60)
	await capture("tut_2")
	game.start_day()
	for i in range(900):
		await process_frame
		if tour.at >= 3: break
	await wait(40)
	await capture("tut_pin")

func shot_results() -> void:
	game.day_stats = {"earned":180,"served":9,"arrived":9,"missed":0,"tips":12,"best":0,"perfect":5,"hearts":2,"stars":2}
	game.show_results()
	await wait(150)
	await capture("results")
	game.show_settings()
	await wait(40)
	await capture("settings_text")

func shot_piping() -> void:
	var m = game.minigame
	var ids = ["cupcake","waffle_choco","waffle_honey","toast_berry","soda_blue","foam_tea","vienna","latte"]
	for id in ids:
		var i = game.state.recipe_index(id)
		var r = game.state.recipe(i)
		m.dish = r
		var step = "pour" if id == "latte" else "piping"
		m.start([step],{"whisk":0,"oven":0,"piping":0},Color(r.color))
		m.visible = true
		m.intro = 0.0
		m.holding = true
		m.fill = 0.95 if step == "piping" else 0.75
		await wait(6)
		await capture("pipe_"+id)
	m.visible = false

func shot_prizes() -> void:
	game.state.data.stars = 99
	game.show_gacha()
	await wait(20)
	var g = game.gacha
	g.phase = "done"
	var items = [{"prize":"coins","rarity":0},{"prize":"xp","rarity":1},{"prize":"ticket","rarity":2,"recipe":game.state.recipe_index("cupcake")},{"prize":"recipe","rarity":3,"recipe":game.state.recipe_index("waffle_berry")},{"prize":"gems","rarity":4}]
	for k in range(items.size()):
		var n = Node3D.new()
		g.prize_stage.add_child(n)
		g.prize_model(n,items[k])
		n.position = Vector3(-2.2+k*1.1,0.9,1.0)
		n.scale = Vector3.ONE*1.1
		if k == 0: g.prize = n
	g.cam_goal_pos = Vector3(0,1.6,6.6)
	g.cam_goal_look = Vector3(0,1.15,1.0)
	g.machine.visible = false
	await wait(60)
	await capture("prizes")
