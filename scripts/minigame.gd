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
var ripples: Array = []
var word: PopText
var resolving = false
var art := {}
const ART = ["bowl_back","bowl_front","whisk","dial","cake","piping_bag","cup_back","cup_front","jug"]

## The paper card and its stage light never change while a recipe is made,
## so they live on a child drawn once per recipe instead of every frame
## (the stitched border alone is a hundred and more dashes).
var card: Control
## Tutorial mode: whisking has no clock, and the oven needle / the filling
## stop right on the perfect spot until the player acts, with a big prompt.
var guided = false
## The dish being made (catalog entry): picks the topping, vessel and liquid.
var dish: Dictionary = {}
var guide_text = ""

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	card = Control.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.show_behind_parent = true
	card.draw.connect(draw_card)
	add_child(card)
	resized.connect(func(): card.size = size; card.queue_redraw())
	for name in ART: art[name] = load("res://assets/bake/%s.svg" % name)

const NAMES = {"whisk":"打蛋器","oven":"烤箱","piping":"擠花袋","pour":"倒入"}
const HINTS = {"whisk":"連點攪拌！","oven":"金色區域點一下！","piping":"按住擠花，到金色放開！","pour":"按住倒入，到金色放開！"}

func start(recipe_steps: Array, tool_levels: Dictionary, color: Color) -> void:
	steps = recipe_steps
	tools = tool_levels
	recipe_color = color
	if is_instance_valid(card): card.queue_redraw()
	step = 0
	quality = 0
	perfects = 0
	done = false
	resolving = false
	begin_step()
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP

func begin_step() -> void:
	st = 0.0
	taps = 0
	fill = 0.0
	holding = false
	needle = 0.0
	splash.clear()
	ripples.clear()
	intro = 1.0
	armed = false
	need = maxi(3,6-int(tools.get("whisk",0)))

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
	if done or resolving or intro > 0.0:
		return
	if not event.pressed:
		if not armed:
			armed = true
			return
	elif not armed:
		# Only a hold (piping/pouring) has to wait for the previous finger to
		# lift; a tap on the whisk or the oven always counts.
		if current() in ["whisk","oven"]: armed = true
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
				if taps >= need: grade(4 if (guided or st < 1.8) else (3 if st < 2.5 else (2 if st < 3.4 else 1)))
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
## Each grade keeps the game's flat ink lettering in its own colour and size;
## the better the grade, the bigger the word.
const GRADE_LOOK = [
	{"palette":"grey","size":44,"style":"candy"},
	{"palette":"exp","size":48,"style":"candy"},
	{"palette":"mint","size":54,"style":"candy"},
	{"palette":"pink","size":64,"style":"candy"},
	{"palette":"gold","size":84,"style":"prism"},
]
const GRADE_COLORS = [Color("b9aa9b"),Color("58bdff"),Color("58dba6"),Color("ff729f"),Color("ffc23e")]
var verdict_grade = 0

## Kept for callers that only know perfect / good.
func resolve(perfect: bool, good: bool) -> void:
	grade(4 if perfect else (2 if good else 0))

func grade(g: int) -> void:
	FrameMeter.note("製作評分")
	if resolving or done: return
	resolving = true
	var perfect = g == 4
	quality += [0,1,1,2,3][g]
	if perfect: perfects += 1
	verdict = GRADES[g]
	verdict_grade = g
	verdict_good = g >= 3
	verdict_t = 1.0
	show_verdict(g)
	UIKit.punch(self,0.03+0.012*g,0.3)
	step_result.emit(perfect)
	if feedback:
		if g == 4: feedback.play("perfect")
		elif g == 3: feedback.play("grade_great")
		elif g >= 1: feedback.play("grade_good")
		else: feedback.play("grade_miss")
	if step + 1 >= steps.size():
		done = true
		await get_tree().create_timer(0.55).timeout
		visible = false
		finished.emit(mini(9,quality),perfects)
	else:
		await get_tree().create_timer(0.45).timeout
		step += 1
		resolving = false
		begin_step()

## The grade word pops up in the middle of the card, tilted like a stamp.
func show_verdict(g: int) -> void:
	if is_instance_valid(word): word.queue_free()
	var look: Dictionary = GRADE_LOOK[g]
	word = PopText.spawn(self,Vector2(size.x*0.5,size.y*0.42),GRADES[g],look.size,look.palette,null,0.0,0.7,look.style,["grade_miss","grade_ok","grade_good","grade_great","grade_perfect"][g])
	word.rotation = -0.08 if g > 0 else 0.05
	word.rise = 26.0 if g > 0 else -10.0
	word.stagger = 0.012
	word.mood = "sad" if g == 0 else "happy"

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
	for i in range(ripples.size()): ripples[i] += delta*2.6
	ripples = ripples.filter(func(r): return r < 1.0)
	guide_text = ""
	if not done and intro <= 0.0:
		st += delta
		match current():
			"whisk":
				if guided:
					st = 0.0
					guide_text = "快速連點！"
				elif st > 4.6: grade(1 if taps >= need-1 else 0)
			"oven":
				if guided and st > 0.8 and absf(needle_angle_norm()-0.5) < zone_half()*0.35:
					guide_text = "現在點一下！"
				else: needle += delta*(3.4-0.15*int(tools.get("oven",0)))
			"piping","pour":
				var b = band()
				if guided and not holding: guide_text = "按住不放！"
				if guided and holding and fill >= (b.x+b.y)*0.5:
					guide_text = "放開！"
				elif holding:
					fill = minf(1.05,fill+delta*(0.55-0.04*int(tools.get("piping",0))))
					if feedback and int(t*20)%3 == 0: feedback.buzz(0.2,6)
				if fill >= 1.05 and holding:
					holding = false
					grade(0)
	queue_redraw()

const INK = UIKit.COCOA
const GOLD = Color("ffc23e")
const CREAM_TRACK = Color("f1e3ca")

func tex(name: String, at: Vector2, tint: Color = Color.WHITE, scale: float = 1.0) -> void:
	var t2: Texture2D = art[name]
	# Art is rasterised at three times its drawn size (see the .import files).
	draw_texture_rect(t2,Rect2(at*scale,t2.get_size()/3.0*scale),false,tint)

func text(at: Vector2, label: String, px: int, color: Color, outline: Color = Color.TRANSPARENT, outline_px: int = 0) -> void:
	var f = UIKit.display()
	var w = f.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var o = Vector2(at.x-w*0.5,at.y+px*0.35)
	if outline_px > 0: draw_string_outline(f,o,label,HORIZONTAL_ALIGNMENT_LEFT,-1,px,outline_px,outline)
	draw_string(f,o,label,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func draw_card() -> void:
	UIKit.paper(card,Rect2(Vector2.ZERO,size),30,UIKit.CREAM,3.0,true,1.0)
	# A soft stage light behind the work, tinted by the recipe.
	var stage = Vector2(size.x*0.5,size.y*0.5)
	for i in range(5): ellipse(stage,size.x*(0.44-i*0.05),size.y*(0.36-i*0.04),Color(recipe_color.lightened(0.55),0.10),card)

func ellipse(c: Vector2, rx: float, ry: float, color: Color, on: CanvasItem = null) -> void:
	var pts = PackedVector2Array()
	for i in range(40): pts.append(c+Vector2(cos(TAU*i/40.0)*rx,sin(TAU*i/40.0)*ry))
	(on if on else self).draw_colored_polygon(pts,color)

func _draw() -> void:
	draw_steps()
	match current():
		"whisk": draw_whisk()
		"oven": draw_oven()
		"pour": draw_pour()
		"piping": draw_piping()
	var hint = HINTS.get(current(),"")
	if not hint.is_empty() and verdict_t <= 0.0: text(Vector2(size.x*0.5,size.y-30),hint.replace("！","!"),21,UIKit.TEXT,UIKit.CREAM,9)
	draw_verdict()
	if intro > 0.0 and not done: draw_ready()
	if not guide_text.is_empty() and not done and verdict_t <= 0.0:
		# The tutorial's prompt: big, bouncing, with a pulsing ring.
		var c = Vector2(size.x*0.5,size.y*0.3)
		var k = fposmod(t*1.4,1.0)
		draw_arc(c,60+k*70,0,TAU,48,Color(1,0.9,0.5,(1.0-k)*0.8),5.0,true)
		text(c+Vector2(0,sin(t*6.0)*6.0+14),guide_text.replace("！","!"),40,Color("ff7d98"),UIKit.CREAM,12)

## Recipe steps along the top edge: done, current (raised and bright), to come.
func draw_steps() -> void:
	var chip_w = 118.0
	var gap = 14.0
	var n = steps.size()
	var x0 = (size.x-n*chip_w-(n-1)*gap)*0.5
	for i in range(n):
		var active = i == step and not done
		var finished_step = i < step
		var cr = Rect2(Vector2(x0+i*(chip_w+gap),-21),Vector2(chip_w,38))
		if i > 0: draw_line(Vector2(cr.position.x-gap-2,-2),Vector2(cr.position.x+2,-2),INK,4,true)
		var pal = "honey" if active else ("mint" if finished_step else "paper")
		var lift = -3.0-2.0*sin(t*4.0) if active else 0.0
		cr.position.y += lift
		UIKit.candy(self,cr,19,UIKit.PALETTES[pal][0],UIKit.PALETTES[pal][1],5.0 if active else 4.0,3.0,0.7)
		var label: String = NAMES[steps[i]]
		var tx = cr.get_center().x+(9 if finished_step else 0)
		text(Vector2(tx,cr.get_center().y-1),label,17,UIKit.TEXT if not finished_step else UIKit.WHITE,Color(UIKit.PALETTES.mint[1],0.9) if finished_step else Color.TRANSPARENT,6 if finished_step else 0)
		if finished_step:
			var f = UIKit.display()
			var lw = f.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
			var k = Vector2(tx-lw*0.5-14,cr.get_center().y-1)
			draw_polyline(PackedVector2Array([k+Vector2(-6,0),k+Vector2(-1,5),k+Vector2(7,-6)]),UIKit.WHITE,4,true)

func draw_whisk() -> void:
	var k = clampf(float(taps)/need,0,1)
	var c = Vector2(size.x*0.5,size.y*0.5)+Vector2(sin(t*60)*4*shake,0)
	ellipse(c+Vector2(0,70),104,13,Color(0.25,0.12,0.06,0.16))
	tex("bowl_back",c-Vector2(110,75))
	# Batter: rises and pales as it is whipped, with a turning swirl.
	var surface = c+Vector2(0,-21-k*5)
	var batter = Color("ffe9b8").lerp(recipe_color,0.38).lerp(Color("fffaf0"),k*0.55)
	ellipse(surface,88,27,batter.darkened(0.12))
	ellipse(surface+Vector2(0,-2),84,24,batter)
	draw_set_transform(surface,0,Vector2(1,0.30))
	var spin = t*(2.4+taps*0.7)
	for i in range(3):
		var a = spin+i*TAU/3.0
		draw_arc(Vector2.ZERO,28+i*20,a,a+1.5+k*0.9,18,Color(1,1,1,0.55+0.3*k),5+k*3,true)
	for rp in ripples: draw_arc(Vector2.ZERO,20+rp*62,0,TAU,40,Color(1,1,1,0.7*(1.0-rp)),4,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	for i in range(int(k*9)):
		var a = i*2.4+1.0
		draw_circle(surface+Vector2(cos(a)*62,sin(a)*15),3.0+fmod(i*1.7,3.0),Color(1,1,1,0.85),true,-1,true)
	# Whisk: circles through the batter, faster with every tap.
	var wa = t*(7.0+taps*1.6)
	var tip = surface+Vector2(cos(wa)*38,sin(wa)*9+4)
	draw_set_transform(tip,0.46+0.16*cos(wa),Vector2.ONE)
	tex("whisk",Vector2(-40,-200),Color.WHITE,0.78)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	tex("bowl_front",c-Vector2(110,75))
	for s in splash:
		var a = clampf(s.life*3.0,0,1)
		draw_circle(s.p,5.8,Color(INK,a),true,-1,true)
		draw_circle(s.p,4.0,Color(batter.lightened(0.2),a),true,-1,true)
	# One pip per tap needed, and the time left as a thin line under them.
	var pip_w = 26.0
	var total = need*pip_w+(need-1)*6.0
	var px0 = (size.x-total)*0.5
	var y = size.y-78.0
	for i in range(need):
		var pr = Rect2(Vector2(px0+i*(pip_w+6),y),Vector2(pip_w,13))
		var lit = i < taps
		var bump = 3.0*shake if i == taps-1 else 0.0
		draw_style_box(UIKit.box(INK,8),pr.grow(2.5+bump))
		draw_style_box(UIKit.box(Color("ff8fa8") if lit else CREAM_TRACK,6),pr.grow(bump))
		if lit: draw_style_box(UIKit.box(Color(1,1,1,0.5),3),Rect2(pr.position+Vector2(4,2-bump),Vector2(pip_w-8,3.5)))
	text(Vector2(size.x*0.5,y-19),"%d / %d" % [mini(taps,need),need],18,UIKit.TEXT,UIKit.CREAM,6)
	var left = 1.0-clampf(st/3.4,0,1)
	var bar = Rect2(Vector2(px0,y+20),Vector2(total,5))
	draw_style_box(UIKit.box(Color(INK,0.14),3),bar)
	draw_style_box(UIKit.box(Color("e2566f") if left < 0.3 else Color("f8a23e"),3),Rect2(bar.position,Vector2(maxf(5,total*left),5)))

func draw_oven() -> void:
	var pivot = Vector2(size.x*0.5,size.y-78.0)
	var radius = 126.0
	tex("dial",pivot-Vector2(170,178))
	var zh = zone_half()
	var z0 = -PI*(0.5+zh)
	var z1 = -PI*(0.5-zh)
	var glow = 0.5+0.5*sin(t*7.0)
	draw_arc(pivot,radius,z0-0.03,z1+0.03,24,Color(1,0.85,0.35,0.28+0.22*glow),38,true)
	draw_arc(pivot,radius,z0,z1,24,INK,31,true)
	draw_arc(pivot,radius,z0+0.012,z1-0.012,24,GOLD,25,true)
	draw_arc(pivot,radius+7,z0+0.03,z1-0.03,16,Color(1,1,1,0.7),4,true)
	var star = pivot+Vector2(0,-radius-30-3*glow)
	UIKit.inked_polygon(self,UIKit.star_points(star,12+2*glow,5.4),GOLD,2.5)
	# Needle: a tapered hand with a soft trail showing which way it is going.
	var a = -PI+PI*needle_angle_norm()
	var swing = cos(needle)
	for i in range(1,5):
		var ta = a-swing*0.05*i
		draw_line(pivot+Vector2(cos(ta),sin(ta))*52,pivot+Vector2(cos(ta),sin(ta))*(radius+12),Color(1,0.45,0.6,0.16-0.03*i),7,true)
	var dir = Vector2(cos(a),sin(a))
	var side = Vector2(-dir.y,dir.x)
	var hand = PackedVector2Array([pivot+side*9,pivot+dir*(radius+16),pivot-side*9,pivot-dir*14])
	draw_colored_polygon(PackedVector2Array([hand[0]+Vector2(0,5),hand[1]+Vector2(0,5),hand[2]+Vector2(0,5),hand[3]+Vector2(0,5)]),Color(0.25,0.12,0.06,0.16))
	UIKit.inked_polygon(self,hand,Color("ff7d98"),3.5)
	draw_line(pivot+dir*10+side*2,pivot+dir*(radius-6)+side*1,Color(1,1,1,0.55),2.5,true)
	UIKit.inked_circle(self,pivot,14,Color("ffd76a"),3.5)
	draw_circle(pivot+Vector2(-4,-5),4.5,Color(1,1,1,0.7),true,-1,true)

## Vertical squeeze gauge with the golden target band.
func draw_gauge() -> void:
	var m = Rect2(size.x-84,72,32,size.y-150)
	draw_style_box(UIKit.box(Color(0.25,0.12,0.06,0.14),19),Rect2(m.position+Vector2(0,5),m.size).grow(3))
	draw_style_box(UIKit.box(INK,19),m.grow(3.5))
	draw_style_box(UIKit.box(CREAM_TRACK,16),m)
	var b = band()
	var by0 = m.end.y-m.size.y*b.y
	var by1 = m.end.y-m.size.y*b.x
	var glow = 0.5+0.5*sin(t*7.0)
	draw_rect(Rect2(m.position.x,by0,m.size.x,by1-by0),GOLD.lightened(0.15*glow))
	draw_line(Vector2(m.position.x,by0),Vector2(m.end.x,by0),INK,2.5)
	draw_line(Vector2(m.position.x,by1),Vector2(m.end.x,by1),INK,2.5)
	var level = minf(fill,1.0)
	var fy = m.end.y-m.size.y*level
	if level > 0.02:
		var over = fill > b.y
		var col = Color("e2566f") if over else Color("ff8fa8")
		draw_style_box(UIKit.box(col,13),Rect2(m.position.x+4,fy,m.size.x-8,m.end.y-fy-4))
		draw_style_box(UIKit.box(Color(1,1,1,0.45),4),Rect2(m.position.x+8,fy+5,5,maxf(0,m.end.y-fy-16)))
	# Pointers either side of the band, and a star that marks the target.
	var mid = (by0+by1)*0.5
	for sgn in [-1.0,1.0]:
		var px = m.get_center().x+sgn*(m.size.x*0.5+9+3*glow)
		UIKit.inked_polygon(self,PackedVector2Array([Vector2(px,mid),Vector2(px+sgn*11,mid-8),Vector2(px+sgn*11,mid+8)]),GOLD,2.5)
	UIKit.inked_polygon(self,UIKit.star_points(Vector2(m.get_center().x,m.position.y-20),11+1.5*glow,5.0),GOLD,2.5)

func draw_pour() -> void:
	var c = Vector2(size.x*0.5-34,size.y*0.53)
	var o = c-Vector2(85,90)
	ellipse(c+Vector2(0,84),78,10,Color(0.25,0.12,0.06,0.16))
	tex("cup_back",o)
	var level = minf(fill,1.0)
	var drink = recipe_color.lerp(Color("fff3d6"),0.15)
	# At very low fill the top and bottom edges cross, so the polygon is
	# degenerate and Godot's triangulator rejects it.
	if level > 0.08:
		var y_bottom = 166.0
		var y_top = lerpf(y_bottom,44.0,level)
		var xl = func(y): return 24.0+(y-30.0)*12.0/128.0+4.0
		var xr = func(y): return 146.0-(y-30.0)*12.0/128.0-4.0
		var body = PackedVector2Array([o+Vector2(xl.call(y_top),y_top),o+Vector2(xr.call(y_top),y_top),o+Vector2(xr.call(y_bottom)-4,y_bottom-3),o+Vector2(xr.call(y_bottom)-12,y_bottom+2),o+Vector2(xl.call(y_bottom)+12,y_bottom+2),o+Vector2(xl.call(y_bottom)+4,y_bottom-3)])
		draw_colored_polygon(body,drink.darkened(0.08))
		var half = (xr.call(y_top)-xl.call(y_top))*0.5
		var wob = sin(t*9.0)*1.5 if holding else 0.0
		ellipse(o+Vector2(85,y_top+wob),half,7.5,drink.lightened(0.28))
		ellipse(o+Vector2(85-half*0.3,y_top+wob-1),half*0.4,2.5,Color(1,1,1,0.5))
		var id = str(dish.get("id",""))
		var kind = str(dish.get("kind",""))
		var fizzy = id.begins_with("soda") or kind == "drink_float"
		var cold = fizzy or kind in ["drink_iced","drink_foam","drink_glass"]
		# Fizz: a steady column of bubbles; still drinks only bubble while pouring.
		for i in range(8 if fizzy else (3 if holding else 0)):
			var bp = fposmod(t*(1.3+0.2*i)+i*0.37,1.0)
			draw_circle(o+Vector2(44+fposmod(i*23.0,84.0),lerpf(y_bottom-8,y_top+8,bp)),2.0+float(i%3),Color(1,1,1,0.55),true,-1,true)
		# Ice cubes bob at the surface of cold drinks.
		if cold and level > 0.3:
			for i in range(3):
				var ip = o+Vector2(58+i*24,y_top+6+sin(t*2.0+i)*2.0)
				draw_set_transform(ip,0.3*i-0.3,Vector2.ONE)
				draw_style_box(UIKit.box(Color(0.9,0.97,1.0,0.8),5,INK,2),Rect2(Vector2(-10,-10),Vector2(20,20)))
				draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		# Coffee drinks get a golden crema on top.
		if id in ["latte","vienna","coffee_float","matchalatte"] and level > 0.2:
			ellipse(o+Vector2(85,y_top+1),half*0.92,5.5,Color("e9c48a"))
	# Jug tips over the cup while the finger is down.
	var tilt = lerpf(0.0,-0.62,1.0 if holding else 0.0)
	var jug_at = c+Vector2(34,-112)
	if holding:
		# The stream leaves the lip of the spout wherever the tilt has put it.
		var from = jug_at+Vector2(-47,-36).rotated(tilt)+Vector2(0,4)
		var to = Vector2(from.x+2,o.y+lerpf(166.0,44.0,level))
		draw_line(from,to,INK,13,true)
		draw_line(from,to,drink,9,true)
		draw_line(from+Vector2(-2,0),to+Vector2(-2,0),Color(1,1,1,0.5),2.5,true)
	draw_set_transform(jug_at,tilt,Vector2.ONE)
	tex("jug",Vector2(-75,-65),Color.WHITE,0.72)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	tex("cup_front",o)
	draw_gauge()

## What gets piped, from the dish: each topping has its own look and motion.
func topping() -> String:
	var id = str(dish.get("id",""))
	var kind = str(dish.get("kind",""))
	var flavor = str(dish.get("flavor",""))
	if kind == "drink_float": return "scoop"
	if kind == "drink_foam": return "foam"
	if kind == "drink_vienna": return "tower"
	if flavor == "honey" or id in ["castella"]: return "honey"
	if flavor == "choco" or id in ["brownie","lava"]: return "choco"
	if kind == "toast" and flavor == "berry": return "jam"
	return "cream"

func topping_color() -> Color:
	match topping():
		"choco": return Color("5a2c18")
		"honey": return Color("f3a62c")
		"jam": return Color("d63650")
		"foam": return Color("fff4e2")
	return Color("fff6e4")

func is_drink() -> bool:
	return str(dish.get("kind","")).begins_with("drink")

## A filled cup to pipe onto (drinks).
func draw_cup_full(o: Vector2) -> void:
	tex("cup_back",o)
	var drink = recipe_color.lerp(Color("fff3d6"),0.15)
	var y_top = 50.0
	var y_bottom = 166.0
	var xl = func(y): return 24.0+(y-30.0)*12.0/128.0+4.0
	var xr = func(y): return 146.0-(y-30.0)*12.0/128.0-4.0
	var body = PackedVector2Array([o+Vector2(xl.call(y_top),y_top),o+Vector2(xr.call(y_top),y_top),o+Vector2(xr.call(y_bottom)-4,y_bottom-3),o+Vector2(xr.call(y_bottom)-12,y_bottom+2),o+Vector2(xl.call(y_bottom)+12,y_bottom+2),o+Vector2(xl.call(y_bottom)+4,y_bottom-3)])
	draw_colored_polygon(body,drink.darkened(0.08))
	var half = (xr.call(y_top)-xl.call(y_top))*0.5
	ellipse(o+Vector2(85,y_top),half,7.5,drink.lightened(0.28))
	tex("cup_front",o)

func draw_piping() -> void:
	var c = Vector2(size.x*0.5-34,size.y*0.56)
	var k = clampf(fill,0.0,1.0)
	var col = topping_color()
	var tip: Vector2
	var top: Vector2
	if is_drink():
		var o = c-Vector2(85,90)
		draw_cup_full(o)
		top = o+Vector2(85,46)
	else:
		var o2 = c-Vector2(120,85)
		tex("cake",o2,Color.WHITE.lerp(recipe_color.lightened(0.5),0.25))
		top = o2+Vector2(120,60)
	match topping():
		"cream", "tower":
			# A star-tip swirl: ridged rope winding inward and upward.
			var tall = 1.0 if topping() == "cream" else 1.8
			var turns = 3.3 if topping() == "cream" else 4.2
			var radius = 66.0 if not is_drink() else 50.0
			var pts = PackedVector2Array()
			var count = int(k*turns*26)+1
			for i in range(count):
				var u = float(i)/(turns*26)
				var aa = u*turns*TAU-PI*0.5
				var rr = radius*(1.0-u*0.9)
				pts.append(top+Vector2(cos(aa)*rr,sin(aa)*rr*0.33-u*18.0*tall))
			tip = pts[pts.size()-1]
			if pts.size() > 1:
				draw_polyline(pts,INK,20,true)
				draw_polyline(pts,col,15,true)
				for side in [-4.0,4.0]:
					var ridge = PackedVector2Array()
					for q in pts: ridge.append(q+Vector2(0,side*0.6))
					draw_polyline(ridge,col.darkened(0.12),2.0,true)
				var lifted = PackedVector2Array()
				for q in pts: lifted.append(q+Vector2(-2,-5))
				draw_polyline(lifted,Color(1,1,1,0.85),3.5,true)
				draw_circle(tip,9.5,INK,true,-1,true)
				draw_circle(tip,7,col,true,-1,true)
		"choco", "honey":
			# A glossy zigzag drizzle laid from left to right, with drips.
			var pts = PackedVector2Array()
			var n = int(k*40)+1
			for i in range(n):
				var u = float(i)/40.0
				pts.append(top+Vector2(-62+u*124,sin(u*TAU*3.0)*14.0-6.0))
			tip = pts[pts.size()-1]
			if pts.size() > 1:
				draw_polyline(pts,INK,13,true)
				draw_polyline(pts,col,9,true)
				var shine = PackedVector2Array()
				for q in pts: shine.append(q+Vector2(-1,-2.5))
				draw_polyline(shine,col.lightened(0.45),2.5,true)
			for d in range(4):
				var u = 0.15+d*0.22
				if k > u:
					var dp = top+Vector2(-62+u*124,sin(u*TAU*3.0)*14.0-6.0)
					var len = minf(1.0,(k-u)*4.0)*(10.0+6.0*float(d%3))
					draw_line(dp,dp+Vector2(0,len),INK,9,true)
					draw_line(dp,dp+Vector2(0,len),col,6,true)
					draw_circle(dp+Vector2(0,len),4.5,col,true,-1,true)
		"jam":
			# Jam spreading out in a glossy pool, seeds appearing.
			var r = 8.0+k*62.0
			ellipse(top+Vector2(0,4),r+3,r*0.34+3,INK)
			ellipse(top+Vector2(0,4),r,r*0.34,col)
			ellipse(top+Vector2(-r*0.3,0),r*0.35,r*0.08,Color(1,1,1,0.45))
			for i in range(int(k*9)):
				var a = i*2.3
				draw_circle(top+Vector2(cos(a)*r*0.6,4+sin(a)*r*0.2),1.8,Color("ffe08a"),true,-1,true)
			tip = top+Vector2(r*0.5,-4)
		"scoop":
			# An ice-cream scoop growing on the glass, a cherry to finish.
			var r = 6.0+k*44.0
			var base = top+Vector2(0,-r*0.55)
			draw_circle(base+Vector2(0,3),r+3,INK,true,-1,true)
			draw_circle(base,r,Color("fff6e6"),true,-1,true)
			for i in range(9):
				var a = PI*(0.05+0.1*i)
				draw_circle(base+Vector2(cos(a)*r*0.95,sin(a)*r*0.5+r*0.35),r*0.16,Color("fff6e6"),true,-1,true)
			draw_circle(base+Vector2(-r*0.35,-r*0.35),r*0.22,Color(1,1,1,0.7),true,-1,true)
			if k > 0.85:
				var ch = base+Vector2(r*0.15,-r-6)
				draw_line(ch,ch+Vector2(8,-16),Color("6b8f3a"),3,true)
				UIKit.inked_circle(self,ch,9,Color("d42a3c"),2.5)
			tip = base+Vector2(0,-r)
		"foam":
			# A thick foam cap rising over the tea.
			var h = 6.0+k*30.0
			var rect = Rect2(top+Vector2(-56,-h+6),Vector2(112,h))
			draw_style_box(UIKit.box(INK,14),rect.grow(3))
			draw_style_box(UIKit.box(col,12),rect)
			for i in range(int(k*12)):
				draw_circle(rect.position+Vector2(10+fposmod(i*37.0,92.0),6+fposmod(i*13.0,maxf(4.0,h-10))),2.2,Color(1,1,1,0.8),true,-1,true)
			tip = rect.position+Vector2(56,-4)
	# The bag (tinted with what it holds) follows the tip and pulses while squeezed.
	var squeeze = 1.0+(0.07*sin(t*22.0) if holding else 0.0)
	draw_set_transform(tip+Vector2(0,-4),0.22,Vector2(squeeze,2.0-squeeze))
	tex("piping_bag",Vector2(-55,-184),Color.WHITE.lerp(col,0.35),0.66)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	draw_gauge()

func draw_verdict() -> void:
	pass

func draw_ready() -> void:
	var c2 = Vector2(size.x*0.5,size.y*0.5)
	draw_style_box(UIKit.box(Color(UIKit.CREAM,0.62),30),Rect2(Vector2(8,26),size-Vector2(16,34)))
	var pop = ShopCeremony.out_back(clampf((1.0-intro)*5.0,0,1),2.0)
	draw_set_transform(c2,0,Vector2.ONE*pop)
	draw_circle(Vector2(0,5),62,Color(0.25,0.12,0.06,0.16),true,-1,true)
	UIKit.inked_circle(self,Vector2.ZERO,60,UIKit.CREAM,3.5)
	draw_arc(Vector2.ZERO,48,0,TAU,48,CREAM_TRACK,10,true)
	draw_arc(Vector2.ZERO,48,-PI/2,-PI/2+TAU*intro,48,GOLD,10,true)
	text(Vector2(0,-2),"準備",28,UIKit.TEXT)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
