shader_type spatial;
// Soft additive light column: bright in the middle of the cylinder, fading
// at its silhouette and towards the top, with slow rising shimmer bands.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0,0.95,0.8,1.0);
uniform float intensity = 0.8;
void fragment(){
    float facing = abs(dot(normalize(NORMAL),normalize(VIEW)));
    float core = pow(facing,2.5);
    float height = smoothstep(1.0,0.35,UV.y)*smoothstep(0.0,0.08,UV.y);
    float bands = 0.75+0.25*sin(UV.y*40.0+TIME*4.0);
    // Mixed (not added) so the transparent viewport keeps a correct alpha.
    ALBEDO = mix(tint.rgb, vec3(1.0), core*0.5);
    ALPHA = clamp(core*height*bands*intensity*0.85, 0.0, 1.0);
}
