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
		var tex = IconStudio.tex(icon)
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


class ComboBanner extends Control:
	var combo = 0
	var remaining = 0.0
	var shown = 0.0
	var t = 0.0
	var pop = 0.0
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_combo(v: int, left: float) -> void:
		if v > combo and v >= 2: pop = 1.0
		combo = v
		remaining = left
	func _process(delta: float) -> void:
		t += delta
		shown = move_toward(shown,1.0 if combo >= 2 else 0.0,delta*4.0)
		pop = maxf(0,pop-delta*2.2)
		queue_redraw()
	func _draw() -> void:
		if shown <= 0.01: return
		var c = Vector2(size.x*0.5,size.y*0.5)
		var s = shown*(1.0+0.35*pop*pop)
		draw_set_transform(c,sin(t*2.0)*0.02,Vector2(s,s))
		var f = UIKit.bold()
		var heat = clampf((combo-1)/4.0,0,1)
		var fill = Color("f8c85e").lerp(Color("f590a0"),heat)
		var txt = "連續款待"
		var num = "×%d" % combo
		var fs = 22
		var nfs = 40
		var tw = f.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		var nw = f.get_string_size(num,HORIZONTAL_ALIGNMENT_LEFT,-1,nfs).x
		var total = tw+nw+40
		var x = -total*0.5
		var heart = UIKit.heart_points(Vector2(x+14,-2),26*(1.0+0.12*sin(t*8.0)))
		UIKit.inked_polygon(self,heart,Color("f2788f"),2.6)
		draw_string_outline(f,Vector2(x+34,8),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,8,UIKit.COCOA)
		draw_string(f,Vector2(x+34,8),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,UIKit.WHITE)
		draw_string_outline(f,Vector2(x+40+tw,13),num,HORIZONTAL_ALIGNMENT_LEFT,-1,nfs,10,UIKit.COCOA)
		draw_string(f,Vector2(x+40+tw,13),num,HORIZONTAL_ALIGNMENT_LEFT,-1,nfs,fill)
		var bar = Rect2(Vector2(-total*0.4,24),Vector2(total*0.8,7))
		draw_style_box(UIKit.box(UIKit.COCOA,5),bar.grow(2))
		draw_style_box(UIKit.box(Color("eadcc3"),3.5),bar)
		var k = clampf(remaining/22.0,0,1)
		if k > 0: draw_style_box(UIKit.box(fill,3.5),Rect2(bar.position,Vector2(bar.size.x*k,bar.size.y)))
		draw_set_transform(Vector2.ZERO,0,Vector2.ONE)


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
