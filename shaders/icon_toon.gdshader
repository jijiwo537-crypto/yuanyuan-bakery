shader_type spatial;
// Bright two-tone candy shading for HUD icons, independent of scene lighting.
render_mode unshaded, cull_back;
uniform vec4 pigment : source_color = vec4(1.0);
uniform vec3 key_dir = vec3(-0.45,0.75,0.55);
void fragment(){
    vec3 n = normalize(NORMAL);
    vec3 l = normalize((VIEW_MATRIX*vec4(key_dir,0.0)).xyz);
    float d = dot(n,l);
    vec3 base = pigment.rgb;
    vec3 c = mix(base*vec3(0.78,0.70,0.74), base, smoothstep(-0.08,0.04,d));
    c = mix(c, min(base*1.18+0.06, vec3(1.0)), smoothstep(0.62,0.70,d)*0.55);
    float glint = smoothstep(0.965,0.985,dot(reflect(-l,n),normalize(VIEW)));
    float rim = pow(1.0-max(dot(n,normalize(VIEW)),0.0),3.0);
    ALBEDO = c + glint*0.75 + rim*0.12*base;
}
