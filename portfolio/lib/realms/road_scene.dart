/// The road across Canada as it is seen from behind the wheel, for the race
/// and for the smaller drive in the project's window.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../pixel/pixel_stage.dart';
import 'canada_engine.dart';

/// The land beside the road in one part of the country.
class _Land {
  const _Land(
    this.art,
    this.near,
    this.far,
    this.grass, {
    this.woods = 0.5,
    this.standing = const [],
    this.landmarks = const [],
    this.snow = 0,
    this.light = const Color(0xFFFFFFFF),
  });

  /// The names of its sky and hills in the atlas start with this.
  final String art;

  /// The ground close by and at the horizon, and the other stripe.
  final Color near;
  final Color far;
  final Color grass;

  /// How thick the woods are, 0 to 1, and what grows in them.
  final double woods;
  final List<String> standing;
  final List<String> landmarks;
  final double snow;
  final Color light;
}

const _rockies = _Land(
  'rockies',
  Color(0xFF3F8347),
  Color(0xFF58964F),
  Color(0xFF387A46),
  woods: 0.85,
  standing: ['spruce_0', 'spruce_0', 'spruce_0', 'rock'],
  landmarks: ['inukshuk'],
);
const _prairies = _Land(
  'prairies',
  Color(0xFFDDA63A),
  Color(0xFFF0C95C),
  Color(0xFFCF9733),
  woods: 0.10,
  standing: ['bale', 'bale', 'maple_green'],
  landmarks: ['elevator'],
  light: Color(0xFFFFF0D4),
);
const _shield = _Land(
  'shield',
  Color(0xFF9A6A34),
  Color(0xFFB98A48),
  Color(0xFF8C5E30),
  woods: 0.8,
  standing: [
    'maple_red', 'maple_orange', 'maple_gold', 'spruce_0', 'rock', //
  ],
  landmarks: ['inukshuk'],
  light: Color(0xFFFFF4E4),
);
const _maritimes = _Land(
  'maritimes',
  Color(0xFF4C9458),
  Color(0xFF7DB868),
  Color(0xFF448A52),
  woods: 0.35,
  standing: ['spruce_0', 'maple_green', 'rock'],
  landmarks: ['lighthouse', 'house_red', 'house_blue', 'house_gold'],
);
const _north = _Land(
  'north',
  Color(0xFFC4D8E8),
  Color(0xFF9DB2CC),
  Color(0xFFB4CADE),
  woods: 0.7,
  standing: ['spruce_snow', 'spruce_snow', 'rock_snow'],
  landmarks: ['house_red', 'house_gold', 'inukshuk'],
  snow: 1,
  light: Color(0xFF7C90CC),
);

const _lands = [
  _rockies,
  _rockies,
  _prairies,
  _prairies,
  _shield,
  _shield,
  _maritimes,
  _maritimes,
  _maritimes,
  _north,
];

/// What there is to see: where the car is, and what is on the road.
class RoadView {
  const RoadView({
    required this.z,
    required this.length,
    required this.x,
    required this.time,
    this.lean = 0,
    this.speed = 1,
    this.bump = 0,
    this.spin = 0,
    this.boost = 0,
    this.flash = 0,
    this.braking = false,
    this.done = false,
    this.motion = true,
    this.things = const [],
    this.rivals = const [],
  });

  final double z;
  final double length;
  final double x;
  final double time;
  final double lean;

  /// A share of top speed.
  final double speed;
  final double bump;
  final double spin;
  final double boost;
  final double flash;
  final bool braking;
  final bool done;
  final bool motion;
  final List<RoadThing> things;
  final List<Rival> rivals;
}

/// Paints the road, a row of pixels at a time.
class RoadScene {
  static const _depth = 190.0;
  static const _rows = 120;
  static const _near = 3.2;

  final _ground = PixelBatch(2600);
  final _shine = PixelBatch(400);
  final _ys = List<double>.filled(_rows + 1, 0);
  final _xs = List<double>.filled(_rows + 1, 0);
  final _ws = List<double>.filled(_rows + 1, 0);
  final _clip = List<double>.filled(_rows + 1, 0);

  /// How far the ranges have slid, so they turn with the road.
  double _turned = 0;
  double _lastZ = 0;

  static double _depthOf(int i) => _near + math.pow(i / _rows, 2.1) * _depth;

  PixelMood paint(PixelCanvas c, RoadView v) {
    final art = PixelAtlas.get('canada', onReady: StageShaders.instance.notify);
    if (art == null) {
      c.color.drawColor(const Color(0xFF69A9E6), BlendMode.src);
      return const PixelMood();
    }
    final w = c.width.toDouble();
    final h = c.height.toDouble();
    final horizon = (h * 0.46).roundToDouble();

    final at = (v.z / v.length).clamp(0.0, 1.0) * 10;
    final i0 = at.floor().clamp(0, 9);
    final a = _lands[i0];
    final b = _lands[v.done ? 9 : math.min(9, i0 + 1)];
    // The country changes over the last stretch of each province.
    final blend = v.done || identical(a, b)
        ? (v.done ? 1.0 : 0.0)
        : ((at - i0 - 0.72) / 0.28).clamp(0.0, 1.0);
    final snow = a.snow + (b.snow - a.snow) * blend;

    final step = v.z - _lastZ;
    if (step > 0 && step < 60) _turned += bendAt(v.z) * step * 0.09;
    _lastZ = v.z;

    // The sky fades across; the ranges in front of it rise and sink.
    _sky(c, art, a.art, horizon, 1);
    if (blend > 0 && a.art != b.art) _sky(c, art, b.art, horizon, blend);
    if (a.art == b.art) {
      _ranges(c, art, a.art, horizon, 0);
    } else {
      final k = blend * 2;
      if (k < 1) {
        _ranges(c, art, a.art, horizon, k * 60);
      } else {
        _ranges(c, art, b.art, horizon, (2 - k) * 60);
      }
    }

    _project(v, w, h, horizon);
    final near = Color.lerp(a.near, b.near, blend)!;
    final far = Color.lerp(a.far, b.far, blend)!;
    final other = Color.lerp(a.grass, b.grass, blend)!;
    final air = Color.lerp(far, const Color(0xFF6A86B4), snow * 0.7)!;
    c.rect(0, horizon - 1, w, h - horizon + 1, far);
    _road(c, v, w, h, near, far, other, air, snow);
    _standing(c, art, v, w, h, a, b, blend, air, snow);
    _car(c, art, v, w, h, snow);

    final light = Color.lerp(a.light, b.light, blend)!;
    final sunset = a.art == 'prairies'
        ? 1 - blend
        : b.art == 'prairies'
        ? blend
        : 0.0;
    return PixelMood(
      ambient: light,
      ambientPower: 1.0 - 0.45 * snow,
      grade: Grade.canada,
      wet: 0.8,
      fog: const Color(0xFFB4C8E0),
      fogDensity: v.motion ? 0.09 * snow : 0,
      weather: v.motion && snow > 0.05 ? Weather.snow : Weather.none,
      weatherAmount: snow,
      bloom: 0.8 + 0.4 * snow,
      depthOfField: 0.55,
      focus: 0.72,
      focusHeight: 0.38,
      fringe: v.motion ? 0.3 + v.boost * 1.6 : 0.3,
      vignette: 0.34,
      sun: sunset > 0.1 ? Offset(_sunAt(w), horizon - 26) : null,
      shafts: sunset * 0.7,
      flare: v.motion ? sunset * 0.8 + 0.25 * snow : 0,
      exposure: 1.18,
      flash: v.motion ? v.flash * 0.35 : 0,
      camera: Offset(_turned, -v.z * 0.9),
      time: v.motion ? v.time : 0,
    );
  }

  /// Where the prairie sun stands in the turning sky.
  double _sunAt(double w) {
    final x = (286 - _turned * 0.25) % 384;
    return x > w ? x - 384 : x;
  }

  void _wrap(
    PixelCanvas c,
    PixelAtlas art,
    String name,
    double shift,
    double top, [
    double opacity = 1,
  ]) {
    final wide = art[name]!.src.width;
    for (var x = -(shift % wide); x < c.width; x += wide) {
      c.sprite(art, name, x, top, opacity: opacity);
    }
  }

  void _sky(
    PixelCanvas c,
    PixelAtlas art,
    String land,
    double horizon,
    double opacity,
  ) {
    final tall = art['${land}_sky']!.src.height;
    // On a tall stage the first row of the sky carries on up.
    if (horizon > tall) {
      final src = art['${land}_sky']!.src;
      c.color.drawImageRect(
        art.image,
        Rect.fromLTWH(src.left + 2, src.top, 1, 1),
        Rect.fromLTWH(0, 0, c.width.toDouble(), horizon - tall + 1),
        Paint()..color = Color.fromRGBO(255, 255, 255, opacity),
      );
    }
    _wrap(c, art, '${land}_sky', _turned * 0.25, horizon - tall, opacity);
  }

  void _ranges(
    PixelCanvas c,
    PixelAtlas art,
    String land,
    double horizon,
    double sink,
  ) {
    c.save();
    c.clipRect(Rect.fromLTWH(0, 0, c.width.toDouble(), horizon));
    for (final (name, turn, lift) in [
      ('${land}_far', 0.5, land == 'maritimes' ? 0.0 : 10.0),
      ('${land}_near', 1.0, 0.0),
    ]) {
      final tall = art[name]!.src.height;
      final low = name == 'maritimes_near' ? 14.0 : 0.0;
      _wrap(c, art, name, _turned * turn, horizon - tall - lift + sink + low);
    }
    c.restore();
  }

  /// Works out every row of the road, near to far: where its middle is on
  /// the stage, half its width, and its height.
  void _project(RoadView v, double w, double h, double horizon) {
    final hill = hillAt(v.z);
    final wide = math.min(w, h * 1.9);
    var bend = 0.0;
    var slide = 0.0;
    for (var i = 0; i <= _rows; i++) {
      final z = _depthOf(i);
      final k = _near / z;
      final dz = i == 0 ? 0.0 : z - _depthOf(i - 1);
      bend += bendAt(v.z + z) * dz * 0.0042;
      slide += bend * dz * 0.14;
      _ws[i] = wide * 0.62 * k;
      _xs[i] = w / 2 + slide * wide * k * 0.5 - v.x * _ws[i] * 0.86;
      _ys[i] =
          horizon +
          (h - horizon) * 1.08 * k -
          (hillAt(v.z + z) - hill) * h * 0.10 * (1 - k);
    }
    var top = h;
    for (var i = 0; i <= _rows; i++) {
      top = math.min(top, _ys[i]);
      _clip[i] = top;
    }
  }

  void _road(
    PixelCanvas c,
    RoadView v,
    double w,
    double h,
    Color near,
    Color far,
    Color other,
    Color air,
    double snow,
  ) {
    _ground.clear();
    _shine.clear();
    const asphalt = Color(0xFF4A4458);
    const asphalt2 = Color(0xFF443E52);
    const edge = Color(0xFFEAF3F3);
    const line = Color(0xFFF7CF5B);
    final verge = Color.lerp(
      const Color(0xFFA98A74),
      const Color(0xFFEAF3F3),
      snow,
    )!;
    for (var i = _rows - 1; i >= 0; i--) {
      final y0 = _ys[i];
      final y1 = _ys[i + 1];
      if (y1 >= y0) continue;
      final z = v.z + _depthOf(i);
      final haze = math.pow(i / _rows, 1.6) * 0.85;
      final band = (z / 14).floor().isEven;
      final short = (z / 7).floor().isEven;
      Color tone(Color k) => Color.lerp(k, air, haze.toDouble())!;
      final land = tone(Color.lerp(band ? near : other, far, i / _rows)!);
      final road = tone(band ? asphalt : asphalt2);
      final kerb = tone(
        short ? const Color(0xFFC43C43) : const Color(0xFFEAF3F3),
      );
      final top = y1.floorToDouble();
      final bottom = math.min(h, y0.floorToDouble());
      for (var y = math.max(0.0, top); y < bottom; y++) {
        final t = ((y0 - y) / (y0 - y1)).clamp(0.0, 1.0);
        final x = _xs[i] + (_xs[i + 1] - _xs[i]) * t;
        final hw = _ws[i] + (_ws[i + 1] - _ws[i]) * t;
        void strip(double from, double to, Color k) => _ground.add(
          math.max(0, (x + hw * from).roundToDouble()),
          y,
          math.min(w, (x + hw * to).roundToDouble()),
          y + 1,
          k,
        );
        _ground.add(0, y, w, y + 1, land);
        strip(-1.30, 1.30, tone(verge));
        strip(-1.10, 1.10, snow > 0.5 ? tone(verge) : kerb);
        strip(-1.02, 1.02, road);
        strip(-0.96, -0.92, tone(edge));
        strip(0.92, 0.96, tone(edge));
        if ((z / 11).floor() % 3 != 0) {
          strip(-0.33, -0.31, tone(edge));
          strip(0.31, 0.33, tone(edge));
        }
        if (snow < 0.5 && hw > 30) strip(-0.012, 0.012, tone(line));
        if (snow > 0.02) {
          // Tracks worn through the snow, with black ice in them.
          final drift = 0.10 + 0.05 * math.sin(z * 0.21);
          final white = tone(const Color(0xFFDCE8F2))
              .withValues(alpha: snow * 0.8);
          strip(-1.02, -0.86 + drift, white);
          strip(0.86 - drift, 1.02, white);
          strip(-0.24, -0.14, white);
          strip(0.14 + drift * 0.4, 0.24, white);
          _shine.add(
            math.max(0, (x - hw * 0.86).roundToDouble()),
            y,
            math.min(w, (x + hw * 0.86).roundToDouble()),
            y + 1,
            PixelCanvas.matter(gloss: 0.46),
          );
        }
      }
    }
    c.batch(_ground);
    if (snow > 0.02) c.batch(_shine, onSurface: true);
  }

  /// Where a thing [z] ahead and [x] across the road stands on the stage:
  /// its spot, half the road's width there, and the row.
  (Offset, double, int)? _place(double z, double x) {
    if (z < _near || z > _depth) return null;
    final f = math.pow((z - _near) / _depth, 1 / 2.1) * _rows;
    final i = f.floor().clamp(0, _rows - 1);
    final t = f - i;
    final hw = _ws[i] + (_ws[i + 1] - _ws[i]) * t;
    final at = Offset(
      _xs[i] + (_xs[i + 1] - _xs[i]) * t + hw * x,
      _ys[i] + (_ys[i + 1] - _ys[i]) * t,
    );
    if (at.dy > _clip[i] + 2) return null;
    return (at, hw, i);
  }

  void _standing(
    PixelCanvas c,
    PixelAtlas art,
    RoadView v,
    double w,
    double h,
    _Land a,
    _Land b,
    double blend,
    Color air,
    double snow,
  ) {
    final draws = <(double, VoidCallback)>[];
    void put(
      String name,
      double z,
      double x,
      double size, {
      int frame = 0,
      bool flip = false,
      double glow = 0,
      double lift = 0,
      bool shade = true,
      void Function(Offset at, double scale)? then,
    }) {
      final spot = _place(z, x);
      if (spot == null) return;
      final (at, hw, _) = spot;
      // Half a road is 150 pixels of the art's own scale up close.
      final scale = hw / 150 * size;
      final s = art[name]!;
      if (at.dx < -s.src.width * scale || at.dx > w + s.src.width * scale) {
        return;
      }
      draws.add((
        z,
        () {
          if (shade) c.shadow(at.dx, at.dy, s.src.width * scale * 0.7, 0.3);
          c.sprite(
            art,
            name,
            at.dx,
            at.dy - lift * scale,
            frame: frame,
            flip: flip,
            scale: scale,
            glow: glow,
            flash: air,
            flashAmount: (math.pow(z / _depth, 1.3) * 0.8).toDouble(),
          );
          then?.call(at, scale);
        },
      ));
    }

    // Trees, rocks and landmarks, the same ones every time they are passed.
    const gap = 9.0;
    for (
      var n = ((v.z + _depth) / gap).floor();
      n * gap > v.z + _near + 0.2;
      n--
    ) {
      final z = n * gap - v.z;
      for (final side in const [-1, 1]) {
        final r = math.Random(n * 2 + (side > 0 ? 1 : 0));
        final land = r.nextDouble() < blend ? b : a;
        final roll = r.nextDouble();
        if (n % 17 == (side > 0 ? 3 : 11) && land.landmarks.isNotEmpty) {
          put(
            land.landmarks[r.nextInt(land.landmarks.length)],
            z,
            side * (2.3 + r.nextDouble() * 0.6),
            3.4,
            flip: side < 0,
          );
          continue;
        }
        if (roll > land.woods || land.standing.isEmpty) continue;
        put(
          land.standing[r.nextInt(land.standing.length)],
          z,
          side * (1.62 + r.nextDouble() * 2.7),
          2.3 + r.nextDouble() * 0.9,
          flip: r.nextBool(),
        );
      }
    }

    final beat = (v.time * 7).floor();
    for (final t in v.things) {
      final z = t.z - v.z;
      if (z > _depth) break;
      if (z < _near || t.gone) continue;
      switch (t.kind) {
        case RoadKind.photo:
          put('camera', z, t.x, 1.8, frame: beat, lift: 6);
        case RoadKind.syrup:
          put('syrup', z, t.x, 1.8, frame: beat, lift: 6);
        case RoadKind.moose:
          put('moose', z, t.x, 2.3, frame: v.motion ? beat : 0);
        case RoadKind.cone:
          put('cone', z, t.x, 2.1);
        case RoadKind.ice:
          put('ice', z, t.x, 2.0, shade: false);
        case RoadKind.sign:
          put('sign', z, t.x, 2.4);
      }
    }
    for (final r in v.rivals) {
      final z = r.z - v.z;
      if (r.warden) {
        put(
          'plow',
          z,
          r.x,
          2.7,
          then: (at, k) {
            c.light(at.dx, at.dy - 70 * k, 130 * k, const Color(0xFF57D6FF), 2);
          },
        );
        continue;
      }
      final turn = (r.goal - r.x) * 2;
      put(
        'car_${r.paint}',
        z,
        r.x,
        2.5,
        frame: turn < -0.4
            ? 0
            : turn > 0.4
            ? 2
            : 1,
        then: (at, k) => _tailLamps(c, at, k, snow),
      );
    }
    final finish = v.length - v.z;
    put('arch', finish, 0, 1.36, shade: false);

    draws.sort((p, q) => q.$1.compareTo(p.$1));
    for (final d in draws) {
      d.$2();
    }
  }

  static void _tailLamps(PixelCanvas c, Offset at, double k, double snow) {
    if (snow < 0.3 || k < 0.25) return;
    for (final s in const [-1, 1]) {
      c.light(
        at.dx + s * 17 * k,
        at.dy - 18 * k,
        36 * k,
        const Color(0xFFFF5040),
        1.2 * snow,
      );
    }
  }

  void _car(
    PixelCanvas c,
    PixelAtlas art,
    RoadView v,
    double w,
    double h,
    double snow,
  ) {
    final wide = math.min(w, h * 1.9);
    final k = (wide / 384 * 1.55).clamp(0.6, 3.0);
    // Whole or half steps, so the car's own pixels stay square.
    final scale = (k * 2).round() / 2;
    final swerve = v.spin > 0 ? math.sin(v.time * 22) * v.spin * 9 : 0.0;
    final x = w / 2 + v.lean * 10 + swerve;
    final hop = v.motion
        ? v.bump.abs() * 2 +
              (v.speed > 0.2 && (v.time * 9).floor().isEven ? 1 : 0)
        : 0.0;
    final y = h - 10 - hop;
    c.shadow(x, h - 9, 52 * scale, 0.45);

    if (v.motion && v.speed > 0.35) {
      // What the wheels throw up: snow, gravel off the road, or sparks of
      // sugar while the syrup burns.
      final loose = snow > 0.4 || v.x.abs() > 1;
      final puff = v.boost > 0
          ? const Color(0xFFFCC34A)
          : snow > 0.4
          ? const Color(0xFFEAF3F3)
          : const Color(0xFFC2A071);
      if (loose || v.boost > 0) {
        for (final s in const [-1, 1]) {
          c.dots(
            [
              for (var i = 0; i < 9; i++)
                Offset(
                  x + s * (17 + (i * 7 + v.time * 60) % 16) * scale * 0.9,
                  y - ((i * 5 + v.time * 44) % 13) * scale * 0.8,
                ),
            ],
            puff,
            glow: v.boost > 0 ? 1 : 0,
            size: 2,
          );
        }
      }
      if (v.boost > 0) {
        for (final s in const [-1, 1]) {
          final len = 6 + 5 * math.sin(v.time * 40 + s);
          c.rect(
            x + s * 9 * scale - 2,
            y - 6 * scale,
            4,
            len,
            const Color(0xFFF3802F),
            glow: 1,
          );
          c.rect(
            x + s * 9 * scale - 1,
            y - 6 * scale,
            2,
            len * 0.6,
            const Color(0xFFFFF6BD),
            glow: 1,
          );
        }
        c.light(x, y, 90, const Color(0xFFFF9A3C), 1.8);
      }
    }
    c.sprite(
      art,
      'car',
      x,
      y,
      frame: v.braking
          ? 3
          : v.lean < -0.35
          ? 0
          : v.lean > 0.35
          ? 2
          : 1,
      scale: scale,
    );
    if (snow > 0.05) {
      // Headlamps on the snow ahead.
      c.light(
        x - 26,
        y - 46,
        84,
        const Color(0xFFFFDC9C),
        0.85 * snow,
        height: 22,
      );
      c.light(
        x + 26,
        y - 46,
        84,
        const Color(0xFFFFDC9C),
        0.85 * snow,
        height: 22,
      );
      c.light(x, y - 82, 100, const Color(0xFFFFDC9C), 0.7 * snow, height: 26);
      c.light(x, y - 30, 60, const Color(0xFFC8D4FF), 0.7 * snow, height: 30);
      _tailLamps(c, Offset(x, y), scale, snow);
    }
    if (v.motion && (v.boost > 0 || v.speed > 1.1)) {
      // The world streaks past at the edges.
      for (var i = 0; i < 14; i++) {
        final a = i * 2.39996 + 0.4;
        final far = 0.62 + ((v.time * 2.6 + i * 0.37) % 1) * 0.6;
        final p = Offset(math.cos(a) * w * 0.55, math.sin(a) * h * 0.6);
        final from = Offset(w / 2, h * 0.5) + p * far;
        final to = Offset(w / 2, h * 0.5) + p * (far + 0.14);
        c.line(
          from.dx,
          from.dy,
          to.dx,
          to.dy,
          const Color(0xB3FFFFFF),
          glow: 0.4,
        );
      }
    }
  }
}
