class_name UIKit
extends RefCounted
## Shared look for every 2D surface: cream paper, cocoa ink outlines that match
## the 3D storybook stroke, and chunky candy buttons with a physical lip.

const COCOA = Color("4a2f27")
const COCOA_SOFT = Color("7a5646")
const CREAM = Color("fff7e8")
const PAPER = Color("fbedd3")
const PAPER_DEEP = Color("f0dbb6")
const TEXT = Color("5b3a2e")
const TEXT_MUTED = Color("9a7a62")
const WHITE = Color("fffaf0")
const SHADOW = Color(0.16,0.09,0.05,0.30)

const PALETTES = {
	"strawberry": [Color("f590a0"),Color("c45d70")],
	"mint": [Color("7ccfaf"),Color("3f8f74")],
	"teal": [Color("3e8278"),Color("23504a")],
	"honey": [Color("f8c85e"),Color("c78b2b")],
	"paper": [Color("fff7e8"),Color("d9bf98")],
	"sky": [Color("9fd3ea"),Color("5a97b3")],
	"locked": [Color("d9cfc2"),Color("ab9d8c")],
}

static var _font: Font
static var _bold: FontVariation

static func font() -> Font:
	if _font == null: _font = load("res://assets/fonts/NotoSansTC-Regular.otf")
	return _font

## Display families for reward lettering and the baking game, each a Latin
## face for numerals and a Traditional Chinese face of matching weight (subsets
## built by tools/build_fonts.py), then Noto Sans TC for anything missing.
const DISPLAY_FAMILIES = {
	"round":["Fredoka-Bold","ChironGoRoundTC-Heavy"],
	"serif":["Fraunces-Soft","NotoSerifTC-Black"],
	"hand":["LXGWWenKaiTC-Bold",""],
	"sans":["Nunito-ExtraBold","NotoSansTC-Bold"],
}
static var display_family = "round"
static var _displays := {}
static func display(family: String = "") -> FontVariation:
	if family == "": family = display_family
	if not _displays.has(family):
		var files: Array = DISPLAY_FAMILIES.get(family,DISPLAY_FAMILIES.round)
		var spare = FontVariation.new()
		spare.base_font = font()
		spare.variation_embolden = 1.1
		var chain: Array[Font] = [spare]
		if files[1] != "":
			var cjk = FontVariation.new()
			cjk.base_font = load("res://assets/fonts/%s.ttf" % files[1])
			cjk.fallbacks = chain
			chain = [cjk]
		var face = FontVariation.new()
		face.base_font = load("res://assets/fonts/%s.ttf" % files[0])
		# The brush face has no heavier weight, so it is thickened a little.
		if family == "hand": face.variation_embolden = 0.9
		face.fallbacks = chain
		_displays[family] = face
	return _displays[family]

static func bold() -> FontVariation:
	if _bold == null:
		_bold = FontVariation.new()
		_bold.base_font = font()
		_bold.variation_embolden = 0.85
		_bold.spacing_glyph = 1
	return _bold

static func box(color: Color, radius: float, border: Color = Color.TRANSPARENT, border_width: int = 0) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(int(radius))
	s.corner_detail = 10
	s.anti_aliasing_size = 0.8
	if border_width > 0:
		s.border_color = border
		s.set_border_width_all(border_width)
	return s

static func soft_shadow(ci: CanvasItem, rect: Rect2, radius: float, strength: float = 1.0, offset: float = 7.0) -> void:
	var s = box(Color(0,0,0,0),radius)
	s.shadow_color = Color(SHADOW.r,SHADOW.g,SHADOW.b,SHADOW.a*strength)
	s.shadow_size = 10
	s.shadow_offset = Vector2(0,offset)
	ci.draw_style_box(s,rect)

## A raised candy surface: ink outline, darker lip under the face, glossy top.
static func candy(ci: CanvasItem, rect: Rect2, radius: float, face: Color, lip: Color, depth: float = 6.0, ink: float = 3.0, shadow: float = 1.0) -> void:
	if shadow > 0: soft_shadow(ci,Rect2(rect.position+Vector2(0,depth*0.5),rect.size),radius,shadow,5)
	var outer = Rect2(rect.position-Vector2(ink,ink),rect.size+Vector2(ink*2,ink*2+depth))
	ci.draw_style_box(box(COCOA,radius+ink),outer)
	ci.draw_style_box(box(lip,radius),Rect2(rect.position+Vector2(0,depth),rect.size))
	ci.draw_style_box(box(face,radius),rect)
	var gloss = Rect2(rect.position+Vector2(radius*0.45,3),Vector2(rect.size.x-radius*0.9,rect.size.y*0.36))
	ci.draw_style_box(box(Color(1,1,1,0.28),minf(radius,gloss.size.y*0.5)),gloss)
	ci.draw_style_box(box(Color(0,0,0,0.07),radius),Rect2(rect.position+Vector2(0,rect.size.y*0.72),Vector2(rect.size.x,rect.size.y*0.28)))
	# Keep the bottom edge crisp after the shade band.
	var bottom = box(Color(0,0,0,0),radius,face.darkened(0.12),2)
	bottom.border_width_top = 0; bottom.border_width_left = 0; bottom.border_width_right = 0
	ci.draw_style_box(bottom,rect)

## Paper card with a stitched inner seam.
static func paper(ci: CanvasItem, rect: Rect2, radius: float, fill: Color = PAPER, ink: float = 3.0, stitch: bool = true, shadow: float = 1.0) -> void:
	if shadow > 0: soft_shadow(ci,rect,radius,shadow,8)
	ci.draw_style_box(box(COCOA,radius+ink),rect.grow(ink))
	ci.draw_style_box(box(fill.darkened(0.06),radius),rect)
	ci.draw_style_box(box(fill,radius),Rect2(rect.position,rect.size-Vector2(0,4)))
	if stitch: dashed_round_rect(ci,rect.grow(-8),maxf(4,radius-7),Color(TEXT_MUTED.r,TEXT_MUTED.g,TEXT_MUTED.b,0.45))

static func dashed_round_rect(ci: CanvasItem, rect: Rect2, radius: float, color: Color, dash: float = 7.0, gap: float = 5.0, width: float = 1.6) -> void:
	var pts = round_rect_points(rect,radius,6)
	var total = 0.0
	var on = true
	var remaining = dash
	for i in range(pts.size()):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i+1)%pts.size()]
		var seg = a.distance_to(b)
		var t = 0.0
		while t < seg:
			var step = minf(remaining,seg-t)
			if on: ci.draw_line(a.lerp(b,t/seg),a.lerp(b,(t+step)/seg),color,width,true)
			t += step
			remaining -= step
			if remaining <= 0.001:
				on = not on
				remaining = dash if on else gap
		total += seg

static func round_rect_points(rect: Rect2, radius: float, detail: int = 6) -> PackedVector2Array:
	var pts = PackedVector2Array()
	var r = minf(radius,minf(rect.size.x,rect.size.y)*0.5)
	var corners = [rect.position+Vector2(rect.size.x-r,r),rect.end-Vector2(r,r),rect.position+Vector2(r,rect.size.y-r),rect.position+Vector2(r,r)]
	for c in range(4):
		for i in range(detail+1):
			var a = -PI/2+c*PI/2+PI/2*float(i)/detail
			pts.append(corners[c]+Vector2(cos(a),sin(a))*r)
	return pts

static func outlined_text(ci: CanvasItem, pos: Vector2, text: String, size: int, fill: Color, outline: Color = COCOA, outline_size: int = 6, width: float = -1, align: int = HORIZONTAL_ALIGNMENT_LEFT, f: Font = null) -> void:
	if f == null: f = bold()
	if outline_size > 0: ci.draw_string_outline(f,pos,text,align,width,size,outline_size,outline)
	ci.draw_string(f,pos,text,align,width,size,fill)

## Label factory with cartoon outline.
static func label(parent: Node, text: String, rect: Rect2, size: int = 20, color: Color = TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT, outline: int = 0, outline_color: Color = COCOA, heavy: bool = false) -> Label:
	var l = Label.new()
	l.text = text
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if heavy or outline > 0: l.add_theme_font_override("font",bold())
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	if outline > 0:
		l.add_theme_constant_override("outline_size",outline)
		l.add_theme_color_override("font_outline_color",outline_color)
	parent.add_child(l)
	return l

## Five-point puffy star outline, used for sparkles and rarity pips.
static func star_points(center: Vector2, outer: float, inner: float, points: int = 5, rotation: float = -PI/2) -> PackedVector2Array:
	var pts = PackedVector2Array()
	for i in range(points*2):
		var r = outer if i%2 == 0 else inner
		var a = rotation+i*PI/points
		pts.append(center+Vector2(cos(a),sin(a))*r)
	return pts

static func heart_points(center: Vector2, size: float) -> PackedVector2Array:
	var pts = PackedVector2Array()
	for i in range(28):
		var t = TAU*i/28.0
		var x = 16*pow(sin(t),3)
		var y = -(13*cos(t)-5*cos(2*t)-2*cos(3*t)-cos(4*t))
		pts.append(center+Vector2(x,y)*size/32.0)
	return pts

static func inked_polygon(ci: CanvasItem, pts: PackedVector2Array, fill: Color, ink: float = 2.5) -> void:
	ci.draw_colored_polygon(pts,fill)
	var loop = pts.duplicate()
	loop.append(pts[0])
	ci.draw_polyline(loop,COCOA,ink,true)

static func inked_circle(ci: CanvasItem, c: Vector2, r: float, fill: Color, ink: float = 3.0) -> void:
	ci.draw_circle(c,r+ink,COCOA)
	ci.draw_circle(c,r,fill)

static func pop_in(node: CanvasItem, delay: float = 0.0, from: float = 0.3) -> void:
	if node is Control: node.pivot_offset = node.size*0.5
	node.scale = Vector2.ONE*from
	node.modulate.a = 0
	var tw = node.create_tween().set_parallel(true)
	tw.tween_property(node,"scale",Vector2.ONE,0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(delay)
	tw.tween_property(node,"modulate:a",1.0,0.16).set_delay(delay)

static func punch(node: CanvasItem, amount: float = 0.18, time: float = 0.35) -> void:
	if node is Control: node.pivot_offset = node.size*0.5
	var tw = node.create_tween()
	tw.tween_property(node,"scale",Vector2.ONE*(1.0+amount),time*0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(node,"scale",Vector2.ONE,time*0.7).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


## The cream HUD pill shared by every corner widget: soft shadow, cocoa rim,
## a beige lip underneath and a faint top gloss.
static func hud_pill(ci: CanvasItem, body: Rect2) -> void:
	var r = body.size.y*0.5
	soft_shadow(ci,body,r,0.8,5)
	ci.draw_style_box(box(COCOA,r+3),body.grow(3))
	ci.draw_style_box(box(Color("efdcbc"),r),body)
	ci.draw_style_box(box(CREAM,r),Rect2(body.position,body.size-Vector2(0,3)))
	ci.draw_style_box(box(Color(1,1,1,0.55),r*0.5),Rect2(body.position+Vector2(r*0.9,3),Vector2(body.size.x-r*1.8,body.size.y*0.22)))

## Slim rounded progress track with a glossy fill.
static func slim_bar(ci: CanvasItem, bar: Rect2, k: float, fill: Color) -> Rect2:
	var r = bar.size.y*0.5
	ci.draw_style_box(box(Color("e9d9bf"),r),bar)
	ci.draw_style_box(box(Color(0,0,0,0.06),r),Rect2(bar.position,Vector2(bar.size.x,bar.size.y*0.5)))
	var f = Rect2(bar.position,Vector2(maxf(bar.size.y,bar.size.x*clampf(k,0,1)),bar.size.y))
	if k > 0.0:
		ci.draw_style_box(box(fill,r),f)
		ci.draw_style_box(box(Color(1,1,1,0.45),r*0.5),Rect2(f.position+Vector2(r*0.6,1.5),Vector2(maxf(0,f.size.x-r*1.2),bar.size.y*0.32)))
	return f
