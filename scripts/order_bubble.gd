class_name BakeryOrder
extends Control
signal pressed
var texture: Texture2D
var patience = 100.0
var is_ready = false
var bob = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit()
		accept_event()

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	var s = StyleBoxFlat.new()
	s.bg_color = Color("fff3d6")
	s.set_corner_radius_all(27)
	s.border_color = Color("c6a263")
	s.set_border_width_all(2)
	s.shadow_color = Color(0.15,0.12,0.08,0.24)
	s.shadow_offset = Vector2(0,5)
	s.shadow_size = 6
	draw_style_box(s,Rect2(4,2,73,67))
	draw_colored_polygon(PackedVector2Array([Vector2(32,67),Vector2(46,67),Vector2(38,79)]),Color("fff3d6"))
	if texture: draw_texture_rect(texture,Rect2(6,-1,69,69),false)
	var color = Color("91a96d") if patience > 40 else Color("cb885f")
	draw_arc(Vector2(41,36),37,-PI/2,-PI/2+TAU*patience/100,40,color,3,true)
	if is_ready:
		draw_circle(Vector2(70,63),11,Color("597e5d"))
		draw_polyline(PackedVector2Array([Vector2(65,63),Vector2(69,67),Vector2(76,59)]),Color("fff3d6"),2.5,true)
