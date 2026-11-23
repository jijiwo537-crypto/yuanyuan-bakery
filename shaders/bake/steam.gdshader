shader_type spatial;
// Soft rising steam on a camera-facing card.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float amount = 1.0;
uniform vec4 color : source_color = vec4(1.0);
uniform float seed = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 x) { vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x), mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), f.x), f.y); }

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = UV;
	float t = TIME * 0.35 + seed;
	float x = p.x - 0.5 + (vnoise(vec2(p.y * 3.0 - t * 2.0, seed)) - 0.5) * 0.5 * p.y;
	float body = smoothstep(0.32, 0.0, abs(x)) * smoothstep(0.0, 0.25, 1.0 - p.y) * smoothstep(0.0, 0.2, p.y);
	float n = vnoise(vec2(x * 6.0, p.y * 4.0 + t * 3.0));
	float a = body * smoothstep(0.35, 0.8, n) * amount * 0.45;
	ALBEDO = color.rgb * a;
}
