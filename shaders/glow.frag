#version 440
// A soft halo of light around a rounded box, drawn only outside it, so a see-through box
// isn't tinted from behind. The item is the box plus `margin` on every side.
// It has no clock: it is drawn again only when its box or strength changes.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
  mat4 qt_Matrix;
  float qt_Opacity;
  vec2 boxSize;
  float margin;
  float radius;
  vec4 color;
  float strength;
};

// Signed distance to a box of half-size b with corner radius r, centred on the origin.
float sdRoundBox(vec2 p, vec2 b, float r) {
  r = min(r, min(b.x, b.y));
  vec2 q = abs(p) - b + r;
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

void main() {
  vec2 p = qt_TexCoord0 * (boxSize + 2.0 * margin) - margin;
  vec2 c = boxSize * 0.5;
  float d = sdRoundBox(p - c, c, radius);
  // Bright against the edge, fading over about a centimetre.
  float a = exp(-max(d, 0.0) / 14.0) * strength * 0.45 * smoothstep(-1.0, 1.0, d);
  // Fades out before the item's edge, so it never ends in a hard line.
  a *= 1.0 - smoothstep(margin * 0.75, margin, d);
  // Premultiplied, as Qt and the compositor expect: colour never brighter than alpha.
  fragColor = vec4(color.rgb * a, a) * qt_Opacity;
}
