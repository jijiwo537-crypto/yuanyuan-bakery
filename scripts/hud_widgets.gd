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
		draw_string_outline(f,pos,text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px,7,UIKit.COCOA)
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
		if wiggle > 0.0 or gain_t > 0.0:
			# Collection glow: a warm halo and a sheen across the pill.
			var glow = maxf(wiggle,gain_t*0.6)
			var tint = Color(1,0.85,0.4) if icon == "coin" else Color(1,0.6,0.8)
			for i in range(4): draw_circle(Vector2(h*0.5,h*0.5),h*(0.55+i*0.12)*(1.0+0.2*glow),Color(tint,0.10*glow))
			var sx = body.position.x+body.size.x*fposmod(t*2.2,1.4)-20
			if sx < body.end.x-10:
				draw_colored_polygon(PackedVector2Array([Vector2(sx,body.position.y+2),Vector2(sx+22,body.position.y+2),Vector2(sx+8,body.end.y-2),Vector2(sx-14,body.end.y-2)]),Color(1,1,1,0.55*glow))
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
	## Combo counter at the top of the screen: a medallion whose rim is the
	## time left to keep the streak, the number in the reward lettering, and a
	## small plaque with the streak's title. A new hit punches the medallion,
	## sends one ring out and a few sparks; the colour climbs with the streak.
	var combo = 0
	var remaining = 0.0
	var window = 22.0
	var shown = 0.0
	var t = 0.0
	var pop = 0.0
	var ring = 1.0
	var sparks: Array = []
	var number: PopText
	var number_value = -1
	const TITLES = [[2,"NICE"],[4,"GREAT"],[7,"EXCELLENT"],[10,"AMAZING"],[15,"LEGENDARY"],[20,"GODLIKE"]]
	## Rim and title colour by streak: honey, strawberry, lilac, then a slow
	## sweep through the hues at PERFECT's vividness from ten hits on.
	const TIER_COLORS = [Color("f8c85e"),Color("f8c85e"),Color("f590a0"),Color("b39dfa")]
	const TIER_PALETTES = ["gold","gold","pink","night"]
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_combo(v: int, left: float, total: float = 22.0) -> void:
		combo = v
		remaining = left
		window = total
	func hit(v: int) -> void:
		combo = v
		pop = 1.0
		ring = 0.0
		var c = medal_center()
		for i in range(7):
			var a = TAU*i/7.0+randf_range(-0.2,0.2)
			sparks.append({"p":c,"v":Vector2(cos(a),sin(a))*randf_range(160,240),"life":0.45,"s":randf_range(7,11)})
	func title() -> String:
		var out = ""
		for tt in TITLES:
			if combo >= tt[0]: out = tt[1]
		return out
	func tier() -> int:
		return 0 if combo < 4 else (2 if combo < 7 else (3 if combo < 10 else 4))
	func color() -> Color:
		if tier() < 4: return TIER_COLORS[tier()]
		return Color.from_hsv(fposmod(0.1+t*0.12,1.0),0.62,0.97)
	func medal_center() -> Vector2:
		return Vector2(size.x*0.5-92,size.y*0.46)
	func _process(delta: float) -> void:
		t += delta
		shown = move_toward(shown,1.0 if combo >= 2 else 0.0,delta*5.0)
		pop = maxf(0,pop-delta*3.2)
		ring = minf(1.0,ring+delta*2.4)
		for sp in sparks:
			sp.life -= delta
			sp.p += sp.v*delta
			sp.v *= 1.0-delta*5.0
		sparks = sparks.filter(func(sp): return sp.life > 0)
		# The number is reward lettering; a new value lands as a new word.
		var want = combo if combo >= 2 else -1
		if want != number_value:
			number_value = want
			if is_instance_valid(number): number.queue_free()
			if want >= 2:
				number = PopText.spawn(self,medal_center(),str(want),58 if want < 10 else (48 if want < 100 else 40),TIER_PALETTES[tier()] if tier() < 4 else "gold",null,0.0,1.0,"candy" if tier() < 4 else "prism")
				number.mode = "hold"
				number.rise = 0.0
				number.wave = 0.0
		if is_instance_valid(number):
			number.visible = shown > 0.02
			number.modulate.a = shown
			number.scale = Vector2.ONE*(shown*(1.0+0.22*pop*pop))
			number.position = medal_center()+Vector2(0,2)
		if shown > 0.0 or not sparks.is_empty(): queue_redraw()
	func _draw() -> void:
		if shown <= 0.01 and sparks.is_empty(): return
		var c = medal_center()
		var col = color()
		var e = ShopCeremony.out_back(shown,1.6)
		var punch = 1.0+0.18*pop*pop
		var r = 44.0
		# Plaque behind the medallion: COMBO and the streak's title.
		var plaque = Rect2(c+Vector2(16,-27),Vector2(186*e,54))
		if plaque.size.x > 30.0:
			UIKit.hud_pill(self,plaque)
			var f = UIKit.bold()
			var x = c.x+r+12
			var a = clampf((shown-0.6)/0.4,0,1)
			draw_string(f,Vector2(x,plaque.position.y+21),"COMBO",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color(UIKit.TEXT_MUTED,a))
			var ttl = title()
			if not ttl.is_empty():
				var fs = 24 if ttl.length() < 8 else 20
				draw_string_outline(f,Vector2(x,plaque.position.y+46),ttl,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,6,Color(UIKit.COCOA,a))
				draw_string(f,Vector2(x,plaque.position.y+46),ttl,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color(col.lightened(0.1),a))
		# Medallion: cream face, cocoa rim, the time left as a coloured arc.
		draw_set_transform(c,0,Vector2.ONE*e*punch)
		draw_circle(Vector2(0,5),r+5,Color(0.16,0.09,0.05,0.25),true,-1,true)
		draw_circle(Vector2.ZERO,r+4,UIKit.COCOA,true,-1,true)
		draw_circle(Vector2.ZERO,r,UIKit.CREAM,true,-1,true)
		draw_arc(Vector2.ZERO,r-6,0,TAU,64,Color("efdcbc"),7,true)
		var k = clampf(remaining/maxf(window,0.1),0,1)
		if k > 0.0: draw_arc(Vector2.ZERO,r-6,-PI*0.5,-PI*0.5+TAU*k,64,col,7,true)
		draw_arc(Vector2.ZERO,r-14,PI*1.05,PI*1.6,16,Color(1,1,1,0.8),3,true)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		# One ring out on every hit.
		if ring < 1.0:
			var q = ShopCeremony.out_cubic(ring)
			draw_arc(c,r+8+q*46,0,TAU,64,Color(col,(1.0-ring)*0.9),maxf(1.0,7.0*(1.0-ring)),true)
		for sp in sparks:
			var kk = sp.life/0.45
			var ss = sp.s*kk
			if ss < 1.0: continue
			draw_colored_polygon(UIKit.star_points(sp.p,ss+2,(ss+2)*0.3,4,0.0),Color(UIKit.COCOA,kk*0.8))
			draw_colored_polygon(UIKit.star_points(sp.p,ss,ss*0.28,4,0.0),Color(col.lightened(0.35),kk))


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
		var h = size.y
		# The level medallion (drawn by LevelBadge) bulges out of the left end.
		var body = Rect2(Vector2(h*0.5,h*0.1),Vector2(size.x-h*0.5,h*0.8))
		UIKit.hud_pill(self,body)
		var f = UIKit.bold()
		var x0 = h*1.12
		draw_string(f,Vector2(x0,body.position.y+body.size.y*0.44),title,HORIZONTAL_ALIGNMENT_LEFT,-1,22,UIKit.TEXT)
		var rw = f.get_string_size(rank,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x
		draw_string(f,Vector2(body.end.x-20-rw,body.position.y+body.size.y*0.42),rank,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("d0708a"))
		var bar = Rect2(Vector2(x0,body.position.y+body.size.y*0.62),Vector2(body.end.x-20-x0,10))
		var fill = UIKit.slim_bar(self,bar,shown/100.0,Color("ffc94d").lerp(Color("fff1a8"),pulse_t))
		if shown > 0.5:
			var tip = Vector2(fill.end.x-3,fill.get_center().y)
			draw_colored_polygon(UIKit.star_points(tip,6+1.5*sin(t*4),2.2,4),Color(1,1,1,0.95))


class DayClock extends Control:
	var holiday = false
	var day = 1
	var left = 60.0
	var total = 60.0
	var running = false
	var weather = "sunny"
	var weekday = "週一"
	var t = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _process(delta: float) -> void:
		t += delta
		queue_redraw()
	func _draw() -> void:
		var h = size.y
		var rush = running and left <= 20.0
		var f = UIKit.bold()
		var body = Rect2(Vector2(h*0.42,h*0.16),Vector2(size.x-h*0.42,h*0.7))
		UIKit.hud_pill(self,body)
		var mid = body.position.y+body.size.y*0.5
		# Tear-off calendar page bulging from the left end, slightly tilted.
		var cal = Rect2(Vector2(-h*0.34,-h*0.4),Vector2(h*0.68,h*0.8))
		draw_set_transform(Vector2(h*0.46,h*0.5),-0.07+sin(t*1.3)*0.015,Vector2.ONE)
		draw_style_box(UIKit.box(Color(0.12,0.06,0.03,0.22),12),Rect2(cal.position+Vector2(2,5),cal.size))
		draw_style_box(UIKit.box(UIKit.COCOA,13),cal.grow(3))
		draw_style_box(UIKit.box(Color("fffaf0"),11),cal)
		var top = UIKit.box(Color("f36f7f") if holiday else Color("3e8278"),11).duplicate()
		top.corner_radius_bottom_left = 0
		top.corner_radius_bottom_right = 0
		var band = Rect2(cal.position,Vector2(cal.size.x,cal.size.y*0.3))
		draw_style_box(top,band)
		draw_line(Vector2(cal.position.x,band.end.y),Vector2(cal.end.x,band.end.y),Color(UIKit.COCOA,0.5),2)
		for side in [-1,1]:
			var ring = Vector2(cal.get_center().x+side*cal.size.x*0.24,cal.position.y+2)
			draw_circle(ring+Vector2(0,3),4.5,Color(0,0,0,0.2))
			draw_line(ring+Vector2(0,-7),ring+Vector2(0,5),Color("c9b38c"),4,true)
			draw_line(ring+Vector2(0,-7),ring+Vector2(0,5),Color("fff3d0"),1.6,true)
		var tag = "DAY"
		var tw = f.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
		draw_string(f,Vector2(-tw*0.5,band.end.y-5),tag,HORIZONTAL_ALIGNMENT_LEFT,-1,12,UIKit.WHITE)
		var num = str(day)
		var ns = 30 if day < 100 else 22
		var nw = f.get_string_size(num,HORIZONTAL_ALIGNMENT_LEFT,-1,ns).x
		draw_string(f,Vector2(-nw*0.5,cal.end.y-9),num,HORIZONTAL_ALIGNMENT_LEFT,-1,ns,UIKit.COCOA)
		# Dog-ear on the page corner.
		draw_colored_polygon(PackedVector2Array([cal.end-Vector2(12,0),cal.end-Vector2(0,12),cal.end]),Color("e9d9bf"))
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		# Weekday and weather, then the state of the day.
		var x = h*1.0
		draw_string(f,Vector2(x,mid-2),weekday,HORIZONTAL_ALIGNMENT_LEFT,-1,20,UIKit.TEXT)
		var ww = f.get_string_size(weekday,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
		weather_icon(Vector2(x+ww+18,mid-8),weather)
		var sub = ("營業中" if not rush else "最後衝刺！") if running else ("準備開店" if left > 0 else "打烊囉")
		if holiday: sub = "假日 · "+sub
		draw_string(f,Vector2(x,mid+19),sub,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("e2566f") if rush else UIKit.TEXT_MUTED)
		# Time with a small progress dial.
		var secs = ("%d:%02d" % [int(ceil(left))/60,int(ceil(left))%60]) if running else "--:--"
		var fs = 27
		var ss = f.get_string_size(secs,HORIZONTAL_ALIGNMENT_LEFT,-1,fs)
		var sx = body.end.x-22-ss.x
		var k = clampf(1.0-left/maxf(total,1.0),0,1)
		var dial = Vector2(sx-22,mid)
		draw_circle(dial,13,Color("efdcbc"))
		if k > 0.0:
			var pie = PackedVector2Array([dial])
			for i in range(int(36*k)+1): pie.append(dial+Vector2(sin(TAU*k*i/maxf(1,int(36*k))),-cos(TAU*k*i/maxf(1,int(36*k))))*13)
			if pie.size() > 2: draw_colored_polygon(pie,Color("e2566f") if rush else Color("f7a3b5"))
		draw_arc(dial,13,0,TAU,32,UIKit.COCOA,2.4,true)
		var hand = TAU*k
		draw_line(dial,dial+Vector2(sin(hand),-cos(hand))*9,UIKit.COCOA,2.4,true)
		draw_circle(dial,2.4,UIKit.COCOA)
		var pulse = 1.0+(0.08*maxf(0,sin(t*10)) if rush else 0.0)
		draw_set_transform(Vector2(sx+ss.x*0.5,mid),0,Vector2.ONE*pulse)
		draw_string(f,Vector2(-ss.x*0.5,fs*0.36),secs,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color("e2566f") if rush else (Color("c47a1e") if running else UIKit.TEXT_MUTED))
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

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
					draw_line(c+Vector2(cos(ang),sin(ang))*8,c+Vector2(cos(ang),sin(ang))*11,Color("ffb347"),2.2,true)
				UIKit.inked_circle(self,c,6,Color("ffd76a"),1.8)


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
		var h = size.y
		var body = Rect2(Vector2(h*0.5,h*0.1),Vector2(size.x-h*0.5,h*0.8))
		UIKit.hud_pill(self,body)
		var f = UIKit.bold()
		var y = body.position.y+body.size.y*0.5
		var txt = "%d" % int(shown)
		var x = h*1.1
		draw_string(f,Vector2(x,y+9),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,24,UIKit.TEXT)
		var top = float(goals[2])
		var bx = x+maxf(58,f.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x+14)
		var bar = Rect2(Vector2(bx,y-6),Vector2(body.end.x-34-bx,12))
		var stage = 0
		for g in goals: if shown >= g: stage += 1
		var fill = UIKit.slim_bar(self,bar,shown/top,[Color("ffc94d"),Color("ffb84d"),Color("ff9a6a"),Color("f590a0")][stage])
		for i in range(3):
			var p = Vector2(bar.position.x+bar.size.x*float(goals[i])/top,y)
			var s = (1.0+0.7*pops[i])*(1.15 if i == 2 else 1.0)
			if lit[i]: draw_circle(p,15*s,Color(1,0.9,0.5,0.3+0.15*sin(t*5+i)))
			UIKit.inked_polygon(self,UIKit.star_points(p,12*s,5.6*s),Color("f8c85e") if lit[i] else Color("f3e7d3"),2.2)
			if lit[i]: draw_colored_polygon(UIKit.star_points(p+Vector2(-2.5,-3),3.5*s,1.6*s),Color(1,1,1,0.75))
		var tex = IconStudio.tex("coin_still")
		var cs = h*1.02
		if tex: draw_texture_rect(tex,Rect2(Vector2(h*0.5-cs*0.5,h*0.5-cs*0.52),Vector2(cs,cs)),false)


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
		var icon = "coin_still" if "金幣" in text else ("star_still" if ("鑽石" in text or "✦" in text) else ("heart" if ("謝謝" in text or "♡" in text) else ""))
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
		# The faceted 3D gem star (same cut and shader family as the diamond).
		var tex = IconStudio.tex("gold_star" if lit else "gold_star_dim")
		if tex:
			var side = r*2.5
			draw_texture_rect(tex,Rect2(c-Vector2(side,side)*0.5,Vector2(side,side)),false,Color(1,1,1,1.0 if lit else 0.75))
			if lit:
				# Twinkles around the gem.
				for i in range(3):
					var a2 = t*1.3+i*2.1
					var p = c+Vector2(cos(a2),sin(a2)*0.8)*r*1.15
					var k = 0.5+0.5*sin(t*5.0+i*1.7)
					draw_colored_polygon(UIKit.star_points(p,r*0.16*k+1.0,r*0.04*k+0.5,4,0.0),Color(1,1,0.9,0.9*k))
		else:
			UIKit.inked_polygon(self,UIKit.star_points(c,r,r*0.48),Color("f8c85e") if lit else Color("eadcc3"),4.0)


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
		draw_style_box(UIKit.box(Color("f4cc77",0.24),37),r.grow(10))
		draw_style_box(UIKit.box(UIKit.COCOA,33),r.grow(3))
		draw_style_box(UIKit.box(Color("fff4d6"),30),r)
		for j in 5:
			var orbit = r.position+Vector2(40+j*112,2+sin(t*2.8+j)*5)
			draw_colored_polygon(UIKit.star_points(orbit,4,1.8,4),Color(1,0.81,0.39,appear*0.8))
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


## One day on the seven-day check-in board: a little ticket with the day
## number, the reward and, once signed, a cocoa stamp. Day 7 is the big
## golden gift card.
class CheckinDay extends Control:
	var day = 1
	var reward: Dictionary = {}
	var status = "future"   # past / today / future
	var big = false
	var t = 0.0
	var stamp = 0.0         # 0..1 stamp animation
	signal tapped
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	func _gui_input(e: InputEvent) -> void:
		if status != "today": return
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			accept_event()
			tapped.emit()
	func _process(delta: float) -> void:
		t += delta
		if status == "today" or big: queue_redraw()
	func sign_now() -> void:
		status = "past"
		var tw = create_tween()
		tw.tween_property(self,"stamp",1.0,0.32).from(0.0).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_method(func(_v): queue_redraw(),0.0,1.0,0.32)
	func _draw() -> void:
		var r = Rect2(Vector2.ZERO,size)
		var today = status == "today"
		var face = Color("fffaf0")
		var lip = Color("e7cfa8")
		if big:
			face = Color("fff1c9")
			lip = Color("e2a948")
		if today:
			face = Color("fff0f2")
			lip = Color("f08aa0")
		if status == "past":
			face = Color("f3ebde")
			lip = Color("d9c7ab")
		# Glow behind today's ticket.
		if today:
			var g = 0.5+0.5*sin(t*3.2)
			draw_style_box(UIKit.box(Color(1.0,0.62,0.72,0.20+0.18*g),26),r.grow(8+3*g))
		if big:
			var c = size*0.5+Vector2(0,10)
			for i in range(14):
				var a = TAU*i/14.0+t*0.35
				var p = PackedVector2Array([c,c+Vector2(cos(a-0.09),sin(a-0.09))*size.y*0.62,c+Vector2(cos(a+0.09),sin(a+0.09))*size.y*0.62])
				draw_colored_polygon(p,Color(1.0,0.86,0.45,0.10))
		UIKit.soft_shadow(self,Rect2(r.position+Vector2(0,4),r.size),22,0.8,5)
		draw_style_box(UIKit.box(UIKit.COCOA,25),Rect2(r.position-Vector2(3,3),r.size+Vector2(6,11)))
		draw_style_box(UIKit.box(lip,22),Rect2(r.position+Vector2(0,5),r.size))
		draw_style_box(UIKit.box(face,22),r)
		# Inner well that holds the reward.
		var well = Rect2(10,54,size.x-20,size.y-66)
		draw_style_box(UIKit.box(Color(1,1,1,0.55) if status != "past" else Color(1,1,1,0.25),16,Color(lip.r,lip.g,lip.b,0.6),2),well)
		# Header band.
		var band = UIKit.box(lip.lerp(Color.WHITE,0.12) if not today else Color("f590a0"),20)
		band.corner_radius_bottom_left = 6
		band.corner_radius_bottom_right = 6
		draw_style_box(band,Rect2(6,6,size.x-12,40))
		var f = UIKit.bold()
		var head = "第 %d 天" % day
		var hw = f.get_string_size(head,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x
		draw_string_outline(f,Vector2((size.x-hw)*0.5,34),head,HORIZONTAL_ALIGNMENT_LEFT,-1,20,5,UIKit.COCOA)
		draw_string(f,Vector2((size.x-hw)*0.5,34),head,HORIZONTAL_ALIGNMENT_LEFT,-1,20,Color.WHITE)
		# Rewards: one icon per kind, stacked.
		var kinds = []
		for k in ["stars","coins","xp"]:
			if int(reward.get(k,0)) > 0: kinds.append(k)
		var icon = 86.0 if big else (66.0 if kinds.size() == 1 else 50.0)
		var top = 58.0
		var area = size.y-top-16
		var step = area/maxf(1,kinds.size())
		for i in range(kinds.size()):
			var k = kinds[i]
			var cy = top+step*(i+0.5)-10
			var tex = IconStudio.tex({"stars":"star_still","coins":"coin_still","xp":"heart"}[k])
			if tex: draw_texture_rect(tex,Rect2(size.x*0.5-icon*0.5,cy-icon*0.5-6,icon,icon),false,Color(1,1,1,0.55) if status == "past" else Color.WHITE)
			var txt = "×%d" % int(reward[k])
			var fs = 26 if big else 21
			var tw = f.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
			var tp = Vector2((size.x-tw)*0.5,cy+icon*0.5+8)
			draw_string_outline(f,tp,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,6,UIKit.COCOA)
			draw_string(f,tp,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color("ffd86b") if k == "coins" else (Color("ffe3ef") if k == "stars" else Color.WHITE))
		if today:
			var hint = "點我簽到"
			var hw2 = f.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
			var bob = sin(t*4.0)*2.0
			var pill = Rect2((size.x-hw2)*0.5-12,size.y-40+bob,hw2+24,28)
			draw_style_box(UIKit.box(Color("f590a0"),14,UIKit.COCOA,2),pill)
			draw_string(f,Vector2(pill.position.x+12,pill.position.y+20),hint,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color.WHITE)
		if status == "past" or stamp > 0:
			var k = stamp if stamp > 0 else 1.0
			var c = size*0.5+Vector2(0,14)
			var s = lerpf(1.8,1.0,k)
			draw_set_transform(c,-0.22,Vector2.ONE*s)
			var col = Color("c0485c",0.85*k)
			draw_arc(Vector2.ZERO,38,0,TAU,40,col,5,true)
			draw_arc(Vector2.ZERO,31,0,TAU,40,col,2,true)
			var w = "已簽"
			var ww = f.get_string_size(w,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x
			draw_string(f,Vector2(-ww*0.5,9),w,HORIZONTAL_ALIGNMENT_LEFT,-1,24,col)
			draw_set_transform(Vector2.ZERO)


## Small pill under the day clock that always shows the next main-story goal.
class QuestTracker extends Control:
	var chapter = ""
	var goal = ""
	var k = 0.0
	var shown = 0.0
	var ready_glow = false
	var t = 0.0
	signal tapped
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
	func _gui_input(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			tapped.emit()
			accept_event()
	func _process(delta: float) -> void:
		t += delta
		var before = shown
		shown = move_toward(shown,k,delta*1.5)
		if ready_glow or shown != before: queue_redraw()
	func _draw() -> void:
		var r = Rect2(Vector2.ZERO,size)
		if ready_glow: draw_style_box(UIKit.box(Color(1.0,0.8,0.35,0.25+0.2*sin(t*4.0)),size.y*0.5+6),r.grow(5))
		UIKit.hud_pill(self,r)
		var f = UIKit.bold()
		var tag = Rect2(8,7,56,size.y-14)
		draw_style_box(UIKit.box(Color("f590a0") if not ready_glow else Color("f5b543"),tag.size.y*0.5,UIKit.COCOA,2),tag)
		var tw = f.get_string_size("主線",HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
		draw_string(f,Vector2(tag.position.x+(tag.size.x-tw)*0.5,tag.position.y+tag.size.y*0.5+5.5),"主線",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color.WHITE)
		draw_string(f,Vector2(74,22),chapter,HORIZONTAL_ALIGNMENT_LEFT,size.x-90,13,UIKit.TEXT_MUTED)
		draw_string(f,Vector2(74,43),goal,HORIZONTAL_ALIGNMENT_LEFT,size.x-90,17,UIKit.TEXT)
		var bar = Rect2(74,size.y-11,size.x-92,5)
		draw_style_box(UIKit.box(Color(0.42,0.27,0.18,0.18),3),bar)
		if shown > 0.01: draw_style_box(UIKit.box(Color("f5b543") if ready_glow else Color("f590a0"),3),Rect2(bar.position,Vector2(maxf(6,bar.size.x*shown),bar.size.y)))


## A short line a character says out loud, in a little bubble over their
## head. It follows them for a couple of seconds and fades.
class SpeechPop extends Control:
	var text = ""
	var follow: Callable = Callable()    # func() -> Vector2 (HUD point over the head)
	var life = 2.8
	var age = 0.0
	var tint = Color("fffaf0")
	var w = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		w = minf(420.0,UIKit.bold().get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x+40)
	func _process(delta: float) -> void:
		age += delta
		if age >= life: queue_free(); return
		if follow.is_valid():
			var p: Vector2 = follow.call()
			visible = p.x > -9000
			if visible: position = p
		queue_redraw()
	func _draw() -> void:
		var k_in = clampf(age/0.22,0,1)
		var k_out = clampf((life-age)/0.3,0,1)
		var s = (1.0-pow(1.0-k_in,3)*1.0)*0.25+0.75 if k_in < 1.0 else 1.0
		modulate.a = minf(k_in*1.5,k_out)
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE*s)
		var r = Rect2(-w*0.5,-62,w,46)
		UIKit.soft_shadow(self,r,23,0.7,4)
		draw_style_box(UIKit.box(UIKit.COCOA,26),r.grow(3))
		draw_colored_polygon(PackedVector2Array([Vector2(-10,-18),Vector2(10,-18),Vector2(0,-2)]),UIKit.COCOA)
		draw_style_box(UIKit.box(tint,23),r)
		draw_colored_polygon(PackedVector2Array([Vector2(-6,-19),Vector2(6,-19),Vector2(0,-7)]),tint)
		var f = UIKit.bold()
		draw_string(f,Vector2(r.position.x+20,r.position.y+31),text,HORIZONTAL_ALIGNMENT_LEFT,w-40,20,UIKit.TEXT)
		draw_set_transform(Vector2.ZERO)
