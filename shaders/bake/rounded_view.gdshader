shader_type canvas_item;
// The 3D window sits in the card with soft rounded corners and a fine
// inner edge, like a photo slipped into the recipe card.
uniform vec2 size = vec2(600.0, 400.0);
uniform float radius = 22.0;

void fragment() {
	vec2 p = UV * size;
	vec2 q = abs(p - size * 0.5) - (size * 0.5 - vec2(radius));
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - radius;
	vec4 c = texture(TEXTURE, UV);
	float a = 1.0 - smoothstep(-1.0, 0.5, d);
	float edge = smoothstep(-3.0, -1.0, d) * (1.0 - smoothstep(-1.0, 0.0, d));
	c.rgb = mix(c.rgb, c.rgb * 0.82, edge * 0.6);
	COLOR = vec4(c.rgb, c.a * a);
}
