class_name MiniHelper
extends Node3D
## A small Yuanyuan who works on their own: bakes simple desserts (no
## mini-game, so no tips), carries them to guests, and wipes used tables.
## The shop logic in main.gd hands out jobs; this node walks and animates.

signal arrived(helper: MiniHelper)
var world: BakeryWorld
var animator: AnimationPlayer
var route: Array = []
var job := {}
var busy_timer = 0.0
var carry: Node3D
var speed = 2.55
var current = ""
var wander_wait = randf_range(1.0,3.0)
var blocked_for = 0.0
const WANDER = [Vector3(-3.0,0.12,-2.6),Vector3(-0.5,0.12,-2.7),Vector3(2.0,0.12,-2.6),Vector3(4.5,0.12,-2.4),Vector3(-1.0,0.12,0.6),Vector3(1.6,0.12,0.7),Vector3(-4.0,0.12,0.5),Vector3(3.8,0.12,2.6),Vector3(-2.6,0.12,3.3),Vector3(0.6,0.12,3.2)]

func setup(w: BakeryWorld, index: int) -> void:
	world = w
	var model = load("res://assets/models/yuanyuan_mobile.glb").instantiate()
	w.use_refined_mesh(model,"res://assets/models/yuanyuan_mini_refined.res")
	model.scale = Vector3.ONE*0.46
	add_child(model)
	w.paint_model(model)
	animator = model.find_child("AnimationPlayer",true,false)
	if animator:
		for clip in animator.get_animation_list(): animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	w.add_contact_shadow(self,Vector2(0.55,0.5))
	position = Vector3(-4.2+index*0.6,0.12,-2.6)
	carry = Node3D.new()
	carry.position = Vector3(0,0.95,0)
	add_child(carry)
	play("idle")

func play(clip: String) -> void:
	if animator and current != clip and animator.has_animation(clip):
		animator.play(clip,0.2,1.5 if clip == "walk" else 1.0)
		current = clip

func idle() -> bool:
	return job.is_empty()

func go(target: Vector3) -> void:
	if not world.walkable(target):
		var cell = world.nearest_cell(target)
		var reachable = world.navigation.get_point_position(cell.y*world.nav_size.x+cell.x)
		target = Vector3(reachable.x,position.y,reachable.y)
	route = world.npc_route(position,target)
	route.append(target)
	blocked_for = 0.0

func hold(recipe: int) -> void:
	for c in carry.get_children(): c.queue_free()
	if recipe >= 0: world.dessert(carry,Vector3.ZERO,recipe,0.32)

func _process(delta: float) -> void:
	if busy_timer > 0:
		busy_timer -= delta
		if busy_timer <= 0: arrived.emit(self)
		return
	if route.is_empty():
		if not job.is_empty() and job.get("moving",false):
			job.moving = false
			arrived.emit(self)
		elif job.is_empty():
			# Nothing to do: potter about the shop instead of standing still.
			play("idle")
			wander_wait -= delta
			if wander_wait <= 0:
				wander_wait = randf_range(2.0,5.0)
				go(WANDER.pick_random()+Vector3(randf_range(-0.4,0.4),0,randf_range(-0.4,0.4)))
		return
	var goal: Vector3 = route[0]
	var dir = goal-position
	dir.y = 0
	if dir.length() < 0.08:
		route.pop_front()
		return
	var direction = dir.normalized()
	var next = position+direction*minf(speed*delta,dir.length())
	var blocker: Node3D = null
	var nearest = INF
	for other in world.walkers():
		if other == self or not is_instance_valid(other): continue
		var gap = next.distance_to(other.position)
		if gap < nearest and gap < 0.48:
			blocker = other
			nearest = gap
	if blocker != null or not world.walkable(next):
		blocked_for += delta
		if blocked_for > 0.45:
			var side = Vector3(-direction.z,0,direction.x)
			for sign_value in [1.0,-1.0]:
				var candidate = (blocker.position if blocker != null else position)+side*sign_value*0.7+direction*0.45
				candidate.y = position.y
				if world.walkable(candidate) and world.clear_line(position,candidate):
					route.push_front(candidate)
					blocked_for = 0.0
					break
		play("idle")
		return
	blocked_for = 0.0
	position = next
	rotation.y = lerp_angle(rotation.y,atan2(direction.x,direction.z),1-exp(-delta*10))
	play("walk")
