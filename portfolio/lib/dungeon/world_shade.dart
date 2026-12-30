/// The lit world: the light baked for each level, and the shader that draws
/// the floor, the walls and what lies beyond them (shaders/world.frag).
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../theme/palette.dart';
import 'dungeon_map.dart';

/// How far up the screen a wall's face reaches, in tiles. The shader has the
/// same number.
const double wallFace = 1.5;

/// A light, in tiles and linear colour.
class GlowLight {
  const GlowLight(
    this.x,
    this.y,
    this.radius,
    this.r,
    this.g,
    this.b, {
    this.height = 0.9,
    this.shadows = true,
  });

  /// From a display colour, [power] times as strong.
  factory GlowLight.of(
    double x,
    double y,
    double radius,
    ui.Color c,
    double power, {
    double height = 0.9,
    bool shadows = true,
  }) => GlowLight(
    x,
    y,
    radius,
    c.r * c.r * power,
    c.g * c.g * power,
    c.b * c.b * power,
    height: height,
    shadows: shadows,
  );

  final double x;
  final double y;
  final double radius;
  final double r;
  final double g;
  final double b;

  /// Above the floor, in tiles.
  final double height;
  final bool shadows;
}

/// Everything about a level that does not move, worked out once: how far
/// each point is from a wall, and how much light reaches it from the torches,
/// braziers and portals, with the shadows walls and pillars throw.
class LevelLight {
  LevelLight._(this.map, this._width, this._height);

  /// Samples per tile.
  static const int res = 8;

  /// Distances are kept up to this many tiles.
  static const double _reach = 3;

  final LevelMap map;
  final int _width;
  final int _height;

  late final Float32List _light = Float32List(_width * _height * 3);

  ui.Image? grid;
  ui.Image? field;
  ui.Image? light;
  ui.Image? direction;

  bool _disposed = false;

  bool get ready =>
      grid != null && field != null && light != null && direction != null;

  void dispose() {
    _disposed = true;
    grid?.dispose();
    field?.dispose();
    light?.dispose();
    direction?.dispose();
    grid = field = light = direction = null;
  }

  /// The baked light at a point in tiles, linear.
  (double, double, double) at(double x, double y) {
    final ix = (x * res).floor().clamp(0, _width - 1);
    final iy = (y * res).floor().clamp(0, _height - 1);
    final i = (iy * _width + ix) * 3;
    return (_light[i], _light[i + 1], _light[i + 2]);
  }

  /// The row of the wall's foot, if [x], [y] lies on a wall face, else -1.
  static double _faceBase(LevelMap m, double x, double y) {
    final cx = x.floor();
    final cy = y.floor();
    if (m.isFloor(Cell(cx, cy))) return -1;
    for (var k = 1; k <= 2; k++) {
      if (m.isFloor(Cell(cx, cy + k))) {
        return cy + k - y < wallFace ? (cy + k).toDouble() : -1;
      }
    }
    return -1;
  }

  /// Bakes [map]. The pictures arrive a moment later, and [ready] turns true.
  factory LevelLight.bake(LevelMap map, List<GlowLight> lights) {
    final w = map.width * res;
    final h = map.height * res;
    final out = LevelLight._(map, w, h);
    final pillars = [
      for (final p in map.props)
        if (p.kind == PropKind.pillar)
          (p.at.x + 0.5, p.at.y + 0.62, 0.36)
        else if (p.kind == PropKind.brazier)
          (p.at.x + 0.5, p.at.y + 0.72, 0.16)
        else if (p.kind == PropKind.chest)
          (p.at.x + 0.5, p.at.y + 0.6, 0.34),
    ];

    // Distance to the nearest wall (or pillar) from inside, and to the
    // nearest room from outside.
    final dist = Float32List(w * h);
    final rim = Float32List(w * h);
    final base = Float32List(w * h);
    const n = 3;
    for (var j = 0; j < h; j++) {
      final y = (j + 0.5) / res;
      final cy = y.floor();
      for (var i = 0; i < w; i++) {
        final x = (i + 0.5) / res;
        final cx = x.floor();
        final at = j * w + i;
        final inside = map.isFloor(Cell(cx, cy));
        var best = _reach * _reach;
        var room = _reach * _reach;
        for (var oy = -n; oy <= n; oy++) {
          for (var ox = -n; ox <= n; ox++) {
            final c = Cell(cx + ox, cy + oy);
            final floor = map.isFloor(c);
            if (floor == inside && (inside || !floor)) continue;
            final dx = math.max(0.0, math.max(c.x - x, x - c.x - 1));
            final dy = math.max(0.0, math.max(c.y - y, y - c.y - 1));
            final d = dx * dx + dy * dy;
            if (d < best) best = d;
            if (floor) {
              // The room as it is seen: its floor and the face above it.
              final top = map.isFloor(Cell(c.x, c.y - 1)) ? 0.0 : wallFace;
              final fy = math.max(0.0, math.max(c.y - top - y, y - c.y - 1));
              final f = dx * dx + fy * fy;
              if (f < room) room = f;
            }
          }
        }
        var d = math.sqrt(best);
        if (inside) {
          for (final (px, py, pr) in pillars) {
            final dx = x - px;
            final dy = (y - py) * 1.25;
            final q = math.sqrt(dx * dx + dy * dy) - pr;
            if (q < d) d = q;
          }
        } else {
          d = -d;
        }
        dist[at] = d;
        rim[at] = inside ? 0 : math.sqrt(room);
        base[at] = inside ? -1 : _faceBase(map, x, y);
      }
    }

    double wall(double x, double y) {
      final ix = (x * res).floor();
      final iy = (y * res).floor();
      if (ix < 0 || iy < 0 || ix >= w || iy >= h) return -1;
      return dist[iy * w + ix];
    }

    double seen(double x, double y, GlowLight l) {
      if (!l.shadows) return 1;
      final dx = l.x - x;
      final dy = l.y - y;
      final len = math.sqrt(dx * dx + dy * dy);
      if (len < 0.35) return 1;
      var t = 0.14;
      var s = 1.0;
      // Stop short of the lamp itself: a brazier must not shade its own fire.
      while (t < len - 0.32) {
        final q = wall(x + dx / len * t, y + dy / len * t);
        final k = 0.5 + 0.5 * q / (0.11 * t + 0.04);
        if (k < s) s = k;
        if (s <= 0) return 0;
        t += math.max(0.08, q);
      }
      return s * s * (3 - 2 * s);
    }

    final sum = out._light;
    final lean = Float32List(w * h * 3);
    for (final l in lights) {
      final x0 = ((l.x - l.radius) * res).floor().clamp(0, w - 1);
      final x1 = ((l.x + l.radius) * res).ceil().clamp(0, w - 1);
      final y0 = ((l.y - l.radius - wallFace) * res).floor().clamp(0, h - 1);
      final y1 = ((l.y + l.radius) * res).ceil().clamp(0, h - 1);
      for (var j = y0; j <= y1; j++) {
        for (var i = x0; i <= x1; i++) {
          final at = j * w + i;
          final x = (i + 0.5) / res;
          final y = (j + 0.5) / res;
          if (rim[at] > 1.6) continue;
          final b = base[at];
          double dx, dy, dz, k;
          if (b >= 0) {
            // A wall face: x along it, y down it, z out into the room.
            dx = l.x - x;
            dy = (b - y) - l.height;
            dz = l.y - b;
            if (dz < -0.05) continue;
            dz = math.max(dz, 0.12);
          } else {
            dx = l.x - x;
            dy = l.y - y;
            dz = l.height;
          }
          final d2 = dx * dx + dy * dy + dz * dz;
          final f = 1 - d2 / (l.radius * l.radius);
          if (f <= 0) continue;
          final len = math.sqrt(d2);
          k = f * f * (0.35 + 0.65 * dz / len) / (0.55 + 0.45 * d2);
          if (rim[at] > 0 && b < 0) {
            k *= 0.5;
          } else {
            k *= seen(x, b >= 0 ? b + 0.1 : y, l);
          }
          if (k <= 0.0005) continue;
          final o = at * 3;
          sum[o] += l.r * k;
          sum[o + 1] += l.g * k;
          sum[o + 2] += l.b * k;
          final m = (l.r + l.g + l.b) * k;
          lean[o] += dx / len * m;
          lean[o + 1] += dy / len * m;
          lean[o + 2] += m;
        }
      }
    }

    int byte(double v) => (v.clamp(0.0, 1.0) * 255).round();
    final fieldPx = Uint8List(w * h * 4);
    final lightPx = Uint8List(w * h * 4);
    final dirPx = Uint8List(w * h * 4);
    for (var at = 0; at < w * h; at++) {
      final p = at * 4;
      final o = at * 3;
      fieldPx[p] = byte(dist[at] / 6 + 0.5);
      fieldPx[p + 1] = byte(rim[at] / _reach);
      fieldPx[p + 3] = 255;
      for (var c = 0; c < 3; c++) {
        lightPx[p + c] = byte(math.sqrt(sum[o + c] / 4));
      }
      lightPx[p + 3] = 255;
      final m = lean[o + 2];
      final lx = m > 0 ? lean[o] / m : 0.0;
      final ly = m > 0 ? lean[o + 1] / m : 0.0;
      dirPx[p] = byte(lx * 0.5 + 0.5);
      dirPx[p + 1] = byte(ly * 0.5 + 0.5);
      dirPx[p + 2] = byte(math.sqrt(lx * lx + ly * ly));
      dirPx[p + 3] = 255;
    }
    final gridPx = Uint8List(map.width * map.height * 4);
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        final p = (y * map.width + x) * 4;
        gridPx[p] = map.isFloor(Cell(x, y)) ? 255 : 0;
        gridPx[p + 3] = 255;
      }
    }

    void upload(Uint8List px, int pw, int ph, void Function(ui.Image) set) {
      ui.decodeImageFromPixels(px, pw, ph, ui.PixelFormat.rgba8888, (img) {
        if (out._disposed) {
          img.dispose();
        } else {
          set(img);
          if (out.ready) ShadeNews.instance.ring();
        }
      });
    }

    upload(gridPx, map.width, map.height, (i) => out.grid = i);
    upload(fieldPx, w, h, (i) => out.field = i);
    upload(lightPx, w, h, (i) => out.light = i);
    upload(dirPx, w, h, (i) => out.direction = i);
    return out;
  }
}

/// The mood of a place: how much light there is without any lamp, and how
/// strong the hero's own light is.
class Mood {
  const Mood(this.r, this.g, this.b, {this.hero = 0.5, this.lamp = 1.5});

  final double r;
  final double g;
  final double b;
  final double hero;
  final double lamp;

  static Mood of(World? realm) => switch (realm) {
    null => const Mood(0.105, 0.098, 0.150, hero: 0.42, lamp: 1.5),
    World.synapse => const Mood(0.095, 0.080, 0.190, hero: 0.55, lamp: 1.3),
    World.centuries => const Mood(0.075, 0.115, 0.190, hero: 0.55, lamp: 1.5),
    World.canada => const Mood(0.110, 0.150, 0.205, hero: 0.50, lamp: 1.3),
    World.alef => const Mood(0.145, 0.085, 0.060, hero: 0.55, lamp: 1.3),
  };
}

/// Rings when something the painter was waiting for has arrived: a shader or
/// a level's baked light. With motion reduced nothing else would ask for the
/// frame that shows it.
class ShadeNews extends ChangeNotifier {
  ShadeNews._();

  static final ShadeNews instance = ShadeNews._();

  void ring() => notifyListeners();
}

/// The world shader and the pictures bound to it.
class WorldShade {
  WorldShade._();

  static const int maxDynamic = 12;
  static const int rings = 3;

  static ui.FragmentShader? _shader;
  static bool _tried = false;
  static final List<ui.Image?> _bound = List.filled(9, null);

  /// For tests and the lab: draw the plain way.
  static bool enabled = true;

  /// Full detail, or fewer passes for a machine that cannot keep up.
  static bool fine = true;

  static bool get loaded => _shader != null;

  /// Whether the lit world has been drawn at least once, so the page can
  /// lift its curtain.
  static bool shown = false;

  /// Whether the last frame was lit. The view clears it when it changes
  /// level, and holds its flash until it is true again.
  static bool lit = false;

  static double _slowFor = 0;

  /// Told how long each frame took. A machine that stays well under forty
  /// frames a second for two seconds drops to the plainer shading for good:
  /// flipping back and forth would be worse than either.
  static void pace(double dt) {
    if (!fine || !shown) return;
    _slowFor = dt > 1 / 38 ? _slowFor + dt : math.max(0, _slowFor - dt * 2);
    if (_slowFor > 2) fine = false;
  }

  static late ui.UniformVec2Slot _map;
  static late ui.UniformFloatSlot _tile;
  static late ui.UniformFloatSlot _time;
  static late ui.UniformFloatSlot _realm;
  static late ui.UniformFloatSlot _quality;
  static late ui.UniformFloatSlot _floorSpan;
  static late ui.UniformFloatSlot _wallSpan;
  static late ui.UniformVec3Slot _accent;
  static late ui.UniformVec3Slot _ambient;
  static late ui.UniformVec4Slot _carpet;
  static late ui.UniformVec4Slot _lamp;
  static late ui.UniformVec4Slot _hero;
  static late ui.UniformArray<ui.UniformVec4Slot> _ring;
  static late ui.UniformFloatSlot _dynCount;
  static late ui.UniformArray<ui.UniformVec4Slot> _dyn;
  static late ui.UniformArray<ui.UniformVec4Slot> _dynColor;

  /// Starts loading the shader, once.
  static void load() {
    if (_tried) return;
    _tried = true;
    ui.FragmentProgram.fromAsset('shaders/world.frag').then((p) {
      final sh = p.fragmentShader();
      _map = sh.getUniformVec2('uMap');
      _tile = sh.getUniformFloat('uTile');
      _time = sh.getUniformFloat('uTime');
      _realm = sh.getUniformFloat('uRealm');
      _quality = sh.getUniformFloat('uQuality');
      _floorSpan = sh.getUniformFloat('uFloorSpan');
      _wallSpan = sh.getUniformFloat('uWallSpan');
      _accent = sh.getUniformVec3('uAccent');
      _ambient = sh.getUniformVec3('uAmbient');
      _carpet = sh.getUniformVec4('uCarpet');
      _lamp = sh.getUniformVec4('uLamp');
      _hero = sh.getUniformVec4('uHero');
      _ring = sh.getUniformVec4Array('uRing');
      _dynCount = sh.getUniformFloat('uDynCount');
      _dyn = sh.getUniformVec4Array('uDyn');
      _dynColor = sh.getUniformVec4Array('uDynColor');
      _shader = sh;
      ShadeNews.instance.ring();
    }, onError: (Object _) {});
  }

  /// Draws the part of the level inside [view] (world pixels, the space the
  /// canvas is in). Answers false when anything it needs is still loading.
  static bool paint(
    ui.Canvas canvas, {
    required ui.Rect view,
    required LevelMap map,
    required LevelLight baked,
    required Map<String, ui.Image> stone,
    required ui.Image? noise,
    required double tile,
    required double time,
    required ui.Color accent,
    required Mood mood,
    required bool dark,
    required ui.Offset hero,
    required GlowLight lamp,
    required List<GlowLight> dynamic,
    required List<(double, double, double, double)> inlays,
  }) {
    load();
    final sh = _shader;
    final biome = map.realm?.name ?? 'hub';
    final floor = stone['${biome}_floor'];
    final floorH = stone['${biome}_floor_h'];
    final wall = stone['${biome}_wall'];
    final wallH = stone['${biome}_wall_h'];
    if (!enabled ||
        sh == null ||
        !baked.ready ||
        noise == null ||
        floor == null ||
        floorH == null ||
        wall == null ||
        wallH == null) {
      return false;
    }
    for (final (i, img) in [
      baked.grid!,
      baked.field!,
      baked.light!,
      baked.direction!,
      floor,
      floorH,
      wall,
      wallH,
      noise,
    ].indexed) {
      if (identical(_bound[i], img)) continue;
      sh.setImageSampler(
        i,
        img,
        filterQuality: i == 0 ? ui.FilterQuality.none : ui.FilterQuality.low,
      );
      _bound[i] = img;
    }

    _map.set(map.width.toDouble(), map.height.toDouble());
    _tile.set(tile);
    _time.set(time % 3600);
    _realm.set(map.realm == null ? 0 : map.realm!.index + 1);
    _quality.set(fine ? 1 : 0);
    // The relief maps are half the size of the textures they came from, at
    // 128 pixels to a tile.
    _floorSpan.set(floorH.width / 128);
    _wallSpan.set(wallH.width / 128);
    _accent.set(accent.r * accent.r, accent.g * accent.g, accent.b * accent.b);
    final day = dark ? 1.0 : 2.1;
    _ambient.set(mood.r * day, mood.g * day, mood.b * day);
    final c = map.carpet;
    if (c == null) {
      _carpet.set(0, 0, 0, 0);
    } else {
      _carpet.set(
        c.left - 0.25,
        c.top.toDouble(),
        c.right + 1.25,
        c.bottom + 1.0,
      );
    }
    _lamp.set(lamp.x, lamp.y, lamp.radius, mood.lamp);
    _hero.set(hero.dx, hero.dy, 6.5, mood.hero * (dark ? 1 : 1.5));
    for (var i = 0; i < rings; i++) {
      if (i < inlays.length) {
        final (x, y, r, g) = inlays[i];
        _ring[i].set(x, y, r, g);
      } else {
        _ring[i].set(0, 0, 0, 0);
      }
    }
    final n = math.min(dynamic.length, maxDynamic);
    _dynCount.set(n.toDouble());
    for (var i = 0; i < n; i++) {
      final l = dynamic[i];
      _dyn[i].set(l.x, l.y, 1 / math.max(0.01, l.radius * l.radius), l.height);
      _dynColor[i].set(l.r, l.g, l.b, 1);
    }
    canvas.drawRect(view, ui.Paint()..shader = sh);
    shown = true;
    return true;
  }
}
