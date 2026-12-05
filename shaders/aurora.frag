#version 440
// The panel's moving background: slow domain-warped noise in the theme's colours.
// Touches send a wave through it (r0..r3: x, y in stage pixels, start clock, strength).
// Rendered at a fraction of the panel's size and stretched, so it costs little.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
  mat4 qt_Matrix;
  float qt_Opacity;
  float time;
  float clock;
  vec2 stageSize;
  vec4 base;
  vec4 colorA;
  vec4 colorB;
  vec4 colorC;
  float intensity;
  float alpha;
  vec4 r0;
  vec4 r1;
  vec4 r2;
  vec4 r3;
};

#include "common.glsl"

// A drop in water: a train of waves behind a front that spreads and slows, each wave
// weaker than the one ahead, all of it settling over three seconds. The surface's slope
// bends the colours beneath (the returned offset); its crests catch light (ring).
vec2 wave(vec2 px, vec4 r, inout float ring) {
  const float life = 3.0;
  float age = clock - r.z;
  if (r.w <= 0.0 || age < 0.0 || age > life) return vec2(0.0);
  vec2 d = px - r.xy;
  float dist = length(d);
  float front = 620.0 * sqrt(age) + 120.0 * age;
  float behind = front - dist;
  float wavelength = 70.0 + 50.0 * age;
  float train = behind > 0.0 ? exp(-behind / (wavelength * 2.2)) : exp(-pow(behind / 30.0, 2.0));
  // Spreading thins it, and it settles as it ages.
  float env = train * pow(1.0 - age / life, 2.0) * inversesqrt(1.0 + dist / 160.0) * r.w;
  float phase = behind / wavelength * 6.2831853;
  ring += max(cos(phase), 0.0) * env;
  return d / max(dist, 1.0) * sin(phase) * env * 34.0;
}

void main() {
  vec2 px = qt_TexCoord0 * stageSize;
  float ring = 0.0;
  px += wave(px, r0, ring) + wave(px, r1, ring) + wave(px, r2, ring) + wave(px, r3, ring);

  vec2 p = px / stageSize.y * 1.1;
  float t = time * 0.045;
  vec2 q = vec2(fbm(p + vec2(t, 0.0)), fbm(p + vec2(5.2, 1.3) - t));
  vec2 r = vec2(fbm(p * 1.3 + 2.2 * q + vec2(1.7, 9.2) + 1.5 * t),
                fbm(p * 1.3 + 2.2 * q + vec2(8.3, 2.8) - t));
  float f = fbm(p * 1.1 + 2.6 * r);

  vec3 col = base.rgb;
  float bandA = smoothstep(0.25, 0.85, f) * clamp(length(q) * 0.9, 0.0, 1.0);
  float bandB = smoothstep(0.45, 0.95, r.y) * smoothstep(0.3, 0.8, f);
  col = mix(col, colorA.rgb, bandA * 0.85);
  col = mix(col, colorB.rgb, bandB * 0.7);
  col += colorC.rgb * pow(clamp(f * r.x * 1.6, 0.0, 1.0), 5.0) * 0.9;
  // Darker towards the bottom, where most labels sit.
  col *= mix(1.0, 0.7, qt_TexCoord0.y);
  col = mix(base.rgb, col, intensity);
  col += mix(colorC.rgb, vec3(1.0), 0.3) * ring * 0.22;

  float a = clamp(alpha + (bandA + bandB) * intensity * 0.3 + ring * 0.15, 0.0, 1.0);
  fragColor = vec4(col * a, a) * qt_Opacity;
}
