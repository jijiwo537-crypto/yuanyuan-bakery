shader_type canvas_item;
// Full-bleed backdrop for the capsule theatre. Covers the whole screen (and
// beyond), so nothing can be clipped: rays, halo and bokeh all fade to the
// background colour long before any edge. Distances are aspect-corrected.
uniform vec4 deep : source_color = vec4(0.12,0.08,0.18,1.0);
uniform vec4 mid : source_color = vec4(0.30,0.16,0.33,1.0);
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
    float a = atan(p.y,p.x);
    // Background: plum radial gradient with a soft vignette.
    vec3 col = mix(mid.rgb, deep.rgb, smoothstep(0.0,1.1,r));
    // Top tier: champagne gold and pearl over midnight, no rainbow.
    vec3 light = mix(tint.rgb, mix(vec3(1.0,0.82,0.48),vec3(0.86,0.9,1.0),0.5+0.5*sin(a*2.0+TIME*1.2)), prism);
    // Two counter-rotating ray sets, fading smoothly by radius.
    float rays = pow(max(0.0,sin(a*10.0+TIME*0.35+spin)),6.0)*0.6+pow(max(0.0,sin(a*6.0-TIME*0.22)),10.0)*0.4;
    float fall = exp(-r*r*3.2);
    col += light*rays*fall*power*0.55;
    col += light*exp(-r*r*14.0)*power*0.45;
    // Light pillar rising behind the capsule on every tier-up.
    float px = abs(UV.x-center.x)*aspect;
    col += light*pillar*exp(-px*px*60.0)*smoothstep(1.0,0.2,UV.y)*0.8;
    // Drifting bokeh.
    for(int i=0;i<14;i++){
        float n = float(i);
        vec2 c = vec2(hash(vec2(n,1.0)),fract(hash(vec2(n,2.0))-TIME*(0.01+0.02*hash(vec2(n,3.0)))));
        vec2 d = (UV-c)*vec2(aspect,1.0);
        float s = 0.02+0.05*hash(vec2(n,4.0));
        col += light*smoothstep(s,s*0.6,length(d))*0.06*(0.4+power);
    }
    // Spotlight pool on the floor under the machine.
    vec2 f = (UV-vec2(center.x,0.9))*vec2(aspect*0.55,2.4);
    col += vec3(1.0,0.92,0.8)*exp(-dot(f,f)*3.0)*0.22;
    COLOR = vec4(col,1.0);
}
