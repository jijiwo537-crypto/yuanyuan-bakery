shader_type spatial;
// Polished gold: every facet mirrors a bright studio surround, mapped onto a
// gold ramp (deep amber in the shadows, warm gold, pale champagne highlights).
// Solid and opaque, no rainbow. `dim` gives the unearned brushed-silver look.
render_mode unshaded, cull_back;

uniform float dim = 0.0;

float env(vec3 d) {
	float v = mix(0.1, 0.55, smoothstep(-0.3, 0.9, d.y));
	v += 1.6 * smoothstep(0.86, 0.98, dot(d, normalize(vec3(0.45, 0.8, 0.5))));
	v += 0.9 * smoothstep(0.9, 0.99, dot(d, normalize(vec3(-0.7, 0.4, 0.4))));
	v += 0.5 * smoothstep(0.75, 0.95, dot(d, normalize(vec3(0.0, -0.2, 1.0))));
	return v;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	mat3 to_world = mat3(INV_VIEW_MATRIX);
	vec3 r = reflect(normalize(to_world * -v), normalize(to_world * n));
	float e = clamp(env(r), 0.0, 2.2);
	float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 2.5);
	vec3 deep = vec3(0.55, 0.30, 0.04);
	vec3 gold = vec3(1.0, 0.74, 0.18);
	vec3 pale = vec3(1.0, 0.95, 0.72);
	vec3 c = mix(deep, gold, smoothstep(0.1, 0.7, e));
	c = mix(c, pale, smoothstep(0.9, 1.8, e));
	c += vec3(1.0, 0.9, 0.6) * fres * 0.25;
	vec3 silver = mix(vec3(0.62, 0.6, 0.66), vec3(0.97, 0.96, 0.99), smoothstep(0.1, 1.4, e));
	ALBEDO = mix(c, silver * 0.92, dim);
}
