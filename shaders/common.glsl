// Shared helpers, pasted into each shader by build.sh (qsb has no #include).
float hash12(vec2 p) {
  vec3 p3 = fract(vec3(p.xyx) * 0.1031);
  p3 += dot(p3, p3.yzx + 33.33);
  return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  vec2 u = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
             mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
  float v = 0.0;
  float a = 0.5;
  mat2 m = mat2(1.6, 1.2, -1.2, 1.6);
  for (int i = 0; i < 5; i++) {
    v += a * vnoise(p);
    p = m * p;
    a *= 0.5;
  }
  return v;
}

// Signed distance to a box of half-size b with corner radius r, centred on the origin.
// The corners are squircles (superellipses) rather than quarter circles: the curve eases
// out of each straight side instead of starting abruptly, as on Apple's icons. r is
// stretched so a corner sits about as far in as a circular one of radius r would.
float sdRoundBox(vec2 p, vec2 b, float r) {
  const float n = 3.2;
  r = min(r * 1.4, min(b.x, b.y));
  vec2 q = abs(p) - b + r;
  vec2 m = max(q, 0.0) / max(r, 1e-4);
  float corner = pow(pow(m.x, n) + pow(m.y, n), 1.0 / n) * r;
  return min(max(q.x, q.y), 0.0) + corner - r;
}
