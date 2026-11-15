shader_type spatial;
uniform vec4 base_color : source_color = vec4(.6,.4,.2,1.0);
void fragment() {
  float warp = sin(UV.y*12.0)*.8+sin(UV.y*29.0)*.15;
  float grain = sin(UV.x*240.0+warp*2.0)*.5+.5;
  float fine = sin(UV.x*610.0+warp*5.0)*.5+.5;
  ALBEDO = base_color.rgb*(.95+.035*grain+.025*fine);
  ROUGHNESS = .63+.12*grain;
  NORMAL_MAP = vec3(.5+(grain-.5)*.018,.5,1.0);
  NORMAL_MAP_DEPTH = .25;
}
