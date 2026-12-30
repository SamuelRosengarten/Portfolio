#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

// Everything that sits over the finished scene, in one full-screen pass:
// the darkness with every light cut out of it, the lights' coloured glow,
// drifting fog, film grain, a lift in the middle, the vignette and the red edge when
// the hero is hurt.
//
// The output is premultiplied and drawn with srcOver, so its alpha darkens
// what is under it and its colour is added on top: dst' = rgb + dst * (1 - a).

const int MAX_LIGHTS = 32;

uniform vec2 uSize;
uniform float uTime;
uniform vec2 uCam;                // camera offset, px, so the fog stays on the floor
uniform vec4 uDark;               // rgb: darkness colour, a: how dark
uniform float uCount;             // lights in use
uniform vec4 uLight[MAX_LIGHTS];  // xy: centre px, z: 1 / radius^2, w: glow (0 none)
uniform vec4 uTint[MAX_LIGHTS];   // rgb: glow colour
uniform vec4 uFog;                // rgb: fog colour, a: 1 with motion, else 0
uniform vec4 uLift;               // rgb: grade colour lifted in the middle
uniform vec4 uHurt;               // x: red edge, y: hit ring, z: vignette strength
uniform vec4 uAir;                // what drifts: x kind (1 data, 2 stardust, 3 snow, 4 embers), y tile px
uniform vec4 uLevel;              // xy: level size px, z: 1 when it is lit already
uniform sampler2D uNoise;         // red: tiling cloud
uniform sampler2D uBaked;         // the level's baked light, square root of a quarter

out vec4 fragColor;

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float fogAt(vec2 p) {
  vec2 q = (p + uCam) / 900.0;
  float a = texture(uNoise, fract(q + vec2(uTime * 0.012, uTime * 0.005))).r;
  float b = texture(uNoise, fract(q * 1.7 - vec2(uTime * 0.009, -uTime * 0.004) + a * 0.25)).r;
  return smoothstep(0.42, 0.95, (a + b) * 0.5);
}

// One sheet of drifting specks: a grid that slides, with a speck somewhere
// in some of its cells. The sheet moves with the floor, a little faster or
// slower than it, which gives the air its depth.
float specks(vec2 frag, float size, vec2 drift, float parallax, float share, float r) {
  vec2 p = (frag + uCam * parallax) / size - drift * uTime;
  vec2 id = floor(p);
  float h = hash(id);
  if (h > share) return 0.0;
  float k = h / share;
  vec2 at = vec2(0.2 + 0.6 * fract(k * 7.3), 0.2 + 0.6 * fract(k * 13.7));
  at.x += 0.16 * sin(uTime * (0.7 + k) + k * 40.0);
  float d = length(fract(p) - at) * size;
  float w = r * (0.6 + 0.8 * fract(k * 5.1));
  return (1.0 - smoothstep(w * 0.25, w, d)) * (0.45 + 0.55 * fract(k * 3.7));
}

vec3 air(vec2 frag) {
  float t = uAir.y;
  if (uAir.x < 1.5) {
    // Bits lifting off the board.
    float a = specks(frag, t * 1.4, vec2(0.0, -0.35), 1.0, 0.22, t * 0.030);
    float b = specks(frag, t * 2.3, vec2(0.0, -0.22), 1.25, 0.25, t * 0.045);
    return (vec3(0.62, 0.50, 1.0) * a + vec3(0.45, 0.85, 1.0) * b) * 0.8;
  }
  if (uAir.x < 2.5) {
    float a = specks(frag, t * 1.7, vec2(0.05, -0.04), 1.0, 0.30, t * 0.028);
    float b = specks(frag, t * 2.6, vec2(-0.06, 0.05), 1.3, 0.25, t * 0.040);
    return (vec3(1.0, 0.84, 0.52) * a + vec3(0.60, 0.82, 1.0) * b) * 0.75;
  }
  if (uAir.x < 3.5) {
    float a = specks(frag, t * 0.8, vec2(0.22, -0.95), 0.9, 0.34, t * 0.028);
    float b = specks(frag, t * 1.3, vec2(0.30, -1.00), 1.15, 0.34, t * 0.045);
    float c = specks(frag, t * 2.5, vec2(0.34, -0.85), 1.5, 0.30, t * 0.100);
    return vec3(0.86, 0.93, 1.0) * (a * 0.5 + b * 0.65 + c * 0.32);
  }
  float a = specks(frag, t * 1.2, vec2(0.10, 0.62), 1.0, 0.24, t * 0.036);
  float b = specks(frag, t * 2.0, vec2(-0.12, 0.48), 1.25, 0.24, t * 0.055);
  return vec3(1.0, 0.45, 0.12) * a + vec3(1.0, 0.62, 0.24) * b;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  float shortSide = min(uSize.x, uSize.y);
  float fromMid = length(frag - uSize * 0.5);

  // Each light lifts the darkness by 0.96 (1 - t^2)^2 out to its radius,
  // which follows the old long, even falloff, and adds a glow of the same
  // shape over the inner 60% of it. Squared distances only: no roots and
  // no branches, as this runs for every light at every pixel.
  float lit = 1.0;
  vec3 glow = vec3(0.0);
  for (int i = 0; i < MAX_LIGHTS; i++) {
    if (float(i) >= uCount) break;
    vec4 l = uLight[i];
    vec2 dv = frag - l.xy;
    float t2 = dot(dv, dv) * l.z;
    float k = max(0.0, 1.0 - t2);
    lit *= 1.0 - 0.96 * k * k;
    float g = max(0.0, 1.0 - t2 * 2.7778);
    glow += uTint[i].rgb * (l.w * g * g);
  }
  float dark = uDark.a * lit;

  // The grade's lift toward the middle of the screen.
  glow += uLift.rgb * uLift.a * 0.07 * max(0.0, 1.0 - fromMid / (0.65 * shortSide));

  // Fog and film grain, only when things may move.
  if (uFog.a > 0.0) {
    vec2 uv = frag / uSize;
    float edge = smoothstep(0.35, 1.1, length(uv - 0.5) * 1.45);
    float f = fogAt(frag);
    if (uLevel.z > 0.5) {
      // The fog glows with whatever light it hangs in.
      vec3 l = texture(uBaked, clamp((frag + uCam) / uLevel.xy, 0.0, 1.0)).rgb;
      glow += l * f * 0.06 + uFog.rgb * f * (0.015 + 0.06 * edge);
    } else {
      glow += uFog.rgb * f * (0.07 + 0.1 * edge) + uFog.rgb * edge * 0.05;
    }
    if (uAir.x > 0.5) glow += air(frag);
    glow += vec3(1.0, 0.25, 0.3) * uHurt.y * edge * 0.35;
    glow += vec3(hash(frag + floor(uTime * 24.0) * 7.31) * 0.028);
  }

  // Vignette, as the old radial gradient: clear to half way, then down.
  float tv = fromMid / (0.9 * shortSide);
  float vig = tv < 0.5 ? 0.0 : (tv < 0.78 ? mix(0.0, 0.28, (tv - 0.5) / 0.28)
                                          : mix(0.28, 0.68, clamp((tv - 0.78) / 0.22, 0.0, 1.0)));
  vig *= uHurt.z;

  // The red edge when hurt.
  float th = fromMid / (0.85 * shortSide);
  float red = uHurt.x * clamp((th - 0.45) / 0.55, 0.0, 1.0);

  // dst' = ((dst * (1 - dark) + glow) * (1 - vig)) * (1 - red) + crimson * red,
  // with the darkness itself tinted, as the old layer was.
  float keep = (1.0 - dark) * (1.0 - vig) * (1.0 - red);
  vec3 rgb = (glow + uDark.rgb * dark) * (1.0 - vig) * (1.0 - red)
      + vec3(0.816, 0.063, 0.188) * red;
  fragColor = vec4(rgb, 1.0 - keep);
}
