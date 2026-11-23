shader_type spatial;
// A soft contact shadow pooled under a glass or plate.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float strength = 0.28;
void fragment() {
	float r = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.32, 0.22, 0.2);
	ALPHA = strength * (1.0 - smoothstep(0.35, 1.0, r));
}
