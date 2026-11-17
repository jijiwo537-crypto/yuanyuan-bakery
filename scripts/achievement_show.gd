class_name AchievementShow
extends Control
## Achievement unlock, staged like a trophy moment:
##  0.00  the screen dims, a light pillar falls from above (snare roll)
##  0.50  a spinning medal slams down: flash, double shockwave, rays (impact)
##  0.65  a ribbon unfurls, the title pops letter by letter, the reason fades in
##  1.20  the star reward pops and its stars fountain into the HUD
##  3.10  the medal shrinks and flies into the trophy button, which bumps
## Medals come in silver, gold and prism depending on the reward.

signal started(achievement: Array, preview: bool)
signal reward_ready(at: Vector2, stars: int)
signal docked

var queue: Array = []
var current: Array = []
var t = 0.0
var length = 3.7
var motion = true
var dock = Vector2(1530,217)
var preview = false
var sparks: Array = []
var fired := {}
const CENTER = Vector2(800,318)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func push(a: Array, is_preview: bool = false) -> void:
	queue.append([a,is_preview])

func busy() -> bool:
	return not current.is_empty()

func tier() -> int:
	var stars = int(current[5])
	return 0 if stars <= 3 else (1 if stars < 10 else 2)

func _process(delta: float) -> void:
	if current.is_empty():
		if queue.is_empty(): return
		var next = queue.pop_front()
		current = next[0]
		preview = next[1]
		t = 0.0
		fired.clear()
		sparks.clear()
		started.emit(current,preview)
	t += delta
	if t >= 0.5 and not fired.has("land"):
		fired.land = true
		for i in range(26):
			var a = randf()*TAU
			sparks.append({"p":CENTER,"v":Vector2(cos(a),sin(a))*randf_range(200,620),"life":randf_range(0.5,1.0),"max":1.0,"s":randf_range(8,18)})
	if t >= 1.2 and not fired.has("reward"):
		fired.reward = true
		reward_ready.emit(CENTER+Vector2(150,150),0 if preview else int(current[5]))
	if t >= length-0.15 and not fired.has("dock"):
		fired.dock = true
		docked.emit()
	for s in sparks:
		s.p += s.v*delta
		s.v *= 1.0-delta*2.5
		s.life -= delta
	sparks = sparks.filter(func(s): return s.life > 0)
	if t >= length:
		current = []
	queue_redraw()

func medal_colors() -> Array:
	match tier():
		0: return [Color("dfe7ef"),Color("a9b6c4"),Color("f6f9fc")]
		1: return [Color("f8c85e"),Color("d08a22"),Color("fff1b8")]
	var h = fposmod(t*0.25,1.0)
	return [Color.from_hsv(h,0.35,1.0),Color.from_hsv(fposmod(h+0.5,1.0),0.5,0.85),Color.from_hsv(fposmod(h+0.15,1.0),0.15,1.0)]

func _draw() -> void:
	if current.is_empty(): return
	var leave = clampf((t-(length-0.6))/0.6,0,1)
	var dim = clampf(t/0.3,0,1)*(1.0-leave)
	draw_rect(Rect2(Vector2(-600,-400),Vector2(2800,1700)),Color(0.08,0.04,0.06,0.58*dim))
	# Light pillar from the top of the screen down to the medal.
	var pillar = clampf(t/0.5,0,1)*(1.0-clampf((t-1.4)/0.8,0,1))
	if pillar > 0.0:
		for i in range(5):
			var w = 60+i*38
			draw_rect(Rect2(CENTER.x-w*0.5,-400,w,CENTER.y+400),Color(1,0.95,0.8,0.05*pillar))
	var cols = medal_colors()
	var main: Color = cols[0]
	# Rotating rays and a soft halo after the landing.
	if t >= 0.5:
		var rk = clampf((t-0.5)/0.4,0,1)*(1.0-leave)
		var rad = 330.0*ShopCeremony.out_cubic(rk)
		for i in range(18):
			if rad < 1.0: break
			var a0 = t*0.5+TAU*i/18.0
			var a1 = a0+TAU/36.0
			var col = Color(main.lightened(0.3),0.33*rk)
			draw_polygon(PackedVector2Array([CENTER,CENTER+Vector2(cos(a0),sin(a0))*rad,CENTER+Vector2(cos(a1),sin(a1))*rad]),PackedColorArray([col,Color(col,0),Color(col,0)]))
		for i in range(6): draw_circle(CENTER,(150-i*20)*rk,Color(1,0.95,0.8,0.05*rk))
		var ring = clampf((t-0.5)/0.5,0,1)
		if ring < 1.0:
			draw_arc(CENTER,80+ring*420,0,TAU,96,Color(1,1,1,(1.0-ring)*0.9),24*(1.0-ring)+2,true)
			draw_arc(CENTER,60+ring*300,0,TAU,96,Color(main,(1.0-ring)*0.8),12*(1.0-ring)+1,true)
		var flash = 1.0-clampf((t-0.5)/0.25,0,1)
		if flash > 0: draw_rect(Rect2(Vector2(-600,-400),Vector2(2800,1700)),Color(1,0.98,0.9,flash*0.4))
	# The medal: drops spinning, slams, wobbles, then docks into the trophy.
	var drop = clampf(t/0.5,0,1)
	var y = lerpf(-200.0,CENTER.y,drop*drop)
	var spin = (1.0-drop)*TAU*2.5
	var sx = absf(cos(spin)) if t < 0.5 else 1.0
	var squash = 1.0
	if t >= 0.5:
		var b = t-0.5
		squash = 1.0+0.25*exp(-b*9.0)*cos(b*30.0)
	var pos = Vector2(CENTER.x,y)
	var scale_k = 1.0
	if leave > 0.0:
		var e = ShopCeremony.in_cubic(leave)
		pos = CENTER.lerp(dock,e)+Vector2(0,-120*sin(e*PI))
		scale_k = lerpf(1.0,0.22,e)
	draw_medal(pos,Vector2(maxf(0.08,sx)*(2.0-squash),squash)*scale_k,cols,sin(t*2.0)*0.05*(1.0-leave))
	for s in sparks:
		var k = s.life/s.max
		if s.s*k < 1.0: continue
		draw_colored_polygon(UIKit.star_points(s.p,s.s*k,s.s*0.22*k,4,t*4.0),Color(1,0.96,0.75,k))
	if leave > 0.6: return
	var ta = 1.0-clampf(leave/0.6,0,1)
	# Ribbon banner with "成就達成！".
	var rib = ShopCeremony.out_back(clampf((t-0.6)/0.35,0,1))
	if rib > 0.0: draw_banner(CENTER+Vector2(0,150),rib,ta,main)
	# Title, letter by letter.
	var f = UIKit.bold()
	var title = str(current[1])
	var tk = clampf((t-0.8)/0.5,0,1)
	if tk > 0.0:
		var fs = 58
		var total = f.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x+(title.length()-1)*4
		var x = 800-total*0.5
		for i in range(title.length()):
			var ch = title[i]
			var cw = f.get_string_size(ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
			var lk = clampf(tk*title.length()*0.8-i*0.8,0,1)
			if lk > 0:
				draw_set_transform(Vector2(x+cw*0.5,CENTER.y+255+sin(t*5.0-i*0.7)*3.0),0,Vector2.ONE*ShopCeremony.out_elastic(lk))
				var o = Vector2(-cw*0.5,fs*0.35)
				draw_string(f,o+Vector2(4,6),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color(0,0,0,0.3*ta))
				draw_string_outline(f,o,ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,18,Color(UIKit.COCOA,ta))
				draw_string_outline(f,o,ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,8,Color(main.lightened(0.2),ta))
				draw_string(f,o,ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color(UIKit.CREAM,ta))
				draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
			x += cw+4
	var dk = clampf((t-1.1)/0.3,0,1)*ta
	if dk > 0.0:
		var desc = str(current[2])
		var dw = f.get_string_size(desc,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x
		draw_string_outline(f,Vector2(800-dw*0.5,CENTER.y+318),desc,HORIZONTAL_ALIGNMENT_LEFT,-1,24,7,Color(UIKit.COCOA,dk))
		draw_string(f,Vector2(800-dw*0.5,CENTER.y+318),desc,HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color(1,0.94,0.82,dk))
	var rk2 = clampf((t-1.2)/0.3,0,1)
	if rk2 > 0.0:
		var reward = "預覽" if preview else "+%d" % int(current[5])
		var rw = f.get_string_size(reward,HORIZONTAL_ALIGNMENT_LEFT,-1,34).x
		var chip = Rect2(CENTER+Vector2(212,122),Vector2(rw+86,56))
		draw_set_transform(chip.get_center(),-0.08,Vector2.ONE*ShopCeremony.out_back(rk2,2.4))
		var local = Rect2(-chip.size*0.5,chip.size)
		draw_style_box(UIKit.box(Color(UIKit.COCOA,ta),30),local.grow(4))
		draw_style_box(UIKit.box(Color(1,0.97,0.9,ta),27),local)
		var tex = IconStudio.tex("star_still")
		if tex: draw_texture_rect(tex,Rect2(local.position+Vector2(-6,-12),Vector2(76,76)),false,Color(1,1,1,ta))
		draw_string_outline(f,local.position+Vector2(70,40),reward,HORIZONTAL_ALIGNMENT_LEFT,-1,34,8,Color(UIKit.COCOA,ta))
		draw_string(f,local.position+Vector2(70,40),reward,HORIZONTAL_ALIGNMENT_LEFT,-1,34,Color("ff8fb3") if not preview else Color("9fd3ea"))
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

## Scalloped medal with a laurel wreath, ribbon tails, a raised star and a
## glint that sweeps across it.
func draw_medal(pos: Vector2, s: Vector2, cols: Array, rot: float) -> void:
	var main: Color = cols[0]
	var deep: Color = cols[1]
	var light: Color = cols[2]
	draw_set_transform(pos,rot,s)
	# Ribbon tails behind.
	for side in [-1,1]:
		var tail = PackedVector2Array([Vector2(side*18,40),Vector2(side*78,40),Vector2(side*92,190),Vector2(side*62,166),Vector2(side*34,196)])
		UIKit.inked_polygon(self,tail,Color("f36f9f") if side < 0 else Color("7ccfaf"),4)
		draw_line(Vector2(side*48,50),Vector2(side*62,172),Color(1,1,1,0.35),5,true)
	# Laurel wreath.
	for side in [-1,1]:
		for i in range(9):
			var a = PI*0.5+side*(0.35+i*0.27)
			var p = Vector2(cos(a),sin(a))*112
			var leaf = PackedVector2Array()
			var dir = Vector2(cos(a+side*PI*0.5),sin(a+side*PI*0.5))
			var nrm = Vector2(-dir.y,dir.x)
			for j in range(9):
				var u = j/8.0
				leaf.append(p+dir*(u-0.5)*44+nrm*sin(u*PI)*12)
			for j in range(8,-1,-1):
				var u = j/8.0
				leaf.append(p+dir*(u-0.5)*44-nrm*sin(u*PI)*12)
			UIKit.inked_polygon(self,leaf,Color("8cc56f") if i%2 == 0 else Color("6fae58"),3)
	# Scalloped rim.
	var rim = PackedVector2Array()
	for i in range(64):
		var a = TAU*i/64.0
		rim.append(Vector2(cos(a),sin(a))*(96.0+(7.0 if i%2 == 0 else 0.0)))
	draw_colored_polygon(rim,UIKit.COCOA)
	draw_circle(Vector2.ZERO,94,deep)
	draw_circle(Vector2.ZERO,86,main)
	for i in range(8): draw_circle(Vector2(-10,-12)*i*0.18,74-i*8,Color(light,0.12))
	draw_arc(Vector2.ZERO,70,0,TAU,64,Color(UIKit.COCOA,0.35),3,true)
	draw_arc(Vector2.ZERO,64,0,TAU,64,Color(1,1,1,0.55),2,true)
	UIKit.inked_polygon(self,UIKit.star_points(Vector2(4,6),52,24),Color(deep,0.6),0)
	UIKit.inked_polygon(self,UIKit.star_points(Vector2.ZERO,52,24),light,4)
	UIKit.inked_polygon(self,UIKit.star_points(Vector2(-6,-8),22,10),Color(1,1,1,0.6),0)
	var g = fposmod(t*0.7,1.8)-0.4
	if g > -0.2 and g < 1.2:
		var x = -90+180*g
		draw_line(Vector2(x+24,-62),Vector2(x-24,62),Color(1,1,1,0.45),14,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func draw_banner(c: Vector2, k: float, a: float, main: Color) -> void:
	var f = UIKit.bold()
	var text = "成就達成！"
	var tw = f.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,30).x
	var w = (tw+120)*k
	var h = 60.0
	var r = Rect2(c-Vector2(w*0.5,h*0.5),Vector2(w,h))
	for side in [-1,1]:
		var tx = c.x+side*(w*0.5+6)
		var tail = PackedVector2Array([Vector2(tx-side*40,c.y-h*0.2),Vector2(tx+side*40,c.y-h*0.2),Vector2(tx+side*22,c.y+h*0.25),Vector2(tx+side*40,c.y+h*0.7),Vector2(tx-side*40,c.y+h*0.7)])
		UIKit.inked_polygon(self,tail,Color(main.darkened(0.3),a),3)
	draw_style_box(UIKit.box(Color(UIKit.COCOA,a),16),r.grow(4))
	draw_style_box(UIKit.box(Color(main.darkened(0.08),a),14),r)
	draw_rect(Rect2(r.position+Vector2(10,6),Vector2(maxf(0,r.size.x-20),9)),Color(1,1,1,0.3*a))
	if k > 0.8:
		draw_string_outline(f,c+Vector2(-tw*0.5,11),text,HORIZONTAL_ALIGNMENT_LEFT,-1,30,8,Color(UIKit.COCOA,a))
		draw_string(f,c+Vector2(-tw*0.5,11),text,HORIZONTAL_ALIGNMENT_LEFT,-1,30,Color(1,0.98,0.92,a))
