shader_type spatial;
// Little warm bulbs that brighten with the evening and twinkle out of step.
render_mode unshaded, shadows_disabled;
uniform float level = 0.0;
varying float seed;
void vertex(){ seed = INSTANCE_CUSTOM.x; }
void fragment(){
    float tw = 0.78 + 0.22*sin(TIME*(1.3+seed*2.1) + seed*40.0);
    vec3 warm = mix(vec3(1.0,0.72,0.38), vec3(1.0,0.86,0.6), seed);
    vec3 off = vec3(0.55,0.5,0.42);
    ALBEDO = mix(off, warm*(1.0+3.2*tw), level);
}
