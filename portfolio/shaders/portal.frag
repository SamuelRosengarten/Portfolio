#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

// The inside of a portal: the project's own picture seen through turning
// water, with light spiralling in from the rim. Drawn on a square whose
// local coordinates run from 0 to uSize.

uniform float uSize;
uniform float uTime;
uniform vec3 uColor;
uniform float uPower;    // 1 open, lower when sealed
uniform vec2 uImage;     // picture size, px
uniform sampler2D uPicture;
uniform sampler2D uNoise; // red: cloud, green: cracks, blue: ridges

out vec4 fragColor;

vec3 noise(vec2 p) { return texture(uNoise, fract(p)).rgb; }

void main() {
  vec2 q = FlutterFragCoord().xy / uSize * 2.0 - 1.0;
  float r = length(q);
  // A lens that twists more toward the rim and never stops turning.
  float twist = (0.35 + 1.5 * r * r * r) * uPower;
  float a = atan(q.y, q.x) + twist * sin(uTime * 0.35) * 0.35;
  vec2 flow = noise(q * 0.22 + vec2(uTime * 0.021, -uTime * 0.017)).rb - 0.5;
  float rr = r * (1.0 + 0.10 * flow.x);
  vec2 p = vec2(cos(a), sin(a)) * rr + flow * 0.10;

  float aspect = uImage.x / uImage.y;
  vec2 uv = p * 0.5 * 0.92 + 0.5;
  uv = aspect > 1.0 ? vec2((uv.x - 0.5) / aspect + 0.5, uv.y)
                    : vec2(uv.x, (uv.y - 0.5) * aspect + 0.5);
  vec3 c = texture(uPicture, clamp(uv, 0.002, 0.998)).rgb;
  float l = dot(c, vec3(0.299, 0.587, 0.114));
  c = mix(c, uColor * (0.25 + 1.3 * l), 0.30 + 0.45 * r * r);
  c *= mix(0.95, 1.25, uPower) * (1.0 - 0.35 * r * r);

  // Arms of light drawn in toward the middle.
  float turn = atan(q.y, q.x) / 6.28318;
  vec3 n1 = noise(vec2(turn * 2.0 + r * 0.55 - uTime * 0.035, r * 0.35 - uTime * 0.05));
  vec3 n2 = noise(vec2(turn * 3.0 - r * 0.8 + uTime * 0.05, r * 0.5 + uTime * 0.03));
  float arms = pow(n1.b, 3.0) * 1.2 + pow(n2.b, 5.0);
  float rim = smoothstep(0.42, 1.0, r);
  vec3 hot = mix(uColor, vec3(1.0), 0.45);
  c += uColor * arms * rim * 1.15 * uPower;
  c += hot * pow(rim, 7.0) * (0.45 + 0.55 * n1.r) * (0.4 + 0.9 * uPower);
  // The frame's shadow, and a soft edge.
  c *= 1.0 - 0.55 * smoothstep(0.90, 1.0, r);
  float alpha = 1.0 - smoothstep(0.975, 1.0, r);
  fragColor = vec4(c * alpha, alpha);
}
