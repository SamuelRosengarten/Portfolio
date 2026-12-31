#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

// Lights the pixel stage. It runs at the stage's own size, so every light,
// shadow and highlight is worked out once per art pixel and stays as crisp
// as the art.
//
// uStage holds two pictures: colour in the top half, and the surface under
// it (red, green: which way it faces; blue: gloss below half, glow above).
// The result is laid out the same way: the lit scene on top, as the square
// root of a quarter so it can run past white, and under it a blur of
// whatever glows, for the bloom.

const int MAX_LIGHTS = 24;

uniform vec2 uSize;        // the stage, px
uniform float uTime;
uniform vec4 uAmbient;     // rgb linear, w: how wet the ground is
uniform vec4 uLevel;       // xy: camera in tiles, z: px per tile, w: 1 with a level
uniform vec2 uMap;         // level size, tiles
uniform float uCount;
uniform vec4 uLight[MAX_LIGHTS];   // xy px, z radius px, w height px
uniform vec4 uTint[MAX_LIGHTS];    // rgb linear with power, w: 1 casts shadows
uniform sampler2D uStage;
uniform sampler2D uBaked;  // the level's own light, square root of a quarter
uniform sampler2D uLean;   // where it comes from
uniform sampler2D uField;  // red: distance to a wall

out vec4 fragColor;

vec4 colour(vec2 p) {
  p = clamp(p, vec2(0.5), uSize - 0.5);
  return texture(uStage, p / vec2(uSize.x, uSize.y * 2.0));
}

vec4 matter(vec2 p) {
  p = clamp(p, vec2(0.5), uSize - 0.5);
  return texture(uStage, (p + vec2(0.0, uSize.y)) / vec2(uSize.x, uSize.y * 2.0));
}

vec2 tileAt(vec2 p) { return uLevel.xy + p / uLevel.z; }

float wall(vec2 p) { return (texture(uField, tileAt(p) / uMap).r - 0.5) * 6.0 * uLevel.z; }

// A walk toward the lamp through the distance field; the closest shave
// gives the soft edge, wider the further the wall is from what it shades.
float shadow(vec2 from, vec2 to) {
  vec2 d = to - from;
  float len = length(d);
  if (len < 3.0) return 1.0;
  d /= len;
  float t = 2.0;
  float s = 1.0;
  for (int i = 0; i < 12; i++) {
    if (t >= len - 2.0) break;
    float h = wall(from + d * t);
    s = min(s, 0.5 + 0.5 * h / (0.12 * t + 0.6));
    if (s < 0.0) return 0.0;
    t += clamp(h, 2.0, 20.0);
  }
  s = clamp(s, 0.0, 1.0);
  return s * s * (3.0 - 2.0 * s);
}

vec3 lit(vec2 p) {
  vec4 c = colour(p);
  vec4 m = matter(p);
  vec3 albedo = c.rgb * c.rgb;
  float glow = max(0.0, m.b - 0.5) * 2.0;
  if (glow > 0.02) return albedo * mix(0.8, 1.7, glow);

  vec3 n = vec3(m.rg * 2.0 - 1.0, 0.0);
  n.z = sqrt(max(0.05, 1.0 - dot(n.xy, n.xy)));
  float gloss = min(1.0, m.b * 2.04);
  float metal = smoothstep(0.5, 0.75, gloss);
  float rough = 1.0 - gloss;
  // We look down at the floor from the south.
  vec3 v = vec3(0.0, 0.5, 0.866);

  vec3 sum = uAmbient.rgb * (0.7 + 0.3 * n.z - 0.25 * n.y);
  vec3 spec = vec3(0.0);
  // Polished things wear a clear coat: a second, tighter highlight over the
  // first.
  float coat = smoothstep(0.55, 0.85, gloss) * 0.35;
  // Less of the room's light finds its way in close to a wall.
  float open = 1.0;
  if (uLevel.w > 0.5) {
    float near = wall(p);
    if (near > 0.0) open = mix(0.62, 1.0, smoothstep(0.0, 14.0, near));
  }
  sum *= open;
  float power = mix(6.0, 60.0, gloss * gloss);

  if (uLevel.w > 0.5) {
    vec2 at = tileAt(p) / uMap;
    vec3 b = texture(uBaked, at).rgb;
    float f = sin(at.x * 41.0 + uTime * 5.1) * sin(at.y * 37.0 - uTime * 3.7);
    b = b * b * 4.0 * (1.0 + 0.06 * f);
    vec4 lean = texture(uLean, at);
    vec3 l = normalize(vec3(lean.rg * 2.0 - 1.0, 0.45));
    float facing = max(dot(n, l), 0.0) / max(l.z, 0.3);
    sum += b * mix(1.0, min(facing, 2.0), lean.b * 0.85) * mix(1.0, open, 0.6);
    spec += b * pow(max(dot(n, normalize(l + v)), 0.0), power) * lean.b;
  }

  for (int i = 0; i < MAX_LIGHTS; i++) {
    if (float(i) >= uCount) break;
    vec4 L = uLight[i];
    vec3 d = vec3(L.xy - p, L.w);
    float k = max(0.0, 1.0 - dot(d.xy, d.xy) / (L.z * L.z));
    if (k <= 0.0) continue;
    k *= k;
    if (uTint[i].w > 0.5 && uLevel.w > 0.5) k *= shadow(p, L.xy);
    vec3 l = normalize(d);
    // Light wraps a little round the edge, as it does through skin and wax.
    float diff = max(0.0, (dot(n, l) + 0.25) / 1.25);
    sum += uTint[i].rgb * k * diff;
    float hit = max(dot(n, normalize(l + v)), 0.0);
    spec += uTint[i].rgb * k * (pow(hit, power) + coat * pow(hit, 140.0));
  }

  // Fresnel: everything shines more at a glance.
  float edge = pow(1.0 - max(dot(n, v), 0.0), 4.0);
  vec3 f0 = mix(vec3(0.04), albedo * 1.4 + 0.1, metal);
  vec3 f = f0 + (1.0 - f0) * edge * (1.0 - rough * 0.8);
  vec3 col = albedo * sum * (1.0 - metal * 0.55);
  col += spec * f * mix(0.6, 5.0, gloss * gloss);

  // What metal and ice see around them: the lit room above, dark below.
  if (gloss > 0.3) {
    vec3 r = reflect(-v, n);
    vec3 room = sum * (0.35 + 0.65 * smoothstep(-0.3, 0.8, -r.y));
    col += room * f * (gloss - 0.3) * 1.2;
  }

  // Standing water and ice mirror what stands behind them. The floor marks
  // them by a gloss just under metal's.
  float wet = step(0.40, gloss) * step(gloss, 0.52) * uAmbient.w;
  if (wet > 0.0) {
    float wave = sin(p.y * 0.9 + uTime * 2.2) + sin(p.x * 0.35 - uTime * 1.3);
    vec2 q = p + vec2(floor(wave * 0.7 + 0.5), -18.0);
    vec4 seen = colour(q);
    float shine = max(0.0, matter(q).b - 0.5) * 2.0;
    col = mix(col, seen.rgb * seen.rgb * (sum * 1.1 + shine * 2.0) + sum * 0.012,
              wet * (0.55 + 0.35 * edge));
  }
  return col;
}

// Whatever glows near a point, thinning with distance.
vec3 halo(vec2 p) {
  vec3 sum = vec3(0.0);
  float w = 0.0;
  for (int i = 0; i < 28; i++) {
    float a = float(i) * 2.39996;
    float r = sqrt(float(i) + 0.5) * 2.7;
    vec2 q = p + vec2(cos(a), sin(a)) * r;
    float k = exp(-r * r * 0.012);
    float g = max(0.0, matter(q).b - 0.5) * 2.0;
    if (q.x < 0.0 || q.y < 0.0 || q.x > uSize.x || q.y > uSize.y) g = 0.0;
    vec3 c = colour(q).rgb;
    sum += c * c * g * k;
    w += k;
  }
  return sum / w * 1.6;
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec3 c = p.y < uSize.y ? lit(floor(p) + 0.5)
                         : halo(floor(p) + 0.5 - vec2(0.0, uSize.y));
  fragColor = vec4(sqrt(clamp(c * 0.25, 0.0, 1.0)), 1.0);
}
