shader_type spatial;
// A warm pool of lamplight on the ground (no real light needed).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(1.0,0.72,0.4);
uniform float level = 0.0;
void fragment(){
    float r = length(UV*2.0-1.0);
    float a = pow(clamp(1.0-r,0.0,1.0),1.8);
    ALBEDO = tint*a*0.55*level;
}
