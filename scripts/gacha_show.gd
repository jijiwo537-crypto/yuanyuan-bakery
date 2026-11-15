class_name GachaShow
extends Control
## Full-screen capsule machine theatre, pachinko style.
## The prize is decided (and saved) before the show. The capsule always drops
## WHITE; each tap can push it up a tier — blue, purple, gold, rainbow — with
## flashes, shakes, rising jingles and haptics. Rainbow gets the full
## "確定" treatment: blackout, lightning, a living rainbow banner.
signal finished
signal tier_changed(tier: int)

const TIER_COLORS = [Color("f4f1ea"),Color("5fb4ff"),Color("b26bff"),Color("ffc93c"),Color("ff7fcf")]
const TIER_WORDS = ["WHITE","BLUE","PURPLE","GOLD","RAINBOW"]
const TIER_NAMES = ["日常","珍藏","夢幻","傳說","虹光"]

var main: Node
var world: BakeryWorld
var feedback: BakeryFeedback
var vp: SubViewport
var stage: Node3D
var cam: Camera3D
var machine: Node3D
var handle: Node3D
var dome_caps: Array = []
var capsule: Node3D
var cap_mat: ShaderMaterial
var cap_halves: Array = []
var prize: Node3D
var spot: OmniLight3D
var rays: ColorRect
var rays_mat: ShaderMaterial
var item: Dictionary = {}
var preview = false
var final_tier = 0
var tier = 0
var taps_left = 3
var phase = "idle"
var t = 0.0
var pt = 0.0
var idle_tap = 0.0
var shake = 0.0
var flash = 0.0
var flash_col = Color.WHITE
var banner = ""
var banner_sub = ""
var banner_t = 0.0
var banner_tier = 0
var blackout = 0.0
var bolts: Array = []
var motion = true
var overlay: Control

func setup(owner_main: Node, w: BakeryWorld, fb: BakeryFeedback, moving: bool) -> void:
	main = owner_main
	world = w
	feedback = fb
	motion = moving
	size = Vector2(1600,900)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var back = ColorRect.new()
	back.size = Vector2(2400,1400)
	back.position = Vector2(-400,-250)
	back.color = Color("231a2e")
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	rays = ColorRect.new()
	rays.size = Vector2(1600,1100)
	rays.position = Vector2(0,-100)
	rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rays_mat = ShaderMaterial.new()
	rays_mat.shader = preload("res://shaders/reward_rays.gdshader")
	rays_mat.set_shader_parameter("power",0.5)
	rays_mat.set_shader_parameter("rarity_color",Color("ffd98a"))
	rays.material = rays_mat
	add_child(rays)
	build_stage()
	var view = TextureRect.new()
	view.texture = vp.get_texture()
	view.size = Vector2(1600,900)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view)
	overlay = Control.new()
	overlay.size = Vector2(1600,900)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(draw_overlay)
	add_child(overlay)

func toon(hex: String) -> ShaderMaterial:
	var m = ShaderMaterial.new()
	m.shader = preload("res://shaders/icon_toon.gdshader")
	m.set_shader_parameter("pigment",Color(hex))
	return m

func mesh(parent: Node3D, m: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var n = MeshInstance3D.new()
	n.mesh = m
	n.position = pos
	n.material_override = mat
	parent.add_child(n)
	return n

func sphere(r: float, hemi: bool = false) -> SphereMesh:
	var s = SphereMesh.new()
	s.radius = r
	s.height = r*(1.0 if hemi else 2.0)
	s.is_hemisphere = hemi
	s.radial_segments = 32
	s.rings = 16
	return s

func build_stage() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(1600,900)
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	add_child(vp)
	stage = Node3D.new()
	vp.add_child(stage)
	var env = WorldEnvironment.new()
	var e = Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0,0,0,0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("fff1da")
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	e.glow_enabled = true
	e.glow_intensity = 0.7
	env.environment = e
	stage.add_child(env)
	var key = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35,-25,0)
	stage.add_child(key)
	spot = OmniLight3D.new()
	spot.position = Vector3(0,1.5,2.2)
	spot.omni_range = 5
	spot.light_energy = 0.0
	stage.add_child(spot)
	cam = Camera3D.new()
	cam.fov = 34
	cam.position = Vector3(0,1.55,6.2)
	stage.add_child(cam)
	cam.look_at(Vector3(0,1.25,0))
	BakeryWorld.InkCamera.install(cam,false,1.6)
	# Capsule machine.
	machine = Node3D.new()
	stage.add_child(machine)
	var base_box = BoxMesh.new(); base_box.size = Vector3(1.5,1.1,1.2)
	mesh(machine,base_box,Vector3(0,0.55,0),toon("f590a0"))
	var panel = BoxMesh.new(); panel.size = Vector3(1.2,0.75,0.05)
	mesh(machine,panel,Vector3(0,0.6,0.61),toon("fff3dc"))
	var chute = BoxMesh.new(); chute.size = Vector3(0.42,0.3,0.06)
	mesh(machine,chute,Vector3(-0.25,0.32,0.64),toon("4a2f27"))
	var slot = BoxMesh.new(); slot.size = Vector3(0.05,0.2,0.06)
	mesh(machine,slot,Vector3(0.35,0.78,0.64),toon("4a2f27"))
	var collar = CylinderMesh.new(); collar.top_radius = 0.62; collar.bottom_radius = 0.7; collar.height = 0.16
	mesh(machine,collar,Vector3(0,1.17,0),toon("ffc93c"))
	var glass = ShaderMaterial.new()
	glass.shader = preload("res://shaders/glass_dome.gdshader")
	glass.render_priority = 1
	mesh(machine,sphere(0.78),Vector3(0,1.85,0),glass)
	var top = CylinderMesh.new(); top.top_radius = 0.2; top.bottom_radius = 0.3; top.height = 0.18
	mesh(machine,top,Vector3(0,2.66,0),toon("ffc93c"))
	mesh(machine,sphere(0.12),Vector3(0,2.82,0),toon("f590a0"))
	for i in range(16):
		var cap = Node3D.new()
		var a = i*2.399
		var r = 0.22+0.32*fmod(i*0.37,1.0)
		cap.position = Vector3(cos(a)*r,1.35+fmod(i*0.53,1.0)*0.55,sin(a)*r*0.8)
		cap.rotation = Vector3(i,i*2.0,0)
		var col = ["5fb4ff","b26bff","ffc93c","f590a0","7ccfaf","ffffff"][i%6]
		mesh(cap,sphere(0.15,true),Vector3.ZERO,toon(col))
		var low = mesh(cap,sphere(0.15,true),Vector3.ZERO,toon("fff8ee"))
		low.rotation.x = PI
		machine.add_child(cap)
		dome_caps.append(cap)
	handle = Node3D.new()
	handle.position = Vector3(0.45,0.55,0.64)
	machine.add_child(handle)
	var hub = CylinderMesh.new(); hub.top_radius = 0.16; hub.bottom_radius = 0.16; hub.height = 0.1
	mesh(handle,hub,Vector3.ZERO,toon("ffc93c")).rotation.x = PI/2
	var bar = BoxMesh.new(); bar.size = Vector3(0.42,0.08,0.08)
	mesh(handle,bar,Vector3(0,0,0.08),toon("ffe48a"))
	mesh(handle,sphere(0.08),Vector3(0.2,0,0.12),toon("f590a0"))
	# The big capsule that drops out.
	capsule = Node3D.new()
	capsule.visible = false
	stage.add_child(capsule)
	cap_mat = ShaderMaterial.new()
	cap_mat.shader = preload("res://shaders/icon_toon.gdshader")
	cap_mat.set_shader_parameter("pigment",TIER_COLORS[0])
	var upper = mesh(capsule,sphere(0.42,true),Vector3.ZERO,cap_mat)
	var lower = mesh(capsule,sphere(0.42,true),Vector3.ZERO,toon("fffaf2"))
	lower.rotation.x = PI
	var band = TorusMesh.new(); band.inner_radius = 0.4; band.outer_radius = 0.45
	mesh(capsule,band,Vector3.ZERO,toon("ffe48a"))
	cap_halves = [upper,lower]

# ------------------------------------------------------------- flow
func play(prize_item: Dictionary, is_preview: bool) -> void:
	item = prize_item
	preview = is_preview
	final_tier = clampi(int(item.rarity),0,4)
	tier = 0
	taps_left = 3
	phase = "crank"
	pt = 0.0
	for h in cap_halves:
		h.position = Vector3.ZERO
		h.rotation.z = 0
	cap_halves[1].rotation.x = PI
	capsule.scale = Vector3.ONE
	if is_instance_valid(prize): prize.queue_free()
	machine.visible = true
	machine.scale = Vector3.ONE
	machine.position = Vector3.ZERO
	set_capsule_tier(0)
	if feedback: feedback.anticipation(1.0)

func set_capsule_tier(v: int) -> void:
	tier = v
	cap_mat.set_shader_parameter("pigment",TIER_COLORS[v])
	rays_mat.set_shader_parameter("rarity_color",TIER_COLORS[v])
	rays_mat.set_shader_parameter("prism",1.0 if v == 4 else 0.0)
	spot.light_color = TIER_COLORS[v]
	tier_changed.emit(v)

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if phase == "tap" and pt > 0.35: tap()
		elif phase == "ready" and pt > 0.3: open_capsule()
		accept_event()

## One tap: maybe climb a tier. The schedule guarantees the decided prize is
## reached by the last tap, and sometimes jumps two tiers at once.
func tap() -> void:
	taps_left -= 1
	pt = 0.0
	idle_tap = 0.0
	var remaining = final_tier-tier
	var up = 0
	if remaining > 0:
		if remaining > taps_left: up = remaining-taps_left if randf() < 0.5 else remaining
		elif randf() < 0.55: up = 1
		up = mini(maxi(up,1 if remaining > taps_left else 0),remaining)
	if up > 0: upgrade(up)
	else:
		banner = "…"
		banner_sub = ""
		banner_t = 0.7
		banner_tier = tier
		shake = 0.05
		if feedback:
			feedback.blip(330.0,0.12,-10)
			feedback.buzz(0.3,12)
	if taps_left <= 0:
		phase = "ready" if final_tier < 4 else "kakutei"
		pt = 0.0

func upgrade(steps: int) -> void:
	set_capsule_tier(tier+steps)
	flash = 1.0
	flash_col = TIER_COLORS[tier]
	shake = 0.12+0.06*tier
	banner = ("JUMP!! " if steps > 1 else "UP! ")+TIER_WORDS[tier]
	banner_sub = TIER_NAMES[tier]
	banner_t = 1.4
	banner_tier = tier
	if feedback:
		for k in range(3+tier): feedback.blip(523.25*pow(1.26,k+tier),0.18,-8,k*0.06)
		feedback.play("rare" if tier >= 3 else "upgrade")
	if main and main.fx:
		main.fx.burst(Vector2(800,420),TIER_COLORS[tier],30+tier*15)
	for i in range(2+tier*2): bolts.append({"a":randf()*TAU,"life":0.35,"len":randf_range(300,700)})

func open_capsule() -> void:
	phase = "open"
	pt = 0.0
	flash = 1.0
	flash_col = TIER_COLORS[tier] if tier < 4 else Color.WHITE
	shake = 0.2+0.08*tier
	if feedback:
		feedback.play("rare" if final_tier >= 2 else "coin")
		feedback.fanfare()
	prize = world.make_collectible(stage,item)
	prize.position = Vector3(0,0.85,1.9)
	prize.scale = Vector3.ONE*0.01
	if main and main.fx: main.fx.burst(Vector2(800,430),TIER_COLORS[final_tier] if final_tier < 4 else Color.from_hsv(randf(),0.5,1),50+final_tier*25)

func _process(delta: float) -> void:
	t += delta
	pt += delta
	shake = move_toward(shake,0.0,delta*0.6)
	flash = maxf(0,flash-delta*2.5)
	banner_t = maxf(0,banner_t-delta)
	blackout = move_toward(blackout,1.0 if phase == "kakutei" and pt < 1.2 else 0.0,delta*3.0)
	for b in bolts: b.life -= delta
	bolts = bolts.filter(func(b): return b.life > 0)
	cam.h_offset = randf_range(-1,1)*shake*0.35
	cam.v_offset = randf_range(-1,1)*shake*0.35
	position = Vector2(randf_range(-1,1),randf_range(-1,1))*shake*60.0
	if tier == 4: cap_mat.set_shader_parameter("pigment",Color.from_hsv(fposmod(t*0.8,1.0),0.55,1.0))
	spot.light_energy = lerpf(spot.light_energy,0.6+0.5*tier if capsule.visible else 0.0,delta*4)
	var power = 0.45+0.25*tier+(0.6 if phase in ["open","done"] else 0.0)
	rays_mat.set_shader_parameter("power",power*(0.85+0.15*sin(t*6.0)))
	for i in range(dome_caps.size()):
		var c: Node3D = dome_caps[i]
		var jig = 1.0 if phase == "crank" else 0.12
		c.rotation.y += delta*jig*(1+i%3)
		c.position.y += sin(t*20+i)*0.004*jig
	match phase:
		"idle":
			machine.rotation.y = sin(t*0.6)*0.12
			capsule.visible = false
		"crank":
			handle.rotation.z = -pt*TAU*1.4
			machine.rotation.z = sin(pt*40)*0.015
			if int(pt*8) != int((pt-delta)*8) and feedback: feedback.blip(400+pt*500,0.05,-14)
			if pt > 1.1:
				phase = "drop"
				pt = 0.0
				capsule.visible = true
				machine.rotation.z = 0
		"drop":
			var k = clampf(pt/0.7,0,1)
			var start = Vector3(-0.25,0.32,0.8)
			var land = Vector3(0,0.95,2.6)
			machine.position.z = lerpf(0.0,-1.4,k)
			machine.position.x = lerpf(0.0,-0.2,k)
			capsule.position = start.lerp(land,k)+Vector3(0,sin(k*PI)*1.0,0)
			capsule.rotation = Vector3(k*7.0,k*3.0,0)
			capsule.scale = Vector3.ONE*lerpf(0.35,1.0,k)
			if pt > 0.7:
				var b = pt-0.7
				capsule.position = land+Vector3(0,absf(sin(b*10.0))*0.25*exp(-b*5.0),0)
				if pt > 1.2:
					phase = "tap"
					pt = 0.0
					if feedback: feedback.play("coin")
		"tap","ready","kakutei":
			idle_tap += delta
			capsule.rotation = capsule.rotation.lerp(Vector3(0.25,t*0.8,sin(t*3)*0.1),delta*6)
			var wob = shake*0.25
			capsule.position = Vector3(0,0.95+sin(t*4.0)*0.04,2.6)+Vector3(randf_range(-wob,wob),randf_range(-wob,wob),0)
			if phase == "tap" and idle_tap > 2.2: tap()
			if phase == "ready" and pt > 2.4: open_capsule()
			if phase == "kakutei":
				if pt < 0.05 and feedback:
					feedback.play("rare")
					feedback.buzz(1.0,120)
				if int(pt*10) != int((pt-delta)*10) and pt < 2.2:
					flash = 0.8
					flash_col = Color.from_hsv(randf(),0.6,1.0)
					shake = 0.25
					bolts.append({"a":randf()*TAU,"life":0.3,"len":randf_range(500,900)})
					if feedback: feedback.buzz(0.9,40)
				if pt > 2.6: phase = "ready"; pt = 2.0
		"open":
			var k = clampf(pt/0.6,0,1)
			cap_halves[0].position = Vector3(0,k*1.6,0)
			cap_halves[0].rotation.z = k*1.4
			cap_halves[1].position = Vector3(0,-k*1.4,0)
			capsule.scale = Vector3.ONE*(1.0-k*0.4)
			if k >= 1.0: capsule.visible = false
			machine.scale = Vector3.ONE*maxf(0.01,1.0-k*1.2)
			if is_instance_valid(prize):
				var e = clampf((pt-0.2)/0.6,0,1)
				prize.scale = Vector3.ONE*(1.0+0.6*(1.0-pow(1.0-e,3))*sin(e*PI)*0.4)*maxf(0.01,1.0-pow(1.0-e,3))*1.05
				prize.rotation.y += delta*(8.0*(1.0-e)+0.6)
			if pt > 1.0:
				phase = "done"
				machine.visible = false
				finished.emit()
		"done":
			if is_instance_valid(prize): prize.rotation.y += delta*0.6
	overlay.queue_redraw()

func rainbow(i: int) -> Color:
	return Color.from_hsv(fposmod(t*0.9+i*0.08,1.0),0.65,1.0)

func draw_overlay() -> void:
	var o = overlay
	var f = UIKit.bold()
	for b in bolts:
		var c = Vector2(800,430)
		var a: float = b.a
		var pts = PackedVector2Array([c])
		var p = c
		for i in range(7):
			p += Vector2(cos(a),sin(a))*b.len/7.0+Vector2(randf_range(-30,30),randf_range(-30,30))
			pts.append(p)
		var col = TIER_COLORS[tier] if tier < 4 else Color.from_hsv(randf(),0.6,1.0)
		o.draw_polyline(pts,Color(col,b.life*3.0),6,true)
		o.draw_polyline(pts,Color(1,1,1,b.life*3.0),2,true)
	if phase == "tap" or (phase == "ready" and final_tier < 4):
		var hint = "點擊升級！ 剩 %d 次" % taps_left if phase == "tap" else "點擊打開！"
		var fs = 30
		var hs = f.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,fs)
		var hp = Vector2(800-hs.x*0.5,800+sin(t*5)*6)
		o.draw_string_outline(f,hp,hint,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,10,UIKit.COCOA)
		o.draw_string(f,hp,hint,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,UIKit.WHITE)
		# Tier ladder: five pips light up as the capsule climbs.
		for i in range(5):
			var pc = Vector2(800+(i-2)*70,720)
			var lit = i <= tier
			var col = TIER_COLORS[i] if i < 4 else rainbow(0)
			if lit: o.draw_circle(pc,24+4*sin(t*6+i),Color(col,0.35))
			UIKit.inked_circle(o,pc,16,col if lit else Color(0.3,0.25,0.35),3)
	if banner_t > 0 and not banner.is_empty():
		var k = 1.0-clampf(banner_t/1.4,0,1)
		var pop = 1.0+0.9*maxf(0,1.0-k*6.0)
		var fs = 56+banner_tier*8
		var bw = f.get_string_size(banner,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		o.draw_set_transform(Vector2(800,190),-0.06,Vector2.ONE*pop)
		var x = -bw*0.5
		for i in range(banner.length()):
			var ch = banner[i]
			var col = rainbow(i) if banner_tier == 4 else TIER_COLORS[banner_tier]
			var y = sin(t*10+i*0.7)*(6.0 if banner_tier >= 3 else 0.0)
			o.draw_string_outline(f,Vector2(x,y),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,16,UIKit.COCOA)
			o.draw_string(f,Vector2(x,y),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,col)
			x += f.get_string_size(ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		if not banner_sub.is_empty():
			var ss = f.get_string_size(banner_sub,HORIZONTAL_ALIGNMENT_LEFT,-1,32)
			o.draw_string_outline(f,Vector2(-ss.x*0.5,52),banner_sub,HORIZONTAL_ALIGNMENT_LEFT,-1,32,10,UIKit.COCOA)
			o.draw_string(f,Vector2(-ss.x*0.5,52),banner_sub,HORIZONTAL_ALIGNMENT_LEFT,-1,32,UIKit.WHITE)
		o.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if blackout > 0.01: o.draw_rect(Rect2(Vector2(-400,-250),Vector2(2400,1400)),Color(0,0,0,blackout*0.75))
	if phase == "kakutei":
		# 確定演出: rainbow letters slam in, wave and pulse.
		var txt = "虹光確定！！"
		var fs = 120
		var s = 1.0+0.5*maxf(0,1.0-pt*3.0)+0.04*sin(t*20)
		var tw = f.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		o.draw_set_transform(Vector2(800,450),sin(t*7)*0.03,Vector2.ONE*s)
		var x = -tw*0.5
		for i in range(txt.length()):
			var ch = txt[i]
			var y = sin(t*12+i)*14
			o.draw_string(f,Vector2(x+8,y+8),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color(0,0,0,0.5))
			o.draw_string_outline(f,Vector2(x,y),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,22,Color.WHITE)
			o.draw_string(f,Vector2(x,y),ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,rainbow(i*2))
			x += f.get_string_size(ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		o.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if flash > 0.01: o.draw_rect(Rect2(Vector2(-400,-250),Vector2(2400,1400)),Color(flash_col,flash*0.55))
