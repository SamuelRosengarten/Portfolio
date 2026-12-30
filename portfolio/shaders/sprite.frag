#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

// Shades one frame of a pre-rendered character in a single draw: the
// canvas is set up so that local coordinates are atlas pixels, and the
// rectangle drawn is the frame's cell grown by the outline's width.
//
// What it adds to the baked render:
//  - a soft shoulder on the highlights, so the Blender key light stops
//    reading as chrome, and a touch of the room's colour in the shadows;
//  - volume from the silhouette: the side facing the lamp is lifted and
//    the far side falls off, and a thin rim catches the lamp's colour
//    with a cooler one from behind in the realm's colour;
//  - darker feet, so the model sits on the floor rather than over it;
//  - an outline, dark for ordinary foes and in the affix colour for elites;
//  - the hit flash, and a burn-away that eats the model from the head down
//    with a glowing edge, for deaths and arrivals.

uniform vec2 uAtlas;     // atlas size, px
uniform vec4 uCell;      // the frame's cell: left, top, right, bottom
uniform vec2 uPivot;     // where the feet are, atlas px
uniform vec4 uKey;       // xy: unit vector toward the lamp, z: strength, w: rim width px
uniform vec4 uKeyColor;  // rgb: lamp colour, a: how much the volume term shows
uniform vec4 uBack;      // rgb: back rim colour, a: strength
uniform vec4 uTone;      // x: shade, y: opacity, z: highlight knee, w: outline px
uniform vec4 uFlash;     // rgb: flash colour, a: amount
uniform vec4 uOutline;   // rgb: outline colour, a: opacity
uniform vec4 uBurn;      // rgb: burning edge colour, a: how far gone (0 whole)
uniform vec4 uAmbient;   // rgb: room colour, a: how much it tints
uniform vec4 uLit;       // rgb: light where it stands, a: how much it counts
uniform sampler2D uImage;

out vec4 fragColor;

vec4 tap(vec2 p) {
  if (p.x < uCell.x || p.y < uCell.y || p.x > uCell.z || p.y > uCell.w) {
    return vec4(0.0);
  }
  return texture(uImage, p / uAtlas);
}

float alphaAt(vec2 p) {
  return tap(p).a;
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
  return mix(
    mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
    mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
    f.y
  );
}

void main() {
  vec2 p = FlutterFragCoord().xy;
  vec4 c = tap(p);
  float a = c.a;

  // How tall the model stands in its cell, and how high this pixel is.
  float tall = max(1.0, uPivot.y - uCell.y);
  float up = clamp((uPivot.y - p.y) / tall, 0.0, 1.0);

  // Burn-away: noise with a pull from the head down. Past the threshold the
  // pixel is gone; just short of it, it glows.
  float burnGlow = 0.0;
  if (uBurn.a > 0.001) {
    float n = 0.62 * noise(p * 0.11) + 0.38 * (1.0 - up);
    float cut = uBurn.a * 1.08;
    if (n < cut) {
      a = 0.0;
    } else {
      burnGlow = 1.0 - smoothstep(cut, cut + 0.07, n);
    }
  }

  vec3 col = vec3(0.0);
  if (a > 0.003) {
    col = c.rgb / max(c.a, 0.0001);

    // A soft shoulder from the knee to white: bright armour keeps its
    // sheen but no longer clips.
    float knee = uTone.z;
    float l = dot(col, vec3(0.2126, 0.7152, 0.0722));
    if (l > knee) {
      float over = (l - knee) / (1.0 - knee);
      float squeezed = knee + (1.0 - knee) * (1.0 - exp(-over * 1.15)) * 0.86;
      col *= squeezed / l;
    }
    // Shadows and midtones take a little of the room's colour.
    col = mix(col, col * uAmbient.rgb * 1.6, uAmbient.a * (1.0 - l));

    // Volume from the silhouette: the alpha gradient points out of the
    // body, so its dot with the lamp's direction lifts the near side.
    vec2 L = uKey.xy;
    float r = uKey.w * 2.6;
    vec2 g = vec2(
      alphaAt(p + vec2(r, 0.0)) - alphaAt(p - vec2(r, 0.0)),
      alphaAt(p + vec2(0.0, r)) - alphaAt(p - vec2(0.0, r))
    );
    float facing = -dot(g, L);
    col *= 1.0 + uKeyColor.a * clamp(facing, -0.7, 1.0) * uKey.z;

    // The room's light, a little stronger on the side that faces the lamp.
    col *= mix(vec3(1.0), uLit.rgb * (1.0 + 0.25 * clamp(facing, -0.6, 1.0)), uLit.a);

    // Feet in their own shadow.
    col *= mix(0.62, 1.0, smoothstep(0.0, 0.2, up));

    // Rims: the lit edge is where stepping toward the light leaves the model.
    float w = uKey.w;
    float keyRim = 1.0 - 0.6 * alphaAt(p + L * w) - 0.4 * alphaAt(p + L * w * 2.0);
    float backRim = 1.0 - alphaAt(p - L * w * 1.4);
    float lum = dot(col, vec3(0.333));
    col += uKeyColor.rgb * clamp(keyRim, 0.0, 1.0) * uKey.z * (0.55 + lum);
    col += uBack.rgb * clamp(backRim, 0.0, 1.0) * uBack.a * (0.5 + lum);

    col *= uTone.x;
    col = mix(col, uFlash.rgb, uFlash.a);
    col += uBurn.rgb * burnGlow * 2.2;
  }

  // Outline: the strongest alpha a ring of neighbours sees, outside the
  // model. Dropped quickly while the model burns away.
  float o = uTone.w;
  float ring = 0.0;
  if (uOutline.a > 0.003 && a < 0.995) {
    float d = o * 0.7071;
    ring = max(ring, alphaAt(p + vec2(o, 0.0)));
    ring = max(ring, alphaAt(p - vec2(o, 0.0)));
    ring = max(ring, alphaAt(p + vec2(0.0, o)));
    ring = max(ring, alphaAt(p - vec2(0.0, o)));
    ring = max(ring, alphaAt(p + vec2(d, d)));
    ring = max(ring, alphaAt(p + vec2(-d, d)));
    ring = max(ring, alphaAt(p + vec2(d, -d)));
    ring = max(ring, alphaAt(p - vec2(d, d)));
    ring *= uOutline.a * clamp(1.0 - uBurn.a * 3.0, 0.0, 1.0);
  }

  // The model over its outline, premultiplied.
  float oa = ring * (1.0 - a);
  vec3 rgb = col * a + uOutline.rgb * oa;
  float alpha = a + oa;
  // The glowing edge shows even where the body has already gone.
  rgb += uBurn.rgb * burnGlow * 0.6 * c.a * (1.0 - a);
  float k = uTone.y;
  fragColor = vec4(rgb * k, clamp(alpha + burnGlow * 0.3 * c.a * (1.0 - a), 0.0, 1.0) * k);
}
