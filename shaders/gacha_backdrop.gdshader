shader_type canvas_item;
// Full-bleed backdrop for the prize stage: a deep plum room with a soft halo
// of the tier's colour behind the chest, slow drifting bokeh and a few gentle
// sparkles. No hard rays. Covers the whole screen so nothing is ever clipped.
uniform vec4 deep : source_color = vec4(0.10,0.07,0.16,1.0);
uniform vec4 mid : source_color = vec4(0.27,0.15,0.31,1.0);
uniform vec4 tint : source_color = vec4(1.0,0.85,0.55,1.0);
uniform float power = 0.5;
uniform float prism = 0.0;
uniform float pillar = 0.0;
uniform float aspect = 1.6;
uniform vec2 center = vec2(0.5,0.42);
uniform float spin = 0.0;
float hash(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.545);}
void fragment(){
    vec2 p = (UV-center)*vec2(aspect,1.0);
    float r = length(p);
    vec3 col = mix(mid.rgb, deep.rgb, smoothstep(0.0,1.2,r));
    vec3 light = mix(tint.rgb, vec3(0.92,0.9,1.0), prism*0.5);
    // Soft halo, breathing a little.
    col += light*exp(-r*r*5.0)*power*(0.42+0.04*sin(TIME*1.7));
    col += light*exp(-r*r*22.0)*power*0.3;
    // Drifting bokeh: big soft discs on a slow loop.
    for (int i = 0; i < 14; i++) {
        float fi = float(i);
        vec2 c = vec2(hash(vec2(fi,1.3)), hash(vec2(fi,7.1)));
        c.y = fract(c.y - TIME*0.012*(0.5+hash(vec2(fi,3.3))));
        c.x += 0.03*sin(TIME*0.3+fi);
        vec2 d = (UV-c)*vec2(aspect,1.0);
        float size = 0.02+0.05*hash(vec2(fi,9.9));
        float disc = smoothstep(size, size*0.55, length(d));
        col += mix(light, vec3(1.0), 0.4)*disc*0.07*(0.5+power);
    }
    // A soft column of light on tier-ups and at the reveal.
    float px = abs(UV.x-center.x)*aspect;
    col += light*pillar*exp(-px*px*30.0)*smoothstep(1.0,0.25,UV.y)*0.45;
    // Fine sparkles.
    vec2 g = floor(UV*vec2(90.0*aspect,90.0));
    float h = hash(g);
    float tw = pow(max(0.0,sin(TIME*2.0+h*40.0)),20.0);
    col += vec3(1.0,0.95,0.85)*step(0.992,h)*tw*0.6*power;
    COLOR = vec4(col,1.0);
}
