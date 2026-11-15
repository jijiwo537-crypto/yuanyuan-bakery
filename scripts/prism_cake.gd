extends RefCounted

static func build(world: BakeryWorld, root: Node3D) -> void:
	var glaze := ShaderMaterial.new()
	glaze.shader = preload("res://shaders/candy_enamel.gdshader")
	glaze.set_shader_parameter("moving",float(not world.reduced_motion))
	world.cylinder(root,Vector3(0,.045,0),.49,.07,"80536b",.52)
	world.ring(root,Vector3(0,.082,0),.49,"f0c674")
	world.cylinder(root,Vector3(0,.19,0),.43,.21,"dda96c",.445)
	for level in [.125,.22,.265]:
		world.ring(root,Vector3(0,level,0),.428,"fff0c8" if level!=.22 else "ad456c")
	var crown=world.ball(root,Vector3(0,.35,0),Vector3(.98,.45,.98),"e17293")
	crown.mesh.radial_segments=64
	crown.mesh.rings=32
	crown.material_override=glaze
	for i in 14:
		var a=TAU*i/14.
		var r=Vector3(cos(a),0,sin(a))
		var cream=world.ball(root,r*.405+Vector3(0,.248,0),Vector3(.13,.14,.13),"fce5ce")
		cream.rotation.z=sin(a)*.17
		world.ball(root,r*.419+Vector3(0,.283,0),Vector3.ONE*.045,"ecc170")
	var top=world.ball(root,Vector3(0,.67,0),Vector3(.63,.55,.63),"e17293")
	top.mesh.radial_segments=64
	top.mesh.rings=32
	top.material_override=glaze
	world.ring(root,Vector3(0,.493,0),.235,"e8b36b")
	# Spun sugar arcs and a hovering, octahedral sugar crystal.
	for i in 2:
		var arc=world.ring(root,Vector3(0,.825,0),.20+i*.037,"f8cd76")
		arc.mesh.inner_radius=arc.mesh.outer_radius-.012
		arc.rotation_degrees=Vector3(66,0,32.+i*66.)
		arc.set_meta("spin",true)
	var upper=world.cylinder(root,Vector3(0,1.02,0),.083,.145,"f5d784",0)
	upper.mesh.radial_segments=5
	var lower=world.cylinder(root,Vector3(0,.906,0),0,.083,"ffaca0",.083)
	lower.mesh.radial_segments=5
