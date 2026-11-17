shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_linear;
uniform bool sunlight_enabled = true;
uniform float moving = 1.0;
uniform float stroke_pixels = 1.24;
uniform int contour_samples = 4;
uniform vec4 ink : source_color = vec4(.115,.081,.114,1.);
// Window light follows the real sun: its slope through the glass, colour and
// strength are fed in every frame, so beams lengthen, warm and fade at dusk.
uniform float sun_strength = 1.0;
uniform vec3 sun_tint = vec3(1.48,1.04,.48);
uniform vec2 sun_slope = vec2(.33,.385);
void vertex(){POSITION=vec4(VERTEX.xy,1.,1.);}
// For a perspective plane, device depth is affine across screen space. The
// second difference thus picks object boundaries while leaving broad slopes clean.
float cut(vec2 uv,vec2 d,float center){
    float a=texture(scene_depth,uv+d).r;
    float b=texture(scene_depth,uv-d).r;
    float bend=abs(2.*center-a-b);
    return smoothstep(.0019,.0075,bend/max(.00001,center));
}
float aperture(vec2 p,vec2 half_size,float feather){
    vec2 d=abs(p)-half_size;
    return 1.-smoothstep(-feather,feather,max(d.x,d.y));
}
float window_light(vec3 p,float time){
    float run=p.x+7.08;
    if(run < 0. || run>10.4) return 0.;
    vec2 pane = vec2(p.z-sun_slope.x*run,p.y+sun_slope.y*run);
    float middle=abs(pane.x+4.)<abs(pane.x+1.1) ? -4. : -1.1;
    vec2 q=pane-vec2(middle,2.05);
    float softness=.055+.027*run;
    float lit=aperture(q,vec2(1.14,1.02),softness);
    float muntin=smoothstep(.018,.05+softness,min(abs(q.x),abs(q.y)));
    float leaf=sin(pane.x*3.9+.7*sin(pane.y*3.4+time*.35))+sin(pane.y*4.8+time*.31)*.68;
    return lit*mix(.40,1.,muntin)*mix(.55,1.,smoothstep(-1.24,.1,leaf))*(1.-smoothstep(6.4,10.4,run));
}
void fragment(){
    vec2 uv=SCREEN_UV; float depth=texture(scene_depth,uv).r;
    vec2 dx=vec2(stroke_pixels/VIEWPORT_SIZE.x,0.);
    vec2 dy=vec2(0.,stroke_pixels/VIEWPORT_SIZE.y);
    float contour=0.;
    if(contour_samples>1){
        // Ink lines come from the depth buffer, after multisampling has already
        // resolved, so they would step like any one-sample edge. Find the line at
        // four rotated sub-pixel points and average them: the ink gets real
        // coverage along its edge, like a 4x supersampled line.
        vec2 px=1./VIEWPORT_SIZE;
        for(int i=0;i<4;i++){
            vec2 o=vec2(i==0?.125:(i==1?-.375:(i==2?.375:-.125)),i==0?-.375:(i==1?-.125:(i==2?.125:.375)))*px;
            vec2 u=uv+o; float c=texture(scene_depth,u).r;
            contour+=max(max(cut(u,dx,c),cut(u,dy,c)),.75*max(cut(u,(dx+dy)*.73,c),cut(u,(dx-dy)*.73,c)));
        }
        contour*=.25;
    } else {
        contour=max(max(cut(uv,dx,depth),cut(uv,dy,depth)),.75*max(cut(uv,(dx+dy)*.73,depth),cut(uv,(dx-dy)*.73,depth)));
    }
    float haze=0.;
    if(sunlight_enabled && sun_strength>.001 && depth>.00001){
        vec4 h=INV_PROJECTION_MATRIX*vec4(uv*2.-1.,depth,1.);
        vec3 surface=(INV_VIEW_MATRIX*vec4(h.xyz/h.w,1.)).xyz;
        vec3 eye=INV_VIEW_MATRIX[3].xyz;
        vec3 ray=normalize(surface-eye);
        // Integrate only the ray segment under the window head and before the
        // first opaque surface. The same aperture casts the pool at its endpoint.
        float near_t=max(0.,(eye.y-3.28)/max(.001,-ray.y));
        float far_t=min(length(surface-eye),(eye.y-.09)/max(.001,-ray.y));
        // Light can only reach the aisle immediately down-sun of the two bays.
        vec2 clip_a=(vec2(-7.13,-5.34)-eye.xz)/(ray.xz+vec2(.000001));
        vec2 clip_b=(vec2(1.53,3.09)-eye.xz)/(ray.xz+vec2(.000001));
        near_t=max(near_t,max(min(clip_a.x,clip_b.x),min(clip_a.y,clip_b.y)));
        far_t=min(far_t,min(max(clip_a.x,clip_b.x),max(clip_a.y,clip_b.y)));
        float step_size=max(0.,far_t-near_t)/6.;
        float clock=TIME*moving;
        if(step_size>.0) for(int i=0;i<6;i++){
            vec3 p=eye+ray*(near_t+(float(i)+.5)*step_size);
            haze+=window_light(p,clock)*step_size*.086;
        }
        haze+=window_light(surface,clock)*.23;
    }
    haze=clamp(haze*sun_strength,0.,.54);
    float line=contour*.86;
    float opacity=line+haze*(1.-line);
    ALBEDO=mix(sun_tint,ink.rgb,line/max(opacity,.0001));
    ALPHA=opacity;
}
