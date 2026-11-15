shader_type canvas_item;
// Final luma-directed resolve includes ink and cast shadows, both produced
// after the multisample depth buffer. Preserve flat colour and type in the HUD.
float lum(vec3 c){return dot(c,vec3(.299,.587,.114));}
void fragment(){
    vec2 uv=UV,px=TEXTURE_PIXEL_SIZE;
    vec3 c=texture(TEXTURE,uv).rgb;
    float m=lum(c),n=lum(texture(TEXTURE,uv-vec2(0.,px.y)).rgb),s=lum(texture(TEXTURE,uv+vec2(0.,px.y)).rgb);
    float w=lum(texture(TEXTURE,uv-vec2(px.x,0.)).rgb),e=lum(texture(TEXTURE,uv+vec2(px.x,0.)).rgb);
    float lo=min(m,min(min(n,s),min(e,w))),hi=max(m,max(max(n,s),max(e,w)));
    vec2 direction=vec2(n-s,e-w);
    direction/=max(max(abs(direction.x),abs(direction.y)),.0001);
    float contrast=hi-lo;
    if(contrast>max(.026,hi*.073)){
        vec3 aa=.5*(texture(TEXTURE,uv+direction*px*.53).rgb+texture(TEXTURE,uv-direction*px*.53).rgb);
        c=mix(c,aa,.78);
    }
    COLOR=vec4(c,1.);
}
