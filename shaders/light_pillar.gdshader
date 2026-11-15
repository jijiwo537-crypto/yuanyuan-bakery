shader_type spatial;
// Upgrade light: a column that rises from the object and fades at the top.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0,0.85,0.45,1.0);
uniform float life = 1.0;
void fragment(){
    float v = UV.y;
    float streak = 0.6+0.4*sin(UV.x*40.0+TIME*8.0);
    float a = (1.0-v)*smoothstep(0.0,0.1,v)*streak*life;
    ALBEDO = tint.rgb*a*1.6;
}
