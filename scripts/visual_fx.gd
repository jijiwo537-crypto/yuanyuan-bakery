class_name BakeryFX
extends Control
## Screen-space juice, built the way reward feedback is staged in the best
## casual games: anticipation, an impact frame, a spray of physical pickups,
## then a satisfying collection into the HUD where the counter rolls up.
##
##  * burst / sparkle      – confetti (stars, hearts, sprinkles) and twinkles
##  * shockwave / glow     – additive rings and soft light flashes on impact
##  * number_pop           – punchy counting numbers with an icon ("+18 [coin]")
##  * fountain             – coins/stars spurt out, bounce, then get magnetised
##                           into a HUD target one by one (pitch climbing)
##  * fly                  – direct curved flight (kept for simple cases)
##  * dish_pop             – a finished dish bursts out of its station with a
##                           halo, rays and a grade
##  * xp_gain              – blue orbs into a level bar that slides in and fills
##  * level_up             – full-screen LEVEL UP banner

var particles: Array = []
var floaters: Array = []
var flyers: Array = []
var pickups: Array = []
var rings: Array = []
var glows: Array = []
var dishes: Array = []
var ceremony_data: Dictionary = {}
var reduced_motion = false
var glow_layer: Control
var t = 0.0
## XP bar that slides in under the day clock.
var xp_bar := {"show":0.0,"level":1,"k":0.0,"target":0.0,"pulse":0.0,"pos":Vector2(40,112),"gain":0,"badge":0.0}
var level_banner := {}
## Called for every pickup that lands: (icon, index_in_wave, wave_size).
var on_land: Callable
const SPRINKLES = [Color("f590a0"),Color("f8c85e"),Color("7ccfaf"),Color("9fd3ea"),Color("fff7e8")]
const XP_BLUE = Color("8fdcff")

func _ready() -> void:
	glow_layer = Control.new()
	glow_layer.size = size
	glow_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var additive = CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow_layer.material = additive
	glow_layer.show_behind_parent = true
	glow_layer.draw.connect(draw_glow)
	add_child(glow_layer)

# ------------------------------------------------------------------ spawners
func burst(pos: Vector2, color: Color, count: int = 24) -> void:
	if reduced_motion: count = mini(count,5)
	for i in range(count):
		var a = randf()*TAU
		var kind = ["star","heart","sprinkle","dot","sprinkle"][randi()%5]
		var c = color if randf() < 0.5 else SPRINKLES[randi()%SPRINKLES.size()]
		particles.append({"pos":pos,"vel":Vector2(cos(a),sin(a)-0.6)*randf_range(140,420),"life":randf_range(0.9,1.4),"max":1.4,"color":c,"size":randf_range(5,11),"angle":randf()*TAU,"spin":randf_range(-6,6),"kind":kind})

func sparkle(pos: Vector2, count: int = 6) -> void:
	for i in range(count):
		var a = randf()*TAU
		particles.append({"pos":pos+Vector2(cos(a),sin(a))*randf_range(4,30),"vel":Vector2(cos(a),sin(a))*40-Vector2(0,30),"life":0.6,"max":0.6,"color":Color(1,0.95,0.7),"size":randf_range(6,12),"angle":0.0,"spin":2.0,"kind":"twinkle","nogravity":true})

## Expanding ring (additive). Two rings, offset in time, read as a real shock.
func shockwave(pos: Vector2, color: Color, radius: float = 140.0, width: float = 18.0) -> void:
	rings.append({"pos":pos,"r":radius,"life":0.45,"max":0.45,"color":color,"w":width})
	rings.append({"pos":pos,"r":radius*0.65,"life":0.32,"max":0.32,"color":Color(1,1,1),"w":width*0.5,"delay":0.05})

## Soft radial light flash (additive).
func flash_glow(pos: Vector2, color: Color, radius: float = 160.0, life: float = 0.4) -> void:
	glows.append({"pos":pos,"r":radius,"life":life,"max":life,"color":color})

## Spinning starburst of light rays behind an important moment.
func rays(pos: Vector2, color: Color, radius: float = 180.0, life: float = 0.9) -> void:
	glows.append({"pos":pos,"r":radius,"life":life,"max":life,"color":color,"rays":true,"spin":randf()*TAU})

## Picks the candy palette closest to a colour the caller asked for.
static func palette_for(color: Color) -> String:
	if color.s < 0.2: return "cream"
	var h = color.h
	if h > 0.45 and h < 0.72: return "exp"
	if h > 0.72 or h < 0.02: return "pink"
	if h > 0.3 and h <= 0.45: return "mint"
	return "gold"

## `kind` names the word in data/lettering.json, which sets its colours.
func float_text(pos: Vector2, text: String, color: Color = Color("f8c85e"), size_px: int = 30, palette: String = "", kind: String = "") -> PopText:
	var p = PopText.spawn(self,pos,text,maxi(40,int(size_px*1.25)),palette if not palette.is_empty() else palette_for(color),null,0.0,1.5,"",kind)
	p.rise = 50.0
	make_room(p)
	return p

## Words that appear together (a served dish brings coins, EXP, hearts and a
## friendship level at once) would land on top of each other. Each new word
## looks at where the words still on screen will come to rest and, if it
## would cover one, settles just above it instead; near the top of the
## screen it goes below. Every word keeps its own row.
var live_words: Array = []
func rest_rect(p: PopText) -> Rect2:
	var w = p.width+p.px*0.6
	var h = p.px*1.12
	return Rect2(p.origin+Vector2(-w*0.5,-p.rise-h*0.62),Vector2(w,h))

func make_room(p: PopText) -> void:
	live_words = live_words.filter(func(o): return is_instance_valid(o) and not o.is_queued_for_deletion() and o.t < o.life-0.35)
	var mine = rest_rect(p)
	var up = true
	for attempt in range(12):
		var hit: Rect2 = Rect2()
		var found = false
		for o in live_words:
			var r = rest_rect(o)
			if r.intersects(mine):
				hit = r if not found else (hit.merge(r))
				found = true
		if not found: break
		var shift = (hit.position.y-mine.end.y-8.0) if up else (hit.end.y-mine.position.y+8.0)
		if up and mine.position.y+shift < 70.0:
			up = false
			continue
		p.origin.y += shift
		mine.position.y += shift
	p.position = p.origin
	live_words.append(p)

## A number that pops in letter by letter, its digits rolling like a slot
## machine before locking, with the currency icon bouncing in after it.
func number_pop(pos: Vector2, amount: int, color: Color, icon: String = "", size_px: int = 40, prefix: String = "+", suffix: String = "") -> PopText:
	var tex = IconStudio.tex(icon) if icon != "" else null
	var identity = "exp" if suffix.contains("EXP") else ("star" if icon.begins_with("star") else ("pink" if icon.begins_with("heart") else ("gold" if icon.begins_with("coin") else palette_for(color))))
	var kind = {"exp":"exp","star":"star","pink":"heart","gold":"coin"}.get(identity,"")
	var p = PopText.spawn(self,pos,"%s%d%s" % [prefix,amount,suffix],maxi(46,int(size_px*1.28)),identity,tex,0.0 if reduced_motion else 0.4,1.6,"",kind)
	p.rise = 60.0
	make_room(p)
	return p

func ceremony(_title: String, _subtitle: String, _color: Color) -> void:
	pass

## Direct curved flight into a target. `arrive` is called once per icon.
func fly(icon: String, from: Vector2, to: Vector2, count: int, arrive: Callable) -> void:
	if reduced_motion: count = mini(count,2)
	for i in range(count):
		var spread = Vector2(randf_range(-60,60),randf_range(-50,20))
		flyers.append({"icon":icon,"from":from,"mid":from+spread+Vector2(0,-90),"to":to,"t":-i*0.06,"dur":randf_range(0.65,0.85),"arrive":arrive,"size":randf_range(52,64),"spin":randf_range(-1,1)})

## The big one. Pickups spurt out of `from` in a fountain, tumble and bounce
## on an invisible floor, hang for a beat, then get pulled into `to` one after
## another, accelerating. `arrive` is called per pickup as it lands.
func fountain(icon: String, from: Vector2, to: Vector2, count: int, arrive: Callable, size_px: float = 54.0) -> void:
	if reduced_motion:
		fly(icon,from,to,mini(count,2),arrive)
		return
	var wave = []
	for i in range(count):
		var a = -PI*0.5+randf_range(-0.85,0.85)
		var speed = randf_range(420,760)
		var p = {"icon":icon,"pos":from,"vel":Vector2(cos(a)*speed*0.75,sin(a)*speed),"floor":from.y+randf_range(40,95),
			"state":"pop","t":0.0,"wait":0.42+i*0.055,"to":to,"arrive":arrive,"size":size_px*randf_range(0.85,1.1),
			"spin":randf()*TAU,"spin_rate":randf_range(7,13),"bounces":0,"index":i,"count":count,"trail":[]}
		pickups.append(p)
		wave.append(p)
	flash_glow(from,Color(1,0.85,0.4),150,0.35)

## A finished dish bursts out of its station: halo, rays and a grade badge.
func dish_pop(texture: Texture2D, pos: Vector2, caption: String, stars: int, color: Color) -> void:
	dishes.append({"tex":texture,"pos":pos,"t":0.0,"life":1.9,"caption":caption,"stars":stars,"color":color})
	var cap = PopText.spawn(self,pos+Vector2(0,52),caption,70 if stars >= 3 else 58,["mint","orange","gold"][clampi(stars-1,0,2)],null,0.0,1.8,"",["dish_done","dish_good","dish_perfect"][clampi(stars-1,0,2)])
	cap.stagger = 0.06
	cap.rise = 10.0
	rays(pos,Color(1,0.86,0.5),230,1.4)
	flash_glow(pos,Color(1,0.9,0.6),220,0.5)
	shockwave(pos,color,190,22)

## Blue orbs stream into the level bar, which slides in, fills and glows.
func xp_gain(from: Vector2, amount: int, level: int, k_from: float, k_to: float, leveled: bool) -> void:
	# The badge shows the old level until the bar has filled to the end.
	xp_bar.level = level-1 if leveled else level
	if xp_bar.show <= 0.05:
		xp_bar.k = k_from
		xp_bar.gain = 0
	xp_bar.gain += amount
	xp_bar.show = XP_SHOW
	var target: Vector2 = xp_bar.pos+Vector2(96,24)
	var n = clampi(amount/2,3,8)
	var landed = [0]
	number_pop(from+Vector2(0,-30),amount,XP_BLUE,"",34,"+"," EXP")
	for i in range(n):
		var a = randf()*TAU
		pickups.append({"icon":"xp","pos":from,"vel":Vector2(cos(a),sin(a))*randf_range(160,330)-Vector2(0,120),"floor":INF,
			"state":"pop","t":0.0,"wait":0.22+i*0.045,"to":target,"size":18.0,"spin":0.0,"spin_rate":0.0,"bounces":9,"index":i,"count":n,"trail":[],
			"arrive":func():
				landed[0] += 1
				xp_bar.pulse = 1.0
				xp_bar.target = k_to if not leveled else 1.0
				if landed[0] >= n and leveled:
					xp_bar.k = 0.0
					xp_bar.target = k_to
					xp_bar.level = level
					xp_bar.badge = 1.0})

func level_up(level: int) -> void:
	FrameMeter.note("升等")
	level_banner = {"t":0.0,"level":level}
	burst(Vector2(800,330),Color("f8c85e"),80)
	shockwave(Vector2(800,330),Color("f8c85e"),420,30)
	rays(Vector2(800,330),Color(1,0.85,0.45),520,2.2)

# ------------------------------------------------------------------ update
func _process(delta: float) -> void:
	t += delta
	for p in particles:
		p.pos += p.vel*delta
		if not p.has("nogravity"): p.vel.y += 520*delta
		p.vel *= 1.0-delta*1.2
		p.life -= delta
		p.angle += delta*p.spin
	particles = particles.filter(func(p): return p.life > 0)
	for f in floaters:
		f.life -= delta
		var age = f.max-f.life
		f.pos.y -= delta*(90.0*exp(-age*3.0)+12.0)
	floaters = floaters.filter(func(f): return f.life > 0)
	for f in flyers:
		f.t += delta/f.dur
		if f.t >= 1.0 and not f.has("done"):
			f.done = true
			sparkle(f.to,4)
			if f.arrive.is_valid(): f.arrive.call()
	flyers = flyers.filter(func(f): return not f.has("done"))
	step_pickups(delta)
	for r in rings:
		if r.has("delay") and r.delay > 0: r.delay -= delta
		else: r.life -= delta
	rings = rings.filter(func(r): return r.life > 0)
	for g in glows: g.life -= delta
	glows = glows.filter(func(g): return g.life > 0)
	for d in dishes: d.t += delta
	dishes = dishes.filter(func(d): return d.t < d.life)
	xp_bar.show = maxf(0.0,xp_bar.show-delta)
	xp_bar.pulse = maxf(0.0,xp_bar.pulse-delta*3.0)
	xp_bar.badge = maxf(0.0,xp_bar.badge-delta*1.8)
	xp_bar.k = move_toward(xp_bar.k,xp_bar.target,delta*maxf(0.6,absf(xp_bar.target-xp_bar.k)*5.0))
	if not level_banner.is_empty():
		level_banner.t += delta
		if level_banner.t > 2.4: level_banner = {}
	var active = not (particles.is_empty() and floaters.is_empty() and flyers.is_empty() and pickups.is_empty() and rings.is_empty() and glows.is_empty() and dishes.is_empty() and level_banner.is_empty()) or xp_bar.show > 0.0
	if active or get_meta("dirty",true):
		set_meta("dirty",active)
		queue_redraw()
		glow_layer.queue_redraw()

func step_pickups(delta: float) -> void:
	for p in pickups:
		p.t += delta
		p.spin += delta*p.spin_rate
		match p.state:
			"pop":
				p.vel.y += 1500.0*delta
				p.vel.x *= 1.0-delta*1.5
				p.pos += p.vel*delta
				if p.pos.y >= p.floor and p.vel.y > 0:
					p.pos.y = p.floor
					p.bounces += 1
					p.vel.y *= -0.42
					p.vel.x *= 0.6
					if p.bounces >= 2 or absf(p.vel.y) < 80: p.vel = Vector2.ZERO
				if p.t >= p.wait:
					p.state = "fly"
					p.t = 0.0
					p.start = p.pos
					p.ctrl = p.pos+Vector2(randf_range(-120,120),randf_range(-200,-90))
					p.dur = randf_range(0.42,0.55)
			"fly":
				var k = clampf(p.t/p.dur,0,1)
				var e = k*k*(1.6-0.6*k)
				var a = p.start.lerp(p.ctrl,e)
				var b = p.ctrl.lerp(p.to,e)
				p.pos = a.lerp(b,e)
				p.trail.push_front(p.pos)
				if p.trail.size() > 6: p.trail.pop_back()
				if k >= 1.0:
					p.state = "done"
					sparkle(p.to,3)
					rings.append({"pos":p.to,"r":38.0,"life":0.25,"max":0.25,"color":Color(1,0.9,0.5) if p.icon != "xp" else XP_BLUE,"w":8.0})
					if p.arrive.is_valid(): p.arrive.call()
					if on_land.is_valid(): on_land.call(p.icon,p.index,p.count)
	pickups = pickups.filter(func(p): return p.state != "done")

# ------------------------------------------------------------------ draw
func draw_glow() -> void:
	var g = glow_layer
	for gl in glows:
		var k = gl.life/gl.max
		var grow = 1.0-pow(1.0-k,2)
		if gl.has("rays"):
			var n = 16
			var rad = gl.r*(0.6+0.4*(1.0-k))
			var spin = gl.spin+t*0.8
			var a_in = clampf((gl.max-gl.life)*6.0,0,1)
			for i in range(n):
				var a0 = spin+TAU*i/n
				var a1 = a0+TAU/n*0.45
				var col = Color(gl.color,0.35*k*a_in)
				g.draw_polygon(PackedVector2Array([gl.pos,gl.pos+Vector2(cos(a0),sin(a0))*rad,gl.pos+Vector2(cos(a1),sin(a1))*rad]),PackedColorArray([col,Color(col,0),Color(col,0)]))
		else:
			for i in range(6):
				var r = gl.r*(0.3+0.7*(1.0-k*0.4))*(1.0-i*0.14)
				g.draw_circle(gl.pos,r,Color(gl.color,0.07*k*grow))
	for r in rings:
		if r.has("delay") and r.delay > 0: continue
		var k = 1.0-r.life/r.max
		var e = 1.0-pow(1.0-k,3)
		g.draw_arc(r.pos,r.r*(0.2+0.8*e),0,TAU,64,Color(r.color,(1.0-k)*0.9),maxf(1.0,r.w*(1.0-k)),true)
	for p in pickups:
		if p.icon == "xp":
			g.draw_circle(p.pos,16,Color(XP_BLUE,0.25))
			g.draw_circle(p.pos,9,Color(XP_BLUE,0.6))
			for j in range(p.trail.size()):
				g.draw_circle(p.trail[j],8.0*(1.0-j/6.0),Color(XP_BLUE,0.25*(1.0-j/6.0)))
		elif p.state == "fly":
			for j in range(p.trail.size()):
				g.draw_circle(p.trail[j],p.size*0.22*(1.0-j/6.0),Color(1,0.85,0.4,0.22*(1.0-j/6.0)))
	if xp_bar.pulse > 0.0 and xp_bar.show > 0.0:
		var bp: Vector2 = xp_bar.pos
		g.draw_circle(bp+Vector2(30,24),20*xp_bar.pulse+16,Color(XP_BLUE,0.14*xp_bar.pulse))

func _draw() -> void:
	draw_particles()
	draw_pickups()
	for fy in flyers:
		if fy.t < 0: continue
		var k = clampf(fy.t,0,1)
		var e = k*k*(3.0-2.0*k)
		var p = fy.from.lerp(fy.mid,e).lerp(fy.mid.lerp(fy.to,e),e)
		var tex = IconStudio.tex(fy.icon)
		var s = fy.size*(1.0-0.35*e)*(minf(1.0,k*6.0))
		if tex: draw_texture_rect(tex,Rect2(p-Vector2(s,s)*0.5,Vector2(s,s)),false)
	for d in dishes: draw_dish(d)
	draw_floaters()
	draw_xp_bar()
	if not level_banner.is_empty(): draw_level_banner()


func draw_particles() -> void:
	for p in particles:
		var c: Color = p.color
		var fade = minf(p.life*2.5,1)
		c.a = fade
		var s: float = p.size*(0.6+0.4*fade)
		draw_set_transform(p.pos,p.angle,Vector2.ONE)
		match p.kind:
			"star":
				draw_colored_polygon(UIKit.star_points(Vector2.ZERO,s,s*0.45),Color(UIKit.COCOA,c.a))
				draw_colored_polygon(UIKit.star_points(Vector2.ZERO,s*0.7,s*0.3),c)
			"heart":
				draw_colored_polygon(UIKit.heart_points(Vector2.ZERO,s*2.0),Color(UIKit.COCOA,c.a))
				draw_colored_polygon(UIKit.heart_points(Vector2.ZERO,s*1.55),c)
			"sprinkle":
				draw_line(Vector2(-s*0.7,0),Vector2(s*0.7,0),Color(UIKit.COCOA,c.a*0.8),s*0.55+2,true)
				draw_line(Vector2(-s*0.7,0),Vector2(s*0.7,0),c,s*0.55,true)
			"twinkle":
				draw_colored_polygon(UIKit.star_points(Vector2.ZERO,s,s*0.22,4),c)
			_:
				draw_circle(Vector2.ZERO,s*0.5+1.5,Color(UIKit.COCOA,c.a))
				draw_circle(Vector2.ZERO,s*0.5,c)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

## Coins tumble (width follows the spin, like a real coin turning), squash on
## each bounce and shrink slightly as they're pulled into the HUD.
func draw_pickups() -> void:
	for p in pickups:
		if p.icon == "xp":
			draw_circle(p.pos,6,Color(1,1,1,0.95))
			continue
		var tex = IconStudio.tex(p.icon)
		if tex == null: continue
		var s: float = p.size
		var sx = 1.0
		var sy = 1.0
		match p.state:
			"pop":
				var appear = clampf(p.t*8.0,0,1)
				s *= appear
				sx = maxf(0.25,absf(cos(p.spin)))
				if p.vel == Vector2.ZERO: sx = lerpf(sx,1.0,clampf(p.t*3.0,0,1))
			"fly":
				var k = clampf(p.t/p.dur,0,1)
				s *= 1.0-0.4*k
				sx = maxf(0.25,absf(cos(p.spin)))
		draw_set_transform(p.pos,0,Vector2(sx,sy))
		draw_texture_rect(tex,Rect2(-Vector2(s,s)*0.5,Vector2(s,s)),false)
		if sx > 0.85:
			var glint = Color(1,1,1,0.5*(sx-0.85)/0.15)
			draw_colored_polygon(UIKit.star_points(Vector2(-s*0.18,-s*0.2),s*0.16,s*0.04,4),glint)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func draw_floaters() -> void:
	var f = UIKit.bold()
	for fl in floaters:
		var age = fl.max-fl.life
		var a = clampf(minf(age*10.0,fl.life*3.0),0,1)
		# Punch: overshoot to 135%, settle, then shrink away at the end.
		var pop = clampf(age/0.28,0,1)
		var grow = (1.0+0.35*sin(pop*PI))*minf(1.0,pop*2.5+0.2)
		if fl.life < 0.25: grow *= 0.7+1.2*fl.life
		var text: String = fl.text
		if int(fl.count) >= 0:
			var roll = int(round(float(fl.count)*clampf(age/0.45,0,1)))
			text = "%s%d%s" % [fl.prefix,roll,fl.text]
		var fs: int = fl.size
		var sz = f.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs)
		var icon_w = fs*1.25 if fl.icon != "" else 0.0
		var total = sz.x+icon_w
		draw_set_transform(fl.pos,sin(age*14.0)*0.05*exp(-age*4.0),Vector2.ONE*grow)
		var o = Vector2(-total*0.5,fs*0.35)
		draw_string(f,o+Vector2(3,5),text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color(0.2,0.08,0.05,0.35*a))
		draw_string_outline(f,o,text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,maxi(8,fs/3),Color(UIKit.COCOA,a))
		draw_string_outline(f,o,text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,maxi(3,fs/9),Color(fl.color.lightened(0.45),a))
		draw_string(f,o,text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color(fl.color,a))
		# Top half highlight band, like a glossy candy sticker.
		draw_string(f,o+Vector2(0,-1),text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color(1,1,1,0.18*a))
		if fl.icon != "":
			var tex = IconStudio.tex(fl.icon)
			if tex: draw_texture_rect(tex,Rect2(Vector2(o.x+sz.x+fs*0.05,-fs*0.78),Vector2(fs*1.35,fs*1.35)),false,Color(1,1,1,a))
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func draw_dish(d: Dictionary) -> void:
	var k = clampf(d.t/0.45,0,1)
	var s = ShopCeremony.out_elastic(k)
	var leave = clampf((d.t-(d.life-0.35))/0.35,0,1)
	var p: Vector2 = d.pos+Vector2(0,-70*ShopCeremony.out_cubic(k)-leave*40)
	var a = 1.0-leave
	draw_set_transform(p,sin(d.t*3.0)*0.06,Vector2.ONE*s*(1.0-leave*0.4))
	draw_circle(Vector2.ZERO,70,Color(1,0.96,0.85,0.55*a))
	draw_arc(Vector2.ZERO,70,0,TAU,48,Color(UIKit.COCOA,0.6*a),4,true)
	draw_arc(Vector2.ZERO,62,0,TAU,48,Color(d.color,0.9*a),5,true)
	if d.tex: draw_texture_rect(d.tex,Rect2(-Vector2(80,84),Vector2(160,160)),false,Color(1,1,1,a))
	for i in range(3):
		var lit = i < int(d.stars)
		var sk = clampf((d.t-0.35-i*0.12)/0.25,0,1)
		if sk <= 0: continue
		var sp = Vector2((i-1)*46,-96-(10 if i == 1 else 0))
		var ss = ShopCeremony.out_back(sk,2.2)*(24 if lit else 18)
		UIKit.inked_polygon(self,UIKit.star_points(sp,ss,ss*0.48),Color("f8c85e") if lit else Color(0.85,0.8,0.72,a),3)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

## Level bar under the day clock, built from the same cream pill as the rest
## of the HUD: a level medal on the left, a recessed track that fills with a
## glossy blue ribbon, and the points just earned on the right.
const XP_SHOW = 2.8
func draw_xp_bar() -> void:
	if xp_bar.show <= 0.0: return
	var slide = clampf(minf((XP_SHOW-xp_bar.show)*5.0,xp_bar.show*4.0),0,1)
	var e = ShopCeremony.out_back(slide,1.3)
	var base: Vector2 = xp_bar.pos+Vector2(-400*(1.0-e),0)
	var body = Rect2(base+Vector2(30,3),Vector2(304,42))
	UIKit.hud_pill(self,body)
	var k = clampf(xp_bar.k,0,1)
	var f = UIKit.display()
	# Points earned, right-aligned inside the pill.
	var gain = "+%d" % int(xp_bar.gain)
	var gw = f.get_string_size(gain,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
	var tag_w = f.get_string_size("EXP",HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
	var right = body.end.x-18
	draw_string(f,Vector2(right-tag_w,body.position.y+28),"EXP",HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("5b9bd0"))
	draw_string(f,Vector2(right-tag_w-5-gw,body.position.y+29),gain,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color("2f7fc9"))
	# Recessed track.
	var track = Rect2(Vector2(body.position.x+44,body.position.y+14),Vector2(right-tag_w-gw-18-(body.position.x+44),14))
	draw_style_box(UIKit.box(Color("cdb894"),9),track.grow(2))
	draw_style_box(UIKit.box(Color("efe1c6"),7),track)
	draw_style_box(UIKit.box(Color(0.35,0.2,0.1,0.10),7),Rect2(track.position,Vector2(track.size.x,6)))
	if k > 0.0:
		var fw = maxf(track.size.y,track.size.x*k)
		var fill = Rect2(track.position,Vector2(fw,track.size.y))
		draw_style_box(UIKit.box(Color("3d98ef"),7),fill)
		draw_style_box(UIKit.box(Color("6fcaff"),6),Rect2(fill.position+Vector2(1,1),Vector2(fw-2,track.size.y*0.58)))
		draw_style_box(UIKit.box(Color(1,1,1,0.6),2),Rect2(fill.position+Vector2(5,2.5),Vector2(maxf(0,fw-10),3)))
		var sheen = fposmod(t*1.1,1.7)-0.2
		if sheen > 0.0 and sheen < 1.0 and fw > 30.0:
			var x = fill.position.x+6+(fw-22)*sheen
			draw_colored_polygon(PackedVector2Array([Vector2(x,fill.position.y+1),Vector2(x+9,fill.position.y+1),Vector2(x+3,fill.end.y-1),Vector2(x-6,fill.end.y-1)]),Color(1,1,1,0.4))
		# Bright head on the ribbon while it is still filling.
		if absf(xp_bar.target-xp_bar.k) > 0.004 or xp_bar.pulse > 0.0:
			var head = Vector2(fill.end.x-2,fill.get_center().y)
			draw_circle(head,7+3*xp_bar.pulse,Color(1,1,1,0.55),true,-1,true)
			draw_colored_polygon(UIKit.star_points(head,9+5*xp_bar.pulse,2.2,4,0.0),Color(1,1,1,0.95))
	for q in [0.25,0.5,0.75]:
		var qx = track.position.x+track.size.x*q
		draw_line(Vector2(qx,track.position.y+3),Vector2(qx,track.end.y-3),Color(UIKit.COCOA,0.16),1.5)
	# Level medal: scalloped gold rim around a blue enamel face.
	var badge = base+Vector2(30,24)
	var pop = 1.0+0.16*xp_bar.pulse+0.45*sin(minf(1.0,xp_bar.badge)*PI)*xp_bar.badge
	draw_set_transform(badge,-0.06,Vector2.ONE*pop)
	draw_circle(Vector2(0,4),29,Color(0.25,0.12,0.06,0.22),true,-1,true)
	UIKit.inked_polygon(self,UIKit.star_points(Vector2.ZERO,30,26.5,12,t*0.25),Color("ffcf4a"),3.0)
	draw_circle(Vector2.ZERO,22.5,Color("d9941c"),true,-1,true)
	draw_circle(Vector2.ZERO,20,Color("3d98ef"),true,-1,true)
	draw_circle(Vector2(0,-3),17,Color("62bcff"),true,-1,true)
	draw_arc(Vector2.ZERO,17,-PI*0.95,-PI*0.55,10,Color(1,1,1,0.75),3,true)
	var lv = str(xp_bar.level)
	var ls = 26 if lv.length() < 2 else 21
	var w = f.get_string_size(lv,HORIZONTAL_ALIGNMENT_LEFT,-1,ls).x
	draw_string_outline(f,Vector2(-w*0.5,ls*0.36),lv,HORIZONTAL_ALIGNMENT_LEFT,-1,ls,8,Color("17497f"))
	draw_string(f,Vector2(-w*0.5,ls*0.36),lv,HORIZONTAL_ALIGNMENT_LEFT,-1,ls,Color.WHITE)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func draw_level_banner() -> void:
	var bt: float = level_banner.t
	var k = clampf(bt/0.5,0,1)
	var out = clampf((bt-1.9)/0.5,0,1)
	var a = 1.0-out
	var f = UIKit.bold()
	var txt = "LEVEL UP!"
	var fs = 100
	var w = f.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x+(txt.length()-1)*4
	var x = 800-w*0.5
	for i in range(txt.length()):
		var ch = txt[i]
		var cw = f.get_string_size(ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		var lk = clampf(k*txt.length()*0.7-i*0.7,0,1)
		var s = ShopCeremony.out_elastic(lk)
		var y = 330+sin(t*7.0-i*0.6)*8.0-out*40.0
		draw_set_transform(Vector2(x+cw*0.5,y),0,Vector2.ONE*s)
		var col = Color.from_hsv(0.11+0.035*sin(t*3.0+i*0.7),0.62,1.0)
		draw_string(f,Vector2(-cw*0.5+5,fs*0.35+8),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color(0.2,0.08,0.05,0.35*a))
		draw_string_outline(f,Vector2(-cw*0.5,fs*0.35),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,24,Color(UIKit.COCOA,a))
		draw_string_outline(f,Vector2(-cw*0.5,fs*0.35),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,10,Color(1,0.97,0.85,a))
		draw_string(f,Vector2(-cw*0.5,fs*0.35),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color(col,a))
		x += cw+4
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	var sub = "小店升到 Lv.%d" % int(level_banner.level)
	var sw = f.get_string_size(sub,HORIZONTAL_ALIGNMENT_LEFT,-1,34).x
	var sk = clampf((bt-0.4)/0.3,0,1)
	draw_set_transform(Vector2(800,420-out*40),0,Vector2.ONE*ShopCeremony.out_back(sk))
	draw_string_outline(f,Vector2(-sw*0.5,12),sub,HORIZONTAL_ALIGNMENT_LEFT,-1,34,10,Color(UIKit.COCOA,a))
	draw_string(f,Vector2(-sw*0.5,12),sub,HORIZONTAL_ALIGNMENT_LEFT,-1,34,Color(1,0.95,0.8,a))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
