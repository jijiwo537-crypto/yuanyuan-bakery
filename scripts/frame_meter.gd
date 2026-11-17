class_name FrameMeter
extends Control
## Small readout in the bottom-left corner (settings: 顯示幀數與卡頓): frames
## per second over the last second, the slowest frame in the last two
## seconds, and the last few hitches with what the game was doing just
## before each one, so a stutter on the phone can be traced to its cause.
## Hitches are also written to user://hitches.txt.
static var instance: FrameMeter
var times: Array = []
var shown_fps = 0.0
var shown_worst = 0.0
var tick = 0.0
var events: Array = []   # [usec, label]
var hitches: Array = []  # [ms, label, clock]
const HITCH_MS = 25.0

## Main calls this when something happens that could cost a frame.
static func note(label: String) -> void:
	if instance: instance.events.append([Time.get_ticks_usec(),label])

func _ready() -> void:
	instance = self
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	var now = Time.get_ticks_usec()
	if not times.is_empty():
		var ms = (now-times.back())/1000.0
		if ms > HITCH_MS: record(ms,now)
	times.append(now)
	while times.size() > 2 and now-times[0] > 2000000: times.pop_front()
	while not events.is_empty() and now-events[0][0] > 1500000: events.pop_front()
	tick += delta
	if tick < 0.25 or not visible: return
	tick = 0.0
	var worst = 0.0
	var recent = 0
	for i in range(1,times.size()):
		worst = maxf(worst,(times[i]-times[i-1])/1000.0)
		if now-times[i] <= 1000000: recent += 1
	shown_fps = recent
	shown_worst = worst
	queue_redraw()

func record(ms: float, now: int) -> void:
	var labels = []
	for e in events:
		if now-e[0] < 600000 and not labels.has(e[1]): labels.append(e[1])
	var what = "、".join(labels) if not labels.is_empty() else "（沒有特別事件）"
	hitches.push_front([ms,what,Time.get_time_string_from_system()])
	if hitches.size() > 4: hitches.pop_back()
	var f = FileAccess.open("user://hitches.txt",FileAccess.READ_WRITE if FileAccess.file_exists("user://hitches.txt") else FileAccess.WRITE)
	if f:
		f.seek_end()
		f.store_line("%s  %.0f ms  %s" % [Time.get_datetime_string_from_system(),ms,what])
		f.close()

func _draw() -> void:
	var f = UIKit.bold()
	var lines = ["%d fps · 最慢 %.0f ms" % [shown_fps,shown_worst]]
	for h in hitches: lines.append("%s 卡 %.0f ms：%s" % [h[2],h[0],h[1]])
	var y = 0.0
	for i in range(lines.size()):
		var fs = 17 if i == 0 else 14
		var w = f.get_string_size(lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		var r = Rect2(Vector2(0,y-(lines.size()-1)*24),Vector2(w+20,22 if i else 26))
		draw_style_box(UIKit.box(Color(0,0,0,0.55),11),r)
		var col = Color.WHITE
		if i == 0: col = Color("8ef0b0") if shown_worst < 20.0 else (Color("ffd36b") if shown_worst < 40.0 else Color("ff7d8a"))
		draw_string(f,Vector2(r.position.x+10,r.position.y+(19 if i == 0 else 16)),lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,fs,col)
		y += 26 if i == 0 else 24
