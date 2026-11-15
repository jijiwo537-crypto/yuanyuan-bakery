shader_type spatial;
// Rhythmic gold for upgradable objects: the body warms to gold and a bright
// rim sweeps in time with a slow pulse.
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;
uniform float strength = 1.0;
void fragment(){
    float pulse = 0.5+0.5*sin(TIME*4.2);
    float rim = pow(1.0-max(dot(normalize(NORMAL),normalize(VIEW)),0.0),2.2);
    float sweep = smoothstep(0.9,1.0,sin(TIME*2.1+ (INV_VIEW_MATRIX*vec4(VERTEX,1.0)).y*3.0));
    ALBEDO = vec3(1.0,0.74,0.25)*(0.42*pulse + rim*1.6*(0.4+0.6*pulse) + sweep*0.5)*strength;
}
