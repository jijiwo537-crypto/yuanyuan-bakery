class_name PopText
extends Control
## Chunky candy lettering for rewards and announcements, like the numbers in
## top casual games: a gradient fill with a gloss band, a light inner rim, a
## thick cocoa outline and a soft drop shadow. Every character is its own
## node so letters can pop in one after another, bob in a wave, and pop away.
## Numbers can roll like a slot machine before locking in, digit by digit.

const PALETTES = {
	"gold":[Color("fffbd0"),Color("ffd23f"),Color("f08c00")],
	"exp":[Color("effdff"),Color("78d9ff"),Color("2a7fe0")],
	"pink":[Color("ffe6f0"),Color("ff6fa5"),Color("cf2a68")],
	"mint":[Color("f0fff7"),Color("7fe3b8"),Color("21a06f")],
	"cream":[Color("ffffff"),Color("fff3d6"),Color("f2c98b")],
	"night":[Color("ffffff"),Color("dcd3ff"),Color("8f7ad8")],
}
const COCOA = Color("4a2f27")

var text = ""
var px = 48
var palette = "gold"
var glyphs: Array = []
var icon_rect: TextureRect
var t = 0.0
var life = 1.6
var mode = "reward"
var roll = 0.0
var stagger = 0.045
var wave = 1.0
var rainbow = false
var rise = 40.0
var done_out = false
var origin = Vector2.ZERO
var width = 0.0
var reduced = false

## Creates a popup centred on `at` inside `parent`.
static func spawn(parent: Node, at: Vector2, label: String, size_px: int, colors: String = "gold", icon: Texture2D = null, digits_roll: float = 0.0, duration: float = 1.6) -> PopText:
	var p = PopText.new()
	p.text = label
	p.px = size_px
	p.palette = colors
	p.roll = digits_roll
	p.life = duration
	p.origin = at
	parent.add_child(p)
	p.build(icon)
	p.position = at
	return p

func build(icon: Texture2D = null) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var f = UIKit.bold()
	var gap = -px*0.04
	var widths = []
	width = 0.0
	for ch in text:
		var w = f.get_string_size(ch,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		widths.append(w)
		width += w+gap
	var icon_w = px*1.25 if icon else 0.0
	width += icon_w
	var x = -width*0.5
	var ascent = f.get_ascent(px)
	# Three layers so no letter's outline ever covers its neighbour's face.
	var roots = []
	for k in range(3):
		var root_layer = Control.new()
		root_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(root_layer)
		roots.append(root_layer)
	for i in range(text.length()):
		var holders = []
		var labels = []
		for li in range(3):
			var layer = ["shadow","outline","fill"][li]
			var holder = Control.new()
			holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
			holder.position = Vector2(x+widths[i]*0.5,0)
			roots[li].add_child(holder)
			holders.append(holder)
			var l = Label.new()
			l.text = text[i]
			l.add_theme_font_override("font",f)
			l.add_theme_font_size_override("font_size",px)
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			l.position = Vector2(-widths[i]*0.5,-ascent*0.62)
			var ol = maxi(16,int(px*0.64))
			match layer:
				"shadow":
					l.add_theme_color_override("font_color",Color(0.12,0.04,0.02,0.5))
					l.add_theme_color_override("font_outline_color",Color(0.12,0.04,0.02,0.5))
					l.add_theme_constant_override("outline_size",ol)
					l.position += Vector2(px*0.04,px*0.12)
				"outline":
					l.add_theme_color_override("font_color",COCOA)
					l.add_theme_color_override("font_outline_color",COCOA)
					l.add_theme_constant_override("outline_size",ol)
				"fill":
					l.add_theme_color_override("font_color",Color(1,1,1))
					l.add_theme_color_override("font_outline_color",Color(0,0,1))
					l.add_theme_constant_override("outline_size",maxi(4,int(px*0.17)))
					var m = ShaderMaterial.new()
					m.shader = preload("res://shaders/candy_text.gdshader")
					var cols: Array = PALETTES.get(palette,PALETTES.gold)
					m.set_shader_parameter("top_color",cols[0])
					m.set_shader_parameter("mid_color",cols[1])
					m.set_shader_parameter("bottom_color",cols[2])
					m.set_shader_parameter("top_y",ascent-px*0.86)
					m.set_shader_parameter("bottom_y",ascent+px*0.06)
					l.material = m
			holder.add_child(l)
			holder.scale = Vector2.ZERO
			labels.append(l)
		glyphs.append({"nodes":holders,"x":x+widths[i]*0.5,"labels":labels,"char":text[i],"digit":text[i].is_valid_int(),"lock":0.0,"pop":0.0})
		x += widths[i]+gap
	if icon:
		icon_rect = TextureRect.new()
		icon_rect.texture = icon
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.size = Vector2(px*1.45,px*1.45)
		icon_rect.pivot_offset = icon_rect.size*0.5
		icon_rect.position = Vector2(x+px*0.02,-px*0.72-px*0.05)
		icon_rect.scale = Vector2.ZERO
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon_rect)
	# Digits lock left to right during the roll.
	var digit_i = 0
	for g in glyphs:
		if g.digit:
			g.lock = roll*(0.45+0.55*float(digit_i)/maxf(1.0,float(count_digits()-1)))
			digit_i += 1

func count_digits() -> int:
	var n = 0
	for ch in text: if ch.is_valid_int(): n += 1
	return n

func set_colors(name: String) -> void:
	var cols: Array = PALETTES.get(name,PALETTES.gold)
	for g in glyphs:
		var m: ShaderMaterial = g.labels[2].material
		m.set_shader_parameter("top_color",cols[0])
		m.set_shader_parameter("mid_color",cols[1])
		m.set_shader_parameter("bottom_color",cols[2])

func set_glyph(g: Dictionary, ch: String) -> void:
	for l in g.labels: l.text = ch

func _process(delta: float) -> void:
	t += delta
	var n = glyphs.size()+(1 if icon_rect else 0)
	for i in range(glyphs.size()):
		var g = glyphs[i]
		var k = clampf((t-i*stagger)/0.32,0,1)
		var s = ShopCeremony.out_back(k,3.0) if k < 1.0 else 1.0
		var out = clampf((t-(life-0.28)+(n-i)*0.02)/0.22,0,1) if mode != "hold" else 0.0
		g.pop = maxf(0.0,g.pop-delta*4.0)
		s *= (1.0+0.3*out)*(1.0+0.35*g.pop)
		for node in g.nodes:
			node.scale = Vector2.ONE*s
			node.modulate.a = 1.0-out
			node.rotation = (1.0-k)*-0.5
			node.position = Vector2(g.x,sin(t*7.0-i*0.65)*px*0.05*wave*k+(1.0-k)*px*0.4)
		var m: ShaderMaterial = g.labels[2].material
		m.set_shader_parameter("flash",maxf(0.0,1.0-absf(t-i*stagger-0.18)*7.0)*0.7)
		if rainbow:
			var h = fposmod(0.95+i*0.09+t*0.25,1.0)
			m.set_shader_parameter("top_color",Color.from_hsv(h,0.15,1.0))
			m.set_shader_parameter("mid_color",Color.from_hsv(h,0.55,1.0))
			m.set_shader_parameter("bottom_color",Color.from_hsv(fposmod(h+0.08,1.0),0.85,0.92))
		if g.digit:
			if t < g.lock:
				if int(t*30) != int((t-delta)*30): set_glyph(g,str(randi()%10))
			elif not g.has("locked"):
				g.locked = true
				set_glyph(g,g.char)
				m.set_shader_parameter("flash",1.0)
				g.pop = 1.0
	if icon_rect:
		var k = clampf((t-glyphs.size()*stagger)/0.35,0,1)
		var out = clampf((t-(life-0.28))/0.22,0,1) if mode != "hold" else 0.0
		icon_rect.scale = Vector2.ONE*(ShopCeremony.out_back(k,3.0)*(1.0+0.3*out))
		icon_rect.rotation = sin(t*5.0)*0.12
		icon_rect.modulate.a = 1.0-out
	if mode == "reward":
		position = origin+Vector2(0,-rise*ShopCeremony.out_cubic(t/0.6)-t*10.0)
		if t >= life: queue_free()
