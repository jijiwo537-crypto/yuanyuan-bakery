shader_type spatial;
// Gold outline shell (inverted hull) that pulses with the glow.
render_mode unshaded, cull_front, depth_draw_opaque, shadows_disabled;
uniform float width = 0.018;
uniform float strength = 1.0;
void vertex(){ VERTEX += NORMAL*width*(0.6+0.4*sin(TIME*4.2)); }
void fragment(){
    float pulse = 0.5+0.5*sin(TIME*4.2);
    ALBEDO = mix(vec3(0.95,0.6,0.15), vec3(1.0,0.92,0.55), pulse);
    if (strength < 0.01) discard;
}
