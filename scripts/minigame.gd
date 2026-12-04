class_name MiniGame
extends Control
## Hands-on making. Every recipe is its real process, step by step, and each
## step is one of three touches:
##   tap  – whisk, knead, shake, stir… tap fast before the time runs out
##   time – bake, toast, fry, griddle… watch it brown and tap when golden
##   hold – pipe, pour, spread, drizzle… hold, and let go in the gold band
## The pictures for every step of every dish live in BakeScenes. Better tools
## make each touch more forgiving. Emits `finished` with the summed quality
## (0–9) and the number of perfect steps.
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
## How done the food in a timed step is: 0 raw, 0.62 perfect, 1 burnt.
var heat = 0.0
var scenes: BakeScenes
var stage: Control
var stage3d: BakeStage
var use3d := false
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
	scenes = BakeScenes.new(self)
	# The step's scene is drawn on its own layer, scaled up to fill the card,
	# behind the step chips, gauges and prompts.
	stage = Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.show_behind_parent = true
	stage.draw.connect(draw_stage)
	add_child(stage)
	scenes.g = stage
	# Steps with a 3D scene show it in a window set into the card instead.
	stage3d = BakeStage.new()
	stage3d.show_behind_parent = true
	stage3d.visible = false
	add_child(stage3d)
	resized.connect(place_stage3d)
	visibility_changed.connect(func(): if not visible and is_instance_valid(stage3d): stage3d.show_3d(false))

## Which touch each step takes.
const MECH = {
	"whisk":"tap","froth":"tap","shake":"tap","knead":"tap","mash":"tap","stir":"tap","chasen":"tap",
	"bake":"time","toast":"time","waffle":"time","fry":"time","griddle":"time","crepe":"time","oven":"time",
	"pipe":"hold","pour":"hold","spread":"hold","drizzle":"hold","dip":"hold","scoop":"hold","layer":"hold",
	"foam":"hold","wrap":"hold","fill":"hold","ladle":"hold","glaze":"hold","piping":"hold","dust":"hold",
}
const NAMES = {
	"whisk":"打發","froth":"打奶泡","shake":"搖茶","knead":"揉麵團","mash":"搗草莓","stir":"攪拌","chasen":"刷抹茶",
	"bake":"烘烤","toast":"烤吐司","waffle":"烤鬆餅","fry":"油炸","griddle":"煎烤","crepe":"煎餅皮","oven":"烘烤",
	"pipe":"擠花","pour":"倒入","spread":"抹醬","drizzle":"淋醬","dip":"淋糖霜","scoop":"放冰淇淋","layer":"疊層",
	"foam":"鋪奶蓋","wrap":"包餡","fill":"灌內餡","ladle":"倒內餡","glaze":"淋鏡面","piping":"擠花","dust":"撒糖粉",
}
const HINTS = {
	"whisk":"連點打發！","froth":"連點打出奶泡！","shake":"連點搖晃！","knead":"連點揉麵！","mash":"連點搗碎！","stir":"連點攪拌！","chasen":"連點刷茶！",
	"bake":"烤到金黃時點一下！","toast":"烤到金黃酥脆時點一下！","waffle":"蒸氣變少、金黃時點一下！","fry":"炸到金黃時點一下！","griddle":"煎到金黃時點一下！","crepe":"餅皮微黃時點一下！","oven":"烤到金黃時點一下！",
	"pipe":"按住擠花，到金色放開！","pour":"按住倒入，到金色放開！","spread":"按住抹醬，到金色放開！","drizzle":"按住淋醬，到金色放開！","dip":"按住淋糖霜，到金色放開！",
	"scoop":"按住放冰淇淋，到金色放開！","layer":"按住疊層，到金色放開！","foam":"按住鋪奶蓋，到金色放開！","wrap":"按住包起來，到金色放開！",
	"fill":"按住灌餡，到金色放開！","ladle":"按住倒入，到金色放開！","glaze":"按住淋鏡面，到金色放開！","piping":"按住擠花，到金色放開！",
	"dust":"按住撒糖粉，到金色放開！",
}

func mech(verb: String = "") -> String:
	return MECH.get(verb if not verb.is_empty() else current(),"tap")

## The step's name on its chip, worded for the dish where the general one
## would be wrong (a pudding is steamed, a latte's pour is its latte art).
func step_name(verb: String) -> String:
	var id = str(dish.get("id",""))
	var kind = str(dish.get("kind",""))
	if verb == "bake" and kind == "pudding": return "蒸烤"
	if verb == "bake" and kind in ["tart","matcha"]: return "烤塔皮"
	if verb == "pour" and id == "latte": return "拉花"
	if verb == "pour" and kind == "jelly": return "倒入模具"
	if verb == "ladle" and kind == "cheesecake": return "淋藍莓醬"
	if verb == "ladle" and kind == "tart": return "倒檸檬餡"
	if verb == "pipe" and kind == "macaron": return "夾餡堆塔"
	if verb == "drizzle" and str(dish.get("flavor","")) == "honey": return "淋蜂蜜"
	return NAMES.get(verb,verb)

func hint_for(verb: String) -> String:
	if verb == "bake" and str(dish.get("kind","")) == "pudding": return "蒸烤到剛好凝固時點一下！"
	if verb == "pour" and str(dish.get("id","")) == "latte": return "按住倒奶，愛心成形時放開！"
	return HINTS.get(verb,"")

func start(recipe_steps: Array, tool_levels: Dictionary, color: Color) -> void:
	steps = recipe_steps
	tools = tool_levels
	recipe_color = color
	BakeFood3D.prewarm(dish)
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
	heat = 0.0
	splash.clear()
	ripples.clear()
	intro = 1.0
	armed = false
	need = maxi(3,6-int(tools.get("whisk",0)))
	use3d = false
	if is_instance_valid(stage3d):
		place_stage3d()
		use3d = stage3d.build(dish,current())
		stage3d.show_3d(use3d)

## The 3D window: inside the card's edge, under the chips and prompts.
func place_stage3d() -> void:
	if not is_instance_valid(stage3d): return
	stage3d.position = Vector2(10,10)
	stage3d.size = size-Vector2(20,20)
	stage3d.fit()

func current() -> String:
	return steps[step] if step < steps.size() else ""

func zone_half() -> float:
	return 0.07+0.018*int(tools.get("oven",0))

func band() -> Vector2:
	var w = 0.11+0.025*int(tools.get("piping",0))
	return Vector2(0.72-w*0.5,0.72+w*0.5)

## Computers: the Space bar works like the finger, tap or hold.
var from_key := false
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event is InputEventKey and event.keycode == KEY_SPACE and not event.echo:
		get_viewport().set_input_as_handled()
		var mb = InputEventMouseButton.new()
		mb.button_index = MOUSE_BUTTON_LEFT
		mb.pressed = event.pressed
		from_key = true
		_gui_input(mb)
		from_key = false

func _gui_input(event: InputEvent) -> void:
	var press = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT
	if not press: return
	if not from_key: accept_event()
	if done or resolving or intro > 0.0:
		return
	if not event.pressed:
		if not armed:
			armed = true
			return
	elif not armed:
		# Only a hold has to wait for the previous finger to lift; a tap on a
		# tap or timing step always counts.
		if mech() in ["tap","time"]: armed = true
		else: return
	match mech():
		"tap":
			if event.pressed:
				taps += 1
				shake = 1.0
				if current() == "whisk":
					for i in range(3): splash.append({"p":Vector2(size.x*0.5,size.y*0.44),"v":Vector2(randf_range(-160,160),randf_range(-220,-90)),"life":0.5})
				if feedback:
					feedback.sound("whisk",taps*0.8)
					feedback.blip(feedback.pentatonic(taps,523.25),0.08,-14)
					feedback.buzz(0.35,10)
				if taps >= need: grade(4 if (guided or st < 1.8) else (3 if st < 2.5 else (2 if st < 3.4 else 1)))
		"time":
			if event.pressed:
				if feedback: feedback.sound("oven_stop")
				var a = absf(heat-PERFECT_HEAT)/zone_half()
				grade(4 if a < 1.0 else (3 if a < 1.7 else (2 if a < 2.6 else (1 if a < 3.8 else 0))))
		"hold":
			if event.pressed:
				holding = true
				if feedback: feedback.sound("pour")
			elif holding:
				holding = false
				var b = band()
				var off = absf(fill-(b.x+b.y)*0.5)/((b.y-b.x)*0.5)
				grade(4 if off < 1.0 else (3 if off < 1.6 else (2 if off < 2.4 else (1 if off < 3.4 else 0))))

const PERFECT_HEAT = 0.62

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
		match mech():
			"tap":
				if guided:
					st = 0.0
					guide_text = "快速連點！"
				elif st > 4.6: grade(1 if taps >= need-1 else 0)
			"time":
				# It browns at a steady pace: tap while it is golden. Left too
				# long it burns.
				if guided and heat >= PERFECT_HEAT:
					heat = PERFECT_HEAT
					guide_text = "現在點一下！"
				else:
					heat += delta*(0.42-0.02*int(tools.get("oven",0)))*(0.6 if heat < 0.15 else 1.0)
				if heat >= 1.0:
					heat = 1.0
					if feedback: feedback.sound("oven_stop")
					grade(0)
			"hold":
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
	sync_stage()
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

## Where the scene stands: the middle of the card, nudged left when the
## squeeze gauge takes the right edge.
func stage_center() -> Vector2:
	match mech():
		"hold": return Vector2(size.x*0.5-30.0,size.y*0.43)
		"tap": return Vector2(size.x*0.5,size.y*0.40)
	return Vector2(size.x*0.5,size.y*0.43)

func stage_scale() -> float:
	if current() == "waffle": return 1.05
	return {"tap":1.2,"time":1.2,"hold":1.1}.get(mech(),1.2)

func sync_stage() -> void:
	if not is_instance_valid(stage): return
	stage.visible = not use3d
	if use3d:
		var b = band()
		var center = (b.x+b.y)*0.5
		var state = {"t":t,"shake":shake,"holding":holding,"d":heat,"taps":taps,"need":need,"zone":zone_half(),
			"over":clampf((fill-b.y)/maxf(0.05,1.05-b.y),0.0,1.0)}
		match mech():
			"tap": state.k = clampf(float(taps)/maxf(1.0,need),0.0,1.0)
			"hold": state.k = clampf(fill/center,0.0,1.0)
			_: state.k = heat
		# Keep the subject clear of the gauge (right) and the prompts (bottom).
		stage3d.cam.h_offset = 0.28 if mech() == "hold" else 0.0
		stage3d.cam.v_offset = -0.22
		stage3d.update(state)
		return
	stage.position = stage_center()
	stage.scale = Vector2.ONE*stage_scale()
	stage.queue_redraw()

func draw_stage() -> void:
	var verb = current()
	if verb.is_empty() or verb == "whisk": return
	scenes.draw({"oven":"bake","piping":"pipe"}.get(verb,verb),Vector2.ZERO)

func _draw() -> void:
	draw_steps()
	if current() == "whisk" and not use3d: draw_whisk()
	if not done:
		match mech():
			"tap": draw_pips()
			"time": draw_doneness()
			"hold": draw_gauge()
	var hint = hint_for(current())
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
		var label: String = step_name(steps[i])
		var tx = cr.get_center().x+(9 if finished_step else 0)
		text(Vector2(tx,cr.get_center().y-1),label,17,UIKit.TEXT if not finished_step else UIKit.WHITE,Color(UIKit.PALETTES.mint[1],0.9) if finished_step else Color.TRANSPARENT,6 if finished_step else 0)
		if finished_step:
			var f = UIKit.display()
			var lw = f.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
			var k = Vector2(tx-lw*0.5-14,cr.get_center().y-1)
			draw_polyline(PackedVector2Array([k+Vector2(-6,0),k+Vector2(-1,5),k+Vector2(7,-6)]),UIKit.WHITE,4,true)

func draw_whisk() -> void:
	var k = clampf(float(taps)/need,0,1)
	var c = Vector2(size.x*0.5,size.y*0.44)+Vector2(sin(t*60)*4*shake,0)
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

## One pip per tap needed, and the time left as a thin line under them.
func draw_pips() -> void:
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

## The doneness strip under a timed step: raw cream, golden band, burnt
## brown, and a little flame that travels along as the food cooks.
func draw_doneness() -> void:
	var bar = Rect2(Vector2(size.x*0.5-170,size.y-84),Vector2(340,18))
	draw_style_box(UIKit.box(Color(0.25,0.12,0.06,0.14),11),Rect2(bar.position+Vector2(0,4),bar.size).grow(3))
	draw_style_box(UIKit.box(INK,11),bar.grow(3.5))
	var stops = [[0.0,Color("fbf1dc")],[0.45,Color("f3d08a")],[PERFECT_HEAT,Color("e9a540")],[0.8,Color("a8642a")],[1.0,Color("4a2a16")]]
	for i in range(stops.size()-1):
		var x0 = bar.position.x+bar.size.x*stops[i][0]
		var x1 = bar.position.x+bar.size.x*stops[i+1][0]
		var quad = PackedVector2Array([Vector2(x0,bar.position.y),Vector2(x1,bar.position.y),Vector2(x1,bar.end.y),Vector2(x0,bar.end.y)])
		draw_polygon(quad,PackedColorArray([stops[i][1],stops[i+1][1],stops[i+1][1],stops[i][1]]))
	var zh = zone_half()
	var glow = 0.5+0.5*sin(t*7.0)
	var zx0 = bar.position.x+bar.size.x*(PERFECT_HEAT-zh)
	var zx1 = bar.position.x+bar.size.x*(PERFECT_HEAT+zh)
	draw_rect(Rect2(zx0,bar.position.y-3,zx1-zx0,bar.size.y+6),Color(1,0.85,0.35,0.35+0.25*glow))
	draw_rect(Rect2(zx0,bar.position.y,zx1-zx0,bar.size.y),GOLD)
	draw_line(Vector2(zx0,bar.position.y-3),Vector2(zx0,bar.end.y+3),INK,2.5,true)
	draw_line(Vector2(zx1,bar.position.y-3),Vector2(zx1,bar.end.y+3),INK,2.5,true)
	UIKit.inked_polygon(self,UIKit.star_points(Vector2((zx0+zx1)*0.5,bar.position.y-16-2*glow),10+1.5*glow,4.6),GOLD,2.5)
	draw_style_box(UIKit.box(Color(1,1,1,0.4),4),Rect2(bar.position+Vector2(6,3),Vector2(bar.size.x-12,4)))
	var mx = bar.position.x+bar.size.x*clampf(heat,0,1)
	var flame = PackedVector2Array()
	for i in range(18):
		var a = TAU*i/18.0
		var up = maxf(0.0,-sin(a))
		flame.append(Vector2(mx,bar.end.y+20)+Vector2(cos(a)*9.0*(1.0-0.55*up),sin(a)*9.0*(1.0+0.9*up)))
	UIKit.inked_polygon(self,flame,Color("ff8a3a").lerp(Color("ffd36a"),glow*0.4),2.5)
	draw_circle(Vector2(mx,bar.end.y+22),4.0,Color("fff1a8"),true,-1,true)
	draw_line(Vector2(mx,bar.position.y-2),Vector2(mx,bar.end.y+4),INK,4,true)
	draw_line(Vector2(mx,bar.position.y),Vector2(mx,bar.end.y+2),Color.WHITE,2,true)

## Vertical squeeze gauge with the golden target band.
func draw_gauge() -> void:
	var m = Rect2(size.x-78,60,32,size.y-150)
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
