shader_type canvas_item;
uniform float beat = 0.;
uniform float motion = 1.;
float hash(float seed){return fract(sin(seed*127.1)*43758.545);}
void fragment(){
    vec2 p=(UV-vec2(.5,.45))*vec2(1.7778,1.);
    float r=length(p),a=atan(p.y,p.x);
    float t=TIME*motion;
    float crown=pow(max(0.,cos(a*17.+sin(3.*a+t*.28)*1.3+t*.17)),5.);
    float broad=pow(max(0.,sin(a*9.-t*.12)),3.);
    float disk=exp(-r*r*8.);
    vec3 c=mix(vec3(.073,.043,.13),vec3(.35,.18,.20),disk);
    c+=beat*disk*(vec3(.70,.40,.115)*crown*.66+vec3(.39,.20,.064)*broad*.38);
    float halo=(1.-smoothstep(.001,.004,abs(r-.318)))*.48+(1.-smoothstep(.0004,.002,abs(r-.326)))*.29;
    c+=vec3(.9,.64,.26)*halo*beat;
    float star=0.;
    for(int i=0;i<24;i++){
        float n=float(i);float ang=6.283*hash(n+1.)+t*.075;
        float dist=.19+.31*hash(n+31.);
        vec2 d=abs(p-dist*vec2(cos(ang),sin(ang)));
        float sz=(.006+.021*hash(n+15.))*(.36+.64*pow(.5+.5*sin(t*2.+n*2.31),2.));
        vec2 k=sqrt(d/max(sz,.001));float starshape=k.x+k.y;
        star+=1.-smoothstep(.88,1.11,starshape);
    }
    c+=vec3(1.,.91,.65)*beat*star;
    COLOR=vec4(c,clamp(.47+.45*smoothstep(.14,.86,r)+beat*star,.0,1.));
}
