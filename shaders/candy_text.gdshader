shader_type canvas_item;
// Candy lettering for Labels. The Label draws its fill in white and its thin
// outline in pure blue; this shader turns the white into a vertical gradient
// with a glossy band and the blue into a light inner rim. Gradient position
// comes from the label-local vertex height.
uniform vec4 top_color : source_color = vec4(1.0,0.97,0.75,1.0);
uniform vec4 mid_color : source_color = vec4(1.0,0.82,0.25,1.0);
uniform vec4 bottom_color : source_color = vec4(0.94,0.55,0.0,1.0);
uniform vec4 rim_color : source_color = vec4(1.0,1.0,0.94,1.0);
uniform float top_y = 0.0;
uniform float bottom_y = 40.0;
uniform float gloss = 0.35;
uniform float flash = 0.0;
varying float local_y;
void vertex(){
    local_y = VERTEX.y;
}
void fragment(){
    float k = clamp((local_y-top_y)/max(1.0,bottom_y-top_y),0.0,1.0);
    vec3 grad = k < 0.5 ? mix(top_color.rgb,mid_color.rgb,k*2.0) : mix(mid_color.rgb,bottom_color.rgb,(k-0.5)*2.0);
    grad += vec3(1.0)*gloss*smoothstep(0.08,0.0,abs(k-0.3));
    float is_rim = step(COLOR.r,0.5)*step(0.5,COLOR.b);
    vec3 c = mix(grad,rim_color.rgb,is_rim);
    c = mix(c,vec3(1.0),flash);
    COLOR = vec4(c,COLOR.a);
}
