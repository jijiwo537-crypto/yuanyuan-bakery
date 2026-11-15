shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec4 sunlight : source_color = vec4(1.0,0.78,0.39,0.3);
void fragment() {
  float edge = pow(max(0.0,sin(UV.x*3.14159)),2.0);
  float falloff = smoothstep(0.0,0.08,UV.y)*(1.0-smoothstep(0.35,1.0,UV.y));
  float dust = 0.85+0.15*sin(UV.y*40.0+TIME*.5);
  ALBEDO = sunlight.rgb;
  ALPHA = sunlight.a*edge*falloff*dust;
}
