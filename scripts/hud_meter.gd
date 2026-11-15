class_name BakeryMeter
extends Control
var value = 0.0
var fill_color = Color("ddb775")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var h = size.y
	draw_line(Vector2(h/2,h/2),Vector2(size.x-h/2,h/2),Color(0.13,0.20,0.17,0.55),h,true)
	if value > 0:
		var length = maxf(h,size.x*clampf(value/100,0,1))
		draw_line(Vector2(h/2,h/2),Vector2(length-h/2,h/2),fill_color,h,true)
		draw_circle(Vector2(length-h/2,h/2),h/2,fill_color)
