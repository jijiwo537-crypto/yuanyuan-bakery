shader_type spatial;
// A soft drift of flour or powdered sugar lying on a surface.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform float amount = 0.9;
uniform float seed = 0.0;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 x) { vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x), mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), f.x), f.y); }
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float n = vnoise(p * 5.0 + seed) * 0.55 + vnoise(p * 17.0 + seed * 2.0) * 0.3 + vnoise(p * 60.0) * 0.15;
	float a = smoothstep(0.95, 0.35, r + (n - 0.5) * 0.6) * smoothstep(0.35, 0.7, n) * amount;
	ALBEDO = color.rgb;
	ALPHA = a * 0.85;
}
