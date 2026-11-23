shader_type spatial;
// The surface of a drink: lighter than the body, a soft reflected highlight,
// slow ripples, a bright meniscus ring where it meets the glass. Optional
// crema, foam, fizz and latte art (a bloom that is pulled into a heart).
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec4 color : source_color = vec4(0.85, 0.5, 0.25, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0);
uniform float ripple = 0.4;
uniform float meniscus = 0.6;
uniform float highlight = 0.6;
uniform float crema = 0.0;
uniform vec4 crema_color : source_color = vec4(0.72, 0.47, 0.26, 1.0);
uniform float foam = 0.0;
uniform float fizz = 0.0;
uniform float art = 0.0;
uniform float heart = 0.0;
uniform float tulip = 0.0;
uniform vec4 milk_color : source_color = vec4(1.0, 0.98, 0.94, 1.0);
uniform float swirl = 0.0;
uniform float swirl_speed = 3.0;
uniform vec4 swirl_color : source_color = vec4(1.0);
uniform vec4 mix_color : source_color = vec4(0.0);
uniform float mix_amount = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 x) { vec2 i = floor(x); vec2 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1,0)), f.x), mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), f.x), f.y); }

float heart_sdf(vec2 p) {
	p.x = abs(p.x);
	if (p.y + p.x > 1.0) return sqrt(dot(p - vec2(0.25, 0.75), p - vec2(0.25, 0.75))) - sqrt(2.0) / 4.0;
	return sqrt(min(dot(p - vec2(0.0, 1.0), p - vec2(0.0, 1.0)), dot(p - 0.5 * max(p.x + p.y, 0.0), p - 0.5 * max(p.x + p.y, 0.0)))) * sign(p.x - p.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	vec3 c = color.rgb;
	float n = vnoise(p * 7.0 + vec2(TIME * 0.15, -TIME * 0.1)) * 0.6 + vnoise(p * 19.0 - vec2(TIME * 0.2, 0.0)) * 0.4;
	c *= 1.0 + (n - 0.5) * 0.12 * ripple;
	if (mix_amount > 0.0) {
		// A second colour stirred in: streaks first, then evenly blended.
		float a2 = atan(p.y, p.x);
		float streak = 0.5 + 0.5 * sin(a2 * 3.0 + r * 9.0 - TIME * swirl_speed);
		c = mix(c, mix_color.rgb, clamp(mix_amount * (0.55 + 0.9 * streak * (1.0 - mix_amount)), 0.0, 1.0));
	}
	if (swirl > 0.0) {
		// A turning whirlpool: spiral lines that wind towards the centre.
		float a = atan(p.y, p.x);
		float sp = sin(a * 2.0 + log(max(r, 0.02)) * 7.0 + TIME * swirl_speed);
		c = mix(c, swirl_color.rgb, smoothstep(0.75, 0.98, sp) * swirl * smoothstep(0.05, 0.3, r) * (1.0 - smoothstep(0.85, 1.0, r)));
	}
	if (crema > 0.0) {
		float speck = smoothstep(0.62, 0.8, vnoise(p * 34.0)) * 0.35 + smoothstep(0.7, 0.9, vnoise(p * 70.0)) * 0.25;
		vec3 cr = mix(crema_color.rgb, crema_color.rgb * 0.7, speck);
		cr = mix(cr, crema_color.rgb * 1.2, smoothstep(0.55, 1.0, r) * 0.6);
		c = mix(c, cr, crema);
	}
	if (art > 0.0 && tulip > 0.5) {
		// A tulip: three nested hearts pushed into each other from the
		// near side, each fringed with a fine line of crema, then the pour
		// pulled up through the middle.
		float m = 0.0;
		float rings = 0.0;
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float grow = smoothstep(fi * 0.26, fi * 0.26 + 0.3, art);
			vec2 c0 = vec2(0.0, 0.34 - fi * 0.3);
			float sz = (0.46 - fi * 0.08) * grow;
			if (sz < 0.01) continue;
			vec2 qq = (p - c0) / sz;
			float d0 = heart_sdf(vec2(qq.x * 0.9, -qq.y + 0.55) * 0.7) / 0.7;
			m = max(m, 1.0 - smoothstep(-0.03, 0.03, d0));
			rings = max(rings, (1.0 - smoothstep(0.0, 0.06, abs(d0 + 0.1))) * grow * step(0.5, fi + 0.6));
		}
		float pull = smoothstep(0.88, 1.0, heart);
		float line = (1.0 - smoothstep(0.012, 0.03, abs(p.x))) * step(-0.62, p.y) * step(p.y, 0.62) * pull;
		vec3 milk = milk_color.rgb * (0.98 - 0.04 * smoothstep(0.0, 0.8, length(p)));
		c = mix(c, milk, m);
		c = mix(c, crema_color.rgb * 0.95, rings * 0.75 * m);
		c = mix(c, crema_color.rgb, line * 0.8);
	} else if (art > 0.0) {
		// White microfoam blooms from the centre; as `heart` rises the bloom
		// is pushed forward and pulled through into a heart with a tail.
		vec2 q = p / max(0.05, art * 0.56);
		vec2 hq = vec2(q.x * 1.05, -(q.y - 0.55) * 1.05);
		float circle = length(q * vec2(1.0, 1.08)) - 1.0;
		float hs = heart_sdf(hq * 0.62 + vec2(0.0, 0.08)) / 0.62;
		float d = mix(circle, hs, smoothstep(0.0, 1.0, heart));
		float tail = abs(q.x) - 0.035 * (1.0 + q.y);
		tail = max(tail, -q.y - 1.25);
		tail = max(tail, q.y - 0.4);
		if (heart > 0.85) d = min(d, mix(1.0, tail, (heart - 0.85) / 0.15));
		float m = 1.0 - smoothstep(-0.03, 0.03, d);
		float rim = smoothstep(0.0, 0.14, -d) * 0.1;
		vec3 milk = milk_color.rgb * (0.97 + rim) - vec3(0.02, 0.03, 0.05) * smoothstep(-0.25, 0.0, d);
		// Fine waves of crema left inside the heart as the milk was pushed in.
		float waves = (1.0 - smoothstep(0.0, 0.03, abs(d + 0.2))) * 0.5 + (1.0 - smoothstep(0.0, 0.025, abs(d + 0.38))) * 0.35;
		waves *= smoothstep(0.3, 0.9, heart) * step(q.y, 0.45);
		milk = mix(milk, crema_color.rgb * 1.12, waves * 0.55);
		c = mix(c, milk, m);
	}
	if (foam > 0.0) {
		float bub = smoothstep(0.55, 0.85, vnoise(p * 40.0)) * 0.22 + smoothstep(0.65, 0.9, vnoise(p * 15.0 + 3.0)) * 0.15;
		c = mix(c, edge_color.rgb * (1.0 - bub * 0.4), foam);
	}
	if (fizz > 0.0) {
		float pop = smoothstep(0.86, 0.96, vnoise(p * 30.0 + vec2(0.0, TIME * 2.0)));
		c = mix(c, vec3(1.0), pop * fizz * 0.8);
	}
	float hl = smoothstep(0.32, 0.0, length(p - vec2(-0.32, -0.28)) - 0.1) * highlight;
	c = mix(c, vec3(1.0), hl * 0.35);
	c = mix(c, edge_color.rgb, smoothstep(0.82, 0.98, r) * meniscus);
	ALBEDO = c;
	if (r > 1.0) discard;
}
