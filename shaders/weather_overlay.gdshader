shader_type canvas_item;
// Light weather veil over the play view: drifting snowflakes or slanted rain.
uniform float rain = 0.0;
uniform float snow = 0.0;
uniform vec2 aspect = vec2(16.0,9.0);
float hash(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
void fragment(){
    vec2 uv = UV*aspect;
    float a = 0.0;
    vec3 c = vec3(1.0);
    if (snow > 0.0) {
        for (int layer=0; layer<3; layer++){
            float s = 1.6+float(layer)*1.3;
            vec2 p = uv*s + vec2(sin(TIME*0.5+float(layer))*0.6, -TIME*(0.35+0.15*float(layer)));
            vec2 id = floor(p);
            vec2 f = fract(p)-0.5 + (vec2(hash(id),hash(id+7.0))-0.5)*0.6;
            float r = 0.05+0.04*hash(id+3.0);
            a += smoothstep(r,r*0.3,length(f))*step(0.55,hash(id+11.0))*(0.45+0.2*float(layer));
        }
        a *= snow;
    }
    if (rain > 0.0) {
        vec2 p = uv*vec2(9.0,1.2) + vec2(uv.y*1.4, -TIME*5.5);
        vec2 id = floor(p);
        vec2 f = fract(p);
        float on = step(0.72,hash(id));
        float streak = smoothstep(0.06,0.0,abs(f.x-0.5-hash(id+2.0)*0.3))*smoothstep(0.0,0.3,f.y)*smoothstep(1.0,0.5,f.y);
        a += streak*on*0.5*rain;
        c = vec3(0.85,0.92,1.0);
    }
    COLOR = vec4(c, clamp(a,0.0,0.85));
}
