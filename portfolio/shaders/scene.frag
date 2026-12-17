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
uniform sampler2D uNoise;         // a tiling brightness map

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
  // The map sits around 0.87 with a spread of about 0.08: centre it, so
  // the fog gathers in patches rather than everywhere.
  float n = (a + b - 1.73) / 0.16;
  return smoothstep(0.05, 1.3, n);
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
  glow += uLift.rgb * 0.07 * max(0.0, 1.0 - fromMid / (0.65 * shortSide));

  // Fog and film grain, only when things may move.
  if (uFog.a > 0.0) {
    vec2 uv = frag / uSize;
    float edge = smoothstep(0.35, 1.1, length(uv - 0.5) * 1.45);
    float f = fogAt(frag);
    glow += uFog.rgb * f * (0.07 + 0.1 * edge) + uFog.rgb * edge * 0.05;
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
