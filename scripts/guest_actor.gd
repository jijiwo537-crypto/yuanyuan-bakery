class_name GuestActor
extends Node3D
## A guest with a small story: walk in, pull out a chair, hop up, tuck in,
## enjoy, then hop down and leave. All motion is procedural on `body` so the
## static plush models still feel alive (hop gait for birds and frogs, waddle
## for cats), with dust puffs on every footfall.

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
var meal: Node3D
var meal_time = 0.0
const MEAL_LENGTH = 9.0
var ground_y = 0.12

func setup(w: BakeryWorld, model: Node3D, kind: String) -> void:
	world = w
	body = model
	add_child(body)
	gait = "hop" if kind in ["riceball","laide"] else "waddle"
	speed = 1.5 if gait == "hop" else 1.7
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

func start_eating(recipe: int) -> void:
	set_meta("seated",false)
	for child in get_children():
		if child is StaticBody3D: child.queue_free()
	state = "eating"
	meal_time = 0.0
	if not chair.is_empty():
		meal = world.dessert(world,chair.home+chair.inward*0.62+Vector3(0,0.8,0),recipe,0.42)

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
		visible = delay < 0.6 or state != "enter"
		return
	visible = true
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
			chair_out(1.0-k)
			position = chair.home+chair.out*0.4*(1.0-k)+chair.inward*0.06*k+Vector3(0,chair.top-0.06,0)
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
			var k = meal_time/MEAL_LENGTH
			# Little bites: lean in, nibble, sit back happy.
			var bite = maxf(0,sin(meal_time*5.0))
			body.rotation.x = lerpf(body.rotation.x,0.18*bite,1-exp(-delta*10))
			body.scale = body.scale.lerp(Vector3(1.0+0.04*bite,1.0-0.05*bite,1.0+0.04*bite),1-exp(-delta*10))
			body.rotation.z = sin(meal_time*2.0)*0.06
			if is_instance_valid(meal): meal.scale = Vector3.ONE*0.42*maxf(0.15,1.0-k)
			if int(meal_time*1.2) != int((meal_time-delta)*1.2) and is_instance_valid(world.fx):
				world.fx.hearts(global_position+Vector3(0,1.5,0),1)
			if meal_time >= MEAL_LENGTH:
				if is_instance_valid(meal): meal.queue_free()
				state = "seated"
				done_eating.emit(self)
		"untuck":
			timer += delta
			var k = smooth(timer/0.35)
			chair_out(k)
			position = chair.home+chair.out*0.4*k+Vector3(0,chair.top-0.06,0)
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

func walk(delta: float) -> void:
	if route.is_empty():
		moving_amount = move_toward(moving_amount,0,delta*5)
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
		route.pop_front()
		return
	moving_amount = move_toward(moving_amount,1,delta*4)
	var step = speed*delta
	if gait == "hop":
		# Hoppers only travel while airborne.
		var s = fposmod(phase,1.0)
		step *= 1.9 if s < 0.62 else 0.0
	position += dir.normalized()*minf(step,dir.length())
	position.y = ground_y
	face(dir,delta,10)
	if not stroll and position.distance_to(Vector3(-7.1,0.12,3.75)) < 1.6: world.door_open_request = true
	pose_walk(delta)

func pose_walk(delta: float) -> void:
	if gait == "hop":
		phase += delta*2.1
		var s = fposmod(phase,1.0)
		var contact = s >= 0.62
		if s < 0.62:
			var k = s/0.62
			body.position = Vector3(0,sin(k*PI)*0.2,0)
			var st = sin(k*PI)
			body.scale = Vector3(1.0-0.07*st,1.0+0.12*st,1.0-0.07*st)
			body.rotation.x = lerpf(-0.18,0.12,k)
		else:
			var k = (s-0.62)/0.38
			body.position = Vector3.ZERO
			var sq = sin(k*PI)
			body.scale = Vector3(1.0+0.12*sq,1.0-0.16*sq,1.0+0.12*sq)
			body.rotation.x = lerpf(0.12,-0.05,k)
		body.rotation.z = 0
		if contact and not last_contact: footstep.emit(global_position)
		last_contact = contact
	else:
		phase += delta*speed*4.4
		var s = sin(phase*PI)
		body.position = Vector3(0,absf(s)*0.07,0)
		body.rotation.z = s*0.13
		body.rotation.x = 0.07
		body.rotation.y = s*0.06
		var bob = cos(phase*TAU)
		body.scale = Vector3(1.0-0.03*bob,1.0+0.05*bob,1.0-0.03*bob)
		var contact = absf(s) < 0.15
		if contact and not last_contact: footstep.emit(global_position)
		last_contact = contact

func pose_idle(delta: float, amount: float) -> void:
	var breathe = sin(t*2.2)*0.025*amount
	var jump = happy*absf(sin(t*14.0))*0.16
	body.position = body.position.lerp(Vector3(0,jump,0),1-exp(-delta*12))
	body.scale = body.scale.lerp(Vector3(1.0-breathe*0.5,1.0+breathe,1.0-breathe*0.5),1-exp(-delta*10))
	body.rotation.z = lerpf(body.rotation.z,sin(t*1.3)*0.04*amount+sin(t*18.0)*0.08*happy,1-exp(-delta*8))
	body.rotation.x = lerpf(body.rotation.x,0.0,1-exp(-delta*8))
	body.rotation.y = lerpf(body.rotation.y,sin(t*0.7)*0.15*amount,1-exp(-delta*3))
