shader_type spatial;
varying vec3 world_pos;
void vertex() {world_pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment() {
  float row=floor(world_pos.z/.51);
  vec2 board=vec2((world_pos.x+mod(row,2.0)*.67)/1.34,world_pos.z/.51);
  vec2 f=fract(board);
  float edge=smoothstep(.0,.009,min(min(f.x,1.0-f.x),min(f.y,1.0-f.y)));
  float grain=sin(world_pos.z*35.0+sin(world_pos.x*3.0)*1.5)*.5+.5;
  ALBEDO=mix(vec3(.19,.105,.055),vec3(.30,.17,.08)*(0.98+grain*.025),edge);
  ROUGHNESS=.78;
}
