class_name LightShafts
extends Node3D
## Real geometric sunbeams. Each window opening on the sunny wall is swept
## along the sun's actual direction until it meets the floor, so the beams
## always agree with the DirectionalLight's shadows on the floor.

## Window openings on the west wall (x, centre z, centre y, half width, half height).
const WINDOWS = [[-7.08,-4.0,2.05,1.14,1.02],[-7.08,-1.1,2.05,1.14,1.02]]
const FLOOR = 0.13
var mesh: ArrayMesh
var inst: MeshInstance3D
var mat: ShaderMaterial
var last_dir = Vector3.ZERO

func _ready() -> void:
	mesh = ArrayMesh.new()
	inst = MeshInstance3D.new()
	inst.mesh = mesh
	mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/light_shaft.gdshader")
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.extra_cull_margin = 16.0
	add_child(inst)

## dir: direction the light travels (from the sun into the room).
func update_beams(dir: Vector3, color: Color, strength: float) -> void:
	mat.set_shader_parameter("tint",Vector3(color.r,color.g,color.b))
	mat.set_shader_parameter("strength",strength)
	inst.visible = strength > 0.01 and dir.x > 0.05 and dir.y < -0.03
	if not inst.visible or dir.distance_to(last_dir) < 0.002: return
	last_dir = dir
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for w in WINDOWS:
		var x = w[0]; var cz = w[1]; var cy = w[2]; var hz = w[3]; var hy = w[4]
		var corners = [Vector3(x,cy-hy,cz-hz),Vector3(x,cy-hy,cz+hz),Vector3(x,cy+hy,cz+hz),Vector3(x,cy+hy,cz-hz)]
		var ends = []
		for c in corners:
			var t = (c.y-FLOOR)/maxf(0.001,-dir.y)
			ends.append(c+dir*t)
		# Four sides of the beam volume plus its floor footprint.
		for i in range(4):
			var j = (i+1)%4
			var a = corners[i]; var b = corners[j]; var b2 = ends[j]; var a2 = ends[i]
			for v in [[a,0.0,0.0],[b,1.0,0.0],[b2,1.0,1.0],[a,0.0,0.0],[b2,1.0,1.0],[a2,0.0,1.0]]:
				st.set_uv(Vector2(v[1],v[2]))
				st.add_vertex(v[0])
		for v in [[ends[0],0.0],[ends[1],1.0],[ends[2],1.0],[ends[0],0.0],[ends[2],1.0],[ends[3],0.0]]:
			st.set_uv(Vector2(v[1],0.9))
			st.add_vertex(v[0])
	st.generate_normals()
	mesh.clear_surfaces()
	st.commit(mesh)
