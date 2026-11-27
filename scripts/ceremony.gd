class_name ShopCeremony
extends Control
## Opening and closing moments. Deliberately simple: one emblem and one big
## candy word, no small print.
##
## OPEN  — the screen focuses (soft vignette), a scalloped strawberry emblem
##         with a cupcake spins in and slams down: white flash, shockwave,
##         a slow golden sunburst, a ring of sparkles and a short confetti pop.
##         "開店囉！" pops in letter by letter, holds with a breathing pulse,
##         then everything pops away and the shop is live.
## CLOSE — night settles over the screen, a moon emblem floats down with a
##         soft bounce while big stars twinkle around it and "打烊囉" drifts in.
## Beats line up with assets/sfx/open_fanfare.wav and close_fanfare.wav.

signal finished
signal beat(name: String)

var mode = ""
var t = 0.0
var length = 2.8
var bleed = Vector2(200,120)
var motion = true
var title = ""
var word: PopText
var confetti: Array = []
var sparks: Array = []
var fired := {}
var rng = RandomNumberGenerator.new()
const CENTER = Vector2(800,330)
const CONFETTI = [Color("f590a0"),Color("f8c85e"),Color("7ccfaf"),Color("9fd3ea"),Color("fff7e8"),Color("c39af2")]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func play(kind: String, heading: String, _sub: String = "", moving: bool = true) -> void:
	mode = kind
	title = heading
	motion = moving
	t = 0.0
	length = (2.7 if kind == "open" else 3.0) if motion else 1.4
	confetti.clear()
	sparks.clear()
	fired.clear()
	rng.seed = 11
	if is_instance_valid(word): word.queue_free()
	word = null
	visible = true
	queue_redraw()

func busy() -> bool:
	return visible and t < length

# ------------------------------------------------------------------ easing
static func out_back(x: float, s: float = 1.7) -> float:
	x = clampf(x,0,1)-1.0
	return 1.0+x*x*((s+1.0)*x+s)

static func out_cubic(x: float) -> float:
	x = clampf(x,0,1)
	return 1.0-pow(1.0-x,3)

static func in_cubic(x: float) -> float:
	x = clampf(x,0,1)
	return x*x*x

static func smooth(x: float) -> float:
	x = clampf(x,0,1)
	return x*x*(3.0-2.0*x)

static func out_elastic(x: float) -> float:
	x = clampf(x,0,1)
	if x <= 0.0 or x >= 1.0: return x
	return pow(2.0,-10.0*x)*sin((x*10.0-0.75)*TAU/3.0)+1.0

func span(a: float, b: float) -> float:
	return clampf((t-a)/(b-a),0,1)

func once(key: String, at: float) -> bool:
	if t >= at and not fired.has(key):
		fired[key] = true
		return true
	return false

# ------------------------------------------------------------------ update
func _process(delta: float) -> void:
	if not visible: return
	t += delta
	# Text only: no emblem, rays, confetti or night wash. The word lands
	# almost at once in the middle of the screen.
	var land = 0.0
	if once("land",0.0) and not TEXT_ONLY:
		beat.emit("flip")
		if motion:
			var n = 26 if mode == "open" else 14
			for i in range(n):
				var a = TAU*i/n+rng.randf()*0.2
				sparks.append({"p":CENTER+Vector2(cos(a),sin(a))*150,"v":Vector2(cos(a),sin(a))*rng.randf_range(260,520),"life":rng.randf_range(0.5,0.9),"max":0.9,"s":rng.randf_range(10,20)})
			if mode == "open":
				for i in range(34):
					var a = rng.randf()*TAU
					add_confetti(CENTER+Vector2(cos(a),sin(a))*120,Vector2(cos(a),sin(a)-0.5)*rng.randf_range(500,950))
	if once("word",(land+0.12) if motion else 0.0):
		beat.emit("title")
		word = PopText.spawn(self,Vector2(800,450),title,118 if mode == "open" else 104,"pink" if mode == "open" else "night",null,0.0,length-land-0.15,"ceremony","open" if mode == "open" else "close")
		word.stagger = 0.075 if mode == "open" else 0.13
		word.rise = 0.0
		word.wave = 1.4 if mode == "open" else 0.8
		if not motion: word.stagger = 0.0
	for c in confetti:
		c.v.y += 900.0*delta
		c.v *= 1.0-delta*1.6
		c.v.y = minf(c.v.y,300.0)
		c.p += c.v*delta+Vector2(sin(t*c.wob+c.ph)*50.0*delta,0)
		c.r += c.spin*delta
		c.flip += c.fs*delta
	confetti = confetti.filter(func(c): return c.p.y < 900+bleed.y+40)
	for s in sparks:
		s.p += s.v*delta
		s.v *= 1.0-delta*3.2
		s.life -= delta
	sparks = sparks.filter(func(s): return s.life > 0)
	if t >= length and confetti.is_empty():
		visible = false
		finished.emit()
	queue_redraw()

func add_confetti(from: Vector2, vel: Vector2) -> void:
	confetti.append({"p":from,"v":vel,"r":rng.randf()*TAU,"spin":rng.randf_range(-9,9),"flip":rng.randf()*TAU,"fs":rng.randf_range(6,13),
		"w":rng.randf_range(16,26),"h":rng.randf_range(10,15),"c":CONFETTI[rng.randi()%CONFETTI.size()],"wob":rng.randf_range(3,6),"ph":rng.randf()*TAU,"heart":rng.randf() < 0.25})

# ------------------------------------------------------------------ draw
const TEXT_ONLY = true

func _draw() -> void:
	if not visible or TEXT_ONLY: return
	var full = Rect2(-bleed,Vector2(1600,900)+bleed*2)
	var out = smooth(span(length-0.45,length))
	if mode == "open":
		# Focus: a gentle warm vignette while the emblem is on stage.
		var focus = smooth(span(0.0,0.3))*(1.0-out)
		draw_rect(full,Color(0.12,0.05,0.04,0.38*focus))
		draw_vignette(Color(0.12,0.04,0.03,0.55*focus))
		draw_open(out)
	else:
		var night = smooth(span(0.0,0.8))*(1.0-out)
		draw_polygon(PackedVector2Array([full.position,Vector2(full.end.x,full.position.y),full.end,Vector2(full.position.x,full.end.y)]),
			PackedColorArray([Color(0.07,0.07,0.22,0.62*night),Color(0.07,0.07,0.22,0.62*night),Color(0.22,0.14,0.32,0.38*night),Color(0.22,0.14,0.32,0.38*night)]))
		draw_vignette(Color(0.03,0.03,0.12,0.45*night))
		draw_close(out)
	for c in confetti:
		var flip = cos(c.flip)
		var col: Color = c.c if flip > 0 else c.c.darkened(0.25)
		draw_set_transform(c.p,c.r,Vector2(maxf(0.15,absf(flip)),1))
		if c.heart: draw_colored_polygon(UIKit.heart_points(Vector2.ZERO,c.w*1.3),col)
		else: draw_rect(Rect2(-c.w*0.5,-c.h*0.5,c.w,c.h),col)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	for s in sparks:
		var k = s.life/s.max
		if k <= 0.12: continue
		draw_colored_polygon(UIKit.star_points(s.p,s.s*k,s.s*0.22*k,4,t*3.0),Color(1,0.97,0.8,k))

## Soft radial darkening towards the screen edges.
func draw_vignette(col: Color) -> void:
	if col.a <= 0.0: return
	var c = Vector2(800,450)
	var ring = 24
	for i in range(ring):
		var a0 = TAU*i/ring
		var a1 = TAU*(i+1)/ring
		var r_in = 620.0
		var r_out = 2000.0
		draw_polygon(PackedVector2Array([c+Vector2(cos(a0),sin(a0))*r_in,c+Vector2(cos(a1),sin(a1))*r_in,c+Vector2(cos(a1),sin(a1))*r_out,c+Vector2(cos(a0),sin(a0))*r_out]),
			PackedColorArray([Color(col,0.0),Color(col,0.0),col,col]))

func draw_open(out: float) -> void:
	var land = 0.42
	# Sunburst behind the emblem, born on the slam.
	if t >= land:
		var k = out_cubic(span(land,land+0.5))*(1.0-out)
		var rad = 520.0*k
		if rad > 2.0:
			for i in range(16):
				var a0 = t*0.25+TAU*i/16.0
				var a1 = a0+TAU/32.0
				var col = Color(1.0,0.88,0.55,0.55*k)
				draw_polygon(PackedVector2Array([CENTER,CENTER+Vector2(cos(a0),sin(a0))*rad,CENTER+Vector2(cos(a1),sin(a1))*rad]),PackedColorArray([col,Color(col,0),Color(col,0)]))
		for i in range(5): draw_circle(CENTER,(240-i*40)*k,Color(1,0.95,0.8,0.07*k))
		var ring = span(land,land+0.45)
		if ring < 1.0:
			draw_arc(CENTER,150+ring*420,0,TAU,48,Color(1,1,1,(1.0-ring)*0.9),26*(1.0-ring)+2,true)
		var flash = 1.0-span(land,land+0.2)
		if flash > 0.0: draw_rect(Rect2(-bleed,Vector2(1600,900)+bleed*2),Color(1,0.98,0.92,flash*0.5))
	# Emblem: spins in, overshoots, settles, breathes, pops away.
	var k_in = span(0.0,land)
	var s = out_elastic(span(0.0,land+0.35)) if t > 0.0 else 0.0
	var rot = (1.0-out_cubic(k_in))*-1.2
	var breathe = 1.0+0.025*sin(t*5.0)*span(land,land+0.4)
	s *= breathe*(1.0+0.15*out)*(1.0-in_cubic(out))
	if s <= 0.01: return
	draw_set_transform(CENTER,rot,Vector2.ONE*s)
	draw_emblem(Color("f590a0"),Color("ffd6df"),Color("fff6ea"))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	var tex = IconStudio.tex("cupcake")
	if tex:
		draw_set_transform(CENTER+Vector2(0,-6),rot+sin(t*3.0)*0.05,Vector2.ONE*s)
		draw_texture_rect(tex,Rect2(-Vector2(118,118),Vector2(236,236)),false)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func draw_close(out: float) -> void:
	var land = 0.75
	# Big twinkling stars around the emblem.
	var stars = [Vector2(520,170),Vector2(1090,150),Vector2(450,420),Vector2(1160,410),Vector2(640,90),Vector2(980,500)]
	for i in range(stars.size()):
		var k = smooth(span(0.3+i*0.12,0.7+i*0.12))*(1.0-out)
		if k <= 0.0: continue
		var tw = 0.6+0.4*sin(t*3.0+i*1.7)
		var sz = (18.0+8.0*(i%3))*tw*k
		draw_circle(stars[i],sz*1.6,Color(1,0.95,0.75,0.12*k))
		UIKit.inked_polygon(self,UIKit.star_points(stars[i],sz,sz*0.45,5,-PI/2+sin(t+i)*0.2),Color(1,0.94,0.7,k),2.5)
	# Moon emblem floats down and settles with a soft bounce.
	var drop = span(0.0,land)
	var y = lerpf(-260.0,CENTER.y,out_back(drop,1.2))+sin(t*1.8)*6.0*span(land,land+0.5)
	var s = (1.0-in_cubic(out))*(1.0+0.1*out)
	if s <= 0.01: return
	if t >= land:
		var k = out_cubic(span(land,land+0.6))*(1.0-out)
		for i in range(6): draw_circle(Vector2(800,y),(260-i*35)*k,Color(0.85,0.82,1.0,0.06*k))
	draw_set_transform(Vector2(800,y),sin(t*1.2)*0.05,Vector2.ONE*s)
	draw_emblem(Color("6c5bc4"),Color("8f7ad8"),Color("2b2a63"))
	# Crescent moon with a sleepy face.
	var moon = PackedVector2Array()
	for i in range(41):
		var a = -PI*0.62+PI*1.24*i/40.0
		moon.append(Vector2(cos(a),sin(a))*86+Vector2(10,0))
	for i in range(40,-1,-1):
		var a = -PI*0.62+PI*1.24*i/40.0
		moon.append(Vector2(cos(a)*52,sin(a)*80)+Vector2(-12,0))
	var local = PackedVector2Array()
	for p in moon: local.append(p.rotated(PI))
	UIKit.inked_polygon(self,local,Color("ffe9a8"),4)
	draw_arc(Vector2(-42,-6),9,0.2,PI-0.2,10,UIKit.COCOA,4,true)
	draw_circle(Vector2(-50,22),8,Color(1,0.6,0.6,0.6))
	for i in range(3):
		var sp = [Vector2(48,-56),Vector2(70,8),Vector2(40,58)][i]
		UIKit.inked_polygon(self,UIKit.star_points(sp,14-i*2,6-i,5),Color("fff3c4"),2)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

## Scalloped badge: cocoa ink, a coloured scallop ring, a light inner ring
## and a centre disc with a soft highlight.
func draw_emblem(ring: Color, inner: Color, face: Color) -> void:
	var rim = PackedVector2Array()
	var teeth = 24
	for i in range(teeth*4):
		var a = TAU*i/(teeth*4)
		var r = 170.0+10.0*maxf(0.0,cos(a*teeth))
		rim.append(Vector2(cos(a),sin(a))*r)
	draw_colored_polygon(rim,UIKit.COCOA)
	var rim2 = PackedVector2Array()
	for p in rim: rim2.append(p*0.955)
	draw_colored_polygon(rim2,ring)
	draw_circle(Vector2.ZERO,138,UIKit.COCOA)
	draw_circle(Vector2.ZERO,133,inner)
	draw_circle(Vector2.ZERO,118,face)
	draw_circle(Vector2(-34,-40),70,Color(1,1,1,0.12))
	draw_arc(Vector2.ZERO,150,-PI*0.9,-PI*0.55,24,Color(1,1,1,0.55),6,true)
	for i in range(teeth):
		var a = TAU*(i+0.5)/teeth
		draw_circle(Vector2(cos(a),sin(a))*152,4.5,Color(1,1,1,0.75))
