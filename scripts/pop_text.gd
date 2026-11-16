class_name PopText
extends Control
## Reward numbers and announcements, styled like premium action-game damage
## and reward numbers rather than cute stickers:
##  * Rubik Black numerals (heavy Noto Sans TC for Chinese), slight italic lean
##  * a near-white polished face with only its lower half tinted
##  * a thin dark outline and a soft coloured glow aura behind
## and, above all, motion:
##  * letters slam in from the right with a speed lean that straightens on
##    impact, a white impact flash and a small overshoot
##  * digits roll and lock left to right, each lock gives a tiny kick
##  * a specular highlight sweeps across the whole word after it lands
##  * the glow breathes, glints sparkle on the letters, then the word lifts
##    away, letters spreading slightly as they fade

## [face top, face bottom, glow, outline]
const PALETTES = {
	"gold":[Color("fff8df"),Color("d6a251"),Color("dcb875"),UIKit.COCOA],
	"orange":[Color("fff2df"),Color("d59a72"),Color("e1b394"),UIKit.COCOA],
	"exp":[Color("f5fbf2"),Color("8dafb2"),Color("a9c9c8"),UIKit.COCOA],
	"pink":[Color("fff5e7"),Color("cb8d9b"),Color("e5b3bf"),UIKit.COCOA],
	"mint":[Color("f4f8dd"),Color("91b59c"),Color("b7d5bb"),UIKit.COCOA],
	"cream":[Color("fff9e9"),Color("dcc5a4"),Color("e6cfa8"),UIKit.COCOA],
	"night":[Color("f5edf2"),Color("a68da7"),Color("c8adc5"),UIKit.COCOA],
}
const LEAN = -0.18

var text = ""
var px = 48
var palette = "gold"
var glyphs: Array = []
var icon_rect: TextureRect
var t = 0.0
var life = 1.6
var mode = "reward"
var roll = 0.0
var stagger = 0.04
var wave = 1.0
var rainbow = false
var flourish = "reward"
var rise = 40.0
var origin = Vector2.ZERO
var width = 0.0
var glints: Array = []
var glow_color = Color.WHITE
var glint_layer: Control

static func spawn(parent: Node, at: Vector2, label: String, size_px: int, colors: String = "gold", icon: Texture2D = null, digits_roll: float = 0.0, duration: float = 1.6) -> PopText:
	var p = PopText.new()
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
	glow_color = cols[2]
	var gap = px*0.01
	var widths = []
	width = 0.0
	for ch in text:
		var w = f.get_string_size(ch,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
		widths.append(w)
		width += w+gap
	var icon_w = px*1.15 if icon else 0.0
	width += icon_w
	var ascent = f.get_ascent(px)
	var ol = maxi(5,int(px*0.17))
	# Three layers keep the raised lettering while avoiding two extra CanvasItems per glyph.
	var specs = [
		[Color(cols[2],0.27),int(px*0.32),Vector2.ZERO],
		[cols[3],ol,Vector2(px*0.02,px*0.05)],
		[Color.WHITE,0,Vector2.ZERO],
	]
	var roots = []
	for k in range(specs.size()):
		var root_layer = Node2D.new()
		add_child(root_layer)
		roots.append(root_layer)
	var x = -width*0.5
	for i in range(text.length()):
		var holders = []
		var labels = []
		var cx = x+widths[i]*0.5
		for li in range(specs.size()):
			var holder = Node2D.new()
			holder.position = Vector2(cx,0)
			holder.scale = Vector2.ZERO
			roots[li].add_child(holder)
			holders.append(holder)
			var sp = specs[li]
			var l = label_for(text[i],f,sp[0],sp[0],sp[1])
			l.position = Vector2(-widths[i]*0.5,-ascent*0.62)+sp[2]
			if li == specs.size()-1:
				var m = ShaderMaterial.new()
				m.shader = preload("res://shaders/candy_text.gdshader")
				m.set_shader_parameter("top_color",cols[0])
				m.set_shader_parameter("mid_color",cols[0].lerp(cols[1],0.25))
				m.set_shader_parameter("bottom_color",cols[1])
				m.set_shader_parameter("top_y",ascent-px*0.72)
				m.set_shader_parameter("bottom_y",ascent+px*0.02)
				m.set_shader_parameter("glyph_x",cx-widths[i]*0.5+width*0.5)
				m.set_shader_parameter("sweep_width",px*0.35)
				l.material = m
			holder.add_child(l)
			labels.append(l)
		glyphs.append({"nodes":holders,"x":cx,"labels":labels,"char":text[i],"digit":text[i].is_valid_int(),"lock":0.0,"pop":0.0})
		x += widths[i]+gap
	if icon:
		icon_rect = TextureRect.new()
		icon_rect.texture = icon
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.size = Vector2(px*1.3,px*1.3)
		icon_rect.pivot_offset = icon_rect.size*0.5
		icon_rect.position = Vector2(x+px*0.05,-px*0.62)
		icon_rect.scale = Vector2.ZERO
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(icon_rect)
	glint_layer = Control.new()
	glint_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glint_layer.draw.connect(draw_glints)
	add_child(glint_layer)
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
	var land_all = n*stagger+0.2
	var sweep_t = clampf((t-land_all)/0.45,0,1)
	var sweep_x = lerpf(-px,width+px,sweep_t) if t > land_all else -10000.0
	for i in range(n):
		var g = glyphs[i]
		var k = clampf((t-i*stagger)/0.2,0,1)
		var e = ShopCeremony.out_cubic(k)
		var out = clampf((t-(life-0.3)+(n-i)*0.012)/0.28,0,1) if mode != "hold" else 0.0
		g.pop = maxf(0.0,g.pop-delta*6.0)
		# Slam: from wide and leaning hard, straighten with a squash on impact.
		var impact = maxf(0.0,1.0-absf(t-i*stagger-0.2)*10.0)
		var sx = lerpf(1.7,1.0,e)*(1.0+0.12*impact+0.15*g.pop)*(1.0-0.1*out)
		var sy = lerpf(0.4,1.0,e)*(1.0-0.08*impact+0.15*g.pop)*(1.0-0.1*out)
		var spread = (float(i)-n*0.5)*px*0.08*out
		var y = sin(t*4.0-i*0.5)*px*0.012*wave*k-out*px*0.35
		var slide = (1.0-e)*px*1.4
		for li in range(g.nodes.size()):
			var node: Node2D = g.nodes[li]
			node.scale = Vector2(sx,sy) if k > 0.0 else Vector2.ZERO
			node.skew = LEAN+(1.0-e)*-0.5
			node.position = Vector2(g.x+slide+spread,y)
			var a = minf(1.0,k*4.0)*(1.0-out)
			if li == 0: a *= 0.8+0.2*sin(t*6.0+i)
			node.modulate.a = a
		var m: ShaderMaterial = g.labels.back().material
		m.set_shader_parameter("flash",impact*0.9+g.pop*0.6)
		m.set_shader_parameter("rainbow_amount",0.5 if rainbow else 0.0)
		m.set_shader_parameter("rainbow_phase",t*0.42)
		m.set_shader_parameter("sweep",sweep_x)
		if k >= 1.0 and not g.has("landed"):
			g.landed = true
			if randf() < 0.6: glints.append({"p":Vector2(g.x+randf_range(-0.3,0.3)*px,randf_range(-0.45,0.1)*px),"t":0.0})
		if g.digit:
			if t < g.lock:
				if int(t*30) != int((t-delta)*30): set_glyph(g,str(randi()%10))
			elif not g.has("locked"):
				g.locked = true
				set_glyph(g,g.char)
				if roll > 0.0: g.pop = 1.0
	if icon_rect:
		var k = clampf((t-n*stagger)/0.28,0,1)
		var out = clampf((t-(life-0.3))/0.28,0,1) if mode != "hold" else 0.0
		icon_rect.scale = Vector2.ONE*(ShopCeremony.out_back(k,2.6)*(1.0-0.1*out))
		icon_rect.rotation = (1.0-k)*0.8+sin(t*4.0)*0.06
		icon_rect.modulate.a = 1.0-out
	for gl in glints: gl.t += delta
	glints = glints.filter(func(gl): return gl.t < 0.45)
	glint_layer.queue_redraw()
	queue_redraw()
	if mode == "reward":
		position = origin+Vector2(0,-rise*ShopCeremony.out_cubic(t/0.5)-t*6.0)
		if t >= life: queue_free()

func _draw() -> void:
	if flourish == "none": return
	var appear = clampf(t*6.0,0.0,1.0)
	var fade = clampf((life-t)*3.0,0.0,1.0)
	var alpha = appear*fade
	if alpha <= 0.0: return
	var reach = width*0.58+px*0.32
	var rim = glow_color.lightened(0.45)
	var paper = Color("fff5df",alpha*0.86)
	var ink = Color(UIKit.COCOA,alpha*0.84)
	if flourish in ["currency","exp","heart","dish"]:
		var half = width*0.56+px*0.22
		var top = -px*0.64
		var bottom = px*0.60
		var notch = px*0.20
		var ribbon = PackedVector2Array([Vector2(-half,top),Vector2(half,top),Vector2(half-notch,0),Vector2(half,bottom),Vector2(-half,bottom),Vector2(-half+notch,0)])
		draw_colored_polygon(ribbon,ink)
		var inset = px*0.045
		var inner = PackedVector2Array([Vector2(-half+inset,top+inset),Vector2(half-inset,top+inset),Vector2(half-notch-inset,0),Vector2(half-inset,bottom-inset),Vector2(-half+inset,bottom-inset),Vector2(-half+notch+inset,0)])
		draw_colored_polygon(inner,paper)
		draw_line(Vector2(-half+px*0.27,top+px*0.13),Vector2(half-px*0.27,top+px*0.13),Color(glow_color,alpha*0.84),2.0,true)
	for side in [-1.0,1.0]:
		var x = side*reach
		draw_line(Vector2(side*(width*0.36),px*0.46),Vector2(x,px*0.46),Color(rim,alpha*0.72),2.0,true)
		if flourish == "heart":
			draw_colored_polygon(UIKit.heart_points(Vector2(x,px*0.43),px*0.17),Color(rim,alpha))
		else:
			draw_colored_polygon(UIKit.star_points(Vector2(x,px*0.46),px*0.085,px*0.025,4),Color(rim,alpha))
	if flourish == "currency" or flourish == "exp":
		draw_line(Vector2(-width*0.43,px*0.56),Vector2(width*0.43,px*0.56),Color(rim,alpha*0.58),1.5,true)
	if flourish == "dish" or flourish == "ceremony":
		draw_arc(Vector2.ZERO,width*0.63,PI*0.15,PI*0.85,18,Color(rim,alpha*0.55),2.0,true)
		for i in range(3):
			var x = (i-1)*px*0.55
			draw_colored_polygon(UIKit.star_points(Vector2(x,-px*0.85),px*0.07,px*0.024,4),Color(rim,alpha*(0.6+0.4*sin(t*4.0+i))))

## Four-point glints that flare on letters as they land.
func draw_glints() -> void:
	for gl in glints:
		var k = gl.t/0.45
		var s = px*0.32*sin(k*PI)
		if s < 0.4: continue
		glint_layer.draw_circle(gl.p,s*0.3,Color(glow_color,0.5*(1.0-k)))
		glint_layer.draw_colored_polygon(UIKit.star_points(gl.p,s,s*0.12,4,0.0),Color(1,1,1,1.0-k))
