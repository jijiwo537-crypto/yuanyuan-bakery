shader_type canvas_item;
uniform vec4 rarity_color : source_color = vec4(1.0,.75,.4,1.0);
uniform float power = 0.0;
uniform float prism = 0.0;
void fragment() {
  vec2 p=UV-vec2(.5,.48);
  float r=length(p);
  float a=atan(p.y,p.x);
  float rays=pow(max(0.0,sin(a*13.0+TIME*.8)),8.0);
  float halo=exp(-r*r*15.0);
  vec3 rainbow=.65+.35*cos(vec3(0,2.1,4.2)+a+TIME*.8);
  vec3 c=mix(rarity_color.rgb,rainbow,prism);
  COLOR=vec4(c,(rays*.22+halo*.35)*power*(1.0-smoothstep(.1,.65,r)));
}
