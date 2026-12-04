extends CanvasLayer
## The one loading screen, from the first frame until the shop is ready:
## the boot launcher (update check, content load) and main's shader warm-up
## both drive this same overlay, so the player sees a single continuous stage.

const FONT = preload("res://assets/fonts/NotoSansTC-Regular.otf")
const BG = Color("fbf1e3")
const INK = Color("8a6a58")
const SOFT = Color("c9a892")
const PINK = Color("f08ca0")

var target := 0.0
var shown := 0.0
var status := "準備中"
var t := 0.0
var leaving := false
var canvas: Control

func _init() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	canvas = Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	canvas.draw.connect(paint)
	add_child(canvas)

## Progress 0..1; the bar glides toward it and never moves backwards.
func set_progress(p: float, text := "") -> void:
	target = maxf(target, clampf(p, 0.0, 1.0))
	if text != "": status = text

func finish() -> void:
	if leaving: return
	leaving = true
	set_progress(1.0)
	while shown < 0.995: await get_tree().process_frame
	await get_tree().create_timer(0.15).timeout
	var tw = create_tween()
	tw.tween_property(canvas, "modulate:a", 0.0, 0.45).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(queue_free)

func _process(delta: float) -> void:
	t += delta
	# Creep a little past the last report so a long step still feels alive.
	var goal = target if leaving or target >= 1.0 else minf(target + 0.04, 0.99)
	shown = lerpf(shown, goal, 1.0 - exp(-delta * 5.0))
	canvas.queue_redraw()

func paint() -> void:
	var s = canvas.size
	var c = s * 0.5
	var k = minf(s.x / 1600.0, s.y / 900.0)
	canvas.draw_rect(Rect2(Vector2.ZERO, s), BG)
	var fs = int(round(28 * k))
	canvas.draw_string(FONT, Vector2(0, c.y - 22.0 * k), "載入中…", HORIZONTAL_ALIGNMENT_CENTER, s.x, fs, INK)
	var bw = 460.0 * k
	var bh = 30.0 * k
	var pad = 5.0 * k
	var frame = Rect2(c.x - bw * 0.5 - pad, c.y + 6.0 * k, bw + pad * 2.0, bh + pad * 2.0)
	# Chunky white frame with a soft drop shadow, then the inner groove.
	canvas.draw_style_box(pill(Color(0.55, 0.38, 0.3, 0.12), frame.size.y), Rect2(frame.position + Vector2(0, 4.0 * k), frame.size))
	canvas.draw_style_box(pill(Color.WHITE, frame.size.y), frame)
	var bar = Rect2(frame.position + Vector2(pad, pad), Vector2(bw, bh))
	canvas.draw_style_box(pill(Color("f1e2d0"), bh), bar)
	var w = maxf(bh, bw * shown)
	var fill = Rect2(bar.position, Vector2(w, bh))
	canvas.draw_style_box(pill(Color("ec7a93"), bh), fill)
	# Lighter upper half for a candy gloss.
	canvas.draw_style_box(pill(Color("f59bb0"), bh), Rect2(fill.position, Vector2(w, bh * 0.62)))
	# Gently moving diagonal stripes, kept inside the rounded ends.
	var stripe = 16.0 * k
	var off = fposmod(t * 24.0 * k, stripe * 2.0)
	var lo = fill.position.x + bh * 0.35
	var hi = fill.end.x - bh * 0.35
	var x = fill.position.x - stripe * 2.0 + off - bh
	while x < hi:
		var pts = PackedVector2Array()
		for q in [Vector2(x, fill.end.y), Vector2(x + stripe, fill.end.y), Vector2(x + stripe + bh, fill.position.y), Vector2(x + bh, fill.position.y)]:
			pts.append(Vector2(clampf(q.x, lo, hi), q.y))
		if pts[1].x > pts[0].x or pts[2].x > pts[3].x:
			canvas.draw_colored_polygon(pts, Color(1, 1, 1, 0.16))
		x += stripe * 2.0
	# Shine line along the top.
	if w > bh:
		canvas.draw_style_box(pill(Color(1, 1, 1, 0.55), bh * 0.22), Rect2(fill.position + Vector2(bh * 0.4, bh * 0.16), Vector2(w - bh * 0.8, bh * 0.2)))

func pill(col: Color, h: float) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(h))
	sb.anti_aliasing = true
	return sb
