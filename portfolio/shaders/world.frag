#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

// The dungeon itself, in one full-screen pass: lit floor, wall faces, wall
// tops and whatever lies beyond the walls.
//
// The canvas is set up so local coordinates are world pixels; everything
// below works in tiles. The torches, braziers and portals never move, so
// their light, shadows included, is baked once per level into a small map
// (see world_shade.dart), along with the direction it mostly comes from.
// Only the lamp and the short-lived lights of a fight are worked out here.
//
// Light is added up in linear space and brought back at the end.

const int MAX_DYN = 12;
const int RINGS = 3;
// How far up the screen a wall's face reaches, in tiles.
const float FACE = 1.5;

uniform vec2 uMap;         // level size, tiles
uniform float uTile;       // pixels per tile
uniform float uTime;
uniform float uRealm;      // 0 hub, 1 synapse, 2 centuries, 3 canada, 4 alef
uniform float uQuality;    // 1 full, 0 for slow machines
uniform float uFloorSpan;  // tiles one repeat of the floor covers
uniform float uWallSpan;   // and of the wall, along it
uniform vec3 uAccent;      // the realm's colour, linear
uniform vec3 uAmbient;     // light everywhere, linear
uniform vec4 uCarpet;      // left, top, right, bottom; empty when right <= left
uniform vec4 uLamp;        // xy, z radius, w strength: warm, casts shadows
uniform vec4 uHero;        // xy, z radius, w strength: plain light to see by
uniform vec4 uRing[RINGS]; // xy, z radius, w glow: the inlay in each chamber
uniform float uDynCount;
uniform vec4 uDyn[MAX_DYN];      // xy, z 1 / radius^2, w height
uniform vec4 uDynColor[MAX_DYN]; // rgb linear, strength included
uniform sampler2D uGrid;   // one pixel per tile, red: floor
uniform sampler2D uField;  // red: distance to a wall or pillar, green: to a room
uniform sampler2D uLight;  // baked light, square root of a quarter
uniform sampler2D uDir;    // red, green: where it comes from, blue: how much so
uniform sampler2D uFloor;
uniform sampler2D uFloorH;
uniform sampler2D uWall;
uniform sampler2D uWallH;
uniform sampler2D uNoise;  // red: cloud, green: cracks, blue: ridges

out vec4 fragColor;

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

vec3 noise(vec2 p) { return texture(uNoise, fract(p)).rgb; }

float open(vec2 cell) {
  if (cell.x < 0.0 || cell.y < 0.0 || cell.x >= uMap.x || cell.y >= uMap.y) {
    return 0.0;
  }
  return texture(uGrid, (cell + 0.5) / uMap).r;
}

// Signed distance to the nearest wall or pillar, in tiles.
float wallDist(vec2 p) { return (texture(uField, p / uMap).r - 0.5) * 6.0; }

vec3 bakedLight(vec2 p) {
  vec3 l = texture(uLight, p / uMap).rgb;
  // Fire breathes: slow waves crossing the level, so no two torches pulse
  // together.
  float f = sin(p.x * 0.9 + uTime * 5.1) * sin(p.y * 0.8 - uTime * 3.7);
  return l * l * 4.0 * (1.0 + 0.07 * f);
}

// How much of the lamp reaches a point: a walk toward it through the
// distance field, the closest shave giving the soft edge.
float lampShadow(vec2 from, vec2 to) {
  vec2 d = to - from;
  float len = length(d);
  if (len < 0.1) return 1.0;
  d /= len;
  float t = 0.12;
  float s = 1.0;
  for (int i = 0; i < 10; i++) {
    if (t >= len - 0.05) break;
    float h = wallDist(from + d * t);
    s = min(s, 0.5 + 0.5 * h / (0.10 * t + 0.03));
    if (s < 0.0) break;
    t += clamp(h, 0.13, 1.2);
  }
  s = clamp(s, 0.0, 1.0);
  return s * s * (3.0 - 2.0 * s);
}

// Everything a surface needs to be lit. Both floor and wall faces are
// described in their own flat space: x along the screen, y down it, z out
// of the surface.
struct Surface {
  vec3 albedo;
  vec3 normal;
  float gloss;     // 0 dull to 1 wet
  float metal;     // tints the shine
  float occlusion;
  vec3 emit;
};

vec3 shine(Surface s, vec3 l, vec3 v) {
  vec3 h = normalize(l + v);
  float power = mix(10.0, 90.0, s.gloss);
  float k = pow(max(dot(s.normal, h), 0.0), power) * mix(0.04, 1.5, s.gloss * s.gloss);
  return mix(vec3(k), s.albedo * k * 3.5, s.metal);
}

// [at] is where the light is looked up on the baked map; [up] is how high on
// a wall the point is, or below zero on the floor; [base] is that wall's foot.
vec3 lit(Surface s, vec2 at, vec2 p, float up, float base) {
  bool wall = up >= 0.0;
  vec3 v = wall ? normalize(vec3(0.0, -0.55, 0.83)) : normalize(vec3(0.0, 0.55, 0.83));

  vec3 baked = bakedLight(at);
  vec4 dir = texture(uDir, at / uMap);
  vec3 l = normalize(vec3(dir.rg * 2.0 - 1.0, 0.42));
  float facing = max(dot(s.normal, l), 0.0) / max(l.z, 0.25);
  vec3 sum = baked * mix(1.0, min(facing, 2.4), dir.b * 0.9);
  vec3 spec = baked * shine(s, l, v) * dir.b;

  // The lamp by the hero's side.
  vec3 to = wall ? vec3(uLamp.x - p.x, up - 0.9, uLamp.y - base + 0.4)
                 : vec3(uLamp.xy - p, 0.75);
  float k = max(0.0, 1.0 - dot(to, to) / (uLamp.z * uLamp.z));
  if (k > 0.004) {
    float sh = uQuality > 0.5 ? lampShadow(wall ? vec2(p.x, base + 0.12) : p, uLamp.xy) : 1.0;
    vec3 ld = normalize(to);
    vec3 c = vec3(1.0, 0.60, 0.26) * uLamp.w * k * k * sh;
    sum += c * max(dot(s.normal, ld), 0.0);
    spec += c * shine(s, ld, v);
  }
  to = wall ? vec3(uHero.x - p.x, up - 0.7, uHero.y - base + 0.8)
            : vec3(uHero.xy - p, 1.6);
  k = max(0.0, 1.0 - dot(to, to) / (uHero.z * uHero.z));
  sum += vec3(0.72, 0.80, 1.0) * uHero.w * k * k * max(dot(s.normal, normalize(to)), 0.0);

  for (int i = 0; i < MAX_DYN; i++) {
    if (float(i) >= uDynCount) break;
    vec4 d = uDyn[i];
    to = wall ? vec3(d.x - p.x, up - d.w, d.y - base + 0.2) : vec3(d.xy - p, d.w);
    k = max(0.0, 1.0 - dot(to, to) * d.z);
    if (k <= 0.0) continue;
    vec3 ld = normalize(to);
    vec3 c = uDynColor[i].rgb * k * k;
    sum += c * (0.25 + 0.95 * max(dot(s.normal, ld), 0.0));
    spec += c * shine(s, ld, v);
  }

  vec3 ambient = uAmbient * (0.75 + 0.25 * s.normal.z);
  return (s.albedo * (sum + ambient) + spec) * s.occlusion + s.emit;
}

float band(float x, float at, float width, float soft) {
  return 1.0 - smoothstep(width, width + soft, abs(x - at));
}

// The inlaid circle in the middle of a room: brass in the hub, glowing in
// the realms. x is how much inlay covers the point, y how much of it glows.
vec2 inlay(vec2 p, vec4 ring) {
  vec2 q = p - ring.xy;
  float r = length(q) / ring.z;
  if (r > 1.1) return vec2(0.0);
  float px = 1.4 / (uTile * ring.z);
  float a = atan(q.y, q.x);
  float w = uRealm < 0.5 ? 0.006 : 0.0035;
  float m = max(band(r, 1.0, w, px), band(r, 0.93, w * 0.5, px));
  m = max(m, band(r, 0.52, w, px));
  // Hour marks, long and short.
  float ticks = fract(a * 3.8197 + 0.5) - 0.5;
  float tw = 0.02 / max(r, 0.2);
  m = max(m, (1.0 - smoothstep(tw * 0.7, tw * 0.7 + px * 3.0, abs(ticks) * 0.6)) *
             step(0.93, r) * step(r, 1.0));
  // An eight-pointed star between the circles.
  for (int i = 0; i < 2; i++) {
    float turn = float(i) * 0.7854 + (uRealm > 0.5 ? uTime * 0.03 : 0.0);
    vec2 c = vec2(cos(turn), sin(turn));
    vec2 b = abs(vec2(q.x * c.x + q.y * c.y, -q.x * c.y + q.y * c.x)) / ring.z;
    m = max(m, band(max(b.x, b.y), 0.655, w * 0.7, px) * step(0.52, r));
  }
  float sweep = 0.55 + 0.45 * sin(a * 2.0 - uTime * 1.3 + r * 7.0);
  return vec2(m, m * sweep);
}

Surface floorAt(vec2 p) {
  Surface s;
  vec2 uv = p / uFloorSpan;
  float e = 1.0 / (128.0 * uFloorSpan);
  vec3 tex = texture(uFloor, fract(uv)).rgb;
  float h = texture(uFloorH, fract(uv)).r;
  float hx = texture(uFloorH, fract(uv + vec2(e, 0.0))).r;
  float hy = texture(uFloorH, fract(uv + vec2(0.0, e))).r;
  vec3 broad = noise(p * 0.047);
  vec3 grime = noise(p * vec2(0.13, 0.121) + 0.37);

  s.albedo = tex * tex * (0.75 + 0.6 * broad.r);
  s.metal = 0.0;
  s.emit = vec3(0.0);
  float relief = 2.7;
  // Damp gathers in the low places.
  float wet = smoothstep(0.66, 0.92, broad.r * 0.75 + grime.r * 0.35 - h * 0.16);
  s.gloss = 0.16 + 0.16 * h;
  float d = wallDist(p);

  if (uRealm < 0.5) {
    s.albedo *= vec3(1.0, 0.92, 0.86);
    wet *= 0.8;
  } else if (uRealm < 1.5) {
    // Synapse: traces etched in the stone, with signals running along them.
    s.albedo *= vec3(0.80, 0.78, 1.10);
    vec2 q = p * 2.0;
    vec2 id = floor(q);
    vec2 f = fract(q) - 0.5;
    float r = hash(id);
    float lane = step(0.45, noise(floor(p * 0.5) * 0.171).r);
    float line = r < 0.42 ? abs(f.y) : abs(f.x);
    float along = r < 0.42 ? q.x : q.y;
    float seed = r < 0.42 ? id.y : id.x;
    float node = abs(length(f) - 0.16);
    float g = r > 0.84 ? min(node, 1.0) : line;
    float trace = (1.0 - smoothstep(0.02, 0.055, g)) * lane;
    float pulse = pow(0.5 + 0.5 * sin(along * 0.9 - uTime * 2.6 + seed * 2.4), 14.0);
    s.albedo *= 1.0 - 0.5 * trace;
    s.emit += uAccent * trace * (0.10 + 1.5 * pulse);
    s.emit += uAccent * (1.0 - smoothstep(0.0, 0.28, g)) * lane * pulse * 0.10;
  } else if (uRealm < 2.5) {
    // Shared Centuries: old sandstone under a night sky, gold dust in it.
    s.albedo *= vec3(0.86, 0.95, 1.12);
    vec2 g = p * 5.0;
    float star = hash(floor(g));
    float pt = length(fract(g) - 0.5);
    s.emit += vec3(1.0, 0.78, 0.38) * step(0.955, star) *
        (1.0 - smoothstep(0.03, 0.10, pt)) *
        (0.35 + 0.65 * sin(uTime * 1.7 + star * 400.0));
  } else if (uRealm < 3.5) {
    // Across Canada: snow drifted against the walls, ice between.
    float drift = smoothstep(0.50, 0.78,
        broad.r * 0.55 + grime.r * 0.35 + 0.34 * (1.0 - smoothstep(0.0, 2.0, d)) + h * 0.10);
    vec3 snow = vec3(0.62, 0.72, 0.86) * (0.8 + 0.2 * grime.b);
    s.albedo = mix(s.albedo * vec3(0.72, 0.92, 1.15), snow, drift);
    relief = mix(relief, 1.6, drift);
    wet = mix(wet + 0.22, 0.0, drift);
    s.gloss = mix(s.gloss, 0.12, drift);
    vec2 g = p * 26.0;
    float spark = step(0.985, hash(floor(g) + floor(uTime * 1.5) * 0.01));
    s.emit += vec3(0.7, 0.85, 1.0) * spark * drift * 0.35;
  } else {
    // Alef Delve: baked earth split by seams that still burn.
    s.albedo *= vec3(1.08, 0.88, 0.72);
    wet *= 0.0;
    vec3 seam = noise(p * 0.085 + 0.13);
    float mask = smoothstep(0.52, 0.80, noise(p * 0.036 + 0.6).r);
    float crack = 1.0 - smoothstep(0.012, 0.06, seam.g + (grime.b - 0.5) * 0.03);
    float heat = 0.55 + 0.45 * sin(uTime * 0.9 + broad.r * 18.0);
    s.albedo *= 1.0 - 0.8 * crack * mask;
    s.emit += vec3(1.0, 0.26, 0.04) * crack * mask * (0.6 + 1.3 * heat);
    s.emit += vec3(1.0, 0.20, 0.03) * mask * heat * 0.10 *
        (1.0 - smoothstep(0.0, 0.32, seam.g));
  }

  vec2 lean = vec2(h - hx, h - hy) * relief;

  // The runner down the hall, woven, with a gold border.
  if (uCarpet.z > uCarpet.x) {
    vec2 a = p - uCarpet.xy;
    vec2 b = uCarpet.zw - p;
    float in1 = min(min(a.x, b.x), min(a.y, b.y));
    float on = smoothstep(0.0, 1.5 / uTile, in1);
    if (on > 0.0) {
      float weave = 0.5 + 0.5 * sin(p.x * 190.0) * sin(p.y * 190.0);
      vec3 cloth = mix(vec3(0.20, 0.010, 0.026), vec3(0.32, 0.018, 0.040), weave);
      cloth *= 0.7 + 0.6 * grime.r;
      float mid = (uCarpet.x + uCarpet.z) * 0.5;
      vec2 q = vec2(abs(p.x - mid), abs(fract(p.y) - 0.5));
      float px = 1.5 / uTile;
      float gold = band(in1, 0.10, 0.022, px);
      gold = max(gold, band(in1, 0.17, 0.007, px));
      float dia = q.x * 1.35 + q.y;
      gold = max(gold, band(dia, 0.26, 0.016, px));
      gold = max(gold, 1.0 - smoothstep(0.075, 0.075 + px, dia));
      cloth = mix(cloth, vec3(0.62, 0.36, 0.10), gold);
      s.albedo = mix(s.albedo, cloth, on);
      s.metal = max(s.metal, gold * on * 0.8);
      s.gloss = mix(s.gloss, 0.10 + 0.40 * gold, on);
      lean = mix(lean, lean * 0.25 + vec2(0.05, 0.05) * (weave - 0.5), on);
      wet *= 1.0 - on;
    } else {
      // The edge of the cloth lies on the stone and shades it.
      s.albedo *= 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.10, -in1));
    }
  }

  for (int i = 0; i < RINGS; i++) {
    if (uRing[i].z <= 0.0) continue;
    vec2 m = inlay(p, uRing[i]);
    if (m.x <= 0.0) continue;
    m *= 0.55 + 0.45 * h;
    if (uRealm < 0.5) {
      s.albedo = mix(s.albedo, vec3(0.52, 0.31, 0.09), m.x);
      s.metal = max(s.metal, m.x);
      s.gloss = max(s.gloss, 0.62 * m.x);
    } else {
      s.albedo *= 1.0 - 0.5 * m.x;
      s.emit += uAccent * (m.x * 0.10 + m.y * uRing[i].w);
    }
  }

  // Water lies flat and shines; it hides the grain under it.
  wet = clamp(wet, 0.0, 1.0);
  s.albedo *= 1.0 - 0.45 * wet;
  s.gloss = mix(s.gloss, 0.93, wet);
  lean *= 1.0 - 0.80 * wet;
  if (wet > 0.05) {
    lean += (noise(p * 0.7 + vec2(uTime * 0.02, -uTime * 0.013)).rb - 0.5) * 0.05 * wet;
  }
  s.normal = normalize(vec3(lean, 1.0));

  // Joints are deep, and corners and the foot of every pillar gather dark.
  float corner = smoothstep(-0.05, 0.75, d);
  s.occlusion = (0.62 + 0.38 * h) * (0.38 + 0.62 * corner);

  // A pool mirrors the lit wall beyond it.
  if (wet > 0.05 && uQuality > 0.5) {
    vec2 up = p + vec2(s.normal.x * 0.8, -1.25 + s.normal.y);
    s.emit += bakedLight(up) * wet * vec3(0.16, 0.15, 0.15) * corner;
  }
  return s;
}

Surface faceAt(vec2 p, float base, float up) {
  Surface s;
  // The wall's one-metre strip, laid one and a half times up the face.
  vec2 uv = vec2(p.x / uWallSpan, 1.0 - fract(up / 0.75 * 0.999));
  float e = 1.0 / 128.0;
  vec3 tex = texture(uWall, vec2(fract(uv.x), uv.y)).rgb;
  float h = texture(uWallH, vec2(fract(uv.x), uv.y)).r;
  float hx = texture(uWallH, vec2(fract(uv.x + e / uWallSpan), uv.y)).r;
  float hy = texture(uWallH, vec2(fract(uv.x), min(uv.y + e, 1.0))).r;
  float stain = noise(vec2(p.x * 0.21, base * 0.37 + up * 0.10)).r;
  s.albedo = tex * tex * (0.70 + 0.65 * stain);
  s.normal = normalize(vec3(h - hx, h - hy, 0.2));
  s.gloss = 0.24;
  s.metal = 0.0;
  s.emit = vec3(0.0);
  if (uRealm > 0.5 && uRealm < 1.5) s.albedo *= vec3(0.80, 0.78, 1.12);
  if (uRealm > 1.5 && uRealm < 2.5) s.albedo *= vec3(1.35, 1.45, 1.70);
  if (uRealm > 2.5 && uRealm < 3.5) {
    // Frost on the ledges and icicles from the top.
    s.albedo *= vec3(0.80, 0.95, 1.12);
    float ice = noise(vec2(p.x * 0.9, base * 0.31)).r;
    float hang = smoothstep(0.0, 0.05, up - (FACE - 0.10 - 0.34 * ice * ice));
    float frost = max(hang, smoothstep(0.62, 0.85, h * 0.6 + stain * 0.5));
    s.albedo = mix(s.albedo, vec3(0.58, 0.70, 0.84), frost * 0.85);
    s.gloss = mix(s.gloss, 0.75, hang);
  }
  // A plinth along the foot and a moulding along the top.
  float px = 1.5 / uTile;
  float course = max(1.0 - smoothstep(0.17, 0.17 + px, up),
                     smoothstep(FACE - 0.13 - px, FACE - 0.13, up));
  s.albedo = mix(s.albedo, s.albedo * 1.25 + 0.012, course);
  float groove = max(band(up, 0.185, 0.012, px * 1.5), band(up, FACE - 0.145, 0.012, px * 1.5));
  s.normal = normalize(s.normal + vec3(0.0, -0.45, 0.0) * smoothstep(FACE - 0.05, FACE, up));

  float foot = smoothstep(-0.10, 0.50, up);
  s.occlusion = (0.62 + 0.38 * h) * (0.42 + 0.58 * foot) * (1.0 - 0.65 * groove);
  return s;
}

// What lies past the walls. Each realm hangs in its own place.
vec3 beyond(vec2 p) {
  vec2 cam = uHero.xy;
  vec2 far = p - cam * 0.55;
  vec2 near = p - cam * 0.25;
  vec3 a = noise(far * 0.020 + vec2(uTime * 0.0020, uTime * 0.0011));
  vec3 b = noise(near * 0.045 - vec2(uTime * 0.0034, uTime * 0.0008) + a.r * 0.10);
  if (uRealm < 0.5) {
    vec3 c = vec3(0.010, 0.008, 0.020) + vec3(0.030, 0.022, 0.060) * a.r * b.r;
    return c + vec3(0.050, 0.026, 0.014) * pow(b.b, 4.0) * a.r;
  }
  if (uRealm < 1.5) {
    // A board without end: buses in the dark, packets crossing it.
    vec2 g = far * 0.9;
    vec2 id = floor(g);
    vec2 f = abs(fract(g) - 0.5);
    float r = hash(id);
    float line = r < 0.5 ? f.y : f.x;
    float seed = r < 0.5 ? id.y : id.x;
    float along = r < 0.5 ? g.x : g.y;
    float on = (1.0 - smoothstep(0.015, 0.05, line)) * step(0.35, fract(r * 7.0));
    float pk = pow(0.5 + 0.5 * sin(along * 0.7 - uTime * 1.6 + seed * 3.1), 20.0);
    vec3 c = vec3(0.012, 0.008, 0.032) + vec3(0.040, 0.018, 0.100) * a.r * b.r;
    return c + uAccent * on * (0.05 + 0.9 * pk);
  }
  if (uRealm < 2.5) {
    // Open sky.
    vec3 c = vec3(0.005, 0.010, 0.026);
    c += vec3(0.020, 0.075, 0.150) * pow(a.r, 3.0) * (0.4 + b.r);
    c += vec3(0.110, 0.045, 0.120) * pow(b.b, 5.0) * a.r;
    for (int i = 0; i < 2; i++) {
      vec2 g = (i == 0 ? far : near) * (i == 0 ? 2.1 : 1.1);
      float r = hash(floor(g) + float(i) * 17.0);
      vec2 o = vec2(fract(r * 91.7), fract(r * 37.3)) * 0.6 + 0.2;
      float pt = length(fract(g) - o);
      float tw = 0.55 + 0.45 * sin(uTime * (0.8 + r * 2.0) + r * 60.0);
      c += vec3(0.75, 0.86, 1.0) * step(0.62, r) * tw *
          (0.0009 / (pt * pt + 0.0012)) * smoothstep(0.4, 0.1, pt);
    }
    return c;
  }
  if (uRealm < 3.5) {
    // Northern lights over a winter night.
    vec3 c = vec3(0.006, 0.014, 0.026);
    float wave = noise(vec2(far.x * 0.018 + uTime * 0.004, far.y * 0.006)).r;
    float curtain = noise(vec2(far.x * 0.10 + wave * 0.5 + uTime * 0.006, far.y * 0.010)).b;
    float veil = pow(curtain, 3.0) * smoothstep(0.25, 0.75, wave);
    c += mix(vec3(0.02, 0.42, 0.24), vec3(0.30, 0.06, 0.34), a.r) * veil * 0.75;
    vec2 g = near * 1.7;
    float r = hash(floor(g));
    c += vec3(0.7, 0.85, 1.0) * step(0.9, r) *
        (1.0 - smoothstep(0.02, 0.07, length(fract(g) - 0.5))) * 0.4;
    return c;
  }
  // A lake of slow fire far below.
  float flow = noise(far * 0.030 + vec2(uTime * 0.0045, uTime * 0.0030) + b.r * 0.06).g;
  float glow = 1.0 - smoothstep(0.0, 0.22, flow);
  vec3 c = vec3(0.022, 0.007, 0.004) + vec3(0.050, 0.014, 0.005) * a.r;
  c += vec3(0.95, 0.20, 0.025) * glow * glow * (0.20 + 0.55 * a.r);
  return c;
}

vec3 topAt(vec2 p, float rim) {
  vec2 uv = p / uFloorSpan * 0.71 + 0.13;
  float e = 1.0 / (128.0 * uFloorSpan);
  vec3 tex = texture(uFloor, fract(uv)).rgb;
  float h = texture(uFloorH, fract(uv)).r;
  float hx = texture(uFloorH, fract(uv + vec2(e, 0.0))).r;
  float hy = texture(uFloorH, fract(uv + vec2(0.0, e))).r;
  vec3 n = noise(p * 0.11);
  Surface s;
  s.albedo = tex * tex * 0.42;
  s.normal = normalize(vec3((h - hx) * 6.0, (h - hy) * 6.0, 1.0));
  s.gloss = 0.12;
  s.metal = 0.0;
  s.emit = vec3(0.0);
  if (uRealm > 2.5 && uRealm < 3.5) {
    s.albedo = mix(s.albedo, vec3(0.42, 0.52, 0.66), smoothstep(0.30, 0.55, n.r));
  }
  s.occlusion = (0.5 + 0.5 * h) * mix(1.0, 0.35, smoothstep(0.0, 1.3, rim));
  vec3 c = lit(s, p, p, -1.0, 0.0);
  // A dressed kerb runs round the edge of every wall, its arris catching
  // what light there is and a dark joint behind it.
  float px = 1.5 / uTile;
  float kerb = 1.0 - smoothstep(0.24, 0.24 + px, rim);
  float arris = 1.0 - smoothstep(0.0, 0.05, abs(rim - 0.035));
  vec3 near = bakedLight(p) * 0.55 + uAmbient * 1.3;
  c = mix(c, s.albedo * 2.6 * near * (0.75 + 0.35 * h), kerb * 0.8);
  c += near * arris * 0.16;
  c *= 1.0 - 0.75 * band(rim, 0.255, 0.012, px);
  // Broken away into whatever is beyond.
  float ragged = rim + (n.r - 0.5) * 1.1 + (n.g - 0.5) * 0.35;
  float gone = smoothstep(0.95, 1.15, ragged);
  if (gone > 0.0) {
    float drop = 1.0 - smoothstep(1.0, 1.9, ragged);
    c = mix(c, beyond(p) * (1.0 - 0.75 * drop), gone);
  }
  return c;
}

void main() {
  vec2 p = FlutterFragCoord().xy / uTile;
  vec2 cell = floor(p);
  vec3 c;
  if (open(cell) > 0.5) {
    c = lit(floorAt(p), p, p, -1.0, 0.0);
  } else {
    float base = open(cell + vec2(0.0, 1.0)) > 0.5 ? cell.y + 1.0
        : (open(cell + vec2(0.0, 2.0)) > 0.5 ? cell.y + 2.0 : -9.0);
    float up = base - p.y;
    if (base > 0.0 && up < FACE) {
      c = lit(faceAt(p, base, up), p, p, up, base);
    } else {
      float rim = texture(uField, p / uMap).g * 3.0;
      c = rim > 2.4 ? beyond(p) : topAt(p, rim);
    }
  }
  // A filmic shoulder, then back to display space.
  c = max(c, vec3(0.0)) * 1.02;
  c = (c * (2.51 * c + 0.03)) / (c * (2.43 * c + 0.59) + 0.14);
  c = sqrt(clamp(c, 0.0, 1.0));
  // The grade: the realm's colour in the shadows, warmth in the lights.
  float l = dot(c, vec3(0.299, 0.587, 0.114));
  c += uAccent * 0.030 * (1.0 - l) * (1.0 - l);
  c *= mix(vec3(1.0), vec3(1.05, 1.0, 0.93), smoothstep(0.25, 0.8, l));
  c = mix(vec3(l), c, 1.10);
  fragColor = vec4(clamp(c, 0.0, 1.0), 1.0);
}
