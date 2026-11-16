class_name MiniGame
extends Control
## Hands-on baking. Each recipe chains short tool steps:
##   whisk  – tap fast to whip the batter before the timer runs out
##   oven   – tap when the needle crosses the golden zone
##   piping – hold to squeeze cream, release inside the target band
## Better tools make each step more forgiving. Emits `finished` with the
## summed quality (0–9) and the number of perfect steps.
signal finished(quality: int, perfects: int)
signal step_result(perfect: bool)

var steps: Array = []
var step = 0
var tools = {"whisk":0,"oven":0,"piping":0}
var feedback: BakeryFeedback
var t = 0.0
var st = 0.0
var taps = 0
var need = 8
var fill = 0.0
var holding = false
var needle = 0.0
var verdict = ""
var verdict_t = 0.0
var verdict_good = false
var quality = 0
var perfects = 0
var done = false
var recipe_color = Color("f8c85e")
var intro = 0.0
## A step only listens after its short "ready" beat and once any finger still
## down from the previous step has lifted, so fast whisking never spills over.
var armed = false
var splash: Array = []
var shake = 0.0

const NAMES = {"whisk":"打蛋器","oven":"烤箱","piping":"擠花袋","pour":"倒入"}
const HINTS = {"whisk":"連點攪拌！","oven":"金色區域點一下！","piping":"按住擠花，到金色放開！","pour":"按住倒入，到金色放開！"}

func start(recipe_steps: Array, tool_levels: Dictionary, color: Color) -> void:
	steps = recipe_steps
	tools = tool_levels
	recipe_color = color
	step = 0
	quality = 0
	perfects = 0
	done = false
	begin_step()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP

func begin_step() -> void:
	st = 0.0
	taps = 0
	fill = 0.0
	holding = false
	needle = 0.0
	intro = 1.0
	armed = false
	need = maxi(4,9-int(tools.get("whisk",0)))

func current() -> String:
	return steps[step] if step < steps.size() else ""

func zone_half() -> float:
	return 0.07+0.018*int(tools.get("oven",0))

func band() -> Vector2:
	var w = 0.11+0.025*int(tools.get("piping",0))
	return Vector2(0.72-w*0.5,0.72+w*0.5)

func _gui_input(event: InputEvent) -> void:
	var press = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if not press: return
	accept_event()
	if done or intro > 0.0:
		return
	if not event.pressed:
		if not armed:
			armed = true
			return
	elif not armed:
		if current() == "whisk": armed = true
		else: return
	match current():
		"whisk":
			if event.pressed:
				taps += 1
				shake = 1.0
				for i in range(3): splash.append({"p":Vector2(size.x*0.5,size.y*0.52),"v":Vector2(randf_range(-160,160),randf_range(-220,-90)),"life":0.5})
				if feedback:
					feedback.sound("whisk",taps*0.8)
					feedback.blip(feedback.pentatonic(taps,523.25),0.08,-14)
					feedback.buzz(0.35,10)
				if taps >= need: grade(4 if st < 1.3 else (3 if st < 1.8 else (2 if st < 2.4 else 1)))
		"oven":
			if event.pressed:
				if feedback: feedback.sound("oven_stop")
				var a = absf(needle_angle_norm()-0.5)/zone_half()
				grade(4 if a < 1.0 else (3 if a < 1.7 else (2 if a < 2.6 else (1 if a < 3.8 else 0))))
		"piping","pour":
			if event.pressed:
				holding = true
				if feedback: feedback.sound("pour")
			elif holding:
				holding = false
				var b = band()
				var off = absf(fill-(b.x+b.y)*0.5)/((b.y-b.x)*0.5)
				grade(4 if off < 1.0 else (3 if off < 1.6 else (2 if off < 2.4 else (1 if off < 3.4 else 0))))

func needle_angle_norm() -> float:
	# 0..1 sweep where 0.5 is straight up.
	return 0.5+0.5*sin(needle)

const GRADES = ["MISS","OK","GOOD","GREAT","PERFECT!"]
const GRADE_COLORS = [Color("c9b8a8"),Color("9fd3ea"),Color("7ccfaf"),Color("f590a0"),Color("f8c85e")]
var verdict_grade = 0

## Kept for callers that only know perfect / good.
func resolve(perfect: bool, good: bool) -> void:
	grade(4 if perfect else (2 if good else 0))

func grade(g: int) -> void:
	var perfect = g == 4
	quality += [0,1,1,2,3][g]
	if perfect: perfects += 1
	verdict = GRADES[g]
	verdict_grade = g
	if g >= 3 and is_instance_valid(get_parent()):
		var accent = Color.from_hsv(randf(),0.78,1.0)
		var shine = PopText.spawn(get_parent(),global_position+size*0.5,verdict,58 if g == 4 else 48,"gold" if g == 4 else "pink",null,0.0,1.1)
		shine.rainbow = true
		shine.glow_color = accent
	verdict_good = g >= 3
	verdict_t = 1.0
	UIKit.punch(self,0.03+0.012*g,0.3)
	step_result.emit(perfect)
	if feedback:
		if g == 4: feedback.play("perfect")
		elif g == 3: feedback.play("grade_great")
		elif g >= 1: feedback.play("grade_good")
		else: feedback.play("grade_miss")
	step += 1
	if step >= steps.size():
		done = true
		await get_tree().create_timer(0.55).timeout
		visible = false
		finished.emit(mini(9,quality),perfects)
	else:
		await get_tree().create_timer(0.45).timeout
		begin_step()

func _process(delta: float) -> void:
	if not visible: return
	t += delta
	intro = maxf(0,intro-delta*1.15)
	if intro <= 0.0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): armed = true
	verdict_t = maxf(0,verdict_t-delta*1.4)
	shake = maxf(0,shake-delta*6)
	for s in splash:
		s.p += s.v*delta
		s.v.y += 600*delta
		s.life -= delta
	splash = splash.filter(func(s): return s.life > 0)
	if not done and intro <= 0.0:
		st += delta
		match current():
			"whisk":
				if st > 3.4: grade(1 if taps >= need-2 else 0)
			"oven":
				needle += delta*(3.4-0.15*int(tools.get("oven",0)))
			"piping","pour":
				if holding:
					fill = minf(1.05,fill+delta*(0.55-0.04*int(tools.get("piping",0))))
					if feedback and int(t*20)%3 == 0: feedback.buzz(0.2,6)
				if fill >= 1.05 and holding:
					holding = false
					grade(0)
	queue_redraw()

func _draw() -> void:
	var r = Rect2(Vector2.ZERO,size)
	UIKit.paper(self,r,28,UIKit.CREAM,3.0,true,1.0)
	var f = UIKit.bold()
	# Step chips along the top.
	var chip_w = 110.0
	var x0 = (size.x-steps.size()*chip_w-(steps.size()-1)*10)*0.5
	for i in range(steps.size()):
		var cr = Rect2(Vector2(x0+i*(chip_w+10),-18),Vector2(chip_w,34))
		var active = i == step
		var finished_step = i < step
		var face = Color("f8c85e") if active else (Color("7ccfaf") if finished_step else Color("eadcc3"))
		draw_style_box(UIKit.box(UIKit.COCOA,17+3),cr.grow(3))
		draw_style_box(UIKit.box(face,17),cr)
		var label = NAMES[steps[i]]
		var ls = f.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,16)
		draw_string(f,cr.position+Vector2((cr.size.x-ls.x)*0.5,23),label,HORIZONTAL_ALIGNMENT_LEFT,-1,16,UIKit.TEXT if not finished_step else UIKit.WHITE)
	var c = Vector2(size.x*0.5,size.y*0.56)
	var jiggle = Vector2(sin(t*60)*4*shake,0)
	match current():
		"whisk":
			# Bowl with batter that froths up as you tap.
			var k = clampf(float(taps)/need,0,1)
			var bowl = c+jiggle+Vector2(0,10)
			draw_circle(bowl+Vector2(0,6),70,Color(0,0,0,0.12))
			UIKit.inked_circle(self,bowl,64,Color("cfe8f3"),3)
			draw_circle(bowl,52,Color("fff3d6").lerp(recipe_color,0.35))
			for i in range(5):
				var a = t*(3.0+taps*0.6)+i*TAU/5
				var swirl = bowl+Vector2(cos(a),sin(a)*0.5)*(14+i*7)*(0.6+k*0.4)
				draw_circle(swirl,5+k*6,Color(1,1,1,0.7))
			# Whisk.
			var wa = sin(t*(10+taps*2))*0.5
			var tip = bowl+Vector2(sin(wa)*30,-10)
			draw_line(tip,tip+Vector2(40,-90),UIKit.COCOA,7,true)
			draw_line(tip,tip+Vector2(40,-90),Color("c9a27a"),4,true)
			draw_arc(tip,18,0,TAU,20,Color("e8edf0"),3,true)
			for s in splash: draw_circle(s.p,5*s.life*2,Color(1,0.98,0.9,s.life*2))
			meter(Rect2(30,size.y-46,size.x-60,16),k,Color("f590a0"),1.0-clampf(st/3.4,0,1))
		"oven":
			var radius = 78.0
			var oc = c+Vector2(0,24)
			draw_arc(oc,radius,-PI,0,64,UIKit.COCOA,22,true)
			draw_arc(oc,radius,-PI,0,64,Color("f6e7cb"),16,true)
			var zh = zone_half()
			var z0 = -PI*(0.5+zh)
			var z1 = -PI*(0.5-zh)
			draw_arc(oc,radius,z0,z1,20,Color(1,0.86,0.4,0.4+0.3*sin(t*8)),26,true)
			draw_arc(oc,radius,z0,z1,20,Color("f8c85e"),16,true)
			var a = -PI+PI*needle_angle_norm()
			var dir = Vector2(cos(a),sin(a))
			draw_line(oc,oc+dir*(radius+8),UIKit.COCOA,7,true)
			draw_line(oc,oc+dir*(radius+8),Color("f590a0"),3.5,true)
			UIKit.inked_circle(self,oc,10,Color("f590a0"),3)
			# Oven glow.
			draw_circle(oc+Vector2(0,-24),30,Color(1,0.6,0.3,0.15+0.1*sin(t*5)))
		"pour":
			var cup = Rect2(c+Vector2(-50,-36),Vector2(100,112))
			draw_style_box(UIKit.box(UIKit.COCOA,18),cup.grow(3))
			draw_style_box(UIKit.box(Color("eef7fa"),16),cup)
			var level_y = cup.end.y-cup.size.y*minf(fill,1.0)
			if fill > 0.01: draw_style_box(UIKit.box(recipe_color,14),Rect2(Vector2(cup.position.x+4,level_y),Vector2(cup.size.x-8,cup.end.y-level_y-4)))
			if holding: draw_line(c+Vector2(0,-110),Vector2(c.x,level_y),recipe_color.darkened(0.1),10,true)
			var m2 = Rect2(size.x-70,40,26,size.y-90)
			draw_style_box(UIKit.box(UIKit.COCOA,13+3),m2.grow(3))
			draw_style_box(UIKit.box(Color("eadcc3"),13),m2)
			var b2 = band()
			draw_rect(Rect2(m2.position.x,m2.end.y-m2.size.y*b2.y,m2.size.x,m2.size.y*(b2.y-b2.x)),Color("f8c85e"))
			var fy2 = m2.end.y-m2.size.y*minf(fill,1.0)
			draw_style_box(UIKit.box(Color("f590a0"),10),Rect2(m2.position.x+3,fy2,m2.size.x-6,m2.end.y-fy2-3))
		"piping":
			var cake = c+Vector2(0,30)
			draw_circle(cake+Vector2(0,8),70,Color(0,0,0,0.1))
			UIKit.inked_circle(self,cake,66,recipe_color.lightened(0.2),3)
			draw_circle(cake,50,Color("fff6e2"))
			# Cream spiral grows with the fill.
			var pts = PackedVector2Array()
			var turns = fill*3.2
			for i in range(int(turns*24)+1):
				var aa = i/24.0*TAU
				var rr = 44.0*(1.0-float(i)/(3.4*24))
				pts.append(cake+Vector2(cos(aa),sin(aa)*0.6)*rr+Vector2(0,-i*0.12))
			if pts.size() > 1:
				draw_polyline(pts,UIKit.COCOA,13,true)
				draw_polyline(pts,Color("fffaf0"),9,true)
			# Vertical squeeze meter with the target band.
			var m = Rect2(size.x-70,40,26,size.y-90)
			draw_style_box(UIKit.box(UIKit.COCOA,13+3),m.grow(3))
			draw_style_box(UIKit.box(Color("eadcc3"),13),m)
			var b = band()
			var by0 = m.end.y-m.size.y*b.y
			var by1 = m.end.y-m.size.y*b.x
			draw_rect(Rect2(m.position.x,by0,m.size.x,by1-by0),Color("f8c85e"))
			var fy = m.end.y-m.size.y*minf(fill,1.0)
			draw_style_box(UIKit.box(Color("f590a0"),10),Rect2(m.position.x+3,fy,m.size.x-6,m.end.y-fy-3))
	var hint = HINTS.get(current(),"")
	if not hint.is_empty():
		var hs = f.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,20)
		var hp = Vector2((size.x-hs.x)*0.5,48)
		draw_string_outline(f,hp,hint,HORIZONTAL_ALIGNMENT_LEFT,-1,20,6,UIKit.CREAM)
		draw_string(f,hp,hint,HORIZONTAL_ALIGNMENT_LEFT,-1,20,UIKit.TEXT)
	if verdict_t > 0 and verdict_grade < 3:
		var k = 1.0-verdict_t
		var fs = [28,30,34,40,46][verdict_grade]
		var col = GRADE_COLORS[verdict_grade]
		col.a = minf(1.0,verdict_t*2.5)
		var vs = f.get_string_size(verdict,HORIZONTAL_ALIGNMENT_LEFT,-1,fs)
		var sc = 1.0+0.8*maxf(0,1.0-k*6.0)
		draw_set_transform(Vector2(size.x*0.5,size.y*0.45-k*30),-0.08,Vector2.ONE*sc)
		draw_string_outline(f,Vector2(-vs.x*0.5,fs*0.35),verdict,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,12,Color(UIKit.COCOA,col.a))
		draw_string(f,Vector2(-vs.x*0.5,fs*0.35),verdict,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,col)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

	if intro > 0.0 and not done:
		var c2 = Vector2(size.x*0.5,size.y*0.56)
		draw_circle(c2,58,Color(1,0.98,0.94,0.85))
		draw_arc(c2,52,-PI/2,-PI/2+TAU*intro,40,Color("f8c85e"),8,true)
		var rd = "準備…"
		var rs = f.get_string_size(rd,HORIZONTAL_ALIGNMENT_LEFT,-1,26)
		draw_string_outline(f,c2+Vector2(-rs.x*0.5,10),rd,HORIZONTAL_ALIGNMENT_LEFT,-1,26,8,UIKit.CREAM)
		draw_string(f,c2+Vector2(-rs.x*0.5,10),rd,HORIZONTAL_ALIGNMENT_LEFT,-1,26,UIKit.TEXT)

func meter(rect: Rect2, k: float, color: Color, time_left: float) -> void:
	draw_style_box(UIKit.box(UIKit.COCOA,rect.size.y*0.5+3),rect.grow(3))
	draw_style_box(UIKit.box(Color("eadcc3"),rect.size.y*0.5),rect)
	if k > 0: draw_style_box(UIKit.box(color,rect.size.y*0.5),Rect2(rect.position,Vector2(maxf(rect.size.y,rect.size.x*k),rect.size.y)))
	draw_rect(Rect2(rect.position+Vector2(0,rect.size.y+5),Vector2(rect.size.x*time_left,4)),Color(UIKit.COCOA,0.5))
