shader_type spatial;
// Clear glass: nearly invisible face-on, brighter and denser towards its
// edges (Fresnel), with two soft studio-window reflections that stay put as
// the glass moves, the way product photography lights a glass.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.92, 0.97, 1.0, 1.0);
uniform float body = 0.05;
uniform float edge = 0.6;
uniform float reflections = 1.0;
uniform float frost = 0.0;
uniform float level = 99.0;
varying vec3 opos;
void vertex() { opos = VERTEX; }

void fragment() {
	if (opos.y > level) discard;
	vec3 n = normalize(NORMAL);
	float ndv = abs(dot(n, VIEW));
	float fres = pow(1.0 - ndv, 2.6);
	float right = smoothstep(0.22, 0.3, n.x) * smoothstep(0.5, 0.4, n.x);
	float left = smoothstep(-0.78, -0.7, n.x) * smoothstep(-0.56, -0.64, n.x);
	float band = smoothstep(-0.75, -0.2, n.y);
	float glint = (right * 0.95 + left * 0.5) * band * reflections;
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(fres * 0.6 + glint, 0.0, 1.0));
	ALPHA = clamp(body + frost * 0.35 + fres * edge + glint * 0.85, 0.0, 1.0);
}
