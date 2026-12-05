#version 440
// The condensation backdrop's misty pane: the theme's background with a faint, slowly
// drifting fog and a cold light from above, as through a fogged-up window. The droplets
// are drawn over it at full size by condensation.frag. Rendered small and stretched.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
  mat4 qt_Matrix;
  float qt_Opacity;
  float time;
  vec2 stageSize;
  vec4 base;
  vec4 colorA;
  vec4 colorB;
  vec4 colorC;
  float intensity;
  float alpha;
};

#include "common.glsl"

void main() {
  vec2 px = qt_TexCoord0 * stageSize;
  vec2 p = px / stageSize.y * 1.4;
  float t = time * 0.02;
  float fog = fbm(p + vec2(t, 0.3 * t) + 0.6 * fbm(p * 0.7 - vec2(0.0, t)));
  fog = smoothstep(0.25, 0.85, fog);

  vec3 col = base.rgb;
  // Light from above, fading down the pane, and patches of fog catching it.
  float light = mix(1.0, 0.25, qt_TexCoord0.y);
  col = mix(col, colorA.rgb * 0.55, fog * 0.22 * light * intensity);
  col += colorC.rgb * 0.035 * light * intensity;
  // A little darker at the ends of the long panel.
  float edge = abs(qt_TexCoord0.x - 0.5) * 2.0;
  col *= mix(1.0, 0.8, edge * edge);

  float a = clamp(alpha + fog * light * intensity * 0.12, 0.0, 1.0);
  fragColor = vec4(col * a, a) * qt_Opacity;
}
