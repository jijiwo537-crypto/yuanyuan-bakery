class_name BakeryIcon
extends Control

var kind = "oven"
var ink = Color("eddfbd")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	var c = size/2
	var w = 2.2
	match kind:
		"oven":
			draw_style_box(outline(),Rect2(c-Vector2(14,13),Vector2(28,27)))
			draw_line(c+Vector2(-13,-5),c+Vector2(13,-5),ink,w,true)
			for x in [-8,0,8]: draw_circle(c+Vector2(x,-9),1.5,ink)
			draw_line(c+Vector2(-7,1),c+Vector2(7,1),ink,w,true)
		"upgrade":
			draw_polyline(PackedVector2Array([c+Vector2(-15,-1),c+Vector2(0,-14),c+Vector2(15,-1)]),ink,w,true)
			draw_polyline(PackedVector2Array([c+Vector2(-11,-2),c+Vector2(-11,13),c+Vector2(11,13),c+Vector2(11,-2)]),ink,w,true)
			draw_line(c+Vector2(0,7),c+Vector2(0,-3),ink,w,true)
			draw_line(c+Vector2(-5,2),c+Vector2(5,2),ink,w,true)
		"gacha":
			draw_arc(c+Vector2(0,-4),12,0,TAU,32,ink,w,true)
			draw_line(c+Vector2(-10,-4),c+Vector2(10,-4),ink,w,true)
			draw_polyline(PackedVector2Array([c+Vector2(-10,5),c+Vector2(-13,15),c+Vector2(13,15),c+Vector2(10,5)]),ink,w,true)
			draw_circle(c+Vector2(0,10),2.5,ink)
		"book":
			draw_polyline(PackedVector2Array([c+Vector2(0,-10),c+Vector2(-14,-13),c+Vector2(-14,10),c+Vector2(0,13),c+Vector2(14,10),c+Vector2(14,-13),c+Vector2(0,-10),c+Vector2(0,13)]),ink,w,true)
		"settings":
			for i in range(3):
				var y = -10+i*10
				draw_line(c+Vector2(-13,y),c+Vector2(13,y),ink,w,true)
				draw_circle(c+Vector2(-5 if i%2 == 0 else 6,y),3.5,ink)
		"gift":
			draw_rect(Rect2(c-Vector2(12,4),Vector2(24,18)),ink,false,w)
			draw_rect(Rect2(c-Vector2(15,9),Vector2(30,6)),ink,false,w)
			draw_line(c+Vector2(0,-9),c+Vector2(0,14),ink,w,true)
			draw_arc(c+Vector2(-5,-12),5,0,TAU,16,ink,w,true)
			draw_arc(c+Vector2(5,-12),5,0,TAU,16,ink,w,true)

func outline() -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = Color.TRANSPARENT
	s.border_color = ink
	s.set_border_width_all(2)
	s.set_corner_radius_all(4)
	return s
