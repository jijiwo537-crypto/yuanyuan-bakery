class_name PopText
extends Control
## Reward numbers and announcements ("+128", "+12 EXP", "完美出爐！") and the
## baking grades ("PERFECT!").
##
## One look, the game's own: a flat colour inside a thick cocoa ink line, in
## the bold face of the HUD, the same ink as the 3D shop. No gradient, no
## glow, nothing behind the letters. A word lands big and snaps to size,
## digits roll and lock left to right, then it drifts up and fades.
##
## Everything is one canvas item drawn in passes (outlines, then faces), so a
## neighbour's outline never covers a face. Sizes snap to a few tiers and
## `prewarm` rasterises their glyphs during loading, so nothing is rasterised
## while a reward plays.

## Looks. Widths (`outline`, `lip`, `halo`, `drop`) are visible widths as
## fractions of the font size.
##  font    which display family (see UIKit.display)
##  face    "tint" palette gradient, "paper" cream with the palette at the
##          foot, "white", "flat" one pastel tone, "deep" the dark tone
##  ink     outline colour: "deep" dark tone of the palette, "cocoa" the HUD's
##          ink brown, "cream" a light keyline
##  shadow  "contact" one tight shade, "soft" a blurred shade (many faint
##          copies), "none"
##  drop    hard offset shadow in the dark tone, as in two-colour printing
##  halo    white sticker border outside the outline
##  bounce  0 = letters fade and settle, 1 = drop in with squash and sparkle
##  track   extra space between letters
const STYLES = {
	# The house look: one flat colour inside a thick cocoa ink line, in the same
	# bold face as the HUD and the same ink as the 3D shop. No gradient, no depth.
	"ink":{"font":"house","face":"solid","ink":"cocoa","outline":0.11,"lip":0.0,"halo":0.0,"gloss":0.0,"shadow":"none","drop":0.0,"bounce":0.0,"track":0.0,"tilt":0.0,"plain":true},
	"candy":{"font":"house","face":"tint","ink":"deep","outline":0.085,"lip":0.055,"halo":0.025,"gloss":0.2,"shadow":"none","drop":0.11,"bounce":0.65,"track":0.012,"tilt":0.025,"plain":false,"spectrum":0.94},
	"prism":{"font":"house","face":"tint","ink":"deep","outline":0.1,"lip":0.09,"halo":0.055,"gloss":0.34,"shadow":"none","drop":0.15,"bounce":1.0,"track":0.02,"tilt":0.045,"plain":false,"spectrum":0.88},
	"ceremony":{"font":"house","face":"tint","ink":"cocoa","outline":0.095,"lip":0.07,"halo":0.055,"gloss":0.28,"shadow":"none","drop":0.12,"bounce":0.85,"track":0.024,"tilt":0.02,"plain":false,"spectrum":0.53},
}
## Godot's outline size is roughly three times the width that ends up visible.
const STROKE = 3.0
## Flat fills for the house look, taken from the game's own colour chips.
const SOLID = {"gold":Color("f8c85e"),"orange":Color("f9a65a"),"exp":Color("9fd3ea"),"pink":Color("f590a0"),"mint":Color("7ccfaf"),"cream":Color("fff7e8"),"night":Color("b9a8f0"),"grey":Color("c9b8a8")}
static var style = "candy"

static func set_style(name: String) -> void:
	style = name if STYLES.has(name) else "ink"

## [face top, face bottom, lip (side of the letter), ink (outline)]
const PALETTES = {
	"gold":[Color("fff0a6"),Color("ffb52e"),Color("d9790b"),Color("6b3a10")],
	"orange":[Color("ffd9a0"),Color("ff8f3a"),Color("d15a14"),Color("6e2e0c")],
	"exp":[Color("c9f1ff"),Color("58bdff"),Color("2a86d9"),Color("143f75")],
	"pink":[Color("ffd0df"),Color("ff729f"),Color("d6417a"),Color("7a2145")],
	"mint":[Color("d2fbe6"),Color("58dba6"),Color("27a878"),Color("12533e")],
	"cream":[Color("ffffff"),Color("ffe7bd"),Color("d3a97d"),Color("4a2f27")],
	"night":[Color("ece6ff"),Color("a993ff"),Color("6d57d8"),Color("271c57")],
	"grey":[Color("f4efe9"),Color("c9bcae"),Color("9c8d7f"),Color("4a3e36")],
	"star":[Color("fff2bd"),Color("f7bc69"),Color("df75ae"),Color("713657")],
	"busy":[Color("eafcf8"),Color("9adfdf"),Color("75a6d8"),Color("375473")],
}
## The lively grade and reward fills sweep through a bounded set of hues.
## Only a prism grade traverses the whole wheel.
const HUE_RANGES = {
	"gold":Vector2(0.055,0.14), "orange":Vector2(0.01,0.17),
	"exp":Vector2(0.53,0.25), "pink":Vector2(0.87,0.27),
	"mint":Vector2(0.32,0.29), "cream":Vector2(0.08,0.09),
	"night":Vector2(0.67,0.16), "grey":Vector2(0.075,0.045),
	"star":Vector2(0.86,0.30), "busy":Vector2(0.42,0.24),
}
const TIERS = [26,32,40,48,58,70,84,104,118]

var text = ""
var px = 48
var palette = "gold"
var glyphs: Array = []
var icon: Texture2D
var t = 0.0
var life = 1.6
var mode = "reward"
var roll = 0.0
var stagger = 0.035
var wave = 1.0
var rainbow = false
var rise = 40.0
## "sad" letters sag and tilt instead of bouncing (a missed step).
var mood = "happy"
var origin = Vector2.ZERO
var width = 0.0
var glints: Array = []
var face_layer: Control
var face_material: ShaderMaterial
var look: Dictionary
## Which entry of STYLES this word uses (the baking grades always use "candy").
var look_name = "candy"
var cols: Array
var font: Font
var baseline = 0.0
var icon_x = 0.0
var word_scale = 1.0
var last_sweep = INF
## Which word this is in data/lettering.json ("coin", "grade_perfect" …);
## its colours there replace the palette's.
var kind = ""
var ink_color: Color = Color(0,0,0,0)
var lip_color: Color = Color(0,0,0,0)

static func stroke(size_px: int, visible: float) -> int:
	return maxi(3,int(round(size_px*visible*STROKE)))

static func tier(size_px: int) -> int:
	var best = TIERS[0]
	for s in TIERS:
		if absi(s-size_px) < absi(best-size_px): best = s
	return best

static func spawn(parent: Node, at: Vector2, label: String, size_px: int, colors: String = "gold", icon_tex: Texture2D = null, digits_roll: float = 0.0, duration: float = 1.6, look_name: String = "", word_kind: String = "") -> PopText:
	var p = PopText.new()
	p.kind = word_kind
	p.look_name = look_name if STYLES.has(look_name) else style
	p.text = label.replace("！","!").replace("？","?")
	p.px = tier(size_px)
	p.palette = colors
	p.roll = digits_roll
	p.life = duration
	p.origin = at
	p.icon = icon_tex
	parent.add_child(p)
	p.build()
	p.position = at
	return p

func build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	look = STYLES[look_name]
	font = UIKit.display(look.font)
	cols = PALETTES.get(palette,PALETTES.gold)
	width = 0.0
	var widths = []
	for ch in text:
		var w = font.get_string_size(ch,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		if ch == " ": w = px*0.24
		w += px*look.track
		widths.append(w)
		width += w
	var icon_w = px*1.12 if icon else 0.0
	width += icon_w
	# Optical centre of the capitals and numerals sits on the origin.
	baseline = px*0.35
	var x = -width*0.5
	var digit_i = 0
	var digits = 0
	for ch in text: if ch.is_valid_int(): digits += 1
	for i in range(text.length()):
		var g = {"x":x+widths[i]*0.5,"w":widths[i],"char":text[i],"show":text[i],"digit":text[i].is_valid_int(),"lock":0.0,"pop":0.0,"pos":Vector2.ZERO,"scale":Vector2.ZERO,"rot":0.0,"a":0.0,"flash":0.0,"lean":randf_range(-1,1)*look.tilt}
		if g.digit:
			g.lock = roll*(0.5+0.5*float(digit_i)/maxf(1.0,float(digits-1)))
			digit_i += 1
		glyphs.append(g)
		x += widths[i]
	icon_x = x+icon_w*0.5+px*0.04
	face_material = ShaderMaterial.new()
	face_material.shader = preload("res://shaders/candy_text.gdshader")
	var top: Color = cols[0]
	var bottom: Color = cols[1]
	match look.face:
		"light":
			top = Color("fffefa")
			bottom = Color("fff3da").lerp(cols[1],0.3)
		"paper":
			top = Color("fffdf6")
			bottom = Color("fff0d2").lerp(cols[1],0.5)
		"white":
			top = Color.WHITE
			bottom = Color("fff6ea")
		"solid":
			top = SOLID.get(palette,SOLID.gold)
			bottom = top
		"flat":
			top = cols[0].lerp(cols[1],0.3)
			bottom = top
		"deep":
			top = cols[3].lerp(cols[2],0.12)
			bottom = cols[3]
	face_material.set_shader_parameter("top_color",top)
	face_material.set_shader_parameter("mid_color",cols[1])
	face_material.set_shader_parameter("bottom_color",bottom)
	face_material.set_shader_parameter("spectrum",float(look.get("spectrum",0.0)))
	var hue: Vector2 = Vector2(0.055,0.82) if look_name == "prism" else HUE_RANGES.get(palette,Vector2(0.10,0.075))
	var lk = Lettering.look(kind)
	if not lk.is_empty():
		hue = Vector2(lk.start,lk.span)
		face_material.set_shader_parameter("spectrum_sat",lk.sat)
		face_material.set_shader_parameter("spectrum_val",lk.val)
		ink_color = lk.ink
		lip_color = lk.lip
		if not lk.tint.is_empty():
			face_material.set_shader_parameter("top_color",lk.tint[0])
			face_material.set_shader_parameter("mid_color",lk.tint[1])
			face_material.set_shader_parameter("bottom_color",lk.tint[1])
		if lk.custom:
			# A recoloured word also takes its soft undertone from its own hues.
			var mid_hue = fposmod(lk.start+lk.span*0.5,1.0)
			face_material.set_shader_parameter("top_color",Color.from_hsv(mid_hue,0.35*lk.sat/0.82,lk.val))
			face_material.set_shader_parameter("mid_color",Color.from_hsv(mid_hue,lk.sat,lk.val))
			face_material.set_shader_parameter("bottom_color",Color.from_hsv(mid_hue,lk.sat,lk.val))
	face_material.set_shader_parameter("hue_start",hue.x)
	face_material.set_shader_parameter("hue_span",hue.y)
	face_material.set_shader_parameter("top_y",baseline-px*0.72)
	face_material.set_shader_parameter("bottom_y",baseline+px*0.04)
	face_material.set_shader_parameter("gloss",look.gloss)
	face_material.set_shader_parameter("sweep_width",px*0.3)
	face_material.set_shader_parameter("word_width",width)
	face_layer = Control.new()
	face_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face_layer.material = face_material
	face_layer.draw.connect(draw_faces)
	add_child(face_layer)

func ink() -> Color:
	if ink_color.a > 0.0: return ink_color
	match look.ink:
		"cocoa": return UIKit.COCOA
		"cream": return Color("fff8ea")
	return cols[3]

func _process(delta: float) -> void:
	t += delta
	var n = glyphs.size()
	var land_all = n*stagger+0.22
	var sweep_t = clampf((t-land_all)/0.5,0,1)
	var plain: bool = look.get("plain",false)
	var current_sweep = lerpf(-px,width+px,sweep_t) if t > land_all and sweep_t < 1.0 and not plain else -100000.0
	if absf(current_sweep-last_sweep) > 0.01:
		face_material.set_shader_parameter("sweep",current_sweep)
		last_sweep = current_sweep
	for i in range(n):
		var g = glyphs[i]
		var k = clampf((t-i*(0.0 if plain else stagger))/(0.1 if plain else 0.26),0,1)
		var out = clampf((t-(life-0.28)+(n-i)*0.01)/0.26,0,1) if mode != "hold" else 0.0
		g.pop = maxf(0.0,g.pop-delta*6.0)
		# Drop in from just above, overshoot, then a soft squash as it lands.
		# Calm looks settle from 85% with a fade; lively ones overshoot and squash.
		var b: float = look.bounce
		var s = lerpf(lerpf(0.85,1.0,ShopCeremony.out_cubic(k)),ShopCeremony.out_back(k,2.4),b)
		var land = (maxf(0.0,1.0-absf(k-0.78)*5.0) if k < 1.0 else 0.0)*b
		var sx = s*(1.0+0.10*land+0.16*g.pop*b)*(1.0-0.12*out)
		var sy = s*(1.0-0.10*land+0.16*g.pop*b)*(1.0-0.12*out)
		var y = -(1.0-ShopCeremony.out_cubic(k))*px*lerpf(-0.18,0.45,b)+sin(t*3.6-i*0.55)*px*0.014*wave*k*b-out*px*0.3
		g.scale = Vector2(sx,sy) if k > 0.0 else Vector2.ZERO
		g.pos = Vector2(g.x,y)
		g.rot = (1.0-k)*-0.12*(1.0 if i%2 == 0 else -1.0)*b+g.lean
		if mood == "sad":
			g.rot = k*0.16*(1.0 if i%2 == 0 else -1.0)
			g.pos.y = ShopCeremony.out_cubic(k)*px*0.10*(1.0 if i%2 == 0 else 0.4)-out*px*0.1
			g.scale = Vector2.ONE*ShopCeremony.out_cubic(k)*(1.0-0.12*out) if k > 0.0 else Vector2.ZERO
		g.a = minf(1.0,k*lerpf(2.2,5.0,b))*(1.0-out)
		g.flash = (maxf(0.0,1.0-absf(t-i*stagger-0.2)*9.0)*0.55+g.pop*0.5)*b*(0.0 if plain else 1.0)
		if k >= 1.0 and not g.has("landed"):
			g.landed = true
			if g.char != " " and randf() < 0.3*b and not plain: glints.append({"p":Vector2(g.x+randf_range(-0.25,0.25)*px,randf_range(-0.5,-0.1)*px),"t":0.0})
		if g.digit:
			if t < g.lock:
				if int(t*30) != int((t-delta)*30): g.show = str(randi()%10)
			elif not g.has("locked"):
				g.locked = true
				g.show = g.char
				if roll > 0.0: g.pop = 1.0
	# The house look arrives as one word: it lands big and snaps to size.
	# (Applied in the draw transforms: scaling the node itself would make the
	# engine rasterise the glyphs again at every size on the way down.)
	if plain: word_scale = 1.0+0.8*maxf(0.0,1.0-t*6.0)
	for gl in glints: gl.t += delta
	glints = glints.filter(func(gl): return gl.t < 0.45)
	if mode == "reward":
		position = origin+Vector2(0,-rise*ShopCeremony.out_cubic(t/0.55)-t*5.0)
		if t >= life:
			queue_free()
			return
	queue_redraw()
	face_layer.queue_redraw()

func put(g: Dictionary, offset: Vector2 = Vector2.ZERO) -> void:
	draw_set_transform((g.pos+offset)*word_scale,g.rot,g.scale*word_scale)

## Back layers, one pass each across the whole word.
func _draw() -> void:
	var ol = stroke(px,look.outline)
	var lip = Vector2(0,px*look.lip)
	var halo = stroke(px,look.halo) if look.halo > 0.0 else 0
	var dark = ink()
	var deep: Color = ink_color if ink_color.a > 0.0 else cols[3]
	match look.shadow:
		"contact":
			for g in glyphs:
				if g.a <= 0.0 or g.char == " ": continue
				put(g,lip+Vector2(0,px*0.06))
				draw_string_outline(font,Vector2(-g.w*0.5,baseline),g.show,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ol+halo+stroke(px,0.035),Color(0.16,0.07,0.03,0.2*g.a))
		"soft":
			# A blurred shade: sixteen faint copies on two rings, set a little low.
			for g in glyphs:
				if g.a <= 0.0 or g.char == " ": continue
				for ring in [0.03,0.065]:
					for d in range(8):
						var o = Vector2(cos(TAU*d/8.0+ring*40.0),sin(TAU*d/8.0+ring*40.0))*px*ring+Vector2(0,px*0.055)
						put(g,o)
						var shade = Color(0.2,0.09,0.04,0.05*g.a)
						if look.outline > 0.0: draw_string_outline(font,Vector2(-g.w*0.5,baseline),g.show,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ol,shade)
						else: draw_string(font,Vector2(-g.w*0.5,baseline),g.show,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(shade,0.1*g.a))
	if look.drop > 0.0:
		for g in glyphs:
			if g.a <= 0.0 or g.char == " ": continue
			put(g,Vector2(px*look.drop,px*look.drop*1.1))
			draw_string_outline(font,Vector2(-g.w*0.5,baseline),g.show,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ol,Color(deep,g.a))
	if halo > 0:
		for g in glyphs:
			if g.a <= 0.0 or g.char == " ": continue
			put(g)
			draw_string_outline(font,Vector2(-g.w*0.5,baseline),g.show,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ol+halo,Color(1,1,1,g.a))
	for g in glyphs:
		if g.a <= 0.0 or g.char == " " or look.outline <= 0.0: continue
		for o in ([lip,Vector2.ZERO] if look.lip > 0.0 else [Vector2.ZERO]):
			put(g,o)
			draw_string_outline(font,Vector2(-g.w*0.5,baseline),g.show,HORIZONTAL_ALIGNMENT_LEFT,-1,px,ol,Color(dark,g.a))
	if look.lip > 0.0:
		var side: Color = cols[2] if look.ink != "cocoa" else cols[2].lerp(UIKit.COCOA,0.25)
		if lip_color.a > 0.0: side = lip_color
		for g in glyphs:
			if g.a <= 0.0 or g.char == " ": continue
			put(g,lip)
			draw_string(font,Vector2(-g.w*0.5,baseline),g.show,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(side,g.a))
	if icon:
		var n = glyphs.size()
		var k = clampf((t-n*stagger)/0.3,0,1)
		var out = clampf((t-(life-0.28))/0.26,0,1) if mode != "hold" else 0.0
		var s = ShopCeremony.out_back(k,2.6)*(1.0-0.12*out)
		var side_px = px*1.22
		draw_set_transform(Vector2(icon_x,-px*0.02-out*px*0.3)*word_scale,(1.0-k)*0.7+sin(t*3.6)*0.05,Vector2.ONE*s*word_scale)
		draw_texture_rect(icon,Rect2(-Vector2(side_px,side_px)*0.5,Vector2(side_px,side_px)),false,Color(1,1,1,1.0-out))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

## Faces, then the small glints that flare on a few letters as they land.
## The vertex colour carries per-letter data for the shader:
## r = where the letter sits across the word, g = flash, a = opacity.
func draw_faces() -> void:
	var f = face_layer
	for g in glyphs:
		if g.a <= 0.0 or g.char == " ": continue
		f.draw_set_transform(g.pos*word_scale,g.rot,g.scale*word_scale)
		f.draw_string(font,Vector2(-g.w*0.5,baseline),g.show,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color((g.x+width*0.5)/maxf(1.0,width),g.flash,0.0,g.a))
	f.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	for gl in glints:
		var k = gl.t/0.45
		var s = px*0.26*sin(k*PI)
		if s < 1.5: continue
		# b = 1 marks plain white geometry for the shader.
		f.draw_colored_polygon(UIKit.star_points(gl.p,s,s*0.14,4,0.0),Color(0,0,1,1.0-k))

## Rasterises the glyphs the rewards use ([text, size] or [text, size, look]) in one
## off-screen draw during loading, and draws one faint letter on screen so the
## lettering shader's pipeline is compiled before the first reward.
static func prewarm(parent: Node, phrases: Array) -> void:
	var c = Control.new()
	c.position = Vector2(-4000,-4000)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		for p in phrases:
			var l: Dictionary = STYLES[p[2] if p.size() > 2 else style]
			var f = UIKit.display(l.font)
			var words = str(p[0]).replace("！","!").replace("？","?")
			var s = tier(int(p[1]))
			var ol = stroke(s,l.outline)
			var halo = stroke(s,l.halo) if l.halo > 0.0 else 0
			var sizes = {ol:true,ol+halo:true,ol+halo+stroke(s,0.035):true}
			c.draw_string(f,Vector2.ZERO,words,HORIZONTAL_ALIGNMENT_LEFT,-1,s,Color.WHITE)
			for o in sizes: c.draw_string_outline(f,Vector2.ZERO,words,HORIZONTAL_ALIGNMENT_LEFT,-1,s,o,Color.WHITE))
	parent.add_child(c)
	var probe = spawn(parent,Vector2(4,4),"0",26,"gold",null,0.0,0.2)
	probe.modulate.a = 0.02
	await parent.get_tree().process_frame
	await parent.get_tree().process_frame
	c.queue_free()
