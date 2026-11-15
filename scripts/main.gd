extends Node

const INK = Color("f3e5c8")
const MUTED = Color("b7b9ab")
const GREEN = Color("4e7567")
const PINK = Color("b97b82")
const GOLD = Color("ddb775")
const GLASS = Color(0.09,0.16,0.16,0.94)
const SOFT = Color(0.19,0.27,0.26,0.96)
var state = BakeryState.new()
var world: BakeryWorld
var feedback: BakeryFeedback
var ui: Control
var fx: BakeryFX
var modal: Control
var sheet: Panel
var active_tab = ""
var coin_label: Label
var star_label: Label
var level_label: Label
var mission: Label
var xp_bar: BakeryMeter
var job_label: Label
var job_bar: BakeryMeter
var toast_label: Label
var toast_tween: Tween
var font = preload("res://assets/fonts/NotoSansTC-Regular.otf")
var viewport: SubViewport
var auto_timer = 0.0
var save_timer = 0.0
var boost_cooldown = 0.0
var drag_start = Vector2.ZERO
var dragging = false
var reveal_item: Node3D
var reveal_view: SubViewport
var reveal_locked = false
var sounds_timer = 0.0
var render_scale := 1.0
var game_margin := Vector2.ZERO
var scene_rect: TextureRect
var pins: Array[Control] = []
var recipe_icons: Array[Texture2D] = []
var conversation: Panel
var info_label: Label
var bake_button: Button
var performance_elapsed = 0.0
var performance_frames = 0
var pending_slot = -1
var waiting_for_bake = false
var patience_bars: Array = []
var job_box: Control
var rhythm: BakingRhythm
var combo_label: Label
var action_label: Label
var prize_camera: Camera3D

func _ready() -> void:
	var measuring = OS.is_debug_build() and FileAccess.file_exists("user://measure_next_launch")
	if measuring:
		DirAccess.remove_absolute("user://measure_next_launch")
		state.save_path = "user://device_measure_only.json"
		state.data.tutorial = true
		state.data.guests = [0,1,2]
	else: state.load_game()
	feedback = BakeryFeedback.new()
	add_child(feedback)
	ui = Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ui)
	var theme = Theme.new()
	theme.default_font = font
	theme.default_font_size = 20
	ui.theme = theme
	build_ui()
	fit_playfield()
	get_viewport().size_changed.connect(fit_playfield)
	refresh()
	if state.offline_reward > 0: call_deferred("welcome_back")
	elif not state.data.tutorial: call_deferred("show_intro")
	get_tree().auto_accept_quit = false
	if measuring:
		var benchmark=preload("res://scripts/device_frame_sample.gd").new()
		add_child(benchmark)
		benchmark.start(self)

func fit_playfield() -> void:
	var extent = get_viewport().get_visible_rect().size
	game_margin = (extent-Vector2(1600,900))*0.5
	ui.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	ui.position = game_margin
	ui.size = Vector2(1600,900)
	render_scale = clampf(float(DisplayServer.window_get_size().y)/extent.y,1.0,1.04) if OS.get_name()=="iOS" else 1.0
	viewport.size = Vector2i((extent*render_scale).round())
	scene_rect.position = -game_margin
	scene_rect.size = extent

func world_to_ui(point: Vector3) -> Vector2:
	return world.camera.unproject_position(point)/render_scale-game_margin

func style(color: Color, radius: int = 16, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.border_color = border
	s.set_border_width_all(1 if border.a > 0 else 0)
	s.content_margin_left = 12
	s.content_margin_right = 12
	return s

func panel(parent: Node, rect: Rect2, color: Color = GLASS, radius: int = 20) -> Panel:
	var p = Panel.new()
	p.position = rect.position
	p.size = rect.size
	var s = style(color,radius,Color(0.85,0.74,0.5,0.22))
	s.shadow_color = Color(0.02,0.06,0.06,0.23)
	s.shadow_size = 12
	s.shadow_offset = Vector2(0,5)
	p.add_theme_stylebox_override("panel",s)
	parent.add_child(p)
	return p

func label(parent: Node, text: String, rect: Rect2, size: int = 20, color: Color = INK, alignment: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l = Label.new()
	l.text = text
	l.position = rect.position
	l.size = rect.size
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	l.horizontal_alignment = alignment
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_shadow_color",Color(0.08,0.10,0.08,0.65))
	l.add_theme_constant_override("shadow_offset_x",1)
	l.add_theme_constant_override("shadow_offset_y",2)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func button(parent: Node, text: String, rect: Rect2, action: Callable, color: Color = GREEN, text_color: Color = INK, font_size: int = 20) -> Button:
	var b = Button.new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.add_theme_font_size_override("font_size",font_size)
	for key in ["font_color","font_hover_color","font_pressed_color"]: b.add_theme_color_override(key,text_color)
	b.add_theme_color_override("font_disabled_color",Color("89958d"))
	b.add_theme_stylebox_override("normal",style(color,14,Color(0.8,0.7,0.45,0.23) if color.a > 0 else Color.TRANSPARENT))
	b.add_theme_stylebox_override("hover",style(color.lightened(0.08),14,GOLD*Color(1,1,1,0.6)))
	b.add_theme_stylebox_override("pressed",style(color.darkened(0.1),14))
	b.add_theme_stylebox_override("disabled",style(Color("32413c"),14))
	b.add_theme_stylebox_override("focus",style(Color.TRANSPARENT,14,GOLD))
	b.pivot_offset = rect.size/2
	b.button_down.connect(func():
		if state.data.motion: b.create_tween().tween_property(b,"scale",Vector2.ONE*0.94,0.08))
	b.button_up.connect(func(): b.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(b,"scale",Vector2.ONE,0.22))
	b.pressed.connect(func(): feedback.play("tap"); action.call())
	parent.add_child(b)
	return b

func icon_button(parent: Node, kind: String, pos: Vector2, action: Callable, hint: String) -> Button:
	var b = button(parent,"",Rect2(pos,Vector2(62,62)),action,GLASS)
	b.tooltip_text = hint
	var icon = BakeryIcon.new()
	icon.kind = kind
	icon.position = Vector2(4,4)
	icon.size = Vector2(54,54)
	b.add_child(icon)
	b.add_theme_stylebox_override("normal",style(Color(0.10,0.16,0.14,0.64),31,Color(0.85,0.72,0.44,0.45)))
	b.add_theme_stylebox_override("hover",style(Color(0.18,0.25,0.21,0.9),31,GOLD))
	return b

func progress(parent: Node, rect: Rect2, color: Color = GOLD) -> BakeryMeter:
	var p = BakeryMeter.new()
	p.position = rect.position
	p.size = rect.size
	p.fill_color = color
	parent.add_child(p)
	return p

func build_ui() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1600,900)
	viewport.own_world_3d = true
	viewport.msaa_3d = Viewport.MSAA_2X if OS.get_name()=="iOS" else Viewport.MSAA_4X
	world = BakeryWorld.new()
	viewport.add_child(world)
	add_child(viewport)
	scene_rect = TextureRect.new()
	scene_rect.texture = viewport.get_texture()
	scene_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var resolve := ShaderMaterial.new()
	resolve.shader = preload("res://shaders/edge_resolve.gdshader")
	scene_rect.material = resolve
	scene_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	scene_rect.size = Vector2(1600,900)
	scene_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	scene_rect.gui_input.connect(scene_input)
	ui.add_child(scene_rect)
	world.tapped.connect(world_tap)
	world.ground_tapped.connect(func(point): pending_slot = -1; waiting_for_bake = false; world.walk_to(point); action_label.text = "")
	world.arrived.connect(manager_arrived)
	make_recipe_icons()
	# HUD stays in the corners. Everything in the shop is directly touchable.
	var brand = Control.new()
	brand.position = Vector2(28,24)
	ui.add_child(brand)
	label(brand,"圓圓的甜點店",Rect2(22,10,285,42),29)
	level_label = label(brand,"Lv.1 · 初心小店",Rect2(24,55,270,26),16,GOLD)
	xp_bar = progress(ui,Rect2(49,127,280,4))
	mission = label(ui,"今日心願：送出 6 份甜點",Rect2(40,145,370,31),17,Color("d8d8c0"))
	var currency = Control.new()
	currency.position = Vector2(1178,28)
	ui.add_child(currency)
	label(currency,"●",Rect2(16,8,35,45),26,GOLD)
	coin_label = label(currency,"280",Rect2(56,8,95,45),25)
	label(currency,"✦",Rect2(160,8,35,45),27,Color("e9b3c4"))
	star_label = label(currency,"6",Rect2(199,8,65,45),25)
	icon_button(ui,"settings",Vector2(1480,28),show_settings,"設定")
	button(ui,"每日心意",Rect2(1360,89,100,32),daily_gift,Color.TRANSPARENT,GOLD,15)
	label(ui,"●  OPEN",Rect2(692,29,215,35),17,Color("ede5c5"),HORIZONTAL_ALIGNMENT_CENTER)
	label(ui,"午後  /  微風與奶油香",Rect2(625,65,350,28),14,Color("bbcabd"),HORIZONTAL_ALIGNMENT_CENTER)
	combo_label = label(ui,"",Rect2(600,110,400,43),28,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	action_label = label(ui,"",Rect2(500,757,600,42),21,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	info_label = label(ui,"輕點地板移動 · 輕點客人，圓圓會親自端送甜點",Rect2(410,837,780,30),16,Color("c1cbbf"),HORIZONTAL_ALIGNMENT_CENTER)
	var job = Control.new()
	job_box = job
	job.position = Vector2(1250,771)
	ui.add_child(job)
	job_label = label(job,"烤箱待命",Rect2(17,11,270,28),17,MUTED)
	job_bar = progress(job,Rect2(18,49,267,4),PINK)
	bake_button = button(job,"製作甜點",Rect2(17,63,270,31),func(): boost() if not state.data.job.is_empty() else show_bake(),Color(0,0,0,0),GOLD,19)
	rhythm = BakingRhythm.new()
	rhythm.position = Vector2(670,670)
	rhythm.size = Vector2(260,132)
	rhythm.visible = false
	rhythm.mixed.connect(rhythm_mix)
	ui.add_child(rhythm)
	fx = BakeryFX.new()
	fx.size = Vector2(1600,900)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.z_index = 30
	ui.add_child(fx)
	modal = Control.new()
	modal.size = Vector2(1600,900)
	modal.z_index = 10
	modal.visible = false
	ui.add_child(modal)
	toast_label = label(ui,"",Rect2(440,739,720,55),20,INK,HORIZONTAL_ALIGNMENT_CENTER)
	toast_label.add_theme_stylebox_override("normal",style(GLASS,25,Color(0.8,0.7,0.45,0.35)))
	toast_label.modulate.a = 0
	toast_label.z_index = 50

func refresh() -> void:
	feedback.enabled_sound = state.data.sound
	feedback.enabled_haptics = state.data.haptics
	fx.reduced_motion = not state.data.motion
	coin_label.text = str(state.data.coins)
	star_label.text = str(state.data.stars)
	level_label.text = "Lv.%d · %s" % [state.level(),["初心小店","暖心小店","人氣小店","甜點工坊","幸福名店"][mini(state.level()-1,4)]]
	xp_bar.value = float(state.data.xp-(state.level()-1)*(state.level()-1)*24)/float(state.next_xp()-(state.level()-1)*(state.level()-1)*24)*100
	mission.text = "開店心願  ·  款待 %d / 6 位客人" % mini(state.data.shift_served,6) if not state.data.shift_claimed else ("小幫手正在照顧小店" if state.data.staff else "心願已完成  ·  最高連續款待 ×%d" % state.data.best_combo)
	for pin in pins: pin.queue_free()
	pins.clear()
	patience_bars.clear()
	for i in range(state.data.orders.size()):
		var index = int(state.data.orders[i])
		var ready = state.data.stock[index] > 0
		var slot = i
		var b = BakeryOrder.new()
		b.size = Vector2(82,82)
		b.texture = recipe_icons[index]
		b.is_ready = ready or state.data.cargo.has(index)
		b.pressed.connect(func(): request_order(slot))
		b.position = world_to_ui(world.people[slot].position+Vector3(0,1.9,0))-Vector2(41,76) if slot < world.people.size() else Vector2(-100,-100)
		b.visible = slot < world.people.size() and world.people[slot].get_meta("seated",false) and not modal.visible
		b.z_index = 2
		ui.add_child(b)
		pins.append(b)
	world.sync(state)
	update_job()
	if not state.save_error.is_empty(): toast(state.save_error)

func update_job() -> void:
	if state.data.job.is_empty():
		job_label.text = "現有甜點 %d 份 · 烤箱待命" % (int(state.data.stock[0])+int(state.data.stock[1])+int(state.data.stock[2]))
		job_bar.value = 0
		bake_button.text = "輕點店內烤箱開始製作"
	else:
		job_label.text = "%s  ·  %.1f 秒" % [state.recipe(int(state.data.job.recipe)).name,maxf(0,state.data.job.remaining)]
		job_bar.value = (1.0-state.data.job.remaining/state.data.job.total)*100
		bake_button.text = "輕點攪拌加速"

func serve_or_bake(slot: int) -> void:
	var result = state.serve(slot)
	if result.is_empty(): start_bake(int(state.data.orders[slot])); return
	feedback.play("coin")
	fx.burst(pins[mini(slot,pins.size()-1)].position+Vector2(41,36),GOLD)
	toast("謝謝招待！ +%d 金幣" % result.coins)
	state.save_game()
	refresh()
	if is_instance_valid(conversation): conversation.queue_free()

func request_order(slot: int) -> void:
	if slot < 0 or slot >= state.data.orders.size(): return
	if slot < world.people.size() and not world.people[slot].get_meta("seated",false): toast("客人正在入座，稍等一下喔"); return
	if is_instance_valid(conversation): conversation.queue_free()
	pending_slot = slot
	var recipe_index = int(state.data.orders[slot])
	if state.data.cargo.has(recipe_index):
		world.walk_to(guest_access(slot),"deliver",slot)
		action_label.text = "把%s送給客人" % state.recipe(recipe_index).short
	else:
		world.walk_to(Vector3(2.9,0.12,0.07),"prepare",slot)
		action_label.text = "先到烤箱，準備客人的甜點"
	feedback.play("tap")

func guest_access(slot: int) -> Vector3:
	if slot < world.people.size(): return world.people[slot].position+Vector3(0,0,0.68)
	return Vector3(0,0.12,3.1)

func manager_arrived(action: String, index: int) -> void:
	match action:
		"prepare":
			var recipe_index = int(state.data.orders[index])
			if state.pickup(recipe_index):
				feedback.play("bake")
				refresh()
				world.walk_to(guest_access(index),"deliver",index)
				action_label.text = "端好囉，送去給客人！"
			elif not state.data.job.is_empty():
				waiting_for_bake = true
				world.is_cooking = true
				action_label.text = "等待出爐 · 抓準節奏攪拌"
			else:
				start_bake(recipe_index)
				waiting_for_bake = true
				world.is_cooking = true
				action_label.text = "親手完成甜點，抓準金色區域！"
		"deliver":
			var result = state.deliver(index)
			if not result.is_empty():
				feedback.play("coin")
				fx.burst(world_to_ui(world.people[mini(index,world.people.size()-1)].position+Vector3(0,1,0)),GOLD,30)
				toast("款待 ×%d · +%d 金幣 · 小費 %d" % [result.combo,result.coins,result.tip])
				if state.claim_shift(): toast("開店心願完成！ 50 金幣 + 3 甜星")
				world.release_guest(index)
				state.save_game()
				refresh()
			pending_slot = -1
			waiting_for_bake = false
			action_label.text = ""
		"cook":
			world.is_cooking = true
			start_bake(index)
			action_label.text = "抓準金色區域，輕點攪拌"
		"watch":
			world.is_cooking = true
			action_label.text = "抓準金色區域，輕點攪拌"

func rhythm_mix(perfect: bool) -> void:
	if state.data.job.is_empty() or boost_cooldown > 0: return
	boost_cooldown = 0.22
	if perfect:
		state.data.quality = mini(9,int(state.data.quality)+3)
		toast("PERFECT！香甜小費 +3")
		state.data.job.remaining = maxf(0.05,state.data.job.remaining-0.7)
		feedback.play("upgrade")
		fx.burst(Vector2(800,716),GOLD,12)
	else:
		state.data.job.remaining = maxf(0.05,state.data.job.remaining-0.2)
		feedback.play("bake")
	refresh()

func start_bake(index: int) -> void:
	var error = state.bake(index)
	if not error.is_empty(): toast(error); feedback.play("error")
	else:
		feedback.play("bake")
		toast("%s 製作中" % state.recipe(index).name)
		state.save_game()
	refresh()
	if active_tab == "bake": show_bake()

func boost() -> void:
	if state.data.job.is_empty(): toast("先輕點烤箱，選一份甜點吧"); return
	if boost_cooldown > 0: return
	boost_cooldown = 0.22
	var done = state.tick(0.4)
	feedback.play("bake")
	fx.burst(world_to_ui(Vector3(2.8,1.8,-1.7)),Color("edc590"),8)
	refresh()
	if done:
		if waiting_for_bake and pending_slot >= 0:
			waiting_for_bake = false
			world.walk_to(Vector3(2.9,0.12,0.07),"prepare",pending_slot)
		toast("香噴噴地出爐了！")
		state.save_game()
		if active_tab == "bake": show_bake()

func open_tab(index: int) -> void:
	if reveal_locked: return
	match index:
		0: show_bake()
		1: show_upgrades()
		2: show_gacha()
		3: show_collection()

func new_sheet(title: String, subtitle: String, height: float = 740, width: float = 550, centered: bool = false) -> Panel:
	if reveal_view != null: reveal_view.queue_free(); reveal_view = null; reveal_item = null
	for child in modal.get_children(): modal.remove_child(child); child.queue_free()
	modal.visible = true
	var shade = ColorRect.new()
	shade.color = Color(0.02,0.05,0.05,0.24)
	shade.position = -game_margin
	shade.size = Vector2(1600,900)+game_margin*2
	modal.add_child(shade)
	var x = (1600-width)/2 if centered else 1570-width
	sheet = panel(modal,Rect2(x,(900-height)/2,width,height),GLASS,26)
	label(sheet,title,Rect2(28,21,width-110,46),29)
	var sub = label(sheet,subtitle,Rect2(30,79,width-60,58),17,MUTED)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button(sheet,"×",Rect2(width-69,25,44,44),close_sheet,Color.TRANSPARENT,MUTED,29)
	if state.data.motion:
		sheet.position.x += 30
		sheet.modulate.a = 0
		var tw = sheet.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_property(sheet,"position:x",x,0.22)
		tw.tween_property(sheet,"modulate:a",1,0.18)
	return sheet

func close_sheet() -> void:
	if reveal_locked: return
	modal.visible = false
	active_tab = ""
	if reveal_view != null: reveal_view.queue_free(); reveal_view = null; reveal_item = null
	state.save_game()
	refresh()

func show_bake() -> void:
	active_tab = "bake"
	var p = new_sheet("甜點工坊","甜點從這裡開始。選擇食譜，回到小店等待出爐。")
	for i in range(3):
		var r = state.recipe(i)
		var locked = state.level() < int(r.level)
		var c = panel(p,Rect2(25,155+i*151,500,134),SOFT,16)
		label(c,r.name,Rect2(20,12,330,36),25)
		label(c,"%d ● 成本   ·   %d ● 售價   ·   %.1f 秒" % [r.cost,r.price,float(r.seconds)*pow(0.82,state.data.oven)],Rect2(20,51,465,29),16,MUTED)
		label(c,"現有 %d 份" % state.data.stock[i],Rect2(20,90,230,29),17,Color("c2ceac"))
		var index = i
		var b = button(c,"Lv.%d 解鎖" % r.level if locked else "製作",Rect2(345,86,135,34),func(): close_sheet(); pending_slot = -1; waiting_for_bake = false; world.walk_to(Vector3(2.9,0.12,0.07),"cook",index))
		b.disabled = locked or not state.data.job.is_empty() or state.data.coins < int(r.cost)
	button(p,"回到小店",Rect2(28,647,494,57),close_sheet,Color.TRANSPARENT,GOLD,21)

func show_upgrades() -> void:
	active_tab = "upgrade"
	var p = new_sheet("經營小店","有 %d 金幣。讓小店，慢慢成為喜歡的樣子。" % state.data.coins,790)
	var kinds = ["staff","oven","decor","expansion"]
	var titles = ["雇用小幫手","升級奶油烤箱","溫暖的小角落","花園座位擴建"]
	var desc = ["自動製作出餐，離線也能賺金幣。","每級縮短製作時間 18%。","每份訂單每級多賺 3 金幣。","增加一位客人與門前花景。"]
	for i in range(4):
		var kind: String = kinds[i]
		var maxed: bool = state.data.staff if kind == "staff" else int(state.data[kind]) >= 5
		var c = panel(p,Rect2(25,155+i*148,500,132),SOFT,16)
		label(c,titles[i],Rect2(18,10,460,36),24)
		label(c,desc[i],Rect2(18,50,466,28),16,MUTED)
		label(c,"已到店" if kind == "staff" and maxed else ("未雇用" if kind == "staff" else "Lv.%d / 5" % state.data[kind]),Rect2(18,91,190,29),17,Color("c2ceac"))
		var b = button(c,"已完成" if maxed else "%d ●  升級" % state.upgrade_cost(kind),Rect2(286,87,194,36),func(): buy_upgrade(kind))
		b.disabled = maxed or state.data.coins < state.upgrade_cost(kind)

func buy_upgrade(kind: String) -> void:
	var error = state.upgrade(kind)
	if not error.is_empty(): toast(error); return
	feedback.play("upgrade")
	fx.burst(Vector2(800,450),GOLD,45)
	toast("小店又長大了一點！")
	state.save_game()
	refresh()
	show_upgrades()

func create_prize_view(parent: Node, rect: Rect2, item: Dictionary) -> void:
	reveal_view = SubViewport.new()
	reveal_view.size = Vector2i(rect.size)
	reveal_view.transparent_bg = true
	reveal_view.own_world_3d = true
	reveal_view.msaa_3d = Viewport.MSAA_2X
	add_child(reveal_view)
	var stage = Node3D.new()
	reveal_view.add_child(stage)
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0,0,0,0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("fff1da")
	e.ambient_light_energy = 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	e.glow_enabled = true
	e.glow_intensity = 0.8
	env.environment = e
	stage.add_child(env)
	var light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-35,-30,0)
	light.light_energy = 0.9
	stage.add_child(light)
	var camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.9
	camera.position = Vector3(1.8,1.25,3)
	stage.add_child(camera)
	camera.look_at(Vector3(0,0.4,0))
	prize_camera = camera
	BakeryWorld.InkCamera.install(camera,false,1.18)
	world.cylinder(stage,Vector3(0,-0.08,0),0.57,0.13,"6b7664")
	world.cylinder(stage,Vector3(0,-0.01,0),0.54,0.04,"b89b63")
	reveal_item = world.make_collectible(stage,item)
	var image = TextureRect.new()
	image.texture = reveal_view.get_texture()
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.position = rect.position
	image.size = rect.size
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)

func show_gacha() -> void:
	active_tab = "gacha"
	var p = new_sheet("甜甜收藏扭蛋","用甜星，收集藏在日常裡的小小驚喜。",760,720,true)
	create_prize_view(p,Rect2(115,138,490,330),{"id":"rainbow","rarity":5})
	label(p,"一朵花、一束光，或是一整片彩虹。",Rect2(25,482,670,37),22,INK,HORIZONTAL_ALIGNMENT_CENTER)
	label(p,"每完成 3 份訂單獲得 1 ✦ · 目前擁有 %d ✦" % state.data.stars,Rect2(25,529,670,32),18,MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	var b = button(p,"轉一顆幸運  ·  3 ✦",Rect2(120,588,480,63),draw_prize,PINK,INK,25)
	b.disabled = state.data.stars < 3
	button(p,"機率與保底",Rect2(90,678,245,40),show_rates,Color.TRANSPARENT,MUTED,18)
	button(p,"預覽虹光演出",Rect2(385,678,245,40),func(): show_prism(state.catalog.collectibles.back(),true),Color.TRANSPARENT,MUTED,18)

func draw_prize() -> void:
	if reveal_locked: return
	var item = state.draw()
	if item.is_empty(): toast("甜星不足，完成訂單或領取每日禮物吧"); return
	refresh()
	if int(item.rarity) == 5:
		show_prism(item,false)
		return
	var rarity = state.catalog.rarities[int(item.rarity)]
	var p = new_sheet("一點點期待……","圓圓正在為你打開這份心意。",760,720,true)
	reveal_locked = true
	feedback.play("draw")
	var glow = ColorRect.new()
	glow.position = Vector2(20,130)
	glow.size = Vector2(680,470)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rays = ShaderMaterial.new()
	rays.shader = preload("res://shaders/reward_rays.gdshader")
	rays.set_shader_parameter("rarity_color",Color(rarity.color))
	rays.set_shader_parameter("prism",1.0 if int(item.rarity) == 5 else 0.0)
	glow.material = rays
	p.add_child(glow)
	create_prize_view(p,Rect2(85,138,550,350),item)
	reveal_item.scale = Vector3.ONE*0.03
	var duration = 0.4 if not state.data.motion else 1.5+int(item.rarity)*0.17
	var tw = reveal_item.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(reveal_item,"scale",Vector3.ONE,duration)
	if state.data.motion:
		prize_camera.size = 2.6
		prize_camera.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT).tween_property(prize_camera,"size",1.72,duration)
	feedback.anticipation(duration)
	await get_tree().create_timer(duration).timeout
	if not is_instance_valid(p): reveal_locked = false; return
	reveal_locked = false
	var glow_tween = glow.create_tween()
	glow_tween.tween_method(func(v): rays.set_shader_parameter("power",v),0.0,1.0+int(item.rarity)*0.1,0.18)
	if int(item.rarity) >= 2 and state.data.motion:
		var shake = prize_camera.create_tween()
		for i in range(8): shake.tween_property(prize_camera,"h_offset",sin(i*8.2)*0.018*int(item.rarity)*(1.0-i/8.0),0.035)
		shake.tween_property(prize_camera,"h_offset",0.0,0.05)
	p.get_child(0).text = "%s · %s" % [rarity.tag,rarity.name]
	p.get_child(1).text = "已放上小店展示台。" + (" 重複收藏返還 1 ✦。" if item.duplicate else " 新的相遇！")
	label(p,item.name,Rect2(25,493,670,50),32,Color(rarity.color),HORIZONTAL_ALIGNMENT_CENTER)
	label(p,item.description,Rect2(25,553,670,45),19,MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	button(p,"好好珍藏  ♡",Rect2(120,635,480,67),show_gacha,PINK,INK,25)
	feedback.play("rare" if item.rarity >= 2 else "coin")
	fx.burst(Vector2(800,420),Color(rarity.color),35+int(item.rarity)*18)

func show_prism(item: Dictionary, preview: bool) -> void:
	active_tab = "prism"
	var p = new_sheet("","",900,1600,true)
	p.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	for control in p.get_children(): control.hide()
	var curtain := ColorRect.new()
	curtain.size = Vector2(1600,900)
	curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/prism_theatre.gdshader")
	material.set_shader_parameter("motion",float(state.data.motion))
	curtain.material = material
	p.add_child(curtain)
	create_prize_view(p,Rect2(425,82,750,548),item)
	prize_camera.look_at(Vector3(0,.52,0))
	prize_camera.size = 2.65 if state.data.motion else 1.6
	reveal_locked = true
	if state.data.motion:
		var push = prize_camera.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		push.tween_property(prize_camera,"size",1.58,1.13)
		reveal_item.scale = Vector3.ONE*.55
		reveal_item.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(reveal_item,"scale",Vector3.ONE,1.0)
	feedback.anticipation(1.12 if state.data.motion else .3)
	await get_tree().create_timer(1.12 if state.data.motion else .3).timeout
	if not is_instance_valid(p): reveal_locked=false; return
	reveal_locked=false
	var beat=p.create_tween()
	beat.tween_method(func(v): material.set_shader_parameter("beat",v),0.,1.,.27)
	label(p,"✦     P R I S M     ✦",Rect2(420,537,760,46),31,Color("ffcf73"),HORIZONTAL_ALIGNMENT_CENTER)
	label(p,item.name,Rect2(300,591,1000,98),65,Color("fff2d2"),HORIZONTAL_ALIGNMENT_CENTER)
	var caption="虹光演出預覽" if preview else ("已收藏 · 重複獎勵 1 甜星" if item.get("duplicate",false) else "已收藏 · 小店展示中")
	label(p,caption,Rect2(430,706,740,38),21,Color("ffe0af"),HORIZONTAL_ALIGNMENT_CENTER)
	button(p,"返回扭蛋" if preview else "收下虹光",Rect2(648,778,304,57),show_gacha,Color("f1d49c"),Color("50344e"),23)
	feedback.play("rare")
	if state.data.motion: fx.burst(Vector2(800,425),Color("ffdfa0"),72)

func show_rates() -> void:
	active_tab = "rates"
	var p = new_sheet("每一份幸運，都有依據","基礎機率公開。沒有付費抽取，獎勵在揭曉前存檔。",790,720,true)
	for i in range(6):
		var r = state.catalog.rarities[i]
		label(p,"%s  %s" % [r.tag,r.name],Rect2(40,153+i*49,450,39),22,Color(r.color))
		label(p,"%s%%" % str(r.weight),Rect2(510,153+i*49,165,39),22,INK,HORIZONTAL_ALIGNMENT_RIGHT)
	var info = "第 30 抽夢幻以上、第 80 抽傳說以上、第 200 抽保證虹光。\n獲得對應或更高稀有度會重置該計數；高階保底優先。\n保底時，在達標等級以上依原權重重新分配機率。\n同稀有度內物品等機率。重複品保留數量並返還 1 甜星。\n未出計數：夢幻 %d / 傳說 %d / 虹光 %d\n機率、收藏和時間均在本機運算。" % [state.data.pity_epic,state.data.pity_legend,state.data.pity_prism]
	label(p,info,Rect2(40,478,640,192),17,MUTED)
	button(p,"回到扭蛋",Rect2(120,705,480,52),show_gacha)

func show_collection() -> void:
	active_tab = "collection"
	var p = new_sheet("甜甜的收藏","已遇見 %d / %d 種。選擇收藏，擺進店裡的展示台。" % [state.data.collection.size(),state.catalog.collectibles.size()],790,650)
	var scroll = ScrollContainer.new()
	scroll.position = Vector2(24,151)
	scroll.size = Vector2(602,605)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(scroll)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",14)
	grid.add_theme_constant_override("v_separation",14)
	scroll.add_child(grid)
	for item in state.catalog.collectibles:
		var owned = state.data.collection.has(item.id)
		var rarity = state.catalog.rarities[int(item.rarity)]
		var c = panel(grid,Rect2(0,0,284,175),SOFT,16)
		c.custom_minimum_size = Vector2(284,175)
		label(c,rarity.tag+" · "+rarity.name,Rect2(16,9,253,28),16,Color(rarity.color))
		label(c,item.name if owned else "尚未相遇",Rect2(16,49,253,36),23,INK if owned else MUTED)
		label(c,"收藏 ×%d" % state.data.collection[item.id] if owned else "在扭蛋裡等你",Rect2(16,91,253,27),15,MUTED)
		var b = button(c,"展示中" if state.data.equipped == item.id else ("擺進小店" if owned else "未收藏"),Rect2(15,127,254,34),func(): equip(item.id),GREEN,INK,17)
		b.disabled = not owned

func equip(id: String) -> void:
	if not state.data.collection.has(id): return
	state.data.equipped = id
	state.save_game()
	refresh()
	close_sheet()
	toast("已放上展示台")
	feedback.play("upgrade")

func daily_gift() -> void:
	if state.claim_daily():
		toast("每日心意：收下 3 ✦ 甜星吧！")
		feedback.play("coin")
		fx.burst(Vector2(1410,60),PINK)
	else: toast("今天已領取，明天 UTC 換日後再來吧")
	refresh()
	if active_tab == "gacha": show_gacha()

func show_settings() -> void:
	active_tab = "settings"
	var p = new_sheet("小店設定","進度每 10 秒及重要操作後自動儲存。",660)
	for i in range(3):
		var key = ["sound","haptics","motion"][i]
		var title = ["音效與音樂盒","觸覺回饋","彈性動畫與漂浮光點"][i]
		label(p,title,Rect2(30,163+i*93,350,52),22)
		button(p,"開啟" if state.data[key] else "關閉",Rect2(407,163+i*93,110,52),func(): state.data[key] = not state.data[key]; state.save_game(); refresh(); show_settings(),GREEN if state.data[key] else SOFT)
	button(p,"匯入造型檔",Rect2(30,443,233,50),import_appearance,GREEN,INK,20)
	button(p,"貼上造型碼",Rect2(279,443,241,50),paste_appearance,GREEN,INK,20)
	label(p,"v0.2  ·  3D 橫式經營遊戲\n客人圖鑑：飯糰（長尾山雀）、萊得（青蛙）。\n員工離線收益每分鐘 12 金幣起，上限 8 小時。\n目前使用本機時間，無廣告與付費購買。",Rect2(30,507,490,135),16,MUTED)

func import_appearance() -> void:
	var file := FileDialog.new()
	file.access = FileDialog.ACCESS_FILESYSTEM
	file.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	file.filters = PackedStringArray(["*.json ; 圓圓造型設定"])
	file.title = "選擇造型室匯出的 JSON"
	file.use_native_dialog = true
	ui.add_child(file)
	file.file_selected.connect(func(path):
		var appearance = BakeryWorld.Appearance.read_file(path)
		store_appearance(appearance)
		file.queue_free())
	file.canceled.connect(file.queue_free)
	file.popup_centered_ratio(.75)

func paste_appearance() -> void:
	var content = DisplayServer.clipboard_get()
	if content.length() > 8192:
		toast("請先在造型室複製造型碼。")
		return
	store_appearance(BakeryWorld.Appearance.decode(JSON.parse_string(content)))

func store_appearance(appearance: Dictionary) -> void:
	if appearance.is_empty():
		toast("請使用造型室匯出的設定，或重新複製造型碼。")
		return
	var out=FileAccess.open("user://appearance.json.tmp",FileAccess.WRITE)
	if out:
		out.store_string(JSON.stringify({"format":"yuanyuan-appearance","version":2,"profile":appearance}))
		out.close()
	if out and DirAccess.rename_absolute("user://appearance.json.tmp","user://appearance.json") == OK:
		BakeryWorld.Appearance.apply(world.plush,appearance)
		close_sheet()
		toast("已套用圓圓的造型")
	else: toast("儲存空間無法寫入造型。")

func show_intro() -> void:
	active_tab = "intro"
	var p = new_sheet("小店開門了，圓圓。","把幸福做成甜點，送給每一位來到這裡的朋友。",620,600,true)
	label(p,"輕點地板，讓圓圓走到你想去的地方。\n\n輕點客人的訂單，親自取餐、端盤與送餐。\n\n製作時抓準攪拌節奏，賺取完美小費。\n\n連續款待賺加成，完成心願收集更多驚喜。",Rect2(35,165,530,285),22)
	button(p,"開始今天的營業",Rect2(60,510,480,64),func(): state.data.tutorial = true; close_sheet(),PINK,INK,24)

func welcome_back() -> void:
	active_tab = "welcome"
	var p = new_sheet("你回來啦 ♡","小幫手有認真地照顧店裡喔。",440,600,true)
	label(p,"+%d 金幣" % state.offline_reward,Rect2(30,174,540,95),45,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	button(p,"今天也一起加油",Rect2(60,327,480,64),close_sheet)

func world_tap(kind: String, index: int) -> void:
	match kind:
		"bake":
			if not state.data.job.is_empty():
				if world.is_cooking: boost()
				else: world.walk_to(Vector3(2.9,0.12,0.07),"watch")
			else: show_bake()
		"collection": show_collection()
		"gacha": show_gacha()
		"upgrade": show_upgrades()
		"guest": show_guest(index)
		"manager":
			toast("圓圓：今天也把幸福，做成甜點送給你。")
			feedback.play("tap")
			var tw = world.manager.create_tween().set_trans(Tween.TRANS_SINE)
			tw.tween_property(world.manager,"scale",Vector3.ONE*1.09,0.14)
			tw.tween_property(world.manager,"scale",Vector3.ONE,0.3)

func show_guest(index: int) -> void:
	if is_instance_valid(conversation): conversation.queue_free()
	var who = state.catalog.characters[int(state.data.guests[index])]
	conversation = panel(ui,Rect2(445,668,710,132),GLASS,20)
	label(conversation,who.name,Rect2(23,13,160,31),24,GOLD)
	label(conversation,who.lines[state.rng.randi_range(0,who.lines.size()-1)],Rect2(23,52,663,31),20)
	var r = state.recipe(int(state.data.orders[index]))
	button(conversation,"為客人準備"+r.short,Rect2(464,85,223,32),func(): request_order(index),GREEN,INK,18)
	button(conversation,"×",Rect2(657,7,38,34),func(): conversation.queue_free(),Color.TRANSPARENT,MUTED,23)

func scene_input(event: InputEvent) -> void:
	if modal.visible: return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed: drag_start = event.position; dragging = false
		elif not dragging: world.pick(event.position*render_scale)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		if event.position.distance_to(drag_start) > 12: dragging = true
		if dragging: world.target_orbit = clampf(world.target_orbit-event.relative.x*0.003,-0.5,0.48)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: world.zoom = maxf(10.8,world.zoom-0.3)
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: world.zoom = minf(16.8,world.zoom+0.3)

func toast(text: String) -> void:
	toast_label.text = text
	if toast_tween: toast_tween.kill()
	toast_label.modulate.a = 1
	toast_tween = create_tween()
	toast_tween.tween_interval(2.5)
	toast_tween.tween_property(toast_label,"modulate:a",0,0.4)

func _process(delta: float) -> void:
	if not is_instance_valid(world): return
	boost_cooldown = maxf(0,boost_cooldown-delta)
	if not modal.visible:
		var expired = state.tick_service(delta)
		if not expired.is_empty():
			if expired.has(pending_slot): pending_slot = -1; waiting_for_bake = false
			toast("客人先離開了，下一位也要好好款待。")
			refresh()
	if state.tick(delta):
		feedback.play("bake")
		toast("甜點出爐了！")
		state.save_game()
		refresh()
		if active_tab == "bake": show_bake()
		if waiting_for_bake and pending_slot >= 0:
			waiting_for_bake = false
			world.walk_to(Vector3(2.9,0.12,0.07),"prepare",pending_slot)
	auto_timer += delta
	if state.data.staff and auto_timer >= 1.4:
		auto_timer = 0
		for i in range(state.data.orders.size()):
			if i == pending_slot: continue
			if not state.serve(i).is_empty(): world.release_guest(i); refresh(); break
		if state.data.job.is_empty():
			for index in state.data.orders:
				if int(state.data.stock[int(index)]) < 2:
					state.bake(int(index))
					world.sync(state)
					break
	update_job()
	job_box.visible = not state.data.job.is_empty() and not modal.visible
	job_box.position = world_to_ui(Vector3(3.1,2.2,-1.0))-Vector2(152,60)
	rhythm.visible = world.is_cooking and not state.data.job.is_empty() and not modal.visible
	combo_label.text = "甜蜜連續款待 ×%d" % state.data.combo if state.data.combo >= 2 else ""
	for i in range(pins.size()):
		if i < world.people.size():
			pins[i].position = world_to_ui(world.people[i].global_position+Vector3(0,1.9,0))-Vector2(41,76)
			pins[i].visible = not modal.visible and world.people[i].get_meta("seated",false)
			pins[i].patience = state.data.patience[i]
	save_timer += delta
	if save_timer > 10: save_timer = 0; state.save_game()
	if is_instance_valid(reveal_item) and state.data.motion:
		reveal_item.rotation.y += delta*(8.0 if reveal_locked else 0.45)
		for child in reveal_item.get_children():
			if child.has_meta("spin"): child.rotation.y += delta*0.6
	sounds_timer += delta
	if sounds_timer > 9:
		sounds_timer = 0
		if feedback.enabled_sound: music_phrase()

func music_phrase() -> void:
	for note in [523.25,659.25,783.99,659.25]:
		if not feedback.enabled_sound: return
		var player = AudioStreamPlayer.new()
		player.stream = feedback.tone(note,1.1)
		player.volume_db = -24
		add_child(player)
		player.finished.connect(player.queue_free)
		player.play()
		await get_tree().create_timer(0.65).timeout

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: state.save_game(); get_tree().quit()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT: state.save_game()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		state.load_game()
		if is_instance_valid(world):
			refresh()
			if waiting_for_bake and pending_slot >= 0 and state.data.job.is_empty():
				waiting_for_bake = false
				world.walk_to(Vector3(2.9,0.12,0.07),"prepare",pending_slot)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and modal.visible: close_sheet()

func make_recipe_icons() -> void:
	for index in range(3):
		var vp = SubViewport.new()
		vp.size = Vector2i(160,160)
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		vp.msaa_3d = Viewport.MSAA_2X
		add_child(vp)
		var root3d = Node3D.new()
		vp.add_child(root3d)
		world.dessert(root3d,Vector3.ZERO,index)
		var env = WorldEnvironment.new()
		var e = Environment.new()
		e.background_mode = Environment.BG_COLOR
		e.background_color = Color(0,0,0,0)
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_energy = 0.65
		e.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.environment = e
		root3d.add_child(env)
		var light = DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-35,-35,0)
		light.light_energy = 1.4
		root3d.add_child(light)
		var camera = Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 1.1
		camera.position = Vector3(1.8,1.6,2.6)
		root3d.add_child(camera)
		camera.look_at(Vector3(0,0.25,0))
		recipe_icons.append(vp.get_texture())
