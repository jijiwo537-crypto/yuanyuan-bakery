shader_type spatial;
// Mirror glaze in night-sky colours: deep navy into violet and rose, slow
// swirls, star sparkles and a crisp, wet reflection. Poured from the top:
// only what is above `cover` (object y) is glazed.
render_mode cull_back, specular_disabled;
uniform float cover = -9.0;
varying vec3 opos;
float hash(vec3 p) { p = fract(p * 0.3183099 + 0.1); p *= 17.0; return fract(p.x * p.y * p.z * (p.x + p.y + p.z)); }
float vnoise(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
void vertex() { opos = VERTEX; }
void fragment() {
	float drip = (vnoise(vec3(opos.x * 9.0, 0.0, opos.z * 9.0)) - 0.5) * 0.18;
	if (opos.y < cover + drip) discard;
	float sw = vnoise(opos * 3.0 + vec3(0.0, TIME * 0.05, 0.0)) * 0.6 + vnoise(opos * 7.0) * 0.4;
	vec3 navy = vec3(0.09, 0.1, 0.32), violet = vec3(0.42, 0.24, 0.72), rose = vec3(0.95, 0.5, 0.78);
	vec3 c = mix(navy, violet, smoothstep(0.35, 0.7, sw));
	c = mix(c, rose, smoothstep(0.68, 0.85, sw) * 0.7);
	float star = smoothstep(0.93, 0.97, vnoise(opos * 60.0)) + smoothstep(0.96, 0.99, vnoise(opos * 23.0 + 5.0));
	c += vec3(1.0, 0.95, 1.0) * star * (0.6 + 0.4 * sin(TIME * 3.0 + opos.x * 40.0));
	ALBEDO = c;
	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	EMISSION = c * 0.25 + vec3(0.6, 0.55, 0.9) * pow(1.0 - ndv, 3.0) * 0.5;
}
void light() {
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * (0.35 + 0.65 * ndl) * ATTENUATION;
	vec3 h = normalize(VIEW + LIGHT);
	float s = pow(max(dot(NORMAL, h), 0.0), 90.0);
	SPECULAR_LIGHT += LIGHT_COLOR / PI * (smoothstep(0.4, 0.55, s) * 1.6 + s) * ATTENUATION;
}
