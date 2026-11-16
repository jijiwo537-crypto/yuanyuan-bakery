class_name PopText
extends Control
## Reward numbers and announcements in an extruded game-title style:
## a rounded display face (Fredoka + 粉圓), a restrained two-tone gradient,
## a dark outline tinted to the colour family, a solid extruded side that
## gives the letters thickness, and a soft contact shadow. Each character is
## its own node so letters can land one after another; numbers roll like a
## slot machine and lock digit by digit.

## [fill top, fill bottom, outline, extrusion]
const PALETTES = {
	"gold":[Color("fff0a8"),Color("ffb31a"),Color("8a4300"),Color("5a2a00")],
	"orange":[Color("ffe0b0"),Color("ff8a3d"),Color("8a3000"),Color("5c1f00")],
	"exp":[Color("d6f6ff"),Color("3aa6f2"),Color("0f3d82"),Color("082858")],
	"pink":[Color("ffd3e2"),Color("ff5a93"),Color("8a1744"),Color("5c0d2c")],
	"mint":[Color("d8fbe8"),Color("35c286"),Color("0e5a3b"),Color("083d27")],
	"cream":[Color("fffaf0"),Color("f6d9a8"),Color("6b4426"),Color("452a15")],
	"night":[Color("f4eeff"),Color("a993ff"),Color("33246f"),Color("1f164a")],
}
const DEPTH = 4

var text = ""
var px = 48
var palette = "gold"
var glyphs: Array = []
var icon_rect: TextureRect
var t = 0.0
var life = 1.6
var mode = "reward"
var roll = 0.0
var stagger = 0.035
var wave = 1.0
var rainbow = false
var rise = 40.0
var origin = Vector2.ZERO
var width = 0.0

## Creates a popup centred on `at` inside `parent`.
static func spawn(parent: Node, at: Vector2, label: String, size_px: int, colors: String = "gold", icon: Texture2D = null, digits_roll: float = 0.0, duration: float = 1.6) -> PopText:
	var p = PopText.new()
	# The Latin "!" sits tighter than the full-width one in this face.
	p.text = label.replace("！","!")
	p.px = size_px
	p.palette = colors
	p.roll = digits_roll
	p.life = duration
	p.origin = at
	parent.add_child(p)
	p.build(icon)
	p.position = at
	return p

func label_for(ch: String, f: Font, color: Color, outline: Color, outline_px: int) -> Label:
	var l = Label.new()
	l.text = ch
	l.add_theme_font_override("font",f)
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",color)
	l.add_theme_color_override("font_outline_color",outline)
	l.add_theme_constant_override("outline_size",outline_px)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func build(icon: Texture2D = null) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f = UIKit.display()
	var cols: Array = PALETTES.get(palette,PALETTES.gold)
	var gap = px*0.02
	var widths = []
	width = 0.0
	for ch in text:
		var w = f.get_string_size(ch,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		widths.append(w)
		width += w+gap
	var icon_w = px*1.2 if icon else 0.0
	width += icon_w
	var ascent = f.get_ascent(px)
	var ol = maxi(8,int(px*0.34))
	var step = px*0.028
	# Layers, back to front: shadow, extrusion slices, outline, face.
	var layer_count = 3+DEPTH
	var roots = []
	for k in range(layer_count):
		var root_layer = Control.new()
		root_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(root_layer)
		roots.append(root_layer)
	var x = -width*0.5
	for i in range(text.length()):
		var holders = []
		var labels = []
		var cx = x+widths[i]*0.5
		for li in range(layer_count):
			var holder = Control.new()
			holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.position = Vector2(cx,0)
			holder.scale = Vector2.ZERO
			roots[li].add_child(holder)
			holders.append(holder)
			var l: Label
			var base = Vector2(-widths[i]*0.5,-ascent*0.6)
			if li == 0:
				l = label_for(text[i],f,Color(0.1,0.04,0.02,0.28),Color(0.1,0.04,0.02,0.28),ol+int(px*0.06))
				l.position = base+Vector2(0,step*(DEPTH+2.5))
			elif li <= DEPTH:
				l = label_for(text[i],f,cols[3],cols[3],ol)
				l.position = base+Vector2(0,step*(DEPTH+1-li))
			elif li == DEPTH+1:
				l = label_for(text[i],f,cols[2],cols[2],ol)
				l.position = base
			else:
				l = label_for(text[i],f,Color(1,1,1),Color(0,0,1),0)
				l.position = base
				var m = ShaderMaterial.new()
				m.shader = preload("res://shaders/candy_text.gdshader")
				m.set_shader_parameter("top_color",cols[0])
				m.set_shader_parameter("mid_color",cols[0].lerp(cols[1],0.55))
				m.set_shader_parameter("bottom_color",cols[1])
				m.set_shader_parameter("top_y",ascent-px*0.74)
				m.set_shader_parameter("bottom_y",ascent+px*0.02)
				m.set_shader_parameter("gloss",0.1)
				l.material = m
			holder.add_child(l)
			labels.append(l)
		glyphs.append({"nodes":holders,"x":cx,"labels":labels,"char":text[i],"digit":text[i].is_valid_int(),"lock":0.0,"pop":0.0})
		x += widths[i]+gap
	if icon:
		icon_rect = TextureRect.new()
		icon_rect.texture = icon
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.size = Vector2(px*1.35,px*1.35)
		icon_rect.pivot_offset = icon_rect.size*0.5
		icon_rect.position = Vector2(x+px*0.02,-px*0.62)
		icon_rect.scale = Vector2.ZERO
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon_rect)
	var digit_i = 0
	var digits = count_digits()
	for g in glyphs:
		if g.digit:
			g.lock = roll*(0.5+0.5*float(digit_i)/maxf(1.0,float(digits-1)))
			digit_i += 1

func count_digits() -> int:
	var n = 0
	for ch in text: if ch.is_valid_int(): n += 1
	return n

func set_glyph(g: Dictionary, ch: String) -> void:
	for l in g.labels: l.text = ch

func _process(delta: float) -> void:
	t += delta
	var n = glyphs.size()
	for i in range(n):
		var g = glyphs[i]
		var k = clampf((t-i*stagger)/0.26,0,1)
		var s = lerpf(0.55,1.0,ShopCeremony.out_back(k,2.2)) if k > 0.0 else 0.0
		var out = clampf((t-(life-0.25)+(n-i)*0.015)/0.22,0,1) if mode != "hold" else 0.0
		g.pop = maxf(0.0,g.pop-delta*5.0)
		s *= (1.0-0.15*out)*(1.0+0.18*g.pop)
		var y = sin(t*5.0-i*0.55)*px*0.022*wave*k+(1.0-ShopCeremony.out_cubic(k))*px*0.3-out*px*0.25
		for node in g.nodes:
			node.scale = Vector2.ONE*s
			node.modulate.a = (1.0-out)*minf(1.0,k*3.0)
			node.position = Vector2(g.x,y)
		var m: ShaderMaterial = g.labels.back().material
		m.set_shader_parameter("flash",maxf(0.0,1.0-absf(t-i*stagger-0.12)*9.0)*0.45+g.pop*0.5)
		if g.digit:
			if t < g.lock:
				if int(t*28) != int((t-delta)*28): set_glyph(g,str(randi()%10))
			elif not g.has("locked"):
				g.locked = true
				set_glyph(g,g.char)
				if roll > 0.0: g.pop = 1.0
	if icon_rect:
		var k = clampf((t-n*stagger)/0.3,0,1)
		var out = clampf((t-(life-0.25))/0.22,0,1) if mode != "hold" else 0.0
		icon_rect.scale = Vector2.ONE*(ShopCeremony.out_back(k,2.4)*(1.0-0.15*out))
		icon_rect.rotation = sin(t*4.0)*0.08
		icon_rect.modulate.a = 1.0-out
	if mode == "reward":
		position = origin+Vector2(0,-rise*ShopCeremony.out_cubic(t/0.5)-t*8.0)
		if t >= life: queue_free()
