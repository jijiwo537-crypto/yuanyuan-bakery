class_name BakeryOrder
extends Control
## Thought bubble above a seated guest. It shows the live 3D dessert, a patience
## ring that warms from mint to strawberry, and a medal when the order is ready.
signal pressed
var texture: Texture2D
var patience = 100.0
var shown_patience = 100.0
var is_ready = false
var ready_amount = 0.0
var t = randf()*10.0
var appear = 0.0
var press = 0.0
var hover = 0.0
var guest: Node = null
## 1: this guest has a story to tell ("!"); 2: their special story request.
var story_mark = 0

const C = Vector2(41,38)
const R = 33.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func(): hover = 1.0)
	mouse_exited.connect(func(): hover = 0.0)

## The hit area reaches a little beyond the bubble so it is easy to tap.
func _has_point(point: Vector2) -> bool:
	return point.distance_to(C) < 58.0

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		press = 1.0
		pressed.emit()
		accept_event()

## Called when this bubble belongs to a newly seated guest.
func replay() -> void:
	appear = 0.0

func _process(delta: float) -> void:
	t += delta
	if visible: appear = minf(1.0,appear+delta*2.6)
	else: appear = 0.0
	press = maxf(0.0,press-delta*4.0)
	shown_patience = lerpf(shown_patience,patience,1.0-exp(-delta*6.0))
	ready_amount = move_toward(ready_amount,1.0 if is_ready else 0.0,delta*3.0)
	queue_redraw()

func back_out(x: float) -> float:
	var c1 = 2.2
	return 1.0+(c1+1.0)*pow(x-1.0,3)+c1*pow(x-1.0,2)

## The visible bubble (its dark outline included) as a circle's bounding box
## in local coordinates, following the same bob, pop and press scale as _draw:
## the tutorial highlights exactly this.
func bubble_rect() -> Rect2:
	var p = clampf(shown_patience/100.0,0,1)
	var s = back_out(appear)*(1.0-press*0.12)*(1.0+hover*0.06)
	if p < 0.3: s *= 1.0+sin(t*9.0)*0.03
	var center = C+Vector2(0,30)+Vector2(0,-30+sin(t*2.4)*3.0)*s
	var r = (R+3.5)*s
	return Rect2(center-Vector2(r,r),Vector2(r,r)*2.0)

func _draw() -> void:
	var p = clampf(shown_patience/100.0,0,1)
	var urgent = p < 0.3
	var s = back_out(appear)*(1.0-press*0.12)*(1.0+hover*0.06)
	if urgent: s *= 1.0+sin(t*9.0)*0.03
	var bob = sin(t*2.4)*3.0
	var shake = Vector2(sin(t*41.0)*1.6,0) if urgent else Vector2.ZERO
	draw_set_transform(C+Vector2(0,30)+shake,0,Vector2(s,s))
	var o = Vector2(0,-30+bob)
	# Trailing thought dots point at the guest.
	UIKit.inked_circle(self,o+Vector2(-6,R+8),5.5,UIKit.CREAM,2.5)
	UIKit.inked_circle(self,o+Vector2(-11,R+19),3.2,UIKit.CREAM,2.2)
	# Bubble body with a soft drop shadow.
	draw_circle(o+Vector2(0,5),R+6,Color(0.12,0.06,0.03,0.18))
	draw_circle(o,R+3.5,UIKit.COCOA)
	var ring_track = Color("eadcc3")
	draw_circle(o,R,ring_track)
	var warm = Color("7ccfaf").lerp(Color("f8c85e"),clampf((0.75-p)/0.35,0,1)).lerp(Color("f36f7f"),clampf((0.4-p)/0.25,0,1))
	if p > 0.002: draw_arc(o,R-3.5,-PI/2,-PI/2+TAU*p,48,warm,7.0,true)
	draw_circle(o,R-7.5,UIKit.COCOA)
	draw_circle(o,R-9.5,UIKit.CREAM)
	draw_circle(o+Vector2(0,-4),R-13,Color(1,1,1,0.55))
	if texture: draw_texture_rect(texture,Rect2(o-Vector2(30,31),Vector2(60,60)),false)
	# Gloss highlight.
	draw_arc(o,R-12,-PI*0.86,-PI*0.6,10,Color(1,1,1,0.85),3.0,true)
	if urgent:
		var drop = o+Vector2(R-2,-R+6)
		var a = 0.6+0.4*sin(t*8.0)
		UIKit.inked_circle(self,drop,8.0,Color(1.0,0.45,0.5,a),2.0)
		draw_string(UIKit.bold(),drop+Vector2(-3.2,5.6),"!",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color(1,1,1,a))
	if ready_amount > 0.0:
		var k = back_out(ready_amount)
		var m = o+Vector2(R-4,R-8)
		draw_set_transform(C+Vector2(0,30)+shake+m*s,sin(t*3.0)*0.08,Vector2(s,s)*k)
		draw_circle(Vector2.ZERO,15,Color(1,0.95,0.6,0.35+0.2*sin(t*5)))
		UIKit.inked_circle(self,Vector2.ZERO,11.5,Color("6cc49a"),2.6)
		draw_circle(Vector2(0,-3),7,Color(1,1,1,0.25))
		draw_polyline(PackedVector2Array([Vector2(-5.5,0),Vector2(-1.5,4.5),Vector2(6,-4.5)]),UIKit.WHITE,3.2,true)
	if story_mark > 0:
		# A gold speech badge with "!" (story waiting) or a ribbon heart
		# (their special request).
		var m = o+Vector2(-R+2,-R+4)
		var bounce = absf(sin(t*3.4))*5.0
		draw_set_transform(C+Vector2(0,30)+shake+(m-Vector2(0,bounce))*s,sin(t*2.0)*0.12,Vector2(s,s))
		draw_circle(Vector2.ZERO,22,Color(1,0.85,0.4,0.25+0.15*sin(t*5.0)))
		UIKit.inked_circle(self,Vector2.ZERO,16,Color("f5b543") if story_mark == 1 else (Color("f590a0") if story_mark == 2 else Color("8a6fd1")),3.0)
		draw_circle(Vector2(-4,-5),5,Color(1,1,1,0.4))
		if story_mark == 3:
			# VIP: a little gold crown.
			var crown = PackedVector2Array([Vector2(-10,6),Vector2(-11,-6),Vector2(-5,-1),Vector2(0,-10),Vector2(5,-1),Vector2(11,-6),Vector2(10,6)])
			UIKit.inked_polygon(self,crown,Color("ffe08a"),2.2)
		elif story_mark == 1:
			draw_string_outline(UIKit.bold(),Vector2(-5.5,9),"!",HORIZONTAL_ALIGNMENT_LEFT,-1,26,4,UIKit.COCOA)
			draw_string(UIKit.bold(),Vector2(-5.5,9),"!",HORIZONTAL_ALIGNMENT_LEFT,-1,26,Color.WHITE)
		else:
			UIKit.inked_polygon(self,UIKit.heart_points(Vector2(0,1),17),Color.WHITE,2.0)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
