class_name BakeryFX
extends Control
## Screen-space juice: confetti (stars, hearts, sprinkles, dots), floating
## numbers, and 3D icons that arc into a HUD target.

var particles: Array = []
var floaters: Array = []
var flyers: Array = []
var ceremony_data: Dictionary = {}
var reduced_motion = false
const SPRINKLES = [Color("f590a0"),Color("f8c85e"),Color("7ccfaf"),Color("9fd3ea"),Color("fff7e8")]

func burst(pos: Vector2, color: Color, count: int = 24) -> void:
	if reduced_motion: count = 5
	for i in range(count):
		var a = randf()*TAU
		var kind = ["star","heart","sprinkle","dot","sprinkle"][randi()%5]
		var c = color if randf() < 0.5 else SPRINKLES[randi()%SPRINKLES.size()]
		particles.append({"pos":pos,"vel":Vector2(cos(a),sin(a)-0.6)*randf_range(140,420),"life":randf_range(0.9,1.4),"max":1.4,"color":c,"size":randf_range(5,11),"angle":randf()*TAU,"spin":randf_range(-6,6),"kind":kind})

func sparkle(pos: Vector2, count: int = 6) -> void:
	for i in range(count):
		var a = randf()*TAU
		particles.append({"pos":pos+Vector2(cos(a),sin(a))*randf_range(4,30),"vel":Vector2(cos(a),sin(a))*40-Vector2(0,30),"life":0.6,"max":0.6,"color":Color(1,0.95,0.7),"size":randf_range(6,12),"angle":0.0,"spin":2.0,"kind":"twinkle","nogravity":true})

func float_text(pos: Vector2, text: String, color: Color = Color("f8c85e"), size: int = 30) -> void:
	floaters.append({"pos":pos,"text":text,"color":color,"size":size,"life":1.65,"max":1.65})

func ceremony(title: String, subtitle: String, color: Color) -> void:
	ceremony_data = {"title":title,"subtitle":subtitle,"color":color,"time":0.0}
	burst(size*Vector2(0.5,0.4),color,28)
	sparkle(size*Vector2(0.5,0.4),12)

## Sends `count` icons from `from` to `to` along curved paths. `arrive` is called
## once per icon so the target can tick up in step with the arrivals.
func fly(icon: String, from: Vector2, to: Vector2, count: int, arrive: Callable) -> void:
	if reduced_motion: count = mini(count,2)
	for i in range(count):
		var spread = Vector2(randf_range(-60,60),randf_range(-50,20))
		flyers.append({"icon":icon,"from":from,"mid":from+spread+Vector2(0,-90),"to":to,"t":-i*0.06,"dur":randf_range(0.65,0.85),"arrive":arrive,"size":randf_range(52,64),"spin":randf_range(-1,1)})

func _process(delta: float) -> void:
	if not ceremony_data.is_empty():
		ceremony_data.time += delta
		if ceremony_data.time > 2.3: ceremony_data.clear()
	for p in particles:
		p.pos += p.vel*delta
		if not p.has("nogravity"): p.vel.y += 520*delta
		p.vel *= 1.0-delta*1.2
		p.life -= delta
		p.angle += delta*p.spin
	particles = particles.filter(func(p): return p.life > 0)
	for f in floaters:
		f.life -= delta
		f.pos.y -= delta*55
	floaters = floaters.filter(func(f): return f.life > 0)
	for f in flyers:
		f.t += delta/f.dur
		if f.t >= 1.0 and not f.has("done"):
			f.done = true
			sparkle(f.to,4)
			if f.arrive.is_valid(): f.arrive.call()
	flyers = flyers.filter(func(f): return not f.has("done"))
	if not particles.is_empty() or not floaters.is_empty() or not flyers.is_empty() or not ceremony_data.is_empty(): queue_redraw()
	elif get_meta("dirty",true):
		set_meta("dirty",false)
		queue_redraw()
	if not particles.is_empty() or not floaters.is_empty() or not flyers.is_empty() or not ceremony_data.is_empty(): set_meta("dirty",true)

func _draw() -> void:
	for p in particles:
		var c: Color = p.color
		var fade = minf(p.life*2.5,1)
		c.a = fade
		var s: float = p.size*(0.6+0.4*fade)
		draw_set_transform(p.pos,p.angle,Vector2.ONE)
		match p.kind:
			"star":
				var pts = UIKit.star_points(Vector2.ZERO,s,s*0.45)
				draw_colored_polygon(pts,Color(UIKit.COCOA,c.a))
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
	var f = UIKit.bold()
	for fl in floaters:
		var elapsed = fl.max-fl.life
		var a = clampf(minf(elapsed*7.0,fl.life*2.2),0,1)
		var grow = 0.75+0.25*(1.0-pow(1.0-clampf(elapsed*6.0,0,1),3))
		var sz = f.get_string_size(fl.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fl.size)
		draw_set_transform(fl.pos,0,Vector2.ONE*grow)
		draw_string_outline(f,Vector2(-sz.x*0.5,0),fl.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fl.size,17,Color(fl.color.r,fl.color.g,fl.color.b,a*0.22))
		draw_string_outline(f,Vector2(-sz.x*0.5,0),fl.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fl.size,9,Color(UIKit.COCOA,a))
		draw_string(f,Vector2(-sz.x*0.5,0),fl.text,HORIZONTAL_ALIGNMENT_LEFT,-1,fl.size,Color(fl.color,a))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if not ceremony_data.is_empty():
		var ct: float = ceremony_data.time
		var alpha = minf(1.0,ct*4.0)*minf(1.0,(2.3-ct)*2.0)
		var center = size*Vector2(0.5,0.4)
		var panel = Rect2(center-Vector2(360,92),Vector2(720,184))
		draw_style_box(UIKit.box(Color(0.17,0.10,0.13,0.77*alpha),38),panel)
		for side in [-1,1]:
			var sx = center.x+side*326
			draw_line(Vector2(sx,center.y-49),Vector2(sx,center.y+48),Color(ceremony_data.color,alpha*0.9),3.0,true)
			for j in 4:
				var p = center+Vector2(side*(295+j*18),sin(ct*3.0+j)*33)
				draw_colored_polygon(UIKit.star_points(p,4+j%2*3,2,4),Color(ceremony_data.color,alpha*(0.35+0.15*j)))
		var title: String = ceremony_data.title
		var sub: String = ceremony_data.subtitle
		var tw = f.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,62).x
		var sw = f.get_string_size(sub,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x
		var rise = (1.0-pow(1.0-clampf(ct*3.2,0,1),3))*22.0
		draw_string_outline(f,center+Vector2(-tw/2,-2+rise),title,HORIZONTAL_ALIGNMENT_LEFT,-1,62,11,Color(UIKit.COCOA,alpha))
		draw_string(f,center+Vector2(-tw/2,-2+rise),title,HORIZONTAL_ALIGNMENT_LEFT,-1,62,Color(ceremony_data.color,alpha))
		draw_string(f,center+Vector2(-sw/2,37),sub,HORIZONTAL_ALIGNMENT_LEFT,-1,23,Color(1,0.96,0.84,alpha))
	for fy in flyers:
		if fy.t < 0: continue
		var k = clampf(fy.t,0,1)
		var e = k*k*(3.0-2.0*k)
		var p = fy.from.lerp(fy.mid,e).lerp(fy.mid.lerp(fy.to,e),e)
		var tex = IconStudio.tex(fy.icon)
		var s = fy.size*(1.0-0.35*e)*(minf(1.0,k*6.0))
		if tex: draw_texture_rect(tex,Rect2(p-Vector2(s,s)*0.5,Vector2(s,s)),false)
