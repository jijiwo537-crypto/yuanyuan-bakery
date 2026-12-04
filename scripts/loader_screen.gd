extends CanvasLayer
## The one loading screen, from the first frame until the shop is ready:
## the boot launcher (update check, content load) and main's shader warm-up
## both drive this same overlay, so the player sees a single continuous stage.

const FONT = preload("res://assets/fonts/NotoSansTC-Regular.otf")
const BG = Color("fbf1e3")
const INK = Color("8a6a58")
const SOFT = Color("c9a892")
const PINK = Color("f08ca0")
const TITLE = "圓圓的甜點店"
const TIPS = [
	"小訣竅：每位客人都有自己最愛的甜點",
	"小訣竅：把甜點送給皮皮，圓圓會特別開心",
	"小訣竅：按空白鍵也可以轉扭蛋喔",
	"小訣竅：試著解鎖全部的成就吧",
	"今天也一起開店吧！",
]

var target := 0.0
var shown := 0.0
var status := "準備中"
var t := 0.0
var tip_i := 0
var tip_t := 0.0
var leaving := false
var canvas: Control

func _init() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	tip_i = randi() % TIPS.size()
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
	tip_t += delta
	if tip_t > 3.6:
		tip_t = 0.0
		tip_i = (tip_i + 1) % TIPS.size()
	canvas.queue_redraw()

func paint() -> void:
	var s = canvas.size
	var c = s * 0.5
	var k = minf(s.x / 1600.0, s.y / 900.0)
	canvas.draw_rect(Rect2(Vector2.ZERO, s), BG)
	# Soft drifting sprinkles in the background.
	for i in 26:
		var seed_x = fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
		var seed_y = fposmod(sin(i * 78.233) * 12543.123, 1.0)
		var p = Vector2(seed_x * s.x, fposmod(seed_y * s.y - t * (14.0 + i % 5 * 6.0) * k, s.y + 40.0) - 20.0)
		p.x += sin(t * 0.8 + i) * 10.0 * k
		var col = [Color("f6c9d2"), Color("f3dcb6"), Color("cfe5d4"), Color("d9d2ef")][i % 4]
		col.a = 0.55
		var r = (4.0 + (i % 3) * 2.5) * k
		if i % 2 == 0:
			canvas.draw_circle(p, r, col)
		else:
			var a = t * 0.6 + i
			var d = Vector2(cos(a), sin(a)) * r * 1.6
			canvas.draw_line(p - d, p + d, col, r * 0.9, true)
	# Mascot: a little bun that hops, squashing as it lands.
	var hop = absf(sin(t * 3.2))
	var squash = 1.0 - pow(1.0 - hop, 6.0) * 0.18
	var base = c + Vector2(0, -150) * k
	var size = 62.0 * k
	var body_c = base + Vector2(0, -hop * 46.0 * k)
	canvas.draw_set_transform(base + Vector2(0, size * 0.95), 0.0, Vector2(1.0 - hop * 0.35, 0.22))
	canvas.draw_circle(Vector2.ZERO, size * 0.9, Color(0.55, 0.38, 0.3, 0.16 - hop * 0.08))
	canvas.draw_set_transform(body_c, sin(t * 3.2) * 0.06, Vector2(1.0 / squash, squash))
	canvas.draw_circle(Vector2.ZERO, size, Color("f4d19b"))
	canvas.draw_circle(Vector2(0, -size * 0.22), size * 0.86, Color("fae4bd"))
	canvas.draw_circle(Vector2(-size * 0.32, -size * 0.62), size * 0.18, Color(1, 1, 1, 0.65))
	var blink = 1.0 if fposmod(t, 3.1) > 0.12 else 0.15
	for sx in [-1.0, 1.0]:
		canvas.draw_set_transform(body_c + Vector2(sx * size * 0.34, size * 0.02) * Vector2(1.0 / squash, squash), 0.0, Vector2(1, blink))
		canvas.draw_circle(Vector2.ZERO, size * 0.085, Color("5a3d32"))
		canvas.draw_set_transform(body_c, sin(t * 3.2) * 0.06, Vector2(1.0 / squash, squash))
		canvas.draw_circle(Vector2(sx * size * 0.56, size * 0.22), size * 0.13, Color(0.96, 0.55, 0.6, 0.45))
	canvas.draw_arc(Vector2(0, size * 0.14), size * 0.11, 0.3, PI - 0.3, 12, Color("5a3d32"), 3.0 * k, true)
	canvas.draw_set_transform(Vector2.ZERO)
	# Title: each character bobs in a travelling wave.
	var fs = int(round(78 * k))
	var widths = []
	var total = 0.0
	for ch in TITLE:
		var w = FONT.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		widths.append(w)
		total += w
	var x = c.x - total * 0.5
	for i in TITLE.length():
		var y = c.y + 20.0 * k + sin(t * 2.4 - i * 0.55) * 7.0 * k
		var pos = Vector2(x, y)
		canvas.draw_string(FONT, pos + Vector2(0, 5) * k, TITLE[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.75, 0.5, 0.45, 0.25))
		canvas.draw_string_outline(FONT, pos, TITLE[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(10 * k), Color.WHITE)
		canvas.draw_string(FONT, pos, TITLE[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("e6788f"))
		x += widths[i]
	# Progress bar with moving candy stripes and a glossy top.
	var bw = 520.0 * k
	var bh = 22.0 * k
	var bar = Rect2(c.x - bw * 0.5, c.y + 90.0 * k, bw, bh)
	canvas.draw_style_box(pill(Color("efdcc6"), bh), bar.grow(4.0 * k))
	var fill_w = maxf(bh, bw * shown)
	var fill = Rect2(bar.position, Vector2(fill_w, bh))
	canvas.draw_style_box(pill(PINK, bh), fill)
	var stripe = 22.0 * k
	var off = fposmod(t * 40.0 * k, stripe * 2.0)
	var sx0 = fill.position.x - stripe * 2.0 + off
	while sx0 < fill.end.x:
		var pts = PackedVector2Array()
		for p in [Vector2(sx0, fill.end.y), Vector2(sx0 + stripe, fill.end.y), Vector2(sx0 + stripe + bh, fill.position.y), Vector2(sx0 + bh, fill.position.y)]:
			pts.append(Vector2(clampf(p.x, fill.position.x + bh * 0.3, fill.end.x - bh * 0.3), p.y))
		canvas.draw_colored_polygon(pts, Color(1, 1, 1, 0.18))
		sx0 += stripe * 2.0
	canvas.draw_style_box(pill(Color(1, 1, 1, 0.35), bh * 0.4), Rect2(fill.position + Vector2(bh * 0.4, bh * 0.15), Vector2(maxf(0.0, fill_w - bh * 0.8), bh * 0.28)))
	var pct = "%d%%" % int(round(shown * 100.0))
	var sfs = int(round(22 * k))
	canvas.draw_string(FONT, Vector2(bar.position.x, bar.end.y + 38.0 * k), status + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, sfs, INK)
	canvas.draw_string(FONT, Vector2(bar.position.x, bar.end.y + 38.0 * k), pct, HORIZONTAL_ALIGNMENT_RIGHT, bw, sfs, INK)
	# Rotating tip, cross-fading.
	var a = clampf(minf(tip_t / 0.4, (3.6 - tip_t) / 0.4), 0.0, 1.0)
	var tfs = int(round(20 * k))
	canvas.draw_string(FONT, Vector2(0, s.y - 60.0 * k), TIPS[tip_i], HORIZONTAL_ALIGNMENT_CENTER, s.x, tfs, Color(SOFT, a))

func pill(col: Color, h: float) -> StyleBoxFlat:
	var sb = StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(int(h))
	sb.anti_aliasing = true
	return sb
