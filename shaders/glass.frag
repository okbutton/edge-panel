#version 440
// A pane of glass over the aurora: the backdrop behind it, blurred, magnified slightly and
// bent near the rounded edge, tinted with the skin's surface colour, lit from above, with a
// border that can glow and a burst of light where it was touched.
// The item is the box plus `margin` on every side, for the glow and shadow.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
  mat4 qt_Matrix;
  float qt_Opacity;
  vec2 boxSize;
  float margin;
  vec2 origin;      // the box's top-left in stage pixels
  vec2 stageSize;
  float radius;
  float borderWidth;
  vec4 tint;
  float tintAmount;
  vec4 edge;
  vec4 glowColor;
  float glow;
  float held;
  vec2 pressAt;     // in box pixels
  float pressAge;   // 0 to 1 after a touch
  float time;
  float glassOn;
  float shadowOn;
  float part;       // 0 everything, 1 the glass only, 2 the glow and shadow only
};
layout(binding = 1) uniform sampler2D backdrop;

#include "common.glsl"

vec4 blurred(vec2 uv) {
  vec2 s = 3.0 / stageSize * vec2(4.0, 4.0);
  vec4 c = texture(backdrop, uv) * 0.2;
  c += texture(backdrop, uv + vec2(s.x, 0.0)) * 0.1;
  c += texture(backdrop, uv - vec2(s.x, 0.0)) * 0.1;
  c += texture(backdrop, uv + vec2(0.0, s.y)) * 0.1;
  c += texture(backdrop, uv - vec2(0.0, s.y)) * 0.1;
  c += texture(backdrop, uv + s) * 0.1;
  c += texture(backdrop, uv - s) * 0.1;
  c += texture(backdrop, uv + vec2(s.x, -s.y)) * 0.1;
  c += texture(backdrop, uv + vec2(-s.x, s.y)) * 0.1;
  return c;
}

void main() {
  vec2 full = boxSize + 2.0 * margin;
  vec2 p = qt_TexCoord0 * full - margin;          // box pixels
  vec2 c = boxSize * 0.5;
  float d = sdRoundBox(p - c, c, radius);

  // Outside the box: a soft shadow below and the glow around it.
  vec4 outside = vec4(0.0);
  float ds = sdRoundBox(p - c - vec2(0.0, 10.0), c, radius);
  float shadow = exp(-max(ds, 0.0) / 14.0) * 0.32 * shadowOn * smoothstep(-2.0, 2.0, d);
  // Both fade out before the item's edge, so neither ends in a hard line. The shadow sits
  // 10 px lower, so it has that much less room below.
  shadow *= 1.0 - smoothstep((margin - 10.0) * 0.5, margin - 10.0, ds);
  outside = vec4(0.0, 0.0, 0.0, shadow);
  float halo = exp(-max(d, 0.0) / 14.0) * glow * 0.55 * smoothstep(-1.0, 1.0, d);
  halo *= 1.0 - smoothstep(margin * 0.5, margin, d);
  // Brighter than its alpha on purpose: the halo adds light to whatever is behind it.
  outside = vec4(glowColor.rgb * halo, halo * 0.6) + outside * (1.0 - halo * 0.6);
  if (part > 1.5) {
    fragColor = outside * qt_Opacity;
    return;
  }
  if (part > 0.5) outside = vec4(0.0);

  float inside = 1.0 - smoothstep(-0.75, 0.75, d);
  if (inside <= 0.0) {
    fragColor = outside * qt_Opacity;
    return;
  }

  // The surface's slope: flat in the middle, curving away within `rim` of the edge.
  float e = 1.0;
  vec2 grad = vec2(sdRoundBox(p - c + vec2(e, 0.0), c, radius) - sdRoundBox(p - c - vec2(e, 0.0), c, radius),
                   sdRoundBox(p - c + vec2(0.0, e), c, radius) - sdRoundBox(p - c - vec2(0.0, e), c, radius));
  vec2 n = grad / max(length(grad), 1e-4);
  float rim = clamp(min(radius * 1.4 + 10.0, min(c.x, c.y)), 4.0, 40.0);
  float bend = pow(1.0 - clamp(-d / rim, 0.0, 1.0), 2.0);

  vec2 q = c + (p - c) * 0.93 - n * bend * 26.0;
  vec4 behind = blurred((origin + q) / stageSize) * glassOn;

  float k = tintAmount + held * 0.12;
  vec4 col = behind * (1.0 - k) + vec4(tint.rgb, 1.0) * k;

  // Light from above: a sheen across the top and a bright lip on the upper rim.
  float sheen = pow(1.0 - clamp(p.y / max(boxSize.y, 1.0), 0.0, 1.0), 3.0) * 0.07;
  float lip = pow(bend, 3.0) * max(dot(n, normalize(vec2(-0.35, -1.0))), 0.0) * 0.35;
  float under = pow(bend, 3.0) * max(dot(n, vec2(0.0, 1.0)), 0.0) * 0.12;
  col.rgb += vec3(sheen + lip) * col.a;
  col.rgb *= 1.0 - under;

  // The border, glowing and turning when lit.
  float bw = max(borderWidth, 0.0);
  float line = bw > 0.0 ? 1.0 - smoothstep(bw * 0.5 - 0.6, bw * 0.5 + 0.6, abs(d + bw * 0.5)) : 0.0;
  float ang = atan(p.y - c.y, p.x - c.x);
  float sweep = 0.55 + 0.45 * sin(ang * 2.0 - time * 2.4);
  vec3 border = mix(edge.rgb, glowColor.rgb * (1.0 + 0.6 * sweep), glow);
  float lineA = line * mix(edge.a * 0.8, 1.0, glow);
  col = vec4(border * lineA, lineA) + col * (1.0 - lineA);
  // Inner glow along the edge when lit.
  col.rgb += glowColor.rgb * exp(d / 10.0) * glow * 0.35 * col.a;

  // Where it was touched: soft ripples spreading through the glass like water, no flash.
  if (pressAge < 1.0) {
    float r = length(p - pressAt);
    float front = (1.0 - pow(1.0 - pressAge, 2.2)) * length(boxSize) * 0.9;
    float behind = front - r;
    float wavelength = 28.0 + 24.0 * pressAge;
    float train = behind > 0.0 ? exp(-behind / (wavelength * 1.6)) : exp(-pow(behind / 6.0, 2.0));
    float h = sin(behind / wavelength * 6.2831853) * train * pow(1.0 - pressAge, 1.6) * smoothstep(0.0, 18.0, r);
    col.rgb += glowColor.rgb * max(h, 0.0) * 0.3 * col.a;
    col.rgb *= 1.0 - max(-h, 0.0) * 0.12;
  }
  col.rgb += glowColor.rgb * held * exp(-length(p - pressAt) / 180.0) * 0.25 * col.a;

  vec4 body = col * inside;
  fragColor = (body + outside * (1.0 - body.a)) * qt_Opacity;
}
