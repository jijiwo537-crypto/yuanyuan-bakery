shader_type spatial;
// Food and kitchen props for the making scenes: soft painterly light (a
// gentle two-step ramp with coloured shade), a crisp highlight for anything
// glossy, a warm rim, optional crumb/grain texture, and browning that runs
// raw → ideal golden → burnt, darkest on the faces turned to the heat.
render_mode cull_back, diffuse_lambert, specular_disabled;

uniform vec4 base_color : source_color = vec4(1.0);
uniform vec4 shade_color : source_color = vec4(0.66, 0.55, 0.62, 1.0);
uniform float wrap : hint_range(0.0, 1.0) = 0.2;
uniform float gloss : hint_range(0.0, 3.0) = 0.2;
uniform float shine = 28.0;
uniform float rim : hint_range(0.0, 1.0) = 0.25;
uniform float glow : hint_range(0.0, 2.0) = 0.0;
uniform float translucency : hint_range(0.0, 1.0) = 0.0;
uniform float grain : hint_range(0.0, 1.0) = 0.0;
uniform float grain_scale = 22.0;
uniform vec4 grain_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float brown = 0.0;
uniform vec4 gold_color : source_color = vec4(0.86, 0.56, 0.24, 1.0);
uniform vec4 burnt_color : source_color = vec4(0.18, 0.09, 0.05, 1.0);
uniform float brown_top : hint_range(0.0, 1.0) = 0.6;
// Where the heat comes from (up for an oven's top element, down for a pan).
uniform vec3 heat_dir = vec3(0.0, 1.0, 0.0);
// Brown by the object's own faces (a pancake keeps its browned side when flipped).
uniform bool heat_object = false;
// 1 = brown both faces but keep a pale band round the middle (a fried donut).
uniform float brown_band : hint_range(0.0, 1.0) = 0.0;
// Fine dusting (powdered sugar, matcha) settled on upward faces.
uniform float dust = 0.0;
uniform vec4 dust_color : source_color = vec4(1.0);
uniform float reveal = 9.0;
uniform float alpha_cut = 0.0;

varying vec3 opos;
varying vec3 wnormal;
varying vec3 onormal;

float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vnoise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}

void vertex() {
	opos = VERTEX;
	wnormal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	onormal = NORMAL;
}

void fragment() {
	if (UV.x > reveal) discard;
	vec3 c = base_color.rgb;
	float n = vnoise(opos * grain_scale) * 0.62 + vnoise(opos * grain_scale * 2.9) * 0.38;
	if (grain > 0.0) c = mix(c, grain_color.rgb, clamp(grain * (n - 0.35) * 1.6, 0.0, 1.0));
	if (brown > 0.001) {
		vec3 hn = heat_object ? normalize(onormal) : normalize(wnormal);
		float up = clamp(dot(hn, normalize(heat_dir)) * 0.5 + 0.5, 0.0, 1.0);
		float exposure = mix(1.0, 0.12 + 1.25 * smoothstep(0.3, 0.95, up), brown_top) * (0.82 + 0.36 * n);
		exposure *= mix(1.0, smoothstep(0.18, 0.55, abs(normalize(wnormal).y)) * 1.25, brown_band);
		float b1 = clamp(brown * exposure, 0.0, 1.0);
		float b2 = clamp((brown - 1.0) * exposure * 1.15, 0.0, 1.0);
		c = mix(c, gold_color.rgb, smoothstep(0.0, 1.0, b1));
		c = mix(c, burnt_color.rgb, smoothstep(0.0, 1.0, b2));
	}
	if (dust > 0.0) {
		float up2 = smoothstep(0.2, 0.75, normalize(wnormal).y);
		float speck = smoothstep(0.45, 0.75, vnoise(opos * 90.0) * 0.6 + vnoise(opos * 31.0) * 0.4);
		c = mix(c, dust_color.rgb, clamp(dust * up2 * (0.55 + 0.6 * speck), 0.0, 1.0));
	}
	ALBEDO = c;
	float ndv = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	EMISSION = c * (rim * pow(1.0 - ndv, 2.6) * 0.9 + glow + translucency * 0.35 * (0.6 + 0.4 * ndv));
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float w = (ndl + wrap) / (1.0 + wrap);
	float lit = smoothstep(0.02, 0.42, w) * 0.72 + smoothstep(0.5, 0.92, w) * 0.28;
	lit *= ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * mix(shade_color.rgb * 0.62, vec3(1.0), lit);
	vec3 h = normalize(VIEW + LIGHT);
	float s = pow(max(dot(NORMAL, h), 0.0), shine);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * gloss * (smoothstep(0.42, 0.62, s) * 0.85 + s * 0.35) * ATTENUATION;
}
