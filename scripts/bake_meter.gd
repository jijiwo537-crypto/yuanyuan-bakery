class_name BakingRhythm
extends Control
signal mixed(perfect: bool)
var phase = 0.0
var hits = 0
var pulse = 0.0
var font = preload("res://assets/fonts/NotoSansTC-Regular.otf")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var perfect = absf(sin(phase)) < 0.22
		pulse = 1.0
		if perfect: hits += 1
		mixed.emit(perfect)
		accept_event()

func _process(delta: float) -> void:
	phase += delta*3.2
	pulse = maxf(0,pulse-delta*3)
	queue_redraw()

func _draw() -> void:
	var c = Vector2(130,66)
	draw_style_box(background(),Rect2(0,0,260,132))
	draw_arc(c,40,-PI,0,60,Color("596c58"),6,true)
	draw_arc(c,40,-PI*.57,-PI*.43,12,Color("e3bc75"),8,true)
	var a = -PI*.5+sin(phase)*PI*.47
	draw_line(c,c+Vector2(cos(a),sin(a))*42,Color("f4dfb3"),3,true)
	draw_circle(c,5,Color("e1b771"))
	if pulse > 0: draw_arc(c,47+pulse*9,-PI,0,40,Color(1,.8,.45,pulse),2,true)
	draw_string(font,Vector2(38,111),"抓準金色區域，輕點攪拌",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("f4e6c8"))

func background() -> StyleBoxFlat:
	var b = StyleBoxFlat.new()
	b.bg_color = Color(.08,.15,.14,.94)
	b.set_corner_radius_all(22)
	b.set_border_width_all(1)
	b.border_color = Color(.8,.67,.4,.45)
	return b
