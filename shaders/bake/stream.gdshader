shader_type spatial;
// A pouring stream: glossy, with a bright core streak and a texture that
// runs downwards so it reads as moving liquid, not a stick.
render_mode unshaded, cull_back, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0);
uniform float speed = 2.4;
uniform float clarity = 0.4;
uniform float cut_top = 0.0;
uniform float cut_bottom = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 x) { vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x), mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), f.x), f.y); }

void fragment() {
	if (UV.x < cut_top || UV.x > cut_bottom) discard;
	float ndv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float flow = vnoise(vec2(UV.y * 6.0, UV.x * 18.0 - TIME * speed * 6.0));
	vec3 c = color.rgb * mix(0.78, 1.1, pow(ndv, 1.2) * clarity + (1.0 - clarity) * 0.8);
	c += (flow - 0.5) * 0.08;
	float streak = smoothstep(0.25, 0.32, NORMAL.x) * smoothstep(0.55, 0.42, NORMAL.x);
	c = mix(c, vec3(1.0), streak * 0.55);
	ALBEDO = c;
}
