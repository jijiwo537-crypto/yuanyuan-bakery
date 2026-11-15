class_name BakeryMeter
extends Control
## Candy progress bar: inked tube, glossy fill with drifting stripes, a sparkle
## riding the tip, and a smooth catch-up so gains feel earned.
var value = 0.0
var shown = -1.0
var fill_color = Color("f8c85e")
var caption = ""
var t = 0.0
var flash = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	t += delta
	if shown < 0: shown = value
	var before = shown
	shown = lerpf(shown,value,1.0-exp(-delta*5.0))
	if value < before - 30: shown = value # wrapped after a level up
	flash = maxf(0.0,flash-delta*2.0)
	queue_redraw()

func pulse() -> void:
	flash = 1.0

func _draw() -> void:
	var h = size.y
	var r = h*0.5
	var ink = 2.5
	draw_style_box(UIKit.box(UIKit.COCOA,r+ink),Rect2(Vector2(-ink,-ink),size+Vector2(ink*2,ink*2)))
	draw_style_box(UIKit.box(Color("8a6652"),r),Rect2(Vector2.ZERO,size))
	draw_style_box(UIKit.box(Color(0,0,0,0.18),r),Rect2(Vector2.ZERO,Vector2(size.x,h*0.45)))
	var k = clampf(shown/100.0,0,1)
	if k > 0.001:
		var w = maxf(h,size.x*k)
		var fill = fill_color.lerp(Color.WHITE,flash*0.5)
		draw_style_box(UIKit.box(fill.darkened(0.15),r),Rect2(Vector2.ZERO,Vector2(w,h)))
		draw_style_box(UIKit.box(fill,r),Rect2(Vector2.ZERO,Vector2(w,h-2)))
		# Diagonal candy stripes scroll inside the fill.
		var stripe = Color(1,1,1,0.20)
		var spacing = h*1.6
		var off = fposmod(t*18.0,spacing)
		var x = -spacing+off
		while x < w:
			var a = maxf(x,r*0.6)
			var b = minf(x+spacing*0.45,w-r*0.6)
			if b > a:
				var skew = h*0.6
				var poly = PackedVector2Array([Vector2(a+skew,1),Vector2(b+skew,1),Vector2(b,h-2),Vector2(a,h-2)])
				for i in range(poly.size()): poly[i].x = clampf(poly[i].x,r*0.5,w-r*0.5)
				draw_colored_polygon(poly,stripe)
			x += spacing
		draw_style_box(UIKit.box(Color(1,1,1,0.45),r*0.6),Rect2(Vector2(r*0.6,1.5),Vector2(maxf(0,w-r*1.2),h*0.3)))
		if k < 0.995 and h >= 8:
			var tip = Vector2(w-r*0.6,h*0.5)
			var tw = 0.75+0.25*sin(t*6.0)
			var star = UIKit.star_points(tip,h*0.75*tw,h*0.22*tw,4,t*1.5)
			draw_colored_polygon(star,Color(1,1,0.9,0.9))
	if not caption.is_empty():
		var fs = int(clampf(h*0.78,10,16))
		var f = UIKit.bold()
		var sz = f.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs)
		var pos = Vector2((size.x-sz.x)*0.5,h*0.5+fs*0.36)
		draw_string_outline(f,pos,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,4,UIKit.COCOA)
		draw_string(f,pos,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,UIKit.WHITE)
