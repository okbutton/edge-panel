#version 440
// Shows the low-resolution aurora at full size, with a touch of grain so its gradients
// don't band.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
  mat4 qt_Matrix;
  float qt_Opacity;
  vec2 stageSize;
  float time;
};
layout(binding = 1) uniform sampler2D source;

#include "common.glsl"

void main() {
  vec4 c = texture(source, qt_TexCoord0);
  float n = hash12(qt_TexCoord0 * stageSize + fract(time * 7.0) * 311.0) - 0.5;
  c.rgb = max(c.rgb + n * 2.5 / 255.0 * c.a, 0.0);
  fragColor = c * qt_Opacity;
}
