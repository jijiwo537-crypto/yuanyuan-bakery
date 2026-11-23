shader_type spatial;
// A drink seen through its glass: light passes through it, so the middle of
// the column glows and the sides deepen; colour can grade top to bottom,
// carry a second layer with a marbled boundary (milk over strawberry, matcha
// over milk), and fizz with rising sparkles. Clipped at `level` (object y).
render_mode unshaded, cull_back, shadows_disabled;

uniform vec4 top_color : source_color = vec4(0.8, 0.45, 0.2, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.6, 0.3, 0.15, 1.0);
uniform float y0 = 0.0;
uniform float y1 = 1.0;
uniform float level = 9.0;
uniform float floor_level = -9.0;
uniform vec4 layer_color : source_color = vec4(1.0);
uniform float layer_y = -9.0;
uniform float layer_above = 1.0;
uniform float layer_soft = 0.03;
uniform float marble = 0.0;
uniform float clarity = 0.7;
uniform float fizz = 0.0;
uniform float cloud = 0.0;

varying vec3 opos;

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vnoise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}

void vertex() { opos = VERTEX; }

void fragment() {
	if (opos.y > level || opos.y < floor_level) discard;
	float h = clamp((opos.y - y0) / max(0.001, y1 - y0), 0.0, 1.0);
	vec3 c = mix(bottom_color.rgb, top_color.rgb, h);
	if (layer_y > -8.0) {
		float wob = (vnoise(vec3(opos.x * 9.0, opos.y * 5.0 - TIME * 0.25, opos.z * 9.0 + TIME * 0.1)) - 0.5) * marble;
		float k = smoothstep(layer_y - layer_soft, layer_y + layer_soft, opos.y + wob);
		c = mix(c, layer_color.rgb, layer_above > 0.5 ? k : 1.0 - k);
	}
	float ndv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	// Light through the column: bright core, deeper edges; milky drinks less so.
	c *= mix(1.0, mix(0.62, 1.16, pow(ndv, 1.4)), clarity);
	if (cloud > 0.0) c = mix(c, c + 0.12, cloud * vnoise(opos * 6.0 + vec3(0.0, -TIME * 0.2, 0.0)));
	if (fizz > 0.0) {
		vec3 q = vec3(opos.x * 26.0, opos.y * 26.0 - TIME * 3.2, opos.z * 26.0);
		float b = smoothstep(0.82, 0.9, vnoise(q)) * fizz;
		c = mix(c, vec3(1.0), b * 0.7);
	}
	// A soft vertical sheen where the glass wall bends the light.
	float sheen = smoothstep(0.15, 0.3, NORMAL.x) * smoothstep(0.55, 0.38, NORMAL.x);
	ALBEDO = c + sheen * 0.08 * clarity;
}
