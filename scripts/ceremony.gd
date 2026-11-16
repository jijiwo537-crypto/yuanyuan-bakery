class_name ShopCeremony
extends Control
## Opening and closing ceremonies, fully choreographed and hand drawn.
##
## OPEN  — velvet stage curtains part to reveal the shop, a striped awning and
##         bunting drop in, a wooden sign swings down on its ropes showing
##         "準備中", then flips to "OPEN" on the downbeat: shockwave, sunburst,
##         confetti cannons from both corners and candy letters popping in.
## CLOSE — dusk washes over the screen, a crescent moon rises with twinkling
##         stars and fireflies, the sign flips back to "CLOSED" and the curtains
##         slowly draw shut before the day's results.
## Timings line up with assets/sfx/open_fanfare.wav and close_fanfare.wav.

signal finished
signal beat(name: String)

var mode = ""
var t = 0.0
var length = 3.6
var bleed = Vector2(200,120)
var motion = true
var title = ""
var subtitle = ""
var confetti: Array = []
var sparks: Array = []
var fired := {}
var stars: Array = []
var flies: Array = []
var rng = RandomNumberGenerator.new()

const VELVET = Color("c2384f")
const VELVET_DARK = Color("6e1528")
const GOLD = Color("f8c85e")
const GOLD_DEEP = Color("c47a1e")
const CONFETTI = [Color("f590a0"),Color("f8c85e"),Color("7ccfaf"),Color("9fd3ea"),Color("fff7e8"),Color("c39af2"),Color("ff8a5b")]

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func play(kind: String, heading: String, sub: String, moving: bool = true) -> void:
	mode = kind
	title = heading
	subtitle = sub
	motion = moving
	t = 0.0
	length = (3.7 if kind == "open" else 3.3) if motion else 1.6
	confetti.clear()
	sparks.clear()
	fired.clear()
	rng.seed = 7
	stars.clear()
	for i in range(34):
		stars.append({"p":Vector2(rng.randf_range(-bleed.x,1600+bleed.x),rng.randf_range(-bleed.y,380)),"s":rng.randf_range(3,9),"ph":rng.randf()*TAU,"d":rng.randf_range(0.0,1.2)})
	flies.clear()
	for i in range(16):
		flies.append({"p":Vector2(rng.randf_range(0,1600),rng.randf_range(420,880)),"ph":rng.randf()*TAU,"sp":rng.randf_range(0.4,1.1)})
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
	if mode == "open" and motion:
		if once("reveal",0.15): beat.emit("reveal")
		if once("flip",0.95):
			beat.emit("flip")
			cannon(Vector2(-40,940),Vector2(1,-1.55),70)
			cannon(Vector2(1640,940),Vector2(-1,-1.55),70)
			for i in range(22): spark(Vector2(800,250),rng.randf_range(250,620))
		if once("pop",1.15): beat.emit("title")
		if once("rain",1.45):
			for i in range(60): drop_confetti()
	elif mode == "close" and motion:
		if once("flip",0.7): beat.emit("flip")
		if once("pop",1.15): beat.emit("title")
		if once("shut",1.9): beat.emit("shut")
	for c in confetti:
		c.v.y += 760.0*delta
		c.v *= 1.0-delta*(2.2 if c.v.y > 0 else 1.1)
		c.v.y = minf(c.v.y,260.0)
		c.p += c.v*delta+Vector2(sin(t*c.wob+c.ph)*c.amp*delta,0)
		c.r += c.spin*delta
		c.flip += c.fs*delta
	confetti = confetti.filter(func(c): return c.p.y < 900+bleed.y+40)
	for s in sparks:
		s.p += s.v*delta
		s.v *= 1.0-delta*3.0
		s.life -= delta
	sparks = sparks.filter(func(s): return s.life > 0)
	if t >= length and confetti.is_empty():
		visible = false
		finished.emit()
	queue_redraw()

func cannon(from: Vector2, dir: Vector2, count: int) -> void:
	for i in range(count):
		var d = dir.normalized().rotated(rng.randf_range(-0.32,0.32))
		add_confetti(from,d*rng.randf_range(900,1700))

func drop_confetti() -> void:
	add_confetti(Vector2(rng.randf_range(-bleed.x,1600+bleed.x),rng.randf_range(-bleed.y-200,-20)),Vector2(rng.randf_range(-60,60),rng.randf_range(0,120)))

func add_confetti(from: Vector2, vel: Vector2) -> void:
	var shape = ["rect","rect","rect","circle","star","heart","curl"][rng.randi()%7]
	confetti.append({"p":from,"v":vel,"r":rng.randf()*TAU,"spin":rng.randf_range(-9,9),"flip":rng.randf()*TAU,"fs":rng.randf_range(6,14),
		"w":rng.randf_range(14,26),"h":rng.randf_range(9,15),"c":CONFETTI[rng.randi()%CONFETTI.size()],"shape":shape,
		"wob":rng.randf_range(3,6),"amp":rng.randf_range(30,90),"ph":rng.randf()*TAU})

func spark(at: Vector2, speed: float) -> void:
	var a = rng.randf()*TAU
	sparks.append({"p":at,"v":Vector2(cos(a),sin(a))*speed,"life":rng.randf_range(0.5,0.9),"max":0.9,"s":rng.randf_range(8,16)})

# ------------------------------------------------------------------ draw
func _draw() -> void:
	if not visible: return
	if not motion:
		draw_simple()
		return
	if mode == "open": draw_open()
	else: draw_close()
	draw_confetti()
	draw_sparks()

func draw_simple() -> void:
	var a = minf(1.0,t*4.0)*minf(1.0,(length-t)*3.0)
	draw_letters(Vector2(800,380),title,86,a,1.0,false)
	draw_ribbon(Vector2(800,470),subtitle,a,1.0)

func draw_open() -> void:
	# Curtains are closed at t=0 and part from 0.15s with a velvet swish.
	var part = out_cubic(span(0.15,1.0))
	var leave = in_cubic(span(length-0.6,length-0.05))
	var open_k = clampf(part+0.0,0,1)
	draw_curtain(-1,open_k,leave)
	draw_curtain(1,open_k,leave)
	# Sunburst and shockwave behind the sign, born on the flip.
	var burst = span(0.95,1.6)
	var fade = 1.0-span(length-0.7,length-0.2)
	if t >= 0.95:
		draw_sunburst(Vector2(800,250),out_cubic(burst)*980.0,0.55*fade,t*0.35)
		var ring = span(0.95,1.5)
		if ring < 1.0:
			draw_arc(Vector2(800,250),60+ring*760,0,TAU,96,Color(1,0.97,0.85,(1.0-ring)*0.9),26*(1.0-ring)+2,true)
			draw_arc(Vector2(800,250),40+ring*520,0,TAU,96,Color(GOLD,(1.0-ring)*0.7),12*(1.0-ring)+1,true)
		var flash = 1.0-span(0.95,1.25)
		if flash > 0.0: draw_rect(Rect2(-bleed,Vector2(1600,900)+bleed*2),Color(1,0.98,0.9,flash*0.45))
	draw_valance(out_back(span(0.0,0.45),1.3)*(1.0-leave))
	draw_bunting(out_back(span(0.25,0.75),1.6)*(1.0-leave))
	# The sign: drops on its ropes, swings, flips on the beat, leaves upward.
	var drop = out_back(span(0.25,0.75),1.2)
	var lift = in_cubic(span(length-0.65,length-0.15))
	var y = lerpf(-260.0,250.0,drop)-lift*560.0
	var swing = 0.0
	if t > 0.4: swing = sin((t-0.4)*7.5)*0.22*exp(-(t-0.4)*2.6)
	if t > 0.95: swing += sin((t-0.95)*9.0)*0.12*exp(-(t-0.95)*3.2)
	var flip_k = span(0.8,1.1)
	draw_sign(Vector2(800,y),swing,flip_k,true)
	# Candy letters, one by one, then a ribbon subtitle unfurls.
	var title_in = span(1.15,1.75)
	var title_out = in_cubic(span(length-0.55,length-0.1))
	if t >= 1.1:
		draw_letters(Vector2(800,505+title_out*60),title,92,1.0-title_out,title_in,true)
		draw_ribbon(Vector2(800,590+title_out*60),subtitle,(1.0-title_out)*smooth(span(1.5,1.9)),out_back(span(1.5,1.95)))
	# Twinkles around the title.
	if t > 1.3 and t < length-0.3:
		for i in range(7):
			var a = i*0.9+t*0.8
			var p = Vector2(800+cos(a*1.3)*330,505+sin(a)*70)
			var k = 0.5+0.5*sin(t*6.0+i*1.7)
			draw_colored_polygon(UIKit.star_points(p,6+10*k,2.2,4,t),Color(1,0.97,0.8,k*(1.0-title_out)))

func draw_close() -> void:
	# Curtains draw slowly shut, leaving a gap the results card rises through.
	var shut = smooth(span(1.1,2.7))
	var leave = smooth(span(length-0.6,length))
	draw_curtain(-1,1.0-shut*0.93,leave)
	draw_curtain(1,1.0-shut*0.93,leave)
	draw_valance(out_back(span(0.2,0.7),1.3)*(1.0-leave))
	var dusk = smooth(span(0.0,1.0))
	var fade = 1.0-smooth(span(length-0.5,length))
	# Dusk: indigo sky from the top melting into warm sunset at the bottom.
	var top = Color(0.10,0.09,0.26,0.72*dusk*fade)
	var mid = Color(0.36,0.20,0.40,0.42*dusk*fade)
	var low = Color(0.98,0.55,0.32,0.22*dusk*fade)
	var r = Rect2(-bleed,Vector2(1600,900)+bleed*2)
	draw_polygon(PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),Vector2(r.end.x,450),Vector2(r.position.x,450)]),PackedColorArray([top,top,mid,mid]))
	draw_polygon(PackedVector2Array([Vector2(r.position.x,450),Vector2(r.end.x,450),r.end,Vector2(r.position.x,r.end.y)]),PackedColorArray([mid,mid,low,low]))
	for s in stars:
		var k = smooth(span(0.3+s.d,0.9+s.d))*fade
		if k <= 0.0: continue
		var tw = 0.55+0.45*sin(t*4.0+s.ph)
		draw_colored_polygon(UIKit.star_points(s.p,s.s*tw*k,s.s*0.25,4,0.0),Color(1,0.96,0.82,k*tw))
	# Crescent moon rising with a soft halo.
	var rise = out_cubic(span(0.1,1.4))
	var mp = Vector2(1120,lerpf(560,190,rise))
	for i in range(5): draw_circle(mp,90+i*28,Color(1,0.93,0.7,0.05*rise*fade))
	draw_crescent(mp,62,Color(1,0.95,0.78,rise*fade))
	for f in flies:
		var k = smooth(span(0.6,1.4))*fade
		var p = f.p+Vector2(sin(t*f.sp+f.ph)*40,cos(t*f.sp*1.3+f.ph)*26)
		var glow = 0.5+0.5*sin(t*3.0+f.ph*2.0)
		draw_circle(p,14,Color(1,0.9,0.4,0.12*glow*k))
		draw_circle(p,4,Color(1,0.95,0.6,0.9*glow*k))
	var drop = out_back(span(0.0,0.5),1.2)
	var lift = in_cubic(span(length-0.7,length-0.2))
	var swing = 0.0
	if t > 0.2: swing = sin((t-0.2)*6.0)*0.2*exp(-(t-0.2)*2.2)
	if t > 0.7: swing += sin((t-0.7)*8.0)*0.1*exp(-(t-0.7)*2.8)
	draw_sign(Vector2(800,lerpf(-260.0,240.0,drop)-lift*560.0),swing,span(0.55,0.85),false)
	var title_in = span(1.15,1.9)
	var out = smooth(span(length-0.6,length-0.1))
	if t >= 1.1:
		draw_letters(Vector2(800,500-out*30),title,88,1.0-out,title_in,false,Color("ffe9b8"))
		draw_ribbon(Vector2(800,585-out*30),subtitle,(1.0-out)*smooth(span(1.5,2.0)),out_back(span(1.5,2.0)),Color("8f7ad8"))

# ------------------------------------------------------------------ pieces
## One velvet curtain. `open_k` 0 = closed to the centre, 1 = gathered at
## the side with its hem swept up into a gold tieback.
func draw_curtain(side: int, open_k: float, leave: float) -> void:
	var left = -bleed.x
	var right = 1600.0+bleed.x
	var outer = left if side < 0 else right
	var closed_edge = 800.0+side*6.0
	var open_edge = outer-side*(170.0+bleed.x*0.2)
	var inner = lerpf(closed_edge,open_edge,open_k)
	inner = lerpf(inner,outer-side*20.0,leave)
	var top = -bleed.y-10.0+leave*-60.0
	var bottom = 900.0+bleed.y
	var strips = 22
	var tie_y = lerpf(bottom,590.0,smooth(open_k))
	for i in range(strips):
		var u0 = float(i)/strips
		var u1 = float(i+1)/strips
		var x0 = lerpf(outer,inner,u0)
		var x1 = lerpf(outer,inner,u1)
		# Folds bunch together near the tieback when open.
		var sway0 = sin(t*1.8+u0*5.0)*4.0*(1.0-open_k)
		var sway1 = sin(t*1.8+u1*5.0)*4.0*(1.0-open_k)
		var hem0 = lerpf(bottom,tie_y,pow(u0,1.6))+sin(u0*PI*strips*0.5)*8.0
		var hem1 = lerpf(bottom,tie_y,pow(u1,1.6))+sin(u1*PI*strips*0.5)*8.0
		var pinch0 = lerpf(0.0,(inner-outer)*0.55*u0,smooth(open_k))*0.0
		var shade0 = 0.5+0.5*cos(u0*PI*strips*0.5)
		var shade1 = 0.5+0.5*cos(u1*PI*strips*0.5)
		var c0 = VELVET_DARK.lerp(VELVET,shade0)
		var c1 = VELVET_DARK.lerp(VELVET,shade1)
		var hi0 = c0.lightened(0.12)
		var hi1 = c1.lightened(0.12)
		draw_polygon(PackedVector2Array([Vector2(x0+pinch0,top),Vector2(x1,top),Vector2(x1+sway1,hem1),Vector2(x0+sway0,hem0)]),PackedColorArray([hi0,hi1,c1.darkened(0.25),c0.darkened(0.25)]))
	# Gold braid on the leading edge and a fringe along the hem.
	var edge_pts = PackedVector2Array()
	for k in range(13):
		var y = lerpf(top,tie_y,k/12.0)
		edge_pts.append(Vector2(inner+sin(t*1.8+5.0)*4.0*(1.0-open_k)+side*2.0,y))
	draw_polyline(edge_pts,UIKit.COCOA,11,true)
	draw_polyline(edge_pts,GOLD,7,true)
	draw_polyline(edge_pts,Color(1,0.95,0.75,0.8),2,true)
	for k in range(26):
		var u = k/25.0
		var x = lerpf(outer,inner,u)
		var y = lerpf(bottom,tie_y,pow(u,1.6))+sin(u*PI*strips*0.5)*8.0
		draw_line(Vector2(x,y-2),Vector2(x+sin(t*3.0+k)*2.0,y+16),GOLD_DEEP,4,true)
		draw_circle(Vector2(x+sin(t*3.0+k)*2.0,y+17),4,GOLD)
	if open_k > 0.3:
		var tp = Vector2(inner-side*10.0,tie_y)
		UIKit.inked_circle(self,tp,16*smooth((open_k-0.3)/0.7),GOLD,3)
		draw_line(tp,tp+Vector2(-side*6,40),GOLD_DEEP,6,true)
		draw_circle(tp+Vector2(-side*6,46),9,GOLD)

## Striped awning band across the top with a scalloped hem.
func draw_valance(k: float) -> void:
	if k <= 0.001: return
	var h = 92.0
	var y0 = -bleed.y-h+(h+bleed.y)*k
	var x0 = -bleed.x
	var w = 1600.0+bleed.x*2
	var stripe = 64.0
	var n = int(ceil(w/stripe))
	for i in range(n):
		var x = x0+i*stripe
		var col = Color("f590a0") if i%2 == 0 else Color("fff4e2")
		draw_rect(Rect2(x,-bleed.y-200,stripe,y0+h+bleed.y+200),col)
		var c = Vector2(x+stripe*0.5,y0+h)
		var pts = PackedVector2Array()
		for j in range(13):
			var a = PI*j/12.0
			pts.append(c+Vector2(cos(a)*stripe*0.5,sin(a)*24))
		draw_colored_polygon(pts,col)
		var rim = PackedVector2Array()
		for j in range(13):
			var a = PI*j/12.0
			rim.append(c+Vector2(cos(a)*stripe*0.5,sin(a)*24))
		draw_polyline(rim,UIKit.COCOA,4,true)
	draw_rect(Rect2(x0,y0+h-10,w,10),Color(0,0,0,0.12))

## Pennant string, two swags across the stage.
func draw_bunting(k: float) -> void:
	if k <= 0.001: return
	for row in range(2):
		var y_top = -40.0+k*(140.0+row*24.0)
		var ax = -bleed.x if row == 0 else 800.0
		var bx = 800.0 if row == 0 else 1600.0+bleed.x
		var sag = 70.0
		var prev = Vector2.ZERO
		var line = PackedVector2Array()
		for j in range(25):
			var u = j/24.0
			line.append(Vector2(lerpf(ax,bx,u),y_top+sag*(1.0-pow(2.0*u-1.0,2))))
		draw_polyline(line,UIKit.COCOA,3,true)
		for j in range(1,12):
			var u = j/12.0
			var p = Vector2(lerpf(ax,bx,u),y_top+sag*(1.0-pow(2.0*u-1.0,2)))
			var flutter = sin(t*5.0+j*1.3+row)*0.12
			var tri = PackedVector2Array([p+Vector2(-20,0),p+Vector2(20,0),p+Vector2(0,44).rotated(flutter)])
			UIKit.inked_polygon(self,tri,CONFETTI[(j+row*3)%CONFETTI.size()],2.5)

## Hanging wooden sign on two ropes. `flip_k` turns it over on its vertical
## axis: the back ("準備中"/"OPEN") until halfway, the front after.
func draw_sign(pos: Vector2, swing: float, flip_k: float, opening: bool) -> void:
	var w = 430.0
	var h = 170.0
	var c = cos(flip_k*PI)
	var sx = maxf(0.04,absf(c))
	var front = flip_k >= 0.5
	draw_set_transform(pos,swing,Vector2.ONE)
	# Ropes go up off screen from two eyelets.
	for side in [-1,1]:
		var eye = Vector2(side*w*0.32*sx,-h*0.5)
		draw_line(eye,Vector2(side*90,-pos.y-bleed.y-40),UIKit.COCOA,7,true)
		draw_line(eye,Vector2(side*90,-pos.y-bleed.y-40),Color("d9b07a"),3.5,true)
	draw_set_transform(pos,swing,Vector2(sx,1))
	var r = Rect2(-w*0.5,-h*0.5,w,h)
	UIKit.soft_shadow(self,r,26,1.2,10)
	var wood = Color("e9b27a") if front else Color("c9946a")
	draw_style_box(UIKit.box(UIKit.COCOA,30),r.grow(5))
	draw_style_box(UIKit.box(wood,26),r)
	for g in range(4):
		var gy = r.position.y+30+g*34
		draw_line(Vector2(r.position.x+22,gy),Vector2(r.end.x-22,gy+sin(g*2.1)*3),Color(UIKit.COCOA,0.14),2.5,true)
	draw_style_box(UIKit.box(Color(0,0,0,0),20,Color(1,0.95,0.85,0.55),3),r.grow(-12))
	for side in [-1,1]: UIKit.inked_circle(self,Vector2(side*w*0.32,-h*0.5+14),8,GOLD,2.5)
	var f = UIKit.bold()
	var big: String
	var small: String
	var col: Color
	if opening:
		big = "OPEN" if front else "CLOSED"
		small = "營業中" if front else "準備中"
		col = Color("f36f9f") if front else Color("8b6b58")
	else:
		big = "CLOSED" if front else "OPEN"
		small = "打烊囉" if front else "營業中"
		col = Color("7a6ad0") if front else Color("f36f9f")
	var bs = 74 if big.length() <= 4 else 62
	var bw = f.get_string_size(big,HORIZONTAL_ALIGNMENT_LEFT,-1,bs).x
	draw_string_outline(f,Vector2(-bw*0.5,14),big,HORIZONTAL_ALIGNMENT_LEFT,-1,bs,14,UIKit.COCOA)
	draw_string(f,Vector2(-bw*0.5,14),big,HORIZONTAL_ALIGNMENT_LEFT,-1,bs,col)
	draw_string(f,Vector2(-bw*0.5+4,10),big,HORIZONTAL_ALIGNMENT_LEFT,-1,bs,Color(1,1,1,0.0))
	var sw = f.get_string_size(small,HORIZONTAL_ALIGNMENT_LEFT,-1,30).x
	draw_string_outline(f,Vector2(-sw*0.5,62),small,HORIZONTAL_ALIGNMENT_LEFT,-1,30,8,UIKit.COCOA)
	draw_string(f,Vector2(-sw*0.5,62),small,HORIZONTAL_ALIGNMENT_LEFT,-1,30,UIKit.CREAM)
	# Little hearts either side of the word.
	for side in [-1,1]:
		var hp = Vector2(side*(bw*0.5+34),-6)
		UIKit.inked_polygon(self,UIKit.heart_points(hp,22),col.lightened(0.15),2.5)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func draw_sunburst(c: Vector2, radius: float, alpha: float, spin: float) -> void:
	if radius < 2.0 or alpha <= 0.0: return
	var rays = 20
	for i in range(rays):
		var a0 = spin+TAU*i/rays
		var a1 = a0+TAU/rays*0.5
		var col = Color(1.0,0.86,0.45,alpha) if i%2 == 0 else Color(1.0,0.95,0.8,alpha*0.7)
		draw_polygon(PackedVector2Array([c,c+Vector2(cos(a0),sin(a0))*radius,c+Vector2(cos(a1),sin(a1))*radius]),PackedColorArray([col,Color(col,0.0),Color(col,0.0)]))
	for i in range(6): draw_circle(c,radius*0.08*(6-i)*0.4,Color(1,0.96,0.8,alpha*0.12))

func draw_crescent(c: Vector2, r: float, col: Color) -> void:
	var pts = PackedVector2Array()
	for i in range(33):
		var a = -PI*0.5+PI*i/32.0
		pts.append(c+Vector2(cos(a),sin(a))*r)
	var off = Vector2(-r*0.42,-r*0.12)
	for i in range(32,-1,-1):
		var a = -PI*0.5+PI*i/32.0
		var inner = Vector2(cos(a)*r*0.78,sin(a)*r)
		pts.append(c+inner*Vector2(0.62,1.0)+Vector2(r*0.0,0)+off*0.0+Vector2(-r*0.05,0))
	draw_set_transform(c,-0.35,Vector2.ONE)
	var local = PackedVector2Array()
	for p in pts: local.append(p-c)
	draw_colored_polygon(local,col)
	draw_polyline(local,Color(UIKit.COCOA,col.a*0.6),3,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

## Big candy letters: deep cocoa outline, a gold inner rim and a cream face.
## Each letter pops in on its own beat with an elastic overshoot.
func draw_letters(center: Vector2, text: String, size: int, alpha: float, k: float, bounce: bool, face: Color = Color("fff7e8")) -> void:
	if alpha <= 0.0 or text.is_empty(): return
	var f = UIKit.bold()
	var total = f.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x+(text.length()-1)*8
	var x = center.x-total*0.5
	for i in range(text.length()):
		var ch = text[i]
		var cw = f.get_string_size(ch,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		var lk = clampf(k*text.length()*0.85-i*0.85,0,1)
		if lk <= 0.0:
			x += cw+8
			continue
		var s = out_elastic(lk) if bounce else out_back(lk,1.2)
		var wave = sin(t*5.0-i*0.8)*5.0
		var p = Vector2(x+cw*0.5,center.y+wave)
		draw_set_transform(p,(1.0-lk)*-0.5+sin(t*3.0+i)*0.03,Vector2.ONE*s)
		var o = Vector2(-cw*0.5,size*0.36)
		draw_string(f,o+Vector2(5,8),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(0.2,0.08,0.05,0.35*alpha))
		draw_string_outline(f,o,ch,HORIZONTAL_ALIGNMENT_LEFT,-1,size,22,Color(UIKit.COCOA,alpha))
		draw_string_outline(f,o,ch,HORIZONTAL_ALIGNMENT_LEFT,-1,size,11,Color(GOLD,alpha))
		draw_string(f,o,ch,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(face,alpha))
		# A glint travels across the word.
		var glint = clampf(1.0-absf(fposmod(t*0.8,2.2)-0.3-i*0.12)*4.0,0,1)
		if glint > 0: draw_string(f,o,ch,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(1,1,1,glint*0.7*alpha))
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		x += cw+8

## A satin ribbon that unfurls from its centre.
func draw_ribbon(center: Vector2, text: String, alpha: float, k: float, color: Color = Color("f36f9f")) -> void:
	if alpha <= 0.0 or text.is_empty(): return
	var f = UIKit.bold()
	var tw = f.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,28).x
	var w = (tw+90)*clampf(k,0,1.2)
	var h = 56.0
	var r = Rect2(center-Vector2(w*0.5,h*0.5),Vector2(w,h))
	for side in [-1,1]:
		var tx = center.x+side*(w*0.5+10)
		var tail = PackedVector2Array([Vector2(tx-side*40,center.y-h*0.3),Vector2(tx+side*34,center.y-h*0.3),Vector2(tx+side*18,center.y+h*0.15),Vector2(tx+side*34,center.y+h*0.6),Vector2(tx-side*40,center.y+h*0.6)])
		UIKit.inked_polygon(self,tail,Color(color.darkened(0.25),alpha),3)
	draw_style_box(UIKit.box(Color(UIKit.COCOA,alpha),14),r.grow(4))
	draw_style_box(UIKit.box(Color(color,alpha),12),r)
	draw_rect(Rect2(r.position+Vector2(10,6),Vector2(maxf(0,r.size.x-20),8)),Color(1,1,1,0.25*alpha))
	if k > 0.7:
		var ta = alpha*clampf((k-0.7)/0.3,0,1)
		draw_string_outline(f,center+Vector2(-tw*0.5,10),text,HORIZONTAL_ALIGNMENT_LEFT,-1,28,7,Color(UIKit.COCOA,ta))
		draw_string(f,center+Vector2(-tw*0.5,10),text,HORIZONTAL_ALIGNMENT_LEFT,-1,28,Color(1,0.98,0.92,ta))

## Paper confetti that tumbles: the visible width follows the flip, and the
## colour darkens on the back side.
func draw_confetti() -> void:
	for c in confetti:
		var flip = cos(c.flip)
		var col: Color = c.c if flip > 0 else c.c.darkened(0.28)
		draw_set_transform(c.p,c.r,Vector2(maxf(0.15,absf(flip)),1))
		match c.shape:
			"rect": draw_rect(Rect2(-c.w*0.5,-c.h*0.5,c.w,c.h),col)
			"circle": draw_circle(Vector2.ZERO,c.h*0.7,col)
			"star": draw_colored_polygon(UIKit.star_points(Vector2.ZERO,c.w*0.65,c.w*0.28),col)
			"heart": draw_colored_polygon(UIKit.heart_points(Vector2.ZERO,c.w*1.2),col)
			_: draw_arc(Vector2.ZERO,c.w*0.5,0,PI*1.2,10,col,4,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func draw_sparks() -> void:
	for s in sparks:
		var k = s.life/s.max
		draw_colored_polygon(UIKit.star_points(s.p,s.s*k,s.s*0.2*k,4,t*3.0),Color(1,0.96,0.75,k))
