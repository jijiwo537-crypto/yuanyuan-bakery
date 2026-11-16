shader_type spatial;
// Candy toon shading for the capsule machine: two-tone light, a crisp glint,
// optional metallic banding for gold trim, and an emissive glow for bulbs and
// charged capsules (picked up by the viewport's glow pass).
render_mode unshaded, cull_back;
uniform vec4 pigment : source_color = vec4(1.0);
uniform vec3 key_dir = vec3(-0.45,0.75,0.55);
uniform float gold = 0.0;
uniform float glow = 0.0;
uniform vec4 glow_color : source_color = vec4(1.0,0.9,0.6,1.0);
uniform float gloss = 1.0;
void fragment(){
    vec3 n = normalize(NORMAL);
    vec3 v = normalize(VIEW);
    vec3 l = normalize((VIEW_MATRIX*vec4(key_dir,0.0)).xyz);
    float d = dot(n,l);
    vec3 base = pigment.rgb;
    vec3 c = mix(base*vec3(0.74,0.66,0.72), base, smoothstep(-0.10,0.05,d));
    c = mix(c, min(base*1.2+0.07, vec3(1.0)), smoothstep(0.60,0.70,d)*0.55);
    // Metal: bright and dark bands that follow the view, like polished brass.
    float band = dot(reflect(-v,n), vec3(0.0,1.0,0.0));
    vec3 metal = mix(base*0.62, min(base*1.45+0.12,vec3(1.0)), smoothstep(-0.05,0.25,band));
    metal = mix(metal, vec3(1.0,0.98,0.9), smoothstep(0.55,0.62,band)*0.8);
    c = mix(c, metal, gold);
    float glint = smoothstep(0.955,0.985,dot(reflect(-l,n),v))*gloss;
    float rim = pow(1.0-max(dot(n,v),0.0),3.0);
    ALBEDO = c + glint*0.8 + rim*0.14*base + glow*glow_color.rgb*0.9;
}
