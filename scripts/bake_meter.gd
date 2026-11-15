class_name BakingRhythm
extends Control
## Mixing dial: a whisk sweeps across a candy gauge; tapping in the honey zone
## is PERFECT. Feedback pops with text, rings and a squash of the whole card.
signal mixed(perfect: bool)
var phase = 0.0
var hits = 0
var pulse = 0.0
var verdict = ""
var verdict_t = 0.0
var verdict_perfect = false
var t = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	pivot_offset = size*0.5

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var perfect = absf(sin(phase)) < 0.22
		pulse = 1.0
		verdict_perfect = perfect
		verdict = "PERFECT!" if perfect else "GOOD"
		verdict_t = 1.0
		if perfect: hits += 1
		UIKit.punch(self,0.06 if perfect else 0.03,0.3)
		mixed.emit(perfect)
		accept_event()

func _process(delta: float) -> void:
	t += delta
	phase += delta*3.2
	pulse = maxf(0,pulse-delta*3)
	verdict_t = maxf(0,verdict_t-delta*1.4)
	queue_redraw()

func _draw() -> void:
	var rect = Rect2(Vector2.ZERO,size)
	UIKit.paper(self,rect,26,UIKit.CREAM,3.0,true,1.0)
	var c = Vector2(size.x*0.5,size.y*0.66)
	var radius = minf(size.x*0.33,size.y*0.52)
	# Gauge band: inked outer, pastel segments, honey sweet spot.
	draw_arc(c,radius,-PI,0,64,UIKit.COCOA,22,true)
	var segments = [Color("f7b2bd"),Color("fde3a8"),Color("bfe6d3")]
	for i in range(6):
		var a0 = -PI+PI*i/6.0
		draw_arc(c,radius,a0+0.02,a0+PI/6.0-0.02,12,segments[i%3] if i not in [2,3] else Color("f6e7cb"),16,true)
	var zone_glow = 0.6+0.4*sin(t*6.0)
	draw_arc(c,radius,-PI*0.57,-PI*0.43,14,Color(1,0.86,0.4,0.35*zone_glow),26,true)
	draw_arc(c,radius,-PI*0.57,-PI*0.43,14,Color("f8c85e"),16,true)
	draw_arc(c,radius+6,-PI*0.565,-PI*0.435,10,Color(1,1,1,0.6),2,true)
	for i in range(2):
		var sa = -PI*0.5+(i*2-1)*0.18
		var sp = c+Vector2(cos(sa),sin(sa))*(radius+20)
		draw_colored_polygon(UIKit.star_points(sp,6.0*zone_glow,2.0,4,t),Color(1,0.85,0.4,zone_glow))
	# Whisk needle.
	var a = -PI*.5+sin(phase)*PI*.47
	var dir = Vector2(cos(a),sin(a))
	var tip = c+dir*(radius+4)
	draw_line(c,tip-dir*14,UIKit.COCOA,7,true)
	draw_line(c,tip-dir*14,Color("c9a27a"),3.5,true)
	draw_set_transform(tip-dir*7,a+PI/2,Vector2.ONE)
	draw_circle(Vector2.ZERO,10,UIKit.COCOA)
	for k in [-5.0,0.0,5.0]: draw_line(Vector2(k*0.8,-8),Vector2(k*0.8,8),Color("e8edf0"),1.6,true)
	draw_arc(Vector2.ZERO,8,0,TAU,20,Color("e8edf0"),2.0,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	UIKit.inked_circle(self,c,9,Color("f590a0"),3)
	draw_circle(c+Vector2(-2,-3),3,Color(1,1,1,0.6))
	if pulse > 0: draw_arc(c,radius+16+pulse*14,-PI,0,40,Color(1,.8,.45,pulse),3,true)
	var f = UIKit.bold()
	var hint = "抓準金色區域，輕點攪拌"
	var hs = f.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,15)
	draw_string(f,Vector2((size.x-hs.x)*0.5,size.y-16),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,15,UIKit.TEXT_MUTED)
	for i in range(mini(hits,5)):
		var hp = Vector2(size.x-30-i*18,26)
		UIKit.inked_polygon(self,UIKit.star_points(hp,8,3.6),Color("f8c85e"),2.0)
	if verdict_t > 0:
		var k = clampf(1.0-verdict_t,0,1)
		var scale_k = 1.0+0.6*(1.0-minf(1.0,k*5.0))
		var col = Color("f8c85e") if verdict_perfect else Color("bfe6d3")
		var fs = 30 if verdict_perfect else 22
		col.a = minf(1.0,verdict_t*2.0)
		var size_v = f.get_string_size(verdict,HORIZONTAL_ALIGNMENT_LEFT,-1,fs)
		draw_set_transform(c+Vector2(0,-radius-18-k*16),-0.06,Vector2.ONE*scale_k)
		draw_string_outline(f,Vector2(-size_v.x*0.5,fs*0.35),verdict,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,8,Color(UIKit.COCOA,col.a))
		draw_string(f,Vector2(-size_v.x*0.5,fs*0.35),verdict,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,col)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
