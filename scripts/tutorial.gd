class_name Tutorial
extends Control
## The first-day walkthrough (about a minute): 圓圓 talks the player through
## opening, taking an order, baking, getting paid, today's goals and the shop.
## A spotlight cuts a glowing window over the one thing to tap; everything
## else waits under a soft dim. Steps advance on what actually happens in the
## game, so it can never get stuck ahead of or behind the player.

signal finished

var main: Node
var steps: Array = []
var at = -1
var t = 0.0
var step_t = 0.0
var dim_rect: ColorRect
var dim_mat: ShaderMaterial
var card: Control
var say: Label
var name_tag: HUD.Ribbon
var hint: Label
var typing = 0.0
var full = 0
var hole = Rect2()
var hole_shown = Rect2()
var dim_amount = 0.0
var served_start = 0

func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size = Vector2(1600,900)
	z_index = 90
	mouse_filter = Control.MOUSE_FILTER_STOP

func start(owner_main: Node) -> void:
	main = owner_main
	dim_rect = ColorRect.new()
	dim_rect.position = Vector2(-600,-400)
	dim_rect.size = Vector2(2800,1700)
	dim_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim_mat = ShaderMaterial.new()
	dim_mat.shader = preload("res://shaders/tutorial_dim.gdshader")
	dim_mat.set_shader_parameter("size",dim_rect.size)
	dim_rect.material = dim_mat
	add_child(dim_rect)
	card = HUD.PaperPanel.new()
	card.size = Vector2(760,150)
	card.radius = 28
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	name_tag = HUD.Ribbon.new()
	name_tag.text = "圓圓"
	name_tag.font_px = 22
	name_tag.color = Color("f590a0")
	name_tag.size = Vector2(150,44)
	name_tag.position = Vector2(26,-24)
	card.add_child(name_tag)
	say = UIKit.label(card,"",Rect2(40,34,680,80),24,UIKit.TEXT,HORIZONTAL_ALIGNMENT_LEFT,0,UIKit.COCOA,true)
	say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	say.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	hint = UIKit.label(card,"點一下繼續 ▸",Rect2(520,108,220,30),16,UIKit.TEXT_MUTED,HORIZONTAL_ALIGNMENT_RIGHT,0,UIKit.COCOA,true)
	served_start = int(main.state.data.served)
	var m = main
	steps = [
		{"text":"嗨！我是圓圓 ♡\n歡迎來到我的甜點店，今天就是開幕日！","tap":true},
		{"text":"按下「開始第 1 天」，開始今天的營業吧。","enter":func(): m.show_day_start(),
			"target":func(): return rect_of(m.day_start_button),"until":func(): return m.day_running},
		{"text":"點客人頭上的泡泡，接下他的訂單。","target":func(): return bubble_of(locked_pin()),"round":true,
			"wait":func(): return locked_pin() != null,
			"until":func(): return m.pending_slot >= 0 or m.minigame.visible or int(m.state.data.served) > served_start},
		{"text":"圓圓會走到工作台準備……","dim":false,"until":func(): return m.minigame.visible or int(m.state.data.served) > served_start},
		{"text":"照著提示點擊，時機抓得準就是 PERFECT！","dim":false,"card":"top","until":func(): return not m.minigame.visible},
		{"text":"做好了！圓圓會親手送過去。","dim":false,"until":func(): return int(m.state.data.served) > served_start},
		{"text":"客人付錢囉！賺到的金幣都存在這裡。","tap":true,"target":func(): return rect_of(m.coin_pill,8.0)},
		{"text":"這是小店的目標。跟著做，小店就會一點一點長大。","tap":true,"target":func(): return rect_of(m.quest_tracker,8.0)},
		{"text":"金幣可以在商店買新的甜點，讓菜單越來越豐富。","tap":true,"target":func(): return rect_of(m.store_button,10.0)},
		{"text":"接下來就交給你了！\n我們一起把這裡變成小鎮最幸福的甜點店吧 ♡","tap":true},
	]
	next_step()

func rect_of(c: Control, pad: float = 12.0) -> Rect2:
	if not is_instance_valid(c) or not c.is_visible_in_tree(): return Rect2()
	var xf = get_global_transform().affine_inverse()*c.get_global_transform()
	return Rect2(xf.origin,c.size*xf.get_scale()).grow(pad)

## The order bubble itself (a circle), not its larger hit box.
func bubble_of(c: Control) -> Rect2:
	if not is_instance_valid(c) or not c.is_visible_in_tree() or not c.has_method("bubble_rect"): return Rect2()
	var xf = get_global_transform().affine_inverse()*c.get_global_transform()
	var b: Rect2 = c.bubble_rect()
	return Rect2(xf*b.position,b.size*xf.get_scale())

## The bubble the tutorial points at: the first one to appear, kept for the
## whole step even if a guest in an earlier seat sits down afterwards.
var pin_lock: Control

func locked_pin() -> Control:
	if is_instance_valid(pin_lock) and pin_lock.is_visible_in_tree(): return pin_lock
	pin_lock = first_pin()
	return pin_lock

func first_pin() -> Control:
	for p in main.pins:
		if is_instance_valid(p) and p.visible: return p
	return null

func next_step() -> void:
	at += 1
	step_t = 0.0
	if at >= steps.size():
		finish()
		return
	var s: Dictionary = steps[at]
	if s.has("enter"): s.enter.call()
	say.text = s.text
	full = say.get_total_character_count()
	typing = 0.0
	say.visible_characters = 0
	hint.visible = false
	main.feedback.sound("paper",0.0,-6.0)
	if main.state.data.motion: UIKit.pop_in(card,0.0,0.85)

func finish() -> void:
	var tw = create_tween()
	tw.tween_property(self,"modulate:a",0.0,0.3)
	tw.tween_callback(func():
		finished.emit()
		queue_free())

## Clicks reach the game only inside the spotlight (or anywhere on steps
## that just watch the game).
func _has_point(point: Vector2) -> bool:
	if at < 0 or at >= steps.size(): return false
	var s: Dictionary = steps[at]
	if s.has("wait") and not s.get("waited",false): return false
	if s.get("tap",false): return true
	if not s.get("dim",true): return false
	return not hole.has_point(point)

func _gui_input(e: InputEvent) -> void:
	var tap = (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed)
	if not tap: return
	accept_event()
	if at < 0 or at >= steps.size() or not steps[at].get("tap",false): return
	if say.visible_characters < full:
		say.visible_characters = full
		typing = full
	elif step_t > 0.35:
		main.feedback.play("paper")
		next_step()

func _process(delta: float) -> void:
	t += delta
	step_t += delta
	if at < 0 or at >= steps.size(): return
	var s: Dictionary = steps[at]
	# A step can wait silently (no card, no dim) until its moment comes, e.g.
	# the first guest sitting down and showing an order bubble.
	if s.has("wait") and not s.get("waited",false):
		if not s.wait.call():
			card.visible = false
			dim_amount = 0.0
			dim_mat.set_shader_parameter("dim",0.0)
			dim_mat.set_shader_parameter("glow",0.0)
			hole = Rect2()
			hole_shown = Rect2()
			step_t = 0.0
			return
		s.waited = true
		card.visible = true
		say.visible_characters = 0
		typing = 0.0
		main.feedback.sound("paper",0.0,-6.0)
		if main.state.data.motion: UIKit.pop_in(card,0.0,0.85)
	if say.visible_characters < full:
		typing += delta*34.0
		say.visible_characters = mini(full,int(typing))
	hint.visible = s.get("tap",false) and say.visible_characters >= full
	if s.has("until") and step_t > 0.4 and s.until.call(): next_step(); return
	hole = s.target.call() if s.has("target") else Rect2()
	if hole_shown.size == Vector2.ZERO: hole_shown = hole
	var k = 1.0-exp(-delta*10.0)
	hole_shown = Rect2(hole_shown.position.lerp(hole.position,k),hole_shown.size.lerp(hole.size,k))
	var want_dim = 0.55 if s.get("dim",true) else 0.0
	dim_amount = move_toward(dim_amount,want_dim,delta*2.5)
	dim_mat.set_shader_parameter("dim",dim_amount)
	dim_mat.set_shader_parameter("glow",1.0 if hole.size.x > 0 else 0.0)
	# A round target (the order bubble) gets a circular window of its size.
	dim_mat.set_shader_parameter("radius",minf(hole_shown.size.x,hole_shown.size.y)*0.5 if s.get("round",false) else 24.0)
	dim_mat.set_shader_parameter("hole",Vector4(hole_shown.position.x+600,hole_shown.position.y+400,hole_shown.size.x if hole.size.x > 0 else 0.0,hole_shown.size.y))
	# Keep the speech card away from what it points at.
	var top = s.get("card","") == "top" or (hole.size.x > 0 and hole.get_center().y > 520)
	card.position = card.position.lerp(Vector2(420,60 if top else 690),1.0-exp(-delta*12.0)) if step_t > 0.05 else Vector2(420,60 if top else 690)
	queue_redraw()

func _draw() -> void:
	# Only the lit window marks the target: no tap ring or "點這裡" tag.
	if hole.size.x <= 0 or true: return
	# A tap ring pulsing on the spot, and a little "點這裡" tag.
	# Like a fingertip: lower right of the target, clear of its label.
	var c = hole_shown.position+hole_shown.size*Vector2(0.78,0.72)
	for i in range(2):
		var k = fposmod(t*1.1+i*0.5,1.0)
		draw_arc(c,24+k*46,0,TAU,48,Color(1,0.95,0.8,(1.0-k)*0.9),4.0,true)
	UIKit.inked_circle(self,c,13+2*sin(t*6.0),Color(1,0.98,0.92,0.95),3.0)
	var tag = "點這裡"
	var f = UIKit.bold()
	var w = f.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+28
	var above = hole_shown.position.y > 120
	var p = Vector2(c.x-w*0.5,(hole_shown.position.y-48 if above else hole_shown.end.y+12)+sin(t*4.0)*4.0)
	draw_style_box(UIKit.box(Color("f590a0"),18,UIKit.COCOA,3),Rect2(p,Vector2(w,36)))
	draw_string(f,p+Vector2(14,25),tag,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color.WHITE)
