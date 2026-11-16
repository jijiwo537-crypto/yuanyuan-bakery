shader_type canvas_item;
// Face of the reward lettering: a soft vertical gradient, one gloss across
// the upper part, a highlight that sweeps across the whole word and an impact
// flash. Per-letter data arrives in the vertex colour:
//   r = where the letter sits across the word (0..1), g = flash,
//   b = 1 for plain white geometry (glints), a = opacity.
uniform vec4 top_color : source_color = vec4(1.0);
uniform vec4 bottom_color : source_color = vec4(1.0,0.9,0.6,1.0);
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
    vec3 c = mix(top_color.rgb,bottom_color.rgb,smoothstep(0.08,0.95,k));
    // Gloss: the upper part catches the light, ending in a soft curved edge.
    c = mix(c, vec3(1.0), gloss*(1.0-smoothstep(0.40,0.50,k)));
    float x = info.r*word_width+local.x+(local.y-top_y)*0.4;
    float band = 1.0-smoothstep(0.0,sweep_width,abs(x-sweep));
    c = mix(c, vec3(1.0), band*0.85);
    c = mix(c, vec3(1.0), clamp(info.g,0.0,1.0));
    if (info.b > 0.5) { c = vec3(1.0); coverage = 1.0; }
    COLOR = vec4(c, coverage*info.a);
}
