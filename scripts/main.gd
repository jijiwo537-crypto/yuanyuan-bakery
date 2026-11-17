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
var xp_bar: HUD.ShopCard
var shop_card: HUD.ShopCard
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
var minigame: MiniGame
var day_clock: HUD.DayClock
var goal_bar: HUD.GoalBar
var flash: ColorRect
var day_running = false
var closing_announced = false
var next_day_button: CandyButton
var results_pending = false
var gacha: GachaShow
## HUD groups pinned to the real screen edges on wide displays.
var hud_left: Array = []
var hud_right: Array = []
var achievement_banner: AchievementShow
var trophy_button: Control
var ceremony: ShopCeremony
var clean_badges := {}
var shop_ui: Control
var shop_badges := {}
const SHOP_TITLES = {"whisk":"打蛋器","oven":"奶油烤箱","piping":"擠花袋","decor":"溫暖佈置","minis":"小圓圓員工","expansion":"花園座位"}
var gacha_ui: Control
var day_time = 0.0
var day_length = 120.0
var day_stats = {}
var cooking_slot = -1
var cooking_recipe = 0
var action_label: Label
var prize_camera: Camera3D

func _ready() -> void:
	var measuring = FileAccess.file_exists("user://measure_next_launch")
	if measuring:
		DirAccess.remove_absolute("user://measure_next_launch")
		state.save_path = "user://device_measure_only.json"
		state.data.tutorial = true
		state.data.guests = [0,1,2]
	else: state.load_game()
	apply_fps()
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
	# Every reward word, at the size it is shown, so none is rasterised mid-play.
	var digits = "+-0123456789"
	PopText.prewarm(ui,[[digits+" EXP",48],[digits,58],[digits+"好感度 Lv.UPGRADE!",48],["LEVEL UP!",58],
		["完美出爐！",70],["好吃！完成！",58],["下一份！小圓圓送餐中吃完還想再點！",40],
		["MISSOK",44],["OK",48],["GOOD",54],["GREAT",64],["PERFECT!",84],
		["開店囉!打烊囉",118,"ceremony"]])
	world.refresh_upgrade_props(state)
	get_viewport().size_changed.connect(fit_playfield)
	refresh()
	if state.offline_reward > 0: call_deferred("welcome_back")
	elif not state.data.tutorial: call_deferred("show_intro")
	else: call_deferred("show_day_start")
	get_tree().auto_accept_quit = false
	if measuring:
		var benchmark=preload("res://scripts/device_frame_sample.gd").new()
		add_child(benchmark)
		benchmark.start(self)

const OVERSCAN = 6.0
## Largest 3D picture (an iPad Pro would otherwise render 5.6 million pixels).
const MAX_RENDER_PIXELS = 4000000.0
## Fractions of native resolution, stepped down only under sustained load.
const QUALITY_STEPS = [1.0,0.88,0.78,0.72]
var quality_step = 0
var quality_time = 0.0
var quality_frames = 0
var quality_rest = 2.0
var slow_samples = 0
var steady_samples = 0

## Keeps the frame rate first: if two seconds in a row average under 90% of
## the target, the 3D resolution drops one step. Single long frames (loading,
## returning from the background) are ignored.
func watch_frame_rate(delta: float) -> void:
	if quality_rest > 0.0:
		quality_rest -= delta
		quality_time = 0.0
		quality_frames = 0
		slow_samples = 0
		return
	if delta > 0.1: return
	quality_time += delta
	quality_frames += 1
	if quality_time < 1.0: return
	var fps = quality_frames/quality_time
	quality_time = 0.0
	quality_frames = 0
	var target = float(Engine.max_fps) if Engine.max_fps > 0 else 60.0
	var refresh = DisplayServer.screen_get_refresh_rate()
	if refresh > 1.0: target = minf(target,refresh)
	slow_samples = slow_samples+1 if fps < target*0.95 else 0
	steady_samples = steady_samples+1 if fps >= target*0.985 else 0
	if slow_samples >= 2 and quality_step < QUALITY_STEPS.size()-1:
		quality_step += 1
		quality_rest = 1.5
		steady_samples = 0
		fit_playfield()
	elif steady_samples >= 10 and quality_step > 0:
		quality_step -= 1
		quality_rest = 4.0
		steady_samples = 0
		fit_playfield()

func fit_playfield() -> void:
	var extent = get_viewport().get_visible_rect().size
	game_margin = (extent-Vector2(1600,900))*0.5
	ui.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	ui.position = game_margin
	ui.size = Vector2(1600,900)
	# The shop is rendered at the screen's own pixel density (one render pixel
	# per screen pixel), not at the 900-line layout size and stretched.
	# `quality_step` only lowers it if the device cannot hold its frame rate.
	var canvas = extent+Vector2(OVERSCAN,OVERSCAN)*2
	var native = maxf(1.0,float(DisplayServer.window_get_size().y)/extent.y)
	native = minf(native,sqrt(MAX_RENDER_PIXELS/(canvas.x*canvas.y)))
	render_scale = maxf(0.72,native*QUALITY_STEPS[quality_step])
	var pixels = Vector2i((canvas*render_scale).round())
	if viewport.size != pixels: viewport.size = pixels
	if OS.get_name() == "iOS" and is_instance_valid(world) and is_instance_valid(world.sun):
		# Under sustained load, render one soft shadow cascade and keep the
		# hand-painted colour grade. This removes an entire geometry pass while
		# retaining the sunlight and contact shadows in the restaurant.
		world.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if quality_step >= 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		world.sun.directional_shadow_max_distance = 20.0 if quality_step >= 1 else 24.0
		world.sun.shadow_enabled = quality_step < 3
		if is_instance_valid(world.atmosphere): world.atmosphere.set_shader_parameter("sunlight_enabled",quality_step < 3)
		world.env.glow_enabled = quality_step == 0
	scene_rect.position = -game_margin-Vector2(OVERSCAN,OVERSCAN)
	scene_rect.size = extent+Vector2(OVERSCAN,OVERSCAN)*2
	# Keep the corner HUD inside the device's safe area (notch / Dynamic Island
	# side and the rounded corners), measured in canvas units.
	var inset = safe_insets(extent)
	if is_instance_valid(ceremony): ceremony.bleed = game_margin+Vector2(OVERSCAN,OVERSCAN)+Vector2(8,8)
	for node in hud_left:
		if not node.has_meta("base_x"): node.set_meta("base_x",node.position.x)
		node.position.x = float(node.get_meta("base_x"))-game_margin.x+inset.x
	for node in hud_right:
		if not node.has_meta("base_x"): node.set_meta("base_x",node.position.x)
		node.position.x = float(node.get_meta("base_x"))+game_margin.x-inset.y
	# The XP track starts at pos + 30; the clock track starts at x + h*0.42.
	# Place it after safe-area movement so both tracks share the same left edge.
	if is_instance_valid(fx) and is_instance_valid(day_clock): fx.xp_bar.pos = Vector2(day_clock.position.x+day_clock.size.y*0.42-30.0,112)

## Left and right safe-area insets in canvas units (zero on desktop).
func safe_insets(extent: Vector2) -> Vector2:
	var window = Vector2(DisplayServer.window_get_size())
	if window.x <= 0: return Vector2.ZERO
	var safe = Rect2(DisplayServer.get_display_safe_area())
	if safe.size.x <= 0 or safe.size.x >= window.x: return Vector2.ZERO
	var k = extent.x/window.x
	var left = maxf(0.0,safe.position.x)*k
	var right = maxf(0.0,window.x-safe.end.x)*k
	# Landscape phones report the notch inset on both sides; keep it balanced.
	# Half the inset: clear of the rounded corners without crowding inwards.
	var m = maxf(left,right)*0.5
	return Vector2(m,m)

func world_to_ui(point: Vector3) -> Vector2:
	return world.camera.unproject_position(point)/render_scale-game_margin-Vector2(OVERSCAN,OVERSCAN)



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

func button(parent: Node, text: String, rect: Rect2, action: Callable, palette: String = "mint", font_size: int = 21, ghost: bool = false, sound_kind: String = "") -> CandyButton:
	var b = CandyButton.new()
	b.text = text
	b.palette = palette
	b.font_px = font_size
	b.ghost = ghost
	if ghost: b.text_color = UIKit.TEXT_MUTED
	b.position = rect.position
	b.size = rect.size
	b.depth = 0.0 if ghost else clampf(rect.size.y*0.12,4,7)
	b.pressed.connect(func(): feedback.play(sound_kind if not sound_kind.is_empty() else button_sound(text,palette)); action.call())
	parent.add_child(b)
	return b

func icon_button(parent: Node, kind: String, pos: Vector2, action: Callable, hint: String, palette: String = "paper") -> CandyButton:
	var sound_kind = "discovery" if kind in ["trophy","collection","book"] else ("gear" if kind in ["settings","gear"] else "paper")
	var b = button(parent,"",Rect2(pos,Vector2(62,62)),action,palette,21,false,sound_kind)
	b.radius = 29
	b.tooltip_text = hint
	var icon = BakeryIcon.new()
	icon.kind = kind
	icon.position = Vector2(8,5)
	icon.size = Vector2(46,46)
	b.add_child(icon)
	return b

## Each button family has its own material: paper flicks, mint glass, sweet
## strawberry pops, warm honey marimba and airy sky bells. A few captions get
## a cue of their own.
func button_sound(caption: String, palette: String) -> String:
	if caption.contains("扭蛋") or caption.contains("轉一顆"): return "capsule"
	if caption.contains("成就") or caption.contains("收藏") or caption.contains("預覽"): return "discovery"
	if caption.contains("製作"): return "order"
	if caption.is_empty() and palette == "strawberry": return "sheet_close"
	match palette:
		"paper": return "paper"
		"strawberry": return "sweet"
		"mint": return "glass"
		"honey": return "honey"
		"sky": return "sky"
	return "tap"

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
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if OS.get_name()=="iOS" else Viewport.SCREEN_SPACE_AA_DISABLED
	world = BakeryWorld.new()
	world.guest_arrived.connect(func(_slot: int):
		if day_running: day_stats.arrived = int(day_stats.get("arrived",0))+1)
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
	weather.visible = false
	ui.add_child(weather)
	# Soft shade behind the HUD so it reads as one layer over the shop.
	for spec in [[0.0,230.0,true],[740.0,160.0,false]]:
		var band = TextureRect.new()
		var grad = Gradient.new()
		grad.set_color(0,Color(0.12,0.06,0.04,0.42 if spec[2] else 0.0))
		grad.set_color(1,Color(0.12,0.06,0.04,0.0 if spec[2] else 0.32))
		var gt = GradientTexture2D.new()
		gt.gradient = grad
		gt.fill_from = Vector2(0,0)
		gt.fill_to = Vector2(0,1)
		gt.width = 4
		gt.height = 64
		band.texture = gt
		band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		band.stretch_mode = TextureRect.STRETCH_SCALE
		band.position = Vector2(-400,spec[0]-(200 if spec[2] else 0))
		band.size = Vector2(2400,spec[1]+200)
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(band)
	world.tapped.connect(world_tap)
	world.ground_tapped.connect(func(point): feedback.play("floor"); pending_slot = -1; waiting_for_bake = false; world.walk_to(point); action_label.text = "")
	world.arrived.connect(manager_arrived)
	make_recipe_icons()
	world.warm_up()
	# HUD stays in the corners. Everything in the shop is directly touchable.
	shop_card = HUD.ShopCard.new()
	shop_card.position = Vector2(20,14)
	shop_card.size = Vector2(400,80)
	# Level and goal stars stay out of sight during play: only the day bar shows.
	shop_card.visible = false
	ui.add_child(shop_card)
	level_label = Label.new()
	xp_bar = shop_card
	level_badge = HUD.LevelBadge.new()
	level_badge.position = Vector2(16,10)
	level_badge.size = Vector2(88,88)
	level_badge.visible = false
	ui.add_child(level_badge)
	goal_bar = HUD.GoalBar.new()
	goal_bar.position = Vector2(26,166)
	goal_bar.size = Vector2(394,62)
	goal_bar.visible = false
	ui.add_child(goal_bar)
	coin_pill = HUD.CurrencyPill.new()
	coin_pill.icon = "coin"
	coin_pill.position = Vector2(1130,22)
	hud_right.append(coin_pill)
	coin_pill.size = Vector2(178,58)
	ui.add_child(coin_pill)
	star_pill = HUD.CurrencyPill.new()
	star_pill.icon = "star"
	star_pill.position = Vector2(1322,22)
	hud_right.append(star_pill)
	star_pill.size = Vector2(140,58)
	ui.add_child(star_pill)
	hud_right.append(icon_button(ui,"settings",Vector2(1500,22),show_settings,"設定"))
	var gift = button(ui,"",Rect2(1500,104,62,62),daily_gift,"paper")
	hud_right.append(gift)
	gift.radius = 29
	gift.tooltip_text = "每日心意"
	tex_icon(gift,IconStudio.tex("gift"),Rect2(-4,-8,70,70))
	gift_dot = HUD.Dot.new()
	gift_dot.position = Vector2(42,-12)
	gift_dot.size = Vector2(28,28)
	gift.add_child(gift_dot)
	var trophy = icon_button(ui,"trophy",Vector2(1500,186),show_achievements,"成就")
	trophy_button = trophy
	trophy.radius = 29
	hud_right.append(trophy)
	day_clock = HUD.DayClock.new()
	day_clock.position = Vector2(26,18)
	day_clock.size = Vector2(372,84)
	hud_left.append(day_clock)
	ui.add_child(day_clock)
	combo_banner = HUD.ComboBanner.new()
	combo_banner.position = Vector2(560,24)
	combo_banner.size = Vector2(480,130)
	ui.add_child(combo_banner)
	# Always offered between days, so closing any sheet never strands the player.
	next_day_button = button(ui,"開始新的一天",Rect2(620,790,360,78),show_day_start,"strawberry",26)
	next_day_button.visible = false
	action_label = float_label(ui,"",Rect2(450,758,700,44),24,GOLD)
	action_label.visible = false
	info_label = Label.new()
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
	rhythm.visible = false
	minigame = MiniGame.new()
	minigame.position = Vector2(530,536)
	minigame.size = Vector2(540,334)
	minigame.visible = false
	minigame.feedback = feedback
	minigame.finished.connect(minigame_done)
	minigame.step_result.connect(func(perfect): if perfect: fx.burst(minigame.position+minigame.size*0.5,GOLD,16))
	ui.add_child(minigame)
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
	flash = ColorRect.new()
	flash.size = Vector2(1600,900)
	flash.position = -game_margin
	flash.color = Color(1,1,1,0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.z_index = 40
	ui.add_child(flash)
	ceremony = ShopCeremony.new()
	ceremony.size = Vector2(1600,900)
	ceremony.z_index = 45
	ceremony.beat.connect(ceremony_beat)
	ui.add_child(ceremony)
	achievement_banner = AchievementShow.new()
	achievement_banner.size = Vector2(1600,900)
	achievement_banner.started.connect(func(_a,_preview):
		achievement_banner.dock = trophy_button.position+trophy_button.size*0.5
		feedback.play("achievement")
		world.shake = maxf(world.shake,0.0))
	achievement_banner.reward_ready.connect(func(at,stars):
		if stars > 0:
			star_pill.hold = maxf(0.0,star_pill.hold-stars)
			reward_fly(star_pill,"star",at,stars)
		else: feedback.sound("star_land"))
	achievement_banner.docked.connect(func():
		UIKit.punch(trophy_button,0.3,0.4)
		feedback.sound("stamp",4.0,-6.0)
		feedback.buzz(0.5,30))
	achievement_banner.z_index = 60
	ui.add_child(achievement_banner)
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
	shop_card.rank = ["初心小店","暖心小店","人氣小店","甜點工坊","幸福名店"][mini(state.level()-1,4)]
	level_label.text = ["初心小店","暖心小店","人氣小店","甜點工坊","幸福名店"][mini(state.level()-1,4)]
	var floor_xp = (state.level()-1)*(state.level()-1)*24
	var span = state.next_xp()-floor_xp
	xp_bar.value = float(state.data.xp-floor_xp)/float(span)*100
	xp_bar.caption = "%d / %d" % [state.data.xp-floor_xp,span]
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
		if i < world.people.size() and is_instance_valid(world.people[i]):
			var person = world.people[i]
			if b.guest != person:
				b.guest = person
				b.replay()
			b.position = world_to_ui(person.global_position+Vector3(0,1.9,0))-Vector2(41,76)
			# Only a real booking shows a bubble (and only those can be tapped).
			b.visible = not modal.visible and person.get_meta("seated",false) and i < state.data.guests.size() and int(state.data.guests[i]) >= 0 and not person.has_meta("served")
			b.patience = state.data.patience[i]
		else: b.visible = false

func update_job() -> void:
	if state.data.job.is_empty():
		job_label.text = "現有甜點 %d 份" % state.stock_total()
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
	var coin = icon == "coin"
	var count = clampi(amount/4,4,14) if coin else clampi(amount,1,6)
	pill.hold += amount
	var left = [count]
	var share = float(amount)/count
	fx.number_pop(from+Vector2(0 if coin else 60,-60 if coin else -100),amount,GOLD if coin else PINK,icon+"_still",46 if coin else 38)
	feedback.play("coin_shower" if coin and amount >= 30 else ("coin" if coin else "star_land"))
	var scale_steps = [0,2,4,7,9,12,14,16,19,21,24,26,28,31]
	var target = pill.position+Vector2(pill.size.y*0.5,pill.size.y*0.5)
	fx.fountain(icon+"_still",from,target,count,func():
		left[0] -= 1
		var landed = count-left[0]
		pill.hold = maxf(0.0,pill.hold-share) if left[0] > 0 else 0.0
		feedback.sound("coin_land" if coin else "star_land",float(scale_steps[mini(landed-1,13)])-(12.0 if coin else 0.0),-2.0)
		if left[0] <= 0:
			pill.bump(amount)
			feedback.sound("coin" if coin else "star_land",0.0,-4.0)
			feedback.buzz(0.6,25)
		else:
			pill.wiggle = 0.6
			feedback.buzz(0.25,6),50.0 if coin else 58.0)

## EXP orbs into the level bar; a level up gets the full banner.
func xp_visual(at: Vector2, amount: int, level_before: int, xp_before: int) -> void:
	if amount <= 0: return
	var floor_xp = (level_before-1)*(level_before-1)*24
	var span = level_before*level_before*24-floor_xp
	var k_from = float(xp_before-floor_xp)/float(span)
	var lv = state.level()
	var floor_now = (lv-1)*(lv-1)*24
	var k_to = float(int(state.data.xp)-floor_now)/float(lv*lv*24-floor_now)
	fx.xp_gain(at,amount,lv,k_from,k_to,lv > level_before)
	feedback.sound("xp",0.0,-3.0,0.25)
	if lv > level_before:
		get_tree().create_timer(0.8).timeout.connect(func():
			feedback.play("level_up")
			fx.level_up(lv)
			world.shake = maxf(world.shake,0.2))

func request_order(slot: int) -> void:
	if slot < 0 or slot >= state.data.orders.size() or int(state.data.guests[slot]) < 0: return
	if slot >= world.people.size() or not is_instance_valid(world.people[slot]): return
	if not world.people[slot].get_meta("seated",false): return
	var pin_at = pins[slot].position+Vector2(41,0) if slot < pins.size() else Vector2(800,300)
	# A helper heading for this guest steps aside unless already carrying.
	for m in world.minis:
		if int(m.job.get("slot",-1)) == slot:
			if m.job.get("stage","") == "to_guest":
				fx.float_text(pin_at,"小圓圓送餐中",Color("9adfdf"),24,"busy","serving")
				return
			release_claim(m)
	if slot < pins.size():
		UIKit.punch(pins[slot],0.25,0.35)
	# Busy at the oven: remember the order and make it next.
	if minigame.visible:
		if slot != cooking_slot and not queued_orders.has(slot):
			queued_orders.append(slot)
			fx.float_text(pin_at,"下一份！",GOLD,26,"","next")
			feedback.play("order")
		return
	queued_orders.erase(slot)
	var mt = world.manager.create_tween()
	mt.tween_property(world.manager,"scale",Vector3(1.08,0.9,1.08),0.08)
	mt.tween_property(world.manager,"scale",Vector3.ONE,0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	world.fx.mark_destination(world.service_point(slot))
	if is_instance_valid(conversation): conversation.queue_free()
	pending_slot = slot
	var recipe_index = int(state.data.orders[slot])
	if state.data.cargo.has(recipe_index):
		world.walk_to(guest_access(slot),"deliver",slot)
		action_label.text = "把%s送給客人" % state.recipe(recipe_index).short
	else: go_prepare(slot)
	feedback.play("order")

## Sends Yuanyuan to where this order comes from: the display case if one is
## ready, otherwise the station that makes it.
func go_prepare(slot: int) -> void:
	if slot < 0 or slot >= state.data.orders.size(): return
	var recipe_index = int(state.data.orders[slot])
	var ready = int(state.data.stock[recipe_index]) > 0
	var name = "display" if ready else state.station(recipe_index)
	var spot: Dictionary = BakeryWorld.STATIONS[name]
	world.walk_to(spot.stand,"prepare",slot)
	action_label.text = ("到%s拿%s" if ready else "到%s製作%s") % [spot.label,state.recipe(recipe_index).short]

func guest_access(slot: int) -> Vector3:
	return world.service_point(slot)

func manager_arrived(action: String, index: int) -> void:
	match action:
		"prepare":
			var recipe_index = int(state.data.orders[index])
			if state.pickup(recipe_index):
				feedback.play("pickup")
				refresh()
				world.walk_to(guest_access(index),"deliver",index)
				action_label.text = "端好囉，送去給客人！"
			else:
				# The navigation route ends at the nearest reachable station access.
				# Rechecking against the raw stand marker can loop forever when that
				# marker sits inside the counter's collision footprint.
				start_minigame(recipe_index,index)
		"deliver":
			var before_coins = int(state.data.coins)
			var before_stars = int(state.data.stars)
			var before_xp = int(state.data.xp)
			var before_level = state.level()
			var guest: Node3D = world.people[index] if index < world.people.size() else null
			if not is_instance_valid(guest): guest = null
			var dish = int(state.data.orders[index])
			var guest_kind = int(state.data.guests[index])
			var result = state.deliver(index)
			if not result.is_empty():
				if is_instance_valid(guest): guest.set_meta("served",dish)
				# Decide before anything refreshes the room, so a guest who stays
				# is never swapped out mid-celebration.
				var from_stay = world_to_ui((guest.global_position if is_instance_valid(guest) else Vector3.ZERO)+Vector3(0,1.2,0))
				var stays = stay_for_more(index,guest,guest_kind,dish,from_stay)
				if day_running and day_length-day_time <= 20.0: state.data.coins += int(result.coins*0.5)
				var gained = int(state.data.coins)-before_coins
				var from = world_to_ui((guest.global_position if is_instance_valid(guest) else Vector3.ZERO)+Vector3(0,1.2,0))
				served_fx(guest,from,result,gained)
				reward_fly(coin_pill,"coin",from,gained)
				reward_fly(star_pill,"star",from+Vector2(20,-10),int(state.data.stars)-before_stars)
				xp_visual(from+Vector2(-70,-20),int(state.data.xp)-before_xp,before_level,before_xp)
				if not stays: world.release_guest(index)
				state.save_game()
				refresh()
			pending_slot = -1
			waiting_for_bake = false
			action_label.text = ""
			next_queued()
		"cook":
			start_minigame(index,-1)
		"clean":
			if world.clean_plate(index):
				feedback.play("clean")
				world.play_animation("happy")
				gain_xp(5,world_to_ui(world.chairs[index].home+Vector3(0,1.2,0)))
				state.data.cleaned = int(state.data.get("cleaned",0))+1
				check_achievements()

func rhythm_mix(perfect: bool) -> void:
	pass

func can_craft(index: int) -> bool:
	var r = state.recipe(index)
	if not state.owns(index): toast("這道料理還不在菜單上，去扭蛋機抽抽看！"); return false
	var stock = state.stock_total()
	if state.data.coins < int(r.cost) and not (index == 0 and stock == 0): toast("金幣不足"); feedback.play("error"); return false
	return true

## The manager is at the oven: play the recipe's tool steps by hand.
func start_minigame(index: int, slot: int) -> void:
	if minigame.visible:
		if slot >= 0 and not queued_orders.has(slot): queued_orders.append(slot)
		return
	if not can_craft(index):
		pending_slot = -1
		next_queued()
		return
	cooking_slot = slot
	cooking_recipe = index
	world.is_cooking = true
	world.set_station(state.station(index))
	action_label.text = ""
	minigame.start(state.steps_for(index),{"whisk":state.data.whisk,"oven":state.data.oven,"piping":state.data.piping},Color(state.recipe(index).color))
	UIKit.pop_in(minigame,0.0,0.6)

func minigame_done(quality: int, perfects: int) -> void:
	world.is_cooking = false
	var error = state.craft(cooking_recipe,quality)
	if not error.is_empty(): world.set_station(""); toast(error); return
	if day_running: day_stats.perfect = int(day_stats.get("perfect",0))+perfects
	state.data.perfects = int(state.data.get("perfects",0))+perfects
	# Success: the dish pops up from its station in a ring of sparkles.
	var made_at: Vector3 = BakeryWorld.STATIONS[state.station(cooking_recipe)].glow
	world.set_station("")
	var oven = world_to_ui(made_at+Vector3(0,0.15,0))
	var steps = state.steps_for(cooking_recipe).size()
	var grade_stars = 1+(1 if perfects >= 1 else 0)+(1 if perfects >= steps else 0)
	fx.dish_pop(recipe_icons[cooking_recipe],oven,"完美出爐！" if perfects >= steps else ("好吃！" if perfects >= 1 else "完成！"),grade_stars,Color(state.recipe(cooking_recipe).color).lerp(GOLD,0.4))
	fx.burst(oven+Vector2(0,-70),GOLD,26+perfects*14)
	world.fx.sparkle(made_at,16+perfects*8)
	world.shake = maxf(world.shake,0.05+0.04*perfects)
	feedback.play("dish_done")
	if perfects >= steps: feedback.sound("perfect",2.0,-4.0,0.15)
	refresh()
	# Deliver to the guest it was made for, or anyone else waiting for it.
	var target = -1
	if cooking_slot >= 0 and cooking_slot < state.data.orders.size() and int(state.data.orders[cooking_slot]) == cooking_recipe: target = cooking_slot
	else:
		for s in range(state.data.orders.size()):
			if int(state.data.orders[s]) == cooking_recipe and s < world.people.size() and is_instance_valid(world.people[s]) and world.people[s].get_meta("seated",false):
				target = s
				break
	if target >= 0 and state.pickup(cooking_recipe):
		refresh()
		pending_slot = target
		world.walk_to(guest_access(target),"deliver",target)
	else:
		next_queued()
	cooking_slot = -1
	check_achievements()
	state.save_game()

## Serving a guest: dessert lands, guest beams, hearts and coins fly, and a
## combo lands like a hit in a fighting game.
func served_fx(guest: Node3D, from: Vector2, result: Dictionary, gained: int) -> void:
	feedback.play("serve")
	fx.shockwave(from,GOLD,170,20)
	fx.flash_glow(from,Color(1,0.85,0.5),200,0.45)
	fx.burst(from,GOLD,30)
	if guest is GuestActor: guest.celebrate()
	if is_instance_valid(guest):
		world.fx.hearts(guest.global_position+Vector3(0,1.4,0),3+mini(int(result.combo),6))
		world.fx.sparkle(guest.global_position+Vector3(0,1.0,0),12)
	fx.number_pop(from+Vector2(110,-30),2 if int(result.tip) >= 6 else 1,Color("ff7d98"),"heart",30)
	feedback.sound("heart",0.0,-6.0,0.35)
	if result.heart_up:
		var who = state.catalog.characters[0]
		for c in state.catalog.characters:
			if c.id == result.guest: who = c
		toast("%s 的好感度提升到 Lv.%d！" % [who.name,result.heart_level])
		fx.burst(from,Color("ff7d98"),60)
		fx.float_text(from+Vector2(0,-110),"好感度 Lv.%d" % result.heart_level,Color("ff7d98"),40,"","love")
		if is_instance_valid(guest): world.fx.hearts(guest.global_position+Vector3(0,1.6,0),14)
	if day_running:
		day_stats.earned = int(day_stats.get("earned",0))+gained
		day_stats.served = int(day_stats.get("served",0))+1
		day_stats.tips = int(day_stats.get("tips",0))+int(result.tip)
		day_stats.best = maxi(int(day_stats.get("best",0)),int(result.combo))
		if result.heart_up: day_stats.hearts = int(day_stats.get("hearts",0))+1
		goal_bar.earned = day_stats.earned
	if int(result.combo) >= 2: combo_hit(int(result.combo),from)
	check_achievements()

func combo_hit(n: int, at: Vector2) -> void:
	var tier = clampi(n/4,0,4)
	combo_banner.hit(n)
	feedback.combo(n)
	world.shake = 0.06+0.07*tier
	flash.color = Color(1,1,1,0.12+0.06*tier) if n < 10 else Color.from_hsv(randf(),0.4,1.0,0.3)
	flash.create_tween().tween_property(flash,"color:a",0.0,0.25+0.05*tier)
	for k in range(1+tier):
		fx.burst(at+Vector2(randf_range(-60,60),randf_range(-40,20)),Color.from_hsv(randf(),0.5,1.0) if n >= 10 else GOLD,14+tier*8)
	if n >= 3 and state.data.motion:
		# Hit-stop: a sliver of frozen time sells the impact.
		Engine.time_scale = 0.05
		await get_tree().create_timer(0.035+0.02*tier,true,false,true).timeout
		Engine.time_scale = 1.0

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
			go_prepare(pending_slot)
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
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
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
	feedback.sound("sheet_open")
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
	if modal.visible: feedback.sound("sheet_close")
	modal.visible = false
	if is_instance_valid(viewport): viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	active_tab = ""
	if reveal_view != null: reveal_view.queue_free(); reveal_view = null; reveal_item = null
	state.save_game()
	refresh()

func show_bake() -> void:
	active_tab = "bake"
	var p = new_sheet("今日菜單","菜單 %d / %d 道 · 選一道，圓圓會親手製作。其他料理在扭蛋機等你。" % [state.menu_count(),state.catalog.recipes.size()],760,1040,true)
	var scroll = ScrollContainer.new()
	scroll.position = Vector2(24,92)
	scroll.size = Vector2(992,640)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 8
	p.add_child(scroll)
	var pad = MarginContainer.new()
	for side in ["left","top","bottom"]: pad.add_theme_constant_override("margin_"+side,6)
	scroll.add_child(pad)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",18)
	grid.add_theme_constant_override("v_separation",16)
	pad.add_child(grid)
	# Unlocked first, then by level.
	var order = range(state.catalog.recipes.size())
	order.sort_custom(func(a,b):
		if state.owns(a) != state.owns(b): return state.owns(a)
		return int(state.recipe(a).get("rarity",0)) < int(state.recipe(b).get("rarity",0)))
	for i in order:
		var r = state.recipe(i)
		var locked = not state.owns(i)
		var c = card(grid,Rect2(0,0,470,128),Color(r.color))
		if locked: c.fill = Color("f3eadb")
		var disc = HUD.Disc.new()
		disc.color = Color("fff7e8") if not locked else Color("e6dccd")
		disc.position = Vector2(18,14)
		disc.size = Vector2(100,100)
		c.add_child(disc)
		var icon = tex_icon(c,recipe_icons[i],Rect2(10,4,116,116))
		if locked: icon.modulate = Color(0.78,0.74,0.72,0.7)
		label(c,r.name,Rect2(132,8,230,34),22,INK if not locked else MUTED,HORIZONTAL_ALIGNMENT_LEFT,0,true)
		chip(c,Rect2(132,48,100,30),"售價 %d" % state.price_of(i),"coin")
		var tier_color = Color(state.catalog.rarities[int(r.get("rarity",0))].color)
		var stars_text = "★".repeat(state.menu_stars(i))+"☆".repeat(BakeryState.MAX_MENU_STARS-state.menu_stars(i)) if not locked else state.catalog.rarities[int(r.get("rarity",0))].tag+"卡"
		label(c,stars_text,Rect2(262,86,120,30),15,tier_color.darkened(0.25),HORIZONTAL_ALIGNMENT_LEFT,0,true)
		chip(c,Rect2(240,48,96,30),"成本 %d" % r.cost,"coin")
		label(c,"現有 %d" % int(state.data.stock[i]),Rect2(134,86,120,30),15,MUTED,HORIZONTAL_ALIGNMENT_LEFT,0,true)
		var index = i
		var b = button(c,"去扭蛋" if locked else "製作",Rect2(346,72,108,42),func():
			if not state.owns(index): show_gacha(); return
			close_sheet(); pending_slot = -1; waiting_for_bake = false; world.walk_to(BakeryWorld.STATIONS[state.station(index)].stand,"cook",index),"paper" if locked else "mint",18,false,"capsule" if locked else "")
		b.disabled = not locked and state.data.coins < int(r.cost)
		if locked:
			var lock = BakeryIcon.new()
			lock.kind = "lock"
			lock.position = Vector2(48,42)
			lock.size = Vector2(40,40)
			c.add_child(lock)

func show_upgrades() -> void:
	active_tab = "upgrade"
	var p = new_sheet("下班採買","用今天賺到的金幣，升級工具與小店。",640,1000,true)
	chip(p,Rect2(425,80,150,32),"%d" % state.data.coins,"coin")
	var kinds = ["whisk","oven","piping","decor","staff","expansion"]
	var titles = {"whisk":"打蛋器","oven":"奶油烤箱","piping":"擠花袋","decor":"溫暖佈置","staff":"雇用小幫手","expansion":"花園座位"}
	var desc = {"whisk":"攪拌需要的點擊次數更少。","oven":"金色區域更寬，指針更慢。","piping":"目標區更寬，擠花更好控制。","decor":"每份訂單多賺 3 金幣。","staff":"營業時自動製作與出餐。","expansion":"多一位客人，目標也更高。"}
	var discs = {"whisk":Color("f9d3da"),"oven":Color("bfe6d3"),"piping":Color("fde3a8"),"decor":Color("f9d3da"),"staff":Color("fde3a8"),"expansion":Color("cfe8f3")}
	for i in range(kinds.size()):
		var kind: String = kinds[i]
		var maxed: bool = state.data.staff if kind == "staff" else int(state.data[kind]) >= 5
		var c = card(p,Rect2(30+(i%2)*480,128+(i/2)*140,460,124))
		var disc = HUD.Disc.new()
		disc.color = discs[kind]
		disc.position = Vector2(14,16)
		disc.size = Vector2(90,90)
		c.add_child(disc)
		var icon = BakeryIcon.new()
		icon.kind = kind
		icon.position = Vector2(24,24)
		icon.size = Vector2(70,70)
		c.add_child(icon)
		label(c,titles[kind],Rect2(118,8,330,34),22,INK,HORIZONTAL_ALIGNMENT_LEFT,0,true)
		label(c,desc[kind],Rect2(118,40,330,26),15,MUTED)
		if kind == "staff":
			label(c,"已到店 ♡" if maxed else "尚未雇用",Rect2(118,80,150,32),16,Color("3f8f74") if maxed else MUTED,HORIZONTAL_ALIGNMENT_LEFT,0,true)
		else:
			var pips = HUD.Pips.new()
			pips.count = int(state.data[kind])
			pips.position = Vector2(114,80)
			pips.size = Vector2(130,32)
			c.add_child(pips)
		var b = button(c,"已完成" if maxed else "{coin}%d" % state.upgrade_cost(kind),Rect2(290,74,152,42),func(): buy_upgrade(kind),"honey",19)
		b.disabled = maxed or state.data.coins < state.upgrade_cost(kind)
	if not day_running:
		button(p,"開始第 %d 天" % int(state.data.day),Rect2(330,560,340,62),show_day_start,"strawberry",24)

func buy_upgrade(kind: String) -> void:
	var error = state.upgrade(kind)
	if not error.is_empty(): toast(error); return
	feedback.play("upgrade")
	fx.burst(Vector2(800,450),GOLD,45)
	fx.float_text(Vector2(800,430),"UPGRADE!",GOLD,40,"","upgrade")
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
	# The covered restaurant is a still backdrop while the capsule stage runs.
	# Avoid rendering two 3D worlds on every frame of this costly animation.
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var p = new_sheet("","",900,1600,true)
	p.framed = false
	for control in p.get_children(): control.hide()
	gacha = GachaShow.new()
	p.add_child(gacha)
	gacha.setup(self,world,feedback,state.data.motion)
	gacha.finished.connect(gacha_result)
	gacha_ui = Control.new()
	gacha_ui.size = Vector2(1600,900)
	gacha_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(gacha_ui)
	var title = HUD.Ribbon.new()
	title.text = "菜單扭蛋機"
	title.font_px = 32
	title.size = Vector2(380,62)
	title.position = Vector2(610,26)
	gacha_ui.add_child(title)
	chip(gacha_ui,Rect2(590,104,200,40),"擁有 %d 顆" % state.data.stars,"star")
	chip(gacha_ui,Rect2(810,104,200,40),"菜單 %d / %d" % [state.menu_count(),state.catalog.recipes.size()],"","book")
	var hint = float_label(gacha_ui,"抽到新料理就會加入菜單 · 重複抽到讓料理升星、售價提高",Rect2(400,858,800,30),16,Color("ffe9c9"))
	hint.modulate.a = 0.9
	var b = button(gacha_ui,"轉一顆幸運  {star}3",Rect2(580,716,440,78),draw_prize,"strawberry",30)
	b.breathe = state.data.motion and state.data.stars >= 3
	b.disabled = state.data.stars < 3
	button(gacha_ui,"機率與保底",Rect2(560,806,220,46),show_rates,"paper",18,true)
	button(gacha_ui,"預覽虹光演出",Rect2(820,806,220,46),func(): play_gacha(preview_prize(),true),"paper",18,true)
	var close = button(gacha_ui,"",Rect2(1480,30,64,66),close_sheet,"strawberry")
	close.radius = 30
	var cross = BakeryIcon.new()
	cross.kind = "close"
	cross.position = Vector2(10,6)
	cross.size = Vector2(44,44)
	close.add_child(cross)

func draw_prize() -> void:
	if reveal_locked: return
	if state.data.stars < 3: toast("甜星不足，完成訂單或領取每日禮物吧"); return
	if active_tab != "gacha" or not is_instance_valid(gacha): show_gacha()
	var item = state.draw()
	if item.is_empty(): return
	refresh()
	play_gacha(item,false)

var result_box: Control

func play_gacha(item: Dictionary, preview: bool) -> void:
	if active_tab != "gacha" or not is_instance_valid(gacha): show_gacha()
	if is_instance_valid(result_box): result_box.queue_free()
	reveal_locked = true
	gacha_ui.hide()
	gacha.set_meta("preview",preview)
	gacha.play(item,preview)

## The rainbow dish, as a no-cost preview of the top-tier show.
func preview_prize() -> Dictionary:
	var index = state.recipe_index("prism")
	var rec = state.recipe(index)
	return {"id":"prism","name":rec.name,"rarity":4,"description":rec.get("desc",""),"recipe":index,"duplicate":state.owns(index),"stars":maxi(1,state.menu_stars(index)),"maxed":false,"price":state.price_of(index)}

## Result card: rarity ribbon, the dish's name, NEW or a star rank-up, its
## price and description, then the buttons.
func gacha_result() -> void:
	reveal_locked = false
	# Let the result card settle before any achievement takes the stage.
	get_tree().create_timer(2.2).timeout.connect(check_achievements)
	var item = gacha.item
	var tier = clampi(int(item.rarity),0,4)
	var r = state.catalog.rarities[tier]
	var preview = gacha.get_meta("preview",false)
	var motion = bool(state.data.motion)
	var box = Control.new()
	box.size = Vector2(1600,900)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gacha.get_parent().add_child(box)
	result_box = box
	var tag = HUD.Ribbon.new()
	tag.text = "%s卡 · %s" % [r.tag,r.name]
	tag.color = Color(r.color) if tier < 4 else Color("ff8fd0")
	tag.font_px = 30
	tag.size = Vector2(380,60)
	tag.position = Vector2(610,24)
	box.add_child(tag)
	UIKit.pop_in(tag,0.0,0.3)
	var card_rect = Rect2(470,560,660,236)
	var c = panel(box,card_rect,28,true)
	if motion:
		c.pivot_offset = card_rect.size*0.5
		c.scale = Vector2(0.6,0.6)
		c.modulate.a = 0.0
		var tw = c.create_tween().set_parallel(true)
		tw.tween_property(c,"scale",Vector2.ONE,0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(c,"modulate:a",1.0,0.2)
	var name_label = label(c,str(item.name),Rect2(20,16,620,56),40,Color(r.color).darkened(0.35) if tier < 4 else Color("d4559a"),HORIZONTAL_ALIGNMENT_CENTER,0,true)
	UIKit.pop_in(name_label,0.1,0.4)
	var is_new = not bool(item.get("duplicate",false))
	var badge = HUD.Ribbon.new()
	badge.font_px = 22
	if preview: badge.text = "演出預覽"
	elif is_new: badge.text = "NEW！加入菜單"
	elif bool(item.get("maxed",false)): badge.text = "★5 滿星 · 返還 1 顆甜星"
	else: badge.text = "料理升星！"
	badge.color = Color("f36f9f") if is_new else Color("f8c85e")
	badge.size = Vector2(UIKit.bold().get_string_size(badge.text,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+100,44)
	badge.position = Vector2((card_rect.size.x-badge.size.x)*0.5,-26)
	badge.rotation = -0.03
	c.add_child(badge)
	UIKit.pop_in(badge,0.35,0.2)
	# Star rank: the new star stamps in with a sparkle.
	var stars = int(item.get("stars",1))
	for i in range(BakeryState.MAX_MENU_STARS):
		var s = HUD.BigStar.new()
		s.lit = i < stars
		s.size = Vector2(46,46)
		s.position = Vector2(card_rect.size.x*0.5-(BakeryState.MAX_MENU_STARS*52)*0.5+i*52,76)
		c.add_child(s)
		if motion:
			s.pivot_offset = s.size*0.5
			var fresh = i == stars-1 and not preview
			s.scale = Vector2.ONE*(2.4 if fresh else 0.3)
			s.modulate.a = 0.0
			var d = 0.45+i*0.07+(0.25 if fresh else 0.0)
			var st = s.create_tween().set_parallel(true)
			st.tween_property(s,"scale",Vector2.ONE,0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(d)
			st.tween_property(s,"modulate:a",1.0,0.12).set_delay(d)
			if fresh:
				var at = card_rect.position+s.position+s.size*0.5
				get_tree().create_timer(d+0.25).timeout.connect(func():
					feedback.play("star_slam%d" % clampi(stars-1,0,2))
					fx.burst(at,GOLD,28)
					fx.shockwave(at,GOLD,90,12))
	label(c,"售價 %d 金幣  ·  %s" % [int(item.get("price",0)),str(item.description)],Rect2(24,128,612,34),18,MUTED,HORIZONTAL_ALIGNMENT_CENTER,0,true)
	var keep = button(c,"返回扭蛋" if preview else "收進菜單  {heart}",Rect2(60,170,260,56),show_gacha,"honey" if tier >= 3 else "strawberry",24)
	var again = button(c,"再轉一顆  {star}3",Rect2(340,170,260,56),draw_prize,"mint",22)
	again.disabled = state.data.stars < 3
	if motion:
		UIKit.pop_in(keep,0.6,0.5)
		UIKit.pop_in(again,0.7,0.5)
		keep.breathe = true

func show_prism(item: Dictionary, preview: bool) -> void:
	play_gacha(item,preview)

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
	var info = "第 20 抽夢幻以上、第 60 抽傳說以上、第 150 抽保證虹光。\n獲得對應或更高稀有度會重置該計數；高階保底優先。\n保底時，在達標等級以上依原權重重新分配機率。\n同稀有度內物品等機率。重複品保留數量並返還 1 甜星。\n未出計數：夢幻 %d / 傳說 %d / 虹光 %d\n機率、收藏和時間均在本機運算。" % [state.data.pity_epic,state.data.pity_legend,state.data.pity_prism]
	label(p,info,Rect2(48,420,630,200),16,MUTED)
	button(p,"回到扭蛋",Rect2(160,664,400,62),show_gacha,"mint",22)

func show_collection() -> void:
	active_tab = "collection"
	var p = new_sheet("甜甜的收藏","已遇見 %d / %d 種。選擇收藏，擺進店裡的展示台。" % [state.data.collection.size(),state.catalog.collectibles.size()],790,650)
	var scroll = ScrollContainer.new()
	scroll.position = Vector2(22,96)
	scroll.size = Vector2(612,670)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 8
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
	feedback.play("discovery")

func daily_gift() -> void:
	if state.claim_daily():
		toast("每日心意：收下 3 顆甜星吧！")
		feedback.play("gift")
		fx.burst(Vector2(1475,143),PINK)
		reward_fly(star_pill,"star",Vector2(1475,143),3)
	else: toast("今天已領取，明天 UTC 換日後再來吧")
	refresh()
	if active_tab == "gacha": show_gacha()

func show_settings() -> void:
	active_tab = "settings"
	var p = new_sheet("小店設定","進度每 10 秒及重要操作後自動儲存。",700)
	for i in range(3):
		var key = ["sound","haptics","motion"][i]
		var title = ["音效與音樂盒","觸覺回饋","彈性動畫與漂浮光點"][i]
		var row = card(p,Rect2(30,100+i*84,490,68))
		label(row,title,Rect2(22,10,320,48),21,INK,HORIZONTAL_ALIGNMENT_LEFT,0,true)
		var toggle = HUD.Toggle.new()
		toggle.on = state.data[key]
		toggle.position = Vector2(388,16)
		toggle.size = Vector2(80,38)
		toggle.toggled.connect(func(on): feedback.play("toggle_on" if on else "toggle_off"); state.data[key] = on; state.save_game(); refresh())
		row.add_child(toggle)
	# Frame rate: 120 is for ProMotion screens (iPhone 13 Pro and later Pro models).
	var fps_row = card(p,Rect2(30,352,490,68))
	label(fps_row,"畫面幀數",Rect2(22,10,160,48),21,INK,HORIZONTAL_ALIGNMENT_LEFT,0,true)
	var current = int(state.data.get("fps",60))
	for j in range(3):
		var v = [30,60,120][j]
		var chosen = v == current
		button(fps_row,"%d" % v,Rect2(196+j*96,12,86,44),func(): set_fps(v),"strawberry" if chosen else "sky",20,not chosen)
	button(p,"匯入造型檔",Rect2(30,436,236,52),import_appearance,"sky",19)
	button(p,"貼上造型碼",Rect2(284,436,236,52),paste_appearance,"sky",19)
	# Reward word colours from the lettering studio (studio/lettering.html).
	button(p,"貼上文字配色碼",Rect2(30,500,236,52),paste_lettering,"honey",19)
	button(p,"還原文字配色",Rect2(284,500,236,52),reset_lettering,"paper",19)
	label(p,"v0.2  ·  3D 橫式經營遊戲\n客人圖鑑：飯糰（長尾山雀）、萊得（青蛙）。\n員工離線收益每分鐘 12 金幣起，上限 8 小時。",Rect2(36,564,480,100),15,MUTED)

func apply_fps() -> void:
	var fps = int(state.data.get("fps",60))
	Engine.max_fps = fps
	# Let the display run as fast as the chosen cap (vsync still paces frames).
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)

func set_fps(v: int) -> void:
	state.data.fps = v
	apply_fps()
	state.save_game()
	toast("畫面幀數：每秒 %d 幀" % v + ("（需支援 ProMotion 的 Pro 機型）" if v == 120 else ""))
	show_settings()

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

func paste_lettering() -> void:
	var n = Lettering.apply_code(DisplayServer.clipboard_get())
	if n < 0:
		toast("請先在文字配色室按「複製配色碼」。")
		return
	feedback.play("upgrade")
	toast("已套用 %d 種文字配色" % n)
	fx.float_text(Vector2(800,330),"完美出爐！",GOLD,56,"","dish_perfect")

func reset_lettering() -> void:
	Lettering.reset()
	toast("文字配色已還原")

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
	var lines = ["每天營業 60 秒，從早上忙到傍晚。","輕點客人的訂單，圓圓會親手製作、端盤送餐。","打蛋器、烤箱、擠花袋，抓準時機做出完美甜點。","連續款待越多越瘋狂，打烊後用金幣升級小店。"]
	var tags = ["heart","pudding","coin","star"]
	for i in range(4):
		var row = card(p,Rect2(40,104+i*82,540,68))
		tex_icon(row,IconStudio.tex(tags[i]),Rect2(4,-6,80,80))
		label(row,lines[i],Rect2(86,8,440,52),19,INK,HORIZONTAL_ALIGNMENT_LEFT,0,true)
		if state.data.motion: UIKit.pop_in(row,0.15+i*0.08,0.7)
	var go = button(p,"開始今天的營業",Rect2(90,460,440,76),func(): state.data.tutorial = true; show_day_start(),"strawberry",26)
	go.breathe = state.data.motion

func welcome_back() -> void:
	active_tab = "welcome"
	var p = new_sheet("你回來啦 ♡","小幫手有認真地照顧店裡喔。",440,600,true)
	tex_icon(p,IconStudio.tex("coin"),Rect2(120,118,120,120))
	var amount = label(p,"+%d" % state.offline_reward,Rect2(240,128,260,100),56,GOLD,HORIZONTAL_ALIGNMENT_LEFT,12)
	UIKit.pop_in(amount,0.2,0.4)
	button(p,"今天也一起加油",Rect2(80,300,440,72),show_day_start,"mint",24)

func world_tap(kind: String, index: int) -> void:
	match kind:
		"bake":
			if not minigame.visible: show_bake()
		"collection": feedback.play("discovery"); show_collection()
		"gacha": feedback.play("capsule"); show_gacha()
		"upgrade": show_upgrades()
		"guest": feedback.play("guest"); show_guest(index)
		"shop":
			if active_tab == "shop": shop_upgrade(BakeryWorld.SHOP_KINDS[index])
		"dirty":
			if index >= 0 and index < world.chairs.size():
				world.walk_to(world.chairs[index].approach,"clean",index)
				feedback.play("paper")
		"manager":
			feedback.play("heart")
			world.fx.hearts(world.manager.position+Vector3(0,1.6,0),3)
			var tw = world.manager.create_tween().set_trans(Tween.TRANS_SINE)
			tw.tween_property(world.manager,"scale",Vector3.ONE*1.09,0.14)
			tw.tween_property(world.manager,"scale",Vector3.ONE,0.3)

func show_guest(index: int) -> void:
	if is_instance_valid(conversation): conversation.queue_free()
	if int(state.data.guests[index]) < 0: return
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
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN: world.zoom = minf(19.5,world.zoom+0.3)

func toast(text: String) -> void:
	toast_box.show_text(text)
	feedback.sound("toast")

func _process(delta: float) -> void:
	var freeze_backdrop = modal.visible or minigame.visible
	var update_mode = SubViewport.UPDATE_DISABLED if freeze_backdrop else SubViewport.UPDATE_ALWAYS
	if viewport.render_target_update_mode != update_mode: viewport.render_target_update_mode = update_mode
	if not freeze_backdrop: watch_frame_rate(delta)
	if not is_instance_valid(world): return
	var world_mode = Node.PROCESS_MODE_DISABLED if freeze_backdrop else Node.PROCESS_MODE_INHERIT
	if world.process_mode != world_mode:
		world.process_mode = world_mode
		if world_mode == Node.PROCESS_MODE_INHERIT: world.sync(state)
	boost_cooldown = maxf(0,boost_cooldown-delta)
	if day_running and not freeze_backdrop:
		day_time += delta
		world.outdoor.set_daytime(day_time/day_length)
		day_clock.left = maxf(0,day_length-day_time)
		world.closing_in = day_clock.left
		if world.closing_in <= 36.0: world.closed = true
		if world.closing_in <= 24.0 and not closing_announced:
			closing_announced = true
			world.prepare_closing()
		if day_time >= day_length and world.departing.is_empty() and world.diners.is_empty(): end_day()
	state.busy_kinds = world.busy_kinds()
	var idle_between_days = not day_running and not modal.visible and not results_pending and active_tab != "shop" and not minigame.visible and not reveal_locked
	if idle_between_days != next_day_button.visible:
		next_day_button.visible = idle_between_days
		if idle_between_days:
			next_day_button.text = "開始第 %d 天" % int(state.data.day)
			next_day_button.breathe = state.data.motion
			UIKit.pop_in(next_day_button,0.0,0.4)
	if day_running and not freeze_backdrop and world.closing_in > 36.0:
		# Patience only runs once the guest has sat down.
		for i in range(mini(world.people.size(),state.data.patience.size())):
			var person = world.people[i]
			if not is_instance_valid(person) or not person.get_meta("seated",false): state.data.patience[i] = 100.0
		var expired = state.tick_service(delta)
		if not expired.is_empty():
			day_stats.missed = int(day_stats.get("missed",0))+expired.size()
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
			go_prepare(pending_slot)
	cargo_timer += delta
	if cargo_timer >= 0.3:
		cargo_timer = 0.0
		reconcile_cargo()
	auto_timer += delta
	if day_running and auto_timer >= 0.4:
		auto_timer = 0
		dispatch_minis()
	update_job()
	var job_visible = not state.data.job.is_empty() and not modal.visible
	if job_visible and not job_box.visible: UIKit.pop_in(job_box,0.0,0.5)
	job_box.visible = job_visible
	job_box.position = world_to_ui(Vector3(3.1,2.2,-1.0))-Vector2(152,72)
	combo_banner.set_combo(int(state.data.combo) if day_running else 0,float(state.data.combo_remaining) if day_running else 0.0,state.combo_window())
	place_pins()
	place_clean_badges()
	place_shop_badges()
	save_timer += delta
	if save_timer > 10: save_timer = 0; state.save_game()
	if is_instance_valid(reveal_item) and state.data.motion:
		reveal_item.rotation.y += delta*(8.0 if reveal_locked else 0.45)
		for child in reveal_item.get_children():
			if child.has_meta("spin"): child.rotation.y += delta*0.6
	sounds_timer += delta
	if sounds_timer > 9:
		sounds_timer = 0
		pass

var cargo_timer = 0.0

## The tray only carries dishes someone is still waiting for. A dish whose
## guest left, was served by a helper or changed their order goes back to the
## display case, so Yuanyuan never walks around holding a plate for nobody.
func reconcile_cargo() -> void:
	if state.data.cargo.is_empty(): return
	var wanted := {}
	for s in range(state.data.orders.size()):
		if int(state.data.guests[s]) < 0: continue
		if s < world.people.size() and is_instance_valid(world.people[s]) and world.people[s].has_meta("served"): continue
		var dish = int(state.data.orders[s])
		wanted[dish] = int(wanted.get(dish,0))+1
	var kept: Array = []
	var returned = false
	for dish in state.data.cargo:
		var d = int(dish)
		if int(wanted.get(d,0)) > 0:
			wanted[d] = int(wanted[d])-1
			kept.append(d)
		else:
			state.data.stock[d] = int(state.data.stock[d])+1
			returned = true
	if not returned: return
	state.data.cargo = kept
	if kept.is_empty() and world.destination_action == "deliver":
		world.destination_action = ""
		pending_slot = -1
		action_label.text = ""
	refresh()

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
				go_prepare(pending_slot)

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and modal.visible: close_sheet()

func make_recipe_icons() -> void:
	icons = IconStudio.new()
	add_child(icons)
	icons.build(world)
	for index in range(state.catalog.recipes.size()): recipe_icons.append(IconStudio.recipe(index))

# ------------------------------------------------------------------ day loop
const WEATHER_NAMES = {"sunny":"晴天","rain":"雨天","snow":"下雪"}
var today_weather = "sunny"

func show_day_start() -> void:
	exit_shop()
	active_tab = "day"
	world.close_shop()
	world.outdoor.set_daytime(0.0)
	day_clock.day = int(state.data.day)
	day_clock.running = false
	day_clock.left = day_length
	var roll = state.rng.randf()
	today_weather = "sunny" if roll < 0.6 or int(state.data.day) == 1 else ("rain" if roll < 0.8 else "snow")
	day_clock.weather = today_weather
	day_clock.weekday = ["星期一","星期二","星期三","星期四","星期五","星期六","星期日"][(int(state.data.day)-1)%7]
	world.outdoor.set_weather(today_weather)
	var holiday = state.is_holiday()
	day_length = 180.0 if holiday else 120.0
	day_clock.total = day_length
	day_clock.left = day_length
	day_clock.holiday = holiday
	var weekday = ["週一","週二","週三","週四","週五","週六","週日"][(int(state.data.day)-1)%7]
	var p = new_sheet("第 %d 天 · %s" % [int(state.data.day),weekday],("假日營業 3 分鐘，客人特別多！" if holiday else "營業 2 分鐘。")+"今天是%s。" % WEATHER_NAMES[today_weather],520,600,true)
	var goals = state.day_goals(day_length)
	for i in range(3):
		var c = card(p,Rect2(40+i*180,110,160,170))
		var stars = HUD.Pips.new()
		stars.total = i+1
		stars.count = i+1
		stars.position = Vector2(80-(i+1)*12,18)
		stars.size = Vector2(150,34)
		c.add_child(stars)
		chip(c,Rect2(22,74,116,34),"%d" % goals[i],"coin")
		label(c,["及格","很棒","完美"][i],Rect2(0,118,160,36),19,MUTED,HORIZONTAL_ALIGNMENT_CENTER,0,true)
		if state.data.motion: UIKit.pop_in(c,0.1+i*0.08,0.6)
	var go = button(p,"開店！",Rect2(130,330,340,90),start_day,"strawberry",34)
	go.breathe = state.data.motion

func start_day() -> void:
	close_sheet()
	day_running = true
	closing_announced = false
	day_time = 0.0
	day_stats = {"earned":0,"served":0,"arrived":0,"missed":0,"tips":0,"best":0,"perfect":0,"hearts":0}
	goal_bar.reset(state.day_goals(day_length))
	day_clock.running = true
	state.patience_rate = 100.0/38.0
	state.data.combo = 0
	state.data.combo_remaining = 0.0
	state.begin_day()
	world.open_shop()
	feedback.play("open_fanfare")
	ceremony.play("open","開店囉！","",state.data.motion)
	refresh()

func end_day() -> void:
	day_running = false
	combo_banner.set_combo(0,0.0)
	day_clock.running = false
	day_clock.left = 0
	state.patience_rate = 1.0/1.8
	minigame.visible = false
	world.is_cooking = false
	world.set_station("")
	state.data.cargo = []
	pending_slot = -1
	world.close_shop()
	var stars = state.review_stars(int(day_stats.get("earned",0)),int(day_stats.get("arrived",0)),int(day_stats.get("served",0)),int(day_stats.get("missed",0)),day_length)
	day_stats.stars = stars
	if stars == 3: state.data.three_stars = int(state.data.get("three_stars",0))+1
	check_achievements()
	state.data.day = int(state.data.day)+1
	state.save_game()
	feedback.play("close_fanfare")
	ceremony.play("close","打烊囉","",state.data.motion)
	refresh()
	results_pending = true
	await get_tree().create_timer(2.5 if state.data.motion else 1.2).timeout
	results_pending = false
	show_results()

## Haptics and camera beats synced with the ceremony's choreography.
func ceremony_beat(name: String) -> void:
	match name:
		"reveal": feedback.buzz(0.4,30)
		"flip":
			world.shake = maxf(world.shake,0.16)
			feedback.buzz(1.0,60)
		"title":
			var letters = ceremony.title.length()
			for i in range(letters):
				feedback.blip(feedback.pentatonic(5+i*2,523.25),0.2,-12,i*0.6/letters)
		"shut": feedback.buzz(0.3,40)

func show_results() -> void:
	active_tab = "results"
	var p = new_sheet("今日成績","辛苦了！圓圓今天也很努力。",660,640,true)
	var motion = bool(state.data.motion)
	var stars = int(day_stats.get("stars",0))
	var earned = int(day_stats.get("earned",0))
	var best_before = int(state.data.get("best_earned",0))
	var record = earned > best_before and earned > 0
	if record: state.data.best_earned = earned
	var sheet_origin = p.position
	# 1. Stars slam down one by one, each with a ring of confetti and a rising note.
	for i in range(3):
		var star = HUD.BigStar.new()
		star.lit = i < stars
		star.position = Vector2(110+i*110,84+(0 if i == 1 else 18))
		star.size = Vector2(100,100)
		p.add_child(star)
		if not motion: continue
		var delay = 0.35+i*0.38
		star.pivot_offset = star.size*0.5
		star.scale = Vector2.ONE*(2.6 if star.lit else 0.4)
		star.modulate.a = 0
		star.rotation = -0.6 if star.lit else 0.0
		var tw = star.create_tween().set_parallel(true)
		tw.tween_property(star,"scale",Vector2.ONE,0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(delay)
		tw.tween_property(star,"rotation",0.0,0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(delay)
		tw.tween_property(star,"modulate:a",1.0,0.12).set_delay(delay)
		if star.lit:
			var at = sheet_origin+star.position+star.size*0.5
			get_tree().create_timer(delay+0.22).timeout.connect(func():
				feedback.play("star_slam%d" % i)
				feedback.buzz(0.4,20)
				fx.burst(at,GOLD,36)
				fx.sparkle(at,10)
				UIKit.punch(p,0.025,0.3))
	# 2. Each row slides in and its number rolls up with little ticks.
	var rows = [["今日營收",earned,"%d","coin"],["服務客人",int(day_stats.get("served",0)),"%d 位",""],["最高連續",int(day_stats.get("best",0)),"%d HITS",""],["完美步驟",int(day_stats.get("perfect",0)),"%d 次",""],["好感度提升",int(day_stats.get("hearts",0)),"%d 次","heart"]]
	var rows_start = 1.35 if motion else 0.0
	var first_row: Control
	for i in range(rows.size()):
		var r = card(p,Rect2(70,222+i*60,500,50))
		if i == 0: first_row = r
		label(r,rows[i][0],Rect2(20,5,240,40),19,INK,HORIZONTAL_ALIGNMENT_LEFT,0,true)
		var v = label(r,rows[i][2] % (0 if motion else rows[i][1]),Rect2(240,3,240,44),22,Color("c47a1e"),HORIZONTAL_ALIGNMENT_RIGHT,0,true)
		if not motion: continue
		var delay = rows_start+i*0.16
		var home = r.position
		r.position = home+Vector2(-60,0)
		r.modulate.a = 0
		var tw = r.create_tween().set_parallel(true)
		tw.tween_property(r,"position",home,0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(delay)
		tw.tween_property(r,"modulate:a",1.0,0.18).set_delay(delay)
		var target = int(rows[i][1])
		var fmt: String = rows[i][2]
		var last = [-1]
		var roll = v.create_tween()
		roll.tween_interval(delay+0.2)
		roll.tween_method(func(x: float):
			var n = int(round(x))
			v.text = fmt % n
			if n != last[0] and n > 0 and (n-last[0] >= maxi(1,target/12) or n == target):
				last[0] = n
				feedback.sound("count_tick",12.0*float(n)/maxf(1,target)),0.0,float(target),clampf(0.25+target*0.01,0.3,0.9)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		roll.tween_callback(func():
			if target > 0:
				UIKit.punch(v,0.25,0.3)
				fx.sparkle(sheet_origin+r.position+Vector2(450,25),5))
	# 3. The verdict stamp thumps onto the sheet.
	var verdicts = [["再接再厲","9fd3ea"],["及格！","7ccfaf"],["很棒的一天！","f8c85e"],["完美的一天！","f36f9f"]]
	var verdict = verdicts[clampi(stars,0,3)]
	var stamp = ResultStamp.new()
	stamp.text = verdict[0]
	stamp.tint = Color(verdict[1])
	stamp.size = Vector2(180,180)
	stamp.position = Vector2(445,40)
	p.add_child(stamp)
	var stamp_time = rows_start+rows.size()*0.16+0.9 if motion else 0.0
	if motion:
		stamp.pivot_offset = stamp.size*0.5
		stamp.scale = Vector2.ONE*3.0
		stamp.rotation = 0.5
		stamp.modulate.a = 0
		var st = stamp.create_tween().set_parallel(true)
		st.tween_property(stamp,"scale",Vector2.ONE,0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(stamp_time)
		st.tween_property(stamp,"rotation",-0.2,0.22).set_delay(stamp_time)
		st.tween_property(stamp,"modulate:a",1.0,0.1).set_delay(stamp_time)
		get_tree().create_timer(stamp_time+0.22).timeout.connect(func():
			feedback.fanfare()
			feedback.buzz(0.8,40)
			UIKit.punch(p,0.05,0.4)
			var at = sheet_origin+stamp.position+stamp.size*0.5
			fx.burst(at,Color(verdict[1]),50)
			if stars >= 2:
				for k in 5: fx.burst(sheet_origin+Vector2(randf_range(40,600),randf_range(-20,80)),GOLD,18)
			if earned > 0: reward_fly_show(sheet_origin+Vector2(320,250),mini(earned/8+3,14)))
	else: stamp.rotation = -0.2
	# 4. A ribbon for a personal best.
	if record:
		var best = HUD.Ribbon.new()
		best.text = "新紀錄！"
		best.font_px = 22
		best.color = Color("f36f9f")
		best.size = Vector2(150,40)
		best.position = Vector2(170,5)
		best.rotation = -0.06
		first_row.add_child(best)
		if motion:
			best.modulate.a = 0
			UIKit.pop_in(best,stamp_time+0.5,0.2)
			get_tree().create_timer(stamp_time+0.6).timeout.connect(func(): feedback.blip(1046.0,0.25,-6); fx.sparkle(sheet_origin+first_row.position+Vector2(245,25),12))
	var a = button(p,"下班採買",Rect2(70,560,240,66),enter_shop,"honey",24)
	var b = button(p,"開始第 %d 天" % int(state.data.day),Rect2(330,560,240,66),show_day_start,"strawberry",22)
	if motion:
		UIKit.pop_in(a,stamp_time+0.4,0.4)
		UIKit.pop_in(b,stamp_time+0.5,0.4)
		b.breathe = true

## Coins shower from the results into the coin pill (purely celebratory).
func reward_fly_show(from: Vector2, count: int) -> void:
	fx.fly("coin",from,coin_pill.position+Vector2(29,29),count,func():
		feedback.sound("coin_land",randf_range(-1,3))
		coin_pill.wiggle = 0.5)

## Round rubber-stamp verdict with a scalloped rim.
class ResultStamp extends Control:
	var text = ""
	var tint = Color.WHITE
	var t = 0.0
	func _ready() -> void: mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		t += delta
		queue_redraw()
	func _draw() -> void:
		var c = size*0.5
		var r = minf(size.x,size.y)*0.44
		var rim = PackedVector2Array()
		for i in range(48):
			var a = TAU*i/48.0
			rim.append(c+Vector2(cos(a),sin(a))*(r+(5.0 if i%2 == 0 else 0.0)))
		draw_colored_polygon(rim,UIKit.COCOA)
		draw_circle(c,r-3,tint)
		draw_arc(c,r-12,0,TAU,64,Color(1,1,1,0.85),3.0,true)
		draw_arc(c,r-19,0,TAU,64,Color(UIKit.COCOA,0.35),2.0,true)
		draw_arc(c,r*0.72,-PI*0.85,-PI*0.55,12,Color(1,1,1,0.5),4.0,true)
		var f = UIKit.bold()
		var px = 30 if text.length() <= 4 else 22
		var w = f.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		var at = c+Vector2(-w*0.5,px*0.35)
		draw_string_outline(f,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,7,UIKit.COCOA)
		draw_string(f,at,text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color.WHITE)
		for k in 3:
			var a = t*0.8+k*TAU/3.0
			var sp = c+Vector2(cos(a),sin(a))*(r+14)
			draw_colored_polygon(UIKit.star_points(sp,6+2*sin(t*4+k),2.5,4),Color(1,0.95,0.7,0.9))

func gain_xp(amount: int, at: Vector2) -> void:
	var before = state.level()
	state.data.xp = int(state.data.xp)+amount
	xp_visual(at,amount,before,int(state.data.xp)-amount)
	refresh()

# ------------------------------------------------------------ achievements
func check_achievements() -> void:
	var fresh = state.check_achievements()
	for a in fresh:
		# The stars were paid already; hold them on the pill until they fly in.
		star_pill.hold += int(a[5])
		achievement_banner.push(a)
	if not fresh.is_empty():
		refresh()
		state.save_game()

## Plays the unlock show with no reward, so it can be seen any time.
func preview_achievement() -> void:
	var sample: Array = ["preview","傳說連擊","達成 20 連續款待","combo",20,12]
	for a in BakeryState.ACHIEVEMENTS:
		if state.data.achievements.has(a[0]): sample = a
	close_sheet()
	achievement_banner.push(sample,true)

func show_achievements() -> void:
	active_tab = "achievements"
	var done = state.data.achievements.size()
	var p = new_sheet("成就","已達成 %d / %d" % [done,BakeryState.ACHIEVEMENTS.size()],780,1000,true)
	button(p,"預覽成就演出",Rect2(36,34,210,46),preview_achievement,"honey",18)
	var scroll = ScrollContainer.new()
	scroll.position = Vector2(24,92)
	scroll.size = Vector2(952,660)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 8
	p.add_child(scroll)
	var pad = MarginContainer.new()
	for side in ["left","top","bottom"]: pad.add_theme_constant_override("margin_"+side,6)
	scroll.add_child(pad)
	var grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",18)
	grid.add_theme_constant_override("v_separation",16)
	pad.add_child(grid)
	for a in BakeryState.ACHIEVEMENTS:
		var unlocked = state.data.achievements.has(a[0])
		var c = card(grid,Rect2(0,0,452,112),Color("f8c85e") if unlocked else Color.TRANSPARENT)
		if not unlocked: c.fill = Color("f6efe4")
		var medal = HUD.BigStar.new()
		medal.lit = unlocked
		medal.position = Vector2(14,14)
		medal.size = Vector2(84,84)
		c.add_child(medal)
		label(c,a[1],Rect2(108,8,250,34),21,INK if unlocked else MUTED,HORIZONTAL_ALIGNMENT_LEFT,0,true)
		label(c,a[2],Rect2(108,40,330,26),15,MUTED)
		var value = mini(state.achievement_value(a[3]),int(a[4]))
		var bar = progress(c,Rect2(110,76,220,16),GOLD if unlocked else PINK)
		bar.value = float(value)/float(a[4])*100.0
		bar.caption = "%d / %d" % [value,int(a[4])]
		chip(c,Rect2(346,70,90,30),"+%d" % int(a[5]),"star")

# ------------------------------------------------------------ plates
func place_clean_badges() -> void:
	var live := {}
	for chair in world.dirty_plates:
		live[chair.index] = chair
		if not clean_badges.has(chair.index):
			var b = HUD.CleanBadge.new()
			b.size = Vector2(52,52)
			var index = chair.index
			b.chosen.connect(func(): world_tap("dirty",index))
			ui.add_child(b)
			ui.move_child(b,scene_rect.get_index()+1)
			UIKit.pop_in(b,0.0,0.3)
			clean_badges[chair.index] = b
	for index in clean_badges.keys():
		var b: Control = clean_badges[index]
		if not live.has(index):
			b.queue_free()
			clean_badges.erase(index)
			continue
		var plate: Node3D = live[index].dirty
		if is_instance_valid(plate): b.position = world_to_ui(plate.global_position+Vector3(0,0.55,0))-b.size*0.5
		b.visible = not modal.visible

# ------------------------------------------------------------ after-hours shop
func enter_shop() -> void:
	close_sheet()
	active_tab = "shop"
	world.set_shop_mode(true,state)
	if is_instance_valid(shop_ui): shop_ui.queue_free()
	shop_ui = Control.new()
	shop_ui.size = Vector2(1600,900)
	shop_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(shop_ui)
	ui.move_child(shop_ui,fx.get_index())
	var title = HUD.Ribbon.new()
	title.text = "下班採買"
	title.font_px = 30
	title.size = Vector2(320,58)
	title.position = Vector2(640,724)
	shop_ui.add_child(title)
	UIKit.pop_in(title,0.0,0.4)
	var go = button(shop_ui,"開始第 %d 天" % int(state.data.day),Rect2(620,800,360,74),show_day_start,"strawberry",26)
	go.breathe = state.data.motion
	shop_badges.clear()
	for kind in BakeryWorld.SHOP_KINDS:
		var badge = HUD.UpgradeBadge.new()
		badge.size = Vector2(150,120)
		badge.title = SHOP_TITLES[kind]
		var k = kind
		badge.chosen.connect(func(): shop_upgrade(k))
		shop_ui.add_child(badge)
		shop_badges[kind] = badge
		if state.data.motion: UIKit.pop_in(badge,0.1+shop_badges.size()*0.06,0.3)
	update_shop_badges()

func exit_shop() -> void:
	if is_instance_valid(shop_ui): shop_ui.queue_free()
	shop_badges.clear()
	if world.shop_mode: world.set_shop_mode(false,state)

func update_shop_badges() -> void:
	for kind in shop_badges:
		var b: HUD.UpgradeBadge = shop_badges[kind]
		b.maxed = int(state.data.minis) >= 3 if kind == "minis" else int(state.data[kind]) >= 5
		b.level = int(state.data[kind])
		b.cost = state.upgrade_cost(kind)
		b.affordable = state.data.coins >= b.cost
	world.update_glow(state)

func place_shop_badges() -> void:
	for kind in shop_badges:
		var target: Node3D = world.shop_targets.get(kind)
		if target == null: continue
		var lift = {"whisk":1.0,"piping":1.0,"decor":1.0,"oven":2.3,"minis":1.7,"expansion":1.2}[kind]
		shop_badges[kind].position = world_to_ui(target.global_position+Vector3(0,lift,0))-shop_badges[kind].size*Vector2(0.5,0.7)
		shop_badges[kind].visible = not modal.visible

func shop_upgrade(kind: String) -> void:
	var cost = state.upgrade_cost(kind)
	var error = state.upgrade(kind)
	var badge: HUD.UpgradeBadge = shop_badges.get(kind)
	if not error.is_empty():
		toast(error)
		feedback.play("error")
		if badge: UIKit.punch(badge,0.08,0.3)
		return
	world.upgrade_fx(kind)
	world.refresh_upgrade_props(state)
	var at = badge.position+badge.size*Vector2(0.5,0.5) if badge else Vector2(800,450)
	fx.fly("coin",coin_pill.position+Vector2(29,29),at,6,func(): pass)
	fx.float_text(at+Vector2(0,-70),"LEVEL UP!",GOLD,46,"","level")
	fx.burst(at,GOLD,50)
	feedback.fanfare()
	feedback.buzz(0.9,60)
	if badge: badge.celebrate()
	refresh()
	update_shop_badges()
	check_achievements()
	state.save_game()

# ------------------------------------------------------------ mini helpers
var mini_claims := {}

## Hands idle mini Yuanyuans the next job: tidy a table first, otherwise
## bake and deliver for a seated guest nobody is already handling.
func dispatch_minis() -> void:
	for m in world.minis:
		if not m.idle(): continue
		if not m.arrived.is_connected(mini_arrived): m.arrived.connect(mini_arrived)
		var picked = false
		for chair in world.dirty_plates:
			if mini_claims.has("plate%d" % chair.index): continue
			mini_claims["plate%d" % chair.index] = m
			m.job = {"kind":"clean","chair":chair.index,"moving":true}
			m.go(chair.approach)
			picked = true
			break
		if picked: continue
		for s in range(state.data.orders.size()):
			if s == pending_slot or s == cooking_slot or mini_claims.has("slot%d" % s): continue
			if int(state.data.guests[s]) < 0 or s >= world.people.size() or not is_instance_valid(world.people[s]): continue
			if not world.people[s].get_meta("seated",false): continue
			var recipe = int(state.data.orders[s])
			if not state.owns(recipe): continue
			mini_claims["slot%d" % s] = m
			m.job = {"kind":"serve","slot":s,"recipe":recipe,"guest":world.people[s],"stage":"to_oven","moving":true}
			m.go(BakeryWorld.STATIONS.display.stand+Vector3(0.9+0.55*world.minis.find(m),0,0.05))
			break

func release_claim(m: MiniHelper) -> void:
	for key in mini_claims.keys():
		if mini_claims[key] == m: mini_claims.erase(key)
	m.job = {}
	m.hold(-1)

func mini_arrived(m: MiniHelper) -> void:
	var job = m.job
	if job.is_empty(): return
	match job.kind:
		"clean":
			if job.get("stage","") == "wiping":
				if world.clean_plate(int(job.chair)):
					gain_xp(3,world_to_ui(world.chairs[int(job.chair)].home+Vector3(0,1.2,0)))
				release_claim(m)
			else:
				job.stage = "wiping"
				m.play("bake")
				m.busy_timer = 1.2
		"serve":
			match job.stage:
				"to_oven":
					job.stage = "baking"
					m.play("bake")
					world.fx.sparkle(m.position+Vector3(0,0.8,0),6)
					m.busy_timer = 3.2
				"baking":
					var r = int(job.recipe)
					if int(state.data.stock[r]) <= 0 and not state.craft(r,0).is_empty():
						release_claim(m)
						return
					state.data.stock[r] -= 1
					m.hold(r)
					job.stage = "to_guest"
					job.moving = true
					m.go(world.service_point(int(job.slot)))
				"to_guest":
					var slot = int(job.slot)
					var guest = job.guest
					if slot < world.people.size() and world.people[slot] == guest and is_instance_valid(guest) and guest.get_meta("seated",false):
						var before = int(state.data.coins)
						var dish = int(state.data.orders[slot])
						state.data.stock[dish] += 1
						var result = state.serve(slot)
						if not result.is_empty():
							guest.set_meta("served",dish)
							var from = world_to_ui(guest.global_position+Vector3(0,1.2,0))
							fx.burst(from,GOLD,18)
							reward_fly(coin_pill,"coin",from,int(state.data.coins)-before)
							world.fx.hearts(guest.global_position+Vector3(0,1.4,0),2)
							if day_running:
								day_stats.earned = int(day_stats.get("earned",0))+int(state.data.coins)-before
								day_stats.served = int(day_stats.get("served",0))+1
								goal_bar.earned = day_stats.earned
							world.release_guest(slot)
							refresh()
					else:
						state.data.stock[int(job.recipe)] += 1
					release_claim(m)

## Sometimes a happy guest stays at the table and orders something else
## once they have finished. Returns true when they stay.
var allow_reorder = true
var queued_orders: Array = []

## After a delivery or a bake, start on the next order the player tapped.
func next_queued() -> void:
	while not queued_orders.is_empty():
		var s = int(queued_orders.pop_front())
		if s < world.people.size() and is_instance_valid(world.people[s]) and world.people[s].get_meta("seated",false):
			request_order(s)
			return

func stay_for_more(slot: int, guest: Node3D, guest_kind: int, dish: int, at: Vector2) -> bool:
	if not allow_reorder or not day_running or not guest is GuestActor or guest_kind < 0 or randf() > 0.35: return false
	if day_length-day_time < 25.0: return false
	var replacement = int(state.data.guests[slot])
	if replacement >= 0:
		var rid = str(state.catalog.characters[replacement].id)
		state.data.visits[rid] = maxi(0,int(state.data.visits.get(rid,1))-1)
	state.data.guests[slot] = guest_kind
	state.data.orders[slot] = state.random_order()
	state.data.patience[slot] = 100.0
	guest.remove_meta("served")
	guest.start_eating(dish,true)
	fx.float_text(at+Vector2(0,-90),"吃完還想再點！",Color("ffb3c6"),28,"","reorder")
	return true
