shader_type spatial;
// Flowing stream. UV.x runs across the channel (0..1), UV.y along it in
// metres. Layered ripples race downstream, the surface heaves slightly,
// foam lines streak along the current and gather at the banks.
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;
uniform vec3 deep : source_color = vec3(0.09,0.33,0.40);
uniform vec3 shallow : source_color = vec3(0.42,0.70,0.64);
uniform vec3 sky : source_color = vec3(0.75,0.88,0.95);
uniform float night = 0.0;
uniform float speed = 0.9;
float hash(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p){
    vec2 i = floor(p), f = fract(p);
    vec2 u = f*f*(3.0-2.0*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x),u.y);
}
float surface(vec2 uv, float t){
    float h = 0.0;
    h += noise(vec2(uv.x*4.0, uv.y*1.2 - t*speed*1.0))*0.5;
    h += noise(vec2(uv.x*9.0+3.1, uv.y*2.6 - t*speed*1.7))*0.3;
    h += noise(vec2(uv.x*18.0+7.7, uv.y*5.5 - t*speed*2.6))*0.2;
    return h;
}
void vertex(){
    float across = abs(UV.x-0.5)*2.0;
    VERTEX.y += (surface(UV,TIME)-0.5)*0.035*(1.0-across);
}
void fragment(){
    float across = abs(UV.x-0.5)*2.0;
    float t = TIME;
    float h = surface(UV,t);
    float hx = surface(UV+vec2(0.015,0.0),t)-h;
    float hy = surface(UV+vec2(0.0,0.05),t)-h;
    vec3 n = normalize(vec3(-hx*6.0,1.0,-hy*2.5));
    NORMAL = normalize((VIEW_MATRIX*vec4(n,0.0)).xyz);
    float depth = 1.0-smoothstep(0.0,0.95,across);
    vec3 col = mix(shallow, deep, depth*depth);
    // Sunlit pebbles and caustics on the shallow bed.
    float caustic = smoothstep(0.6,0.95,noise(UV*vec2(10.0,5.0)+vec2(h*1.5,-t*speed*0.6)));
    col += vec3(1.0,0.97,0.82)*caustic*0.16*(1.0-depth*0.7);
    float fres = pow(1.0-max(dot(NORMAL,VIEW),0.0),3.0);
    col = mix(col, sky, clamp(fres*0.5+0.05,0.0,0.6));
    // Foam: hugging the banks, and streaks carried by the current.
    float bank = smoothstep(0.86,1.0,across+0.1*noise(vec2(UV.y*5.0-t*speed*2.2,UV.x*7.0)));
    float streak = smoothstep(0.7,0.9,noise(vec2(UV.x*16.0,UV.y*0.8-t*speed*1.6)))*smoothstep(0.55,0.75,h)*0.6;
    col = mix(col, vec3(0.97,0.99,1.0), clamp(bank*0.85+streak*0.45,0.0,1.0));
    col *= mix(1.0,0.42,night);
    ALBEDO = col;
    ROUGHNESS = 0.06;
    SPECULAR = 0.7;
    ALPHA = mix(0.78,0.94,depth);
}
