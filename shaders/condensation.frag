#version 440
// Condensation on the panel's glass, drawn over everything (Condensation.qml). Tiny beads
// form, grow and evaporate; now and then a big drop gathers and runs down in fits and
// starts, wiping a clear trail that leaves a few beads behind and slowly fogs over again.
// Each drop darkens at its rim, catches a glint of light near its top, and gathers light
// in a crescent at its bottom; between them a faint film of fog. `flow` is the effects'
// slow clock, so `motion` sets the pace and the drops hold still in eco.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
  mat4 qt_Matrix;
  float qt_Opacity;
  vec2 stageSize;
  float flow;
  vec4 colorA;
  vec4 colorC;
};

#include "common.glsl"

// The drop nearest the eye so far: how much of the pixel it covers, and its surface normal.
struct Drop {
  float mask;
  vec3 n;
};

// A round drop of radius r, d from its centre, `keep` of it showing. Squash > 1 makes it
// taller than wide.
void lens(vec2 d, float r, float squash, float keep, inout Drop drop) {
  if (r < 0.8 || keep <= 0.0) return;
  vec2 q = vec2(d.x, d.y / squash) / r;
  float l = length(q);
  if (l >= 1.0) return;
  float m = smoothstep(1.0, 1.0 - 1.6 / r, l) * keep;
  if (m <= drop.mask) return;
  drop.mask = m;
  drop.n = vec3(q, sqrt(max(1.0 - l * l, 0.0)));
}

// A layer of beads in a grid of `cell` pixels: in about `density` of the cells a bead
// appears, grows over a `life` of seconds and evaporates, and another forms elsewhere.
void beads(vec2 px, float cell, float rmin, float rmax, float density, float life, float seed,
           float keep, inout Drop drop) {
  vec2 id = floor(px / cell);
  float cycle = flow / life + hash12(id + seed);
  float gen = floor(cycle);
  float age = fract(cycle);
  vec2 h = id + seed + gen * 17.31;
  if (hash12(h + 3.1) > density) return;
  float grown = sqrt(smoothstep(0.0, 0.6, age)) * (1.0 - smoothstep(0.86, 1.0, age));
  float r = mix(rmin, rmax, pow(hash12(h + 7.7), 2.0)) * grown;
  float margin = rmax + 1.0;
  vec2 centre = id * cell + margin + vec2(hash12(h + 1.3), hash12(h + 5.9)) * (cell - 2.0 * margin);
  lens(px - centre, r, 1.0, keep, drop);
}

// Runs: the panel is cut into columns, and in some of them each cycle a big drop runs down.
const float columnWidth = 230.0;

// Where a run's path is across, at height y: it wanders as water does.
float pathX(float column, float gen, float y) {
  float h = hash12(vec2(column, gen) + 4.4);
  return (column + 0.5) * columnWidth + (h - 0.5) * (columnWidth - 110.0)
       + sin(y * 0.017 + gen * 3.1 + h * 6.0) * 11.0 + sin(y * 0.049 + h * 2.0) * 4.0;
}

// Draws the run over px, if there is one, and returns how clear it has wiped the glass there.
float run(vec2 px, inout Drop drop) {
  float column = floor(px.x / columnWidth);
  float h = hash12(vec2(column, 91.7));
  float period = mix(20.0, 38.0, h);
  float cycle = flow / period + h * 7.0;
  float gen = floor(cycle);
  float age = fract(cycle);
  if (hash12(vec2(column, gen) + 13.1) > 0.4) return 0.0;

  // It runs in the first 70% of the cycle, in six fits: a pause, then a slide.
  const float steps = 6.0;
  float s = clamp(age / 0.7, 0.0, 1.0) * steps;
  float g = (floor(s) + smoothstep(0.55, 1.0, fract(s))) / steps;
  float R = mix(12.0, 18.0, hash12(vec2(column, gen) + 2.2));
  float y = mix(-2.0 * R, stageSize.y + 3.0 * R, g);

  // The trail above it, fading with distance and fogging over once the drop has gone.
  float above = y - px.y;
  float fade = exp(-max(above, 0.0) / 520.0) * (1.0 - smoothstep(0.72, 1.0, age));
  float dx = abs(px.x - pathX(column, gen, px.y));
  float clear = above > 0.0 ? smoothstep(R * 1.15, R * 0.55, dx) * fade : 0.0;

  // A few beads left behind in the trail.
  const float beadCell = 28.0;
  float bead = floor(px.y / beadCell);
  vec2 bh = vec2(column * 13.0 + bead, gen);
  float by = (bead + 0.5) * beadCell + (hash12(bh + 1.1) - 0.5) * 10.0;
  if (hash12(bh) < 0.55 && by < y - R * 1.5) {
    float bx = pathX(column, gen, by) + (hash12(bh + 2.7) - 0.5) * R * 0.6;
    float br = mix(2.5, 5.5, hash12(bh + 3.3)) * smoothstep(0.08, 0.35, fade);
    lens(px - vec2(bx, by), br, 1.1, 1.0, drop);
  }

  // The drop itself, a little taller than wide, with a tail drawn up behind it.
  vec2 d = px - vec2(pathX(column, gen, y), y);
  lens(d, R, d.y < 0.0 ? 1.35 : 1.0, 1.0, drop);
  return clear;
}

void main() {
  vec2 px = qt_TexCoord0 * stageSize;

  Drop drop = Drop(0.0, vec3(0.0, 0.0, 1.0));
  float clear = run(px, drop);
  float fogged = 1.0 - clear;
  beads(px, 64.0, 5.0, 13.0, 0.5, 70.0, 0.0, fogged, drop);
  beads(px, 23.0, 1.5, 5.0, 0.7, 45.0, 37.0, fogged, drop);

  // A film of fog, thicker in patches, that the runs wipe away.
  vec3 light = mix(vec3(1.0), colorA.rgb, 0.5);
  float fog = (0.025 + 0.035 * vnoise(px / 170.0 + flow * 0.01)) * fogged;
  vec4 col = vec4(light * fog, fog);

  if (drop.mask > 0.0) {
    float rim = smoothstep(0.45, 1.0, length(drop.n.xy));
    // Shadowed along its top edge, where it bends light away; lit through its middle.
    float shade = rim * (0.22 + 0.3 * smoothstep(0.6, -0.6, drop.n.y));
    float glint = pow(max(dot(drop.n, normalize(vec3(-0.35, -0.55, 0.75))), 0.0), 50.0);
    float pool = rim * smoothstep(0.15, 0.9, drop.n.y) * 0.45;
    vec3 lit = mix(vec3(1.0), colorC.rgb, 0.35) * glint * 0.9 + colorC.rgb * pool + light * 0.05;
    float litA = clamp(glint * 0.9 + pool + 0.05, 0.0, 1.0);
    // Shadow first, then the light on top of it.
    vec4 d = vec4(0.0, 0.0, 0.0, shade);
    d = vec4(lit, litA) + d * (1.0 - litA);
    col = mix(col, d, drop.mask);
  }

  fragColor = col * qt_Opacity;
}
