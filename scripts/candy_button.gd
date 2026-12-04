class_name CandyButton
extends Button
## A chunky button with a physical lip: the face sinks when pressed and springs
## back. Text may contain {coin} {star} {heart} tokens that render as 3D icons.

var palette = "strawberry"
var font_px = 22
var radius = -1.0
var depth = 6.0
var ink_width = 3.0
var ghost = false
var breathe = false
var text_color = UIKit.WHITE
var sink = 0.0
var hover_glow = 0.0
var t = 0.0

func _init() -> void:
	clip_text = true
	focus_mode = Control.FOCUS_NONE
	# Let a drag that starts on a button still scroll its list.
	mouse_filter = Control.MOUSE_FILTER_PASS
	for key in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		add_theme_stylebox_override(key,StyleBoxEmpty.new())
	for key in ["font_color","font_hover_color","font_pressed_color","font_disabled_color","font_focus_color","font_hover_pressed_color"]:
		add_theme_color_override(key,Color(0,0,0,0))
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button_down.connect(func(): bounce(0.94,0.07))
	button_up.connect(func(): bounce(1.0,0.32,true))
	mouse_entered.connect(func(): if not disabled: bounce(1.03,0.16))
	mouse_exited.connect(func(): bounce(1.0,0.2))

func bounce(target: float, time: float, elastic: bool = false) -> void:
	pivot_offset = size*0.5
	var tw = create_tween()
	if elastic: tw.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	else: tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self,"scale",Vector2.ONE*target,time)

func _process(delta: float) -> void:
	t += delta
	var before = Vector2(sink,hover_glow)
	var target = 1.0 if get_draw_mode() in [DRAW_PRESSED,DRAW_HOVER_PRESSED] else 0.0
	sink = move_toward(sink,target,delta*14.0)
	var glow_target = 1.0 if get_draw_mode() == DRAW_HOVER else 0.0
	hover_glow = move_toward(hover_glow,glow_target,delta*6.0)
	var animating = breathe and not disabled
	# Highlighted buttons only get the shine sweep: buttons never pulse in size.
	# Live 3D icons update through their viewport texture without a redraw.
	if animating or before != Vector2(sink,hover_glow): queue_redraw()

func _draw() -> void:
	var r = radius if radius >= 0 else minf(size.y*0.5,22.0)
	var colors: Array = UIKit.PALETTES.get("locked" if disabled else palette,UIKit.PALETTES.strawberry)
	var face: Color = colors[0]
	var lip: Color = colors[1]
	var fg = text_color
	if disabled: fg = Color("fbf4ea")
	var lift = depth*sink
	if ghost:
		if hover_glow > 0.01: draw_style_box(UIKit.box(Color(1,1,1,0.16*hover_glow),r),Rect2(Vector2.ZERO,size))
	else:
		face = face.lightened(0.06*hover_glow)
		var face_rect = Rect2(Vector2(0,lift),Vector2(size.x,size.y-depth))
		UIKit.soft_shadow(self,Rect2(Vector2(0,depth*0.5),Vector2(size.x,size.y-depth*0.5)),r,0.7*(1.0-sink*0.6),4)
		draw_style_box(UIKit.box(UIKit.COCOA,r+ink_width),Rect2(Vector2(-ink_width,lift-ink_width),Vector2(size.x+ink_width*2,size.y-lift+ink_width*2)))
		draw_style_box(UIKit.box(lip,r),Rect2(Vector2(0,lift),Vector2(size.x,size.y-lift)))
		draw_style_box(UIKit.box(face,r),face_rect)
		var gloss = Rect2(face_rect.position+Vector2(r*0.55,3),Vector2(face_rect.size.x-r*1.1,face_rect.size.y*0.34))
		if gloss.size.x > 4: draw_style_box(UIKit.box(Color(1,1,1,0.32),minf(r,gloss.size.y*0.5)),gloss)
		if breathe and not disabled:
			var sweep = fposmod(t*0.45,1.6)-0.3
			if sweep > 0 and sweep < 1 and face_rect.size.x > r*2.2:
				var x = face_rect.position.x+face_rect.size.x*sweep
				# Kept inside the rounded face so the shine never spills past the edge.
				var lo = face_rect.position.x+r*0.8
				var hi = face_rect.end.x-r*0.8
				var top = face_rect.position.y+4
				var bot = face_rect.end.y-4
				var shine = PackedVector2Array([Vector2(clampf(x,lo,hi),top),Vector2(clampf(x+18,lo,hi),top),Vector2(clampf(x+4,lo,hi),bot),Vector2(clampf(x-14,lo,hi),bot)])
				draw_colored_polygon(shine,Color(1,1,1,0.22))
	draw_caption(Rect2(Vector2(0,lift),Vector2(size.x,size.y-(0.0 if ghost else depth))),fg)

static var token_rx: RegEx
var cached_text = "<none>"
var cached_init = false
var cached_parts: Array = []

func caption_parts() -> Array:
	if cached_init and cached_text == text: return cached_parts
	cached_init = true
	if token_rx == null:
		token_rx = RegEx.new()
		token_rx.compile("\\{(coin|star|heart|gift)\\}")
	cached_text = text
	cached_parts = []
	var cursor = 0
	for m in token_rx.search_all(text):
		if m.get_start() > cursor: cached_parts.append(text.substr(cursor,m.get_start()-cursor))
		cached_parts.append({"icon":m.get_string(1)})
		cursor = m.get_end()
	if cursor < text.length(): cached_parts.append(text.substr(cursor))
	return cached_parts

func draw_caption(area: Rect2, fg: Color) -> void:
	var f = UIKit.bold()
	var parts = caption_parts()
	var icon_size = font_px*1.9
	var width = 0.0
	for p in parts:
		width += icon_size*0.9 if p is Dictionary else f.get_string_size(p,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px).x
	var x = area.position.x+(area.size.x-width)*0.5
	var baseline = area.position.y+area.size.y*0.5+font_px*0.36
	# Light text gets a cocoa outline; dark text never does (a dark outline
	# around dark strokes fills the gaps and the characters clot together).
	var dark_text = fg.get_luminance() < 0.5
	var outline = 0 if (ghost or dark_text) else maxi(3,int(font_px*0.2))
	var outline_color = Color(UIKit.COCOA,0.85) if not disabled else Color("a3958a")
	for p in parts:
		if p is Dictionary:
			var tex = IconStudio.tex(p.icon+"_still") if p.icon in ["coin","star"] else IconStudio.tex(p.icon)
			if tex: draw_texture_rect(tex,Rect2(Vector2(x-icon_size*0.05,area.position.y+area.size.y*0.5-icon_size*0.52),Vector2(icon_size,icon_size)),false,Color(1,1,1,0.55) if disabled else Color.WHITE)
			x += icon_size*0.9
		else:
			if outline > 0: draw_string_outline(f,Vector2(x,baseline),p,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px,outline,outline_color)
			draw_string(f,Vector2(x,baseline),p,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px,fg)
			x += f.get_string_size(p,HORIZONTAL_ALIGNMENT_LEFT,-1,font_px).x
