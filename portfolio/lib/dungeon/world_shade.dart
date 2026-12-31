/// The light baked once for each level of the dungeon: what its torches,
/// braziers and portals throw, with their shadows.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import 'dungeon_map.dart';

/// How far up the screen a wall's face reaches, in tiles.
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

  /// One bounce of light off the walls, traced on a grid a quarter as fine
  /// and spread smoothly between its points.
  static void _bounce(
    Float32List sum,
    int w,
    int h,
    double Function(double x, double y) wall,
  ) {
    const step = 4;
    const rays = 20;
    final gw = w ~/ step + 1;
    final gh = h ~/ step + 1;
    final grid = Float32List(gw * gh * 3);
    final seen = Uint8List(gw * gh);
    for (var gy = 0; gy < gh; gy++) {
      for (var gx = 0; gx < gw; gx++) {
        final x0 = (gx * step + 0.5) / res;
        final y0 = (gy * step + 0.5) / res;
        if (wall(x0, y0) <= 0) continue;
        final at = gy * gw + gx;
        seen[at] = 1;
        for (var i = 0; i < rays; i++) {
          final a = (i + 0.5) * 2 * math.pi / rays;
          final dx = math.cos(a);
          final dy = math.sin(a);
          var t = 0.1;
          var x = x0;
          var y = y0;
          while (t < 7) {
            final d = wall(x0 + dx * t, y0 + dy * t);
            if (d < 0.06) break;
            x = x0 + dx * t;
            y = y0 + dy * t;
            t += math.max(0.12, d);
          }
          if (t >= 7) continue;
          final j =
              ((y * res).floor().clamp(0, h - 1) * w +
                  (x * res).floor().clamp(0, w - 1)) *
              3;
          for (var c = 0; c < 3; c++) {
            // Never more than a wall can hold, so a lamp right against one
            // does not flood the room.
            grid[at * 3 + c] += math.min(2.0, sum[j + c]) * 0.42 / rays;
          }
        }
      }
    }
    for (var j = 0; j < h; j++) {
      for (var i = 0; i < w; i++) {
        final fx = i / step;
        final fy = j / step;
        final x = fx.floor();
        final y = fy.floor();
        var k = 0.0;
        var r = 0.0;
        var g = 0.0;
        var b = 0.0;
        for (var oy = 0; oy < 2; oy++) {
          for (var ox = 0; ox < 2; ox++) {
            final int at =
                math.min<int>(y + oy, gh - 1) * gw +
                math.min<int>(x + ox, gw - 1);
            if (seen[at] == 0) continue;
            final m =
                (ox == 0 ? 1 - (fx - x) : fx - x) *
                (oy == 0 ? 1 - (fy - y) : fy - y);
            k += m;
            r += grid[at * 3] * m;
            g += grid[at * 3 + 1] * m;
            b += grid[at * 3 + 2] * m;
          }
        }
        if (k <= 0) continue;
        final o = (j * w + i) * 3;
        sum[o] += r / k;
        sum[o + 1] += g / k;
        sum[o + 2] += b / k;
      }
    }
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
  ///
  /// With [bounce], rays are then traced from every part of the floor to the
  /// walls round it, bringing back some of the light that falls there.
  factory LevelLight.bake(
    LevelMap map,
    List<GlowLight> lights, {
    bool bounce = false,
  }) {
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

    if (bounce) _bounce(sum, w, h, wall);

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

/// Rings when something the painter was waiting for has arrived: a shader or
/// a level's baked light. With motion reduced nothing else would ask for the
/// frame that shows it.
class ShadeNews extends ChangeNotifier {
  ShadeNews._();

  static final ShadeNews instance = ShadeNews._();

  void ring() => notifyListeners();
}
