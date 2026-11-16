shader_type canvas_item;
// Face of the reward lettering: near-white metal with a tinted lower half,
// a bright specular sweep that travels across the whole word, and a flash.
uniform vec4 top_color : source_color = vec4(1.0);
uniform vec4 mid_color : source_color = vec4(1.0);
uniform vec4 bottom_color : source_color = vec4(1.0,0.9,0.6,1.0);
uniform vec4 rim_color : source_color = vec4(1.0);
uniform float top_y = 0.0;
uniform float bottom_y = 40.0;
uniform float gloss = 0.0;
uniform float flash = 0.0;
uniform float glyph_x = 0.0;
uniform float sweep = -1000.0;
uniform float sweep_width = 30.0;
uniform float rainbow_amount = 0.0;
uniform float rainbow_phase = 0.0;
varying vec2 local;
void vertex(){
    local = VERTEX;
}
void fragment(){
    float k = clamp((local.y-top_y)/max(1.0,bottom_y-top_y),0.0,1.0);
    vec3 c = k < 0.5 ? mix(top_color.rgb,mid_color.rgb,k*2.0) : mix(mid_color.rgb,bottom_color.rgb,(k-0.5)*2.0);
    float hue = fract(rainbow_phase + (glyph_x+local.x)*0.003 + k*0.18);
    vec3 spectrum = clamp(abs(fract(hue + vec3(0.0,0.667,0.333))*6.0-3.0)-1.0,0.0,1.0);
    c = mix(c,mix(spectrum,vec3(0.99,0.94,0.83),0.42),rainbow_amount);
    // Thin horizon line where the metal turns: reads as a polished face.
    c = mix(c, c*0.86, smoothstep(0.47,0.53,k)*0.6);
    // Diagonal specular sweep in word space.
    float x = glyph_x+local.x+(local.y-top_y)*0.45;
    float band = 1.0-smoothstep(0.0,sweep_width,abs(x-sweep));
    c = mix(c, vec3(1.0), band*0.9);
    c = mix(c, vec3(1.0), flash);
    COLOR = vec4(c, COLOR.a);
}
