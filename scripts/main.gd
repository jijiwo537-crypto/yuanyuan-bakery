extends Node

const INK = UIKit.TEXT
const MUTED = UIKit.TEXT_MUTED
const GOLD = Color("f8c85e")
const PINK = Color("f590a0")
var state = BakeryState.new()
var world: BakeryWorld
var feedback: BakeryFeedback
var ui: Control
var fx: BakeryFX
var modal: Control
var sheet: Control
var active_tab = ""
var coin_pill: HUD.CurrencyPill
var star_pill: HUD.CurrencyPill
var level_badge: HUD.LevelBadge
var level_label: Label
var mission: HUD.MissionTag
var gift_dot: Control
var sheet_title: HUD.Ribbon
var sheet_sub: Label
var icons: IconStudio
var job_icon: TextureRect
var combo_banner: HUD.ComboBanner
var toast_box: HUD.Toast
var xp_bar: BakeryMeter
var job_label: Label
var job_bar: BakeryMeter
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
var conversation: Control
var info_label: Label
var bake_button: Button
var performance_elapsed = 0.0
var performance_frames = 0
var pending_slot = -1
var waiting_for_bake = false
var patience_bars: Array = []
var job_box: Control
var rhythm: BakingRhythm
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



func card(parent: Node, rect: Rect2, accent: Color = Color.TRANSPARENT) -> HUD.Card:
	var c = HUD.Card.new()
	c.position = rect.position
	c.size = rect.size
	c.custom_minimum_size = rect.size
	c.accent = accent
	parent.add_child(c)
	return c

func panel(parent: Node, rect: Rect2, radius: float = 26, stitch: bool = true) -> HUD.PaperPanel:
	var p = HUD.PaperPanel.new()
	p.position = rect.position
	p.size = rect.size
	p.radius = radius
	p.stitch = stitch
	parent.add_child(p)
	return p

func label(parent: Node, text: String, rect: Rect2, size: int = 20, color: Color = INK, alignment: int = HORIZONTAL_ALIGNMENT_LEFT, outline: int = 0, heavy: bool = false) -> Label:
	return UIKit.label(parent,text,rect,size,color,alignment,outline,UIKit.COCOA,heavy)

## Text that floats over the 3D shop: cream with a cocoa outline.
func float_label(parent: Node, text: String, rect: Rect2, size: int = 20, color: Color = UIKit.CREAM, alignment: int = HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	return UIKit.label(parent,text,rect,size,color,alignment,maxi(5,int(size*0.32)),UIKit.COCOA,true)

func button(parent: Node, text: String, rect: Rect2, action: Callable, palette: String = "mint", font_size: int = 21, ghost: bool = false) -> CandyButton:
	var b = CandyButton.new()
	b.text = text
	b.palette = palette
	b.font_px = font_size
	b.ghost = ghost
	if ghost: b.text_color = UIKit.TEXT_MUTED
	b.position = rect.position
	b.size = rect.size
	b.depth = 0.0 if ghost else clampf(rect.size.y*0.12,4,7)
	b.pressed.connect(func(): feedback.play("tap"); action.call())
	parent.add_child(b)
	return b

func icon_button(parent: Node, kind: String, pos: Vector2, action: Callable, hint: String, palette: String = "paper") -> CandyButton:
	var b = button(parent,"",Rect2(pos,Vector2(62,62)),action,palette)
	b.radius = 29
	b.tooltip_text = hint
	var icon = BakeryIcon.new()
	icon.kind = kind
	icon.position = Vector2(8,5)
	icon.size = Vector2(46,46)
	b.add_child(icon)
	return b

func tex_icon(parent: Node, texture: Texture2D, rect: Rect2) -> TextureRect:
	var r = TextureRect.new()
	r.texture = texture
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.position = rect.position
	r.size = rect.size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r

func chip(parent: Node, rect: Rect2, text: String, icon: String = "", draw_kind: String = "") -> HUD.Chip:
	var c = HUD.Chip.new()
	c.position = rect.position
	c.size = rect.size
	c.text = text
	c.icon = icon
	c.draw_icon = draw_kind
	parent.add_child(c)
	if not draw_kind.is_empty():
		var i = BakeryIcon.new()
		i.kind = draw_kind
		i.position = Vector2(4,1)
		i.size = Vector2(rect.size.y-2,rect.size.y-2)
		c.add_child(i)
	return c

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
	var weather = ColorRect.new()
	weather.size = Vector2(1600,900)
	weather.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wmat = ShaderMaterial.new()
	wmat.shader = preload("res://shaders/weather_overlay.gdshader")
	weather.material = wmat
	ui.add_child(weather)
	world.outdoor.overlay = weather
	world.tapped.connect(world_tap)
	world.ground_tapped.connect(func(point): pending_slot = -1; waiting_for_bake = false; world.walk_to(point); action_label.text = "")
	world.arrived.connect(manager_arrived)
	make_recipe_icons()
	# HUD stays in the corners. Everything in the shop is directly touchable.
	var plate = panel(ui,Rect2(78,30,340,78),22,false)
	label(plate,"圓圓的甜點店",Rect2(44,5,200,36),23,INK,HORIZONTAL_ALIGNMENT_LEFT,0,true)
	level_label = label(plate,"初心小店",Rect2(200,7,124,32),14,MUTED,HORIZONTAL_ALIGNMENT_RIGHT,0,true)
	xp_bar = progress(plate,Rect2(46,44,276,18),GOLD)
	level_badge = HUD.LevelBadge.new()
	level_badge.position = Vector2(20,18)
	level_badge.size = Vector2(100,100)
	ui.add_child(level_badge)
	mission = HUD.MissionTag.new()
	mission.position = Vector2(34,126)
	mission.size = Vector2(384,42)
	ui.add_child(mission)
	coin_pill = HUD.CurrencyPill.new()
	coin_pill.icon = "coin"
	coin_pill.position = Vector2(1086,26)
	coin_pill.size = Vector2(178,58)
	ui.add_child(coin_pill)
	star_pill = HUD.CurrencyPill.new()
	star_pill.icon = "star"
	star_pill.position = Vector2(1278,26)
	star_pill.size = Vector2(140,58)
	ui.add_child(star_pill)
	icon_button(ui,"settings",Vector2(1444,26),show_settings,"設定")
	var gift = button(ui,"",Rect2(1444,112,62,62),daily_gift,"paper")
	gift.radius = 29
	gift.tooltip_text = "每日心意"
	tex_icon(gift,IconStudio.tex("gift"),Rect2(-4,-8,70,70))
	gift_dot = HUD.Dot.new()
	gift_dot.position = Vector2(42,-12)
	gift_dot.size = Vector2(28,28)
	gift.add_child(gift_dot)
	float_label(ui,"每日心意",Rect2(1420,182,110,24),14)
	var sign = HUD.OpenSign.new()
	sign.position = Vector2(650,12)
	sign.size = Vector2(300,92)
	sign.subtitle = "午後 · 微風與奶油香"
	ui.add_child(sign)
	combo_banner = HUD.ComboBanner.new()
	combo_banner.position = Vector2(560,108)
	combo_banner.size = Vector2(480,70)
	ui.add_child(combo_banner)
	action_label = float_label(ui,"",Rect2(450,758,700,44),24,GOLD)
	info_label = float_label(ui,"輕點地板移動 · 輕點客人，圓圓會親自端送甜點",Rect2(410,842,780,30),15,Color(1,0.97,0.9,0.92))
	var job = panel(ui,Rect2(1250,771,304,116),24,false)
	job_box = job
	var disc = HUD.Disc.new()
	disc.position = Vector2(10,14)
	disc.size = Vector2(84,84)
	job.add_child(disc)
	job_icon = tex_icon(job,null,Rect2(4,4,96,96))
	job_label = label(job,"烤箱待命",Rect2(104,10,190,28),17,INK,HORIZONTAL_ALIGNMENT_LEFT,0,true)
	job_bar = progress(job,Rect2(106,42,184,18),PINK)
	bake_button = button(job,"攪拌加速",Rect2(106,68,184,38),func(): boost() if not state.data.job.is_empty() else show_bake(),"honey",17)
	rhythm = BakingRhythm.new()
	rhythm.position = Vector2(650,598)
	rhythm.size = Vector2(300,152)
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
	toast_box = HUD.Toast.new()
	toast_box.position = Vector2(300,178)
	toast_box.size = Vector2(1000,80)
	toast_box.z_index = 50
	ui.add_child(toast_box)

func refresh() -> void:
	feedback.enabled_sound = state.data.sound
	feedback.enabled_haptics = state.data.haptics
	fx.reduced_motion = not state.data.motion
	if icons: icons.moving = state.data.motion
	coin_pill.set_value(int(state.data.coins))
	star_pill.set_value(int(state.data.stars))
	level_badge.set_level(state.level())
	level_label.text = ["初心小店","暖心小店","人氣小店","甜點工坊","幸福名店"][mini(state.level()-1,4)]
	var floor_xp = (state.level()-1)*(state.level()-1)*24
	var span = state.next_xp()-floor_xp
	xp_bar.value = float(state.data.xp-floor_xp)/float(span)*100
	xp_bar.caption = "%d / %d" % [state.data.xp-floor_xp,span]
	mission.show_pips = not state.data.shift_claimed
	mission.done = mini(state.data.shift_served,6)
	mission.text = "開店心願  %d / 6" % mini(state.data.shift_served,6) if not state.data.shift_claimed else ("小幫手正在照顧小店" if state.data.staff else "心願達成 · 最高連續 ×%d" % state.data.best_combo)
	gift_dot.visible = state.data.day_claimed != Time.get_date_string_from_system(true)
	# Bubbles persist per seat so their pop-in and ready medal animate once.
	while pins.size() > state.data.orders.size(): pins.pop_back().queue_free()
	while pins.size() < state.data.orders.size():
		var b = BakeryOrder.new()
		b.size = Vector2(82,82)
		var slot = pins.size()
		b.pressed.connect(func(): request_order(slot))
		b.z_index = 2
		b.visible = false
		ui.add_child(b)
		ui.move_child(b,scene_rect.get_index()+1)
		pins.append(b)
	patience_bars.clear()
	for i in range(state.data.orders.size()):
		var index = int(state.data.orders[i])
		var b: BakeryOrder = pins[i]
		b.texture = recipe_icons[index]
		b.is_ready = state.data.stock[index] > 0 or state.data.cargo.has(index)
	world.sync(state)
	place_pins()
	update_job()
	if not state.save_error.is_empty(): toast(state.save_error)

func place_pins() -> void:
	for i in range(pins.size()):
		var b: BakeryOrder = pins[i]
		if i < world.people.size():
			var person = world.people[i]
			if b.guest != person:
				b.guest = person
				b.replay()
			b.position = world_to_ui(person.global_position+Vector3(0,1.9,0))-Vector2(41,76)
			b.visible = not modal.visible and person.get_meta("seated",false)
			b.patience = state.data.patience[i]
		else: b.visible = false

func update_job() -> void:
	if state.data.job.is_empty():
		job_label.text = "現有甜點 %d 份" % (int(state.data.stock[0])+int(state.data.stock[1])+int(state.data.stock[2]))
		job_bar.value = 0
		job_bar.caption = ""
		bake_button.text = "開始製作"
	else:
		var recipe_index = int(state.data.job.recipe)
		job_label.text = state.recipe(recipe_index).name
		job_icon.texture = recipe_icons[recipe_index]
		job_bar.value = (1.0-state.data.job.remaining/state.data.job.total)*100
		job_bar.caption = "%.1f 秒" % maxf(0,state.data.job.remaining)
		bake_button.text = "攪拌加速"

func serve_or_bake(slot: int) -> void:
	var before = int(state.data.coins)
	var result = state.serve(slot)
	if result.is_empty(): start_bake(int(state.data.orders[slot])); return
	feedback.play("coin")
	var from = pins[mini(slot,pins.size()-1)].position+Vector2(41,36)
	fx.burst(from,GOLD)
	reward_fly(coin_pill,"coin",from,int(state.data.coins)-before)
	toast("謝謝招待！ +%d 金幣" % result.coins)
	state.save_game()
	refresh()
	if is_instance_valid(conversation): conversation.queue_free()

## Coins (or stars) arc from the guest into the HUD pill; the counter climbs as
## each one lands instead of jumping before the player sees where it came from.
func reward_fly(pill: HUD.CurrencyPill, icon: String, from: Vector2, amount: int) -> void:
	if amount <= 0: return
	var count = clampi(amount/5,3,9)
	pill.hold += amount
	var left = [count]
	var share = float(amount)/count
	fx.float_text(from+Vector2(0,-40),"+%d" % amount,GOLD if icon == "coin" else PINK,34)
	fx.fly(icon+"_still" if icon == "star" else icon,from,pill.position+Vector2(pill.size.y*0.5,pill.size.y*0.5),count,func():
		left[0] -= 1
		pill.hold = maxf(0.0,pill.hold-share) if left[0] > 0 else 0.0
		feedback.play("tap")
		if left[0] <= 0: pill.bump(amount)
		else: pill.wiggle = 0.5)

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
	return world.service_point(slot)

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
			var before_coins = int(state.data.coins)
			var before_stars = int(state.data.stars)
			var result = state.deliver(index)
			if not result.is_empty():
				feedback.play("coin")
				var from = world_to_ui(world.people[mini(index,world.people.size()-1)].position+Vector3(0,1,0))
				fx.burst(from,GOLD,30)
				toast("款待 ×%d · +%d 金幣 · 小費 %d" % [result.combo,result.coins,result.tip])
				if state.claim_shift():
					toast("開店心願完成！ 50 金幣 + 3 甜星")
					fx.burst(mission.position+Vector2(300,20),PINK,40)
				reward_fly(coin_pill,"coin",from,int(state.data.coins)-before_coins)
				reward_fly(star_pill,"star",from+Vector2(20,-10),int(state.data.stars)-before_stars)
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
		fx.burst(rhythm.position+Vector2(150,40),GOLD,14)
		fx.float_text(rhythm.position+Vector2(150,-20),"+3 小費",GOLD,26)
	else:
		state.data.job.remaining = maxf(0.05,state.data.job.remaining-0.2)
		feedback.play("bake")
	refresh()

func start_bake(index: int) -> void:
	var error = state.bake(index)
	if not error.is_empty(): toast(error); feedback.play("error")
	else:
		rhythm.hits = 0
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

func new_sheet(title: String, subtitle: String, height: float = 740, width: float = 550, centered: bool = false) -> Control:
	if reveal_view != null: reveal_view.queue_free(); reveal_view = null; reveal_item = null
	for child in modal.get_children(): modal.remove_child(child); child.queue_free()
	if is_instance_valid(conversation): conversation.queue_free()
	modal.visible = true
	var shade = ColorRect.new()
	shade.color = Color(0.14,0.07,0.04,0.38)
	shade.position = -game_margin
	shade.size = Vector2(1600,900)+game_margin*2
	modal.add_child(shade)
	var x = (1600-width)/2 if centered else 1570-width
	var y = (900-height)/2+12
	sheet = panel(modal,Rect2(x,y,width,height),30,true)
	var ribbon = HUD.Ribbon.new()
	ribbon.text = title
	var rw = UIKit.bold().get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,28).x+130
	ribbon.size = Vector2(rw,54)
	ribbon.position = Vector2((width-rw)*0.5,-30)
	ribbon.visible = not title.is_empty()
	sheet.add_child(ribbon)
	sheet_title = ribbon
	sheet_sub = label(sheet,subtitle,Rect2(40,36,width-80,52),17,MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	sheet_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var close = button(sheet,"",Rect2(width-40,-22,54,56),close_sheet,"strawberry")
	close.radius = 26
	var cross = BakeryIcon.new()
	cross.kind = "close"
	cross.position = Vector2(7,4)
	cross.size = Vector2(40,40)
	close.add_child(cross)
	sheet.pivot_offset = Vector2(width*0.5,height*0.5)
	if state.data.motion:
		sheet.scale = Vector2.ONE*0.86
		sheet.modulate.a = 0
		var tw = sheet.create_tween().set_parallel(true)
		tw.tween_property(sheet,"scale",Vector2.ONE,0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(sheet,"modulate:a",1,0.16)
		ribbon.scale = Vector2(0.4,1)
		ribbon.pivot_offset = ribbon.size*0.5
		ribbon.create_tween().tween_property(ribbon,"scale",Vector2.ONE,0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT).set_delay(0.08)
		shade.modulate.a = 0
		shade.create_tween().tween_property(shade,"modulate:a",1,0.2)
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
	var p = new_sheet("甜點工坊","選擇食譜，圓圓會走到烤箱親手製作。",640)
	for i in range(3):
		var r = state.recipe(i)
		var locked = state.level() < int(r.level)
		var c = card(p,Rect2(25,100+i*150,500,134),Color(r.color))
		var disc = HUD.Disc.new()
		disc.color = Color("fff7e8") if not locked else Color("e6dccd")
		disc.position = Vector2(20,14)
		disc.size = Vector2(106,106)
		c.add_child(disc)
		var icon = tex_icon(c,recipe_icons[i],Rect2(12,4,122,122))
		if locked: icon.modulate = Color(0.78,0.74,0.72,0.7)
		label(c,r.name,Rect2(140,10,220,36),24,INK,HORIZONTAL_ALIGNMENT_LEFT,0,true)
		chip(c,Rect2(140,52,96,30),"成本 %d" % r.cost,"coin")
		chip(c,Rect2(244,52,100,30),"售價 %d" % r.price,"coin")
		chip(c,Rect2(352,52,128,30),"%.1f 秒" % (float(r.seconds)*pow(0.82,state.data.oven)),"","clock")
		label(c,"現有 %d 份" % state.data.stock[i],Rect2(142,90,180,30),16,MUTED,HORIZONTAL_ALIGNMENT_LEFT,0,true)
		var index = i
		var b = button(c,"Lv.%d 解鎖" % r.level if locked else "製作 {coin}%d" % r.cost,Rect2(330,88,152,40),func(): close_sheet(); pending_slot = -1; waiting_for_bake = false; world.walk_to(Vector3(2.9,0.12,0.07),"cook",index),"mint",18)
		b.disabled = locked or not state.data.job.is_empty() or state.data.coins < int(r.cost)
		if locked:
			var lock = BakeryIcon.new()
			lock.kind = "lock"
			lock.position = Vector2(54,46)
			lock.size = Vector2(40,40)
			c.add_child(lock)
	button(p,"回到小店",Rect2(150,568,250,48),close_sheet,"paper",19,true)

func show_upgrades() -> void:
	active_tab = "upgrade"
	var p = new_sheet("經營小店","讓小店，慢慢成為喜歡的樣子。",720)
	chip(p,Rect2(200,76,150,32),"%d" % state.data.coins,"coin")
	var kinds = ["staff","oven","decor","expansion"]
	var titles = ["雇用小幫手","升級奶油烤箱","溫暖的小角落","花園座位擴建"]
	var desc = ["自動製作出餐，離線也能賺金幣。","每級縮短製作時間 18%。","每份訂單每級多賺 3 金幣。","增加一位客人與門前花景。"]
	var discs = [Color("fde3a8"),Color("bfe6d3"),Color("f9d3da"),Color("cfe8f3")]
	for i in range(4):
		var kind: String = kinds[i]
		var maxed: bool = state.data.staff if kind == "staff" else int(state.data[kind]) >= 5
		var c = card(p,Rect2(25,122+i*146,500,130))
		var disc = HUD.Disc.new()
		disc.color = discs[i]
		disc.position = Vector2(16,20)
		disc.size = Vector2(90,90)
		c.add_child(disc)
		var icon = BakeryIcon.new()
		icon.kind = kind
		icon.position = Vector2(26,28)
		icon.size = Vector2(70,70)
		c.add_child(icon)
		label(c,titles[i],Rect2(122,10,360,34),22,INK,HORIZONTAL_ALIGNMENT_LEFT,0,true)
		label(c,desc[i],Rect2(122,44,366,26),15,MUTED)
		if kind == "staff":
			label(c,"已到店 ♡" if maxed else "尚未雇用",Rect2(122,84,160,32),16,Color("3f8f74") if maxed else MUTED,HORIZONTAL_ALIGNMENT_LEFT,0,true)
		else:
			var pips = HUD.Pips.new()
			pips.count = int(state.data[kind])
			pips.position = Vector2(118,84)
			pips.size = Vector2(130,32)
			c.add_child(pips)
		var b = button(c,"已完成" if maxed else "{coin}%d  升級" % state.upgrade_cost(kind),Rect2(298,80,186,42),func(): buy_upgrade(kind),"honey",18)
		b.disabled = maxed or state.data.coins < state.upgrade_cost(kind)

func buy_upgrade(kind: String) -> void:
	var error = state.upgrade(kind)
	if not error.is_empty(): toast(error); return
	feedback.play("upgrade")
	fx.burst(Vector2(800,450),GOLD,45)
	fx.float_text(Vector2(800,430),"UPGRADE!",GOLD,40)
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
	var p = new_sheet("甜甜收藏扭蛋","用甜星，收集藏在日常裡的小小驚喜。",740,720,true)
	var glow = ColorRect.new()
	glow.position = Vector2(110,70)
	glow.size = Vector2(500,380)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rays = ShaderMaterial.new()
	rays.shader = preload("res://shaders/reward_rays.gdshader")
	rays.set_shader_parameter("rarity_color",Color("f8c85e"))
	rays.set_shader_parameter("prism",0.6)
	rays.set_shader_parameter("power",0.55)
	glow.material = rays
	p.add_child(glow)
	create_prize_view(p,Rect2(115,80,490,360),{"id":"rainbow","rarity":5})
	label(p,"一朵花、一束光，或是一整片彩虹。",Rect2(25,446,670,37),22,INK,HORIZONTAL_ALIGNMENT_CENTER,0,true)
	chip(p,Rect2(270,492,180,34),"擁有 %d 顆" % state.data.stars,"star")
	label(p,"每完成 3 份訂單獲得 1 顆甜星",Rect2(25,530,670,28),15,MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	var b = button(p,"轉一顆幸運  {star}3",Rect2(140,570,440,76),draw_prize,"strawberry",27)
	b.breathe = state.data.motion and state.data.stars >= 3
	b.disabled = state.data.stars < 3
	button(p,"機率與保底",Rect2(110,668,230,42),show_rates,"paper",17,true)
	button(p,"預覽虹光演出",Rect2(380,668,230,42),func(): show_prism(state.catalog.collectibles.back(),true),"paper",17,true)

func draw_prize() -> void:
	if reveal_locked: return
	var item = state.draw()
	if item.is_empty(): toast("甜星不足，完成訂單或領取每日禮物吧"); return
	refresh()
	if int(item.rarity) == 5:
		show_prism(item,false)
		return
	var rarity = state.catalog.rarities[int(item.rarity)]
	var p = new_sheet("一點點期待……","圓圓正在為你打開這份心意。",740,720,true)
	reveal_locked = true
	feedback.play("draw")
	var glow = ColorRect.new()
	glow.position = Vector2(20,50)
	glow.size = Vector2(680,470)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rays = ShaderMaterial.new()
	rays.shader = preload("res://shaders/reward_rays.gdshader")
	rays.set_shader_parameter("rarity_color",Color(rarity.color))
	rays.set_shader_parameter("prism",1.0 if int(item.rarity) == 5 else 0.0)
	glow.material = rays
	p.add_child(glow)
	create_prize_view(p,Rect2(85,70,550,370),item)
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
	sheet_title.text = "%s · %s" % [rarity.tag,rarity.name]
	sheet_title.color = Color(rarity.color)
	var rw = UIKit.bold().get_string_size(sheet_title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,28).x+130
	sheet_title.size.x = rw
	sheet_title.position.x = (720-rw)*0.5
	sheet_title.queue_redraw()
	UIKit.punch(sheet_title,0.25,0.5)
	sheet_sub.text = "已放上小店展示台。" + (" 重複收藏返還 1 顆甜星。" if item.duplicate else " 新的相遇！")
	var name_label = label(p,item.name,Rect2(25,452,670,56),36,Color(rarity.color),HORIZONTAL_ALIGNMENT_CENTER,10)
	UIKit.pop_in(name_label,0.05,0.5)
	label(p,item.description,Rect2(25,512,670,40),19,MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	var keep = button(p,"好好珍藏  {heart}",Rect2(140,590,440,74),show_gacha,"strawberry",26)
	UIKit.pop_in(keep,0.2,0.6)
	feedback.play("rare" if item.rarity >= 2 else "coin")
	fx.burst(Vector2(800,420),Color(rarity.color),35+int(item.rarity)*18)

func show_prism(item: Dictionary, preview: bool) -> void:
	active_tab = "prism"
	var p = new_sheet("","",900,1600,true)
	p.framed = false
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
	float_label(p,"✦     P R I S M     ✦",Rect2(420,537,760,46),31,Color("ffcf73"))
	var title_label = float_label(p,item.name,Rect2(300,591,1000,98),65,Color("fff2d2"))
	UIKit.pop_in(title_label,0.0,0.4)
	var caption="虹光演出預覽" if preview else ("已收藏 · 重複獎勵 1 甜星" if item.get("duplicate",false) else "已收藏 · 小店展示中")
	float_label(p,caption,Rect2(430,706,740,38),21,Color("ffe0af"))
	var take = button(p,"返回扭蛋" if preview else "收下虹光",Rect2(640,772,320,68),show_gacha,"honey",25)
	take.breathe = state.data.motion
	UIKit.pop_in(take,0.25,0.6)
	feedback.play("rare")
	if state.data.motion: fx.burst(Vector2(800,425),Color("ffdfa0"),72)

func show_rates() -> void:
	active_tab = "rates"
	var p = new_sheet("每一份幸運，都有依據","基礎機率公開。沒有付費抽取，獎勵在揭曉前存檔。",770,720,true)
	var c = card(p,Rect2(40,96,640,312))
	for i in range(6):
		var r = state.catalog.rarities[i]
		var gem = HUD.Pips.new()
		gem.total = 1
		gem.count = 1
		gem.color = Color(r.color)
		gem.position = Vector2(14,14+i*48)
		gem.size = Vector2(30,40)
		c.add_child(gem)
		label(c,"%s  %s" % [r.tag,r.name],Rect2(48,14+i*48,400,40),21,Color(r.color).darkened(0.35),HORIZONTAL_ALIGNMENT_LEFT,0,true)
		label(c,"%s%%" % str(r.weight),Rect2(440,14+i*48,170,40),21,INK,HORIZONTAL_ALIGNMENT_RIGHT,0,true)
	var info = "第 30 抽夢幻以上、第 80 抽傳說以上、第 200 抽保證虹光。\n獲得對應或更高稀有度會重置該計數；高階保底優先。\n保底時，在達標等級以上依原權重重新分配機率。\n同稀有度內物品等機率。重複品保留數量並返還 1 甜星。\n未出計數：夢幻 %d / 傳說 %d / 虹光 %d\n機率、收藏和時間均在本機運算。" % [state.data.pity_epic,state.data.pity_legend,state.data.pity_prism]
	label(p,info,Rect2(48,420,630,200),16,MUTED)
	button(p,"回到扭蛋",Rect2(160,664,400,62),show_gacha,"mint",22)

func show_collection() -> void:
	active_tab = "collection"
	var p = new_sheet("甜甜的收藏","已遇見 %d / %d 種。選擇收藏，擺進店裡的展示台。" % [state.data.collection.size(),state.catalog.collectibles.size()],790,650)
	var scroll = ScrollContainer.new()
	scroll.position = Vector2(22,96)
	scroll.size = Vector2(612,670)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	p.add_child(scroll)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",16)
	grid.add_theme_constant_override("v_separation",18)
	var pad = MarginContainer.new()
	pad.add_theme_constant_override("margin_left",6)
	pad.add_theme_constant_override("margin_top",6)
	pad.add_theme_constant_override("margin_bottom",10)
	scroll.add_child(pad)
	pad.add_child(grid)
	for item in state.catalog.collectibles:
		var owned = state.data.collection.has(item.id)
		var rarity = state.catalog.rarities[int(item.rarity)]
		var c = card(grid,Rect2(0,0,284,178),Color(rarity.color))
		if not owned: c.fill = Color("f3eadb")
		var gem = HUD.Pips.new()
		gem.total = mini(int(item.rarity)+1,6)
		gem.count = gem.total if owned else 0
		gem.color = Color(rarity.color)
		gem.position = Vector2(14,6)
		gem.size = Vector2(150,34)
		gem.scale = Vector2.ONE*0.75
		c.add_child(gem)
		label(c,rarity.tag+" · "+rarity.name,Rect2(130,8,140,26),14,Color(rarity.color).darkened(0.35),HORIZONTAL_ALIGNMENT_RIGHT,0,true)
		label(c,item.name if owned else "尚未相遇",Rect2(20,42,250,38),23,INK if owned else MUTED,HORIZONTAL_ALIGNMENT_LEFT,0,true)
		label(c,"收藏 ×%d" % state.data.collection[item.id] if owned else "在扭蛋裡等你",Rect2(20,82,250,26),15,MUTED)
		var equipped = state.data.equipped == item.id
		var b = button(c,"展示中 {heart}" if equipped else ("擺進小店" if owned else "未收藏"),Rect2(18,120,248,44),func(): equip(item.id),"strawberry" if equipped else "mint",18)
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
		toast("每日心意：收下 3 顆甜星吧！")
		feedback.play("coin")
		fx.burst(Vector2(1475,143),PINK)
		reward_fly(star_pill,"star",Vector2(1475,143),3)
	else: toast("今天已領取，明天 UTC 換日後再來吧")
	refresh()
	if active_tab == "gacha": show_gacha()

func show_settings() -> void:
	active_tab = "settings"
	var p = new_sheet("小店設定","進度每 10 秒及重要操作後自動儲存。",640)
	for i in range(3):
		var key = ["sound","haptics","motion"][i]
		var title = ["音效與音樂盒","觸覺回饋","彈性動畫與漂浮光點"][i]
		var row = card(p,Rect2(30,100+i*84,490,68))
		label(row,title,Rect2(22,10,320,48),21,INK,HORIZONTAL_ALIGNMENT_LEFT,0,true)
		var toggle = HUD.Toggle.new()
		toggle.on = state.data[key]
		toggle.position = Vector2(388,16)
		toggle.size = Vector2(80,38)
		toggle.toggled.connect(func(on): feedback.play("tap"); state.data[key] = on; state.save_game(); refresh())
		row.add_child(toggle)
	button(p,"匯入造型檔",Rect2(30,372,236,52),import_appearance,"sky",19)
	button(p,"貼上造型碼",Rect2(284,372,236,52),paste_appearance,"sky",19)
	label(p,"v0.2  ·  3D 橫式經營遊戲\n客人圖鑑：飯糰（長尾山雀）、萊得（青蛙）。\n員工離線收益每分鐘 12 金幣起，上限 8 小時。\n目前使用本機時間，無廣告與付費購買。",Rect2(36,450,480,150),15,MUTED)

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
	var p = new_sheet("小店開門了，圓圓。","把幸福做成甜點，送給每一位來到這裡的朋友。",600,620,true)
	var lines = ["輕點地板，讓圓圓走到你想去的地方。","輕點客人的訂單，親自取餐、端盤與送餐。","製作時抓準攪拌節奏，賺取完美小費。","連續款待賺加成，完成心願收集更多驚喜。"]
	var tags = ["heart","pudding","coin","star"]
	for i in range(4):
		var row = card(p,Rect2(40,104+i*82,540,68))
		tex_icon(row,IconStudio.tex(tags[i]),Rect2(4,-6,80,80))
		label(row,lines[i],Rect2(86,8,440,52),19,INK,HORIZONTAL_ALIGNMENT_LEFT,0,true)
		if state.data.motion: UIKit.pop_in(row,0.15+i*0.08,0.7)
	var go = button(p,"開始今天的營業",Rect2(90,460,440,76),func(): state.data.tutorial = true; close_sheet(),"strawberry",26)
	go.breathe = state.data.motion

func welcome_back() -> void:
	active_tab = "welcome"
	var p = new_sheet("你回來啦 ♡","小幫手有認真地照顧店裡喔。",440,600,true)
	tex_icon(p,IconStudio.tex("coin"),Rect2(120,118,120,120))
	var amount = label(p,"+%d" % state.offline_reward,Rect2(240,128,260,100),56,GOLD,HORIZONTAL_ALIGNMENT_LEFT,12)
	UIKit.pop_in(amount,0.2,0.4)
	button(p,"今天也一起加油",Rect2(80,300,440,72),close_sheet,"mint",24)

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
	conversation = panel(ui,Rect2(445,654,710,140),26,true)
	var tag = HUD.Ribbon.new()
	tag.text = who.name
	tag.font_px = 22
	tag.color = Color("7ccfaf")
	tag.size = Vector2(UIKit.bold().get_string_size(who.name,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+110,44)
	tag.position = Vector2(18,-24)
	conversation.add_child(tag)
	label(conversation,who.lines[state.rng.randi_range(0,who.lines.size()-1)],Rect2(30,30,650,40),20,INK,HORIZONTAL_ALIGNMENT_LEFT,0,true)
	var r = state.recipe(int(state.data.orders[index]))
	tex_icon(conversation,recipe_icons[int(state.data.orders[index])],Rect2(370,62,80,80))
	button(conversation,"為客人準備"+r.short,Rect2(450,78,234,46),func(): request_order(index),"mint",19)
	var close = button(conversation,"",Rect2(676,-18,44,46),func(): conversation.queue_free(),"strawberry")
	close.radius = 21
	var cross = BakeryIcon.new()
	cross.kind = "close"
	cross.position = Vector2(6,3)
	cross.size = Vector2(32,32)
	close.add_child(cross)
	if state.data.motion: UIKit.pop_in(conversation,0.0,0.85)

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
	toast_box.show_text(text)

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
	var job_visible = not state.data.job.is_empty() and not modal.visible
	if job_visible and not job_box.visible: UIKit.pop_in(job_box,0.0,0.5)
	job_box.visible = job_visible
	job_box.position = world_to_ui(Vector3(3.1,2.2,-1.0))-Vector2(152,72)
	var rhythm_visible = world.is_cooking and not state.data.job.is_empty() and not modal.visible
	if rhythm_visible and not rhythm.visible: UIKit.pop_in(rhythm,0.0,0.6)
	rhythm.visible = rhythm_visible
	combo_banner.set_combo(int(state.data.combo),float(state.data.combo_remaining))
	place_pins()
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
	icons = IconStudio.new()
	add_child(icons)
	icons.build(world)
	for index in range(3): recipe_icons.append(IconStudio.recipe(index))

