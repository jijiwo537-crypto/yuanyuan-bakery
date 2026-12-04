extends RefCounted

static func install(camera: Camera3D, sunlight: bool, width: float) -> ShaderMaterial:
	var screen := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2,2)
	screen.mesh = quad
	screen.position.z = -1
	screen.extra_cull_margin = 32.0
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/window_atmosphere.gdshader")
	material.set_shader_parameter("sunlight_enabled",sunlight)
	material.set_shader_parameter("stroke_pixels",width)
	material.set_meta("stroke_base",width)
	material.set_shader_parameter("manual_bilinear",OS.has_feature("web"))
	material.render_priority = 116
	screen.material_override = material
	camera.add_child(screen)
	return material
