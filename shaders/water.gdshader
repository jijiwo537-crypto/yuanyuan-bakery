shader_type spatial;
// Stream water: two layers of ripples flowing downstream, a deeper channel in
// the middle, shallow sandy edges with foam where water meets the stones,
// sky reflection by Fresnel and bright sun glints.
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;
uniform vec3 deep : source_color = vec3(0.1,0.34,0.42);
uniform vec3 shallow : source_color = vec3(0.45,0.72,0.66);
uniform vec3 sky : source_color = vec3(0.75,0.88,0.95);
uniform float night = 0.0;
uniform float speed = 0.55;
float hash(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p){
    vec2 i = floor(p), f = fract(p);
    vec2 u = f*f*(3.0-2.0*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x),u.y);
}
float waves(vec2 uv){
    // uv.x across (0..1), uv.y along the stream in metres.
    vec2 a = vec2(uv.x*3.0, uv.y*1.4 - TIME*speed);
    vec2 b = vec2(uv.x*5.0+1.7, uv.y*2.3 - TIME*speed*1.6);
    return noise(a*2.0)*0.6 + noise(b*3.0)*0.4;
}
void fragment(){
    float across = abs(UV.x-0.5)*2.0;
    float h = waves(UV);
    float hx = waves(UV+vec2(0.02,0.0)) - h;
    float hy = waves(UV+vec2(0.0,0.06)) - h;
    vec3 n = normalize(vec3(-hx*4.0, 1.0, -hy*2.0));
    NORMAL = normalize((VIEW_MATRIX*vec4(n,0.0)).xyz);
    float depth = 1.0-smoothstep(0.0,0.95,across);
    vec3 col = mix(shallow, deep, depth*depth);
    // Caustic shimmer on the shallow bed.
    col += vec3(0.9,1.0,0.85)*smoothstep(0.72,0.9,noise(UV*vec2(8.0,4.0)+vec2(0.0,-TIME*speed*0.7)))*0.12*(1.0-depth);
    float fres = pow(1.0-max(dot(NORMAL,VIEW),0.0),3.0);
    col = mix(col, sky, clamp(fres*0.45+0.04,0.0,0.6));
    // Foam where the water laps the banks, and little streaks drifting along.
    float foam = smoothstep(0.9,1.0,across+0.08*noise(vec2(UV.y*4.0-TIME*speed*2.0,UV.x*9.0)))*0.8;
    float streak = smoothstep(0.82,0.95,noise(vec2(UV.x*14.0,UV.y*0.9-TIME*speed*1.3)))*0.22*depth;
    col = mix(col, vec3(0.97,0.99,1.0), clamp(foam+streak,0.0,1.0));
    col *= mix(1.0,0.45,night);
    ALBEDO = col;
    ROUGHNESS = 0.08;
    METALLIC = 0.0;
    SPECULAR = 0.65;
    ALPHA = mix(0.82,0.95,depth);
}
