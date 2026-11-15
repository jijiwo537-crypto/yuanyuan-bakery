shader_type spatial;
// Candy-machine glass: clear centre, inked rim, a bright window streak.
render_mode unshaded, blend_mix, depth_draw_never, cull_back;
uniform vec4 tint : source_color = vec4(0.85,0.95,1.0,1.0);
void fragment(){
    float facing = max(dot(normalize(NORMAL),normalize(VIEW)),0.0);
    float rim = pow(1.0-facing,2.2);
    float edge = smoothstep(0.86,0.93,1.0-facing);
    float streak = smoothstep(0.05,0.0,abs(UV.x-0.62+UV.y*0.25))*smoothstep(0.15,0.5,UV.y)*smoothstep(0.75,0.5,UV.y);
    vec3 col = mix(tint.rgb, vec3(1.0), streak);
    col = mix(col, vec3(0.29,0.18,0.15), edge);
    ALBEDO = col;
    ALPHA = clamp(0.1 + rim*0.45 + streak*0.7 + edge*0.9, 0.0, 1.0);
}
