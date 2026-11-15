class_name BakeryFX
extends Control

var particles: Array = []
var reduced_motion = false

func burst(pos: Vector2, color: Color, count: int = 24) -> void:
	if reduced_motion: count = 5
	for i in range(count):
		var a = randf()*TAU
		particles.append({"pos":pos,"vel":Vector2(cos(a),sin(a))*randf_range(100,390),"life":1.2,"color":color,"size":randf_range(3,8),"angle":randf()*TAU})

func _process(delta: float) -> void:
	for p in particles:
		p.pos += p.vel*delta
		p.vel.y += 260*delta
		p.life -= delta
		p.angle += delta*2
	particles = particles.filter(func(p): return p.life > 0)
	queue_redraw()

func _draw() -> void:
	for p in particles:
		var c: Color = p.color
		c.a = minf(p.life*2,1)
		draw_set_transform(p.pos,p.angle,Vector2.ONE)
		draw_rect(Rect2(-p.size/2,-p.size/2,p.size,p.size*1.6),c)
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
