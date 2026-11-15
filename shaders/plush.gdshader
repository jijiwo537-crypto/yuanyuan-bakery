shader_type spatial;
render_mode diffuse_burley;
uniform vec4 plush_color : source_color = vec4(0.94,0.68,0.69,1.0);
varying vec3 local_pos;
float hash(vec3 p) { return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453); }
void vertex() { local_pos = VERTEX; }
void fragment() {
  vec3 p = local_pos * 125.0;
  float fibers = hash(floor(p));
  float nap = sin(p.y * 1.8 + sin(p.x*0.6)*2.0) * 0.5 + 0.5;
  float edge = pow(1.0 - max(dot(normalize(NORMAL),normalize(VIEW)),0.0),2.5);
  ALBEDO = plush_color.rgb * (0.88 + fibers*0.16 + nap*0.05) + vec3(0.12,0.07,0.06)*edge;
  ROUGHNESS = 0.98;
  NORMAL_MAP = normalize(vec3((fibers-0.5)*0.16,(nap-0.5)*0.12,1.0))*0.5+0.5;
  NORMAL_MAP_DEPTH = 0.32;
  RIM = 0.35;
  RIM_TINT = 0.65;
}
