class_name BakeryIcon
extends Control
## Filled, ink-outlined pictograms drawn on a 54px grid and scaled to fit.

var kind = "oven"
var ink = UIKit.COCOA
var spin = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var k = minf(size.x,size.y)/54.0
	draw_set_transform(size*0.5,spin,Vector2(k,k))
	var w = 2.6
	match kind:
		"settings":
			var teeth = PackedVector2Array()
			for i in range(48):
				var a = TAU*i/48.0
				var r = 17.0 if (i/3)%2 == 0 else 13.0
				teeth.append(Vector2(cos(a),sin(a))*r)
			UIKit.inked_polygon(self,teeth,Color("fff2d6"),w)
			UIKit.inked_circle(self,Vector2.ZERO,6.0,Color("f590a0"),w)
		"gift":
			body(Rect2(-13,-3,26,17),Color("f590a0"),w)
			body(Rect2(-16,-10,32,8),Color("f7b0bf"),w)
			draw_rect(Rect2(-2.5,-10,5,24),Color("fff3d8"))
			draw_arc(Vector2(-6,-13),5,0,TAU,16,ink,w,true)
			draw_arc(Vector2(6,-13),5,0,TAU,16,ink,w,true)
		"oven":
			body(Rect2(-16,-14,32,29),Color("3e8278"),w)
			body(Rect2(-11,-3,22,13),Color("f8c85e"),w)
			for x in [-8.0,0.0,8.0]: UIKit.inked_circle(self,Vector2(x,-9),2.0,Color("fff2d6"),1.5)
		"staff":
			UIKit.inked_circle(self,Vector2(-8,-10),7,UIKit.WHITE,w)
			UIKit.inked_circle(self,Vector2(8,-10),7,UIKit.WHITE,w)
			UIKit.inked_circle(self,Vector2(0,-14),8,UIKit.WHITE,w)
			body(Rect2(-11,-8,22,16),UIKit.WHITE,w)
			body(Rect2(-12,6,24,7),Color("f590a0"),w)
		"decor":
			var shade = PackedVector2Array([Vector2(-14,-2),Vector2(-8,-16),Vector2(8,-16),Vector2(14,-2)])
			UIKit.inked_polygon(self,shade,Color("f8c85e"),w)
			draw_line(Vector2(0,-2),Vector2(0,12),ink,w+1,true)
			body(Rect2(-9,11,18,5),Color("3e8278"),w)
			draw_circle(Vector2(0,1),3,Color(1,0.95,0.7))
		"expansion":
			UIKit.inked_circle(self,Vector2(0,-6),12,Color("7ccfaf"),w)
			UIKit.inked_circle(self,Vector2(-8,0),8,Color("7ccfaf"),w)
			UIKit.inked_circle(self,Vector2(8,0),8,Color("7ccfaf"),w)
			draw_circle(Vector2(0,-6),10,Color("7ccfaf"))
			body(Rect2(-2.5,4,5,12),Color("b98a5e"),w)
			UIKit.inked_circle(self,Vector2(-5,-9),2.6,Color("f590a0"),1.4)
			UIKit.inked_circle(self,Vector2(6,-4),2.6,Color("fff2d6"),1.4)
		"lock":
			draw_arc(Vector2(0,-5),8,PI,TAU,16,ink,w+2.5,true)
			body(Rect2(-12,-4,24,19),Color("f8c85e"),w)
			UIKit.inked_circle(self,Vector2(0,4),2.6,UIKit.COCOA,0)
		"clock":
			UIKit.inked_circle(self,Vector2.ZERO,15,UIKit.WHITE,w)
			draw_line(Vector2.ZERO,Vector2(0,-9),ink,w,true)
			draw_line(Vector2.ZERO,Vector2(7,3),ink,w,true)
		"upgrade":
			var roof = PackedVector2Array([Vector2(-17,-1),Vector2(0,-16),Vector2(17,-1)])
			body(Rect2(-12,-3,24,18),Color("fff2d6"),w)
			UIKit.inked_polygon(self,roof,Color("f590a0"),w)
			body(Rect2(-4,4,8,11),Color("3e8278"),w)
		"gacha":
			UIKit.inked_circle(self,Vector2(0,-5),13,Color("bfe6d3"),w)
			for p in [Vector2(-5,-8),Vector2(5,-4),Vector2(-2,0)]: draw_circle(p,3.5,Color("f590a0"))
			body(Rect2(-12,7,24,9),Color("f590a0"),w)
		"book":
			var pages = PackedVector2Array([Vector2(0,-10),Vector2(-15,-13),Vector2(-15,11),Vector2(0,14),Vector2(15,11),Vector2(15,-13)])
			UIKit.inked_polygon(self,pages,UIKit.WHITE,w)
			draw_line(Vector2(0,-10),Vector2(0,14),ink,w,true)
		"whisk":
			draw_line(Vector2(0,16),Vector2(0,2),ink,w+5,true)
			draw_line(Vector2(0,16),Vector2(0,2),Color("c9a27a"),w+1,true)
			for wire in [-1.0,-0.4,0.4,1.0]:
				var pts = PackedVector2Array()
				for i in range(13):
					var a = PI*i/12.0
					pts.append(Vector2(wire*9*sin(a),2+(-cos(a)-1)*10))
				draw_polyline(pts,ink,w+1.5,true)
				draw_polyline(pts,Color("e8edf0"),w-0.6,true)
		"piping":
			var bag = PackedVector2Array([Vector2(-13,-14),Vector2(13,-14),Vector2(3,10),Vector2(-3,10)])
			UIKit.inked_polygon(self,bag,Color("f590a0"),w)
			var tip = PackedVector2Array([Vector2(-4,9),Vector2(4,9),Vector2(0,17)])
			UIKit.inked_polygon(self,tip,Color("e8edf0"),w)
			UIKit.inked_circle(self,Vector2(-6,-16),5,UIKit.WHITE,2)
			UIKit.inked_circle(self,Vector2(3,-17),6,UIKit.WHITE,2)
		"trophy":
			var cup = PackedVector2Array()
			for i in range(13):
				var a = PI*i/12.0
				cup.append(Vector2(cos(a)*13,-14+sin(a)*18))
			UIKit.inked_polygon(self,cup,Color("f8c85e"),w)
			draw_arc(Vector2(-13,-8),6,PI*0.5,PI*1.5,10,ink,w,true)
			draw_arc(Vector2(13,-8),6,-PI*0.5,PI*0.5,10,ink,w,true)
			body(Rect2(-3,4,6,6),Color("f8c85e"),w)
			body(Rect2(-10,10,20,6),Color("f590a0"),w)
			draw_colored_polygon(UIKit.star_points(Vector2(0,-6),6,2.6),Color("fff1b8"))
		"calendar":
			body(Rect2(-15,-11,30,26),UIKit.WHITE,w)
			var band = UIKit.box(Color("f590a0"),4)
			band.corner_radius_bottom_left = 0
			band.corner_radius_bottom_right = 0
			draw_style_box(band,Rect2(-15,-11,30,8))
			for x in [-7.0,7.0]:
				draw_line(Vector2(x,-15),Vector2(x,-8),ink,w+1.5,true)
				draw_line(Vector2(x,-15),Vector2(x,-8),Color("fff3d8"),w-0.8,true)
			# A tick on today.
			draw_polyline(PackedVector2Array([Vector2(-6,4),Vector2(-1,9),Vector2(8,-1)]),Color("3e8278"),w+1.2,true)
		"shop":
			# A little storefront under a striped awning.
			body(Rect2(-13,-2,26,17),UIKit.WHITE,w)
			draw_style_box(UIKit.box(Color("7ccfaf"),2),Rect2(-5,4,10,11))
			var aw = PackedVector2Array([Vector2(-17,-4),Vector2(-14,-14),Vector2(14,-14),Vector2(17,-4)])
			UIKit.inked_polygon(self,aw,Color("f590a0"),w*0.8)
			for x in [-8.0,0.0,8.0]:
				draw_colored_polygon(PackedVector2Array([Vector2(x-2.5,-14),Vector2(x+2.5,-14),Vector2(x*1.2+3,-4),Vector2(x*1.2-3,-4)]),Color.WHITE)
			for i in range(5):
				var cx = -13.6+i*6.8
				draw_arc(Vector2(cx,-4),3.4,0,PI,10,ink,w*0.7,true)
		"quest":
			# A rolled scroll with a ribbon seal.
			body(Rect2(-12,-14,24,28),Color("fff2d6"),w)
			for y in [-6.0,0.0,6.0]: draw_line(Vector2(-7,y),Vector2(7,y),Color(UIKit.COCOA,0.45),2.0,true)
			UIKit.inked_circle(self,Vector2(-12,-14),4.5,Color("e9c58a"),w*0.8)
			UIKit.inked_circle(self,Vector2(12,14),4.5,Color("e9c58a"),w*0.8)
			UIKit.inked_circle(self,Vector2(8,8),6,Color("f590a0"),w*0.8)
		"close":
			draw_line(Vector2(-8,-8),Vector2(8,8),UIKit.WHITE,5.5,true)
			draw_line(Vector2(8,-8),Vector2(-8,8),UIKit.WHITE,5.5,true)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func body(rect: Rect2, fill: Color, w: float) -> void:
	draw_style_box(UIKit.box(ink,4+w),rect.grow(w))
	draw_style_box(UIKit.box(fill,4),rect)
