shader_type spatial;
// Calm lake. UV.x: 0.5 at the middle to 1.0 at the shore; UV.y: a world
// coordinate. A slow breeze ruffles the surface in patches, and rings spread
// now and then where a fish rises. Deep in the middle, clear at the edges.
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;
uniform vec3 deep : source_color = vec3(0.10,0.30,0.40);
uniform vec3 shallow : source_color = vec3(0.40,0.64,0.60);
uniform vec3 sky : source_color = vec3(0.75,0.88,0.95);
uniform float night = 0.0;
varying vec3 world_pos;
float hash(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise(vec2 p){
    vec2 i = floor(p), f = fract(p);
    vec2 u = f*f*(3.0-2.0*f);
    return mix(mix(hash(i),hash(i+vec2(1,0)),u.x),mix(hash(i+vec2(0,1)),hash(i+vec2(1,1)),u.x),u.y);
}
float ripples(vec2 p, float t){
    float r = 0.0;
    for (int i=0; i<4; i++){
        float cycle = floor(t/6.0 + float(i)*0.37);
        float age = fract(t/6.0 + float(i)*0.37)*6.0;
        vec2 c = vec2(hash(vec2(cycle,float(i)))*10.0-5.0, hash(vec2(float(i),cycle))*12.0-6.0) + vec2(16.0,-2.5);
        float d = length(p-c);
        float ring = sin((d-age*0.7)*14.0)*smoothstep(0.5,0.0,abs(d-age*0.7))*exp(-age*0.5);
        r += ring;
    }
    return r;
}
float surface(vec2 p, float t){
    float breeze = noise(p*0.25+vec2(t*0.05,t*0.03));
    float h = noise(p*2.2+vec2(t*0.25,t*0.1))*0.35*breeze + noise(p*5.0-vec2(t*0.3,0.0))*0.12*breeze;
    return h + ripples(p,t)*0.06;
}
void vertex(){
    world_pos = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    VERTEX.y += surface(world_pos.xz,TIME)*0.02;
}
void fragment(){
    vec2 p = world_pos.xz;
    float t = TIME;
    float h = surface(p,t);
    vec3 n = normalize(vec3(-(surface(p+vec2(0.03,0.0),t)-h)*14.0,1.0,-(surface(p+vec2(0.0,0.03),t)-h)*14.0));
    NORMAL = normalize((VIEW_MATRIX*vec4(n,0.0)).xyz);
    float edge = clamp((UV.x-0.5)*2.0,0.0,1.0);
    vec3 col = mix(deep, shallow, smoothstep(0.55,1.0,edge));
    float fres = pow(1.0-max(dot(NORMAL,VIEW),0.0),4.0);
    col = mix(col, sky, clamp(fres*0.75+0.1,0.0,0.8));
    col = mix(col, vec3(0.96,0.98,1.0), smoothstep(0.93,1.0,edge+0.03*noise(p*3.0+t*0.2))*0.7);
    col *= mix(1.0,0.4,night);
    ALBEDO = col;
    ROUGHNESS = 0.04;
    SPECULAR = 0.75;
    ALPHA = mix(0.95,0.8,edge);
}
