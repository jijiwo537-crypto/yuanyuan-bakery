shader_type spatial;
// Individual grass blades. Each bends from the root with layered wind gusts;
// snow frosts the tips. Colour comes from the painted ground under it.
// Drawn in the transparent pass (alpha 1, depth written) so the ink outline
// pass, which reads the opaque depth, leaves the grass soft and unlined.
render_mode cull_disabled, shadows_disabled, ambient_light_disabled, depth_draw_always, blend_mix;
uniform float wind_strength = 1.0;
uniform float snow = 0.0;
uniform float wetness = 0.0;
uniform vec3 tint = vec3(1.0);
varying vec3 base_col;
varying float h;
void vertex(){
    h = UV.y;
    base_col = COLOR.rgb;
    vec3 world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    float gust = sin(TIME*1.3 + world.x*0.35 + world.z*0.21)*0.5 + sin(TIME*2.9 + world.x*1.7 - world.z*1.1)*0.25 + sin(TIME*0.7 + world.z*0.5)*0.35;
    float bend = h*h*wind_strength*(0.16 + 0.1*gust);
    vec3 dir = normalize(vec3(1.0,0.0,0.35));
    float sc = max(length(MODEL_MATRIX[0].xyz),0.001);
    // Uniformly scaled instances: the transpose maps world directions to local.
    vec3 local_dir = (vec4(dir,0.0)*MODEL_MATRIX).xyz/(sc*sc);
    VERTEX += local_dir*bend;
    VERTEX.y -= bend*bend*0.6;
}
void fragment(){
    // Shadow gathers at the roots so the blades read as a dense, soft mass.
    vec3 root = base_col*vec3(0.32,0.4,0.3);
    vec3 tip = mix(base_col*1.25+vec3(0.06,0.08,0.0), vec3(0.95,0.97,1.0), snow*smoothstep(0.45,0.9,h));
    vec3 c = mix(root, tip, smoothstep(0.0,1.0,h));
    c *= tint*(1.0 - wetness*0.18);
    ALBEDO = c;
    ROUGHNESS = mix(0.9,0.35,wetness);
    SPECULAR = 0.1 + wetness*0.4;
    BACKLIGHT = vec3(0.25,0.3,0.1)*h;
    ALPHA = 1.0;
}
