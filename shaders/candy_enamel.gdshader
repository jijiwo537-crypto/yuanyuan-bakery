shader_type spatial;
render_mode ambient_light_disabled;
uniform float moving = 1.0;
varying vec3 local_normal;
void vertex(){local_normal = NORMAL;}
vec3 spectrum(float hue){
    vec3 rgb=clamp(abs(fract(hue+vec3(0.,.66667,.33333))*6.-3.)-1.,0.,1.);
    return mix(vec3(.018),rgb*rgb,.98);
}
void fragment(){
    vec3 n=normalize(NORMAL),v=normalize(VIEW),land=normalize(local_normal);
    float hue=fract(.86+.46*land.y+.35*land.x+.26*land.z+.16*sin(4.*land.x+land.y*2.+TIME*.44*moving));
    vec3 color=spectrum(hue);
    vec3 refl=reflect(-v,n);
    float enamel=smoothstep(.68,.97,refl.y*.55+refl.x*.32+refl.z*.80);
    float key=dot(n,normalize(vec3(-.39,.57,.76)));
    float hot=smoothstep(.907,.927,key);
    float pin=smoothstep(.986,.993,dot(n,normalize(vec3(.15,.63,.77))));
    float rim=pow(1.-max(dot(n,v),0.),3.);
    vec3 lit=color*(.65+.28*smoothstep(-.15,.04,n.y)+.18*enamel);
    ALBEDO=color*.16;
    EMISSION=mix(lit,vec3(1.7,1.65,1.53),hot*.92)+pin*vec3(2.)+rim*.22*color;
    METALLIC=.05; ROUGHNESS=.22; SPECULAR=.1;
}
