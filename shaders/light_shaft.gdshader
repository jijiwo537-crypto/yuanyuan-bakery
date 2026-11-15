shader_type spatial;
// Sunlight through a window: a translucent volume from the glass to where the
// beam meets the floor, brightest near the window and softening at its edges,
// with slow dust drifting inside.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 tint = vec3(1.0,0.85,0.55);
uniform float strength = 1.0;
varying vec3 world_pos;
void vertex(){ world_pos = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
float hash(vec3 p){ return fract(sin(dot(p,vec3(12.9898,78.233,37.719)))*43758.5453); }
void fragment(){
    // UV.x runs across the beam's side (0..1), UV.y from the window (0) to the floor (1).
    float edge = smoothstep(0.0,0.22,UV.x)*smoothstep(1.0,0.78,UV.x);
    float along = (1.0-UV.y*0.75)*smoothstep(0.0,0.08,UV.y);
    float facing = abs(dot(normalize(NORMAL),normalize(VIEW)));
    vec3 cell = floor(world_pos*18.0+vec3(0.0,TIME*0.6,TIME*0.2));
    float dust = step(0.985,hash(cell))*0.8;
    float a = edge*along*(0.5+0.5*facing)*strength;
    ALBEDO = tint*(0.11*a + dust*a*0.6);
}
