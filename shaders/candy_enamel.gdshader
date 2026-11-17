shader_type spatial;
render_mode ambient_light_disabled;
// Top-rarity glaze, "starry night": deep midnight-blue enamel that turns
// violet at the rim, with a drift of fine gold flecks and pearl highlights.
uniform float moving = 1.0;
varying vec3 local_normal;
varying vec3 local_pos;
void vertex(){local_normal = NORMAL; local_pos = VERTEX;}
float hash(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);}
void fragment(){
    vec3 n=normalize(NORMAL),v=normalize(VIEW),land=normalize(local_normal);
    // Midnight body: deep sapphire low, softer indigo up top, violet rim.
    vec3 deep=vec3(.035,.045,.16), sapphire=vec3(.10,.15,.44), violet=vec3(.36,.24,.62);
    vec3 color=mix(deep,sapphire,smoothstep(-.4,.9,land.y));
    float rim=pow(1.-max(dot(n,v),0.),2.6);
    color=mix(color,violet,rim*.7);
    // Gold flecks: a sparse grid of tiny stars that twinkle slowly.
    vec3 cell=floor(local_pos*42.);
    float h=hash(cell);
    vec3 f=fract(local_pos*42.)-.5;
    float fleck=step(.93,h)*smoothstep(.26,.0,length(f))*(.55+.45*sin(TIME*1.6*moving+h*40.));
    vec3 gold=vec3(1.55,1.18,.52);
    vec3 refl=reflect(-v,n);
    float enamel=smoothstep(.68,.97,refl.y*.55+refl.x*.32+refl.z*.80);
    float key=dot(n,normalize(vec3(-.39,.57,.76)));
    float hot=smoothstep(.907,.927,key);
    float pin=smoothstep(.986,.993,dot(n,normalize(vec3(.15,.63,.77))));
    vec3 lit=color*(.85+.35*smoothstep(-.15,.04,n.y))+vec3(.55,.6,.85)*enamel*.25;
    ALBEDO=color*.2;
    EMISSION=mix(lit,vec3(1.55,1.5,1.62),hot*.85)+pin*vec3(1.9,1.85,2.)+gold*fleck+rim*.18*vec3(.7,.6,1.);
    METALLIC=.05; ROUGHNESS=.2; SPECULAR=.12;
}
