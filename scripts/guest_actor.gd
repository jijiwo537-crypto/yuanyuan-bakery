class_name GuestActor
extends Node3D
## A guest with a small story: walk in, pull out a chair, hop up, tuck in,
## enjoy, then hop down and leave. All motion is procedural on `body` so the
## static plush models still feel alive: everyone strides on two feet, with
## dust puffs on every footfall.

signal footstep(pos: Vector3)
signal done_eating(actor: GuestActor)
var world: BakeryWorld
var body: Node3D
var gait = "waddle"
var speed = 1.65
var route: Array = []
var chair: Dictionary = {}
var state = "wait"
var timer = 0.0
var delay = 0.0
var phase = 0.0
var t = 0.0
var happy = 0.0
var hop_from = Vector3.ZERO
var hop_to = Vector3.ZERO
var leaving = false
var last_contact = false
var moving_amount = 0.0
var stroll = false
var chase_time = 0.0
var chase_target: Node3D

## Stop and jump for a butterfly, paws up, a few times.
func chase(target: Node3D) -> void:
	chase_target = target
	chase_time = 2.4
var step_rate = 4.6
var leg_mats: Array = []

## Swap each surface to the striding variant of the storybook shader.
func setup_legs() -> void:
	var walk_shader = preload("res://shaders/storybook_walk.gdshader")
	var lowest = INF
	var highest = -INF
	for m in body.find_children("*","MeshInstance3D",true,false):
		var a = m.get_aabb()
		lowest = minf(lowest,a.position.y)
		highest = maxf(highest,a.end.y)
	var height = maxf(0.3,highest-lowest)
	for m in body.find_children("*","MeshInstance3D",true,false):
		for i in m.mesh.get_surface_count():
			var src = m.get_surface_override_material(i)
			if not src is ShaderMaterial: continue
			var mat = ShaderMaterial.new()
			mat.shader = walk_shader
			for key in ["pigment","painted_vertices","glaze","nap","lamp"]:
				var v = src.get_shader_parameter(key)
				if v != null: mat.set_shader_parameter(key,v)
			mat.set_shader_parameter("ground",lowest-m.position.y)
			mat.set_shader_parameter("leg_height",height*0.24)
			mat.set_shader_parameter("stride",height*0.075)
			mat.set_shader_parameter("lift",height*0.05)
			m.set_surface_override_material(i,mat)
			leg_mats.append(mat)

var feet: Array = []

## Models built from parts (橘子) have real feet nodes to swing.
func find_feet() -> void:
	for m in body.find_children("Foot*","Node3D",true,false):
		feet.append([m,m.position])

func set_legs(phase_value: float, amount: float) -> void:
	for f in feet:
		var side = signf(f[1].x)
		var sw = sin(phase_value)*side*amount
		f[0].position = f[1]+Vector3(0,maxf(0,cos(phase_value)*side)*0.06*amount,sw*0.09)
	for mat in leg_mats:
		mat.set_shader_parameter("walk_phase",phase_value)
		mat.set_shader_parameter("walk_amount",amount)
var meal: Node3D
var meal_time = 0.0
var meal_length = MEAL_LENGTH
const MEAL_LENGTH = 24.0
var ground_y = 0.12

func setup(w: BakeryWorld, model: Node3D, kind: String) -> void:
	world = w
	body = model
	add_child(body)
	# Everyone walks on two feet; birds and frogs take quicker, shorter steps.
	gait = kind
	speed = 1.55 if kind in ["riceball","laide","mimi","naidan","naishu","pipi","abai"] else 1.7
	step_rate = 5.4 if kind in ["riceball","laide","mimi","naidan","naishu","pipi","abai"] else 4.4
	find_feet()
	if feet.is_empty() and gait not in ["orange","riceball","naidan"]: setup_legs()
	t = randf()*10.0

func enter(path: Array, seat: Dictionary, wait: float) -> void:
	route = path
	chair = seat
	delay = wait
	state = "enter"
	set_meta("seated",false)

func leave(path_out: Array) -> void:
	leaving = true
	set_meta("seated",false)
	set_meta("leaving",true)
	for child in get_children():
		if child is StaticBody3D: child.queue_free()
	if state == "seated" or state == "tuck":
		state = "untuck"
		timer = 0.0
		route = path_out
	else:
		release_chair()
		state = "exit"
		route = path_out

func celebrate() -> void:
	happy = 1.0

## stay = true: this guest will order again once the dessert is finished.
func start_eating(recipe: int, stay: bool = false) -> void:
	set_meta("seated",false)
	set_meta("stay",stay)
	if not stay:
		for child in get_children():
			if child is StaticBody3D: child.queue_free()
	state = "eating"
	meal_time = 0.0
	meal_length = minf(MEAL_LENGTH,maxf(1.0,world.closing_in-12.0))
	if not chair.is_empty():
		meal = world.dessert_copy(world,world.table_serving_position(chair),recipe,0.74)

## Table slab (apron and top) relative to a seated body, and its radius.
const TABLE_RADIUS = 0.79
const SLAB_LOW = 0.33
const SLAB_HIGH = 0.56
static var body_profiles := {}
var seat_cache := {}

## Body points that could meet the table slab, in this actor's frame.
func body_profile() -> PackedVector2Array:
	if body_profiles.has(gait): return body_profiles[gait]
	var pts := PackedVector2Array()
	for m in body.find_children("*","MeshInstance3D",true,false):
		var xf: Transform3D = m.transform
		var n: Node = m.get_parent()
		while n != null and n != body:
			if n is Node3D: xf = n.transform*xf
			n = n.get_parent()
		xf = body.transform*xf
		for sidx in m.mesh.get_surface_count():
			var verts: PackedVector3Array = m.mesh.surface_get_arrays(sidx)[Mesh.ARRAY_VERTEX]
			var stride = maxi(1,verts.size()/600)
			for i in range(0,verts.size(),stride):
				var v = xf*verts[i]
				if v.y >= SLAB_LOW and v.y <= SLAB_HIGH and v.z > 0.0: pts.append(Vector2(v.x,v.z))
	body_profiles[gait] = pts
	return pts

## Signed distance along chair.out from the chair centre to where this guest
## sits: -0.06 tucks right in; positive values keep a clear gap to the table.
func seat_offset() -> float:
	if chair.is_empty(): return -0.06
	var key = chair.index
	if seat_cache.has(key): return seat_cache[key]
	var to_table = Vector2(chair.table.x-chair.home.x,chair.table.z-chair.home.z).length()
	var pts = body_profile()
	var o = -0.06
	while o < 0.5:
		var clear = true
		for p in pts:
			var along = to_table+o-p.y
			if along*along+p.x*p.x < (TABLE_RADIUS+0.035)*(TABLE_RADIUS+0.035):
				clear = false
				break
		if clear: break
		o += 0.02
	seat_cache[key] = o
	return o

func release_chair() -> void:
	if not chair.is_empty():
		world.free_chair(chair)

func chair_out(amount: float) -> void:
	if chair.is_empty(): return
	chair.node.position = chair.home+chair.out*0.4*amount

func face(dir: Vector3, delta: float, rate: float = 9.0) -> void:
	if Vector2(dir.x,dir.z).length() < 0.001: return
	rotation.y = lerp_angle(rotation.y,atan2(dir.x,dir.z),1-exp(-delta*rate))

func _process(delta: float) -> void:
	t += delta
	happy = maxf(0,happy-delta*1.2)
	if delay > 0:
		delay -= delta
		# An arrival waits out of sight until the doorway is free.
		if delay <= 0.0 and state == "enter" and not stroll and is_instance_valid(world) and not world.reserve_door(self):
			delay = 0.05
			visible = false
			return
		visible = delay < 0.6 or state != "enter"
		return
	visible = true
	if chase_time > 0:
		chase_time -= delta
		if is_instance_valid(chase_target): face(chase_target.global_position-global_position,delta,8)
		var k = fposmod(chase_time,0.8)/0.8
		var air = sin(k*PI)
		body.position = Vector3(0,air*0.32,0)
		body.scale = Vector3(1.0-0.08*air,1.0+0.16*air,1.0-0.08*air)
		body.rotation.x = -0.35*air
		body.rotation.z = sin(chase_time*9.0)*0.12
		set_legs(0.0,0.0)
		if chase_time <= 0:
			body.position = Vector3.ZERO
			body.scale = Vector3.ONE
		return
	match state:
		"enter","exit": walk(delta)
		"pull":
			timer += delta
			face(chair.home-position,delta)
			chair_out(smooth(timer/0.4))
			pose_idle(delta,0.6)
			body.rotation.x = -0.12*sin(clampf(timer/0.4,0,1)*PI)
			if timer >= 0.45: start_hop(chair.home+chair.out*0.4+Vector3(0,chair.top-0.06,0),"tuck")
		"hop_on","hop_off": hop(delta)
		"tuck":
			timer += delta
			var k = smooth(timer/0.4)
			# Tuck in only as far as this body clears the table edge; a bigger
			# guest keeps the chair a little pulled out instead of clipping.
			var o = seat_offset()
			chair_out(lerpf(1.0,maxf(0.0,o+0.06)/0.4,k))
			position = chair.home+chair.out*lerpf(0.4,o,k)+Vector3(0,chair.top-0.06,0)
			face(chair.table-chair.home,delta,6)
			pose_idle(delta,1.0)
			if timer >= 0.42:
				state = "seated"
				set_meta("seated",true)
		"seated":
			face(chair.table-chair.home,delta,4)
			position.y = chair.top-0.06
			pose_idle(delta,1.0)
		"eating":
			face(chair.table-chair.home,delta,4)
			position.y = chair.top-0.06
			meal_time += delta
			var k = meal_time/meal_length
			# Little bites: lean in, nibble, sit back happy.
			var bite = maxf(0,sin(meal_time*5.0))
			body.rotation.x = lerpf(body.rotation.x,0.18*bite,1-exp(-delta*10))
			body.scale = body.scale.lerp(Vector3(1.0+0.04*bite,1.0-0.05*bite,1.0+0.04*bite),1-exp(-delta*10))
			body.rotation.z = sin(meal_time*2.0)*0.06
			if is_instance_valid(meal): meal.scale = Vector3.ONE*0.74*maxf(0.4,1.0-k)
			if int(meal_time*1.2) != int((meal_time-delta)*1.2) and is_instance_valid(world.fx):
				world.fx.hearts(global_position+Vector3(0,1.5,0),1)
			if meal_time >= meal_length or world.closing_in <= 12.0:
				if is_instance_valid(meal): meal.queue_free()
				state = "seated"
				if get_meta("stay",false):
					set_meta("stay",false)
					set_meta("seated",true)
					celebrate()
				else:
					done_eating.emit(self)
		"untuck":
			timer += delta
			var k = smooth(timer/0.35)
			var o = seat_offset()
			chair_out(lerpf(maxf(0.0,o+0.06)/0.4,1.0,k))
			position = chair.home+chair.out*lerpf(o,0.4,k)+Vector3(0,chair.top-0.06,0)
			face(chair.out,delta,5)
			pose_idle(delta,1.0)
			if timer >= 0.38: start_hop(chair.approach,"exit_chair")
		"exit_chair":
			timer += delta
			chair_out(1.0-smooth(timer/0.35))
			pose_idle(delta,0.6)
			if timer >= 0.36:
				release_chair()
				state = "exit"

func smooth(x: float) -> float:
	x = clampf(x,0,1)
	return x*x*(3.0-2.0*x)

func start_hop(target: Vector3, next: String) -> void:
	hop_from = position
	hop_to = target
	timer = 0.0
	set_meta("after_hop",next)
	state = "hop_on" if next == "tuck" else "hop_off"

## Anticipation squash, airborne stretch along a parabola, landing squash.
func hop(delta: float) -> void:
	timer += delta
	var crouch = 0.14
	var air = 0.42
	face(hop_to-hop_from,delta,12)
	if timer < crouch:
		var k = timer/crouch
		body.scale = Vector3(1.0+0.14*k,1.0-0.2*k,1.0+0.14*k)
		body.position = Vector3.ZERO
	elif timer < crouch+air:
		var k = (timer-crouch)/air
		position = hop_from.lerp(hop_to,k)+Vector3(0,sin(k*PI)*0.55,0)
		var stretch = sin(k*PI)
		body.scale = Vector3(1.0-0.08*stretch,1.0+0.16*stretch,1.0-0.08*stretch)
		body.rotation.x = lerpf(-0.25,0.15,k)
	elif timer < crouch+air+0.16:
		position = hop_to
		var k = (timer-crouch-air)/0.16
		var sq = sin(k*PI)
		body.scale = Vector3(1.0+0.16*sq,1.0-0.2*sq,1.0+0.16*sq)
		body.rotation.x = lerpf(0.15,0.0,k)
		if not last_contact:
			last_contact = true
			footstep.emit(global_position)
	else:
		last_contact = false
		body.scale = Vector3.ONE
		body.rotation.x = 0
		var next = get_meta("after_hop","")
		timer = 0.0
		if next == "tuck": state = "tuck"
		else: state = "exit_chair"

var yield_factor = 1.0
var stuck_time = 0.0
var last_goal_distance = INF
var blocked_duration = 0.0
var door_waiting = false

## Local steering: slide around people walking nearby (step to the right when
## meeting head on, slow down behind someone) without leaving walkable floor.
func avoid(heading: Vector3, delta: float) -> Vector3:
	var push = Vector3.ZERO
	var slow = 1.0
	for other in world.walkers():
		if other == self or not is_instance_valid(other): continue
		var d: Vector3 = position-other.position
		d.y = 0
		var l = d.length()
		if l > 0.9 or l < 0.001: continue
		var away = d/l
		var ahead = heading.dot(-away)
		push += away*(0.9-l)/0.9*1.4
		if ahead > 0.3:
			# Someone in front: veer right, and the later arrival gives way.
			push += Vector3(-heading.z,0,heading.x)*(0.9-l)*1.6
			if l < 0.55 and get_instance_id() > other.get_instance_id(): slow = minf(slow,0.35)
			# Right behind someone: hang back instead of walking into them.
			if ahead > 0.6 and l < 0.75: slow = minf(slow,clampf((l-0.35)/0.4,0.0,1.0))
	# Never wait forever: after a moment the yielding guest squeezes past.
	if slow < 1.0: stuck_time += delta
	else: stuck_time = 0.0
	if stuck_time > 1.6: slow = 1.0
	yield_factor = move_toward(yield_factor,slow,delta*4.0)
	if push == Vector3.ZERO: return heading
	var steer = (heading+push).normalized()
	if steer.dot(heading) < -0.2: steer = (steer+heading*1.2).normalized()
	if world.guest_walkable(position+steer*0.3) or not world.guest_walkable(position): return steer
	return heading

func _exit_tree() -> void:
	if is_instance_valid(world): world.release_door(self)

func walk(delta: float) -> void:
	if route.is_empty():
		if is_instance_valid(world): world.release_door(self)
		moving_amount = move_toward(moving_amount,0,delta*5)
		set_legs(phase,0.0)
		if state == "exit" or stroll:
			queue_free()
			return
		if chair.is_empty():
			pose_idle(delta,1.0)
			return
		state = "pull"
		timer = 0.0
		return
	var goal: Vector3 = route[0]
	var dir = goal-position
	dir.y = 0
	if dir.length() < 0.08:
		position = goal
		route.pop_front()
		last_goal_distance = INF
		return
	moving_amount = move_toward(moving_amount,1,delta*4)
	var hurry = 1.35 if state == "exit" and world.closing_in <= 24.0 else 1.0
	var step = speed*hurry*delta
	var heading = dir.normalized()
	var next = position+heading*minf(step,dir.length())
	# The doorway is one lane: step into it only while holding it, and let
	# it go once through. Departures get it first (World.reserve_door).
	if not stroll:
		var inside = world.in_door_passage(position)
		if world.in_door_passage(next) and not inside and not world.holds_door(self):
			if not world.reserve_door(self):
				door_waiting = true
				moving_amount = move_toward(moving_amount,0,delta*5)
				set_legs(phase,0.0)
				pose_idle(delta,1.0)
				return
		elif world.holds_door(self) and not inside and not world.in_door_passage(next):
			world.release_door(self)
	door_waiting = false
	if state == "exit" or world.guest_walkable(next) or not world.guest_walkable(position):
		position = next
		blocked_duration = 0.0
	else:
		blocked_duration += delta
		if blocked_duration > 0.5:
			var destination: Vector3 = route.back()
			var replacement = world.npc_route(position,destination)
			if not replacement.is_empty():
				if world.clear_line(replacement.back(),destination): replacement.append(destination)
				route = replacement
			blocked_duration = 0.0
	position.y = ground_y
	face(dir,delta,10)
	if not stroll and position.distance_to(Vector3(-7.1,0.12,3.75)) < 1.6: world.door_open_request = true
	pose_walk(delta)

## Two-legged stride: legs swing (shader), body bobs twice per cycle,
## sways side to side and leans into the walk.
func pose_walk(delta: float) -> void:
	var rate = step_rate
	match gait:
		"orange": rate = speed*4.4*PI
		"anthony": rate = 6.3
		"mimi": rate = 9.2
		"laide": rate = 5.9
		"riceball": rate = 7.0
		"naidan": rate = 7.6
		"naishu": rate = 8.4
		"pipi": rate = 6.6
		"abai": rate = 6.2
	phase += delta*rate
	var swing = sin(phase)
	var bob = absf(swing)
	var contact = bob < 0.2
	if gait == "orange":
		# Original waddle from Orange's first appearance.
		body.position = Vector3.UP*bob*0.07
		body.rotation = Vector3(0.07,swing*0.06,swing*0.13)
		var pulse = cos(phase*2.0)
		body.scale = Vector3(1-0.03*pulse,1+0.05*pulse,1-0.03*pulse)
		contact = bob < 0.15
	else:
		# Laide strides on two webbed feet like everyone else, with a slight
		# frog-ish sway instead of the old hop.
		var roll = {"mimi":0.105,"laide":0.085}.get(gait,0.065)
		set_legs(phase,moving_amount)
		body.position = Vector3(-swing*0.022,bob*bob*0.042,0)
		body.rotation = Vector3(0.045+0.025*cos(phase*2),0.045*sin(phase-0.3),swing*roll)
		body.scale = Vector3.ONE+Vector3(0.018,-0.034,0.018)*cos(phase*2)
		if gait == "abai":
			# Shoebill strut: a proud little bounce, a bow on every step and a
			# happy side-to-side waddle.
			body.position.y += bob*0.05
			body.rotation.x += 0.07*absf(cos(phase))
			body.rotation.z = swing*0.14
	if contact and not last_contact: footstep.emit(global_position)
	last_contact = contact

func pose_idle(delta: float, amount: float) -> void:
	if not leg_mats.is_empty() and moving_amount <= 0.01: set_legs(0.0,0.0)
	var breathe = sin(t*2.2)*0.025*amount
	var jump = happy*absf(sin(t*14.0))*0.16
	body.position = body.position.lerp(Vector3(0,jump,0),1-exp(-delta*12))
	body.scale = body.scale.lerp(Vector3(1.0-breathe*0.5,1.0+breathe,1.0-breathe*0.5),1-exp(-delta*10))
	body.rotation.z = lerpf(body.rotation.z,sin(t*1.3)*0.04*amount+sin(t*18.0)*0.08*happy,1-exp(-delta*8))
	body.rotation.x = lerpf(body.rotation.x,0.0,1-exp(-delta*8))
	body.rotation.y = lerpf(body.rotation.y,sin(t*0.7)*0.15*amount,1-exp(-delta*3))
