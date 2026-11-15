shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 1.0;
void fragment() {
  float wave = UV.x * 2.4 + UV.y * 1.6 + TIME * 0.24;
  vec3 rainbow = 0.62 + 0.36 * cos(6.28318 * (wave + vec3(0.0, 0.33, 0.67)));
  float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
  ALBEDO = mix(tint.rgb, rainbow, strength * (0.45 + fresnel * 0.5));
  ROUGHNESS = 0.18;
  METALLIC = 0.38;
  EMISSION = rainbow * (0.08 + fresnel * 0.35) * strength;
}
