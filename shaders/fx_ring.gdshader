shader_type spatial;
// Destination marker on the floor: a crisp white ring that blooms outwards,
// a softer echo ring, and a slow breathing halo while the walk continues.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float age = 0.0;
uniform float alive = 1.0;
void fragment(){
    vec2 p = UV*2.0-1.0;
    float r = length(p);
    float burst = clamp(age/0.45,0.0,1.0);
    float e = 1.0-pow(1.0-burst,3.0);
    float ring1 = smoothstep(0.06,0.0,abs(r-(0.25+0.6*e)))*(1.0-burst*0.7);
    float ring2 = smoothstep(0.035,0.0,abs(r-(0.15+0.75*clamp((age-0.12)/0.5,0.0,1.0))))*(1.0-clamp((age-0.12)/0.5,0.0,1.0));
    float breathe = 0.5+0.5*sin(age*5.0);
    float hold = smoothstep(0.05,0.0,abs(r-0.42-0.04*breathe))*0.85*smoothstep(0.2,0.5,age);
    float dot_ = smoothstep(0.12,0.04,r)*0.7*smoothstep(0.1,0.4,age);
    float glow = smoothstep(0.7,0.0,r)*0.12;
    float a = max(max(ring1,ring2),max(hold,dot_))+glow;
    ALBEDO = vec3(1.0,0.99,0.95);
    ALPHA = clamp(a,0.0,1.0)*alive;
}
