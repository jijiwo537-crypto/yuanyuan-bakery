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
	var fs = int(round(26 * k))
	canvas.draw_string(FONT, Vector2(0, c.y - 18.0 * k), "載入中…", HORIZONTAL_ALIGNMENT_CENTER, s.x, fs, INK)
	var bw = 400.0 * k
	var bh = 8.0 * k
	var r = bh * 0.5
	var bar = Rect2(c.x - bw * 0.5, c.y + 8.0 * k, bw, bh)
	# Track: a soft recessed groove with a light lip underneath.
	canvas.draw_style_box(pill(Color(1, 1, 1, 0.7), bh + 2.0 * k), Rect2(bar.position + Vector2(0, 1.0 * k), bar.size))
	canvas.draw_style_box(pill(Color("eadac6"), bh), bar)
	canvas.draw_style_box(pill(Color(0.55, 0.4, 0.3, 0.08), bh * 0.5), Rect2(bar.position + Vector2(r, 0), Vector2(bw - bh, bh * 0.35)))
	var w = maxf(bh, bw * shown)
	var end = bar.position.x + w
	# Glow under the fill.
	for i in 3:
		var g = (i + 1) * 2.5 * k
		canvas.draw_style_box(pill(Color(0.95, 0.5, 0.6, 0.07), bh + g * 2.0), Rect2(bar.position - Vector2(g, g), Vector2(w + g * 2.0, bh + g * 2.0)))
	# Fill: left cap, gradient body, right cap.
	var c0 = Color("f9b4c1")
	var c1 = Color("ec7a93")
	var cm = c0.lerp(c1, clampf(shown, 0.0, 1.0))
	canvas.draw_circle(bar.position + Vector2(r, r), r, c0)
	if w > bh:
		var x0 = bar.position.x + r
		var x1 = end - r
		canvas.draw_polygon(PackedVector2Array([Vector2(x0, bar.position.y), Vector2(x1, bar.position.y), Vector2(x1, bar.end.y), Vector2(x0, bar.end.y)]), PackedColorArray([c0, cm, cm, c0]))
	canvas.draw_circle(Vector2(end - r, bar.position.y + r), r, cm)
	# Glossy top line and a sheen sweeping across the fill.
	if w > bh * 2.0:
		canvas.draw_line(Vector2(bar.position.x + r, bar.position.y + bh * 0.3), Vector2(end - r, bar.position.y + bh * 0.3), Color(1, 1, 1, 0.45), maxf(1.0, bh * 0.22), true)
		var sw = 60.0 * k
		var sx = bar.position.x + fposmod(t * 220.0 * k, w + sw * 2.0) - sw
		var a0 = maxf(sx - sw, bar.position.x + r)
		var a1 = minf(sx + sw, end - r)
		if a1 > a0:
			var mid = clampf(sx, a0, a1)
			var clear = Color(1, 1, 1, 0.0)
			var lit = Color(1, 1, 1, 0.4)
			canvas.draw_polygon(PackedVector2Array([Vector2(a0, bar.position.y), Vector2(mid, bar.position.y), Vector2(mid, bar.end.y), Vector2(a0, bar.end.y)]), PackedColorArray([clear, lit, lit, clear]))
			canvas.draw_polygon(PackedVector2Array([Vector2(mid, bar.position.y), Vector2(a1, bar.position.y), Vector2(a1, bar.end.y), Vector2(mid, bar.end.y)]), PackedColorArray([lit, clear, clear, lit]))
	# Leading spark.
	canvas.draw_circle(Vector2(end - r, bar.position.y + r), r * 1.9, Color(1, 0.75, 0.8, 0.25 + 0.15 * sin(t * 5.0)))
	canvas.draw_circle(Vector2(end - r, bar.position.y + r), r * 0.55, Color(1, 1, 1, 0.9))

func pill(col: Color, h: float) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(h))
	sb.anti_aliasing = true
	return sb
