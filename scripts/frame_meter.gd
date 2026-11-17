class_name FrameMeter
extends Control
## Small readout at the top of the screen (settings: 顯示幀數與卡頓): frames
## per second over the last second, and the slowest single frame in the last
## two seconds, which is what a visible hitch is.
var times: Array = []
var shown_fps = 0.0
var shown_worst = 0.0
var tick = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	var now = Time.get_ticks_usec()
	times.append(now)
	while times.size() > 2 and now-times[0] > 2000000: times.pop_front()
	tick += delta
	if tick < 0.25: return
	tick = 0.0
	var worst = 0.0
	var recent = 0
	for i in range(1,times.size()):
		worst = maxf(worst,(times[i]-times[i-1])/1000.0)
		if now-times[i] <= 1000000: recent += 1
	shown_fps = recent
	shown_worst = worst
	queue_redraw()

func _draw() -> void:
	var text = "%d fps · 最慢 %.0f ms" % [shown_fps,shown_worst]
	var f = UIKit.bold()
	var w = f.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
	var r = Rect2(Vector2(0,2),Vector2(w+20,26))
	draw_style_box(UIKit.box(Color(0,0,0,0.55),13),r)
	var col = Color("8ef0b0") if shown_worst < 20.0 else (Color("ffd36b") if shown_worst < 40.0 else Color("ff7d8a"))
	draw_string(f,Vector2(r.position.x+10,r.position.y+19),text,HORIZONTAL_ALIGNMENT_LEFT,-1,17,col)
