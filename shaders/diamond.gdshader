shader_type spatial;
// A brilliant-cut gem. Each flat facet bends the view ray (refract) into a
// bright studio surround and also catches a reflection; the three colour
// channels refract at slightly different strengths, which splits white light
// into rainbow "fire" at the facet edges. A per-facet glint twinkles over time.
render_mode unshaded, cull_back, depth_draw_opaque;

uniform vec3 body_tint : source_color = vec3(1.0, 0.42, 0.66);
uniform float ior = 2.42;
uniform float dispersion = 0.14;
uniform float brilliance = 1.4;

varying vec3 local_n;
varying vec3 local_p;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// The surround seen through and off the stone: a dark floor, soft light,
// and a few hard softboxes that make the facets flash.
float env(vec3 d) {
	float sky = smoothstep(-0.25, 0.9, d.y);
	float v = mix(0.05, 0.55, sky);
	v += 3.0 * smoothstep(0.93, 0.985, dot(d, normalize(vec3(0.5, 0.8, 0.4))));
	v += 2.2 * smoothstep(0.95, 0.99, dot(d, normalize(vec3(-0.7, 0.5, 0.3))));
	v += 1.6 * smoothstep(0.96, 0.995, dot(d, normalize(vec3(0.1, 0.3, 1.0))));
	v += 1.2 * pow(max(0.0, sin(d.x * 9.0 + d.z * 7.0) * sin(d.y * 11.0)), 12.0);
	return v;
}

void vertex() {
	local_n = NORMAL;
	local_p = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	vec3 ray = -v;
	// World-ish directions: keep the sparkle pattern tied to the stone's turn.
	mat3 to_world = mat3(INV_VIEW_MATRIX);
	vec3 nw = normalize(to_world * n);
	vec3 rw = normalize(to_world * ray);
	vec3 refl = reflect(rw, nw);
	vec3 col;
	col.r = env(refract(rw, nw, 1.0 / (ior - dispersion)));
	col.g = env(refract(rw, nw, 1.0 / ior));
	col.b = env(refract(rw, nw, 1.0 / (ior + dispersion)));
	// Through the table you see the pavilion facets reflected back up: an
	// eight-pointed kaleidoscope that turns with the stone.
	float ang = atan(local_p.z, local_p.x);
	float rad = length(local_p.xz);
	float kal = abs(fract(ang * 8.0 / 6.2831853) - 0.5) * 2.0;
	vec3 inner_dir = normalize(rw + to_world * vec3(cos(ang * 8.0) * 0.6, 0.4 - rad * 2.0 + kal * 0.6, sin(ang * 8.0) * 0.6));
	float facet_up = smoothstep(0.9, 0.98, local_n.y);
	vec3 inner;
	// Soft version of the surround (no fine streaks: the icon is small).
	float sky_i = smoothstep(-0.2, 0.9, inner_dir.y);
	float soft = mix(0.15, 0.9, sky_i) + 1.4 * smoothstep(0.85, 0.98, dot(inner_dir, normalize(vec3(0.5, 0.8, 0.4))));
	inner = vec3(soft) * (0.55 + 0.6 * kal) * vec3(1.05, 0.95, 1.08);
	col = mix(col, max(col, inner), facet_up);
	// Total internal reflection returns zero vectors: fall back to the mirror.
	col = max(col, vec3(env(refl)) * 0.6);
	float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	// Deep pink in the dark facets, near-white where a softbox shines through,
	// and the split colours of the fire in between.
	float lum = dot(col, vec3(0.333));
	vec3 body = mix(body_tint * 0.55, mix(body_tint, vec3(1.0), 0.55), smoothstep(0.1, 0.9, lum));
	vec3 fire = (col - vec3(lum)) * 1.8;
	vec3 c = (body + fire) * brilliance;
	c += vec3(1.0, 0.97, 1.0) * smoothstep(1.1, 2.4, lum);
	c += vec3(env(refl)) * fres * 0.9;
	// A glint that wanders from facet to facet.
	float id = hash(floor(local_n * 7.0 + 3.0));
	float tw = pow(max(0.0, sin(TIME * 2.3 + id * 40.0)), 24.0);
	c += vec3(1.0, 0.95, 1.0) * tw * 1.6;
	ALBEDO = c;
}
