/// The dungeon in pixels: the level built once from its tiles, everything
/// that stands and moves on it, and how it is lit and filmed.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Hero;

import '../pixel/pixel_stage.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart' show displayStyle, hudStyle;
import 'dungeon_engine.dart';
import 'dungeon_map.dart';
import 'dungeon_sprites.dart';
import 'world_shade.dart' show GlowLight, LevelLight;

/// Art pixels to a tile.
const double kTile = 16;

/// Something purely for looks, standing against a wall.
typedef _Decor = ({String name, double x, double y, bool flip});

/// What a level never changes: its floor and walls as one picture, and the
/// light its torches throw.
class _Level {
  _Level(this.still, this.light, this.decor);

  final ui.Image still;
  final LevelLight light;
  final List<_Decor> decor;

  void dispose() {
    still.dispose();
    light.dispose();
  }
}

/// Paints one level of the dungeon. Make a new one for each engine, and
/// dispose it with it.
class PixelDungeon {
  PixelDungeon(this.engine, {required this.dark});

  final DungeonEngine engine;

  /// Night, or the brighter hall of the light theme.
  bool dark;

  _Level? _level;
  String _lightKey = '';
  LevelLight? _nextLight;

  static const _night = AppPalette(dark: true);

  LevelMap get map => engine.map;
  double get t => engine.motion ? engine.time : 0;
  Color get realmColor =>
      map.realm == null ? const Color(0xFF8E96F0) : _night.world(map.realm!);

  /// The hall's stone everywhere but in the Alef realm.
  String get _biome => map.realm == World.alef ? 'alef' : 'hub';

  /// Whether the level has been built and lit, so there is something to see.
  bool get ready => _level != null;

  void dispose() {
    _level?.dispose();
    _nextLight?.dispose();
    _level = null;
    _nextLight = null;
  }

  /// The hall's portals are always open. A realm's exit is sealed until its
  /// last chamber is clear.
  bool sealed(Prop p) => p == map.exit && !engine.exitActive;

  // The level -------------------------------------------------------------------

  _Level? _ready(PixelAtlas art) {
    final key = [
      for (final p in map.props)
        if (p.kind == PropKind.portal) sealed(p) ? '0' : '1',
    ].join();
    final next = _nextLight;
    final have = _level;
    if (next != null && next.ready) {
      _nextLight = null;
      if (have == null) {
        return _level = _Level(_build(art), next, _furnish());
      }
      have.light.dispose();
      return _level = _Level(have.still, next, have.decor);
    }
    if (next == null && _lightKey != key) {
      _lightKey = key;
      _nextLight = LevelLight.bake(map, _fixedLights(), bounce: true);
    }
    return have;
  }

  /// The lights that never move.
  List<GlowLight> _fixedLights() => [
    for (final c in map.torches)
      GlowLight.of(
        c.x + 0.5,
        c.y + 1.18,
        5.0,
        const Color(0xFFFFBC80),
        2.1,
        height: 0.95,
      ),
    for (final p in map.props)
      ...switch (p.kind) {
        PropKind.brazier => [
          GlowLight.of(
            p.at.x + 0.5,
            p.at.y + 0.6,
            5.8,
            const Color(0xFFFFB070),
            2.4,
            height: 0.8,
          ),
        ],
        PropKind.portal => [
          GlowLight.of(
            p.at.x + 0.5,
            p.at.y + 1.0,
            sealed(p) ? 4.2 : 5.4,
            _night.world(p.world!),
            sealed(p) ? 1.5 : 2.4,
            height: 0.8,
            shadows: false,
          ),
        ],
        PropKind.crystal => [
          GlowLight.of(
            p.at.x + 0.5,
            p.at.y + 0.9,
            5.0,
            const Color(0xFFFF9CC0),
            1.7,
            height: 0.9,
            shadows: false,
          ),
        ],
        _ => const <GlowLight>[],
      },
  ];

  bool _nearFloor(int x, int y, int reach) {
    for (var dy = -reach; dy <= reach; dy++) {
      for (var dx = -reach; dx <= reach; dx++) {
        if (map.isFloor(Cell(x + dx, y + dy))) return true;
      }
    }
    return false;
  }

  /// Whether a wall's face, a tile and a half tall, covers this cell or its
  /// lower half.
  bool _face(int x, int y) =>
      !map.isFloor(Cell(x, y)) && map.isFloor(Cell(x, y + 1));

  ui.Image _build(PixelAtlas art) {
    final w = map.width * 16;
    final h = map.height * 16;
    final c = PixelCanvas(w, h);
    final r = math.Random(map.id.hashCode & 0xffff);
    final image = art.image;

    void tile(
      String name,
      double x,
      double y,
      double sx,
      double sy, [
      Size s = const Size(16, 16),
    ]) {
      final src = art[name]!.src;
      c.blit(
        image,
        Rect.fromLTWH(src.left + sx, src.top + sy, s.width, s.height),
        Offset(x, y),
      );
    }

    // The void, and rock round the rooms that thins out into it.
    c.color.drawRect(
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..color = const Color(0xFF0B0713),
    );
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        if (map.isFloor(Cell(x, y)) || !_nearFloor(x, y, 2)) continue;
        tile('${_biome}_rock', x * 16.0, y * 16.0, x % 4 * 16, y % 4 * 16);
        if (!_nearFloor(x, y, 1)) {
          // Dithered away at the far edge.
          c.dots([
            for (var j = 0; j < 16; j++)
              for (var i = j % 2; i < 16; i += 2)
                Offset(x * 16.0 + i, y * 16.0 + j),
          ], const Color(0xFF0B0713));
        }
      }
    }

    // Floors.
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        if (!map.isFloor(Cell(x, y))) continue;
        final hot =
            _biome == 'alef' && (y ~/ 4) % 2 == 1 && y % 4 != 0 && x ~/ 4 != 2;
        tile(
          hot ? 'alef_floor_hot' : '${_biome}_floor',
          x * 16.0,
          y * 16.0,
          x % 4 * 16,
          y % 4 * 16,
        );
      }
    }
    _inlays(c);
    final rug = map.carpet;
    if (rug != null) {
      for (var y = rug.top; y <= rug.bottom; y++) {
        c.sprite(art, 'rug', (rug.left + 0.5) * 16, y * 16.0 + 15);
      }
      c.rect(rug.left * 16.0 - 4, rug.bottom * 16.0 + 16, 24, 1, _shade(0.5));
    }

    // Puddles and litter, clear of anything that stands there.
    final open = [
      for (var y = 1; y < map.height - 1; y++)
        for (var x = 1; x < map.width - 1; x++)
          if (map.isOpen(Cell(x, y)) &&
              map.isFloor(Cell(x, y - 1)) &&
              !(rug?.contains(Cell(x, y)) ?? false))
            Cell(x, y),
    ];
    if (_biome == 'hub') {
      for (final (name, at) in [
        ('pool_0', const Offset(9.2, 13.4)),
        ('pool_1', const Offset(21.2, 10.4)),
        ('pool_1', const Offset(18.0, 21.6)),
      ]) {
        if (map.isHub) c.sprite(art, name, at.dx * 16, at.dy * 16 + 12);
      }
    }
    final litter = _biome == 'hub'
        ? const ['pebbles_0', 'pebbles_1', 'tuft_0', 'tuft_1', 'mushrooms']
        : const ['pebbles_0', 'pebbles_1', 'bones', 'bones'];
    for (final at in open) {
      if (r.nextDouble() > 0.075) continue;
      final byWall =
          !map.isFloor(Cell(at.x - 1, at.y)) ||
          !map.isFloor(Cell(at.x + 1, at.y)) ||
          !map.isFloor(Cell(at.x, at.y - 2));
      final name = litter[byWall ? r.nextInt(litter.length) : r.nextInt(2)];
      c.sprite(
        art,
        name,
        at.x * 16 + 8.0 + r.nextInt(5) - 2,
        at.y * 16 + 12.0 + r.nextInt(3),
        flip: r.nextBool(),
      );
    }

    // Walls and the shade under them.
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        final px = x * 16.0;
        final py = y * 16.0;
        if (map.isFloor(Cell(x, y))) {
          if (!map.isFloor(Cell(x, y - 1))) {
            for (final (k, a) in const [(0, 0.55), (3, 0.38), (7, 0.2)]) {
              c.rect(px, py + k, 16, k == 0 ? 3 : 4, _shade(a));
            }
          }
          if (!map.isFloor(Cell(x - 1, y))) {
            c.rect(px, py, 2, 16, _shade(0.4));
            c.rect(px + 2, py, 2, 16, _shade(0.18));
          }
          if (!map.isFloor(Cell(x + 1, y))) {
            c.rect(px + 14, py, 2, 16, _shade(0.3));
          }
        } else if (_face(x, y)) {
          tile('${_biome}_wall', px, py - 8, x % 4 * 16, 0, const Size(16, 24));
        }
      }
    }
    // A worn kerb where the tops of the walls meet the rooms.
    final (hi, lo) = _biome == 'hub'
        ? (const Color(0xFF625770), const Color(0xFF372A47))
        : (const Color(0xFFA37A4C), const Color(0xFF50302C));
    bool top(int x, int y) => !map.isFloor(Cell(x, y)) && !_face(x, y);
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        if (!top(x, y)) continue;
        final px = x * 16.0;
        final py = y * 16.0;
        // Under a face's upper half, the top starts higher.
        final cut = _face(x, y + 1) ? 8.0 : 16.0;
        if (map.isFloor(Cell(x - 1, y)) || _face(x - 1, y)) {
          c.rect(px, py, 2, cut, hi);
          c.rect(px + 2, py, 1, cut, lo);
        }
        if (map.isFloor(Cell(x + 1, y)) || _face(x + 1, y)) {
          c.rect(px + 14, py, 2, cut, lo);
        }
        if (map.isFloor(Cell(x, y - 1))) {
          c.rect(px, py, 16, 2, hi);
          c.rect(px, py + 2, 16, 1, lo);
        }
      }
    }
    final pic = c.finish();
    final out = pic.toImageSync(w, h * 2);
    pic.dispose();
    return out;
  }

  static Color _shade(double a) => Color.fromRGBO(10, 4, 22, a);

  /// The brass circle set in the hall's floor, and the ones in each chamber.
  void _inlays(PixelCanvas c) {
    void circle(double x, double y, double r, Color hi, Color lo, double glow) {
      for (final (k, col) in [(r, lo), (r - 1, hi), (r - 5, lo)]) {
        c.ring(x, y, k, k, col, glow: glow);
      }
      c.ring(x, y, r * 0.52, r * 0.52, hi, glow: glow);
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4;
        final b = a + math.pi * 0.75;
        c.line(
          x + math.cos(a) * (r - 6),
          y + math.sin(a) * (r - 6),
          x + math.cos(b) * (r - 6),
          y + math.sin(b) * (r - 6),
          i.isEven ? hi : lo,
          glow: glow,
        );
      }
    }

    if (map.isHub) {
      circle(
        15.5 * 16,
        11.4 * 16,
        46,
        const Color(0xFFDD9A35),
        const Color(0xFFA8642C),
        0,
      );
      return;
    }
    for (final ch in map.chambers) {
      final a = ch.area;
      circle(
        a.center.dx * 16,
        a.center.dy * 16,
        (math.min(a.right - a.left, a.bottom - a.top) * 0.36 * 16)
            .roundToDouble(),
        Color.lerp(realmColor, Colors.black, 0.45)!,
        Color.lerp(realmColor, Colors.black, 0.62)!,
        0.12,
      );
    }
  }

  /// Barrels, shelves and jars along the top walls of each room, placed the
  /// same way every time.
  List<_Decor> _furnish() {
    final r = math.Random(map.id.hashCode ^ 0x5eed);
    final taken = <Cell>{
      for (final p in map.props)
        for (var dy = -1; dy <= 2; dy++)
          for (var dx = -2; dx <= 2; dx++) Cell(p.at.x + dx, p.at.y + dy),
    };
    final kinds = _biome == 'hub'
        ? const ['barrel', 'crate', 'shelf_0', 'shelf_1', 'books', 'candles']
        : const ['jar', 'jar', 'jar_blue', 'candles', 'crate'];
    final out = <_Decor>[];
    for (var y = 1; y < map.height; y++) {
      for (var x = 1; x < map.width - 1; x++) {
        final c = Cell(x, y);
        // Against a wall that runs on both sides, so doorways stay clear.
        if (!map.isFloor(c) ||
            map.isFloor(Cell(x, y - 1)) ||
            map.isFloor(Cell(x - 1, y - 1)) ||
            map.isFloor(Cell(x + 1, y - 1)) ||
            !map.isFloor(Cell(x, y + 1)) ||
            taken.contains(c) ||
            map.torches.contains(Cell(x, y - 1)) ||
            r.nextDouble() > 0.5) {
          continue;
        }
        out.add((
          name: kinds[r.nextInt(kinds.length)],
          x: x * 16 + 8.0 + r.nextInt(5) - 2,
          y: y * 16.0 + 6,
          flip: r.nextBool(),
        ));
        taken.addAll([Cell(x + 1, y), Cell(x + 2, y)]);
      }
    }
    return out;
  }

  // One frame ---------------------------------------------------------------------

  late PixelCanvas _c;
  late PixelAtlas _art;

  PixelMood paint(PixelCanvas c) {
    final art = PixelAtlas.get(
      'dungeon',
      onReady: StageShaders.instance.notify,
    );
    final level = art == null ? null : _ready(art);
    if (art == null || level == null) {
      c.color.drawRect(
        Rect.fromLTWH(0, 0, c.width.toDouble(), c.height.toDouble()),
        Paint()..color = const Color(0xFF0B0713),
      );
      return const PixelMood();
    }
    _c = c;
    _art = art;

    var cam = engine.camera * kTile;
    if (engine.shake > 0) {
      final r = math.Random((engine.time * 60).floor());
      cam += Offset(
        (r.nextDouble() - 0.5) * engine.shake * 26,
        (r.nextDouble() - 0.5) * engine.shake * 26,
      );
    }
    final whole = Offset(cam.dx.floorToDouble(), cam.dy.floorToDouble());

    c.save();
    c.translate(-whole.dx, -whole.dy);
    // Only what is in view, clamped to the level.
    final view = (whole & Size(c.width.toDouble(), c.height.toDouble()))
        .intersect(Rect.fromLTWH(0, 0, map.width * kTile, map.height * kTile));
    c.color.drawRect(
      whole & Size(c.width.toDouble(), c.height.toDouble()),
      Paint()..color = const Color(0xFF0B0713),
    );
    if (!view.isEmpty) c.blit(level.still, view, view.topLeft);
    _decals();
    _floorGlow();
    _telegraphs();
    _standing(level, view.inflate(40));
    _effects();
    _particles();
    _reticle();
    c.restore();

    // Lights were gathered in level pixels; the stage starts at the camera.
    final lights = c.lights.toList();
    c.lights
      ..clear()
      ..addAll([
        for (final l in lights)
          PixelLight(
            l.x - whole.dx,
            l.y - whole.dy,
            l.radius,
            l.color,
            l.power,
            height: l.height,
            shadows: l.shadows,
          ),
      ]);
    return _mood(level, cam, whole, c);
  }

  PixelMood _mood(_Level level, Offset cam, Offset whole, PixelCanvas c) {
    final alef = _biome == 'alef';
    final p = engine.player;
    // The brightest thing in view throws the shafts: an open portal, or the
    // crystal in the hall.
    Offset? sun;
    for (final prop in map.props) {
      if (prop.kind != PropKind.crystal && prop.kind != PropKind.portal) {
        continue;
      }
      if (prop.kind == PropKind.portal && (map.isHub || sealed(prop))) continue;
      final at = Offset(prop.at.x + 0.5, prop.at.y - 0.2) * kTile - whole;
      if (at.dx < -30 || at.dy < -30) continue;
      if (at.dx > c.width + 30 || at.dy > c.height + 30) continue;
      sun = at;
    }
    final low = engine.dead ? 1.0 : 0.0;
    return PixelMood(
      ambient: alef ? const Color(0xFF66507C) : const Color(0xFF585C94),
      ambientPower: dark ? 1.25 : 2.3,
      grade: alef ? Grade.alef : Grade.hub,
      level: LevelMaps(
        light: level.light.light!,
        lean: level.light.direction!,
        field: level.light.field!,
        tiles: Size(map.width.toDouble(), map.height.toDouble()),
        camera: whole / kTile,
        tile: kTile,
      ),
      wet: 0.9,
      fog: alef ? const Color(0xFF5A3440) : const Color(0xFF3C4478),
      fogDensity: engine.motion ? (alef ? 0.12 : 0.16) : 0,
      weather: !engine.motion
          ? Weather.none
          : alef
          ? Weather.embers
          : Weather.dust,
      weatherAmount: 0.8,
      bloom: 1.0,
      depthOfField: 0.45,
      focusHeight: 0.30,
      fringe: 0.4 + (engine.motion ? engine.punch * 2.2 + p.hurt * 5 : 0),
      vignette: 0.42 + low * 0.3,
      sun: sun,
      shafts: sun == null ? 0 : 0.55,
      flare: engine.motion ? 0.5 : 0,
      exposure: dark ? 1.12 : 1.22,
      haze: alef && engine.motion ? 0.7 : 0,
      hurt: engine.motion
          ? (p.hurt / 0.3).clamp(0.0, 1.0) * 0.7 + low * 0.4
          : 0,
      scroll: cam - whole,
      camera: whole,
      time: t,
    );
  }

  void _light(
    double x,
    double y,
    double tiles,
    Color color,
    double power, {
    double height = 9,
    bool shadows = false,
  }) => _c.light(
    x * kTile,
    y * kTile,
    tiles * kTile,
    color,
    power,
    height: height,
    shadows: shadows,
  );

  // On the floor ----------------------------------------------------------------

  void _decals() {
    for (final d in engine.decals) {
      final fade = ((Decal.life - d.age) / 6).clamp(0.0, 1.0);
      final color =
          (d.scorch ? const Color(0xFF140A0C) : const Color(0xFF2A1A4E))
              .withValues(alpha: 0.7 * fade);
      final x = d.x * kTile;
      final y = d.y * kTile;
      final r = d.size * 6;
      _c.ellipse(x, y, r, r * 0.6, color);
      for (var i = 0; i < 4; i++) {
        final a = d.variant * 1.3 + i * 1.7;
        _c.rect(
          x + math.cos(a) * r * 1.3,
          y + math.sin(a) * r * 0.9,
          2,
          1,
          color,
        );
      }
    }
  }

  void _floorGlow() {
    for (final p in map.props) {
      if (p.kind != PropKind.portal && p.kind != PropKind.crystal) continue;
      if (sealed(p)) continue;
      final color = p.world != null ? _night.world(p.world!) : _night.pink;
      final k = 0.5 + 0.25 * math.sin(t * 2 + p.at.x);
      _c.ring(
        (p.at.x + 0.5) * kTile,
        (p.at.y + 0.95) * kTile,
        22,
        9,
        color.withValues(alpha: 0.55 + 0.3 * k),
        glow: k,
        dashes: 12,
        turn: t * 0.35,
      );
    }
    for (var i = 0; i < map.chambers.length; i++) {
      final awake = engine.active == i;
      if (!engine.chamberDone(i) && !awake) continue;
      final a = map.chambers[i].area;
      final r = math.min(a.right - a.left, a.bottom - a.top) * 0.36 * 16;
      final color = engine.realmCleared ? const Color(0xFF4ADE9F) : realmColor;
      _c.ring(
        a.center.dx * kTile,
        a.center.dy * kTile,
        r,
        r,
        color,
        glow: awake ? 0.5 : 0.9,
        dashes: 20,
        turn: t * 0.2,
      );
    }
  }

  void _telegraphs() {
    const danger = Color(0xFFFF4A52);
    for (final b in engine.blasts) {
      final r = Blast.radius * kTile;
      const orange = Color(0xFFFF8A3C);
      final x = b.x * kTile;
      final y = b.y * kTile;
      _c.ellipse(
        x,
        y,
        r * b.progress,
        r * 0.65 * b.progress,
        orange.withValues(alpha: 0.35),
      );
      _c.ring(x, y, r, r * 0.65, orange, glow: 0.9);
      _light(b.x, b.y, 2.8, orange, 0.6 + 2 * b.progress);
    }
    for (final e in engine.enemies) {
      if (!e.hostile) continue;
      final x = e.x * kTile;
      final y = e.y * kTile;
      if (e.elite) {
        final color = affixColor(e.affix);
        _c.ring(x, y, 10, 5, color, glow: 0.9, dashes: 6, turn: t * 2);
        _light(e.x, e.y, 1.8, color, 0.8);
      }
      if (e.state != EnemyState.windup) continue;
      final k = (1 - e.timer / e.dur).clamp(0.0, 1.0);
      final rush =
          e.boss &&
          map.realm == World.canada &&
          math.pow(e.x - engine.player.x, 2) +
                  math.pow(e.y - engine.player.y, 2) >
              4;
      if (e.boss && !rush) {
        const r = 2.4 * kTile;
        _c.ellipse(x, y, r * k, r * 0.65 * k, danger.withValues(alpha: 0.3));
        _c.ring(x, y, r, r * 0.65, danger, glow: 0.8, size: 2);
        _c.ring(
          x,
          y,
          r - 5,
          r * 0.65 - 4,
          danger,
          glow: 0.6,
          dashes: 16,
          turn: t,
        );
        _light(e.x, e.y, 3.4, danger, 0.6 + k);
      } else if (e.kind != EnemyKind.wisp) {
        // A lane of chevrons that fills as the blow winds up.
        final reach = rush
            ? 4.6
            : e.kind == EnemyKind.sentinel
            ? 1.9
            : 1.5;
        final half =
            (rush
                ? 7
                : e.kind == EnemyKind.sentinel
                ? 5
                : 3) +
            0.0;
        final d = Offset(e.aimX, e.aimY * 0.8);
        final len = d.distance;
        if (len < 0.01) continue;
        final u = d / len;
        final n = Offset(-u.dy, u.dx);
        for (var s = 8.0; s < reach * kTile; s += 5) {
          final hot = s / (reach * kTile) < k;
          final at = Offset(x, y) + u * s;
          final color = danger.withValues(alpha: hot ? 0.95 : 0.4);
          for (final side in const [-1.0, 1.0]) {
            final end = at + n * half * side - u * half * 0.7;
            _c.line(at.dx, at.dy, end.dx, end.dy, color, glow: hot ? 0.8 : 0.2);
          }
        }
      }
    }
  }

  // What stands -------------------------------------------------------------------

  void _standing(_Level level, Rect view) {
    final items = <(double, VoidCallback)>[];
    bool seen(double x, double y) =>
        view.contains(Offset(x * kTile, y * kTile));

    for (final c in map.banners) {
      if (!seen(c.x + 0.5, c.y + 0.5)) continue;
      items.add((
        c.y + 0.9,
        () => _c.sprite(
          _art,
          'banner_${map.realm?.name ?? 'hub'}',
          c.x * kTile + 8,
          c.y * kTile - 5,
        ),
      ));
    }
    for (final c in map.torches) {
      if (!seen(c.x + 0.5, c.y + 0.5)) continue;
      items.add((
        c.y + 0.95,
        () => _c.sprite(
          _art,
          'torch',
          c.x * kTile + 8,
          c.y * kTile + 12,
          frame: (t * 9 + c.x * 1.7).floor(),
        ),
      ));
    }
    for (final d in level.decor) {
      if (!view.contains(Offset(d.x, d.y))) continue;
      items.add((
        d.y / kTile,
        () {
          _c.shadow(d.x, d.y, 18, 0.4);
          _c.sprite(
            _art,
            d.name,
            d.x,
            d.y,
            flip: d.flip,
            frame: (t * 7 + d.x).floor(),
          );
        },
      ));
    }
    for (final p in map.props) {
      if (!seen(p.at.x + 0.5, p.at.y + 0.5)) continue;
      items.add((p.at.y + 0.9, () => _prop(p)));
    }
    if (engine.gate > 0 && engine.gateChamber >= 0) {
      for (final c in map.chambers[engine.gateChamber].gates) {
        items.add((
          c.y + 0.95,
          () => _c.sprite(
            _art,
            'spikes',
            c.x * kTile + 8,
            c.y * kTile + 13,
            frame: (engine.gate * 4).round().clamp(0, 4),
          ),
        ));
      }
    }
    for (final k in engine.pickups) {
      if (seen(k.x, k.y)) items.add((k.y + 0.1, () => _pickup(k)));
    }
    for (final e in engine.enemies) {
      if (!e.alive && e.dying > 2.0) continue;
      if (seen(e.x, e.y)) items.add((e.y, () => _enemy(e)));
    }
    items.add((engine.player.y, _player));
    items.sort((a, b) => a.$1.compareTo(b.$1));
    for (final i in items) {
      i.$2();
    }
  }

  void _prop(Prop p) {
    final x = p.at.x * kTile + 8;
    final y = p.at.y * kTile;
    switch (p.kind) {
      case PropKind.portal:
        _portal(p, x, y + 14);
      case PropKind.sage:
        _c.shadow(x, y + 14, 16);
        final sheet = SpriteBank.get('archivist');
        final near =
            (Offset(engine.player.x, engine.player.y) - p.center)
                .distanceSquared <
            9;
        final anim = near ? 'talk' : 'idle';
        sheet?.drawPixels(
          _c,
          anim,
          sheet.loopFrame(anim, t),
          math.pi / 2,
          x,
          y + 14,
        );
        _light(
          p.at.x.toDouble(),
          p.at.y - 0.6,
          2.2,
          const Color(0xFF7FC8FF),
          0.7,
        );
      case PropKind.chest:
        _c.shadow(x, y + 13, 22);
        _c.sprite(_art, engine.chestOpen ? 'chest_open' : 'chest', x, y + 13);
        if (engine.chestOpen) {
          _light(p.at.x + 0.5, p.at.y + 0.2, 2.6, const Color(0xFFFFD55A), 1.6);
        }
      case PropKind.crystal:
        _c.shadow(x, y + 14, 20);
        _c.sprite(_art, 'crystal', x, y + 15, frame: (t * 7).floor());
      case PropKind.brazier:
        _c.shadow(x, y + 14, 18);
        _c.sprite(
          _art,
          'brazier',
          x,
          y + 14,
          frame: (t * 9 + p.at.x + p.at.y).floor(),
        );
      case PropKind.pillar:
        _c.shadow(x, y + 13, 26, 0.5);
        _c.sprite(_art, '${_biome}_pillar', x, y + 14);
    }
  }

  /// The view through a portal: rings of the realm's colour turning in on
  /// themselves, with sparks drawn along.
  void _portal(Prop p, double x, double foot) {
    final color = _night.world(p.world!);
    final shut = sealed(p);
    final cy = foot - 25;
    _c.shadow(x, foot, 40, 0.5);
    final tones = [
      Color.lerp(color, const Color(0xFF0B0713), 0.86)!,
      Color.lerp(color, const Color(0xFF0B0713), 0.66)!,
      Color.lerp(color, const Color(0xFF0B0713), 0.35)!,
      color,
      Color.lerp(color, Colors.white, 0.6)!,
    ];
    final spin = shut ? t * 0.25 : t;
    final layers = List.generate(5, (_) => <Offset>[]);
    for (var j = -15; j <= 15; j++) {
      for (var i = -15; i <= 15; i++) {
        final r = math.sqrt(i * i + j * j);
        if (r > 15.4) continue;
        final a = math.atan2(j.toDouble(), i.toDouble());
        final v =
            math.sin(a * 3 + r * 0.62 - spin * 3.2) +
            0.6 * math.sin(a * 2 - r * 0.38 + spin * 1.9);
        var k = v > 1.05
            ? 3
            : v > 0.35
            ? 2
            : v > -0.5
            ? 1
            : 0;
        if (r < 3.2) k = shut ? 2 : 4;
        if (shut && k > 2) k = 2;
        layers[k].add(Offset(x + i, cy + j));
      }
    }
    for (var k = 0; k < 5; k++) {
      _c.dots(layers[k], tones[k], glow: shut ? k * 0.07 : 0.1 + k * 0.16);
    }
    if (!shut && engine.motion) {
      _c.dots(
        [
          for (var i = 0; i < 9; i++)
            Offset(
              x + math.cos(i * 2.4 + t * 1.6) * (16 - (t * 9 + i * 1.8) % 16),
              cy + math.sin(i * 2.4 + t * 1.6) * (16 - (t * 9 + i * 1.8) % 16),
            ),
        ],
        Colors.white,
        glow: 1,
      );
    }
    _c.sprite(_art, 'gate', x, foot);
    if (shut) _c.sprite(_art, 'lock', x, cy + 2);
    if (map.isHub && engine.cleared.contains(p.world)) {
      _c.ring(
        x,
        cy,
        23,
        23,
        const Color(0xFFF7CF5B),
        glow: 0.8,
        dashes: 10,
        turn: t * 0.3,
      );
    }
    _light(
      p.at.x + 0.5,
      p.at.y - 0.4,
      shut ? 2.2 : 3.2,
      color,
      shut ? 0.5 : 1.3 + 0.2 * math.sin(t * 2.2),
      height: 14,
    );
  }

  void _pickup(Pickup k) {
    final phase = k.x * 0.7 + k.y * 1.3;
    final lift = k.fixed || k.age > 0.4
        ? 0.0
        : math.sin(k.age / 0.4 * math.pi) * 5;
    final x = k.x * kTile;
    final y = k.y * kTile + math.sin(t * 2.5 + phase) * 1.2 - lift;
    _c.shadow(x, k.y * kTile + 3, 8, 0.35);
    if (k.kind == PickupKind.heart) {
      _c.sprite(_art, 'heart', x, y);
      _light(k.x, k.y, 1.2, const Color(0xFFFF5A78), 0.7);
    } else {
      _c.sprite(_art, 'coin', x, y, frame: (t * 8 + phase * 3).floor());
      if ((t * 1.3 + phase) % 2 < 0.15) {
        _c.dots(
          [
            Offset(x + 2, y - 7),
            Offset(x + 2, y - 9),
            Offset(x + 1, y - 8),
            Offset(x + 3, y - 8),
          ],
          Colors.white,
          glow: 1,
        );
      }
    }
  }

  void _player() {
    final p = engine.player;
    final x = p.x * kTile;
    final y = p.y * kTile;
    _c.shadow(x, y, 15, engine.dead ? 0.3 : 0.5);
    var opacity = 1.0;
    if (p.invuln > 0 &&
        !p.dashing &&
        !p.bashing &&
        engine.motion &&
        !engine.dead) {
      opacity = (engine.time * 18).floor().isEven ? 0.45 : 1;
    }
    final sheet = SpriteBank.get(SpriteBank.heroId(p.heroClass));
    if (sheet == null) return;
    final (anim, frame) = SpriteBank.heroPose(sheet, engine);
    sheet.drawPixels(
      _c,
      anim,
      frame,
      p.face,
      x,
      y,
      opacity: opacity,
      flash: const Color(0xFFFF5A5A),
      flashAmount: engine.dead ? 0 : p.hurt / 0.3 * 0.6,
    );
    if (engine.dead) return;

    // Which way the next swing goes, and where to go next.
    void chevron(double a, double far, Color color) {
      final tip = Offset(x + math.cos(a) * far, y + math.sin(a) * far * 0.7);
      final d = Offset(math.cos(a), math.sin(a) * 0.8);
      final n = Offset(-d.dy, d.dx);
      for (final s in const [-1.0, 1.0]) {
        final e = tip - d * 3 + n * 3 * s;
        _c.line(tip.dx, tip.dy, e.dx, e.dy, color, glow: 0.5);
      }
    }

    if (!p.attacking && !p.bashing && engine.motion) {
      chevron(p.aim, 20, const Color(0xFFF7CF5B));
    }
    final goal = engine.objectiveTarget;
    if (goal != null && engine.motion) {
      final d = goal - Offset(p.x, p.y);
      if (d.distanceSquared > 4) {
        final color = engine.realmCleared
            ? const Color(0xFF4ADE9F)
            : realmColor;
        final step = (t * 6).floor() % 3;
        for (var i = 0; i <= step; i++) {
          chevron(math.atan2(d.dy, d.dx), 28 + i * 4.0, color);
        }
      }
    }

    // The lamp that follows along, and a little light to see by.
    final w = engine.wisp;
    final bob = math.sin(t * 2.6) * 1.3;
    final wx = w.dx * kTile;
    final wy = w.dy * kTile + bob;
    const warm = Color(0xFFFFD27A);
    _c.ellipse(wx, wy, 2, 2, warm, glow: 1);
    _c.dots(
      [
        Offset(wx - 1, wy - 1),
        Offset(wx, wy - 1),
        Offset(wx - 1, wy),
        Offset(wx, wy),
      ],
      Colors.white,
      glow: 1,
    );
    _c.dots(
      [
        for (var i = 0; i < 4; i++)
          Offset(
            wx + math.cos(t * 2 + i * 1.57) * 5,
            wy + math.sin(t * 2 + i * 1.57) * 3,
          ),
      ],
      const Color(0xFFF3802F),
      glow: 0.8,
    );
    final flick = 1 + 0.05 * math.sin(t * 11) + 0.03 * math.sin(t * 5.7);
    _light(
      w.dx,
      w.dy + 0.7,
      5.6 * flick,
      const Color(0xFFFFC078),
      1.25,
      height: 14,
      shadows: true,
    );
    _light(p.x, p.y - 0.6, 5.0, const Color(0xFFB9C6FF), 0.42, height: 26);
  }

  void _enemy(Enemy e) {
    final x = e.x * kTile;
    final y = e.y * kTile;
    if (e.dummy) {
      _c.shadow(x, y, 16);
      _c.sprite(
        _art,
        'dummy',
        x + (e.wobble * 5).roundToDouble(),
        y,
        flash: Colors.white,
        flashAmount: (e.flash / 0.14).clamp(0.0, 1.0) * 0.6,
      );
      return;
    }
    final sheet = SpriteBank.get(SpriteBank.enemyId(e.kind, map.realm));
    if (sheet == null) return;
    final spawning = e.alive && e.state == EnemyState.spawning;
    final (anim, frame) = SpriteBank.enemyPose(sheet, e, engine.time);
    if (e.alive) {
      _c.shadow(x, y, e.radius * 44, 0.45 * e.appear);
    }
    final mad = e.boss && e.hp <= e.maxHp / 2;
    sheet.drawPixels(
      _c,
      anim,
      frame,
      e.face,
      x,
      y,
      opacity: spawning
          ? e.appear
          : e.alive
          ? 1
          : 1 - ((e.dying - 1.0) / 0.8).clamp(0.0, 1.0),
      flash: e.alive ? Colors.white : const Color(0xFFFF8A3C),
      flashAmount: spawning
          ? 1 - e.appear
          : e.alive
          ? (e.flash / 0.14).clamp(0.0, 1.0) * 0.75
          : 0,
    );
    if (spawning) {
      _c.ring(
        x,
        y,
        e.radius * 40 * (1.6 - e.appear * 0.6),
        e.radius * 22 * (1.6 - e.appear * 0.6),
        const Color(0xFFB7A6FF),
        glow: 1 - e.appear,
      );
      _light(e.x, e.y, 2.4, const Color(0xFFB7A6FF), 1.6 * (1 - e.appear));
      return;
    }
    if (!e.alive || e.passive) return;
    if (e.boss) {
      _light(
        e.x,
        e.y - 1.2,
        4.6,
        mad ? const Color(0xFFFF6A3C) : const Color(0xFFFFC078),
        mad ? 1.9 : 1.3,
        height: 20,
      );
    } else if (e.kind == EnemyKind.wisp) {
      _light(e.x, e.y - 0.6, 2.8, const Color(0xFFFFC34A), 1.1);
    }
    if (e.burn > 0) {
      final f = (engine.time * 10).floor();
      for (var i = 0; i < 3; i++) {
        final h = 3.0 + (f + i * 2) % 4;
        final fx = x - 5 + i * 5;
        _c.rect(fx, y - 4 - h, 2, h, const Color(0xFFF3802F), glow: 0.8);
        _c.rect(fx, y - 4, 2, 2, const Color(0xFFFCC34A), glow: 1);
      }
      _light(e.x, e.y, 2.4, const Color(0xFFFF8A3C), 1.4);
    }
    if (e.state == EnemyState.charge) {
      final k = (1 - e.timer / e.dur).clamp(0.0, 1.0);
      final cy = y - (e.boss ? 52 : 24);
      final r = 2 + 5 * k;
      final color = e.boss ? const Color(0xFFFF9A6B) : const Color(0xFFFCC34A);
      _c.ellipse(x, cy, r, r, color, glow: 1);
      _c.ellipse(x, cy, r * 0.5, r * 0.5, Colors.white, glow: 1);
      _c.ring(
        x,
        cy,
        14 - 8 * k,
        14 - 8 * k,
        color,
        glow: 1,
        dashes: 5,
        turn: t * 5,
      );
      _light(e.x, e.y - 1, 3, color, 1.5 * k);
    }
    _bar(e, x, y);
  }

  void _bar(Enemy e, double x, double y) {
    if (e.boss || (e.hp >= e.maxHp && !e.elite)) return;
    final top = switch (e.kind) {
      EnemyKind.sentinel => 38.0,
      EnemyKind.wisp => 36.0,
      _ => 25.0,
    };
    const w = 14.0;
    _c.rect(x - w / 2 - 1, y - top - 1, w + 2, 4, const Color(0xFF140C1C));
    _c.rect(
      x - w / 2,
      y - top,
      math.max(1, w * e.hp / e.maxHp),
      2,
      e.elite ? affixColor(e.affix) : const Color(0xFFEA4A5A),
      glow: 0.35,
    );
  }

  static Color affixColor(Affix a) => switch (a) {
    Affix.none => const Color(0xFFFFFFFF),
    Affix.swift => const Color(0xFF6FF2D0),
    Affix.armoured => const Color(0xFFFFD06A),
    Affix.volatile => const Color(0xFFFF7A3C),
  };

  // Blows and magic -----------------------------------------------------------------

  static double _ease(double x) => 1 - math.pow(1 - x, 3).toDouble();

  Color get _classTint => switch (engine.player.heroClass) {
    HeroClass.vanguard => const Color(0xFFFFE29A),
    HeroClass.arcanist => const Color(0xFF9CD4FF),
    HeroClass.shadow => const Color(0xFFF08BFF),
  };

  /// A crescent from angle [a0] to [a1]: white at its edge, the colour
  /// behind, thickest at the leading end.
  void _crescent(
    double x,
    double y,
    double r,
    double a0,
    double a1,
    Color color,
    double fade,
  ) {
    final hot = <Offset>[];
    final mid = <Offset>[];
    final low = <Offset>[];
    final n = (r * (a1 - a0).abs() * 1.3).ceil();
    for (var i = 0; i <= n; i++) {
      final k = n == 0 ? 0.0 : i / n;
      final a = a0 + (a1 - a0) * k;
      final thick = (r * 0.38 * math.sin(k * math.pi * 0.62) * fade).ceil();
      for (var q = 0; q < thick; q++) {
        final p = Offset(
          x + math.cos(a) * (r - q),
          y + math.sin(a) * (r - q) * 0.78,
        );
        (q < thick * 0.35
                ? hot
                : q < thick * 0.7
                ? mid
                : low)
            .add(p);
      }
    }
    _c.dots(low, Color.lerp(color, const Color(0xFF3A2263), 0.45)!, glow: 0.5);
    _c.dots(mid, color, glow: 0.8);
    _c.dots(hot, Colors.white, glow: 1);
  }

  void _effects() {
    for (final f in engine.fx) {
      final x = f.x * kTile;
      final y = f.y * kTile;
      final by = y - 8;
      final a = 1 - f.t;
      final r = f.size * kTile;
      switch (f.kind) {
        case FxKind.slash:
          final dir = f.flip ? -1.0 : 1.0;
          final s0 = f.angle - f.spread * dir;
          final s1 = f.angle + f.spread * dir;
          final head = s0 + (s1 - s0) * _ease(math.min(1, f.t * 2.2));
          final tail =
              s0 + (s1 - s0) * _ease(((f.t - 0.2) * 1.5).clamp(0.0, 1.0));
          _crescent(x, by, r, tail, head, f.color, a);
        case FxKind.crossSlash:
          for (final s in const [-1.0, 1.0]) {
            _crescent(
              x,
              by,
              r * (0.8 + 0.25 * f.t),
              f.angle - 1.2 * s,
              f.angle + 0.35 * s,
              f.color,
              a,
            );
          }
        case FxKind.thrust:
          final len = r * _ease(math.min(1, f.t * 3));
          final d = Offset(math.cos(f.angle), math.sin(f.angle) * 0.8);
          final n = Offset(-d.dy, d.dx);
          for (final (w, color, glow) in [
            (3.0, f.color, 0.7),
            (1.0, Colors.white, 1.0),
          ]) {
            final k = (w * a).ceilToDouble();
            for (var i = -k; i <= k; i++) {
              final o = Offset(x, by) + n * i;
              _c.line(
                o.dx + d.dx * 5,
                o.dy + d.dy * 5,
                x + d.dx * len + n.dx * i * 0.2,
                by + d.dy * len + n.dy * i * 0.2,
                color,
                glow: glow,
              );
            }
          }
        case FxKind.bash:
          _crescent(
            x,
            by,
            r * (0.5 + 0.6 * _ease(f.t)),
            f.angle - f.spread,
            f.angle + f.spread,
            f.color,
            a,
          );
        case FxKind.arcanePulse || FxKind.nova || FxKind.slam || FxKind.ring:
          final k = r * _ease(f.t);
          final big = f.kind == FxKind.nova;
          if (big && a > 0.3) {
            // A column of light from above.
            final w = (22 * a).roundToDouble();
            _c.rect(
              x - w / 2,
              y - 160,
              w,
              160,
              f.color.withValues(alpha: 0.35),
              glow: 0.5,
            );
            _c.rect(
              x - w / 5,
              y - 160,
              w / 2.5,
              160,
              Colors.white.withValues(alpha: 0.6),
              glow: 1,
            );
          }
          for (final (s, c, g) in [
            (1.0, Colors.white, 1.0),
            (0.94, f.color, 0.9),
            (0.86, f.color, 0.6),
            if (big) (1.35, f.color, 0.5),
          ]) {
            _c.ring(
              x,
              y,
              k * s,
              k * s * 0.65,
              c.withValues(alpha: a),
              glow: g * a,
              size: a > 0.5 ? 2 : 1,
              dashes: s == 0.86 ? 14 : 0,
              turn: f.t * 1.5,
            );
          }
          if (f.kind != FxKind.ring) {
            _c.dots(
              [
                for (var i = 0; i < 16; i++)
                  Offset(
                    x + math.cos(i * 0.39) * k * 1.05,
                    y + math.sin(i * 0.39) * k * 0.68 - 10 * f.t * (i % 3),
                  ),
              ],
              f.color,
              glow: a,
              size: 2,
            );
          }
        case FxKind.lightning:
          final to = Offset(f.toX, f.toY) * kTile;
          final from = Offset(x, y);
          final d = to - from;
          if (d.distance < 1) break;
          final n = Offset(-d.dy, d.dx) / d.distance;
          final jitter = math.Random(
            (f.x * 977 + f.toX * 131).round() ^ (f.t * 7).floor(),
          );
          var prev = from;
          for (var i = 1; i <= 7; i++) {
            final next = i == 7
                ? to
                : Offset.lerp(from, to, i / 7)! +
                      n * (jitter.nextDouble() - 0.5) * 11;
            _c.line(
              prev.dx,
              prev.dy,
              next.dx,
              next.dy,
              f.color,
              glow: a,
              size: 3,
            );
            _c.line(prev.dx, prev.dy, next.dx, next.dy, Colors.white, glow: 1);
            prev = next;
          }
          _light(f.toX, f.toY, 3, f.color, 2.4 * a);
        case FxKind.ghost:
          // The blur a dash leaves: the figure again, fading in its wake.
          final sheet = SpriteBank.get(SpriteBank.heroId(f.ghostClass));
          sheet?.drawPixels(
            _c,
            'dash',
            sheet.shotFrame('dash', f.size),
            f.angle,
            x,
            y,
            opacity: 0.5 * a,
            flash: f.color,
            flashAmount: 0.8,
          );
          continue;
      }
      _light(
        f.x + math.cos(f.angle) * 0.6,
        f.y + math.sin(f.angle) * 0.6 - 0.4,
        math.min(6, 2 + f.size),
        f.color,
        (f.kind == FxKind.nova ? 3.4 : 1.7) * a,
      );
    }
    _impacts();
    _shots();
    _orbs();
  }

  /// A four-pointed flash where a blow has just landed.
  void _impacts() {
    if (!engine.motion) return;
    for (final e in engine.enemies) {
      final k = (e.flash / 0.14).clamp(0.0, 1.0);
      if (k <= 0.02) continue;
      final big = e.boss ? 1.8 : (e.kind == EnemyKind.sentinel ? 1.3 : 1.0);
      final x = e.x * kTile;
      final y = (e.y - 0.6 * big) * kTile;
      final r = (12 - 6 * k) * big;
      final turn = e.hp.isEven ? 0.0 : 0.785;
      for (var i = 0; i < 4; i++) {
        final a = turn + i * math.pi / 2;
        _c.line(
          x + math.cos(a) * r * 0.35,
          y + math.sin(a) * r * 0.35,
          x + math.cos(a) * r,
          y + math.sin(a) * r,
          i.isEven ? Colors.white : _classTint,
          glow: 1,
          size: k > 0.5 ? 2 : 1,
        );
      }
      _light(e.x, e.y - 0.5, 2.6 * big, _classTint, 1.8 * k);
    }
  }

  void _shots() {
    for (final q in engine.projectiles) {
      final x = q.x * kTile;
      final y = (q.y - 0.4) * kTile;
      final v = Offset(q.vx, q.vy);
      final d = v.distance > 0.01 ? v / v.distance : Offset.zero;
      final low = Color.lerp(q.color, const Color(0xFF2A1A4E), 0.4)!;
      final len = q.style == ProjectileStyle.bolt
          ? (q.piercing ? 22.0 : 15.0)
          : 9.0;
      _c.line(x - d.dx * len, y - d.dy * len, x, y, low, glow: 0.5, size: 2);
      _c.line(
        x - d.dx * len * 0.6,
        y - d.dy * len * 0.6,
        x,
        y,
        q.color,
        glow: 0.9,
        size: 2,
      );
      switch (q.style) {
        case ProjectileStyle.orb:
          _c.ellipse(x, y, 4, 4, q.color, glow: 0.9);
          _c.ellipse(x, y, 2, 2, Colors.white, glow: 1);
          _c.ring(x, y, 6, 6, q.color, glow: 0.7, dashes: 3, turn: q.age * 9);
        case ProjectileStyle.bolt:
          _c.ellipse(x, y, 3, 3, q.color, glow: 1);
          _c.rect(x - 1, y - 1, 2, 2, Colors.white, glow: 1);
        case ProjectileStyle.dagger:
          final a = q.angle + q.age * 18;
          _c.line(
            x - math.cos(a) * 4,
            y - math.sin(a) * 4,
            x + math.cos(a) * 4,
            y + math.sin(a) * 4,
            const Color(0xFFECF4F0),
          );
          _c.rect(x - 1, y - 1, 2, 2, q.color, glow: 0.8);
      }
      _light(q.x, q.y - 0.2, 2.4, q.color, 1.3);
    }
  }

  void _orbs() {
    final stones = engine.orbs;
    if (stones.isEmpty || engine.dead) return;
    const color = Color(0xFF7FF0F0);
    for (var i = 0; i < stones.length; i++) {
      final base = engine.orbitAngle + i * 2 * math.pi / stones.length;
      Offset at(double a) => Offset(
        (engine.player.x + math.cos(a) * DungeonEngine.orbitRadius) * kTile,
        (engine.player.y -
                0.5 +
                math.sin(a) * DungeonEngine.orbitRadius * 0.7) *
            kTile,
      );
      _c.dots(
        [for (var k = 1; k < 9; k++) at(base - k * 0.09)],
        color.withValues(alpha: 0.7),
        glow: 0.5,
      );
      final c = at(base);
      _c.ellipse(c.dx, c.dy, 3, 3, const Color(0xFF2F9088), glow: 0.4);
      _c.ellipse(c.dx, c.dy, 2, 2, color, glow: 1);
      _light(c.dx / kTile, c.dy / kTile, 1.8, color, 0.9);
    }
  }

  void _particles() {
    for (final p in engine.particles) {
      final x = p.x * kTile;
      final y = p.y * kTile;
      final a = p.fade;
      final big = a > 0.55 ? 2.0 : 1.0;
      switch (p.kind) {
        case ParticleKind.dust:
          _c.rect(
            x - big,
            y - big,
            big * 2,
            big * 2 - 1,
            Color.lerp(
              p.color,
              const Color(0xFF857A8E),
              0.5,
            )!.withValues(alpha: 0.5 * a),
          );
        case ParticleKind.ink:
          _c.rect(x, y, big, big, const Color(0xFF4B2F86));
        case ParticleKind.mote:
          _c.dot(x, y, p.color.withValues(alpha: a * 0.6), glow: 0.5 * a);
        case ParticleKind.spark:
          _c.line(
            x,
            y,
            x - p.vx * 0.5,
            y - p.vy * 0.5,
            p.color,
            glow: math.max(0.3, a),
          );
        case ParticleKind.sparkle:
          _c.dots(
            [
              Offset(x, y),
              if (a > 0.35) ...[
                Offset(x - 1, y),
                Offset(x + 1, y),
                Offset(x, y - 1),
                Offset(x, y + 1),
              ],
            ],
            p.color,
            glow: 1,
          );
        case ParticleKind.ember || ParticleKind.swirl:
          _c.rect(x, y, big, big, p.color, glow: math.max(0.4, a));
      }
    }
  }

  void _reticle() {
    final aim = engine.aimPoint;
    if (aim == null || engine.dead || engine.paused) return;
    final x = aim.dx * kTile;
    final y = (aim.dy - 0.45) * kTile;
    const c = Color(0xFFFFF3AC);
    for (final (dx, dy) in const [(-1, 0), (1, 0), (0, -1), (0, 1)]) {
      _c.line(x + dx * 3, y + dy * 3, x + dx * 5, y + dy * 5, c, glow: 0.6);
    }
    _c.dot(x, y, c, glow: 0.6);
  }
}

/// Words over the dungeon, at the screen's full sharpness: the portals'
/// names and the numbers that fly off a blow.
class DungeonLabels extends CustomPainter {
  DungeonLabels({
    required this.dungeon,
    required this.tile,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final PixelDungeon dungeon;

  /// A tile's size in logical pixels.
  final double tile;

  static const _night = AppPalette(dark: true);
  static const _plates = {
    World.synapse: 'Synapse OS',
    World.centuries: 'Shared Centuries',
    World.canada: 'Across Canada',
    World.alef: 'Alef Delve',
  };

  static final Map<String, TextPainter> _cache = {};
  static bool _watching = false;

  /// Text laid out before its typeface arrived would keep the stand-in for
  /// good, so the cache is dropped whenever a font lands.
  static void _watchFonts() {
    if (_watching) return;
    _watching = true;
    PaintingBinding.instance.systemFonts.addListener(_cache.clear);
  }

  static TextPainter _text(
    String key,
    String text,
    TextStyle Function() style,
  ) {
    final have = _cache[key];
    if (have != null) return have;
    if (_cache.length > 160) _cache.clear();
    return _cache[key] = TextPainter(
      text: TextSpan(text: text, style: style()),
      textDirection: TextDirection.ltr,
    )..layout();
  }

  @override
  void paint(Canvas canvas, Size size) {
    _watchFonts();
    canvas.clipRect(Offset.zero & size);
    final e = dungeon.engine;
    Offset at(double x, double y) => (Offset(x, y) - e.camera) * tile;

    if (e.map.isHub) {
      for (final p in e.map.props) {
        final w = p.world;
        if (w == null) continue;
        final color = Color.lerp(_night.world(w), Colors.white, 0.3)!;
        final fs = (tile * 0.235).roundToDouble();
        final tp = _text(
          'plate:${w.name}:$fs',
          _plates[w]!.toUpperCase(),
          () => hudStyle(size: fs, color: color, letterSpacing: 0.8),
        );
        final c = at(p.at.x + 0.5, p.at.y - 2.42);
        final px = (tile / 16).roundToDouble();
        final plate = Rect.fromCenter(
          center: Offset(c.dx, math.max(c.dy, tp.height / 2 + px * 3)),
          width: tp.width + px * 8,
          height: tp.height + px * 3,
        );
        final edge = Paint()..color = color;
        final fill = Paint()..color = const Color(0xF0140C1C);
        // A plate with its corners bitten off, like the panels.
        canvas
          ..drawRect(plate.inflate(px), edge)
          ..drawRect(plate, fill);
        for (final k in [
          plate.inflate(px).topLeft,
          plate.inflate(px).topRight - Offset(px, 0),
          plate.inflate(px).bottomLeft - Offset(0, px),
          plate.inflate(px).bottomRight - Offset(px, px),
        ]) {
          canvas.drawRect(k & Size(px, px), fill);
        }
        tp.paint(canvas, plate.center - Offset(tp.width / 2, tp.height / 2));
      }
    }

    for (final p in e.pops) {
      final step = (p.fade * 8).ceil().clamp(0, 8);
      if (step == 0) continue;
      final a = math.min(1.0, step / 5);
      final fs = (tile * 0.3 * p.scale).roundToDouble();
      final tp = _text(
        '${p.text}:${p.color.toARGB32()}:$fs:$step',
        p.text,
        () => displayStyle(
          size: fs,
          color: p.color.withValues(alpha: a),
          shadows: [
            for (final o in const [
              Offset(2, 0),
              Offset(-2, 0),
              Offset(0, 2),
              Offset(0, -2),
            ])
              Shadow(
                color: const Color(0xFF140C1C).withValues(alpha: a),
                offset: o,
              ),
          ],
        ),
      );
      tp.paint(canvas, at(p.x, p.y) - Offset(tp.width / 2, tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(DungeonLabels old) => true;
}
