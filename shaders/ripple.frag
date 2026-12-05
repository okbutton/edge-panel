#version 440
// The ripple at a fingertip, like a drop landing in still water: a few thin rings spread
// out, the leading one strongest, each lit on its crest and shaded in its trough, and the
// whole thing calms as it widens. No flash and no sparks.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
  mat4 qt_Matrix;
  float qt_Opacity;
  float progress;
  vec4 color;
  vec2 size;
  float seed;
};

#include "common.glsl"

void main() {
  vec2 p = (qt_TexCoord0 - 0.5) * size;
  float R = size.x * 0.5;
  float r = length(p);
  float t = progress;

  // The front slows as it spreads, as a real ripple seems to.
  float front = (1.0 - pow(1.0 - t, 2.2)) * R * 0.92;
  // Behind the front the water rises and falls a few times, each wave weaker.
  float behind = front - r;
  float wavelength = 26.0 + 22.0 * t;
  float train = behind > -wavelength * 0.5
    ? exp(-max(behind, 0.0) / (wavelength * 1.6))
    : exp(-pow((behind + wavelength * 0.5) / 6.0, 2.0));
  // A slight wobble so the rings aren't perfect circles.
  float a = atan(p.y, p.x);
  float wobble = 1.0 + 0.04 * sin(a * 3.0 + seed) + 0.03 * sin(a * 5.0 - seed * 1.7);
  float h = sin(behind * wobble / wavelength * 6.2831853) * train;

  // Calms as it goes, and fades out before the edge of the quad.
  float calm = pow(1.0 - t, 1.6) * smoothstep(R, R * 0.8, r);
  // Thin where it starts, so there's no blob under the finger.
  calm *= smoothstep(0.0, 18.0, r);

  float crest = max(h, 0.0) * calm;
  float trough = max(-h, 0.0) * calm;
  // A crest catches the light: the accent, edged with white at its peak.
  vec3 light = color.rgb * crest * 0.55 + vec3(1.0) * pow(crest, 3.0) * 0.45;
  // A trough is a faint shadow. The crest's colour is brighter than its alpha on purpose:
  // it adds light to whatever is behind it.
  fragColor = vec4(light, crest * 0.22 + trough * 0.18) * qt_Opacity;
}
