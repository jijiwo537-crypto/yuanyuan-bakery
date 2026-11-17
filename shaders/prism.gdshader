shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Top-rarity sheen for collectibles: pearl and champagne gold drifting over
// a deep midnight glow at the rim (no rainbow).
uniform vec4 tint : source_color = vec4(1.0);
uniform float strength = 1.0;
void fragment() {
  float wave = 0.5 + 0.5 * sin(6.28318 * (UV.x * 1.4 + UV.y * 0.9 + TIME * 0.12));
  vec3 pearl = mix(vec3(1.0, 0.86, 0.58), vec3(0.92, 0.93, 1.0), wave);
  float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
  vec3 sheen = mix(pearl, vec3(0.32, 0.36, 0.85), fresnel * 0.55);
  ALBEDO = mix(tint.rgb, sheen, strength * (0.45 + fresnel * 0.4));
  ROUGHNESS = 0.18;
  METALLIC = 0.42;
  EMISSION = sheen * (0.06 + fresnel * 0.3) * strength;
}
