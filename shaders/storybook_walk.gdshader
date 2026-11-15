shader_type spatial;
// storybook.gdshader plus a two-legged stride for one-piece plush models:
// the lower body splits into left and right halves that step alternately,
// lifting on the forward swing.
render_mode cull_disabled, ambient_light_disabled;
uniform vec4 pigment : source_color = vec4(1.0);
uniform bool painted_vertices = false;
uniform float glaze : hint_range(0,1) = 0.0;
uniform float nap : hint_range(0,1) = 0.0;
uniform float lamp = 0.0;
uniform float walk_phase = 0.0;
uniform float walk_amount = 0.0;
uniform float leg_height = 0.32;
uniform float ground = 0.05;
uniform float stride = 0.11;
uniform float lift = 0.07;
void vertex(){
    float h = VERTEX.y - ground;
    float w = 1.0 - smoothstep(0.0, leg_height, h);
    float side = smoothstep(-0.06, 0.06, VERTEX.x)*2.0 - 1.0;
    float s = sin(walk_phase)*side;
    VERTEX.z += s*stride*w*walk_amount;
    VERTEX.y += max(0.0, cos(walk_phase)*side)*lift*w*walk_amount;
}
void fragment(){
    vec3 base = pigment.rgb * (painted_vertices ? COLOR.rgb : vec3(1.0));
    float luma = dot(base,vec3(.2126,.7152,.0722));
    ALBEDO = max(mix(vec3(luma),base,1.16),vec3(.001));
    float edge = pow(1.0-max(dot(normalize(NORMAL),normalize(VIEW)),0.0),3.);
    EMISSION = ALBEDO*(vec3(.34,.37,.43) + edge*nap*.18 + lamp);
    ROUGHNESS = .82;
    SPECULAR = 0.0;
}
void light(){
    float facing = dot(NORMAL,LIGHT);
    float penumbra = .14 + .25*smoothstep(-.28,-.16,facing) + .42*smoothstep(.19,.29,facing) + .15*smoothstep(.76,.85,facing);
    DIFFUSE_LIGHT += LIGHT_COLOR/PI * penumbra * ATTENUATION;
    float gleam = dot(normalize(VIEW+LIGHT),NORMAL);
    SPECULAR_LIGHT += LIGHT_COLOR/PI * smoothstep(.962,.977,gleam)*glaze*ATTENUATION*.6;
}
