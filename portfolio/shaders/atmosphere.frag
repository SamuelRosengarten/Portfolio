#version 460 core
#include <flutter/runtime_effect.glsl>

precision mediump float;

uniform vec2 uSize;
uniform float uTime;
uniform vec3 uTint;
uniform vec2 uCam;
uniform float uPulse;

out vec4 fragColor;

float hash(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  float a = hash(i);
  float b = hash(i + vec2(1.0, 0.0));
  float c = hash(i + vec2(0.0, 1.0));
  float d = hash(i + vec2(1.0, 1.0));
  return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
  float v = 0.0;
  float a = 0.5;
  for (int i = 0; i < 3; i++) {
    v += a * noise(p);
    p = p * 2.03 + 17.0;
    a *= 0.5;
  }
  return v;
}

// Drifting ground fog, film grain, a tinted edge glow and a flash on hits.
// Composited with "screen", so black adds nothing.
void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 uv = frag / uSize;
  vec2 p = (frag + uCam) / 360.0;

  float f = fbm(p + vec2(uTime * 0.035, uTime * 0.012));
  f = fbm(p * 1.6 - vec2(uTime * 0.02, 0.0) + f * 1.4);
  float fog = smoothstep(0.38, 0.9, f);

  float r = length(uv - 0.5) * 1.45;
  float edge = smoothstep(0.35, 1.1, r);

  vec3 col = uTint * fog * (0.07 + 0.1 * edge);
  col += uTint * edge * 0.05;

  // Hit flash: a warm ring breathing in from the screen's edge.
  col += vec3(1.0, 0.25, 0.3) * uPulse * edge * 0.35;

  float g = hash(frag + floor(uTime * 24.0) * 7.31);
  col += vec3(g * 0.028);

  fragColor = vec4(col, 1.0);
}
