shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
uniform float opacity = 0.23;
void fragment() {
  float d = length((UV-.5)*2.0);
  ALBEDO = vec3(.10,.075,.04);
  ALPHA = exp(-d*d*4.5)*(1.0-smoothstep(.45,1.0,d))*opacity;
}
