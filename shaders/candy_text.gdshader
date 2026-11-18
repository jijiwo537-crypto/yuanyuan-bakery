shader_type canvas_item;
// Face of the reward lettering: a soft vertical gradient, one gloss across
// the upper part, a highlight that sweeps across the whole word and an impact
// flash. Per-letter data arrives in the vertex colour:
//   r = where the letter sits across the word (0..1), g = flash,
//   b = 1 for plain white geometry (glints), a = opacity.
uniform vec4 top_color : source_color = vec4(1.0);
uniform vec4 mid_color : source_color = vec4(1.0);
uniform vec4 bottom_color : source_color = vec4(1.0,0.9,0.6,1.0);
uniform float spectrum = 0.0;
uniform float hue_start = 0.0;
uniform float hue_span = 0.82;
// How vivid and how bright the hue colours are (PERFECT: 0.82 and 1.0).
uniform float spectrum_sat = 0.82;
uniform float spectrum_val = 1.0;
uniform float top_y = 0.0;
uniform float bottom_y = 40.0;
uniform float gloss = 0.0;
uniform float word_width = 100.0;
uniform float sweep = -100000.0;
uniform float sweep_width = 30.0;
varying vec2 local;
varying vec4 info;
void vertex(){
    local = VERTEX;
    info = COLOR;
}
void fragment(){
    float coverage = texture(TEXTURE,UV).a;
    float k = clamp((local.y-top_y)/max(1.0,bottom_y-top_y),0.0,1.0);
    vec3 c = mix(top_color.rgb,mid_color.rgb,smoothstep(0.0,0.54,k));
    c = mix(c,bottom_color.rgb,smoothstep(0.43,1.0,k));
    // One gradient across the whole word, from its top-left to its
    // bottom-right: each pixel takes its colour from where it really sits,
    // not from which letter it belongs to.
    float across = clamp((info.r*word_width + local.x)/max(1.0,word_width), 0.0, 1.0);
    float hue = fract(hue_start + (across*0.78 + k*0.22)*hue_span);
    vec3 rainbow = clamp(abs(fract(hue + vec3(0.0,0.667,0.333))*6.0-3.0)-1.0,0.0,1.0);
    c = mix(c,(rainbow*spectrum_sat+vec3(1.0-spectrum_sat))*spectrum_val,spectrum);
    // Gloss: the upper part catches the light, ending in a soft curved edge.
    c = mix(c, vec3(1.0), gloss*(1.0-smoothstep(0.40,0.50,k)));
    float x = info.r*word_width+local.x+(local.y-top_y)*0.4;
    float band = 1.0-smoothstep(0.0,sweep_width,abs(x-sweep));
    c = mix(c, vec3(1.0), band*0.85);
    c = mix(c, vec3(1.0), clamp(info.g,0.0,1.0));
    if (info.b > 0.5) { c = vec3(1.0); coverage = 1.0; }
    COLOR = vec4(c, coverage*info.a);
}
