shader_type spatial;
// Real window glass: you see the garden through it. A faint sky tint and a
// Fresnel sheen at grazing angles; at night the glass reflects the warm room
// a little more. Rain leaves streaks and beads on the pane.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 sky_top : source_color = vec3(0.55,0.75,0.9);
uniform vec3 sky_horizon : source_color = vec3(0.98,0.9,0.75);
uniform float night = 0.0;
uniform float rain = 0.0;
uniform float snow = 0.0;
varying vec3 world_pos;
float hash(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
void vertex(){ world_pos = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment(){
    float fres = pow(1.0-abs(dot(normalize(NORMAL),normalize(VIEW))),3.0);
    vec2 glass = vec2(world_pos.x+world_pos.z, world_pos.y);
    float streak = smoothstep(0.985,1.0,hash(vec2(floor(glass.x*40.0),0.0))) * smoothstep(0.0,0.4,fract(glass.y*0.6+TIME*1.5*hash(vec2(floor(glass.x*40.0),3.0))));
    float bead = smoothstep(0.12,0.0,length(fract(glass*vec2(9.0,7.0))-0.5)) * step(0.82,hash(floor(glass*vec2(9.0,7.0))));
    float sheen = 0.06+0.06*smoothstep(0.2,0.0,abs(fract((glass.x+glass.y)*0.4)-0.5));
    vec3 col = mix(sky_horizon, sky_top, 0.4);
    col = mix(col, vec3(1.0,0.82,0.55), night*0.5);
    float a = 0.07 + sheen + fres*0.35 + night*0.08 + rain*(streak*0.45+bead*0.35) + snow*0.05;
    ALBEDO = mix(col, vec3(0.92,0.96,1.0), rain*(streak+bead)*0.6);
    ALPHA = clamp(a,0.0,0.75);
}
