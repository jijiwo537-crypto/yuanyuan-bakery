shader_type canvas_item;
// Dims the screen except for a rounded window over what the tutorial points
// at; the window's edge glows softly and breathes.
uniform vec4 hole = vec4(0.0, 0.0, 0.0, 0.0);   // x, y, w, h in this rect's pixels
uniform float radius = 24.0;
uniform float dim = 0.55;
uniform float glow = 1.0;
uniform vec2 size = vec2(1600.0, 900.0);

float rounded(vec2 p, vec2 c, vec2 half_size, float r) {
	vec2 q = abs(p - c) - half_size + vec2(r);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = UV * size;
	float d = hole.z > 0.0 ? rounded(p, hole.xy + hole.zw * 0.5, hole.zw * 0.5, radius) : 1e5;
	float shade = smoothstep(0.0, 6.0, d) * dim;
	float breathe = 0.6 + 0.4 * sin(TIME * 3.5);
	// The glow hugs the window's edge (and fades inward a little) so the lit
	// area is exactly the size of what it points at.
	float ring = exp(-abs(d + 1.5) * 0.35) * glow * breathe * (1.0 - smoothstep(0.0, 3.0, d));
	vec3 col = mix(vec3(0.13, 0.06, 0.03), vec3(1.0, 0.86, 0.55), clamp(ring, 0.0, 1.0));
	COLOR = vec4(col, max(shade, ring * 0.85));
}
