#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

// The camera the lit stage is seen through, at the screen's full size: the
// stage's pixels scaled up in whole steps, then what a lens and the air
// would do to them. Pixels in focus stay perfectly square.
//
// In order: depth of field with round highlights, colour fringes, bloom,
// shafts of light, lens flares, fog and weather, the filmic curve, the
// scene's colour table, the vignette, and the red edge when hurt.

uniform vec2 uView;      // the widget, logical px
uniform vec2 uSize;      // the stage, px
uniform vec4 uFit;       // x: stage px per logical px, yz: scroll in stage px
uniform float uTime;
uniform vec4 uLens;      // x bloom, y depth of field, z fringes, w vignette
uniform vec4 uFocus;     // x focus line 0-1, y half height in focus, z hurt, w flash
uniform vec4 uSun;       // xy stage px, z shafts, w flares
uniform vec4 uFog;       // rgb, a density
uniform vec4 uAir;       // x kind (1 data, 2 dust, 3 snow, 4 embers), y amount, z fog top 0-1, w table row
uniform vec2 uCam;       // how far the camera has moved, stage px
uniform vec4 uExtra;     // x flash is white (0) or tinted, y exposure, z heat haze
uniform vec4 uTintIn;    // rgb of the flash
uniform sampler2D uLit;  // lit scene over its glow
uniform sampler2D uTable;// colour tables, 16 slices of 16x16 to a row

out vec4 fragColor;

const float ROWS = 6.0;

vec3 open(vec3 c) { return c * c * 4.0; }

vec3 scene(vec2 s) {
  s = clamp(floor(s) + 0.5, vec2(0.5), uSize - 0.5);
  return open(texture(uLit, s / vec2(uSize.x, uSize.y * 2.0)).rgb);
}

vec3 soft(vec2 s) {
  s = clamp(s, vec2(0.5), uSize - 0.5);
  return open(texture(uLit, s / vec2(uSize.x, uSize.y * 2.0)).rgb);
}

vec3 glow(vec2 s) {
  if (s.x < 0.0 || s.y < 0.0 || s.x > uSize.x || s.y > uSize.y) return vec3(0.0);
  s = clamp(s, vec2(1.0), uSize - 1.0);
  return open(texture(uLit, (s + vec2(0.0, uSize.y)) / vec2(uSize.x, uSize.y * 2.0)).rgb);
}

// The same, smoothed: the blur underneath is a scatter of samples, and four
// more between its pixels leave no grain.
vec3 bloom(vec2 s) {
  return (glow(s + vec2(-1.5, -1.5)) + glow(s + vec2(1.5, -1.5)) +
          glow(s + vec2(-1.5, 1.5)) + glow(s + vec2(1.5, 1.5))) * 0.25;
}

// An ordered 4x4 dither, 0 to 1.
float dither(vec2 p) {
  vec2 a = mod(p, 2.0);
  vec2 b = mod(floor(p * 0.5), 2.0);
  float lo = a.x * 2.0 + a.y * 3.0 - a.x * a.y * 4.0;
  float hi = b.x * 2.0 + b.y * 3.0 - b.x * b.y * 4.0;
  return (lo * 4.0 + hi + 0.5) / 16.0;
}

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
             mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// One sheet of drifting specks, each a whole pixel or two of the stage.
float specks(vec2 s, float cell, vec2 drift, float depth, float share, float size) {
  vec2 q = floor(s) + floor(uCam * depth) - drift * uTime;
  vec2 id = floor(q / cell);
  float h = hash(id);
  if (h > share) return 0.0;
  float k = h / share;
  vec2 at = vec2(0.15 + 0.7 * fract(k * 7.3), 0.15 + 0.7 * fract(k * 13.7)) * cell;
  at.x += sin(uTime * (0.7 + k) + k * 40.0) * cell * 0.12;
  vec2 d = floor(q - id * cell - at);
  float on = step(0.0, d.x) * step(0.0, d.y) * step(d.x, size - 1.0) * step(d.y, size - 1.0);
  return on * (0.5 + 0.5 * fract(k * 3.7));
}

vec3 air(vec2 s) {
  if (uAir.x < 0.5) return vec3(0.0);
  if (uAir.x < 1.5) {
    return vec3(0.42, 0.34, 1.0) * specks(s, 26.0, vec2(0.0, -7.0), 1.0, 0.24, 1.0)
         + vec3(0.25, 0.85, 1.0) * specks(s, 41.0, vec2(0.0, -11.0), 1.25, 0.22, 2.0);
  }
  if (uAir.x < 2.5) {
    return vec3(1.0, 0.80, 0.45) * specks(s, 29.0, vec2(1.6, -1.2), 1.0, 0.26, 1.0) * 0.8
         + vec3(1.0, 0.88, 0.62) * specks(s, 47.0, vec2(-2.0, 1.4), 1.3, 0.2, 2.0) * 0.45;
  }
  if (uAir.x < 3.5) {
    return vec3(0.80, 0.90, 1.0) * (specks(s, 17.0, vec2(-6.0, 26.0), 0.9, 0.36, 1.0) * 0.5
         + specks(s, 27.0, vec2(-10.0, 38.0), 1.15, 0.34, 1.0) * 0.9
         + specks(s, 53.0, vec2(-16.0, 56.0), 1.5, 0.26, 2.0) * 0.9);
  }
  return vec3(1.0, 0.38, 0.08) * specks(s, 23.0, vec2(3.0, -14.0), 1.0, 0.26, 1.0) * 1.6
       + vec3(1.0, 0.62, 0.20) * specks(s, 37.0, vec2(-4.0, -20.0), 1.25, 0.22, 2.0);
}

vec3 graded(vec3 c, float row) {
  c = clamp(c, 0.0, 1.0);
  float b = c.b * 15.0;
  float b0 = floor(b);
  vec2 at = vec2((c.r * 15.0 + 0.5) / 256.0, (row * 16.0 + c.g * 15.0 + 0.5) / (16.0 * ROWS));
  vec3 lo = texture(uTable, at + vec2(b0 / 16.0, 0.0)).rgb;
  vec3 hi = texture(uTable, at + vec2(min(b0 + 1.0, 15.0) / 16.0, 0.0)).rgb;
  return mix(lo, hi, b - b0);
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / uView;
  vec2 s = frag * uFit.x + uFit.yz;
  vec2 px = floor(s);

  // Heat bends what is seen through it, a whole pixel at a time.
  if (uExtra.z > 0.0) {
    float up = noise(vec2(px.x * 0.06, px.y * 0.10 + uTime * 2.4));
    s.x += floor((up - 0.5) * 2.0 * uExtra.z + 0.5);
  }

  vec3 c = scene(s);
  // Out of focus toward the top and bottom, as through a tilted lens. Bright
  // points count for more, so they open into discs.
  float off = smoothstep(uFocus.y, uFocus.y + 0.34, abs(uv.y - uFocus.x)) * uLens.y;
  if (off > 0.02) {
    vec3 sum = c;
    float w = 1.0;
    for (int i = 0; i < 16; i++) {
      float a = float(i) * 2.39996;
      vec2 d = vec2(cos(a), sin(a)) * sqrt((float(i) + 0.5) / 16.0) * 2.6 * off;
      vec3 k = soft(s + d);
      float b = 1.0 + 3.0 * smoothstep(0.7, 2.0, max(k.r, max(k.g, k.b)));
      sum += k * b;
      w += b;
    }
    c = mix(c, sum / w, min(1.0, off * 2.0));
  }
  if (uLens.z > 0.0) {
    vec2 d = (uv - 0.5) * uLens.z * dot(uv - 0.5, uv - 0.5) * 4.0;
    c.r = mix(c.r, scene(s + d).r, 0.85);
    c.b = mix(c.b, scene(s - d).b, 0.85);
  }

  vec3 g = bloom(s);
  c += g * uLens.x;

  if (uSun.z > 0.0) {
    // Shafts: the glow smeared away from its source, broken by dust.
    vec2 d = (uSun.xy - s) / 14.0;
    vec3 sum = vec3(0.0);
    float k = 1.0;
    vec2 q = s;
    for (int i = 0; i < 14; i++) {
      q += d;
      sum += glow(q) * k;
      k *= 0.93;
    }
    float dust = 0.6 + 0.4 * noise(vec2(atan(s.y - uSun.y, s.x - uSun.x) * 9.0, uTime * 0.3));
    c += sum / 14.0 * uSun.z * dust;
  }
  if (uSun.w > 0.0) {
    // Ghosts across the middle of the lens, and a wide streak.
    vec2 mid = uSize * 0.5;
    vec2 to = mid - s;
    c += glow(mid + to * 0.55) * vec3(0.30, 0.55, 1.0) * uSun.w * 0.30;
    c += glow(mid + to * 0.30) * vec3(1.0, 0.45, 0.25) * uSun.w * 0.22;
    c += glow(mid + to * 1.4) * vec3(0.45, 1.0, 0.65) * uSun.w * 0.16;
    vec3 streak = vec3(0.0);
    for (int i = 1; i < 9; i++) {
      float x = float(i * i) * 1.7;
      float k = 1.0 / (1.0 + float(i) * 0.7);
      streak += (glow(s + vec2(x, 0.0)) + glow(s - vec2(x, 0.0))) * k;
    }
    c += streak * vec3(0.35, 0.60, 1.0) * uSun.w * 0.07;
  }

  if (uFog.a > 0.0) {
    // Banks of fog, thicker low on the screen, glowing with what they hide.
    vec2 q = (px + floor(uCam)) / 74.0;
    float n = noise(q * vec2(1.0, 1.7) + vec2(uTime * 0.10, 0.0)) * 0.6
            + noise(q * 2.7 - vec2(uTime * 0.13, uTime * 0.03)) * 0.4;
    float tall = mix(1.0, smoothstep(uAir.z - 0.25, 1.0, uv.y), step(0.001, uAir.z));
    float f = clamp(smoothstep(0.30, 0.85, n) * uFog.a * tall, 0.0, 0.9);
    f = floor(f * 28.0 + dither(px)) / 28.0;
    c = mix(c, uFog.rgb * uFog.rgb + g * 0.8, f);
  }
  c += air(s) * uAir.y;

  // A filmic shoulder, back to display space, then the scene's table.
  c *= uExtra.y;
  c = (c * (2.51 * c + 0.03)) / (c * (2.43 * c + 0.59) + 0.14);
  c = graded(sqrt(clamp(c, 0.0, 1.0)), uAir.w);

  float far = length((uv - 0.5) * vec2(1.0, 0.9)) * 1.35;
  c *= 1.0 - uLens.w * smoothstep(0.45, 1.05, far);
  c = mix(c, vec3(0.75, 0.05, 0.15), uFocus.z * smoothstep(0.40, 0.95, far));
  c = mix(c, uTintIn.rgb, uFocus.w);
  fragColor = vec4(c, 1.0);
}
