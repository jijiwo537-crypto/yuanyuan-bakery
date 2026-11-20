class_name BakeScenes
extends RefCounted
## The illustrated making of every dish, drawn on the MiniGame card in the
## game's flat ink style. Each step follows the real kitchen process: thick
## toast is spread with a knife and then crisps in a little toaster oven while
## the spread melts, donuts fry in oil with their pale ring, a latte's heart is
## poured from a steel pitcher, iced tea is shaken to a foam, mochi is kneaded
## and wrapped round a strawberry, and so on. Everything here only draws; the
## MiniGame owns the timing and the grading.

const INK = Color("4a2f27")
const W = 3.5
var m  # MiniGame (untyped to avoid a cyclic class reference): the state
var g: CanvasItem  # what is drawn on: the MiniGame's scaled stage

func _init(owner) -> void:
	m = owner
	g = owner

func tex(name: String, at: Vector2, tint: Color = Color.WHITE, scale: float = 1.0) -> void:
	var t2: Texture2D = m.art[name]
	# Art is rasterised at three times its drawn size (see the .import files).
	g.draw_texture_rect(t2,Rect2(at*scale,t2.get_size()/3.0*scale),false,tint)

# ======================================================================
# Primitives
# ======================================================================
## Shapes are built from cached unit circles and arcs moved into place by a
## Transform2D, which the engine applies natively: a scene redraws every
## frame, so nothing here loops point by point in script if it can help it.
static var unit_cache := {}

func unit_arc(a0: float, a1: float, n: int, closed: bool) -> PackedVector2Array:
	var key = Vector4(a0,a1,n,1.0 if closed else 0.0)
	var hit = unit_cache.get(key)
	if hit != null: return hit
	if unit_cache.size() > 600: unit_cache.clear()
	var p = PackedVector2Array()
	var count = n if closed else n+1
	p.resize(count)
	for i in range(count):
		var a = lerpf(a0,a1,float(i)/n)
		p[i] = Vector2(cos(a),sin(a))
	unit_cache[key] = p
	return p

func ell(c: Vector2, rx: float, ry: float, n: int = 40) -> PackedVector2Array:
	return Transform2D(Vector2(rx,0),Vector2(0,ry),c)*unit_arc(0.0,TAU,n,true)

func arc(c: Vector2, rx: float, ry: float, a0: float, a1: float, n: int = 24) -> PackedVector2Array:
	return Transform2D(Vector2(rx,0),Vector2(0,ry),c)*unit_arc(a0,a1,n,false)

func fill(p: PackedVector2Array, col: Color) -> void:
	if p.size() >= 3: g.draw_colored_polygon(p,col)

func outline(p: PackedVector2Array, w: float = W, col: Color = INK) -> void:
	if p.size() < 2: return
	var q = p.duplicate()
	q.append(p[0])
	g.draw_polyline(q,col,w,true)

func ink(p: PackedVector2Array, col: Color, w: float = W) -> void:
	fill(p,col)
	outline(p,w)

func line(p: PackedVector2Array, col: Color, w: float) -> void:
	if p.size() >= 2: g.draw_polyline(p,col,w,true)

func seg(a: Vector2, b: Vector2, col: Color, w: float) -> void:
	g.draw_line(a,b,col,w,true)

func inked_line(p: PackedVector2Array, col: Color, w: float) -> void:
	line(p,INK,w+W*1.4)
	line(p,col,w)

func vgrad(p: PackedVector2Array, top: Color, bottom: Color) -> void:
	if p.size() < 3: return
	var y0 = INF
	var y1 = -INF
	for q in p:
		y0 = minf(y0,q.y)
		y1 = maxf(y1,q.y)
	var cols = PackedColorArray()
	for q in p: cols.append(top.lerp(bottom,(q.y-y0)/maxf(1.0,y1-y0)))
	g.draw_polygon(p,cols)

func hgrad(p: PackedVector2Array, left: Color, right: Color) -> void:
	if p.size() < 3: return
	var x0 = INF
	var x1 = -INF
	for q in p:
		x0 = minf(x0,q.x)
		x1 = maxf(x1,q.x)
	var cols = PackedColorArray()
	for q in p: cols.append(left.lerp(right,(q.x-x0)/maxf(1.0,x1-x0)))
	g.draw_polygon(p,cols)

func oval(c: Vector2, rx: float, ry: float, col: Color, w: float = W) -> void:
	ink(ell(c,rx,ry),col,w)

func spot(c: Vector2, rx: float, ry: float, col: Color) -> void:
	fill(ell(c,rx,ry,20 if maxf(rx,ry) < 12.0 else 32),col)

func dot(c: Vector2, r: float, col: Color) -> void:
	g.draw_circle(c,r,col,true,-1,true)

func inked_dot(c: Vector2, r: float, col: Color, w: float = 2.5) -> void:
	g.draw_circle(c,r+w,INK,true,-1,true)
	g.draw_circle(c,r,col,true,-1,true)

func shadow(c: Vector2, rx: float, ry: float, a: float = 0.16) -> void:
	spot(c,rx,ry,Color(0.25,0.12,0.06,a))

func gloss(c: Vector2, rx: float, ry: float, a: float = 0.6) -> void:
	spot(c,rx,ry,Color(1,1,1,a))

func rrect(r: Rect2, rad: float) -> PackedVector2Array:
	return UIKit.round_rect_points(r,rad,6)

## The body of a bowl, pot, cup or tin: everything under the front of its rim
## (an ellipse) down to its base (another ellipse). Built as a hull, so it is
## always one clean shape; the rim is drawn over its top afterwards.
func vessel(top: Vector2, rx: float, ry: float, base: Vector2, brx: float, bry: float) -> PackedVector2Array:
	var pts = PackedVector2Array()
	pts.append_array(arc(top,rx,ry,0.0,PI,20))
	pts.append_array(arc(base,brx,bry,0.0,PI,20))
	var hull = Geometry2D.convex_hull(pts)
	if hull.size() > 1 and hull[0] == hull[hull.size()-1]: hull.remove_at(hull.size()-1)
	return hull

func moved(p: PackedVector2Array, off: Vector2) -> PackedVector2Array:
	return Transform2D(0.0,off)*p

func scaled(p: PackedVector2Array, center: Vector2, s: Vector2) -> PackedVector2Array:
	return Transform2D(Vector2(s.x,0),Vector2(0,s.y),center*(Vector2.ONE-s))*p

## Keeps the part of a polygon where dot(point, n) <= d (Sutherland-Hodgman).
func clip(p: PackedVector2Array, n: Vector2, d: float) -> PackedVector2Array:
	var out = PackedVector2Array()
	var count = p.size()
	for i in range(count):
		var a = p[i]
		var b = p[(i+1)%count]
		var da = a.dot(n)-d
		var db = b.dot(n)-d
		if da <= 0.0: out.append(a)
		if (da <= 0.0) != (db <= 0.0): out.append(a.lerp(b,da/(da-db)))
	return out

## The perfect moment of a timed step and its golden window (the PERFECT
## grade's range). Everything a scene shows is timed to it: colour, rise and
## melt arrive exactly as the window opens and hold through all of it, and
## only past it does anything start to overcook.
const PERFECT = 0.62

func zone() -> float:
	return m.zone_half()

## 0 → 1 while it cooks, reaching 1 where the golden window opens.
func cooked(d: float) -> float:
	return smoothstep(0.0,PERFECT-zone(),d)

## 0 → 1 after the golden window closes, towards burnt.
func overdone(d: float) -> float:
	return smoothstep(PERFECT+zone(),1.0,d)

## Raw → the ideal colour, held through the whole golden window → burnt.
func cook(raw: Color, gold: Color, burnt: Color, d: float) -> Color:
	if d <= PERFECT-zone(): return raw.lerp(gold,cooked(d))
	if d <= PERFECT+zone(): return gold
	return gold.lerp(burnt,overdone(d))

## A solid shape with depth. For a convex face the swept side is exactly the
## hull of the face and its copy lowered by `depth`: one shaded polygon and
## one outline, then the face on top. Faces with a dent (a loaf's top) are
## swept in a few layers instead so the dent stays open.
func extrude(top: PackedVector2Array, depth: float, side: Color, face: Color, w: float = W, convex: bool = true) -> void:
	if depth <= 0.5:
		ink(top,face,w)
		return
	if convex:
		var both = top.duplicate()
		both.append_array(moved(top,Vector2(0,depth)))
		var hull = Geometry2D.convex_hull(both)
		if hull.size() > 1 and hull[0] == hull[hull.size()-1]: hull.remove_at(hull.size()-1)
		vgrad(hull,side,side.darkened(0.14))
		outline(hull,w)
	else:
		var steps = clampi(int(depth/5.0),2,5)
		for i in range(steps+1):
			outline(moved(top,Vector2(0,depth*(1.0-float(i)/steps))),w)
		for i in range(steps+1):
			var k = float(i)/steps
			fill(moved(top,Vector2(0,depth*(1.0-k))),side.darkened(0.12*(1.0-k)))
	ink(top,face,w)

func steam(base: Vector2, spread: float, amount: float, n: int = 3, col: Color = Color(1,1,1)) -> void:
	if amount <= 0.02: return
	for i in range(n):
		var life = fposmod(m.t*0.6+i/float(n)+i*0.13,1.0)
		var x = base.x+(i-(n-1)*0.5)*spread
		var pts = PackedVector2Array()
		for j in range(9):
			var u = j/8.0
			pts.append(Vector2(x+sin(u*5.0+m.t*2.4+i*1.7)*7.0*(0.3+u),base.y-life*26.0-u*38.0))
		line(pts,Color(col,clampf(amount,0,1)*0.6*sin(PI*life)),6.0)

func sparkle(c: Vector2, r: float, a: float = 1.0) -> void:
	if r < 0.5: return
	var pts = PackedVector2Array()
	for i in range(8):
		var rr = r if i%2 == 0 else r*0.25
		pts.append(c+Vector2(cos(i*PI/4.0),sin(i*PI/4.0))*rr)
	fill(pts,Color(1,1,0.94,a))

func rng_unit(i: int, salt: float = 0.0) -> float:
	return fposmod(sin(i*12.9898+salt*78.233)*43758.5453,1.0)

# ======================================================================
# Shared props
# ======================================================================
func plate(c: Vector2, rx: float, col: Color = Color("fffaf2")) -> void:
	shadow(c+Vector2(0,8),rx*1.02,rx*0.2)
	extrude(ell(c,rx,rx*0.24),5,col.darkened(0.08),col)
	outline(ell(c+Vector2(0,-1),rx*0.72,rx*0.16),2.0,Color(INK,0.25))

func board(c: Vector2, w: float, h: float) -> void:
	shadow(c+Vector2(0,h*0.5+6),w*0.52,10)
	extrude(rrect(Rect2(c-Vector2(w,h)*0.5,Vector2(w,h)),18),8,Color("c98f57"),Color("e3b07a"))
	for i in range(4):
		var y = c.y-h*0.32+i*h*0.2
		line(PackedVector2Array([Vector2(c.x-w*0.4,y),Vector2(c.x-w*0.1,y+2),Vector2(c.x+w*0.38,y-1)]),Color(Color("b9804a"),0.6),2.0)

## The rounded top face of a thick slice of bread, flat coordinates squashed
## into a three-quarter view.
func bread_face(c: Vector2, s: float) -> PackedVector2Array:
	var half = PackedVector2Array()
	half.append(Vector2(0,50))
	for p in arc(Vector2(52,40),10,10,PI*0.5,0.0,5): half.append(p)
	for p in arc(Vector2(28,-20),34,34,0.0,-2.53,14): half.append(p)
	var out = PackedVector2Array()
	for p in half: out.append(p)
	for i in range(half.size()-2,0,-1): out.append(Vector2(-half[i].x,half[i].y))
	var q = PackedVector2Array()
	for p in out: q.append(c+Vector2(p.x,p.y*0.62)*s)
	return q

## Thick toast: crust round the edge, crumb in the middle. `d` browns it.
func toast(c: Vector2, s: float, d: float) -> PackedVector2Array:
	var face = bread_face(c,s)
	var crust = cook(Color("e9c690"),Color("c47c34"),Color("43281a"),d)
	var crumb = cook(Color("fbf3e2"),Color("efc879"),Color("6b4426"),d)
	# The loaf's sides are upright, so its depth is the face with everything
	# below the middle let down: one shape, the dent between the lobes intact.
	var side = PackedVector2Array()
	side.resize(face.size())
	for i in range(face.size()):
		side[i] = face[i]+(Vector2(0,20*s) if face[i].y > c.y else Vector2.ZERO)
	vgrad(side,crust.darkened(0.1),crust.darkened(0.24))
	outline(side)
	ink(face,crust)
	var inner = scaled(face,c+Vector2(0,-4*s),Vector2(0.86,0.84))
	fill(inner,crumb)
	# Crumb texture: tiny pores, toasting into darker flecks.
	for i in range(18):
		var pp = c+Vector2((rng_unit(i)-0.5)*90*s,(rng_unit(i,1.0)-0.55)*44*s)
		dot(pp,1.2*s,Color(crumb.darkened(0.12+0.12*cooked(d)+0.3*overdone(d)),0.7))
	return inner

func waffle_round(c: Vector2, r: float, col: Color, depth: float = 12.0) -> PackedVector2Array:
	var face = ell(c,r,r*0.42,44)
	extrude(face,depth,col.darkened(0.15),col)
	# Deep square pockets in a grid, the walls catching the light.
	for i in range(-3,4):
		var x = c.x+i*r*0.27
		var hh = sqrt(maxf(0,1.0-pow((x-c.x)/r,2)))*r*0.42
		seg(Vector2(x,c.y-hh*0.92),Vector2(x,c.y+hh*0.92),col.darkened(0.28),4.0)
	for j in range(-2,3):
		var y = c.y+j*r*0.42*0.36
		var ww = sqrt(maxf(0,1.0-pow((y-c.y)/(r*0.42),2)))*r
		seg(Vector2(c.x-ww*0.94,y),Vector2(c.x+ww*0.94,y),col.darkened(0.28),4.0)
	for i in range(-3,3):
		for j in range(-2,2):
			var pc = c+Vector2((i+0.5)*r*0.27,(j+0.5)*r*0.42*0.36)
			if pow((pc.x-c.x)/r,2)+pow((pc.y-c.y)/(r*0.42),2) < 0.7:
				spot(pc+Vector2(-3,-1.5),3.5,1.6,Color(1,1,1,0.22))
	return face

## A donut in three-quarter view; returns the top face ring's outer ellipse.
func donut(c: Vector2, r: float, col: Color, ring_white: bool = true) -> void:
	shadow(c+Vector2(0,r*0.42),r*1.0,r*0.22)
	var outer = ell(c,r,r*0.5)
	extrude(outer,r*0.32,col.darkened(0.18),col)
	if ring_white:
		# The pale band round a fried donut's waist, where it floated.
		var band = PackedVector2Array()
		for p in arc(c+Vector2(0,r*0.18),r*0.99,r*0.5,0.05,PI-0.05,20): band.append(p)
		line(band,Color("f7e7c6"),3.0)
	oval(c+Vector2(0,-r*0.04),r*0.34,r*0.16,Color("fff3e0").darkened(0.05),2.5)
	spot(c+Vector2(-r*0.4,-r*0.25),r*0.22,r*0.08,Color(1,1,1,0.3))

func cupcake(c: Vector2, s: float, liner: Color, dome: Color, rise: float) -> Vector2:
	# A pleated paper liner, the dome of cake rising out of it.
	var lp = PackedVector2Array([c+Vector2(-26,-34)*s,c+Vector2(26,-34)*s,c+Vector2(20,0)*s,c+Vector2(-20,0)*s])
	var top = c+Vector2(0,-34-rise)*s
	var dome_pts = arc(c+Vector2(0,-34)*s,30*s,(8+rise)*s,PI,TAU,20)
	dome_pts.append(c+Vector2(30,-31)*s)
	dome_pts.append(c+Vector2(-30,-31)*s)
	ink(dome_pts,dome)
	spot(top+Vector2(-8,6)*s,9*s,3*s,Color(1,1,1,0.25))
	ink(lp,liner)
	for i in range(1,7):
		var u = i/7.0
		seg(lp[0].lerp(lp[1],u),lp[3].lerp(lp[2],u),liner.darkened(0.2),2.0)
	return top

## A fluted tart shell: scalloped rim, the inside visible as an ellipse.
func tart_shell(c: Vector2, r: float, crust: Color) -> PackedVector2Array:
	var rim = PackedVector2Array()
	var n = 48
	for i in range(n):
		var a = TAU*i/n
		var fl = 1.0+0.045*cos(a*16.0)
		rim.append(c+Vector2(cos(a)*r*fl,sin(a)*r*0.4*fl))
	extrude(rim,r*0.24,crust.darkened(0.18),crust)
	for i in range(16):
		var a = PI*(0.04+0.92*i/15.0)
		var p = c+Vector2(cos(a)*r,sin(a)*r*0.4)
		seg(p,p+Vector2(0,r*0.22),crust.darkened(0.3),2.0)
	var inside = ell(c+Vector2(0,1),r*0.86,r*0.33)
	fill(inside,crust.darkened(0.1))
	return inside

func cake_round(c: Vector2, r: float, h: float, side: Color, top: Color) -> PackedVector2Array:
	var face = ell(c+Vector2(0,-h),r,r*0.34,44)
	extrude(face,h,side,top)
	return face

func strawberry(c: Vector2, s: float, tilt: float = 0.0) -> void:
	var pts = PackedVector2Array()
	for i in range(22):
		var a = TAU*i/22.0
		var low = maxf(0.0,sin(a))
		var v = Vector2(cos(a)*10.0*(1.0-0.5*low),sin(a)*10.0*(1.0+0.35*low))
		pts.append(c+v.rotated(tilt)*s)
	ink(pts,Color("e8364f"),2.5)
	for i in range(6):
		var v2 = Vector2((i%3-1)*4.0,(i/3)*5.0)
		dot(c+v2.rotated(tilt)*s,1.0*s,Color("ffe28a"))
	gloss(c+Vector2(-4,-3).rotated(tilt)*s,2.5*s,1.5*s,0.6)
	var leaf = PackedVector2Array()
	for v3 in [Vector2(-8,-8),Vector2(-3,-12),Vector2(0,-15),Vector2(3,-12),Vector2(8,-8),Vector2(0,-6)]: leaf.append(c+v3.rotated(tilt)*s)
	ink(leaf,Color("5fae4c"),2.0)

func half_strawberry(c: Vector2, s: float) -> void:
	var pts = PackedVector2Array()
	for i in range(14):
		var a = PI+PI*i/13.0
		pts.append(c+Vector2(cos(a)*10,sin(a)*12)*s)
	pts.append(c+Vector2(0,4)*s)
	ink(pts,Color("e8364f"),2.5)
	var inner = scaled(pts,c+Vector2(0,-2)*s,Vector2(0.6,0.6))
	fill(inner,Color("ffb3bf"))

func ice(c: Vector2, s: float, rot: float, inside: bool = true) -> void:
	var q = PackedVector2Array()
	for p in rrect(Rect2(Vector2(-11,-10)*s,Vector2(22,20)*s),5*s): q.append(c+p.rotated(rot))
	fill(q,Color(1,1,1,0.42 if inside else 0.85))
	outline(q,2.0,Color(INK,0.35 if inside else 0.9))
	spot(c+Vector2(-4,-4).rotated(rot)*s,3*s,2*s,Color(1,1,1,0.7))

# ======================================================================
# Glassware: an interior polygon the liquid is clipped to, then the glass
# drawn over it.
# ======================================================================
func glass_inner(kind: String, c: Vector2) -> PackedVector2Array:
	var p = PackedVector2Array()
	match kind:
		"tall":
			p.append(c+Vector2(-46,-150))
			p.append_array(arc(c,36,8,PI,0.0,16))
			p.append(c+Vector2(46,-150))
		"soda":
			# Tulip bowl of a footed soda glass.
			var prof = [[0,6],[-12,24],[-34,38],[-70,45],[-108,45],[-136,41]]
			for i in range(prof.size()-1,-1,-1): p.append(c+Vector2(-prof[i][1],prof[i][0]))
			for i in range(prof.size()): p.append(c+Vector2(prof[i][1],prof[i][0]))
		"mug":
			p.append(c+Vector2(-52,-104))
			p.append_array(arc(c+Vector2(0,-8),48,10,PI,0.0,16))
			p.append(c+Vector2(52,-104))
		"parfait":
			var prof2 = [[0,8],[-30,26],[-70,40],[-120,50],[-150,56]]
			for i in range(prof2.size()-1,-1,-1): p.append(c+Vector2(-prof2[i][1],prof2[i][0]))
			for i in range(prof2.size()): p.append(c+Vector2(prof2[i][1],prof2[i][0]))
		"cup":
			# A low dessert cup for jelly.
			p.append(c+Vector2(-40,-62))
			p.append_array(arc(c,30,8,PI,0.0,14))
			p.append(c+Vector2(40,-62))
		"shaker":
			p.append(c+Vector2(-44,-150))
			p.append_array(arc(c,30,7,PI,0.0,16))
			p.append(c+Vector2(44,-150))
	return p

## How far below the scene centre a glass's base sits, so every glass (and
## the jug above it) fits the card.
func glass_bottom(kind: String) -> float:
	return {"tall":128.0,"soda":92.0,"mug":112.0,"parfait":96.0,"cup":92.0,"shaker":128.0}.get(kind,128.0)

func glass_top(kind: String) -> float:
	return {"tall":-150.0,"soda":-136.0,"mug":-104.0,"parfait":-150.0,"cup":-62.0,"shaker":-150.0}.get(kind,-150.0)

func glass_back(kind: String, c: Vector2) -> void:
	var inner = glass_inner(kind,c)
	var bottom = c.y+12
	shadow(Vector2(c.x,bottom+(40 if kind in ["soda","parfait"] else 4)),58,10)
	if kind in ["soda","parfait"]:
		# Stem and foot.
		var foot = c+Vector2(0,42)
		extrude(ell(foot,36,9),5,Color(0.93,0.97,1.0),Color(0.96,0.99,1.0))
		ink(PackedVector2Array([c+Vector2(-6,4),c+Vector2(6,4),c+Vector2(4,38),c+Vector2(-4,38)]),Color(0.94,0.98,1.0),2.5)
	fill(inner,Color(0.86,0.95,1.0,0.35))
	var top = glass_top(kind)
	var hw = absf(inner[0].x-c.x)
	fill(ell(Vector2(c.x,c.y+top),hw,hw*0.2),Color(0.8,0.92,1.0,0.35))

## Liquid filling the glass to `level` (0..1), coloured top to bottom.
func liquid(kind: String, c: Vector2, level: float, top_col: Color, bottom_col: Color, surface: Color = Color.TRANSPARENT) -> Dictionary:
	var inner = glass_inner(kind,c)
	var top = glass_top(kind)
	var y = c.y+lerpf(10.0,top+4.0,clampf(level,0,1))
	var body = clip(inner,Vector2(0,-1),-y)
	if body.size() < 3 or level <= 0.01: return {"y":y,"hw":0.0}
	vgrad(body,top_col,bottom_col)
	var x0 = INF
	var x1 = -INF
	for q in body:
		if absf(q.y-y) < 0.5:
			x0 = minf(x0,q.x)
			x1 = maxf(x1,q.x)
	var hw = (x1-x0)*0.5 if x1 > x0 else 0.0
	if hw > 2.0:
		var sc = surface if surface.a > 0.0 else top_col.lightened(0.22)
		fill(ell(Vector2((x0+x1)*0.5,y),hw,hw*0.2),sc)
	return {"y":y,"hw":hw}

func glass_front(kind: String, c: Vector2) -> void:
	var inner = glass_inner(kind,c)
	var top = glass_top(kind)
	var hw = absf(inner[0].x-c.x)
	outline(inner,W)
	outline(ell(Vector2(c.x,c.y+top),hw,hw*0.2),2.5)
	# Highlights down the glass.
	var lx = c.x-hw*0.72
	seg(Vector2(lx,c.y+top+16),Vector2(lx+(6 if kind == "tall" else 3),c.y-20),Color(1,1,1,0.7),5.0)
	seg(Vector2(lx+12,c.y+top+18),Vector2(lx+14,c.y+top+40),Color(1,1,1,0.5),3.0)
	if kind == "mug":
		var handle = arc(c+Vector2(60,-58),20,28,-PI*0.5,PI*0.5,16)
		line(handle,INK,13)
		line(handle,Color(0.9,0.97,1.0),7)

## A stream of liquid falling from a spout onto a surface.
func stream(from: Vector2, to: Vector2, col: Color, w: float = 9.0) -> void:
	if to.y <= from.y: return
	var pts = PackedVector2Array()
	for i in range(8):
		var u = i/7.0
		pts.append(from.lerp(to,u)+Vector2(sin(m.t*30.0+u*8.0)*0.8,0))
	line(pts,INK,w+4)
	line(pts,col,w)
	seg(from+Vector2(-w*0.2,2),to+Vector2(-w*0.2,0),Color(1,1,1,0.45),2.0)
	for i in range(3):
		var a = m.t*9.0+i*2.1
		dot(to+Vector2(cos(a)*w*1.4,-absf(sin(a))*8.0),2.0,Color(col.lightened(0.3),0.8))

## The tilting serving jug used for most pours (`tilt` 0 upright, 1 pouring).
func jug(at: Vector2, tilt: float, tint: Color = Color.WHITE) -> Vector2:
	var angle = -0.7*tilt
	g.draw_set_transform(at,angle,Vector2.ONE)
	tex("jug",Vector2(-75,-65),tint,0.72)
	g.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	return at+Vector2(-47,-36).rotated(angle)+Vector2(0,4)

func steel_pitcher(at: Vector2, tilt: float) -> Vector2:
	var angle = -0.85*tilt
	var body = PackedVector2Array([Vector2(-26,-40),Vector2(22,-40),Vector2(30,24),Vector2(-34,24)])
	var spout = PackedVector2Array([Vector2(-26,-40),Vector2(-44,-50),Vector2(-30,-30)])
	var xf = Transform2D(angle,at)
	var b2 = PackedVector2Array()
	for p in body: b2.append(xf*p)
	var s2 = PackedVector2Array()
	for p in spout: s2.append(xf*p)
	var handle = PackedVector2Array()
	for p in arc(Vector2(30,-6),16,22,-PI*0.5,PI*0.5,12): handle.append(xf*p)
	line(handle,INK,11)
	line(handle,Color("cfd8de"),6)
	ink(s2,Color("dfe7ec"))
	hgrad(b2,Color("f4f8fa"),Color("aab7bf"))
	outline(b2)
	seg(xf*Vector2(-14,-30),xf*Vector2(-18,14),Color(1,1,1,0.85),5)
	return xf*Vector2(-44,-50)

# ======================================================================
# Ovens
# ======================================================================
## The main oven seen through its door: glowing elements, a rack, and the
## dish baking inside. Returns where the rack is.
func oven(c: Vector2, d: float, retro: bool = false) -> Rect2:
	var win = Rect2(c-Vector2(150,86),Vector2(300,166)) if not retro else Rect2(c-Vector2(138,76),Vector2(232,150))
	var body = win.grow(18) if not retro else Rect2(win.position-Vector2(16,16),win.size+Vector2(88,32))
	shadow(Vector2(body.get_center().x,body.end.y+6),body.size.x*0.48,9)
	var enamel = Color("2f6b66") if not retro else Color("f3e2c0")
	ink(rrect(body,24 if not retro else 30),enamel)
	fill(rrect(Rect2(body.position+Vector2(10,6),Vector2(body.size.x-20,8)),4),Color(1,1,1,0.25))
	var heat = smoothstep(0.0,0.25,d)
	var glow = 0.75+0.25*sin(m.t*5.0)
	vgrad(rrect(win,16),Color("3b2117").lerp(Color("c9662a"),heat*0.75),Color("2a1710").lerp(Color("ffb05a"),heat*0.9))
	# Heating elements, glowing orange-red and pulsing.
	for y in [win.position.y+12,win.end.y-12]:
		var coil = PackedVector2Array()
		for i in range(25):
			var u = i/24.0
			coil.append(Vector2(win.position.x+14+u*(win.size.x-28),y+sin(u*TAU*6.0)*3.0))
		line(coil,Color(0.2,0.1,0.06),6)
		line(coil,Color("ff5a2a").lerp(Color("ffd36a"),heat*glow*0.5),3.5*(0.5+0.5*heat))
	var rack = Rect2(win.position+Vector2(10,win.size.y*0.7),Vector2(win.size.x-20,4))
	for i in range(9):
		var x = rack.position.x+i*rack.size.x/8.0
		seg(Vector2(x,rack.position.y-2),Vector2(x,rack.position.y+4),Color(0.55,0.45,0.4),2.0)
	seg(rack.position,Vector2(rack.end.x,rack.position.y),Color(0.6,0.5,0.45),3.0)
	if retro:
		# Dials and a timer bell on the little toaster oven.
		for i in range(2):
			var dc = Vector2(body.end.x-36,win.position.y+30+i*52)
			inked_dot(dc,15,Color("fff8ea"),3.0)
			seg(dc,dc+Vector2(0,-10).rotated(m.t*0.0+(d*4.0 if i == 0 else 0.6)),INK,3.0)
		inked_dot(Vector2(body.end.x-36,win.end.y-10),6,Color("e8364f"),2.5)
		for x in [body.position.x+22,body.end.x-26]:
			ink(rrect(Rect2(Vector2(x-8,body.end.y-2),Vector2(16,8)),3),Color("6b4a3a"),2.5)
	else:
		# Gold handle over the door.
		ink(rrect(Rect2(Vector2(c.x-70,body.position.y-2),Vector2(140,10)),5),Color("f3c55a"),3.0)
	return rack

## Glass over the oven window: a soft reflection and the frame.
func oven_glass(c: Vector2, retro: bool = false) -> void:
	var win = Rect2(c-Vector2(150,86),Vector2(300,166)) if not retro else Rect2(c-Vector2(138,76),Vector2(232,150))
	var band = PackedVector2Array([win.position+Vector2(40,4),win.position+Vector2(110,4),win.position+Vector2(40,win.size.y-4),win.position+Vector2(-10,win.size.y-4)])
	fill(clip(clip(band,Vector2(-1,0),-win.position.x-6),Vector2(1,0),win.end.x-6),Color(1,1,1,0.10))
	outline(rrect(win,16),4.5)
	outline(rrect(win.grow(-5),12),1.5,Color(1,1,1,0.25))

# ======================================================================
# TAP steps
# ======================================================================
func tapk() -> float:
	return clampf(float(m.taps)/maxf(1.0,m.need),0.0,1.0)

## Steaming milk: a steel pitcher with the wand in it, the milk swirling,
## rising and turning glossy as microfoam forms.
func froth(c: Vector2) -> void:
	var k = tapk()
	var j = Vector2(sin(m.t*60)*3.0*m.shake,0)
	var at = c+Vector2(0,40)+j
	shadow(at+Vector2(0,34),70,10)
	# Wand from the machine above.
	ink(rrect(Rect2(at+Vector2(36,-146),Vector2(76,24)),8),Color("cfd8de"))
	inked_dot(at+Vector2(98,-134),6,Color("3d3a3c"),2.0)
	inked_line(PackedVector2Array([at+Vector2(66,-122),at+Vector2(58,-80),at+Vector2(26,-28)]),Color("dfe7ec"),6)
	var body = PackedVector2Array([at+Vector2(-56,-62),at+Vector2(52,-62),at+Vector2(64,30),at+Vector2(-66,30)])
	hgrad(body,Color("f4f8fa"),Color("a2b0b8"))
	outline(body)
	var handle = arc(at+Vector2(64,-14),20,28,-PI*0.5,PI*0.5,12)
	line(handle,INK,12)
	line(handle,Color("cfd8de"),6)
	ink(PackedVector2Array([at+Vector2(-56,-62),at+Vector2(-80,-74),at+Vector2(-60,-48)]),Color("e6edf1"))
	# The milk inside: a whirlpool, more foam with every tap.
	var surf = at+Vector2(-2,-62)
	var milk = Color("fbf6ee")
	oval(surf,54,14,Color("eef2f4"),2.5)
	fill(ell(surf+Vector2(0,2-k*4),50,11),milk.darkened(0.03))
	g.draw_set_transform(surf+Vector2(0,1-k*4),0,Vector2(1,0.24))
	var spin = m.t*(3.0+m.taps*0.9)
	for i in range(3):
		var a = spin+i*TAU/3.0
		g.draw_arc(Vector2.ZERO,12+i*13,a,a+1.6,16,Color(0.85,0.8,0.74,0.7-0.4*k),3,true)
	g.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	for i in range(int(k*12)):
		var a = i*2.4+m.t*1.5
		dot(surf+Vector2(cos(a)*(10+fposmod(i*9.0,36.0)),sin(a)*7-k*4),2.0+fposmod(i*1.3,1.5),Color(1,1,1,0.9))
	gloss(surf+Vector2(-22,-2-k*4),12,3,0.6)
	seg(at+Vector2(-40,-50),at+Vector2(-44,18),Color(1,1,1,0.85),6)
	steam(surf+Vector2(10,-10),24,0.5+0.5*k,3)
	thermometer(at+Vector2(-96,-40),k)

func thermometer(at: Vector2, k: float) -> void:
	ink(rrect(Rect2(at+Vector2(-7,-46),Vector2(14,64)),7),Color("fffaf2"),2.5)
	var h = lerpf(6,52,k)
	fill(rrect(Rect2(at+Vector2(-3,14-h),Vector2(6,h)),3),Color("ff6b6b"))
	inked_dot(at+Vector2(0,20),8,Color("ff6b6b"),2.5)
	for i in range(4): seg(at+Vector2(4,-36+i*12),at+Vector2(7,-36+i*12),Color(INK,0.5),1.5)

## Iced tea shaken in a clear shaker until a thick foam forms (泡沫紅茶).
func shake_tea(c: Vector2) -> void:
	var k = tapk()
	var wob = sin(m.t*38.0)*0.22*m.shake
	var at = c+Vector2(0,92)
	shadow(at+Vector2(0,10),58,9)
	g.draw_set_transform(at,wob,Vector2.ONE)
	var o = Vector2.ZERO
	glass_back("shaker",o)
	var tea = Color("b8562a")
	var info = liquid("shaker",o,0.62,tea.lightened(0.15),tea.darkened(0.15))
	# Ice tumbling inside.
	for i in range(5):
		var a = m.t*(4.0+i)*m.shake+i*1.7
		ice(o+Vector2(-24+i*12+sin(a)*6,-34-i*14+cos(a)*6),0.9,a*0.3)
	# Foam head grows with every shake.
	var fy: float = info.y
	var foam_h = k*34.0
	if foam_h > 1.0:
		var foam = PackedVector2Array()
		foam.append_array(arc(Vector2(0,fy),info.hw,info.hw*0.2,0.0,PI,12))
		foam.append_array(arc(Vector2(0,fy-foam_h),info.hw+2,info.hw*0.2,PI,TAU,12))
		vgrad(foam,Color("fff1dc"),Color("e9b88c"))
		for i in range(int(k*14)): dot(Vector2(-30+fposmod(i*17.0,60.0),fy-fposmod(i*7.0,maxf(2,foam_h))),1.6,Color(1,1,1,0.85))
	glass_front("shaker",o)
	# Cap.
	ink(rrect(Rect2(Vector2(-48,-176),Vector2(96,30)),8),Color("eef2f4"))
	ink(rrect(Rect2(Vector2(-18,-196),Vector2(36,22)),8),Color("dfe7ec"))
	seg(Vector2(-38,-168),Vector2(-38,-152),Color(1,1,1,0.9),4)
	# Frost forms on the outside as it chills.
	for i in range(int(k*16)):
		dot(Vector2(-36+fposmod(i*23.0,72.0),-136+fposmod(i*37.0,120.0)),1.4,Color(1,1,1,0.75))
	g.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	if m.shake > 0.3:
		for s in [-1,1]:
			line(arc(at+Vector2(s*80,-90),18,24,-0.6 if s > 0 else PI-0.6,0.6 if s > 0 else PI+0.6,8),Color(INK,0.5*m.shake),3)

## Dough kneaded on a floured board: shaggy at first, then smooth and round.
func knead(c: Vector2) -> void:
	var k = tapk()
	var kind = str(m.dish.get("kind",""))
	var dough = Color("f6e6c8") if kind != "mochi" else Color("fffaf6")
	if kind == "donut": dough = Color("f8e4c2")
	var at = c+Vector2(0,12)
	board(at+Vector2(0,30),300,96)
	# Flour dust.
	for i in range(14):
		dot(at+Vector2(-120+fposmod(i*41.0,240.0),18+fposmod(i*13.0,30.0)),2.0,Color(1,1,1,0.75))
	var squash = m.shake
	var sx = 1.0+0.28*squash
	var sy = 1.0-0.3*squash
	var pts = PackedVector2Array()
	for i in range(36):
		var a = TAU*i/36.0
		var lumpy = (1.0-k)*0.12*sin(a*7.0+1.3)+(1.0-k)*0.07*sin(a*13.0)
		var r = 62.0*(1.0+lumpy)
		var y = sin(a)*r*0.62
		if y > 0: y *= 0.55
		pts.append(at+Vector2(cos(a)*r*sx,y*sy-8))
	shadow(at+Vector2(0,12),70*sx,12)
	ink(pts,dough)
	# Shading underneath, glossier as it smooths.
	fill(clip(pts,Vector2(0,-1),-(at.y-2)),Color(dough.darkened(0.08),0.8))
	gloss(at+Vector2(-20,-26*sy),18*k+4,6*k+1,0.25+0.45*k)
	if k < 0.7:
		for i in range(5):
			var p = at+Vector2(-40+i*20,-18+sin(i*2.0)*8)
			line(arc(p,8,4,0.2,PI-0.2,6),Color(dough.darkened(0.2),1.0-k),2.0)
	# Two paws press in on every tap.
	for s in [-1,1]:
		var paw = at+Vector2(s*(42+10*squash),-30-34*(1.0-squash))
		ink(ell(paw,24,16),Color("fff4f0"),3.0)
		for f in range(3): dot(paw+Vector2((f-1)*10,-9),4,Color("ffc9d4"))
	if m.shake > 0.5:
		for i in range(6):
			var a = -PI*0.5+(i-2.5)*0.5
			dot(at+Vector2(cos(a),sin(a))*(70+40*(1.0-m.shake))+Vector2(0,-10),3.0,Color(1,1,1,m.shake))

## Strawberries crushed with a wooden muddler at the bottom of a glass.
func mash(c: Vector2) -> void:
	var k = tapk()
	var o = c+Vector2(-10,110)
	glass_back("tall",o)
	var puree = Color("e23c5a")
	var info = liquid("tall",o,0.08+0.2*k,puree.lightened(0.1),puree.darkened(0.1),Color("f0607a"))
	for i in range(14):
		dot(o+Vector2(-28+fposmod(i*19.0,56.0),-4-fposmod(i*11.0,maxf(4,(0.2*k+0.06)*140))),1.2,Color("ffe28a"))
	# Whole berries become pieces.
	var whole = 4-int(k*4.0)
	for i in range(whole):
		strawberry(o+Vector2(-22+i*15,-18-(i%2)*10),1.15-0.25*k,0.5*i)
	for i in range(int(k*6)):
		half_strawberry(o+Vector2(-26+i*10,-8-(i%3)*6+info.y-o.y+20),0.6)
	glass_front("tall",o)
	var press = m.shake
	var tip = o+Vector2(4,-22-36*(1.0-press)-((0.2*k)*100))
	ink(rrect(Rect2(tip+Vector2(-10,-150),Vector2(20,150)),9),Color("d9a066"))
	ink(ell(tip+Vector2(0,-2),14,6),Color("c48a52"),3.0)
	seg(tip+Vector2(-4,-140),tip+Vector2(-4,-20),Color(1,1,1,0.4),4)

## A saucepan on the hob, stirred with a wooden spoon: chocolate melting into
## milk for cocoa, gelatine dissolving into grape juice for jelly.
func stir(c: Vector2) -> void:
	var k = tapk()
	var jelly = str(m.dish.get("kind","")) == "jelly"
	var at = c+Vector2(-10,40)
	# Hob ring glowing beneath.
	ink(ell(at+Vector2(0,44),110,22),Color("3a3a40"))
	line(arc(at+Vector2(0,44),80,15,0,TAU,40),Color("ff6a3a",0.8),3)
	var pan = vessel(at,100,30,at+Vector2(0,36),94,26)
	var handle = rrect(Rect2(at+Vector2(96,-12),Vector2(110,20)),9)
	ink(handle,Color("3d3a3c"))
	hgrad(pan,Color("e9eef1"),Color("98a6ae"))
	outline(pan)
	var top_col: Color
	var base: Color
	if jelly:
		base = Color("7b4fa8")
		top_col = base.lerp(Color("9a6cc8"),k)
	else:
		base = Color("f6efe4")
		top_col = base.lerp(Color("6b3a22"),smoothstep(0.0,0.9,k))
	oval(at,96,27,Color("cfd8de"),2.5)
	fill(ell(at+Vector2(0,4),90,23),top_col)
	# What is still melting.
	for i in range(int((1.0-k)*7.0)):
		var p = at+Vector2(-50+i*17,(i%2)*8-2)
		var a = m.t*1.5+i
		var q = p+Vector2(cos(a),sin(a)*0.3)*10
		if jelly:
			var sheet = PackedVector2Array([q+Vector2(-9,-4),q+Vector2(9,-6),q+Vector2(10,4),q+Vector2(-8,6)])
			fill(sheet,Color(1,1,1,0.3*(1.0-k)))
			outline(sheet,1.5,Color(1,1,1,0.5*(1.0-k)))
		else:
			ink(rrect(Rect2(q-Vector2(8,5),Vector2(16,10)),3),Color("5a2c18"),2.0)
	g.draw_set_transform(at+Vector2(0,4),0,Vector2(1,0.26))
	var spin = m.t*(2.0+m.taps*0.8)
	for i in range(3):
		var a = spin+i*TAU/3.0
		g.draw_arc(Vector2.ZERO,20+i*20,a,a+1.4,16,Color(top_col.lightened(0.35),0.7),5,true)
	g.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
	gloss(at+Vector2(-40,-4),18,4,0.35)
	steam(at+Vector2(0,-14),40,0.6,3)
	# Wooden spoon going round.
	var wa = m.t*(5.0+m.taps*1.4)
	var tip = at+Vector2(cos(wa)*50,sin(wa)*12+4)
	ink(ell(tip,14,8),Color("d9a066"),3.0)
	inked_line(PackedVector2Array([tip+Vector2(4,-4),tip+Vector2(60,-120)]),Color("e3b07a"),8)

## Matcha whisked with a bamboo chasen in a tea bowl until frothy.
func chasen(c: Vector2) -> void:
	var k = tapk()
	var at = c+Vector2(0,30)
	shadow(at+Vector2(0,40),96,12)
	var bowl = vessel(at,100,26,at+Vector2(0,10),82,44)
	vgrad(bowl,Color("3f4e5c"),Color("26323d"))
	outline(bowl)
	fill(ell(at+Vector2(0,48),34,7),Color("26323d"))
	line(arc(at+Vector2(0,6),84,30,0.25,PI-0.25,20),Color("8fa3b3",0.6),3)
	oval(at,96,24,Color("e8e0d0"),2.5)
	var tea = Color("4f7a2a").lerp(Color("9ccc5a"),k)
	fill(ell(at+Vector2(0,4),88,20),tea)
	for i in range(int(k*40)):
		var a = i*2.39
		var r = fposmod(i*7.0,80.0)
		dot(at+Vector2(cos(a)*r,4+sin(a)*r*0.22),1.2+fposmod(i*0.7,1.4),Color(Color("d8f0a8"),0.8))
	gloss(at+Vector2(-30,0),20,4,0.25+0.3*k)
	# The chasen sweeps in a quick zigzag.
	var zig = sin(m.t*(10.0+m.taps*2.0))
	var tip = at+Vector2(zig*36,6)
	var tines = PackedVector2Array([tip+Vector2(-18,-30),tip+Vector2(18,-30),tip+Vector2(26,4),tip+Vector2(-26,4)])
	ink(tines,Color("efe1b8"),2.5)
	for i in range(7): seg(tip+Vector2(-15+i*5,-28),tip+Vector2(-22+i*7.3,2),Color("c9b27a"),1.5)
	ink(rrect(Rect2(tip+Vector2(-11,-110),Vector2(22,84)),9),Color("e3cf98"))
	seg(tip+Vector2(-11,-60),tip+Vector2(11,-60),Color("b89a5a"),2.5)

# ======================================================================
# TIME steps (`d` is doneness: 0 raw, 0.62 perfect, 1 burnt)
# ======================================================================
func heat() -> float:
	return clampf(m.heat,0.0,1.0)

## Pudding cups steaming in a hot water bath: the custard goes from liquid
## and wobbling to silky and set, and pocks with bubbles if overdone.
## A baking pan in three-quarter view with its contents: a shallow sheet for
## the Swiss roll, a square tin for brownies, a paper-lined wooden frame for
## castella. The front wall is drawn last so the cake sits inside it.
func pan(p: Vector2, kind: String, rise: float, top_col: Color) -> void:
	var w = 230.0 if kind == "roll" else (150.0 if kind == "brownie" else 140.0)
	var deep = 16.0 if kind == "roll" else (30.0 if kind == "brownie" else 52.0)
	var back = 44.0 if kind == "roll" else 54.0
	var metal = Color("cfd8de") if kind != "castella" else Color("e3b07a")
	var side = Color("98a6ae") if kind != "castella" else Color("c98f57")
	var rim = PackedVector2Array([p+Vector2(-w*0.5+24,-deep-back),p+Vector2(w*0.5+24,-deep-back),p+Vector2(w*0.5,-deep),p+Vector2(-w*0.5,-deep)])
	extrude(rim,deep,side,metal)
	var inner = scaled(rim,(rim[0]+rim[2])*0.5,Vector2(0.9,0.8))
	fill(inner,side.darkened(0.15))
	if kind == "castella":
		# Baking paper standing up round the cake.
		ink(moved(scaled(rim,(rim[0]+rim[2])*0.5,Vector2(0.94,0.86)),Vector2(0,-8)),Color("fffaf0"),2.0)
	var level = deep*(0.35 if kind == "roll" else 0.55)+rise
	var cake = moved(inner,Vector2(0,deep-level))
	extrude(cake,maxf(2.0,level-deep*0.2),top_col.darkened(0.25),top_col,2.5)
	if kind == "brownie" and m.heat > 0.3:
		var cc = (cake[0]+cake[2])*0.5
		for i in range(6):
			var cp2 = cc+Vector2(-48+i*19,sin(i*1.7)*8)
			line(PackedVector2Array([cp2,cp2+Vector2(8,3),cp2+Vector2(14,-2)]),Color(Color("c69a7a"),smoothstep(0.3,0.6,m.heat)),2.0)
		gloss(cc+Vector2(-20,-4),30,4,0.25)
	if kind == "roll":
		gloss((cake[0]+cake[2])*0.5+Vector2(-40,-2),40,3,0.25)
	# The front wall, over everything inside.
	var wall = PackedVector2Array([rim[3],rim[2],rim[2]+Vector2(0,deep),rim[3]+Vector2(0,deep)])
	vgrad(wall,metal,side)
	outline(wall)
	if kind == "castella":
		for i in range(3): seg(wall[0]+Vector2(6,10+i*14),wall[1]+Vector2(-6,10+i*14),Color(Color("b9804a"),0.6),2)
	else:
		seg(wall[0]+Vector2(10,5),wall[1]+Vector2(-10,5),Color(1,1,1,0.6),3)

func pudding_bath(p: Vector2, d: float) -> void:
	var tray = PackedVector2Array([p+Vector2(-132,-60),p+Vector2(132,-60),p+Vector2(132,0),p+Vector2(-132,0)])
	var tray_top = rrect(Rect2(p+Vector2(-132,-70),Vector2(264,20)),8)
	for i in range(3):
		var cp = p+Vector2(-80+i*80,-14)
		# Glass cup: the caramel at the bottom, the custard above it.
		var cup = PackedVector2Array()
		cup.append_array(arc(cp+Vector2(0,-70),34,9,PI,0.0,16))
		cup.append_array(arc(cp+Vector2(0,-4),26,8,0.0,PI,16))
		var custard = clip(cup,Vector2(0,-1),-(cp.y-62))
		vgrad(custard,cook(Color("fde9a8"),Color("f8d270"),Color("c88a3a"),d),cook(Color("f8dc8a"),Color("f0c050"),Color("a8702a"),d))
		var caramel = clip(cup,Vector2(0,-1),-(cp.y-16))
		vgrad(caramel,Color("b8642a"),Color("7a3a14"))
		var top = cook(Color("fff1c4"),Color("fbd97e"),Color("8a5420"),d)
		var wob = (1.0-cooked(d))*sin(m.t*8.0+i)*1.5
		fill(ell(cp+Vector2(0,-62+wob),31,8),top)
		if d < 0.45:
			g.draw_arc(cp+Vector2(0,-62+wob),14,0,TAU,20,Color(1,1,1,0.4*(1.0-d*2)),1.5,true)
		if overdone(d) > 0.1:
			for b in range(int(overdone(d)*10)): dot(cp+Vector2(-18+fposmod(b*11.0,36.0),-63+fposmod(b*3.0,6.0)),1.6,Color(INK,0.45))
		fill(cup,Color(1,1,1,0.12))
		outline(cup,2.5)
		outline(ell(cp+Vector2(0,-70),34,9),2.0,Color(INK,0.7))
		seg(cp+Vector2(-24,-56),cp+Vector2(-20,-14),Color(1,1,1,0.75),4)
	# The bath: hot water round the cups, steaming.
	var water = PackedVector2Array([p+Vector2(-126,-40),p+Vector2(126,-40),p+Vector2(126,-6),p+Vector2(-126,-6)])
	fill(water,Color(0.62,0.85,1.0,0.55))
	for i in range(5):
		var wx = p.x-110+i*52+sin(m.t*2.0+i)*4.0
		line(PackedVector2Array([Vector2(wx,p.y-38),Vector2(wx+10,p.y-41),Vector2(wx+20,p.y-38)]),Color(1,1,1,0.7),2.0)
	var front = PackedVector2Array([p+Vector2(-136,-34),p+Vector2(136,-34),p+Vector2(130,4),p+Vector2(-130,4)])
	hgrad(front,Color("e9eef1"),Color("a8b6be"))
	outline(front)
	seg(p+Vector2(-120,-26),p+Vector2(110,-26),Color(1,1,1,0.6),3)
	steam(p+Vector2(0,-80),70,0.4+0.4*smoothstep(0.0,0.4,d),4)

func bake(c: Vector2) -> void:
	var d = heat()
	var rack = oven(c,d)
	var p = Vector2(rack.get_center().x,rack.position.y)
	var kind = str(m.dish.get("kind",""))
	var id = str(m.dish.get("id",""))
	var batter = Color(m.recipe_color).lerp(Color("fbe9c0"),0.55)
	match kind:
		"pudding":
			pudding_bath(p,d)
		"strawberry","cheesecake","prism","roll","brownie","castella":
			var rise = 4.0+22.0*cooked(d)-6.0*overdone(d)
			var top_col = cook(batter.lightened(0.2),Color("d9984a"),Color("3d2416"),d)
			if kind == "brownie": top_col = cook(Color("6b3a22"),Color("4a2718"),Color("1e0f08"),d)
			if kind == "castella": top_col = cook(Color("fbe3a0"),Color("8a4a1e"),Color("24140c"),d)
			if kind == "cheesecake": top_col = cook(Color("fbf1d8"),Color("e8b46a"),Color("5a3a1e"),d)
			if kind == "prism": top_col = cook(Color("c9b6f0"),Color("8a6ad0"),Color("2a1a40"),d)
			if kind in ["roll","brownie","castella"]:
				pan(p,kind,rise,top_col)
			else:
				# Round tin: the batter domes up over the rim and browns.
				var tin = p+Vector2(0,-6)
				var face = ell(tin+Vector2(0,-46-rise),78,22)
				extrude(face,rise*0.6+4,top_col.darkened(0.2),top_col)
				if kind == "cheesecake" and d > 0.5:
					spot(tin+Vector2(0,-48-rise),40,9,Color(top_col.darkened(0.15),0.6))
				if kind == "prism":
					for i in range(10): sparkle(tin+Vector2(-60+fposmod(i*37.0,120.0),-46-rise+fposmod(i*7.0,14.0)-7),3.0+fposmod(i*1.3,2.0),0.6)
				var tin_body = PackedVector2Array()
				tin_body.append_array(arc(tin+Vector2(0,-46),82,23,PI,0.0,24))
				tin_body.append_array(arc(tin,82,23,0.0,PI,24))
				hgrad(tin_body,Color("e9eef1"),Color("98a6ae"))
				outline(tin_body)
				line(arc(tin+Vector2(0,-46),82,23,0.0,PI,24),INK,W)
				gloss(tin+Vector2(-56,-24),4,14,0.6)
			steam(p+Vector2(0,-90),50,smoothstep(0.3,PERFECT-zone(),d)*0.8,3)
		"cupcake":
			ink(rrect(Rect2(p+Vector2(-120,-8),Vector2(240,10)),4),Color("b9c4ca"),3.0)
			var dome = cook(batter.lightened(0.1),Color("d99a52"),Color("3d2416"),d)
			var rise2 = 2.0+16.0*cooked(d)
			for i in range(3):
				cupcake(p+Vector2(-76+i*76,-8),1.1,[Color("f7b6c8"),Color("bfe6d3"),Color("fde3a8")][i],dome,rise2)
			steam(p+Vector2(0,-80),60,smoothstep(0.3,PERFECT-zone(),d)*0.8,3)
		"cookie":
			var tray = PackedVector2Array([p+Vector2(-120,-56),p+Vector2(110,-56),p+Vector2(126,0),p+Vector2(-136,0)])
			extrude(tray,8,Color("98a6ae"),Color("cfd8de"))
			var dough = cook(Color("fbe7b8"),Color("e0a756"),Color("4a2a16"),d)
			var edge = cook(Color("f6dca0"),Color("b8712e"),Color("2a160c"),d)
			for i in range(6):
				var cp = p+Vector2(-80+(i%3)*80+(i/3)*-10,-40+(i/3)*24)
				butter_cookie(cp,1.0+0.1*cooked(d),dough,edge)
		"tart","matcha":
			var shell = cook(Color("fbe3b0"),Color("dc9a4c"),Color("3d2416"),d)
			var inside = tart_shell(p+Vector2(0,-36),84,shell)
			# Ceramic baking beans hold the base down while it blind-bakes.
			for i in range(26):
				var a = i*2.39
				var r = sqrt(fposmod(i*0.37,1.0))*66
				inked_dot(p+Vector2(cos(a)*r,-34+sin(a)*r*0.3),4,Color("e9e0cf"),1.5)
		"puff":
			var tray2 = PackedVector2Array([p+Vector2(-120,-40),p+Vector2(110,-40),p+Vector2(126,0),p+Vector2(-136,0)])
			extrude(tray2,8,Color("98a6ae"),Color("cfd8de"))
			var puff = cooked(d)
			var col = cook(Color("f9e6b8"),Color("d99a4a"),Color("3d2416"),d)
			for i in range(3):
				var cp = p+Vector2(-76+i*76,-18)
				var r = 18.0+18.0*puff
				var pts = PackedVector2Array()
				pts.append_array(arc(cp,r*1.15,r*(0.6+0.5*puff),PI,TAU,20))
				pts.append(cp+Vector2(r*1.15,4))
				pts.append(cp+Vector2(-r*1.15,4))
				ink(pts,col)
				# Craquelin cracks open as it puffs.
				for j in range(4):
					var cj = cp+Vector2(-r*0.6+j*r*0.4,-r*(0.3+0.2*sin(j*2.0))*(0.6+0.5*puff))
					line(PackedVector2Array([cj,cj+Vector2(4,-3),cj+Vector2(8,1)]),Color(col.lightened(0.3),puff),2.0)
				gloss(cp+Vector2(-r*0.4,-r*0.6*(0.6+0.5*puff)),r*0.3,r*0.12,0.3)
		"souffle","lava":
			var rise3 = cooked(d)*(30.0 if kind == "souffle" else 8.0)
			var crown = cook(Color("fbe8b8"),Color("d08a3a"),Color("2e1a10"),d)
			if kind == "lava": crown = cook(Color("5a2c18"),Color("4a2618"),Color("1a0c06"),d)
			if str(m.dish.get("flavor","")) == "matcha": crown = cook(Color("d8e8b0"),Color("8fb36a"),Color("3a3a1a"),d)
			var count = 2 if kind == "souffle" else 1
			for i in range(count):
				var cp = p+Vector2((-60+i*120) if count == 2 else 0.0,-6)
				var top = ell(cp+Vector2(0,-60-rise3),46,13)
				extrude(top,rise3+8,crown.darkened(0.15),crown)
				if kind == "lava" and d > 0.4:
					for j in range(4):
						var cj = cp+Vector2(-24+j*16,-62-rise3+sin(j*2.0)*4)
						line(PackedVector2Array([cj,cj+Vector2(5,3),cj+Vector2(10,-1)]),Color(Color("8a5a40"),smoothstep(0.4,PERFECT-zone(),d)),2.0)
				var ram = PackedVector2Array()
				ram.append_array(arc(cp+Vector2(0,-56),50,14,PI,0.0,20))
				ram.append_array(arc(cp,50,14,0.0,PI,20))
				ink(ram,Color("fbf8f2"))
				for j in range(9):
					var x = cp.x-42+j*10.5
					seg(Vector2(x,cp.y-50),Vector2(x,cp.y+6),Color(INK,0.18),2)
				line(arc(cp+Vector2(0,-56),50,14,0.0,PI,20),INK,W)
		"bun":
			var tray3 = PackedVector2Array([p+Vector2(-120,-40),p+Vector2(110,-40),p+Vector2(126,0),p+Vector2(-136,0)])
			extrude(tray3,8,Color("98a6ae"),Color("cfd8de"))
			var bun = cook(Color("f6e3be"),Color("c97a32"),Color("3a2214"),d)
			for i in range(2):
				var cp = p+Vector2(-56+i*112,-18)
				var r = 44.0+4.0*cooked(d)
				var pts = PackedVector2Array()
				pts.append_array(arc(cp,r,r*0.62,PI,TAU,24))
				pts.append_array(arc(cp,r,r*0.18,0.0,PI,12))
				ink(pts,bun)
				gloss(cp+Vector2(-r*0.3,-r*0.38),r*0.35,r*0.1,0.2+0.4*cooked(d))
				for j in range(7): dot(cp+Vector2(-12+fposmod(j*9.0,24.0),-r*0.45+fposmod(j*5.0,10.0)),1.6,Color("fff6dc"))
				inked_dot(cp+Vector2(0,-r*0.5),5,Color("8a3a2a"),1.5)
		"eggtart":
			var tray4 = PackedVector2Array([p+Vector2(-120,-40),p+Vector2(110,-40),p+Vector2(126,0),p+Vector2(-136,0)])
			extrude(tray4,8,Color("98a6ae"),Color("cfd8de"))
			var pastry = cook(Color("fbe7b8"),Color("e0a050"),Color("3d2416"),d)
			for i in range(3):
				var cp = p+Vector2(-76+i*76,-24)
				var rim = PackedVector2Array()
				for j in range(28):
					var a = TAU*j/28.0
					var fl = 1.0+0.06*cos(a*10.0)
					rim.append(cp+Vector2(cos(a)*34*fl,sin(a)*12*fl))
				extrude(rim,10,Color("dfe7ec"),pastry)
				var custard = Color("fbe07a").lerp(Color("f5c84a"),cooked(d))
				fill(ell(cp+Vector2(0,-1),25,8),custard)
				# Caramelised blisters: a few at perfect, black all over when burnt.
				# A few caramel blisters is the ideal tart; black all over is burnt.
				var spots = int(cooked(d)*4.0+overdone(d)*10.0)
				for j in range(spots):
					var sp = cp+Vector2(-16+fposmod(j*13.0,32.0),-4+fposmod(j*5.0,8.0))
					spot(sp,3.5+fposmod(j*1.7,2.5),2.2,cook(Color("e0a050"),Color("8a4a1a"),Color("1a0c06"),d))
		_:
			var face2 = ell(p+Vector2(0,-50),70,20)
			extrude(face2,30,cook(batter,Color("c98a45"),Color("3d2416"),d).darkened(0.2),cook(batter,Color("d9984a"),Color("3d2416"),d))
	if overdone(d) > 0.3:
		steam(p+Vector2(0,-110),50,(overdone(d)-0.3)*1.4,3,Color(0.35,0.3,0.3))
	oven_glass(c)

## Thick toast crisping in the little toaster oven: the crumb goes golden from
## the edges in, and the spread melts, bubbles and turns glossy.
func toast_oven(c: Vector2) -> void:
	var d = heat()
	var rack = oven(c+Vector2(-40,0),d,true)
	var p = Vector2(rack.get_center().x,rack.position.y)
	var face = toast(p+Vector2(0,-30),1.2,d)
	spread_on(face,p+Vector2(0,-35),1.0,d)
	steam(p+Vector2(0,-62),30,smoothstep(0.35,0.65,d)*0.7,3)
	if overdone(d) > 0.3: steam(p+Vector2(0,-62),36,(overdone(d)-0.3)*1.4,3,Color(0.35,0.3,0.3))
	oven_glass(c+Vector2(-40,0),true)

## The spread on a slice: `cover` how much is on, `melt` how far it has melted.
func spread_on(face: PackedVector2Array, center: Vector2, cover: float, melt: float, xmax: float = INF) -> void:
	var flavor = str(m.dish.get("flavor",""))
	var col = spread_color(flavor)
	var melted = smoothstep(0.1,PERFECT-zone(),melt)
	var area = scaled(face,center,Vector2(0.9+0.08*melted,0.9+0.08*melted))
	if xmax < INF: area = clip(area,Vector2(1,0),xmax)
	if area.size() < 3: return
	var c2 = col
	if flavor == "crumble": c2 = col.lerp(Color("eab04a"),smoothstep(0.25,PERFECT-zone(),melt))
	if flavor == "peanut": c2 = col.darkened(0.12*melted)
	c2 = c2.lerp(Color("4a2a16"),overdone(melt)*0.6)
	fill(area,c2)
	# Knife strokes in the spread, softening away as it melts.
	for i in range(5):
		var y = center.y-22+i*10
		var stroke = PackedVector2Array()
		for j in range(9):
			var u = j/8.0
			var x = center.x-56+u*112
			if x < xmax: stroke.append(Vector2(x,y+sin(u*6.0+i)*3.0))
		line(stroke,Color(c2.lightened(0.18),0.7*(1.0-melted)+0.15),3.0)
	match flavor:
		"crumble":
			for i in range(30):
				var pp = center+Vector2((rng_unit(i)-0.5)*100,(rng_unit(i,2.0)-0.5)*44)
				if pp.x < xmax: dot(pp,1.8,Color(Color("fff4d0"),1.0-melted*0.7))
		"berry":
			for i in range(9):
				var pp = center+Vector2((rng_unit(i)-0.5)*90,(rng_unit(i,3.0)-0.5)*36)
				if pp.x < xmax: spot(pp,4.5,3,Color("b8203c"))
		"peanut":
			for i in range(12):
				var pp = center+Vector2((rng_unit(i)-0.5)*96,(rng_unit(i,4.0)-0.5)*40)
				if pp.x < xmax: spot(pp,3,2,Color("e8c48a"))
		"matcha":
			if cover > 0.55:
				for i in range(int((cover-0.55)*24)):
					var pp = center+Vector2((rng_unit(i)-0.5)*90,(rng_unit(i,5.0)-0.5)*36)
					if pp.x < xmax: inked_dot(pp,3.2,Color("6d2b26"),1.2)
	if melted > 0.05:
		# Bubbles rising and popping in the melting spread, and its gloss.
		for i in range(6):
			var life = fposmod(m.t*1.4+i*0.37,1.0)
			var pp = center+Vector2((rng_unit(i,6.0)-0.5)*80,(rng_unit(i,7.0)-0.5)*30)
			g.draw_arc(pp,1.5+life*4.0,0,TAU,12,Color(1,1,1,0.7*melted*(1.0-life)),1.5,true)
		gloss(center+Vector2(-26,-12),24,5,0.35*melted)

func spread_color(flavor: String) -> Color:
	return {"crumble":Color("f8dc8a"),"choco":Color("5a2c18"),"berry":Color("d63650"),"peanut":Color("c98a45"),"matcha":Color("8fb36a")}.get(flavor,Color("fff3dc"))

## A Belgian waffle iron, its lid raised so the waffle shows: steam pours out
## at first and dwindles as it crisps (the real cue).
func waffle_iron(c: Vector2) -> void:
	# A Belgian waffle iron, lid swung up on its hinge so the waffle shows.
	# Steam pours out at first and dwindles as it crisps (the real cue).
	var d = heat()
	var at = c+Vector2(0,50)
	shadow(at+Vector2(0,30),150,14)
	# The lid, open: its grid plate faces us, hinged at the back.
	var lid_c = at+Vector2(0,-100)
	ink(rrect(Rect2(at+Vector2(-26,-58),Vector2(52,30)),8),Color("4a4547"))
	extrude(ell(lid_c,124,56,44),10,Color("2e2a2c"),Color("4a4547"))
	fill(ell(lid_c+Vector2(0,2),106,46,44),Color("2a2628"))
	for i in range(-3,4):
		var x = lid_c.x+i*28.0
		var hh = sqrt(maxf(0,1.0-pow(i*28.0/106.0,2)))*46.0
		seg(Vector2(x,lid_c.y+2-hh*0.94),Vector2(x,lid_c.y+2+hh*0.94),Color("4f4a4c"),4)
	for j in range(-3,4):
		var y = lid_c.y+2+j*12.5
		var ww = sqrt(maxf(0,1.0-pow(j*12.5/46.0,2)))*106.0
		seg(Vector2(lid_c.x-ww*0.95,y),Vector2(lid_c.x+ww*0.95,y),Color("4f4a4c"),4)
	gloss(lid_c+Vector2(-60,-34),26,7,0.18)
	inked_line(PackedVector2Array([lid_c+Vector2(0,-56),lid_c+Vector2(0,-74)]),Color("e3b07a"),12)
	# Base and the waffle in it.
	extrude(ell(at,128,40),24,Color("2e2a2c"),Color("3d393b"))
	fill(ell(at+Vector2(0,-2),112,33),Color("1f1c1e"))
	var col = cook(Color("fbe8b8"),Color("d99a4a"),Color("3a2214"),d)
	waffle_round(at+Vector2(0,-6),100,col,6)
	inked_line(PackedVector2Array([at+Vector2(-168,-6),at+Vector2(-128,-6)]),Color("e3b07a"),12)
	# Ready lamp: amber while heating.
	inked_dot(at+Vector2(96,20),6,Color("ffb03a").lerp(Color("fff1a8"),0.5+0.5*sin(m.t*6.0)),2.0)
	steam(at+Vector2(0,-30),56,1.0-smoothstep(0.2,PERFECT-zone(),d)*0.8,4)
	if overdone(d) > 0.3: steam(at+Vector2(0,-30),60,(overdone(d)-0.3)*1.4,3,Color(0.35,0.3,0.3))


## Donuts frying in a pot of oil, bubbling, with the pale ring round the waist.
func fry(c: Vector2) -> void:
	var d = heat()
	var at = c+Vector2(0,28)
	shadow(at+Vector2(0,80),150,14)
	var pot = vessel(at,150,40,at+Vector2(0,60),136,34)
	ink(pot,Color("e8564f"))
	gloss(at+Vector2(-110,30),8,20,0.3)
	oval(at,140,36,Color("fff6ea"),3.0)
	fill(ell(at+Vector2(0,6),132,30),Color("e9a83a"))
	fill(ell(at+Vector2(-20,4),90,18),Color(1.0,0.82,0.4,0.6))
	var col = cook(Color("f8e4c2"),Color("c9813a"),Color("3a2214"),d)
	for i in range(2):
		var dc = at+Vector2(-56+i*112,2+sin(m.t*2.0+i)*1.5)
		# Bubbles fizz round each donut.
		for j in range(10):
			var life = fposmod(m.t*2.2+j*0.27+i*0.5,1.0)
			var a = j*0.63+i
			var bp = dc+Vector2(cos(a)*52,sin(a)*14)
			g.draw_arc(bp,1.5+life*3.5,0,TAU,10,Color(1,1,0.9,0.85*(1.0-life)),1.6,true)
		donut(dc+Vector2(0,-8),46,col,true)
	steam(at+Vector2(0,-30),70,0.5,3)
	if overdone(d) > 0.3: steam(at+Vector2(0,-30),70,(overdone(d)-0.3)*1.4,3,Color(0.35,0.3,0.3))

## Pancakes on a griddle: dorayaki bubble up, flip and show their even brown;
## soufflé pancakes rise tall under a glass dome.
func griddle(c: Vector2) -> void:
	var d = heat()
	var fluffy = str(m.dish.get("kind","")) == "fluffy"
	var at = c+Vector2(-10,50)
	shadow(at+Vector2(0,30),140,14)
	inked_line(PackedVector2Array([at+Vector2(140,-4),at+Vector2(230,-24)]),Color("3d3a3c"),14)
	extrude(ell(at,140,40),14,Color("2e2a2c"),Color("3d393b"))
	fill(ell(at+Vector2(0,-1),126,34),Color("2a2628"))
	var flipped = d > 0.45
	var flip_t = clampf((d-0.45)/0.06,0.0,1.0)
	var under = cook(Color("f8e8c0"),Color("b8712e"),Color("2e1a10"),d)
	var batter = Color("fbecc6")
	var count = 3 if fluffy else 2
	for i in range(count):
		var pc = at+Vector2((-70+i*70) if fluffy else (-56+i*112),-6)
		var r = 34.0 if fluffy else 50.0
		var h = (8.0+40.0*cooked(d)) if fluffy else 5.0
		var sy = absf(cos(flip_t*PI)) if flip_t < 1.0 else 1.0
		var top = ell(pc+Vector2(0,-h),r,r*0.32*maxf(0.2,sy))
		var face = batter.lerp(Color("fff5dc"),0.3) if not flipped else under
		if flipped and fluffy: face = under
		extrude(top,h,batter.darkened(0.05),face)
		# The browned underside shows as a ring at the base.
		line(arc(pc,r,r*0.32,0.1,PI-0.1,16),under,4)
		if not flipped and not fluffy:
			# Bubbles rise through the batter and pop: time to flip.
			for j in range(int(smoothstep(0.1,0.45,d)*12)):
				var bp = pc+Vector2(-r*0.7+fposmod(j*17.0,r*1.4),-h-r*0.2+fposmod(j*7.0,r*0.4))
				g.draw_arc(bp,2.0+fposmod(j*0.7,2.0),0,TAU,10,Color(batter.darkened(0.25)),1.5,true)
		if flipped and not fluffy:
			outline(ell(pc+Vector2(0,-h),r*0.82,r*0.26),3.0,Color(under.lightened(0.25),0.8))
			gloss(pc+Vector2(-r*0.3,-h-4),r*0.3,3,0.25)
	if fluffy:
		# A glass dome traps the steam that cooks them through.
		var dome = arc(at+Vector2(0,-4),134,120,PI,TAU,32)
		fill(dome,Color(0.85,0.95,1.0,0.18))
		line(dome,INK,W)
		inked_dot(at+Vector2(0,-126),9,Color("3d3a3c"),2.5)
		line(arc(at+Vector2(0,-4),118,104,PI*1.15,PI*1.4,10),Color(1,1,1,0.7),5)
		for j in range(14): dot(at+Vector2(-100+fposmod(j*29.0,200.0),-30-fposmod(j*17.0,80.0)),1.8,Color(1,1,1,0.6))
	steam(at+Vector2(0,-40),60,0.5,3)
	if overdone(d) > 0.3: steam(at+Vector2(0,-40),60,(overdone(d)-0.3)*1.4,3,Color(0.35,0.3,0.3))

## A thin crêpe in its pan: glossy batter dries to matte with lacy spots and
## the edge starts to lift.
func crepe(c: Vector2) -> void:
	var d = heat()
	var at = c+Vector2(-20,46)
	shadow(at+Vector2(0,26),140,14)
	inked_line(PackedVector2Array([at+Vector2(134,-4),at+Vector2(240,-30)]),Color("c9935a"),14)
	extrude(ell(at,136,42),10,Color("2e2a2c"),Color("3d393b"))
	var flavor = str(m.dish.get("flavor",""))
	var batter = {"matcha":Color("d6e6a8"),"choco":Color("a87a5a")}.get(flavor,Color("fbe7b8"))
	var col = cook(batter.lightened(0.15),batter.lerp(Color("e8b060"),0.4),Color("4a2a16"),d)
	fill(ell(at+Vector2(0,-2),122,36),col)
	gloss(at+Vector2(-40,-10),50,8,0.4*(1.0-smoothstep(0.1,0.5,d)))
	for i in range(int(cooked(d)*14.0+overdone(d)*18.0)):
		var pp = at+Vector2((rng_unit(i)-0.5)*200,(rng_unit(i,1.0)-0.5)*52)
		if pow((pp.x-at.x)/120.0,2)+pow((pp.y-at.y)/34.0,2) < 0.9:
			spot(pp,3+rng_unit(i,2.0)*3,2,Color(col.darkened(0.25),0.6))
	line(arc(at+Vector2(0,-2),122,36,0.0,TAU,40),Color(col.darkened(0.15+0.15*cooked(d)+0.3*overdone(d)),1),2.0+3.0*smoothstep(0.3,PERFECT-zone(),d))
	steam(at+Vector2(0,-20),60,0.5,3)
	if overdone(d) > 0.3: steam(at+Vector2(0,-20),60,(overdone(d)-0.3)*1.4,3,Color(0.35,0.3,0.3))

# ======================================================================
# HOLD steps (`k` is the fill, 0..1; over the band = too much)
# ======================================================================
## Hold steps finish exactly at the centre of the gold band (the PERFECT
## spot): the piping is just complete, the glass just full. Past the band
## it is too much, and `over` shows it spilling.
func fillk() -> float:
	var b = m.band()
	return clampf(m.fill/((b.x+b.y)*0.5),0.0,1.0)

func over() -> float:
	var b = m.band()
	return clampf((m.fill-b.y)/maxf(0.05,1.05-b.y),0.0,1.0)

## The piping bag above whatever is being piped.
func bag(tip: Vector2, col: Color) -> void:
	if over() > 0.05:
		# Squeezed too long: an extra blob piles up under the tip.
		var o = over()
		ink(ell(tip+Vector2(4,6+4*o),6+16*o,4+9*o),col.lightened(0.5).lerp(Color("fff8ec"),0.6),2.5)
	var squeeze = 1.0+(0.07*sin(m.t*22.0) if m.holding else 0.0)
	g.draw_set_transform(tip+Vector2(0,-4),0.22,Vector2(squeeze,2.0-squeeze))
	tex("piping_bag",Vector2(-55,-184),Color.WHITE.lerp(col,0.35),0.66)
	g.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

## One star-tip rosette of cream.
## A piped butter cookie seen from above: a scalloped ring with a swirl in
## the middle, the ridges catching colour first.
func butter_cookie(c: Vector2, s: float, dough: Color, edge: Color) -> void:
	var ring = PackedVector2Array()
	for i in range(48):
		var a = TAU*i/48.0
		var r = (24.0+2.5*cos(a*10.0))*s
		ring.append(c+Vector2(cos(a)*r,sin(a)*r*0.55))
	shadow(c+Vector2(0,6),26*s,8*s,0.2)
	ink(ring,edge,2.5)
	fill(scaled(ring,c+Vector2(0,-1),Vector2(0.78,0.78)),dough)
	var swirl = PackedVector2Array()
	for i in range(20):
		var u = i/19.0
		var a = u*TAU*1.6
		swirl.append(c+Vector2(cos(a)*(14.0-10.0*u),sin(a)*(14.0-10.0*u)*0.55-2.0))
	line(swirl,edge.lerp(dough,0.3),3.0)
	for k in range(10):
		var a = TAU*k/10.0
		seg(c+Vector2(cos(a)*12*s,sin(a)*7*s),c+Vector2(cos(a)*21*s,sin(a)*11.5*s),Color(edge,0.55),1.6)
	dot(c+Vector2(-8,-5)*s,3.0*s,Color(1,1,1,0.35))

func rosette(c: Vector2, r: float, col: Color) -> void:
	# A piped star-tip kiss: ridged tiers rising to a curled peak.
	if r < 1.0: return
	var prof = [[1.0,0.0],[0.98,-0.16],[0.74,-0.3],[0.8,-0.44],[0.52,-0.6],[0.56,-0.7],[0.3,-0.9],[0.12,-1.1],[0.0,-1.22]]
	var pts = PackedVector2Array()
	pts.append_array(arc(c,r,r*0.32,0.0,PI,12))
	for i in range(1,prof.size()): pts.append(c+Vector2(-prof[i][0]*r,prof[i][1]*r))
	for i in range(prof.size()-2,0,-1): pts.append(c+Vector2(prof[i][0]*r,prof[i][1]*r))
	var hull = pts
	fill(hull,col)
	outline(hull,2.5)
	# Star-tip ridges sweeping up to the peak.
	for k in range(-2,3):
		var ridge = PackedVector2Array()
		for j in range(7):
			var u = j/6.0
			ridge.append(c+Vector2(k*0.32*r*(1.0-u)+sin(u*3.0)*0.06*r*k,-u*1.1*r+r*0.12*(1.0-u)))
		line(ridge,col.darkened(0.13),1.6)
	dot(c+Vector2(-r*0.42,-r*0.5),r*0.14,Color(1,1,1,0.75))
	dot(c+Vector2(-r*0.2,-r*0.86),r*0.08,Color(1,1,1,0.75))


## One macaron: two domed shells on ruffled feet, with filling between.
func macaron(c: Vector2, col: Color) -> void:
	var shell_top = PackedVector2Array()
	shell_top.append_array(arc(c+Vector2(0,-10),24,11,PI,TAU,16))
	shell_top.append(c+Vector2(24,-6))
	shell_top.append(c+Vector2(-24,-6))
	var shell_bot = PackedVector2Array()
	shell_bot.append_array(arc(c+Vector2(0,6),24,9,0.0,PI,16))
	shell_bot.append(c+Vector2(-24,2))
	shell_bot.append(c+Vector2(24,2))
	ink(shell_bot,col.darkened(0.06),2.5)
	ink(rrect(Rect2(c+Vector2(-21,-6),Vector2(42,8)),4),Color("fff6e6"),2.0)
	ink(shell_top,col,2.5)
	# Ruffled feet under the top shell.
	for i in range(8): dot(c+Vector2(-20+i*5.7,-6),1.8,col.lightened(0.2))
	gloss(c+Vector2(-8,-15),7,2.5,0.6)

## A star-tip swirl winding inward and upward (cupcakes, Vienna coffee).
func swirl(top: Vector2, k: float, radius: float, turns: float, tall: float, col: Color) -> Vector2:
	var pts = PackedVector2Array()
	var count = int(k*turns*26)+1
	for i in range(count):
		var u = float(i)/(turns*26)
		var aa = u*turns*TAU-PI*0.5
		var rr = radius*(1.0-u*0.9)
		pts.append(top+Vector2(cos(aa)*rr,sin(aa)*rr*0.33-u*18.0*tall))
	var tip = pts[pts.size()-1]
	if pts.size() > 1:
		line(pts,INK,radius*0.3+5)
		line(pts,col,radius*0.3)
		for side in [-4.0,4.0]:
			var ridge = PackedVector2Array()
			for q in pts: ridge.append(q+Vector2(0,side*0.6))
			line(ridge,col.darkened(0.12),2.0)
		var lifted = PackedVector2Array()
		for q in pts: lifted.append(q+Vector2(-2,-5))
		line(lifted,Color(1,1,1,0.85),3.5)
		dot(tip,radius*0.15+2,INK)
		dot(tip,radius*0.15,col)
	return tip

func pipe(c: Vector2) -> void:
	var k = fillk()
	var kind = str(m.dish.get("kind",""))
	var id = str(m.dish.get("id",""))
	var cream = Color("fff8ec")
	var tip = c
	match kind:
		"strawberry":
			# Shortcake: rosettes round the top, a strawberry on every other one.
			var at = c+Vector2(0,60)
			plate(at+Vector2(0,10),120)
			var face = cake_round(at,96,62,Color("fff4e6"),cream)
			line(arc(at+Vector2(0,-31),96,32,0.05,PI-0.05,24),Color("f4a6ac"),5)
			line(arc(at+Vector2(0,-31),96,32,0.05,PI-0.05,24),Color("fbe3a0"),2)
			var n = 8
			var shown = k*n
			var placed = []
			for i in range(n):
				var a = PI*0.5+TAU*i/n
				placed.append([i,at+Vector2(cos(a)*72,-62+sin(a)*22),sin(a)])
			placed.sort_custom(func(x,y): return x[2] < y[2])
			for e in placed:
				var order: int = e[0]
				var pos: Vector2 = e[1]
				if order < shown:
					var g = clampf(shown-order,0.0,1.0)
					rosette(pos,20*g,cream)
					if order%2 == 0 and g >= 1.0: strawberry(pos+Vector2(0,-26),1.25,0.2)
			var next = mini(int(shown),n-1)
			var na = PI*0.5+TAU*next/n
			tip = at+Vector2(cos(na)*72,-74+sin(na)*22)
			bag(tip,cream)
		"cupcake":
			var at = c+Vector2(0,96)
			shadow(at+Vector2(0,4),60,9)
			var top = cupcake(at,1.6,Color("f7b6c8"),Color("e8b46a"),10)
			tip = swirl(top+Vector2(0,10),k,46,3.3,1.0,Color("ffd1dc").lerp(cream,0.4))
			bag(tip,Color("ffd1dc"))
		"matcha","tart":
			var at = c+Vector2(0,70)
			plate(at+Vector2(0,14),122)
			var inside = tart_shell(at,96,Color("e0a050"))
			fill(scaled(inside,at,Vector2(0.96,0.9)),Color("a8c47a") if kind == "matcha" else Color("f8d84a"))
			# Clouds of matcha cream piped in mounds.
			var col = Color("cfe2a8") if kind == "matcha" else cream
			var spots = [Vector2(-40,-6),Vector2(36,-8),Vector2(-2,6),Vector2(2,-20)]
			for i in range(spots.size()):
				var g = clampf(k*spots.size()-i,0.0,1.0)
				if g > 0.0: tip = swirl(at+spots[i]+Vector2(0,-4),g,26,2.4,0.8,col)
			bag(tip,col)
		"macaron":
			# A tower: every macaron gets its filling piped and joins the
			# stack, row by row up to the top.
			var at = c+Vector2(0,104)
			plate(at+Vector2(0,4),120)
			var rows = [4,3,2,1]
			var cols = [Color("f7b6c8"),Color("bfe6d3"),Color("fde3a8"),Color("c9b6f0"),Color("f9c8a6")]
			var total = 10
			var done_n = int(k*total+0.5)
			var count = 0
			for r in range(rows.size()):
				for j2 in range(rows[r]):
					if count >= done_n: break
					var x = (j2-(rows[r]-1)*0.5)*50
					var mc = at+Vector2(x,-16-r*34)
					macaron(mc,cols[(r*2+j2)%5])
					tip = mc+Vector2(0,-22)
					count += 1
			bag(tip,Color("fff6e6"))
		"waffle":
			var at = c+Vector2(0,70)
			plate(at+Vector2(0,10),128)
			waffle_round(at,96,Color("e0a050"),12)
			var spots2 = [Vector2(0,-6),Vector2(-46,0),Vector2(44,-2),Vector2(-14,14),Vector2(24,12)]
			for i in range(spots2.size()):
				var g = clampf(k*spots2.size()-i,0.0,1.0)
				if g > 0.0:
					rosette(at+spots2[i]+Vector2(0,-6),20*g,cream)
					if g >= 1.0: half_strawberry(at+spots2[i]+Vector2(16,-14),1.4)
				tip = at+spots2[mini(int(k*spots2.size()),spots2.size()-1)]+Vector2(0,-22)
			bag(tip,cream)
		"fluffy":
			var at = c+Vector2(0,90)
			plate(at+Vector2(0,6),120)
			for i in range(3):
				var pc = at+Vector2(sin(i*2.1)*8,-i*30)
				extrude(ell(pc+Vector2(0,-28),64,20),28,Color("f6dfa8"),Color("e2a95a"))
			var g2 = k
			var dol = at+Vector2(0,-104)
			if g2 > 0.02:
				var cloud = PackedVector2Array()
				cloud.append_array(arc(dol,46*g2+4,30*g2+3,PI,TAU,16))
				cloud.append_array(arc(dol,46*g2+4,8,0.0,PI,10))
				ink(cloud,cream)
				gloss(dol+Vector2(-12,-18*g2),10*g2,4*g2,0.6)
			if k > 0.5: strawberry(dol+Vector2(-30,-6),1.2,-0.3)
			if k > 0.7: half_strawberry(dol+Vector2(28,-4),1.2)
			for i in range(int(k*16)): dot(at+Vector2(-60+fposmod(i*23.0,120.0),-100+fposmod(i*13.0,90.0)),1.4,Color(1,1,1,0.9))
			tip = dol+Vector2(0,-34*g2-8)
			bag(tip,cream)
		_:
			if id == "vienna" or kind == "drink_vienna":
				var o = c+Vector2(0,glass_bottom("mug")+8)
				glass_back("mug",o)
				var info = liquid("mug",o,0.88,Color("5a3322"),Color("2e1a10"),Color("8a5a3a"))
				glass_front("mug",o)
				tip = swirl(Vector2(o.x,info.y),k,48,4.2,1.8,cream)
				bag(tip,cream)
			else:
				var at = c+Vector2(0,80)
				plate(at+Vector2(0,10),120)
				cake_round(at,90,60,Color(m.recipe_color).lightened(0.4),Color(m.recipe_color).lightened(0.55))
				tip = swirl(at+Vector2(0,-64),k,56,3.3,1.0,cream)
				bag(tip,cream)

## Pouring drinks: each into its own glass, with its own look.
func pour(c: Vector2) -> void:
	var k = fillk()
	var id = str(m.dish.get("id",""))
	var kind = str(m.dish.get("kind",""))
	var flavor = str(m.dish.get("flavor",""))
	var tilt = 1.0 if m.holding else 0.0
	match id:
		"latte":
			# Latte art: steamed milk poured into espresso, the white bloom
			# pulled through into a heart.
			var at = c+Vector2(-20,92)
			plate(at+Vector2(0,10),118)
			var cup = vessel(at+Vector2(0,-50),90,26,at+Vector2(0,-6),64,30)
			ink(cup,Color("fff6ea"))
			var handle = arc(at+Vector2(96,-30),16,18,-PI*0.6,PI*0.5,12)
			line(handle,INK,13)
			line(handle,Color("fff6ea"),7)
			var surf = at+Vector2(0,-50)
			oval(surf,84,23,Color("8a5a3a"),2.5)
			fill(ell(surf,78,20),Color("a8703e").lerp(Color("c99a6a"),k*0.5))
			# Crema flecks.
			for i in range(12): dot(surf+Vector2(-60+fposmod(i*31.0,120.0),-10+fposmod(i*7.0,20.0)),1.3,Color("6b3a1e"))
			# The white bloom spreads, then is pulled through into a heart that
			# is just complete at the perfect moment.
			var bloom = smoothstep(0.05,0.6,k)
			if bloom > 0.0:
				var r = 10.0+34.0*bloom
				var heart = smoothstep(0.6,1.0,k)
				var art = PackedVector2Array()
				for i in range(40):
					var a = TAU*i/40.0
					var circle = Vector2(cos(a),sin(a))
					var hx = 16.0*pow(sin(a),3)
					var hy = -(13.0*cos(a)-5.0*cos(2*a)-2.0*cos(3*a)-cos(4*a))
					var hv = Vector2(hx,hy)/17.0
					art.append(surf+(circle.lerp(hv,heart))*Vector2(r,r*0.42))
				fill(art,Color("fffaf2"))
				outline(art,1.5,Color("e8d4bc"))
				if heart > 0.5: seg(surf+Vector2(0,-r*0.25),surf+Vector2(0,r*0.4),Color("e8d4bc"),2.0)
			if m.holding:
				var spout = steel_pitcher(at+Vector2(70,-150),1.0)
				stream(spout,surf+Vector2(0,-2),Color("fffaf2"),6)
			else:
				steel_pitcher(at+Vector2(90,-120),0.0)
		"cocoa":
			var at = c+Vector2(-30,110)
			shadow(at+Vector2(0,8),70,10)
			var mug = rrect(Rect2(at+Vector2(-62,-120),Vector2(124,124)),26)
			var handle2 = arc(at+Vector2(64,-60),24,30,-PI*0.5,PI*0.5,14)
			line(handle2,INK,15)
			line(handle2,Color("f7b6c8"),8)
			ink(mug,Color("f7b6c8"))
			for i in range(5): dot(at+Vector2(-40+i*20,-40),5,Color("fff6ea"))
			var opening = at+Vector2(0,-120)
			oval(opening,62,16,Color("8a5a5a"),3.0)
			var lvl = lerpf(14.0,2.0,k)
			fill(clip(ell(opening+Vector2(0,lvl*0.4),56,13),Vector2(0,-1),-(opening.y-12)),Color("6b3a22").lerp(Color("7a4a2e"),k))
			gloss(opening+Vector2(-20,-2+lvl*0.4),14,3,0.35)
			if k > 0.6:
				for i in range(int((k-0.6)*10)):
					var mp = opening+Vector2(-26+i*14,-2+sin(m.t*2.0+i)*1.5)
					ink(rrect(Rect2(mp-Vector2(7,6),Vector2(14,12)),4),Color("fffaf2"),2.0)
			gloss(at+Vector2(-44,-80),5,20,0.4)
			steam(opening+Vector2(0,-10),24,0.4+0.4*k,3)
			saucepan_pour(at+Vector2(110,-170),opening,Color("6b3a22"))
		_:
			var glass = "tall"
			if kind == "drink_float" and id != "coffee_float": glass = "soda"
			if kind == "drink_vienna": glass = "mug"
			if kind == "jelly": glass = "cup"
			if id == "tea": glass = "shaker"
			var o = c+Vector2(-30,glass_bottom(glass))
			var top_col: Color
			var bot_col: Color
			match id:
				"matchalatte": top_col = Color("8fbf5a"); bot_col = Color("fbf6ee")
				"strawberrymilk": top_col = Color("fbf6ee"); bot_col = Color("f6c0cc")
				"tea": top_col = Color("c8642e"); bot_col = Color("a8502a")
				"soda_melon": top_col = Color("8ae06a"); bot_col = Color("3fb04a")
				"soda_blue": top_col = Color("6ac0f0"); bot_col = Color("2a78c8")
				"coffee_float": top_col = Color("5a3322"); bot_col = Color("2e1a10")
				"foam_tea": top_col = Color("c8642e"); bot_col = Color("9a4a22")
				"foam_matcha": top_col = Color("b8d88a"); bot_col = Color("8fb36a")
				"vienna": top_col = Color("5a3322"); bot_col = Color("2e1a10")
				"grape_jelly": top_col = Color("9a6cc8"); bot_col = Color("6a3a98")
				_: top_col = Color(m.recipe_color).lightened(0.2); bot_col = Color(m.recipe_color)
			var cold = glass in ["tall","soda","shaker"]
			if glass == "cup":
				# Two little jelly cups side by side.
				for i in range(2):
					var oc = o+Vector2(-56+i*112,0)
					glass_back("cup",oc)
					var lv = clampf(k*2.0,0.0,1.0) if i == 0 else clampf((k-0.5)*2.0,0.0,1.0)
					liquid("cup",oc,lv,top_col,bot_col)
					glass_front("cup",oc)
				var target = o+Vector2(-56 if k < 0.5 else 56,-40)
				var spout2 = jug(target+Vector2(70,-120),tilt,Color(1,0.96,1))
				if m.holding: stream(spout2,target,top_col,8)
				return
			glass_back(glass,o)
			var level = k*0.92+over()*0.08
			var info: Dictionary
			if id == "strawberrymilk":
				# Milk over strawberry purée: the pink marbles up into white.
				info = liquid(glass,o,maxf(0.2,level),Color("fbf6ee"),Color("f6c0cc"))
				liquid(glass,o,0.2,Color("f07a90"),Color("d63650"))
				for i in range(4):
					var sw = PackedVector2Array()
					for j in range(8):
						var u = j/7.0
						sw.append(o+Vector2(-34+u*68,-30-6*i+sin(u*6.0+m.t*2.0+i)*5.0))
					if level > 0.25: line(sw,Color(Color("f6a0b4"),0.6),3.0)
			elif id == "matchalatte":
				info = liquid(glass,o,0.62,Color("fbf6ee"),Color("f2ece0"))
				if level > 0.62:
					var g = liquid(glass,o,level,Color("8fbf5a"),Color("b8d88a"))
					info = g
			else:
				info = liquid(glass,o,level,top_col,bot_col)
			if cold:
				for i in range(4):
					var iy = minf(o.y-20-i*26,info.y+6) if level > 0.1 else o.y-20-i*26
					ice(o+Vector2(-18+(i%2)*30,0)+Vector2(0,iy-o.y),1.0,0.3*i-0.4)
			if kind == "drink_float" and id != "coffee_float":
				for i in range(10):
					var life = fposmod(m.t*(0.8+0.1*i)+i*0.37,1.0)
					var by = lerpf(o.y-10,info.y+4,life)
					if level > 0.05: dot(Vector2(o.x-30+fposmod(i*17.0,60.0),by),1.6+fposmod(i*0.9,1.6),Color(1,1,1,0.7))
			glass_front(glass,o)
			if over() > 0.15:
				# Overfilled: it runs over the rim and down the glass.
				var top_y = o.y+glass_top(glass)
				var hw = absf(glass_inner(glass,o)[0].x-o.x)
				for i in range(3):
					var x = o.x+(-hw+8 if i == 0 else (hw-6 if i == 1 else hw*0.3))
					var len = (over()-0.15)*90.0*(0.6+0.3*i)
					inked_line(PackedVector2Array([Vector2(x,top_y-2),Vector2(x+(2 if i == 1 else -2),top_y+len)]),top_col,6)
					dot(Vector2(x+(2 if i == 1 else -2),top_y+len),4.5,top_col)
			var spout = jug(o+Vector2(96,glass_top(glass)-50),tilt)
			if m.holding: stream(spout,Vector2(spout.x+2,info.y),top_col,8)

func saucepan_pour(at: Vector2, to: Vector2, col: Color) -> void:
	# A little milk pan with a pouring lip, tipped while the finger is down.
	var angle = -0.55 if m.holding else 0.0
	var xf = Transform2D(angle,at)
	var body = PackedVector2Array()
	for p in vessel(Vector2.ZERO,46,13,Vector2(0,40),40,12): body.append(xf*p)
	var handle = PackedVector2Array()
	for p in rrect(Rect2(Vector2(40,-4),Vector2(84,14)),7): handle.append(xf*p)
	ink(handle,Color("8a5a3a"))
	hgrad(body,Color("f4f8fa"),Color("98a6ae"))
	outline(body)
	var rim = PackedVector2Array()
	for p in ell(Vector2.ZERO,46,13): rim.append(xf*p)
	ink(rim,Color("cfd8de"),2.5)
	var inner = PackedVector2Array()
	for p in ell(Vector2(0,2),40,10): inner.append(xf*p)
	fill(inner,col)
	ink(PackedVector2Array([xf*Vector2(-44,-4),xf*Vector2(-58,-10),xf*Vector2(-44,6)]),Color("e6edf1"),2.5)
	seg(xf*Vector2(-30,8),xf*Vector2(-30,34),Color(1,1,1,0.8),4)
	if m.holding: stream(xf*Vector2(-56,-8),to,col,8)


## Spreading with a butter knife: the spread goes on stroke by stroke.
func spread(c: Vector2) -> void:
	var k = fillk()
	var kind = str(m.dish.get("kind",""))
	if kind == "roll":
		# Swiss roll: cream spread across the baked sheet with a palette knife.
		var at = c+Vector2(0,30)
		board(at+Vector2(0,20),330,120)
		var sheet = PackedVector2Array([at+Vector2(-120,-50),at+Vector2(110,-50),at+Vector2(130,20),at+Vector2(-140,20)])
		extrude(sheet,8,Color("c98a45"),Color("f3d79a"))
		var x2 = lerpf(at.x-140,at.x+132,k)
		var cream = clip(scaled(sheet,at+Vector2(-5,-15),Vector2(0.9,0.84)),Vector2(1,0),x2)
		ink(cream,Color("fffaf0"),2.0)
		for i in range(4):
			var sy = at.y-40+i*16
			var st = PackedVector2Array()
			for j in range(8):
				var x = at.x-110+j*30
				if x < x2: st.append(Vector2(x,sy+sin(j+i)*2))
			line(st,Color(1,1,1,0.9),3)
		knife(Vector2(x2,at.y-14),true)
		return
	var at2 = c+Vector2(-10,34)
	board(at2+Vector2(0,34),320,130)
	var face = toast(at2,1.3,0.0)
	var x3 = lerpf(at2.x-70,at2.x+76,k)
	spread_on(face,at2+Vector2(0,-4),k,0.0,x3)
	if over() > 0.0:
		# Too much: it piles up and slides over the crust.
		var col = spread_color(str(m.dish.get("flavor","")))
		for i in range(3):
			var dp = at2+Vector2(-50+i*50,28)
			ink(ell(dp+Vector2(0,over()*6),10*over()+2,6*over()+1),col,2.0)
	knife(Vector2(x3,at2.y-8+sin(m.t*14.0)*(10.0 if m.holding else 0.0)),false)

func knife(tip: Vector2, palette: bool) -> void:
	var angle = -0.5
	var xf = Transform2D(angle,tip)
	var blade = PackedVector2Array([Vector2(-8,-2),Vector2(56,-8),Vector2(66,0),Vector2(56,6),Vector2(-8,4)]) if not palette else PackedVector2Array([Vector2(-14,-6),Vector2(70,-8),Vector2(74,0),Vector2(70,8),Vector2(-14,6)])
	var b2 = PackedVector2Array()
	for p in blade: b2.append(xf*p)
	var col = spread_color(str(m.dish.get("flavor","")))
	ink(b2,Color("e6edf1"),3.0)
	fill(PackedVector2Array([xf*Vector2(-8,-2),xf*Vector2(14,-4),xf*Vector2(14,4),xf*Vector2(-8,4)]),col if not palette else Color("fffaf0"))
	seg(xf*Vector2(6,-3),xf*Vector2(50,-6),Color(1,1,1,0.8),2)
	var handle = PackedVector2Array()
	for p in rrect(Rect2(Vector2(66,-7),Vector2(64,14)),7): handle.append(xf*p)
	ink(handle,Color("f3c55a") if not palette else Color("c98f57"),3.0)

func drizzle(c: Vector2) -> void:
	var k = fillk()
	var kind = str(m.dish.get("kind",""))
	var flavor = str(m.dish.get("flavor",""))
	var col = {"honey":Color("f3a62c"),"choco":Color("4a2416"),"milk":Color("fffaf0")}.get(flavor,Color("f3a62c"))
	var at = c+Vector2(0,70)
	var top: Vector2
	if kind == "donut":
		plate(at+Vector2(0,20),120)
		donut(at+Vector2(0,-8),74,Color("e0a050"),true)
		top = at+Vector2(0,-14)
	else:
		plate(at+Vector2(0,10),128)
		waffle_round(at,96,Color("e0a050"),12)
		top = at+Vector2(0,-6)
		if flavor == "honey":
			# A pat of butter melting on top.
			var melt = smoothstep(0.0,1.0,k)
			var bp = top+Vector2(0,-6)
			extrude(rrect(Rect2(bp-Vector2(18,10)*(1.0+melt*0.3),Vector2(36,20)*(1.0+melt*0.3)),4),8*(1.0-melt*0.6),Color("f5df7a"),Color("fff0a8"))
			if melt > 0.2: spot(bp+Vector2(0,10),30*melt,8*melt,Color(Color("fff0a8"),0.7))
	# The drizzle laid in a zigzag, pooling in the waffle's pockets.
	var pts = PackedVector2Array()
	var n = int(k*44)+1
	var width = 140.0 if kind != "donut" else 130.0
	for i in range(n):
		var u = float(i)/44.0
		pts.append(top+Vector2(-width*0.5+u*width,sin(u*TAU*3.5)*16.0))
	var tip = pts[pts.size()-1]
	if pts.size() > 1:
		line(pts,INK,(9 if flavor != "milk" else 8)+4)
		line(pts,col,9 if flavor != "milk" else 8)
		var shine = PackedVector2Array()
		for q in pts: shine.append(q+Vector2(-1,-2.5))
		line(shine,Color(col.lightened(0.5),0.8),2.5)
	if kind != "donut":
		for i in range(int(k*8)):
			var pp = top+Vector2(-60+fposmod(i*37.0,120.0),-14+fposmod(i*11.0,28.0))
			spot(pp,6,3,Color(col,0.75))
	if over() > 0.0:
		for i in range(3):
			var dp = top+Vector2(-50+i*50,30)
			var len = over()*24
			line(PackedVector2Array([dp,dp+Vector2(0,len)]),INK,10)
			line(PackedVector2Array([dp,dp+Vector2(0,len)]),col,6)
	# The tool: a honey dipper, or a squeeze bottle for the sauces.
	if flavor == "honey":
		var hd = tip+Vector2(0,-46)
		inked_line(PackedVector2Array([hd+Vector2(0,-10),hd+Vector2(40,-120)]),Color("d9a066"),8)
		ink(ell(hd,18,22),Color("e3b07a"),3.0)
		for i in range(4): seg(hd+Vector2(-17,-12+i*8),hd+Vector2(17,-12+i*8),Color("b9804a"),2.5)
		fill(ell(hd+Vector2(0,14),14,10),Color(col,0.9))
		if m.holding: stream(hd+Vector2(0,22),tip,col,5)
	else:
		var bottle_at = tip+Vector2(0,-40)
		var xf = Transform2D(PI,bottle_at)
		var body = PackedVector2Array()
		for p in rrect(Rect2(Vector2(-22,10),Vector2(44,96)),14): body.append(xf*p)
		var nozzle = PackedVector2Array([xf*Vector2(-8,10),xf*Vector2(8,10),xf*Vector2(3,-12),xf*Vector2(-3,-12)])
		ink(nozzle,Color("fffaf2"),2.5)
		ink(body,col if flavor != "milk" else Color("f2f6fa"))
		if flavor == "milk":
			fill(clip(body,Vector2(0,1),bottle_at.y-50),Color("cfe0f5"))
		gloss(xf*Vector2(-12,40),4,26,0.4)
		if m.holding: stream(bottle_at+Vector2(0,12),tip,col,5)

## Glaze over a donut on a wire rack (strawberry pink or chocolate).
func dip(c: Vector2) -> void:
	var k = fillk()
	var flavor = str(m.dish.get("flavor",""))
	var glaze = {"choco":Color("4a2416"),"berry":Color("f59fb5")}.get(flavor,Color("fffaf0"))
	var at = c+Vector2(0,76)
	# Wire rack.
	for i in range(9): seg(at+Vector2(-140+i*35,22),at+Vector2(-150+i*37,-10),Color("98a6ae"),2.5)
	for j in range(3): seg(at+Vector2(-150,-6+j*12),at+Vector2(150,-6+j*12),Color("b9c4ca"),2.5)
	var dc = at+Vector2(0,-16)
	donut(dc,84,Color("d98a40"),true)
	var cover = smoothstep(0.0,0.95,k)
	if cover > 0.02:
		var outer = PackedVector2Array()
		for i in range(48):
			var a = TAU*i/48.0
			var drip = 1.0+(0.06*sin(a*7.0)+0.05*sin(a*11.0+1.0))*cover
			if sin(a) > 0.2: drip += over()*0.25*maxf(0,sin(a*5.0))
			outer.append(dc+Vector2(cos(a)*84*drip,sin(a)*42*drip+(6 if sin(a) > 0 else 0))*lerpf(0.5,1.0,cover))
		ink(outer,glaze,2.5)
		oval(dc+Vector2(0,-4),30,14,Color("fff3e0").darkened(0.05),2.5)
		gloss(dc+Vector2(-40,-18),20,6,0.5)
		if flavor == "berry" and k > 0.5:
			for i in range(int((k-0.5)*30)):
				var a = i*2.39
				var r = 44+fposmod(i*7.0,30.0)
				spot(dc+Vector2(cos(a)*r,sin(a)*r*0.48-4),3,2,Color("d6304a"))
		if flavor == "choco" and k > 0.6:
			for i in range(int((k-0.6)*30)):
				var a = i*2.39
				var r = 46+fposmod(i*7.0,28.0)
				seg(dc+Vector2(cos(a)*r,sin(a)*r*0.48-4),dc+Vector2(cos(a)*r+5,sin(a)*r*0.48-2),[Color("ff8fb0"),Color("8fd0ff"),Color("ffe28a"),Color("fffaf0")][i%4],3)
	# The glaze ladled on from above.
	var ladle_at = dc+Vector2(60,-110)
	var xf = Transform2D(-0.6 if m.holding else 0.0,ladle_at)
	var bowl = PackedVector2Array()
	for q in arc(Vector2.ZERO,30,24,0.0,PI,16): bowl.append(xf*q)
	ink(bowl,Color("e6edf1"))
	fill(ell(xf*Vector2(0,1),27,6),glaze)
	inked_line(PackedVector2Array([xf*Vector2(28,-2),xf*Vector2(100,-60)]),Color("cfd8de"),7)
	if m.holding: stream(xf*Vector2(-28,2),dc+Vector2(0,-20),glaze,10)

func scoop(c: Vector2) -> void:
	var k = fillk()
	var id = str(m.dish.get("id",""))
	var kind = str(m.dish.get("kind",""))
	var glass = "soda" if id in ["soda_melon","soda_blue"] else ("parfait" if kind == "parfait" else "tall")
	var o = c+Vector2(-20,glass_bottom(glass))
	var info: Dictionary
	glass_back(glass,o)
	if kind == "parfait":
		info = parfait_layers(o,1.0)
	else:
		var top_col = {"soda_melon":Color("8ae06a"),"soda_blue":Color("6ac0f0"),"coffee_float":Color("5a3322")}.get(id,Color("8ae06a"))
		var bot_col = top_col.darkened(0.3)
		info = liquid(glass,o,0.86,top_col,bot_col)
		for i in range(3): ice(o+Vector2(-20+i*20,0)+Vector2(0,info.y-o.y+8),1.0,0.4*i)
	glass_front(glass,o)
	var r = 6.0+k*44.0
	# The scoop rests on the rim, bulging above the glass.
	var rim_y = o.y+glass_top(glass)
	var base = Vector2(o.x,minf(info.y,rim_y+r*0.25)-r*0.55)
	var vanilla = Color("fff6e6")
	if kind == "parfait":
		vanilla = {"matcha":Color("cfe2a8"),"choco":Color("8a5a3a")}.get(str(m.dish.get("flavor","")),Color("fff6e6"))
	inked_dot(base,r,vanilla,3.0)
	for i in range(9):
		var a = PI*(0.05+0.1*i)
		dot(base+Vector2(cos(a)*r*0.95,sin(a)*r*0.4+r*0.45),r*0.17,vanilla)
	dot(base+Vector2(-r*0.35,-r*0.35),r*0.22,Color(1,1,1,0.7))
	if id.begins_with("soda") and k > 0.4:
		# Ice cream melting into the soda leaves a frothy ring.
		line(arc(Vector2(o.x,info.y),info.hw,info.hw*0.2,0.0,PI,16),Color(1,1,1,0.8),4)
	if k > 0.85:
		var ch = base+Vector2(r*0.15,-r-6)
		seg(ch,ch+Vector2(8,-16),Color("6b8f3a"),3)
		inked_dot(ch,9,Color("d42a3c"),2.5)
		gloss(ch+Vector2(-3,-3),2.5,2,0.8)
	if kind == "parfait" and k > 0.6:
		var wafer = PackedVector2Array([base+Vector2(r*0.4,-r*0.2),base+Vector2(r*0.4+12,-r*0.2-6),base+Vector2(r*0.4+30,-r-40),base+Vector2(r*0.4+18,-r-40)])
		ink(wafer,Color("f3c47a"),2.5)
	# The scoop tool lowering the ball.
	var tool_at = base+Vector2(r*0.7+10,-r-24)
	inked_line(PackedVector2Array([tool_at,tool_at+Vector2(70,-60)]),Color("cfd8de"),8)
	ink(arc(tool_at,20,14,PI*0.9,PI*2.1,12),Color("e6edf1"),3.0)

## Parfait layers bottom to top; returns the top like `liquid`.
func parfait_layers(o: Vector2, k: float) -> Dictionary:
	var flavor = str(m.dish.get("flavor",""))
	var layers = []
	match flavor:
		"matcha": layers = [Color("e8c48a"),Color("fff6e6"),Color("8fb36a"),Color("fff6e6"),Color("6d2b26"),Color("cfe2a8")]
		"choco": layers = [Color("e8c48a"),Color("fff6e6"),Color("4a2718"),Color("fff6e6"),Color("7a4a32"),Color("fff6e6")]
		_: layers = [Color("e8c48a"),Color("fff6e6"),Color("e8364f"),Color("fff6e6"),Color("ffb84a"),Color("fff6e6")]
	var info = {"y":o.y,"hw":0.0}
	var total = layers.size()
	var shown = k*total
	for i in range(total-1,-1,-1):
		var lv = (i+1.0)/total*0.9
		if shown > i:
			var part = clampf(shown-i,0.0,1.0)
			var lv2 = (i+part)/total*0.9
			var col: Color = layers[i]
			var r = liquid("parfait",o,lv2 if i == int(shown) else lv,col,col.darkened(0.06))
			if i == mini(int(shown),total-1) or (i == total-1 and shown >= total): info = r
	# Cornflakes and fruit pieces in their layers.
	for i in range(total):
		if shown <= i: continue
		var y = o.y+lerpf(10.0,glass_top("parfait"),(i+0.5)/total*0.9)
		for j in range(4):
			var x = o.x-24+j*16
			match i:
				0: spot(Vector2(x,y+sin(j)*3),6,3,Color("c98a45"))
				2:
					if flavor == "": half_strawberry(Vector2(x,y+4),0.6)
					elif flavor == "matcha": ink(rrect(Rect2(Vector2(x-5,y-4),Vector2(10,9)),2),Color("6d9a46"),1.5)
					else: ink(rrect(Rect2(Vector2(x-5,y-4),Vector2(10,9)),2),Color("3a1d12"),1.5)
				4:
					if flavor == "matcha": inked_dot(Vector2(x,y),3,Color("6d2b26"),1.2)
	return info

func layer(c: Vector2) -> void:
	var k = fillk()
	var kind = str(m.dish.get("kind",""))
	if kind == "parfait":
		var o = c+Vector2(-20,glass_bottom("parfait"))
		glass_back("parfait",o)
		var info = parfait_layers(o,k)
		glass_front("parfait",o)
		var spout = jug(o+Vector2(100,glass_top("parfait")-50),1.0 if m.holding else 0.0,Color(1,0.97,0.94))
		if m.holding: stream(spout,Vector2(spout.x+2,info.y),Color("fff6e6"),7)
		return
	# Mille crêpe: thin crêpes and cream stacked one by one.
	var flavor = str(m.dish.get("flavor",""))
	var crepe_col = {"matcha":Color("b8d07a"),"choco":Color("7a4a32")}.get(flavor,Color("efc985"))
	var fill_col = {"berry":Color("fbd3dc"),"matcha":Color("eaf2d4"),"choco":Color("e8d0c0")}.get(flavor,Color("fff6e6"))
	var at = c+Vector2(0,90)
	plate(at+Vector2(0,6),130)
	var layers = int(k*14.0)
	var h = 0.0
	for i in range(layers+1):
		var y = at.y-h
		var col = crepe_col if i%2 == 0 else fill_col
		var th = 4.0 if i%2 == 0 else 5.0
		extrude(ell(Vector2(at.x,y-th),100,30,40),th,col.darkened(0.08),col,1.6 if i < layers else W)
		h += th
	outline(ell(Vector2(at.x,at.y-h),100,30,40),W)
	# Offset spatula smoothing the newest layer.
	var sp = Vector2(at.x-40+sin(m.t*6.0)*(30.0 if m.holding else 0.0),at.y-h-4)
	knife(sp,true)
	if flavor == "berry" and k > 0.6:
		for i in range(int((k-0.6)*12)): half_strawberry(Vector2(at.x-60+i*24,at.y-h-6),0.9)

func foam(c: Vector2) -> void:
	var k = fillk()
	var id = str(m.dish.get("id",""))
	var o = c+Vector2(-30,glass_bottom("tall"))
	glass_back("tall",o)
	var tea = Color("c8642e") if id != "foam_matcha" else Color("b8d88a")
	var info = liquid("tall",o,0.72,tea,tea.darkened(0.25))
	for i in range(3): ice(o+Vector2(-20+i*20,info.y-o.y+16+i*6),1.0,0.4*i)
	var h = k*40.0
	if h > 1.0:
		var top_y = info.y-h
		var cap = clip(glass_inner("tall",o),Vector2(0,-1),-top_y)
		cap = clip(cap,Vector2(0,1),info.y+4)
		vgrad(cap,Color("fff6e4"),Color("efdcbc"))
		# The thick cap mounds a little over the rim of tea below it.
		var dome = ell(Vector2(o.x,top_y),info.hw+h*0.04,(info.hw+h*0.04)*0.24)
		ink(dome,Color("fffaf0"),2.5)
		gloss(Vector2(o.x-info.hw*0.4,top_y-2),info.hw*0.3,3,0.8)
		for i in range(int(k*20)): dot(Vector2(o.x-36+fposmod(i*13.0,72.0),top_y+4+fposmod(i*7.0,maxf(2,h))),1.3,Color(1,1,1,0.9))
		if id == "foam_matcha" and k > 0.7:
			for i in range(int((k-0.7)*40)): dot(Vector2(o.x-34+fposmod(i*11.0,68.0),top_y+fposmod(i*3.0,6.0)-3),1.5,Color("6d9a46"))
		var wave = PackedVector2Array()
		for j in range(12):
			var u = j/11.0
			wave.append(Vector2(o.x-info.hw+u*info.hw*2,info.y+sin(u*9.0+m.t)*2.5))
		line(wave,Color(Color("d9b98a"),0.9),3)
	glass_front("tall",o)
	var spout = jug(o+Vector2(96,glass_top("tall")-50),1.0 if m.holding else 0.0,Color(1,0.98,0.94))
	if m.holding: stream(spout,Vector2(spout.x+2,info.y-h),Color("fff4dc"),11)

## Mochi skin gathered up round red bean paste and a whole strawberry.
func wrap_mochi(c: Vector2) -> void:
	var k = fillk()
	var at = c+Vector2(0,70)
	plate(at+Vector2(0,10),120)
	var skin = Color("fff6f8")
	var close = smoothstep(0.0,1.0,k)
	# Flat skin at first; its rim rises to meet over the top.
	var r = lerpf(84.0,54.0,close)
	var dome_h = lerpf(10.0,74.0,close)
	shadow(at+Vector2(0,6),r*1.05,14)
	# Filling showing through the opening until it closes.
	var open = 1.0-close
	var body = PackedVector2Array()
	body.append_array(arc(at,r,dome_h,PI,TAU,24))
	body.append_array(arc(at,r,r*0.25,0.0,PI,16))
	ink(body,skin)
	if open > 0.05:
		var hole = ell(at+Vector2(0,-dome_h*0.92),r*0.62*open+3,r*0.18*open+1)
		fill(hole,Color("6d2b26"))
		if open > 0.25: strawberry(at+Vector2(0,-dome_h-8*open),1.5*open+0.4,0.0)
	else:
		# Closed: a dusting of starch and the tip of the berry peeking.
		for i in range(14): dot(at+Vector2(-40+fposmod(i*23.0,80.0),-dome_h*0.6+fposmod(i*9.0,30.0)),1.2,Color(1,1,1,0.9))
	gloss(at+Vector2(-r*0.35,-dome_h*0.6),r*0.22,dome_h*0.1+2,0.6)
	# Pleats where it gathers.
	for i in range(5):
		var a = PI+PI*(0.15+0.7*i/4.0)
		var p0 = at+Vector2(cos(a)*r*0.9,sin(a)*dome_h*0.85)
		line(PackedVector2Array([p0,p0.lerp(at+Vector2(0,-dome_h),0.3*close)]),Color(Color("f0d8dc"),close),2.0)
	if over() > 0.0:
		for i in range(3): spot(at+Vector2(-20+i*20,-dome_h-2),5*over(),3*over(),Color("6d2b26"))

## A fresh cream puff filled through its base: it fattens, cream peeks out.
func fill_puff(c: Vector2) -> void:
	var k = fillk()
	var at = c+Vector2(0,74)
	plate(at+Vector2(0,12),110)
	var s = 1.0+0.14*k+0.1*over()
	var col = Color("dc9a4c")
	var pts = PackedVector2Array()
	pts.append_array(arc(at,72*s,58*s,PI,TAU,28))
	pts.append_array(arc(at,72*s,12,0.0,PI,12))
	ink(pts,col)
	for j in range(6):
		var cj = at+Vector2(-48+j*19,-40*s+sin(j*2.0)*10)
		line(PackedVector2Array([cj,cj+Vector2(6,-4),cj+Vector2(12,2)]),Color(col.lightened(0.3)),2.5)
	gloss(at+Vector2(-26,-36*s),18,6,0.3)
	for i in range(int(k*16)): dot(at+Vector2(-50+fposmod(i*23.0,100.0),-50*s+fposmod(i*11.0,20.0)),1.3,Color(1,1,1,0.9))
	if over() > 0.0: ink(ell(at+Vector2(30,-8),10*over()+3,6*over()+2),Color("fff1c4"),2.0)
	# The nozzle goes in from the side.
	var tip = at+Vector2(64*s,-14)
	bag(tip+Vector2(40,-30),Color("fff1c4"))

## Lemon curd poured into a baked shell; blueberry sauce over cheesecake.
func ladle(c: Vector2) -> void:
	var k = fillk()
	var kind = str(m.dish.get("kind",""))
	var at = c+Vector2(-10,96)
	if kind == "cheesecake":
		plate(at+Vector2(0,10),120)
		var face = cake_round(at,92,58,Color("fbf1d8"),Color("f2d8a0"))
		var spread_r = smoothstep(0.0,1.0,k)
		if spread_r > 0.02:
			var sauce = PackedVector2Array()
			for i in range(40):
				var a = TAU*i/40.0
				var wob = 1.0+0.08*sin(a*5.0+1.0)
				sauce.append(at+Vector2(0,-58)+Vector2(cos(a)*88*spread_r*wob,sin(a)*28*spread_r*wob))
			ink(sauce,Color("5a3a8a"),2.0)
			gloss(at+Vector2(-30*spread_r,-64),26*spread_r,5*spread_r,0.4)
			for i in range(int(k*10)): inked_dot(at+Vector2(-50+fposmod(i*29.0,100.0),-62+fposmod(i*7.0,14.0))*1.0,4,Color("3a2a7a"),1.5)
			if over() > 0.0:
				for i in range(3):
					var dp = at+Vector2(-60+i*60,-40)
					line(PackedVector2Array([dp,dp+Vector2(0,30*over())]),INK,10)
					line(PackedVector2Array([dp,dp+Vector2(0,30*over())]),Color("5a3a8a"),6)
		var spoon_at = at+Vector2(0,-150)
		inked_line(PackedVector2Array([spoon_at,spoon_at+Vector2(90,-30)]),Color("cfd8de"),7)
		ink(ell(spoon_at,20,12),Color("e6edf1"),3.0)
		fill(ell(spoon_at+Vector2(0,1),16,8),Color("5a3a8a"))
		if m.holding: stream(spoon_at+Vector2(-12,6),at+Vector2(0,-60),Color("5a3a8a"),7)
		return
	plate(at+Vector2(0,14),122)
	var inside = tart_shell(at,96,Color("e0a050"))
	var curd = Color("f8d84a")
	var lv = smoothstep(0.0,1.0,k)
	if lv > 0.02:
		var surface = scaled(inside,at+Vector2(0,1),Vector2(0.3+0.68*lv,0.3+0.68*lv))
		fill(moved(surface,Vector2(0,-6*lv)),curd)
		gloss(at+Vector2(-30*lv,-8*lv),30*lv,5*lv,0.5)
	if over() > 0.0:
		for i in range(3):
			var dp = at+Vector2(-50+i*50,14)
			line(PackedVector2Array([dp,dp+Vector2(0,20*over())]),INK,10)
			line(PackedVector2Array([dp,dp+Vector2(0,20*over())]),curd,6)
	saucepan_pour(at+Vector2(110,-130),at+Vector2(0,-8*lv),curd)

## Galaxy mirror glaze poured over the dome cake on a rack.
func glaze(c: Vector2) -> void:
	var k = fillk()
	var at = c+Vector2(0,96)
	for i in range(9): seg(at+Vector2(-140+i*35,22),at+Vector2(-150+i*37,-10),Color("98a6ae"),2.5)
	var face = cake_round(at,86,70,Color("fbe7d0"),Color("fff3e0"))
	var cover = smoothstep(0.0,1.0,k)
	if cover > 0.02:
		var g = PackedVector2Array()
		g.append_array(arc(at+Vector2(0,-70),88,30,PI,TAU,24))
		var lip_y = -70+70*cover
		for i in range(25):
			var u = i/24.0
			var x = 88-u*176
			var drip = sin(u*TAU*4.0+1.0)*8.0+sin(u*TAU*7.0)*5.0
			g.append(at+Vector2(x,lip_y+drip*cover+30*sin(PI*u)*0.5))
		vgrad(g,Color("2c3488"),Color("8a4ac8"))
		outline(g,2.0)
		for i in range(14): sparkle(at+Vector2(-70+fposmod(i*37.0,140.0),-86+fposmod(i*23.0,70.0*cover+10.0)),2.5+fposmod(i*1.3,2.0),0.9)
		line(arc(at+Vector2(0,-80),60,16,PI*1.1,PI*1.6,10),Color(1,0.7,0.9,0.6),4)
	var spout = jug(at+Vector2(110,-170),1.0 if m.holding else 0.0,Color(0.85,0.8,1.0))
	if m.holding: stream(spout,at+Vector2(0,-96),Color("4a3ca8"),9)

# ======================================================================
# Dispatch
# ======================================================================
func draw(verb: String, c: Vector2) -> void:
	match verb:
		"froth": froth(c)
		"shake": shake_tea(c)
		"knead": knead(c)
		"mash": mash(c)
		"stir": stir(c)
		"chasen": chasen(c)
		"bake": bake(c)
		"toast": toast_oven(c)
		"waffle": waffle_iron(c)
		"fry": fry(c)
		"griddle": griddle(c)
		"crepe": crepe(c)
		"pipe": pipe(c)
		"pour": pour(c)
		"spread": spread(c)
		"drizzle": drizzle(c)
		"dip": dip(c)
		"scoop": scoop(c)
		"layer": layer(c)
		"foam": foam(c)
		"wrap": wrap_mochi(c)
		"fill": fill_puff(c)
		"ladle": ladle(c)
		"glaze": glaze(c)
