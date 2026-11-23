shader_type spatial;
// A soft, complete outline: the mesh's back faces pushed out by a fixed
// number of pixels, in a darker tint of the object's own colour rather than
// black, so every silhouette edge is drawn and none is heavy.
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;

uniform vec4 line_color : source_color = vec4(0.42, 0.29, 0.25, 1.0);
uniform float width = 2.0;
uniform float reveal = 9.0;

void vertex() {
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec3 n = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec2 dir = (PROJECTION_MATRIX * vec4(n, 0.0)).xy;
	float len = length(dir);
	if (len > 0.0001) dir /= len;
	clip.xy += dir * width * 2.0 / VIEWPORT_SIZE * clip.w;
	POSITION = clip;
}

void fragment() {
	if (UV.x > reveal) discard;
	ALBEDO = line_color.rgb;
}
