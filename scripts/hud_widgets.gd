class_name HUD
extends RefCounted
## Small animated HUD pieces. Each one draws itself in the UIKit style.


class PaperPanel extends Panel:
	var fill = UIKit.PAPER
	var radius = 26.0
	var stitch = true
	var ink = 3.0
	var shadow = 1.0
	var framed = true
	func _init() -> void:
		add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	func _draw() -> void:
		if framed: UIKit.paper(self,Rect2(Vector2.ZERO,size),radius,fill,ink,stitch,shadow)


## Inner card that sits on paper: lighter cream with a soft inset edge.
class Card extends Panel:
	var fill = UIKit.CREAM
	var accent = Color.TRANSPARENT
	var radius = 18.0
	func _init() -> void:
		add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		mouse_filter = Control.MOUSE_FILTER_PASS
	func _draw() -> void:
		var r = Rect2(Vector2.ZERO,size)
		draw_style_box(UIKit.box(Color(0.42,0.27,0.18,0.30),radius+2),Rect2(Vector2(-2,-2),size+Vector2(4,7)))
		draw_style_box(UIKit.box(fill,radius),r)
		draw_style_box(UIKit.box(Color(1,1,1,0.5),radius-4),Rect2(Vector2(6,4),Vector2(size.x-12,10)))
		if accent.a > 0:
			var bar = UIKit.box(accent,radius)
			bar.corner_radius_top_right = 0
			bar.corner_radius_bottom_right = 0
			draw_style_box(bar,Rect2(Vector2.ZERO,Vector2(9,size.y)))


class Ribbon extends Control:
	var text = ""
	var color = Color("f590a0")
	var font_px = 28
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var h = size.y
		var tail = h*0.62
		var dark = color.darkened(0.3)
		for side in [-1,1]:
			var x0 = 0.0 if side == -1 else size.x
			var poly = PackedVector2Array()
			if side == -1:
				poly = PackedVector2Array([Vector2(x0+tail*1.6,10),Vector2(x0-tail*0.2,10),Vector2(x0+tail*0.4,h*0.5+10),Vector2(x0-tail*0.2,h+10),Vector2(x0+tail*1.6,h+10)])
			else:
				poly = PackedVector2Array([Vector2(x0-tail*1.6,10),Vector2(x0+tail*0.2,10),Vector2(x0-tail*0.4,h*0.5+10),Vector2(x0+tail*0.2,h+10),Vector2(x0-tail*1.6,h+10)])
			UIKit.inked_polygon(self,poly,dark,3.0)
		var band = Rect2(Vector2(tail,0),Vector2(size.x-tail*2,h))
		UIKit.soft_shadow(self,band,8,0.8,6)
		draw_style_box(UIKit.box(UIKit.COCOA,11),band.grow(3))
		draw_style_box(UIKit.box(color,8),band)
		draw_style_box(UIKit.box(Color(1,1,1,0.28),6),Rect2(band.position+Vector2(8,4),Vector2(band.size.x-16,h*0.32)))
		UIKit.dashed_round_rect(self,band.grow(-6),4,Color(1,1,1,0.55),6,4,1.4)
		var f = UIKit.bold()
		var sz = f.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px)
		var pos = Vector2((size.x-sz.x)*0.5,h*0.5+font_px*0.36)
		draw_string_outline(f,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px,9,UIKit.COCOA)
		draw_string(f,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px,UIKit.WHITE)


class LevelBadge extends Control:
	var level = 1
	var t = 0.0
	var glow = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_level(v: int) -> void:
		if v > level and level > 0:
			glow = 1.0
			UIKit.punch(self,0.35,0.7)
		level = v
	func _process(delta: float) -> void:
		t += delta
		glow = maxf(0,glow-delta*0.8)
		queue_redraw()
	func _draw() -> void:
		var c = size*0.5
		var r = minf(size.x,size.y)*0.5-4
		if glow > 0: draw_circle(c,r+12*glow,Color(1,0.9,0.5,0.45*glow))
		var scallop = PackedVector2Array()
		for i in range(72):
			var a = TAU*i/72.0+t*0.15
			scallop.append(c+Vector2(cos(a),sin(a))*(r+2.0*sin(a*12.0)))
		draw_circle(c+Vector2(0,5),r+2,Color(0.12,0.06,0.03,0.22))
		UIKit.inked_polygon(self,scallop,Color("f8c85e"),3.0)
		UIKit.inked_circle(self,c,r*0.74,Color("3e8278"),2.5)
		draw_arc(c,r*0.6,-PI*0.9,-PI*0.35,16,Color(1,1,1,0.35),3,true)
		var f = UIKit.bold()
		var lv = str(level)
		var fs = int(r*0.95)
		var sz = f.get_string_size(lv,HORIZONTAL_ALIGNMENT_LEFT,-1,fs)
		var pos = c+Vector2(-sz.x*0.5,fs*0.48)
		draw_string_outline(f,pos,lv,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,7,UIKit.COCOA)
		draw_string(f,pos,lv,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,UIKit.WHITE)
		var tag = "Lv"
		var tsz = f.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,13)
		var tpos = c+Vector2(-tsz.x*0.5,-r*0.38)
		draw_string_outline(f,tpos,tag,HORIZONTAL_ALIGNMENT_LEFT,-1,13,4,UIKit.COCOA)
		draw_string(f,tpos,tag,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("fde3a8"))


## Cream pill with a 3D icon bulging out of its left end and a rolling number.
class CurrencyPill extends Control:
	var icon = "coin"
	var value = 0
	var shown = -1.0
	var t = 0.0
	var gain = 0
	var gain_t = 0.0
	var wiggle = 0.0
	## Amount still travelling as flying icons; the counter waits for it.
	var hold = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_value(v: int, animate: bool = true) -> void:
		if shown < 0 or not animate: shown = v
		elif v > value and hold <= 0.0: bump(v-value)
		value = v
	## The amount arrived with flying icons: count up and bounce.
	func bump(amount: int) -> void:
		gain = amount
		gain_t = 1.0
		wiggle = 1.0
	func _process(delta: float) -> void:
		t += delta
		var target = value-hold
		if absf(shown-target) > 0.01:
			var step = maxf(absf(target-shown)*delta*5.0,delta*12.0)
			shown = move_toward(shown,target,step)
		gain_t = maxf(0,gain_t-delta*0.9)
		wiggle = maxf(0,wiggle-delta*3.0)
		queue_redraw()
	func _draw() -> void:
		var h = size.y
		var body = Rect2(Vector2(h*0.45,h*0.14),Vector2(size.x-h*0.45,h*0.72))
		UIKit.soft_shadow(self,body,body.size.y*0.5,0.8,5)
		draw_style_box(UIKit.box(UIKit.COCOA,body.size.y*0.5+3),body.grow(3))
		draw_style_box(UIKit.box(Color("efdcbc"),body.size.y*0.5),body)
		draw_style_box(UIKit.box(UIKit.CREAM,body.size.y*0.5),Rect2(body.position,body.size-Vector2(0,3)))
		var f = UIKit.bold()
		var txt = str(int(round(shown)))
		var fs = int(h*0.42)
		var sz = f.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs)
		var counting = absf(shown-(value-hold)) > 0.5
		var pos = Vector2(body.end.x-16-sz.x,body.position.y+body.size.y*0.5+fs*0.36)
		var tc = UIKit.TEXT if not counting else Color("c47a1e")
		draw_set_transform(pos+Vector2(sz.x*0.5,-fs*0.36),0,Vector2.ONE*(1.0+0.15*wiggle))
		draw_string(f,Vector2(-sz.x*0.5,fs*0.36),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,tc)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		var tex = IconStudio.tex(icon+"_still") if icon in ["coin","star"] else IconStudio.tex(icon)
		var s = h*1.08*(1.0+0.18*wiggle)
		if tex: draw_texture_rect(tex,Rect2(Vector2(h*0.5-s*0.5,h*0.5-s*0.52),Vector2(s,s)),false)
		if gain_t > 0 and gain != 0:
			var gs = "+%d" % gain
			var gfs = int(h*0.36)
			var a = minf(1.0,gain_t*2.5)
			var gp = Vector2(body.end.x-f.get_string_size(gs,HORIZONTAL_ALIGNMENT_LEFT,-1,gfs).x-8,h+12+(1.0-gain_t)*10)
			draw_string_outline(f,gp,gs,HORIZONTAL_ALIGNMENT_LEFT,-1,gfs,6,Color(UIKit.COCOA,a))
			draw_string(f,gp,gs,HORIZONTAL_ALIGNMENT_LEFT,-1,gfs,Color(1,0.86,0.4,a))


class MissionTag extends Control:
	var text = ""
	var done = 0
	var total = 6
	var show_pips = true
	var t = 0.0
	var last_done = -1
	var pop = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		t += delta
		if last_done >= 0 and done > last_done: pop = 1.0
		last_done = done
		pop = maxf(0,pop-delta*2.5)
		queue_redraw()
	func _draw() -> void:
		var rect = Rect2(Vector2(10,0),size-Vector2(10,0))
		UIKit.soft_shadow(self,rect,14,0.7,5)
		draw_style_box(UIKit.box(UIKit.COCOA,17),rect.grow(3))
		draw_style_box(UIKit.box(UIKit.CREAM,14),rect)
		# Pin.
		UIKit.inked_circle(self,Vector2(12,size.y*0.5),9,Color("f590a0"),2.5)
		draw_circle(Vector2(10,size.y*0.5-3),3,Color(1,1,1,0.6))
		var f = UIKit.bold()
		draw_string(f,Vector2(32,size.y*0.5+6),text,HORIZONTAL_ALIGNMENT_LEFT,-1,16,UIKit.TEXT)
		if show_pips:
			for i in range(total):
				var p = Vector2(size.x-18-(total-1-i)*20,size.y*0.5)
				var filled = i < done
				var s = 1.0+(0.5*pop if i == done-1 else 0.0)
				var heart = UIKit.heart_points(p,13.0*s)
				if filled: UIKit.inked_polygon(self,heart,Color("f590a0"),2.0)
				else: UIKit.inked_polygon(self,heart,Color("eadcc3"),1.6)


class OpenSign extends Control:
	var t = 0.0
	var subtitle = ""
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		t += delta
		queue_redraw()
	func _draw() -> void:
		var w = 170.0
		var x = (size.x-w)*0.5
		var sway = sin(t*1.4)*0.025
		draw_set_transform(Vector2(size.x*0.5,0),sway,Vector2.ONE)
		draw_line(Vector2(-w*0.3,-6),Vector2(-w*0.36,14),UIKit.COCOA,2.5,true)
		draw_line(Vector2(w*0.3,-6),Vector2(w*0.36,14),UIKit.COCOA,2.5,true)
		var plate = Rect2(Vector2(-w*0.5,12),Vector2(w,40))
		UIKit.candy(self,plate,14,Color("3e8278"),Color("23504a"),5,3,0.8)
		var on = 0.65+0.35*sin(t*3.0)
		draw_circle(plate.position+Vector2(24,20),10*on,Color(0.6,1,0.75,0.35))
		UIKit.inked_circle(self,plate.position+Vector2(24,20),5.5,Color(0.55,0.95,0.68),2)
		UIKit.outlined_text(self,plate.position+Vector2(42,28),"OPEN",21,UIKit.WHITE,UIKit.COCOA,6)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		if not subtitle.is_empty():
			var f = UIKit.bold()
			var sz = f.get_string_size(subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,14)
			var pos = Vector2((size.x-sz.x)*0.5,size.y-4)
			draw_string_outline(f,pos,subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,14,5,Color(UIKit.COCOA,0.75))
			draw_string(f,pos,subtitle,HORIZONTAL_ALIGNMENT_LEFT,-1,14,UIKit.CREAM)


## Fighting-game style combo counter. Each hit punches the number in with a
## skew; higher streaks add chromatic split, speed lines, flames, and from ten
## on the whole thing becomes a living rainbow.
class ComboBanner extends Control:
	var combo = 0
	var remaining = 0.0
	var window = 22.0
	var shown = 0.0
	var t = 0.0
	var pop = 0.0
	var flames: Array = []
	const TITLES = [[2,"NICE"],[4,"GREAT"],[7,"EXCELLENT"],[10,"AMAZING"],[15,"LEGENDARY"],[20,"GODLIKE"]]
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_combo(v: int, left: float, total: float = 22.0) -> void:
		combo = v
		remaining = left
		window = total
	func hit(v: int) -> void:
		combo = v
		pop = 1.0
	func title() -> String:
		var out = ""
		for tt in TITLES:
			if combo >= tt[0]: out = tt[1]
		return out
	func _process(delta: float) -> void:
		t += delta
		shown = move_toward(shown,1.0 if combo >= 2 else 0.0,delta*4.0)
		pop = maxf(0,pop-delta*2.6)
		if combo >= 8 and randf() < delta*(10+combo):
			flames.append({"p":Vector2(randf_range(-150,150),randf_range(10,30)),"life":0.7,"s":randf_range(8,16)})
		for f in flames:
			f.life -= delta
			f.p.y -= delta*90
			f.p.x += sin(t*9+f.s)*delta*20
		flames = flames.filter(func(f): return f.life > 0)
		queue_redraw()
	func rainbow(i: int) -> Color:
		return Color.from_hsv(fposmod(t*0.6+i*0.09,1.0),0.6,1.0)
	func _draw() -> void:
		if shown <= 0.01: return
		var c = Vector2(size.x*0.5,size.y*0.42)
		var tier = clampi(combo/4,0,4)
		var punch = pop*pop
		var s = shown*(1.0+(0.5+0.12*tier)*punch)
		var skew = -0.12*punch
		var shake = Vector2(sin(t*70)*punch*(2+tier*2),cos(t*63)*punch*(2+tier*2))
		var f = UIKit.bold()
		# Speed lines radiate on big hits.
		if tier >= 1 and punch > 0.05:
			for i in range(14+tier*4):
				var a = TAU*i/(14+tier*4)+t
				var r0 = 70+40*(1.0-punch)
				var r1 = r0+40+tier*20
				draw_line(c+Vector2(cos(a),sin(a)*0.5)*r0,c+Vector2(cos(a),sin(a)*0.5)*r1,Color(1,1,1,punch*0.7),3,true)
		for fl in flames:
			var k = fl.life/0.7
			var col = Color(1,0.55+0.4*k,0.2,k*0.8) if combo < 10 else Color.from_hsv(fposmod(fl.s*0.1+t,1.0),0.7,1,k*0.8)
			draw_colored_polygon(UIKit.heart_points(c+fl.p,fl.s*2*k),col)
		draw_set_transform(c+shake,sin(t*2.0)*0.03,Vector2(s,s))
		var num = str(combo)
		var nfs = 54+tier*8
		var nw = f.get_string_size(num,HORIZONTAL_ALIGNMENT_LEFT,-1,nfs).x
		var x = -nw*0.5-20
		var heat = clampf((combo-1)/9.0,0,1)
		var fill = Color("ffe08a").lerp(Color("ff7a9a"),heat)
		# Chromatic split behind the digits from tier 2.
		if tier >= 2:
			draw_string(f,Vector2(x-5,18),num,HORIZONTAL_ALIGNMENT_LEFT,-1,nfs,Color(0.3,0.9,1.0,0.7))
			draw_string(f,Vector2(x+5,22),num,HORIZONTAL_ALIGNMENT_LEFT,-1,nfs,Color(1.0,0.3,0.6,0.7))
		var cx = x
		for i in range(num.length()):
			var ch = num[i]
			var cw = f.get_string_size(ch,HORIZONTAL_ALIGNMENT_LEFT,-1,nfs).x
			var wave = sin(t*8.0+i*1.3)*(4.0 if combo >= 10 else 0.0)
			var col = rainbow(i) if combo >= 10 else fill
			var pos = Vector2(cx+skew*30,20+wave)
			draw_string_outline(f,pos,ch,HORIZONTAL_ALIGNMENT_LEFT,-1,nfs,14,UIKit.COCOA)
			draw_string(f,pos,ch,HORIZONTAL_ALIGNMENT_LEFT,-1,nfs,col)
			cx += cw
		var hits = "HITS"
		draw_string_outline(f,Vector2(cx+6,18),hits,HORIZONTAL_ALIGNMENT_LEFT,-1,22,8,UIKit.COCOA)
		draw_string(f,Vector2(cx+6,18),hits,HORIZONTAL_ALIGNMENT_LEFT,-1,22,UIKit.WHITE)
		var ttl = title()
		if not ttl.is_empty():
			var tfs = 22+tier*3
			var tw = f.get_string_size(ttl,HORIZONTAL_ALIGNMENT_LEFT,-1,tfs).x
			var tx = -tw*0.5
			for i in range(ttl.length()):
				var ch = ttl[i]
				var col = rainbow(i) if combo >= 10 else Color("fff4d0")
				var p = Vector2(tx,-nfs*0.62+sin(t*10+i)*(3.0 if combo >= 7 else 0.0))
				draw_string_outline(f,p,ch,HORIZONTAL_ALIGNMENT_LEFT,-1,tfs,8,UIKit.COCOA)
				draw_string(f,p,ch,HORIZONTAL_ALIGNMENT_LEFT,-1,tfs,col)
				tx += f.get_string_size(ch,HORIZONTAL_ALIGNMENT_LEFT,-1,tfs).x
		var bar = Rect2(Vector2(-110,34),Vector2(220,9))
		draw_style_box(UIKit.box(UIKit.COCOA,6),bar.grow(2.5))
		draw_style_box(UIKit.box(Color("eadcc3"),4.5),bar)
		var k = clampf(remaining/maxf(window,0.1),0,1)
		if k > 0: draw_style_box(UIKit.box(rainbow(0) if combo >= 10 else fill,4.5),Rect2(bar.position,Vector2(bar.size.x*k,bar.size.y)))
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


## Day timer: day number, seconds left, and a sun that travels a track
## from morning to closing time along the bottom of the plate.

## One stitched paper card behind the top-left HUD: shop name, rank chip and
## the experience ribbon on top; the day row and goal row sit inside it.
class ShopCard extends Control:
	var title = "圓圓的甜點店"
	var rank = "初心小店"
	var value = 0.0
	var caption = ""
	var shown = 0.0
	var pulse_t = 0.0
	var t = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func pulse() -> void:
		pulse_t = 1.0
	func _process(delta: float) -> void:
		t += delta
		pulse_t = maxf(0,pulse_t-delta*1.6)
		shown = move_toward(shown,value,maxf(absf(value-shown)*delta*5,delta*8))
		queue_redraw()
	func _draw() -> void:
		var r = Rect2(Vector2(6,6),size-Vector2(12,12))
		UIKit.soft_shadow(self,r,24,0.9,7)
		draw_style_box(UIKit.box(UIKit.COCOA,26),r.grow(3.5))
		draw_style_box(UIKit.box(Color("fff3df"),23),r)
		# Strawberry header band with a scalloped lower edge.
		var head = Rect2(r.position,Vector2(r.size.x,74))
		var band = UIKit.box(Color("f7a3b5"),23)
		band.corner_radius_bottom_left = 0
		band.corner_radius_bottom_right = 0
		draw_style_box(band,head)
		draw_style_box(UIKit.box(Color(1,1,1,0.22),14),Rect2(head.position+Vector2(96,6),Vector2(head.size.x-110,16)))
		var sc = PackedVector2Array()
		var n = 22
		for i in range(n+1):
			var x = head.position.x+head.size.x*float(i)/n
			sc.append(Vector2(x,head.end.y))
		for i in range(n):
			var a = sc[i]
			var b = sc[i+1]
			var mid = (a+b)*0.5
			var arc = PackedVector2Array([a])
			for k in range(1,8):
				var ang = PI*float(k)/8.0
				arc.append(mid+Vector2(-cos(ang)*(b.x-a.x)*0.5,sin(ang)*6.0))
			arc.append(b)
			draw_colored_polygon(arc,Color("f7a3b5"))
		# Stitching all round.
		UIKit.dashed_round_rect(self,r.grow(-7),17,Color(UIKit.COCOA,0.28),7,5,1.6)
		# Section divider between day row and goal row.
		var y = r.position.y+138
		var x = r.position.x+22
		while x < r.end.x-22:
			draw_circle(Vector2(x,y),1.6,Color(UIKit.COCOA,0.25))
			x += 9
		var f = UIKit.bold()
		var tp = r.position+Vector2(98,36)
		draw_string_outline(f,tp,title,HORIZONTAL_ALIGNMENT_LEFT,-1,24,8,UIKit.COCOA)
		draw_string(f,tp,title,HORIZONTAL_ALIGNMENT_LEFT,-1,24,UIKit.WHITE)
		# Rank chip.
		var cw = f.get_string_size(rank,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+22
		var chip = Rect2(Vector2(r.end.x-16-cw,r.position.y+16),Vector2(cw,26))
		draw_style_box(UIKit.box(UIKit.COCOA,13),chip.grow(2))
		draw_style_box(UIKit.box(Color("fff3df"),12),chip)
		draw_string(f,chip.position+Vector2(11,19),rank,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("c0566e"))
		# Experience ribbon: candy stripes that drift, sparkle at the tip.
		var bar = Rect2(r.position+Vector2(100,50),Vector2(r.size.x-118,18))
		draw_style_box(UIKit.box(UIKit.COCOA,10),bar.grow(2.5))
		draw_style_box(UIKit.box(Color("7a4d40"),8),bar)
		var k = clampf(shown/100.0,0,1)
		if k > 0.0:
			var fill = Rect2(bar.position,Vector2(maxf(16,bar.size.x*k),bar.size.y))
			draw_style_box(UIKit.box(Color("ffcf5c").lerp(Color("fff1a8"),pulse_t),8),fill)
			var stripe = fposmod(t*14.0,14.0)
			var sx = fill.position.x-14+stripe
			while sx < fill.end.x-4:
				var a = Vector2(maxf(sx,fill.position.x+3),fill.end.y-3)
				var b = Vector2(minf(sx+8,fill.end.x-3),fill.position.y+3)
				if b.x > a.x: draw_line(a,b,Color(1,1,1,0.28),4)
				sx += 14
			draw_style_box(UIKit.box(Color(1,1,1,0.45),5),Rect2(fill.position+Vector2(5,3),Vector2(fill.size.x-10,4)))
			var tip = Vector2(fill.end.x-4,fill.get_center().y)
			draw_colored_polygon(UIKit.star_points(tip,7+2*sin(t*5),2.5,4),Color(1,1,1,0.9))
		var cap = caption+" EXP"
		var cs = f.get_string_size(cap,HORIZONTAL_ALIGNMENT_LEFT,-1,13)
		var cp = bar.get_center()+Vector2(-cs.x*0.5,5)
		draw_string_outline(f,cp,cap,HORIZONTAL_ALIGNMENT_LEFT,-1,13,4,UIKit.COCOA)
		draw_string(f,cp,cap,HORIZONTAL_ALIGNMENT_LEFT,-1,13,UIKit.WHITE)

class DayClock extends Control:
	var holiday = false
	var day = 1
	var left = 60.0
	var total = 60.0
	var running = false
	var weather = "sunny"
	var t = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		t += delta
		queue_redraw()
	func _draw() -> void:
		var rush = running and left <= 20.0
		var f = UIKit.bold()
		var cy = size.y*0.42
		# DAY capsule (teal, turns strawberry and pulses at rush hour).
		var face = Color("3e8278") if not rush else Color("e2566f").lerp(Color("f590a0"),0.5+0.5*sin(t*10))
		var label = "DAY %d" % day
		var lw = f.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x+30
		var cap = Rect2(Vector2(22,cy-16),Vector2(lw,32))
		UIKit.candy(self,cap,16,face,face.darkened(0.35),3,2.5,0.5)
		draw_string_outline(f,cap.position+Vector2(15,23),label,HORIZONTAL_ALIGNMENT_LEFT,-1,19,6,UIKit.COCOA)
		draw_string(f,cap.position+Vector2(15,23),label,HORIZONTAL_ALIGNMENT_LEFT,-1,19,UIKit.WHITE)
		var x = cap.end.x+10
		# Weather glyph.
		weather_icon(Vector2(x+14,cy),weather)
		x += 36
		for tag in (["假日"] if holiday else [])+(["尖峰 ×1.5"] if rush else []):
			var tw = f.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x+18
			var tr = Rect2(Vector2(x,cy-12),Vector2(tw,24))
			draw_style_box(UIKit.box(UIKit.COCOA,14),tr.grow(2))
			draw_style_box(UIKit.box(Color("f590a0") if tag == "假日" else Color("f8c85e"),12),tr)
			draw_string(f,tr.position+Vector2(9,18),tag,HORIZONTAL_ALIGNMENT_LEFT,-1,14,UIKit.WHITE if tag == "假日" else UIKit.TEXT)
			x += tw+8
		# Clock: little dial plus the time.
		var secs = ("%d:%02d" % [int(ceil(left))/60,int(ceil(left))%60]) if running else ("準備中" if left > 0 else "打烊")
		var fs = 26 if running else 18
		var ss = f.get_string_size(secs,HORIZONTAL_ALIGNMENT_LEFT,-1,fs)
		var sp = Vector2(size.x-26-ss.x,cy+fs*0.36)
		var k = clampf(1.0-left/maxf(total,1.0),0,1)
		var dial = Vector2(sp.x-22,cy)
		UIKit.inked_circle(self,dial,13,Color("fff6e2"),2.4)
		if k > 0.0: draw_arc(dial,7.5,-PI/2,-PI/2+TAU*k,24,Color("f7a3b5") if not rush else Color("e2566f"),5,true)
		draw_line(dial,dial+Vector2(0,-8),UIKit.COCOA,2,true)
		draw_line(dial,dial+Vector2(sin(t*3.0)*6,-cos(t*3.0)*6) if running else dial+Vector2(6,0),UIKit.COCOA,2,true)
		var tcol = UIKit.TEXT if not rush else Color("e2566f")
		draw_string(f,sp,secs,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,tcol)
		# Sky track: dawn → noon → dusk, the sun (then moon) travels along it.
		var track = Rect2(Vector2(26,size.y-14),Vector2(size.x-52,7))
		var steps = 24
		draw_style_box(UIKit.box(UIKit.COCOA,5),track.grow(2))
		for i in range(steps):
			var u = float(i)/steps
			var col = Color("ffd9a0").lerp(Color("9fd3ea"),smoothstep(0.0,0.35,u)).lerp(Color("ffb27a"),smoothstep(0.6,0.85,u)).lerp(Color("6b6aa8"),smoothstep(0.85,1.0,u))
			var seg = Rect2(Vector2(track.position.x+track.size.x*u,track.position.y),Vector2(track.size.x/steps+0.6,track.size.y))
			if u > k: col = col.lerp(Color("d9c8b0"),0.75)
			draw_rect(seg,col)
		var body = Vector2(track.position.x+track.size.x*k,track.get_center().y)
		if k < 0.88:
			for i in range(8):
				var ang = TAU*i/8.0+t*0.8
				draw_line(body+Vector2(cos(ang),sin(ang))*10,body+Vector2(cos(ang),sin(ang))*13,Color("ffb347"),2,true)
			UIKit.inked_circle(self,body,8,Color("ffd76a").lerp(Color("ff9a5c"),k),2)
		else:
			UIKit.inked_circle(self,body,8,Color("fff6d8"),2)
			draw_circle(body+Vector2(4,-3),6,Color("6b6aa8"))

	func weather_icon(c: Vector2, kind: String) -> void:
		match kind:
			"rain":
				UIKit.inked_circle(self,c+Vector2(-4,-3),7,Color("e8eef4"),2)
				UIKit.inked_circle(self,c+Vector2(4,-4),8,Color("e8eef4"),2)
				for i in 3: draw_line(c+Vector2(-6+i*6,6),c+Vector2(-8+i*6,12),Color("6aa7d8"),2.5,true)
			"snow":
				for i in 3:
					var ang = PI*i/3.0
					draw_line(c-Vector2(cos(ang),sin(ang))*10,c+Vector2(cos(ang),sin(ang))*10,Color("8cc4e8"),2.5,true)
				draw_circle(c,3,UIKit.WHITE)
			_:
				for i in range(8):
					var ang = TAU*i/8.0+t*0.5
					draw_line(c+Vector2(cos(ang),sin(ang))*10,c+Vector2(cos(ang),sin(ang))*14,Color("ffb347"),2.5,true)
				UIKit.inked_circle(self,c,8,Color("ffd76a"),2)


## Today's earnings against the one, two and three star goals.
class GoalBar extends Control:
	var earned = 0.0
	var shown = 0.0
	var goals = [100,170,250]
	var lit = [false,false,false]
	var pops = [0.0,0.0,0.0]
	var t = 0.0
	signal star_reached(index: int)
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func reset(g: Array) -> void:
		goals = g
		earned = 0
		shown = 0
		lit = [false,false,false]
	func _process(delta: float) -> void:
		t += delta
		shown = move_toward(shown,earned,maxf(absf(earned-shown)*delta*4,delta*20))
		for i in range(3):
			pops[i] = maxf(0,pops[i]-delta*2)
			if not lit[i] and shown >= goals[i]:
				lit[i] = true
				pops[i] = 1.0
				star_reached.emit(i)
		queue_redraw()
	func _draw() -> void:
		var f = UIKit.bold()
		var top = float(goals[2])
		var bar = Rect2(Vector2(70,size.y*0.5-12),Vector2(size.x-104,16))
		var tex = IconStudio.tex("coin_still")
		if tex: draw_texture_rect(tex,Rect2(Vector2(14,size.y*0.5-30),Vector2(54,54)),false)
		draw_style_box(UIKit.box(UIKit.COCOA,10),bar.grow(2.5))
		draw_style_box(UIKit.box(Color("7a4d40"),8),bar)
		# Notches at each goal split the bar into stages.
		var k = clampf(shown/top,0,1)
		if k > 0:
			var fill = Rect2(bar.position,Vector2(maxf(16,bar.size.x*k),bar.size.y))
			var stage = 0
			for g in goals: if shown >= g: stage += 1
			var col = [Color("f8c85e"),Color("ffb84d"),Color("ff9a6a"),Color("f590a0")][stage]
			draw_style_box(UIKit.box(col,8),fill)
			draw_style_box(UIKit.box(Color(1,1,1,0.45),5),Rect2(fill.position+Vector2(5,3),Vector2(fill.size.x-10,4)))
			var shine = fposmod(t*0.6,1.6)-0.3
			if shine > 0 and shine < 1:
				var sx = fill.position.x+fill.size.x*shine
				draw_line(Vector2(sx-4,fill.end.y-2),Vector2(sx+4,fill.position.y+2),Color(1,1,1,0.6),5)
		var txt = "%d" % int(shown)
		draw_string_outline(f,bar.position+Vector2(9,13),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,14,4,UIKit.COCOA)
		draw_string(f,bar.position+Vector2(9,13),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,14,UIKit.WHITE)
		for i in range(3):
			var x = bar.position.x+bar.size.x*float(goals[i])/top
			var p = Vector2(minf(x,bar.end.x-2),bar.get_center().y)
			if i < 2: draw_line(Vector2(p.x,bar.position.y+2),Vector2(p.x,bar.end.y-2),Color(UIKit.COCOA,0.5),2)
			var s = 1.0+0.8*pops[i]
			var col = Color("f8c85e") if lit[i] else Color("eadcc3")
			if lit[i]:
				draw_circle(p,17*s,Color(1,0.9,0.5,0.25+0.15*sin(t*5+i)))
				for j in range(6):
					var ang = TAU*j/6.0+t*1.2
					draw_line(p+Vector2(cos(ang),sin(ang))*17*s,p+Vector2(cos(ang),sin(ang))*21*s,Color(1,0.85,0.4,0.7),2,true)
			UIKit.inked_polygon(self,UIKit.star_points(p,(14 if i == 2 else 12)*s,(6.4 if i == 2 else 5.5)*s),col,2.2)
			if lit[i]: draw_colored_polygon(UIKit.star_points(p+Vector2(-3,-3),4*s,1.8*s),Color(1,1,1,0.7))
			var g = "%d" % int(goals[i])
			var gw = f.get_string_size(g,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
			var gp = Vector2(p.x-gw*0.5,bar.end.y+19)
			draw_string(f,gp,g,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("c47a1e") if lit[i] else UIKit.TEXT_MUTED)


## Pill toast that springs up from below and drifts away.
class Toast extends Control:
	var text = ""
	var life = 0.0
	var t = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func show_text(v: String) -> void:
		text = v
		life = 3.0
		t = 0.0
	func _process(delta: float) -> void:
		t += delta
		life = maxf(0,life-delta)
		modulate.a = clampf(life/0.4,0,1)
		queue_redraw()
	func _draw() -> void:
		if life <= 0 or text.is_empty(): return
		var f = UIKit.bold()
		var fs = 20
		var tw = f.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		var icon = "coin_still" if "金幣" in text else ("star_still" if ("甜星" in text or "✦" in text) else ("heart" if ("謝謝" in text or "♡" in text) else ""))
		var w = tw+56+(40 if not icon.is_empty() else 0)
		var appear = clampf(t/0.35,0,1)
		var k = 1.0+2.7*pow(appear-1.0,3)+1.7*pow(appear-1.0,2)
		var y = size.y*0.5+(1.0-k)*40
		var rect = Rect2(Vector2((size.x-w)*0.5,y-26),Vector2(w,52))
		draw_set_transform(rect.get_center(),0,Vector2.ONE*(0.85+0.15*k))
		rect.position -= rect.get_center()
		UIKit.soft_shadow(self,rect,26,1.0,6)
		draw_style_box(UIKit.box(UIKit.COCOA,29),rect.grow(3))
		draw_style_box(UIKit.box(Color("efdcbc"),26),rect)
		draw_style_box(UIKit.box(UIKit.CREAM,26),Rect2(rect.position,rect.size-Vector2(0,4)))
		var x = rect.position.x+28
		if not icon.is_empty():
			var tex = IconStudio.tex(icon)
			if tex: draw_texture_rect(tex,Rect2(Vector2(x-12,rect.position.y-6),Vector2(56,56)),false)
			x += 40
		draw_string(f,Vector2(x,rect.position.y+33),text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,UIKit.TEXT)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


class Toggle extends Control:
	signal toggled(on: bool)
	var on = false
	var knob = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		knob = 1.0 if on else 0.0
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			on = not on
			toggled.emit(on)
			accept_event()
	func _process(delta: float) -> void:
		knob = move_toward(knob,1.0 if on else 0.0,delta*6.0)
		queue_redraw()
	func _draw() -> void:
		var r = size.y*0.5
		var e = 1.0-pow(1.0-knob,3)
		var track = Color("d9cfc2").lerp(Color("7ccfaf"),e)
		draw_style_box(UIKit.box(UIKit.COCOA,r+3),Rect2(Vector2(-3,-3),size+Vector2(6,6)))
		draw_style_box(UIKit.box(track.darkened(0.12),r),Rect2(Vector2.ZERO,size))
		draw_style_box(UIKit.box(track,r),Rect2(Vector2(0,3),size-Vector2(0,3)))
		var x = lerpf(r,size.x-r,e)
		draw_circle(Vector2(x,r+3),r-4,Color(0,0,0,0.15))
		UIKit.inked_circle(self,Vector2(x,r),r-5,UIKit.CREAM,2.5)
		draw_circle(Vector2(x-3,r-4),(r-5)*0.35,Color(1,1,1,0.8))


## Five pips showing an upgrade level.
class Pips extends Control:
	var count = 0
	var total = 5
	var color = Color("f8c85e")
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		for i in range(total):
			var p = Vector2(12+i*24,size.y*0.5)
			UIKit.inked_polygon(self,UIKit.star_points(p,10,4.4),color if i < count else Color("eadcc3"),2.0)


## Small info chip: 3D icon + value, e.g. cost, price, time.
class Chip extends Control:
	var icon = ""
	var draw_icon = ""
	var text = ""
	var fill = Color("f6e7cb")
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r = size.y*0.5
		draw_style_box(UIKit.box(fill,r),Rect2(Vector2.ZERO,size))
		draw_style_box(UIKit.box(Color(0,0,0,0),r,Color(0.42,0.27,0.18,0.35),2),Rect2(Vector2.ZERO,size))
		var x = 8.0
		if not icon.is_empty():
			var tex = IconStudio.tex(icon+"_still") if icon in ["coin","star"] else IconStudio.tex(icon)
			if tex: draw_texture_rect(tex,Rect2(Vector2(x-10,-8),Vector2(size.y+16,size.y+16)),false)
			x += size.y+4
		elif not draw_icon.is_empty():
			x += size.y+2
		var f = UIKit.bold()
		draw_string(f,Vector2(x,size.y*0.5+6),text,HORIZONTAL_ALIGNMENT_LEFT,-1,16,UIKit.TEXT)


## Inked colour disc that frames an icon.
class Disc extends Control:
	var color = Color("fde3a8")
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r = minf(size.x,size.y)*0.5-3
		var c = size*0.5
		draw_circle(c+Vector2(0,4),r+3,Color(0.16,0.09,0.05,0.18))
		UIKit.inked_circle(self,c,r,color,3.0)
		draw_circle(c+Vector2(0,-r*0.3),r*0.62,Color(1,1,1,0.25))


## Pulsing notification dot.
class Dot extends Control:
	var t = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		t += delta
		queue_redraw()
	func _draw() -> void:
		var c = size*0.5
		var s = 1.0+0.15*maxf(0,sin(t*5.0))
		UIKit.inked_circle(self,c,8*s,Color("f2566e"),2.5)
		draw_circle(c+Vector2(-2,-2.5),2.4,Color(1,1,1,0.7))


## A large result star that bursts in when earned.
class BigStar extends Control:
	var lit = false
	var t = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		t += delta
		queue_redraw()
	func _draw() -> void:
		var c = size*0.5
		var r = minf(size.x,size.y)*0.46
		if lit:
			for i in range(12):
				var a = TAU*i/12.0+t*0.6
				draw_line(c+Vector2(cos(a),sin(a))*r*0.9,c+Vector2(cos(a),sin(a))*r*1.35,Color(1,0.9,0.5,0.5),4,true)
			draw_circle(c,r*1.05,Color(1,0.92,0.55,0.3+0.1*sin(t*4)))
		UIKit.inked_polygon(self,UIKit.star_points(c+Vector2(0,4),r,r*0.48),Color(0,0,0,0.12),0.01)
		UIKit.inked_polygon(self,UIKit.star_points(c,r,r*0.48),Color("f8c85e") if lit else Color("eadcc3"),4.0)
		if lit: draw_colored_polygon(UIKit.star_points(c+Vector2(-r*0.15,-r*0.2),r*0.35,r*0.16),Color(1,1,1,0.55))


## Floating tag over an upgradable object in the after-hours shop.
class UpgradeBadge extends Control:
	signal chosen
	var title = ""
	var level = 0
	var max_level = 5
	var cost = 0
	var affordable = false
	var maxed = false
	var t = randf()*5.0
	var pop = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			chosen.emit()
			accept_event()
	func celebrate() -> void:
		pop = 1.0
	func _process(delta: float) -> void:
		t += delta
		pop = maxf(0,pop-delta*2)
		queue_redraw()
	func _draw() -> void:
		var bob = sin(t*2.6)*4.0
		var s = 1.0+0.25*pop*pop
		draw_set_transform(Vector2(size.x*0.5,size.y*0.5+bob),0,Vector2.ONE*s)
		var w = size.x
		var r = Rect2(Vector2(-w*0.5,-34),Vector2(w,68))
		var gold = affordable and not maxed
		var glow = 0.5+0.5*sin(t*4.2)
		if gold: draw_style_box(UIKit.box(Color(1,0.8,0.35,0.35*glow),26),r.grow(8+4*glow))
		var frame = Color("f8c85e").lerp(Color("fff1b8"),glow) if gold else UIKit.COCOA
		draw_style_box(UIKit.box(frame,24),r.grow(4))
		draw_style_box(UIKit.box(UIKit.CREAM,21),r)
		var f = UIKit.bold()
		var tw = f.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
		draw_string(f,Vector2(-tw*0.5,-10),title,HORIZONTAL_ALIGNMENT_LEFT,-1,17,UIKit.TEXT)
		var line = "MAX" if maxed else ("Lv.%d" % level if level >= 0 else "")
		if maxed:
			var mw = f.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
			draw_string(f,Vector2(-mw*0.5,18),line,HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("c47a1e"))
		else:
			var tex = IconStudio.tex("coin_still")
			var cs = "%d" % cost
			var cw = f.get_string_size(cs,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
			var x = -(cw+34)*0.5
			if tex: draw_texture_rect(tex,Rect2(Vector2(x-6,0),Vector2(34,34)),false)
			draw_string(f,Vector2(x+28,24),cs,HORIZONTAL_ALIGNMENT_LEFT,-1,18,UIKit.TEXT if affordable else Color("c25a5a"))
		# Bouncing up-arrow promises the next level.
		if not maxed:
			var ay = -52-absf(sin(t*4.0))*8.0
			var col = Color("7ccfaf") if gold else Color("c9b8a8")
			var arrow = PackedVector2Array([Vector2(0,ay-16),Vector2(14,ay),Vector2(6,ay),Vector2(6,ay+12),Vector2(-6,ay+12),Vector2(-6,ay),Vector2(-14,ay)])
			UIKit.inked_polygon(self,arrow,col,2.5)
			if level >= 0:
				var nxt = "Lv.%d → %d" % [level,level+1]
				var nw = f.get_string_size(nxt,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
				draw_string_outline(f,Vector2(20,ay+6),nxt,HORIZONTAL_ALIGNMENT_LEFT,-1,15,5,UIKit.COCOA)
				draw_string(f,Vector2(20,ay+6),nxt,HORIZONTAL_ALIGNMENT_LEFT,-1,15,UIKit.WHITE)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


## Sparkly bubble over a used plate, inviting a tap to tidy up.
class CleanBadge extends Control:
	signal chosen
	var t = randf()*5.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			chosen.emit()
			accept_event()
	func _process(delta: float) -> void:
		t += delta
		queue_redraw()
	func _draw() -> void:
		var c = size*0.5+Vector2(0,sin(t*3.0)*3)
		draw_circle(c+Vector2(0,4),24,Color(0.1,0.05,0.02,0.18))
		UIKit.inked_circle(self,c,21,Color("dff3ff"),3)
		draw_circle(c+Vector2(-6,-7),6,Color(1,1,1,0.8))
		for i in range(3):
			var a = t*1.5+i*TAU/3
			var p = c+Vector2(cos(a),sin(a))*11
			draw_colored_polygon(UIKit.star_points(p,6+2*sin(t*5+i),2.0,4,t),Color(1,0.95,0.6))
		UIKit.inked_polygon(self,PackedVector2Array([c+Vector2(-12,6),c+Vector2(8,-10),c+Vector2(12,-6),c+Vector2(-8,10)]),Color("9fd3ea"),2.0)


## Achievement unlocked: a medal swings in with a shimmer.
class AchievementBanner extends Control:
	var queue: Array = []
	var current = []
	var life = 0.0
	var t = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func push(a: Array) -> void:
		queue.append(a)
	func _process(delta: float) -> void:
		t += delta
		life = maxf(0,life-delta)
		if life <= 0 and not queue.is_empty():
			current = queue.pop_front()
			life = 3.2
			t = 0.0
		queue_redraw()
	func _draw() -> void:
		if life <= 0 or current.is_empty(): return
		var appear = clampf(t/0.4,0,1)
		var k = 1.0+2.7*pow(appear-1.0,3)+1.7*pow(appear-1.0,2)
		modulate.a = clampf(life/0.4,0,1)
		var w = 520.0
		var r = Rect2(Vector2((size.x-w)*0.5,-90+100*k),Vector2(w,92))
		UIKit.soft_shadow(self,r,30,1.0,8)
		draw_style_box(UIKit.box(UIKit.COCOA,33),r.grow(3))
		draw_style_box(UIKit.box(Color("fff4d6"),30),r)
		var sweep = fposmod(t*0.7,1.6)-0.3
		if sweep > 0 and sweep < 1:
			var x = r.position.x+r.size.x*sweep
			draw_colored_polygon(PackedVector2Array([Vector2(x,r.position.y+3),Vector2(x+40,r.position.y+3),Vector2(x+10,r.end.y-3),Vector2(x-30,r.end.y-3)]),Color(1,1,1,0.5))
		var m = r.position+Vector2(52,46)
		var swing = sin(t*6.0)*0.25*exp(-t*1.5)
		draw_set_transform(m,swing,Vector2.ONE)
		for i in range(14):
			var a = TAU*i/14.0+t
			draw_line(Vector2(cos(a),sin(a))*30,Vector2(cos(a),sin(a))*42,Color(1,0.85,0.4,0.6),3,true)
		UIKit.inked_circle(self,Vector2.ZERO,28,Color("f8c85e"),3)
		UIKit.inked_polygon(self,UIKit.star_points(Vector2.ZERO,16,7),Color("fff1b8"),2)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		var f = UIKit.bold()
		draw_string(f,r.position+Vector2(100,32),"成就達成！",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("c47a1e"))
		draw_string(f,r.position+Vector2(100,64),str(current[1]),HORIZONTAL_ALIGNMENT_LEFT,-1,26,UIKit.TEXT)
		var reward = "+%d" % int(current[5])
		var tex = IconStudio.tex("star_still")
		var rw = f.get_string_size(reward,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x
		if tex: draw_texture_rect(tex,Rect2(r.end-Vector2(rw+70,74),Vector2(48,48)),false)
		draw_string_outline(f,r.end-Vector2(rw+22,34),reward,HORIZONTAL_ALIGNMENT_LEFT,-1,24,6,UIKit.COCOA)
		draw_string(f,r.end-Vector2(rw+22,34),reward,HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color("ff8fb3"))
