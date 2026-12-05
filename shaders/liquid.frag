#version 440
// A bar filled with liquid to `level`, its surface rippling.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
  mat4 qt_Matrix;
  float qt_Opacity;
  vec2 size;
  float radius;
  float level;
  float time;
  float stir;
  vec4 fill;
  vec4 well;
};

#include "common.glsl"

void main() {
  vec2 p = qt_TexCoord0 * size;
  float d = sdRoundBox(p - size * 0.5, size * 0.5, radius);
  float inside = 1.0 - smoothstep(-0.75, 0.75, d);

  float amp = 1.0 + 2.5 * stir;
  float surface = level * size.x
    + (sin(p.y * 0.045 + time * 3.1) * 5.0 + sin(p.y * 0.11 - time * 4.7) * 2.5) * amp
      * smoothstep(0.0, 0.02, level) * (1.0 - smoothstep(0.98, 1.0, level));
  float f = 1.0 - smoothstep(-1.0, 1.0, p.x - surface);

  vec3 liquid = fill.rgb * (0.85 + 0.3 * (1.0 - p.y / size.y));
  liquid += fill.rgb * exp(-abs(p.x - surface) / 8.0) * 0.6;
  liquid += vec3(1.0) * pow(1.0 - p.y / size.y, 4.0) * 0.18;
  // Bubbles rising through it.
  for (int i = 0; i < 6; i++) {
    float fi = float(i);
    float bx = hash12(vec2(fi, 3.7)) * max(surface - 20.0, 0.0) + 10.0;
    float by = size.y - mod(time * (30.0 + 25.0 * hash12(vec2(fi, 9.1))) + fi * 40.0, size.y + 20.0);
    float br = 2.0 + 2.5 * hash12(vec2(fi, 1.3));
    float b = 1.0 - smoothstep(br - 1.0, br, length(p - vec2(bx, by)));
    liquid += vec3(1.0) * b * 0.25;
  }

  vec4 back = vec4(well.rgb * well.a, well.a);
  vec4 front = vec4(liquid * fill.a, fill.a);
  fragColor = mix(back, front, f) * inside * qt_Opacity;
}
