import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart' hide Hero;

import '../theme/palette.dart';
import 'dungeon_engine.dart';
import 'dungeon_map.dart';
import 'dungeon_models.dart';
import 'dungeon_sprites.dart';
import 'dungeon_vfx.dart';

/// The pictures the dungeon draws with. Any of them may still be loading, in
/// which case a simple shape stands in.
class DungeonArt {
  ui.Image? hero;
  ui.Image? sage;
  ui.Image? bug;
  ui.Image? wisp;
  final Map<World, ui.Image> portals = {};

  /// Scanned stone, lit and baked in Blender, keyed like 'hub_floor',
  /// 'alef_wall' or 'top'. Each covers one metre (one tile) in
  /// [envPxPerTile] pixels and tiles seamlessly.
  final Map<String, ui.Image> env = {};

  /// Sword streaks, rings, flames and the like.
  final Vfx vfx = Vfx();

  static const double envPxPerTile = 256;

  /// Rendered models of the furniture, keyed by name ('pillar', 'chest').
  final Map<String, PropSprite> props = {};
}

/// One rendered prop: its picture, where its base sits in it, and how many
/// metres one of its pixels covers.
class PropSprite {
  PropSprite(this.image, this.pivot, this.metersPerPx);

  final ui.Image image;
  final Offset pivot;
  final double metersPerPx;
}

/// Something purely for looks, standing against a wall.
class _Decor {
  _Decor(this.name, this.at, this.flip);

  final String name;
  final Offset at;
  final bool flip;
}

final Map<String, List<_Decor>> _decorCache = {};

/// The floor and walls never change, so they are recorded once per level,
/// tile size and theme and replayed every frame.
///
/// Replaying the whole level's picture each frame repaints every stone under
/// several blended passes, so it is also cut into [chunk]-sized squares,
/// each painted once into an image at the screen's resolution, and only the
/// squares in view are drawn.
class _StaticLayer {
  _StaticLayer(this.key, this.picture);
  final String key;
  final ui.Picture picture;

  static const double chunk = 512;

  /// Painted squares, keyed by their column and row.
  final Map<(int, int), ui.Image> chunks = {};

  /// Device pixels per logical pixel the squares were painted at.
  double scale = 0;

  void drop() {
    for (final i in chunks.values) {
      i.dispose();
    }
    chunks.clear();
  }

  void dispose() {
    drop();
    picture.dispose();
  }
}

final Map<String, _StaticLayer> _staticCache = {};

/// Unit-radius (100px) pre-recorded radial pictures so `_lighting`, `_flame`,
/// and `_projectiles` do zero `RadialGradient.createShader` allocations per
/// frame.
ui.Picture? _cutPicture;
final Map<int, ui.Picture> _bloomCache = {};

ui.Picture _getCutPicture() {
  if (_cutPicture != null) return _cutPicture!;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  const r = 100.0;
  c.drawCircle(
    Offset.zero,
    r,
    Paint()
      ..blendMode = BlendMode.dstOut
      ..shader = RadialGradient(
        // A long, even falloff, so no light shows its edge.
        colors: [
          Colors.black.withValues(alpha: 0.96),
          Colors.black.withValues(alpha: 0.8),
          Colors.black.withValues(alpha: 0.46),
          Colors.black.withValues(alpha: 0.16),
          Colors.black.withValues(alpha: 0),
        ],
        stops: const [0, 0.3, 0.57, 0.8, 1],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: r)),
  );
  return _cutPicture = rec.endRecording();
}

ui.Picture _getBloomPicture(Color color, double peakAlpha) {
  final key = (color.toARGB32() ^ ((peakAlpha * 255).round() << 24));
  final existing = _bloomCache[key];
  if (existing != null) return existing;
  if (_bloomCache.length > 32) _bloomCache.clear();
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  const r = 100.0;
  c.drawCircle(
    Offset.zero,
    r,
    Paint()
      ..blendMode = BlendMode.plus
      ..shader = RadialGradient(
        colors: [
          color.withValues(alpha: peakAlpha),
          color.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: r)),
  );
  return _bloomCache[key] = rec.endRecording();
}

void _drawBloomPicture(
  Canvas canvas,
  Offset center,
  double r,
  Color color, [
  double peakAlpha = 0.16,
]) {
  if (r <= 0.5) return;
  canvas.save();
  canvas.translate(center.dx, center.dy);
  canvas.scale(r / 100.0);
  canvas.drawPicture(_getBloomPicture(color, peakAlpha));
  canvas.restore();
}

final Map<int, ui.Picture> _shadowPictures = {};

/// A unit-radius soft shadow, darkest [level] eighths at its heart.
ui.Picture _getShadowPicture(int level) {
  final cached = _shadowPictures[level];
  if (cached != null) return cached;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec);
  const r = 100.0;
  final a = (level / 8).clamp(0.0, 1.0);
  c.drawCircle(
    Offset.zero,
    r,
    Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF020104).withValues(alpha: a),
          const Color(0xFF020104).withValues(alpha: a * 0.55),
          const Color(0xFF020104).withValues(alpha: 0),
        ],
        stops: const [0, 0.55, 1],
      ).createShader(Rect.fromCircle(center: Offset.zero, radius: r)),
  );
  return _shadowPictures[level] = rec.endRecording();
}

final Map<String, ui.Picture> _vignetteCache = {};
final Map<String, TextPainter> _popTextCache = {};

/// The full-screen pass over the scene (see shaders/scene.frag): the
/// darkness and every light, their glow, fog, grain, the vignette and the
/// hurt edge in one draw. It loads once in the background; until it has,
/// and wherever shaders are unavailable, the frame is drawn the old way.
class SceneShade {
  static ui.FragmentShader? _shader;
  static bool _tried = false;
  static late ui.UniformVec2Slot size;
  static late ui.UniformFloatSlot time;
  static late ui.UniformVec2Slot cam;
  static late ui.UniformVec4Slot dark;
  static late ui.UniformFloatSlot count;
  static late ui.UniformArray<ui.UniformVec4Slot> light;
  static late ui.UniformArray<ui.UniformVec4Slot> tint;
  static late ui.UniformVec4Slot fog;
  static late ui.UniformVec4Slot lift;
  static late ui.UniformVec4Slot hurt;
  static ui.Image? _noise;

  /// For tests: draw the old way.
  static bool enabled = true;

  static const int maxLights = 32;

  /// The shader with [noise] bound, or null while it loads.
  static ui.FragmentShader? ready(ui.Image? noise) {
    if (!_tried) {
      _tried = true;
      ui.FragmentProgram.fromAsset('shaders/scene.frag').then((p) {
        final sh = p.fragmentShader();
        size = sh.getUniformVec2('uSize');
        time = sh.getUniformFloat('uTime');
        cam = sh.getUniformVec2('uCam');
        dark = sh.getUniformVec4('uDark');
        count = sh.getUniformFloat('uCount');
        light = sh.getUniformVec4Array('uLight');
        tint = sh.getUniformVec4Array('uTint');
        fog = sh.getUniformVec4('uFog');
        lift = sh.getUniformVec4('uLift');
        hurt = sh.getUniformVec4('uHurt');
        _shader = sh;
      }, onError: (Object _) {});
    }
    final sh = _shader;
    if (sh == null || noise == null || !enabled) return null;
    if (!identical(_noise, noise)) {
      sh.setImageSampler(0, noise, filterQuality: FilterQuality.medium);
      _noise = noise;
    }
    return sh;
  }
}

/// Paints one frame of the dungeon: the stone, everything standing on it,
/// the particles, and then the darkness with the lights cut out of it.
class DungeonPainter extends CustomPainter {
  DungeonPainter({
    required this.engine,
    required this.art,
    required this.palette,
    required this.tile,
    required this.visited,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final DungeonEngine engine;
  final DungeonArt art;
  final AppPalette palette;
  final double tile;
  final Set<World> visited;

  LevelMap get map => engine.map;
  double get t => engine.time;

  @override
  void paint(Canvas canvas, Size size) {
    final T = tile;
    final full = Offset.zero & size;
    canvas.clipRect(full);
    canvas.drawRect(full, Paint()..color = const Color(0xFF050409));

    // Heavy blows push the camera in a touch, then let it settle.
    final zoom = 1 + engine.punch * 0.045;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(zoom);
    canvas.translate(-size.width / 2, -size.height / 2);

    var shake = Offset.zero;
    if (engine.shake > 0) {
      final r = math.Random((t * 1000).floor());
      shake = Offset(
        (r.nextDouble() - 0.5) * engine.shake * T * 2,
        (r.nextDouble() - 0.5) * engine.shake * T * 2,
      );
    }
    final cam = engine.camera;
    final origin = Offset(-cam.dx * T, -cam.dy * T) + shake;

    final off = labOff;
    SpriteShading.beginFrame();
    if (off.isNotEmpty) SpriteShading.enabled = !off.contains('spriteshade');
    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    if (!off.contains('static')) _drawStatic(canvas, size, origin, T);
    _decals(canvas);
    _floorGlow(canvas);
    if (!off.contains('drawables')) _drawables(canvas, size, origin);
    if (!off.contains('particles')) _particles(canvas);
    canvas.restore();

    // One pass for the lights, fog and vignette where the shader runs.
    final scene = off.contains('scene')
        ? null
        : SceneShade.ready(art.vfx.images['macro']);
    if (!off.contains('light')) {
      if (scene != null) {
        _sceneShade(scene, canvas, size, origin);
      } else {
        _lighting(canvas, size, origin);
      }
    }
    _lightShafts(canvas, size, origin);
    _bars(canvas, origin);
    _pops(canvas, origin);
    _reticle(canvas, origin);
    if (!off.contains('grade')) _grade(canvas, size, lift: scene == null);
    if (scene == null) {
      if (!off.contains('vignette')) _vignette(canvas, size);
    }
    canvas.restore();
  }

  /// Passes left out of the frame, named in a lab build's page address, to
  /// time what each one costs. Always empty in a normal build.
  static Set<String> labOff = const {};

  // Static layer ---------------------------------------------------------------

  _StaticLayer _staticLayer(double T) {
    final key =
        '${map.id}:${T.toStringAsFixed(2)}:${palette.dark}:${art.env.length}:'
        '${art.vfx.images.containsKey('macro')}';
    final cached = _staticCache[key];
    if (cached != null) return cached;
    if (_staticCache.length >= 6) {
      _staticCache.remove(_staticCache.keys.first)?.dispose();
    }
    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    _paintStatic(canvas, T);
    final layer = _StaticLayer(key, rec.endRecording());
    _staticCache[key] = layer;
    return layer;
  }

  /// The floor and walls, from painted squares where they are ready. One
  /// square is painted a frame; the rest of the view replays the
  /// picture until its turn comes.
  void _drawStatic(Canvas canvas, Size size, Offset origin, double T) {
    final layer = _staticLayer(T);
    if (labOff.contains('chunks')) {
      canvas.drawPicture(layer.picture);
      return;
    }
    final dpr =
        (ui.PlatformDispatcher.instance.implicitView?.devicePixelRatio ?? 1)
            .clamp(1.0, 2.0);
    if (layer.scale != dpr) {
      layer.drop();
      layer.scale = dpr;
    }
    const c = _StaticLayer.chunk;
    // A tile of margin for the camera's punch and shake.
    final view = Rect.fromLTWH(
      -origin.dx,
      -origin.dy,
      size.width,
      size.height,
    ).inflate(T);
    final level = Rect.fromLTWH(0, 0, map.width * T, map.height * T)
        .inflate(T * 2);
    final area = view.intersect(level);
    if (area.isEmpty) return;
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      // Hard edges, so neighbouring squares meet without a seam.
      ..isAntiAlias = false;
    var painted = 0;
    for (var cy = (area.top / c).floor(); cy * c < area.bottom; cy++) {
      for (var cx = (area.left / c).floor(); cx * c < area.right; cx++) {
        final rect = Rect.fromLTWH(cx * c, cy * c, c, c);
        var img = layer.chunks[(cx, cy)];
        // Painting a square reads it back from the GPU on the web, so one
        // a frame at most, to keep that from showing as a hitch.
        if (img == null && painted < 1) {
          painted++;
          final px = (c * dpr).round();
          final rec = ui.PictureRecorder();
          Canvas(rec)
            ..scale(px / c)
            ..translate(-rect.left, -rect.top)
            ..drawPicture(layer.picture);
          final pic = rec.endRecording();
          img = layer.chunks[(cx, cy)] = pic.toImageSync(px, px);
          pic.dispose();
        }
        if (img == null) {
          canvas.save();
          canvas.clipRect(rect);
          canvas.drawPicture(layer.picture);
          canvas.restore();
          continue;
        }
        canvas.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          rect,
          paint,
        );
      }
    }
    // Forget squares far from the view once there are many.
    if (layer.chunks.length > 36) {
      final mid = view.center;
      final far = layer.chunks.keys.toList()
        ..sort((a, b) {
          double d((int, int) k) =>
              (Offset((k.$1 + 0.5) * c, (k.$2 + 0.5) * c) - mid)
                  .distanceSquared;
          return d(b).compareTo(d(a));
        });
      for (final k in far.take(layer.chunks.length - 30)) {
        layer.chunks.remove(k)?.dispose();
      }
    }
  }

  Color _roomTint(Cell c) {
    final realm = map.realm;
    if (realm != null) return palette.world(realm);
    final w = worldOfRoom(map.roomAt(c));
    if (w == null) return const Color(0x00000000);
    return palette.world(w);
  }

  (Color base, Color trim, Color brickLight, Color brickDark) _biomeColors() =>
      switch (map.realm) {
        null => (
          palette.dark ? const Color(0xFF2B2632) : const Color(0xFF433C4A),
          const Color(0xFF5B5166),
          const Color(0xFF3E3646),
          const Color(0xFF2E2835),
        ),
        World.synapse => (
          palette.dark ? const Color(0xFF232036) : const Color(0xFF383450),
          const Color(0xFF8C724A),
          const Color(0xFF36314D),
          const Color(0xFF262238),
        ),
        World.centuries => (
          palette.dark ? const Color(0xFF1B2436) : const Color(0xFF2E3A52),
          const Color(0xFF6E5D4F),
          const Color(0xFF2F3B52),
          const Color(0xFF212B3D),
        ),
        World.canada => (
          palette.dark ? const Color(0xFF1E2834) : const Color(0xFF334152),
          const Color(0xFF7A93AD),
          const Color(0xFF354558),
          const Color(0xFF253242),
        ),
        World.alef => (
          palette.dark ? const Color(0xFF2F251E) : const Color(0xFF493A2E),
          const Color(0xFF87683A),
          const Color(0xFF4A3B30),
          const Color(0xFF342921),
        ),
      };

  String get _biome => map.realm?.name ?? 'hub';

  /// A paint that fills with one of the baked stone textures at tile scale.
  Paint? _texPaint(
    String key,
    double T, {
    Offset at = Offset.zero,
    double sy = 1,
  }) {
    final img = art.env[key];
    if (img == null) return null;
    final k = T / DungeonArt.envPxPerTile;
    final m = Matrix4.identity()
      ..translateByDouble(at.dx, at.dy, 0, 1)
      ..scaleByDouble(k, k * sy, 1, 1);
    return Paint()
      ..filterQuality = FilterQuality.medium
      ..shader = ImageShader(
        img,
        TileMode.repeated,
        sy == 1 ? TileMode.repeated : TileMode.clamp,
        m.storage,
        filterQuality: FilterQuality.medium,
      );
  }

  void _paintStatic(Canvas canvas, double T) {
    final floorTex = _texPaint('${_biome}_floor', T);
    if (floorTex != null) {
      _paintTexturedFloor(canvas, T, floorTex);
    } else {
      _paintDrawnFloor(canvas, T);
    }
    _paintWallsAndShade(canvas, T);
  }

  /// Photographed stone over every floor cell, with a faint wash of the
  /// realm's colour and some broad patches of grime so the repeat hides.
  void _paintTexturedFloor(Canvas canvas, double T, Paint stone) {
    final floor = Path();
    for (var y = 0; y < map.height; y++) {
      var run = -1;
      for (var x = 0; x <= map.width; x++) {
        final open = x < map.width && map.isFloor(Cell(x, y));
        if (open && run < 0) run = x;
        if (!open && run >= 0) {
          floor.addRect(Rect.fromLTRB(run * T, y * T, x * T, (y + 1) * T));
          run = -1;
        }
      }
    }
    canvas.drawPath(floor, stone);
    canvas.save();
    canvas.clipPath(floor);
    // Two broad brightness maps at unrelated scales and angles, so the
    // stone's own repeat never lines up with anything.
    final macro = art.vfx.images['macro'];
    if (macro != null) {
      final bounds = Rect.fromLTWH(0, 0, map.width * T, map.height * T);
      for (final (tiles, turn, strength) in const [
        (17.0, 0.0, 1.0),
        (6.3, 0.62, 0.8),
      ]) {
        final k = T * tiles / macro.width;
        final m = Matrix4.identity()
          ..rotateZ(turn)
          ..scaleByDouble(k, k, 1, 1);
        canvas.drawRect(
          bounds,
          Paint()
            ..blendMode = BlendMode.modulate
            ..shader = ImageShader(
              macro,
              TileMode.repeated,
              TileMode.repeated,
              m.storage,
              filterQuality: FilterQuality.medium,
            )
            ..color = Colors.white.withValues(alpha: strength),
        );
      }
    }
    final realm = map.realm;
    if (realm != null) {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, map.width * T, map.height * T),
        Paint()..color = palette.world(realm).withValues(alpha: 0.05),
      );
    }
    canvas.restore();
    if (map.isHub) {
      _carpet(canvas, T);
      _sigils(canvas, T);
    } else {
      _chamberSigils(canvas, T);
    }
  }

  void _paintDrawnFloor(Canvas canvas, double T) {
    final (base, _, _, _) = _biomeColors();
    final gap = Paint()..color = const Color(0xFF141118);
    final fill = Paint();
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, T * 0.022);
    final realm = map.realm;

    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        final c = Cell(x, y);
        if (!map.isFloor(c)) continue;
        final r = math.Random(x * 92821 + y * 68917 + 7);
        final rect = Rect.fromLTWH(x * T, y * T, T, T);
        canvas.drawRect(rect, gap);
        final tint = _roomTint(c);
        var stone = Color.lerp(base, tint, tint.a == 0 ? 0 : 0.09)!;
        final pattern = r.nextInt(4);
        final g = T * 0.035;
        final stones = <Rect>[
          if (pattern == 0) rect.deflate(g),
          if (pattern == 1) ...[
            Rect.fromLTWH(x * T + g, y * T + g, T - 2 * g, T / 2 - 1.5 * g),
            Rect.fromLTWH(
              x * T + g,
              y * T + T / 2 + g / 2,
              T - 2 * g,
              T / 2 - 1.5 * g,
            ),
          ],
          if (pattern == 2) ...[
            Rect.fromLTWH(x * T + g, y * T + g, T * 0.6 - 1.5 * g, T - 2 * g),
            Rect.fromLTWH(
              x * T + T * 0.6 + g / 2,
              y * T + g,
              T * 0.4 - 1.5 * g,
              T - 2 * g,
            ),
          ],
          if (pattern == 3)
            for (var i = 0; i < 4; i++)
              Rect.fromLTWH(
                x * T + (i % 2) * T / 2 + g * (i % 2 == 0 ? 1 : 0.5),
                y * T + (i ~/ 2) * T / 2 + g * (i ~/ 2 == 0 ? 1 : 0.5),
                T / 2 - 1.5 * g,
                T / 2 - 1.5 * g,
              ),
        ];
        for (final s in stones) {
          final j = (r.nextDouble() - 0.5) * 0.12;
          stone = Color.lerp(base, tint, tint.a == 0 ? 0 : 0.09)!;
          final shade = j > 0
              ? Color.lerp(stone, Colors.white, j)!
              : Color.lerp(stone, Colors.black, -j)!;
          fill.color = shade;
          final rr = RRect.fromRectAndRadius(s, Radius.circular(T * 0.04));
          canvas.drawRRect(rr, fill);
          // Light from the top-left, shadow on the bottom-right.
          line.color = Colors.white.withValues(alpha: 0.07);
          canvas.drawLine(
            s.topLeft + Offset(1, 1),
            s.topRight + Offset(-1, 1),
            line,
          );
          canvas.drawLine(
            s.topLeft + Offset(1, 1),
            s.bottomLeft + Offset(1, -1),
            line,
          );
          line.color = Colors.black.withValues(alpha: 0.28);
          canvas.drawLine(
            s.bottomLeft + Offset(1, -1),
            s.bottomRight + Offset(-1, -1),
            line,
          );
        }
        // Biome inlays & stone details (baked into static Picture).
        if (realm == World.synapse && r.nextDouble() < 0.22) {
          line.color = const Color(0xFFD6AC54).withValues(alpha: 0.14);
          canvas.drawLine(
            Offset(x * T + T * 0.2, y * T + T * 0.5),
            Offset(x * T + T * 0.8, y * T + T * 0.5),
            line,
          );
          canvas.drawCircle(
            Offset(x * T + T * 0.5, y * T + T * 0.5),
            T * 0.12,
            line,
          );
        } else if (realm == World.centuries && r.nextDouble() < 0.24) {
          line.color = const Color(0xFF5CC8FF).withValues(alpha: 0.12);
          final p1 = Offset(x * T + T * 0.25, y * T + T * 0.3);
          final p2 = Offset(x * T + T * 0.72, y * T + T * 0.7);
          canvas.drawLine(p1, p2, line);
          fill.color = const Color(0xFFFFE9B0).withValues(alpha: 0.2);
          canvas.drawCircle(p1, T * 0.03, fill);
          canvas.drawCircle(p2, T * 0.025, fill);
        } else if (realm == World.canada && r.nextDouble() < 0.2) {
          // Icy crystal veins
          line.color = const Color(0xFF9FD8FF).withValues(alpha: 0.16);
          canvas.drawLine(
            Offset(x * T + r.nextDouble() * T, y * T + r.nextDouble() * T),
            Offset(x * T + r.nextDouble() * T, y * T + r.nextDouble() * T),
            line,
          );
        } else if (realm == World.alef && r.nextDouble() < 0.22) {
          line.color = const Color(0xFFFFA552).withValues(alpha: 0.13);
          canvas.drawRect(rect.deflate(T * 0.22), line);
        }

        if (r.nextDouble() < 0.14) {
          final crack = Path()
            ..moveTo(x * T + r.nextDouble() * T, y * T + r.nextDouble() * T);
          for (var i = 0; i < 3; i++) {
            crack.relativeLineTo(
              (r.nextDouble() - 0.5) * T * 0.4,
              (r.nextDouble() - 0.5) * T * 0.4,
            );
          }
          line.color = Colors.black.withValues(alpha: 0.35);
          canvas.drawPath(crack, line);
        }
        if (r.nextDouble() < 0.1) {
          fill.color =
              (realm == World.canada
                      ? const Color(0xFF7FAEC8)
                      : const Color(0xFF4F6B3A))
                  .withValues(alpha: 0.22);
          for (var i = 0; i < 4; i++) {
            canvas.drawCircle(
              Offset(x * T + r.nextDouble() * T, y * T + r.nextDouble() * T),
              T * (0.03 + r.nextDouble() * 0.05),
              fill,
            );
          }
        }
      }
    }

    if (map.isHub) {
      _carpet(canvas, T);
      _sigils(canvas, T);
    } else {
      _chamberSigils(canvas, T);
    }
  }

  void _paintWallsAndShade(Canvas canvas, double T) {
    // Walls: a dark top, and a brick face wherever the floor below shows it.
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        final c = Cell(x, y);
        if (map.isFloor(c) || !_touchesFloor(c)) continue;
        _wall(canvas, c, T);
      }
    }

    // Soft shadow where the floor meets a wall.
    for (var y = 0; y < map.height; y++) {
      for (var x = 0; x < map.width; x++) {
        final c = Cell(x, y);
        if (!map.isFloor(c)) continue;
        final rect = Rect.fromLTWH(x * T, y * T, T, T);
        void shadow(Rect r, Alignment from, Alignment to, double a) {
          canvas.drawRect(
            r,
            Paint()
              ..shader = LinearGradient(
                begin: from,
                end: to,
                colors: [
                  Colors.black.withValues(alpha: a),
                  Colors.black.withValues(alpha: 0),
                ],
              ).createShader(r),
          );
        }

        if (!map.isFloor(Cell(x, y - 1))) {
          shadow(
            Rect.fromLTWH(rect.left, rect.top, T, T * 0.55),
            Alignment.topCenter,
            Alignment.bottomCenter,
            0.55,
          );
        }
        if (!map.isFloor(Cell(x - 1, y))) {
          shadow(
            Rect.fromLTWH(rect.left, rect.top, T * 0.3, T),
            Alignment.centerLeft,
            Alignment.centerRight,
            0.4,
          );
        }
        if (!map.isFloor(Cell(x + 1, y))) {
          shadow(
            Rect.fromLTWH(rect.right - T * 0.3, rect.top, T * 0.3, T),
            Alignment.centerRight,
            Alignment.centerLeft,
            0.4,
          );
        }
      }
    }
  }

  bool _touchesFloor(Cell c) {
    for (var dy = -1; dy <= 1; dy++) {
      for (var dx = -1; dx <= 1; dx++) {
        if (map.isFloor(Cell(c.x + dx, c.y + dy))) return true;
      }
    }
    return false;
  }

  void _wall(Canvas canvas, Cell c, double T) {
    final topTex = _texPaint('top', T);
    final faceTex = _texPaint(
      '${_biome}_wall',
      T,
      at: Offset(0, c.y * T + T * 0.36),
      sy: 0.64,
    );
    if (topTex != null && faceTex != null) {
      _texturedWall(canvas, c, T, topTex, faceTex);
      return;
    }
    final x = c.x * T;
    final y = c.y * T;
    final r = math.Random(c.x * 31337 + c.y * 7331);
    final top = palette.dark
        ? const Color(0xFF16131C)
        : const Color(0xFF26212C);
    canvas.drawRect(Rect.fromLTWH(x, y, T, T), Paint()..color = top);
    // Speckle on the top so it is not flat.
    final speck = Paint()..color = Colors.white.withValues(alpha: 0.025);
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(
        Offset(x + r.nextDouble() * T, y + r.nextDouble() * T),
        T * 0.03,
        speck,
      );
    }
    final rim = Paint()
      ..color = const Color(0xFF3A3343)
      ..strokeWidth = math.max(1, T * 0.03);
    if (map.isFloor(Cell(c.x - 1, c.y))) {
      canvas.drawLine(Offset(x, y), Offset(x, y + T), rim);
    }
    if (map.isFloor(Cell(c.x + 1, c.y))) {
      canvas.drawLine(Offset(x + T, y), Offset(x + T, y + T), rim);
    }
    if (map.isFloor(Cell(c.x, c.y - 1))) {
      canvas.drawLine(Offset(x, y), Offset(x + T, y), rim);
    }

    if (!map.isFloor(Cell(c.x, c.y + 1))) return;

    // The brick face, seen from slightly above.
    final faceTop = y + T * 0.36;
    final faceH = T * 0.64;
    final rows = 4;
    final rowH = faceH / rows;
    final brick = Paint();
    canvas.drawRect(
      Rect.fromLTWH(x, faceTop, T, faceH),
      Paint()..color = const Color(0xFF1A161F),
    );
    final (_, trim, brickLight, brickDark) = _biomeColors();
    for (var row = 0; row < rows; row++) {
      final off = row.isOdd ? T / 4 : 0.0;
      for (var i = -1; i < 3; i++) {
        final bx = x + i * T / 2 + off;
        final rect = Rect.fromLTWH(
          bx + 1,
          faceTop + row * rowH + 1,
          T / 2 - 2,
          rowH - 2,
        ).intersect(Rect.fromLTWH(x, faceTop, T, faceH));
        if (rect.width <= 0) continue;
        final j = r.nextDouble();
        brick.color = Color.lerp(brickLight, brickDark, j)!;
        canvas.drawRect(rect, brick);
      }
    }
    final faceRect = Rect.fromLTWH(x, faceTop, T, faceH);
    canvas.drawRect(
      faceRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.06),
            Colors.black.withValues(alpha: 0.45),
          ],
        ).createShader(faceRect),
    );
    canvas.drawLine(
      Offset(x, faceTop),
      Offset(x + T, faceTop),
      Paint()
        ..color = trim
        ..strokeWidth = math.max(1.5, T * 0.035),
    );
  }

  /// A wall cell in baked stone: rough rock on top and, where the floor
  /// below can see it, a masonry face foreshortened by the camera.
  void _texturedWall(Canvas canvas, Cell c, double T, Paint top, Paint face) {
    final x = c.x * T;
    final y = c.y * T;
    final cell = Rect.fromLTWH(x, y, T, T);
    canvas.drawRect(cell, top);
    canvas.drawRect(
      cell,
      Paint()..color = Colors.black.withValues(alpha: 0.35),
    );
    final rim = Paint()
      ..color = const Color(0xFF6B6258).withValues(alpha: 0.55)
      ..strokeWidth = math.max(1, T * 0.025);
    if (map.isFloor(Cell(c.x - 1, c.y))) {
      canvas.drawLine(Offset(x, y), Offset(x, y + T), rim);
    }
    if (map.isFloor(Cell(c.x + 1, c.y))) {
      canvas.drawLine(Offset(x + T, y), Offset(x + T, y + T), rim);
    }
    if (map.isFloor(Cell(c.x, c.y - 1))) {
      canvas.drawLine(Offset(x, y), Offset(x + T, y), rim);
    }
    if (!map.isFloor(Cell(c.x, c.y + 1))) return;

    final faceRect = Rect.fromLTWH(x, y + T * 0.36, T, T * 0.64);
    canvas.drawRect(faceRect, face);
    // Darker toward the floor, with a lit lip along the top.
    canvas.drawRect(
      faceRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: 0.05),
            Colors.black.withValues(alpha: 0.15),
            Colors.black.withValues(alpha: 0.6),
          ],
          stops: const [0, 0.45, 1],
        ).createShader(faceRect),
    );
    canvas.drawLine(
      faceRect.topLeft,
      faceRect.topRight,
      Paint()
        ..color = const Color(0xFFCFC2AE).withValues(alpha: 0.35)
        ..strokeWidth = math.max(1, T * 0.02),
    );
  }

  void _carpet(Canvas canvas, double T) {
    final a = map.carpet!;
    final rect = Rect.fromLTRB(
      (a.left - 0.2) * T,
      (a.top) * T,
      (a.right + 1.2) * T,
      (a.bottom + 1) * T,
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF4A1020), Color(0xFF6E1A2E), Color(0xFF4A1020)],
        ).createShader(rect),
    );
    final trim = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFFB88A3E)
      ..strokeWidth = T * 0.04;
    canvas.drawRect(rect.deflate(T * 0.09), trim);
    trim.strokeWidth = T * 0.015;
    canvas.drawRect(rect.deflate(T * 0.17), trim);
    // A repeating diamond down the middle.
    final diamond = Paint()
      ..color = const Color(0xFFB88A3E).withValues(alpha: 0.55);
    for (var y = a.top; y <= a.bottom; y++) {
      final cx = rect.center.dx;
      final cy = (y + 0.5) * T;
      final d = T * 0.16;
      canvas.drawPath(
        Path()
          ..moveTo(cx, cy - d)
          ..lineTo(cx + d * 0.7, cy)
          ..lineTo(cx, cy + d)
          ..lineTo(cx - d * 0.7, cy)
          ..close(),
        diamond,
      );
    }
  }

  void _sigils(Canvas canvas, double T) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white.withValues(alpha: 0.07)
      ..strokeWidth = T * 0.03;
    for (final prop in map.props) {
      if (prop.kind != PropKind.portal && prop.kind != PropKind.crystal) {
        continue;
      }
      final c = Offset((prop.at.x + 0.5) * T, (prop.at.y + 0.75) * T);
      canvas.drawOval(
        Rect.fromCenter(center: c, width: T * 2.3, height: T * 1.15),
        p,
      );
      canvas.drawOval(
        Rect.fromCenter(center: c, width: T * 1.9, height: T * 0.92),
        p,
      );
      for (var i = 0; i < 12; i++) {
        final a = i / 12 * math.pi * 2;
        final o = c + Offset(math.cos(a) * T * 1.05, math.sin(a) * T * 0.52);
        canvas.drawLine(o, o + Offset(0, -T * 0.05), p);
      }
    }
  }

  // Dynamic --------------------------------------------------------------------

  void _floorGlow(Canvas canvas) {
    final T = tile;
    // Warm floor pools beneath torches and braziers.
    for (final p in map.props) {
      if (p.kind == PropKind.brazier) {
        final flick = engine.motion
            ? 0.88 + 0.12 * math.sin(t * 9 + p.at.x * 1.7 + p.at.y)
            : 1.0;
        _drawBloomPicture(
          canvas,
          Offset((p.at.x + 0.5) * T, (p.at.y + 0.6) * T),
          T * 1.65 * flick,
          const Color(0xFFFF8A2B),
          0.14,
        );
      }
      if (p.kind != PropKind.portal && p.kind != PropKind.crystal) {
        continue;
      }
      if (_sealed(propLabel(p))) continue;
      final color = p.world != null ? palette.world(p.world!) : palette.pink;
      final c = Offset((p.at.x + 0.5) * T, (p.at.y + 0.75) * T);
      final pulse = 0.55 + 0.25 * math.sin(t * 2 + p.at.x);
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.scale(1.0, 0.5);
      _drawBloomPicture(canvas, Offset.zero, T * 1.35, color, 0.32 * pulse);
      canvas.restore();
      final runes = Paint()
        ..color = color.withValues(alpha: 0.5 * pulse)
        ..strokeWidth = T * 0.035
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 12; i++) {
        final a = i / 12 * math.pi * 2 + t * 0.25;
        final o = c + Offset(math.cos(a) * T * 1.05, math.sin(a) * T * 0.52);
        canvas.drawLine(o, o + Offset(0, -T * 0.06), runes);
      }
    }
    // Cleared realm chamber floor sigils glow brightly.
    if (!map.isHub) {
      for (var i = 0; i < map.chambers.length; i++) {
        if (!engine.chamberDone(i)) continue;
        final ch = map.chambers[i];
        final c = ch.area.center * T;
        _drawBloomPicture(
          canvas,
          c,
          T * 3.0,
          engine.realmCleared ? const Color(0xFF4ADE9F) : _realmColor,
          0.11,
        );
      }
    }
  }

  Prop propLabel(Prop p) => p;

  /// A portal is sealed until the realm before it is cleared (hub) or until
  /// the realm's last chamber is (the exit).
  bool _sealed(Prop prop) {
    if (prop.kind != PropKind.portal) return false;
    if (map.isHub) return !engine.unlocked(prop.world!);
    return prop == map.exit && !engine.exitActive;
  }

  /// Faint rings on the floor of each chamber of a realm.
  void _chamberSigils(Canvas canvas, double T) {
    final color = palette.world(map.realm!);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..color = color.withValues(alpha: 0.10)
      ..strokeWidth = T * 0.04;
    for (final ch in map.chambers) {
      final c = ch.area.center * T;
      final r =
          math.min(ch.area.right - ch.area.left, ch.area.bottom - ch.area.top) *
          0.36 *
          T;
      canvas.drawOval(
        Rect.fromCenter(center: c, width: r * 2, height: r * 2),
        p,
      );
      canvas.drawOval(
        Rect.fromCenter(center: c, width: r * 1.55, height: r * 1.55),
        p,
      );
      for (var i = 0; i < 16; i++) {
        final a = i / 16 * math.pi * 2;
        final o = c + Offset(math.cos(a), math.sin(a)) * r;
        canvas.drawLine(o, o + Offset(math.cos(a), math.sin(a)) * T * 0.14, p);
      }
    }
  }

  void _drawables(Canvas canvas, Size size, Offset origin) {
    final T = tile;
    final view = Rect.fromLTWH(
      -origin.dx / T - 3,
      -origin.dy / T - 3,
      size.width / T + 6,
      size.height / T + 6,
    );
    final items = <(double, void Function())>[];

    for (final prop in map.props) {
      if (!view.contains(Offset(prop.at.x.toDouble(), prop.at.y.toDouble()))) {
        continue;
      }
      items.add((prop.at.y + 0.9, () => _prop(canvas, prop)));
    }
    if (engine.gate > 0 && engine.gateChamber >= 0) {
      for (final c in map.chambers[engine.gateChamber].gates) {
        items.add((c.y + 0.95, () => _gate(canvas, c)));
      }
    }
    if (art.props.isNotEmpty) {
      for (final d in _decor()) {
        if (!view.contains(d.at)) continue;
        items.add((
          d.at.dy - 0.1,
          () {
            _shadow(canvas, d.at * T, 0.6, 0.45);
            _propArt(canvas, d.name, d.at * T, flip: d.flip);
          },
        ));
      }
    }
    for (final c in engine.pickups) {
      if (!view.contains(Offset(c.x, c.y))) continue;
      items.add((c.y + 0.1, () => _pickup(canvas, c)));
    }
    for (final e in engine.enemies) {
      if (!e.alive && e.dying > (_enemySheet(e) != null ? 2.0 : 0.5)) continue;
      items.add((e.y, () => _enemy(canvas, e)));
    }
    for (final torch in map.torches) {
      if (!view.contains(Offset(torch.x.toDouble(), torch.y.toDouble()))) {
        continue;
      }
      items.add((torch.y + 0.95, () => _torch(canvas, torch)));
    }
    items.add((engine.player.y, () => _player(canvas)));
    items.sort((a, b) => a.$1.compareTo(b.$1));
    for (final i in items) {
      i.$2();
    }
    _telegraphs(canvas);
    _burning(canvas);
    _auras(canvas);
    _orbs(canvas);
    _fx(canvas);
    _projectiles(canvas);
    _wisp(canvas);
  }

  /// The lights that cast shadows: the lamp wisp, and the braziers of the
  /// level, in tile units with a strength each.
  List<(Offset, double)> get _casters {
    final list = <(Offset, double)>[(engine.wisp, 1.0)];
    for (final p in map.props) {
      if (p.kind == PropKind.brazier) {
        list.add((Offset(p.at.x + 0.5, p.at.y + 0.2), 1.3));
      }
    }
    return list;
  }

  List<(Offset, double)>? _casterCache;
  Offset _wispWas = Offset.zero;

  /// A contact shadow right under [feet] and a longer one thrown away from
  /// the nearby lights, so everything standing on the floor sits in it.
  void _shadow(Canvas canvas, Offset feet, double w, [double a = 0.5]) {
    final T = tile;
    if (_casterCache == null || _wispWas != engine.wisp) {
      _casterCache = _casters;
      _wispWas = engine.wisp;
    }
    // Sum each light's push away from it, nearer and stronger ones counting
    // for more.
    var push = Offset.zero;
    var strength = 0.0;
    for (final (at, k) in _casterCache!) {
      final d = Offset(feet.dx / T - at.dx, feet.dy / T - at.dy);
      final dist = d.distance;
      if (dist > 7 || dist < 0.05) continue;
      final wgt = k / (1 + dist * dist * 0.35);
      push += d / dist * wgt;
      strength += wgt;
    }
    final rx = (w * T) / 2;

    void ellipse(Offset at, double radiusX, double radiusY, double angle,
        double alpha) {
      final level = (alpha.clamp(0.0, 1.0) * 8).round();
      if (level <= 0) return;
      canvas.save();
      canvas.translate(at.dx, at.dy);
      if (angle != 0) canvas.rotate(angle);
      canvas.scale(radiusX / 100.0, radiusY / 100.0);
      canvas.drawPicture(_getShadowPicture(level));
      canvas.restore();
    }

    // Cast shadow: stretched along the push, fainter the more lights fight.
    if (push.distance > 0.02) {
      final dir = push / push.distance;
      final len = (0.18 + 0.32 * strength.clamp(0.0, 1.2)) * T;
      final center = feet + Offset(dir.dx * len * 0.55, dir.dy * len * 0.3);
      final angle = math.atan2(dir.dy * 0.5, dir.dx);
      ellipse(center, rx + len * 0.55, rx * 0.4, angle, a * 0.7);
    } else {
      ellipse(feet, rx * 1.1, rx * 0.38, 0, a * 0.7);
    }
    // Contact shadow: tight and dark where the foot meets the stone.
    ellipse(feet, rx * 0.62, rx * 0.2, 0, a * 1.5);
  }

  /// The rim lights on a model standing at [feet]: the warm lamp wisp, and a
  /// cool wash of the realm's colour from the far side.
  List<Rim> _rims(Offset feet, {double scale = 1}) {
    if (labOff.contains('rims')) return const [];
    final T = tile;
    final w = Offset(engine.wisp.dx * T, engine.wisp.dy * T);
    final d = w - (feet - Offset(0, T * 0.5 * scale));
    final dist = d.distance;
    if (dist < 1) return const [];
    final dir = d / dist;
    final near = (1 - dist / (T * 7)).clamp(0.0, 1.0);
    return [
      Rim(dir, const Color(0xFFFFC77A), 0.55 * near + 0.1),
      Rim(-dir, _realmColor, 0.28),
    ];
  }

  /// The room's colour as the sprite shader works it into shadows.
  Color get _ambient => _realmColor.withValues(alpha: 0.2);

  Color get _realmColor =>
      map.realm != null ? palette.world(map.realm!) : const Color(0xFF6C7BD6);

  void _player(Canvas canvas) {
    final T = tile;
    final p = engine.player;
    final feet = Offset(p.x * T, p.y * T);
    final dead = engine.dead;
    final fall = dead ? (engine.deadT / 0.5).clamp(0.0, 1.0) : 0.0;

    if (!dead) {
      // The lamp's warmth pooled on the stone around the knight's feet.
      art.vfx.stamp(
        canvas,
        'glow',
        feet,
        T * 3.0,
        T * 1.5,
        const Color(0xFFFFB45A),
        alpha: 0.16,
      );
    }
    _shadow(canvas, feet, 0.85, dead ? 0.5 * (1 - fall * 0.4) : 0.5);

    var opacity = 1.0;
    if (p.invuln > 0 && !p.dashing && !p.bashing && engine.motion && !dead) {
      opacity = (t * 18).floor().isEven ? 0.45 : 0.95;
    }

    final sheet = SpriteBank.get(SpriteBank.heroId(p.heroClass));
    if (sheet != null) {
      final (anim, frame) = SpriteBank.heroPose(sheet, engine);
      sheet.draw(
        canvas,
        anim,
        frame,
        p.face,
        feet,
        T,
        opacity: opacity,
        flash: const Color(0xFFFF5A5A),
        flashAmount: dead ? 0 : (p.hurt / 0.3) * 0.55,
        rims: _rims(feet),
        look: SpriteLook(ambient: _ambient),
      );
    } else {
      DungeonModels.drawHero(
        canvas,
        hero: p,
        feet: feet,
        T: T,
        time: t,
        motion: engine.motion,
        dead: dead,
        deadT: engine.deadT,
        opacity: opacity,
      );
    }

    // Subtle floor compass toward the next chamber or open exit in realms.
    final goal = engine.objectiveTarget;
    if (goal != null && !dead && engine.motion) {
      final dx = goal.dx - p.x;
      final dy = goal.dy - p.y;
      if (dx * dx + dy * dy > 4.0) {
        final ang = math.atan2(dy, dx);
        final pulse = 0.4 + 0.25 * math.sin(t * 4);
        final tip =
            feet + Offset(math.cos(ang) * T * 0.9, math.sin(ang) * T * 0.65);
        canvas.save();
        canvas.translate(tip.dx, tip.dy);
        canvas.rotate(math.atan2(math.sin(ang) * 0.65, math.cos(ang)));
        canvas.drawPath(
          Path()
            ..moveTo(-T * 0.07, -T * 0.07)
            ..lineTo(T * 0.06, 0)
            ..lineTo(-T * 0.07, T * 0.07),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = T * 0.028
            ..strokeCap = StrokeCap.round
            ..color =
                (engine.realmCleared ? const Color(0xFF4ADE9F) : _realmColor)
                    .withValues(alpha: pulse),
        );
        canvas.restore();
      }
    }

    // A small chevron on the floor showing where the next swing will go.
    if (!dead && engine.motion && !p.attacking && !p.bashing) {
      final dirX = math.cos(p.aim);
      final dirY = math.sin(p.aim);
      final tip = feet + Offset(dirX * T * 1.25, dirY * T * 0.8);
      final ang = math.atan2(dirY * 0.8, dirX);
      canvas.save();
      canvas.translate(tip.dx, tip.dy);
      canvas.rotate(ang);
      canvas.drawPath(
        Path()
          ..moveTo(-T * 0.09, -T * 0.09)
          ..lineTo(T * 0.05, 0)
          ..lineTo(-T * 0.09, T * 0.09),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = T * 0.03
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFE9B0).withValues(alpha: 0.45),
      );
      canvas.restore();
    }
  }

  void _wisp(Canvas canvas) {
    final T = tile;
    final w = engine.wisp;
    final bob = engine.motion ? math.sin(t * 2.6) * 0.08 : 0.0;
    final c = Offset(w.dx * T, (w.dy + bob) * T);
    DungeonModels.drawLampWisp(
      canvas,
      center: c,
      T: T,
      time: t,
      motion: engine.motion,
    );
  }

  void _enemy(Canvas canvas, Enemy e) {
    final T = tile;
    final feet = Offset(e.x * T, e.y * T);
    final appear = e.appear;

    if (e.state == EnemyState.spawning && engine.motion) {
      // A ring of light on the floor while it arrives.
      final r = e.radius * T * (2.2 - appear * 1.2);
      final rect = Rect.fromCenter(center: feet, width: r * 2, height: r * 1.2);
      canvas.drawOval(
        rect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = T * 0.05
          ..blendMode = BlendMode.plus
          ..color = const Color(0xFFB7A6FF)
              .withValues(alpha: 0.7 * (1 - appear)),
      );
    }

    final hover = e.kind == EnemyKind.wisp ? 0.45 : (e.boss ? 0.2 : 0.0);
    if (e.alive) {
      _shadow(canvas, feet, e.radius * 2.3 * (1 - hover * 0.3), 0.5 * appear);
    }

    if (e.dummy && art.props.containsKey('dummy')) {
      // The practice dummy rocks on its post when struck.
      canvas.save();
      canvas.translate(feet.dx, feet.dy);
      canvas.rotate(e.wobble * 0.5);
      _propArt(canvas, 'dummy', Offset.zero);
      canvas.restore();
      return;
    }
    final sheet = _enemySheet(e);
    if (sheet != null) {
      final (anim, frame) = SpriteBank.enemyPose(sheet, e, t);
      // Arriving, the model burns in out of violet light; dead, it lies a
      // moment and then burns away in embers of the realm's colour.
      final spawning = e.alive && e.state == EnemyState.spawning;
      final burn = spawning
          ? 1 - (appear * 1.5).clamp(0.0, 1.0)
          : e.alive
          ? 0.0
          : ((e.dying - 0.9) / 0.75).clamp(0.0, 1.0);
      final enraged = e.boss && e.hp <= e.maxHp / 2;
      sheet.draw(
        canvas,
        anim,
        frame,
        e.face,
        feet,
        T,
        scale: _enemyScale(e),
        shade: e.kind == EnemyKind.inkblot ? 0.78 : 1.0,
        flash: const Color(0xFFFFFFFF),
        flashAmount: e.alive ? (e.flash / 0.14).clamp(0.0, 1.0) * 0.42 : 0,
        rims: _rims(feet, scale: _enemyScale(e)),
        look: SpriteLook(
          ambient: _ambient,
          burn: burn,
          burnColor: spawning
              ? const Color(0xFFB7A6FF)
              : Color.lerp(_realmColor, const Color(0xFFFF8A3C), 0.55)!,
          outline: e.elite
              ? _affixColor(e.affix).withValues(alpha: 0.85)
              : enraged
              ? const Color(0xD9FF4A2A)
              : const Color(0x8C07040C),
          outlineWidth: e.elite || enraged ? 1.7 : 1.3,
        ),
      );
      if (burn > 0.02 && burn < 0.95 && !spawning && engine.motion) {
        // Embers lifting off the burning body.
        final k = burn * (1 - burn) * 4;
        for (var i = 0; i < 3; i++) {
          final ph = (t * 0.9 + i / 3 + e.phase) % 1.0;
          art.vfx.stamp(
            canvas,
            'glow',
            feet +
                Offset(
                  math.sin(e.phase * 7 + i * 2.1) * T * 0.3,
                  -T * (0.3 + ph * 1.4) * _enemyScale(e),
                ),
            T * 0.32,
            T * 0.32,
            const Color(0xFFFFA45A),
            alpha: k * (1 - ph),
          );
        }
      }
      return;
    }

    DungeonModels.drawEnemy(
      canvas,
      enemy: e,
      feet: feet,
      T: T,
      time: t,
      motion: engine.motion,
      realmColor: _realmColor,
      realm: map.realm,
    );
  }

  /// The rendered model for an enemy, once it has loaded. The practice
  /// dummy keeps its drawn shape.
  SpriteSheet? _enemySheet(Enemy e) =>
      e.dummy ? null : SpriteBank.get(SpriteBank.enemyId(e.kind, map.realm));

  double _enemyScale(Enemy e) => switch (e.kind) {
    EnemyKind.boss => 1.6,
    EnemyKind.sentinel => 1.25,
    _ => e.passive ? 0.9 : 1.0,
  };

  /// What an enemy is about to do, drawn on the floor so it can be dodged.
  void _telegraphs(Canvas canvas) {
    final T = tile;
    for (final b in engine.blasts) {
      final r = T * Blast.radius;
      final c = Offset(b.x * T, b.y * T);
      const orange = Color(0xFFFF8A3C);
      final k = b.progress;
      art.vfx.stamp(
        canvas,
        'glow',
        c,
        r * 2 * k,
        r * 1.3 * k,
        orange,
        alpha: 0.5 * k,
      );
      art.vfx.stamp(
        canvas,
        'rune',
        c,
        r * 1.9,
        r * 1.24,
        orange,
        alpha: 0.3 + 0.5 * k,
        turn: t * 1.2,
      );
      art.vfx.stamp(
        canvas,
        'ring',
        c,
        r * 2,
        r * 1.3,
        orange,
        alpha: 0.6 + 0.4 * k,
      );
    }
    for (final e in engine.enemies) {
      if (!e.hostile) continue;
      final feet = Offset(e.x * T, e.y * T);
      final k = (1 - e.timer / e.dur).clamp(0.0, 1.0);
      const danger = Color(0xFFFF4A52);
      if (e.state == EnemyState.windup &&
          (e.kind == EnemyKind.inkblot || e.kind == EnemyKind.sentinel)) {
        final reach = T * (e.kind == EnemyKind.sentinel ? 1.9 : 1.5);
        final dir = Offset(e.aimX, e.aimY * 0.7);
        _lane(
          canvas,
          feet,
          feet + dir * reach,
          T * ((e.kind == EnemyKind.sentinel ? 0.5 : 0.28) + 0.1 * k),
          k,
        );
      } else if (e.state == EnemyState.windup && e.boss) {
        if (map.realm == World.canada &&
            math.pow(e.x - engine.player.x, 2) +
                    math.pow(e.y - engine.player.y, 2) >
                4.0) {
          // Bull-rush lane telegraph.
          final reach = T * 4.6;
          final dir = Offset(e.aimX, e.aimY * 0.75);
          _lane(canvas, feet, feet + dir * reach, T * (0.7 + 0.2 * k), k);
        } else {
          final r = T * 2.4;
          final vfx = art.vfx;
          vfx.stamp(
            canvas,
            'glow',
            feet,
            r * 2 * k,
            r * 1.3 * k,
            danger,
            alpha: 0.5 * k,
          );
          vfx.stamp(
            canvas,
            'rune',
            feet,
            r * 1.9,
            r * 1.3 * 0.95,
            danger,
            alpha: 0.25 + 0.5 * k,
            turn: t * 0.6,
          );
          vfx.stamp(
            canvas,
            'ring',
            feet,
            r * 2,
            r * 1.3,
            danger,
            alpha: 0.6 + 0.4 * k,
          );
          vfx.stamp(
            canvas,
            'ring',
            feet,
            r * 2 * k,
            r * 1.3 * k,
            const Color(0xFFFFB0A0),
            alpha: 0.8,
          );
        }
      } else if (e.state == EnemyState.charge) {
        final c = feet - Offset(0, T * (e.boss ? 1.7 : 1.0));
        final r = T * (0.18 + 0.4 * k) * (e.boss ? 1.8 : 1.0);
        final color = e.boss
            ? const Color(0xFFFF9A6B)
            : const Color(0xFFB7A6FF);
        _drawBloomPicture(canvas, c, r * 2.2, color, 0.55);
        canvas.drawCircle(
          c,
          r * 0.55,
          Paint()
            ..blendMode = BlendMode.plus
            ..color = Colors.white.withValues(alpha: 0.85),
        );
      }
    }
  }

  /// A strip of danger on the floor from [a] to [b]: a soft glowing lane
  /// with bright edges, filling as the attack winds up.
  void _lane(Canvas canvas, Offset a, Offset b, double width, double k) {
    const danger = Color(0xFFFF4A52);
    final vfx = art.vfx;
    final d = b - a;
    final len = d.distance;
    if (len < 1) return;
    final n = Offset(-d.dy, d.dx) / len * (width / 2);
    final steps = (len / (width * 0.6)).ceil().clamp(2, 12);
    for (var i = 0; i <= steps; i++) {
      final p = Offset.lerp(a, b, i / steps)!;
      vfx.stamp(
        canvas,
        'glow',
        p,
        width * 1.7,
        width * 1.7,
        danger,
        alpha: (0.18 + 0.34 * k) * (1 - 0.45 * i / steps),
      );
    }
    final alpha = 0.35 + 0.5 * k;
    vfx.beam(canvas, a + n, b + n, width * 0.22, danger, alpha: alpha);
    vfx.beam(canvas, a - n, b - n, width * 0.22, danger, alpha: alpha);
  }

  /// A coloured ring on the floor under every elite.
  void _auras(Canvas canvas) {
    final T = tile;
    for (final e in engine.enemies) {
      if (!e.elite || !e.alive || e.state == EnemyState.spawning) continue;
      final c = Offset(e.x * T, e.y * T);
      final color = _affixColor(e.affix);
      art.vfx.stamp(canvas, 'glow', c, T * 1.5, T * 0.8, color, alpha: 0.45);
      art.vfx.stamp(
        canvas,
        'ring',
        c,
        T * 1.15,
        T * 0.6,
        color,
        alpha: 0.85,
        turn: t * (e.affix == Affix.swift ? 2.4 : 0.8),
      );
    }
  }

  /// Flames licking at every enemy that has been set alight.
  void _burning(Canvas canvas) {
    final T = tile;
    final vfx = art.vfx;
    for (final e in engine.enemies) {
      if (e.burn <= 0 || !e.alive) continue;
      final k = _enemyScale(e);
      final foot = Offset(e.x * T, e.y * T - T * 0.2 * k);
      final fade = (e.burn / 0.6).clamp(0.0, 1.0);
      vfx.stamp(
        canvas,
        'glow',
        foot - Offset(0, T * 0.5 * k),
        T * 1.5 * k,
        T * 1.5 * k,
        const Color(0xFFFF7A2B),
        alpha: 0.55 * fade,
      );
      canvas.save();
      canvas.translate(foot.dx - T * 0.2 * k, foot.dy);
      vfx.flame(canvas, Offset.zero, T * 0.95 * k * fade, t + e.x);
      canvas.restore();
      canvas.save();
      canvas.translate(foot.dx + T * 0.18 * k, foot.dy - T * 0.25 * k);
      vfx.flame(canvas, Offset.zero, T * 0.7 * k * fade, t * 1.1 + e.y);
      canvas.restore();
    }
  }

  /// The wardstones circling the hero, each trailing a streak of light.
  void _orbs(Canvas canvas) {
    final stones = engine.orbs;
    if (stones.isEmpty || engine.dead) return;
    final T = tile;
    final vfx = art.vfx;
    const color = Color(0xFF7FF0F0);
    for (var i = 0; i < stones.length; i++) {
      final base = engine.orbitAngle + i * 2 * math.pi / stones.length;
      Offset at(double ang) => Offset(
        (engine.player.x + math.cos(ang) * DungeonEngine.orbitRadius) * T,
        (engine.player.y -
                0.5 +
                math.sin(ang) * DungeonEngine.orbitRadius * 0.7) *
            T,
      );
      var prev = at(base);
      for (var k = 1; k <= 5; k++) {
        final next = at(base - k * 0.16);
        vfx.beam(
          canvas,
          next,
          prev,
          T * 0.2 * (1 - k / 6),
          color,
          alpha: 0.7 * (1 - k / 6),
        );
        prev = next;
      }
      final c = at(base);
      vfx.stamp(canvas, 'glow', c, T * 1.0, T * 1.0, color, alpha: 0.8);
      vfx.stamp(
        canvas,
        'rune',
        c,
        T * 0.46,
        T * 0.46,
        const Color(0xFFFFFFFF),
        alpha: 0.9,
        turn: t * 3 + i,
      );
    }
  }

  void _projectiles(Canvas canvas) {
    final T = tile;
    final vfx = art.vfx;
    for (final q in engine.projectiles) {
      final c = Offset(q.x * T, (q.y - 0.4) * T);
      final back = Offset(-q.vx, -q.vy);
      final dir = back.distance > 0.01 ? back / back.distance : Offset.zero;
      void glow(double size, Color color, [double alpha = 1]) =>
          vfx.stamp(canvas, 'glow', c, size * T, size * T, color, alpha: alpha);
      switch (q.style) {
        case ProjectileStyle.orb:
          vfx.beam(canvas, c + dir * T * 1.0, c, T * 0.5, q.color);
          glow(1.5, q.color, 0.85);
          vfx.stamp(
            canvas,
            'ring',
            c,
            T * 0.5,
            T * 0.5,
            q.color,
            turn: q.age * 9,
          );
          glow(0.5, Colors.white);
        case ProjectileStyle.bolt:
          final len = q.piercing ? 1.7 : 1.15;
          vfx.beam(
            canvas,
            c + dir * T * len,
            c - dir * T * 0.25,
            T * (q.piercing ? 0.6 : 0.42),
            q.color,
          );
          glow(q.piercing ? 1.2 : 0.85, q.color, 0.8);
          glow(0.34, Colors.white);
        case ProjectileStyle.dagger:
          vfx.beam(canvas, c + dir * T * 0.7, c, T * 0.3, q.color, alpha: 0.8);
          glow(0.8, q.color, 0.5);
          // The spinning blade itself.
          canvas.save();
          canvas.translate(c.dx, c.dy);
          canvas.rotate(q.angle + q.age * 18);
          final blade = Path()
            ..moveTo(T * 0.24, 0)
            ..quadraticBezierTo(0, T * 0.1, -T * 0.2, 0)
            ..quadraticBezierTo(0, -T * 0.06, T * 0.24, 0)
            ..close();
          canvas.drawPath(blade, Paint()..color = const Color(0xFFD8DEE8));
          canvas.drawPath(
            blade,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2
              ..color = q.color,
          );
          canvas.restore();
      }
    }
  }

  double _ease(double x) => 1 - math.pow(1 - x, 3).toDouble();

  void _fx(Canvas canvas) {
    final T = tile;
    final vfx = art.vfx;
    for (final f in engine.fx) {
      final body = Offset(f.x * T, (f.y - 0.5) * T);
      final ground = Offset(f.x * T, f.y * T);
      final a = 1 - f.t;
      final facing = Offset(math.cos(f.angle), math.sin(f.angle) * 0.7);
      switch (f.kind) {
        case FxKind.slash:
          final dir = f.flip ? -1.0 : 1.0;
          final s0 = f.angle - f.spread * dir;
          final s1 = f.angle + f.spread * dir;
          final head = s0 + (s1 - s0) * _ease(math.min(1, f.t * 2.2));
          final tail = s0 + (s1 - s0) * _ease(math.max(0, (f.t - 0.2) * 1.5));
          final R = f.size * T * (0.82 + 0.22 * f.t);
          vfx.arc(
            canvas,
            body + facing * T * 0.15,
            R,
            R * 0.42,
            tail,
            head,
            f.color,
            alpha: a,
          );
        case FxKind.crossSlash:
          final R = f.size * T * (0.8 + 0.25 * _ease(f.t));
          final center = body + facing * T * 0.22;
          vfx.arc(
            canvas,
            center,
            R,
            R * 0.45,
            f.angle - 1.2,
            f.angle + 0.35,
            f.color,
            alpha: a,
          );
          vfx.arc(
            canvas,
            center,
            R,
            R * 0.45,
            f.angle + 1.2,
            f.angle - 0.35,
            f.color,
            alpha: a,
          );
        case FxKind.thrust:
          final len = f.size * T * _ease(math.min(1, f.t * 3));
          final d = Offset(math.cos(f.angle), math.sin(f.angle) * 0.75);
          final to = body + d * len;
          vfx.beam(
            canvas,
            body + d * T * 0.2,
            to,
            T * 0.6 * a,
            f.color,
            alpha: a,
          );
          vfx.stamp(
            canvas,
            'glow',
            to,
            T * 0.9 * a,
            T * 0.9 * a,
            f.color,
            alpha: a,
          );
        case FxKind.bash:
          final r = f.size * T * (0.5 + 0.6 * _ease(f.t));
          final center = body + facing * T * 0.3;
          vfx.arc(
            canvas,
            center,
            r,
            r * 0.3,
            f.angle - f.spread,
            f.angle + f.spread,
            f.color,
            alpha: a,
            squash: 0.82,
          );
          vfx.stamp(
            canvas,
            'smoke',
            ground + facing * r * 0.7,
            r * 1.3,
            r * 0.8,
            const Color(0xFFB7A48C),
            alpha: 0.4 * a,
            blend: BlendMode.srcOver,
          );
        case FxKind.arcanePulse:
          final r = f.size * T * (0.35 + 0.65 * _ease(f.t));
          vfx.stamp(
            canvas,
            'rune',
            ground,
            r * 1.9,
            r * 1.2,
            f.color,
            alpha: a,
            turn: f.t * 1.8,
          );
          vfx.stamp(
            canvas,
            'ring',
            ground,
            r * 2.2,
            r * 1.4,
            f.color,
            alpha: a,
          );
        case FxKind.nova:
          final r = f.size * T * _ease(f.t);
          vfx.stamp(
            canvas,
            'glow',
            ground,
            r * 3.2,
            r * 2.1,
            f.color,
            alpha: 0.7 * a,
          );
          vfx.stamp(
            canvas,
            'rune',
            ground,
            r * 1.7,
            r * 1.1,
            f.color,
            alpha: a,
            turn: -f.t * 1.2,
          );
          vfx.stamp(
            canvas,
            'ring',
            ground,
            r * 2.25,
            r * 1.46,
            Color.lerp(f.color, Colors.white, 0.6)!,
            alpha: a,
          );
          vfx.stamp(
            canvas,
            'ring',
            body,
            r * 1.7,
            r * 1.3,
            f.color,
            alpha: 0.7 * a,
            turn: f.t * 2,
          );
        case FxKind.ring:
          final r = f.size * T * (0.4 + 0.9 * f.t);
          vfx.stamp(
            canvas,
            'ring',
            ground,
            r * 2.1,
            r * 1.3,
            f.color,
            alpha: 0.8 * a,
          );
        case FxKind.slam:
          final r = f.size * T * _ease(f.t);
          vfx.stamp(
            canvas,
            'glow',
            ground,
            r * 2.4,
            r * 1.6,
            f.color,
            alpha: 0.7 * a,
          );
          vfx.stamp(
            canvas,
            'ring',
            ground,
            r * 2.25,
            r * 1.46,
            f.color,
            alpha: a,
          );
          vfx.stamp(
            canvas,
            'smoke',
            ground,
            r * 2.3,
            r * 1.5,
            const Color(0xFF8C7A68),
            alpha: 0.55 * a,
            turn: f.t * 0.6,
            blend: BlendMode.srcOver,
          );
        case FxKind.lightning:
          final from = Offset(f.x * T, f.y * T);
          final to = Offset(f.toX * T, f.toY * T);
          final d = to - from;
          if (d.distance < 1) break;
          final n = Offset(-d.dy, d.dx) / d.distance;
          final rnd = math.Random((f.x * 977 + f.toX * 131).round() ^ 0x1b);
          // A jagged line that re-rolls a few times as it fades.
          final jitter = math.Random(rnd.nextInt(99999) + (f.t * 7).floor());
          final pts = <Offset>[from];
          const seg = 7;
          for (var i = 1; i < seg; i++) {
            final k = i / seg;
            pts.add(
              Offset.lerp(from, to, k)! +
                  n * (jitter.nextDouble() - 0.5) * T * 0.55,
            );
          }
          pts.add(to);
          final bolt = Path()..moveTo(pts.first.dx, pts.first.dy);
          for (final q in pts.skip(1)) {
            bolt.lineTo(q.dx, q.dy);
          }
          for (final (width, color, alpha) in [
            (0.34, f.color, 0.25),
            (0.13, f.color, 0.7),
            (0.045, const Color(0xFFFFFFFF), 1.0),
          ]) {
            canvas.drawPath(
              bolt,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = T * width
                ..strokeJoin = StrokeJoin.round
                ..strokeCap = StrokeCap.round
                ..blendMode = BlendMode.plus
                ..color = color.withValues(alpha: alpha * a),
            );
          }
          vfx.stamp(canvas, 'glow', to, T * 1.2, T * 1.2, f.color, alpha: a);
          vfx.stamp(canvas, 'glow', from, T * 0.9, T * 0.9, f.color, alpha: a);
        case FxKind.ghost:
          final sheet = SpriteBank.get(SpriteBank.heroId(f.ghostClass));
          if (sheet != null) {
            // An afterimage of the roll, washed in the class colour.
            sheet.draw(
              canvas,
              'dash',
              sheet.shotFrame('dash', f.size),
              f.angle,
              ground,
              T,
              opacity: 0.5 * a,
              flash: f.color,
              flashAmount: 0.85,
              look: const SpriteLook(outline: Color(0x00000000)),
            );
            continue;
          }
          DungeonModels.drawHero(
            canvas,
            hero: Hero()
              ..heroClass = f.ghostClass
              ..x = f.x
              ..y = f.y
              ..facingLeft = f.flip
              ..dashT = 1,
            feet: ground,
            T: T,
            time: t,
            motion: false,
            dead: false,
            deadT: 0,
            opacity: 0.36 * a,
            tint: f.color,
            silhouette: true,
          );
      }
    }
  }

  /// Blood and soot on the floor, under everything that stands on it.
  void _decals(Canvas canvas) {
    final T = tile;
    final vfx = art.vfx;
    for (final d in engine.decals) {
      final fade = ((Decal.life - d.age) / 6).clamp(0.0, 1.0);
      final at = Offset(d.x * T, d.y * T);
      if (d.scorch) {
        vfx.stamp(
          canvas,
          'scorch',
          at,
          d.size * T,
          d.size * T * 0.75,
          const Color(0xFF0A0604),
          alpha: 0.7 * fade,
          turn: d.variant * 1.7,
          blend: BlendMode.srcOver,
        );
        continue;
      }
      final img = vfx.images['blood'];
      if (img == null) continue;
      final cell = img.height.toDouble();
      vfx.stamp(
        canvas,
        'blood',
        at,
        d.size * T,
        d.size * T * 0.75,
        const Color(0xFF45040A),
        alpha: 0.85 * fade,
        turn: d.x * 7 + d.y * 3,
        blend: BlendMode.srcOver,
        source: Rect.fromLTWH(cell * d.variant, 0, cell, cell),
      );
    }
  }

  /// A chamber's gate: iron spikes that rise out of the floor, lit from
  /// below by a little of the realm's colour so they read as sealed.
  void _gate(Canvas canvas, Cell c) {
    final T = tile;
    final g = _ease(engine.gate.clamp(0.0, 1.0));
    final centre = Offset((c.x + 0.5) * T, (c.y + 0.55) * T);
    _drawBloomPicture(canvas, centre, T * 0.7, _realmColor, 0.34 * g);
    final spikes = art.props['spikes'];
    if (spikes == null) {
      final bar = Paint()
        ..color = const Color(0xFF55505C)
        ..strokeWidth = T * 0.08;
      for (var i = 0; i < 3; i++) {
        final x = centre.dx + T * 0.3 * (i - 1);
        canvas.drawLine(
          Offset(x, centre.dy),
          Offset(x, centre.dy - T * 0.8 * g),
          bar,
        );
      }
      return;
    }
    final k = spikes.metersPerPx * T / metersPerTile;
    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    canvas.scale(k, k * g);
    canvas.drawImage(
      spikes.image,
      -spikes.pivot,
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
  }

  void _pickup(Canvas canvas, Pickup c) {
    final T = tile;
    final phase = c.x * 0.7 + c.y * 1.3;
    final bob = engine.motion ? math.sin(t * 2.5 + phase) * 0.06 : 0.0;
    final lift = c.fixed
        ? 0.0
        : (c.age < 0.4 ? math.sin(c.age / 0.4 * math.pi) * 0.25 : 0.0);
    final center = Offset(c.x * T, (c.y - 0.15 + bob - lift) * T);
    _shadow(canvas, Offset(c.x * T, (c.y + 0.15) * T), 0.4, 0.4);
    if (c.kind == PickupKind.heart) {
      final s = T * 0.2;
      _drawBloomPicture(canvas, center, T * 0.45, const Color(0xFFFF4A6A), 0.4);
      canvas.drawPath(
        _heart(center, s),
        Paint()..color = const Color(0xFFFF4A6A),
      );
      return;
    }
    final spin = engine.motion ? math.cos(t * 2.6 + phase) : 1.0;
    final w = T * 0.34 * spin.abs() + T * 0.04;
    final rect = Rect.fromCenter(center: center, width: w, height: T * 0.34);
    _drawBloomPicture(canvas, center, T * 0.4, const Color(0xFFFFD55A), 0.3);
    canvas.drawOval(rect, Paint()..color = const Color(0xFF8A5A10));
    canvas.drawOval(
      rect.deflate(T * 0.025),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF1B0), Color(0xFFF2B636), Color(0xFFB57A14)],
        ).createShader(rect),
    );
    if (spin.abs() > 0.5) {
      canvas.drawOval(
        rect.deflate(T * 0.08),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = T * 0.015
          ..color = const Color(0xFF9A6A14).withValues(alpha: 0.7),
      );
    }
  }

  Path _heart(Offset c, double s) {
    return Path()
      ..moveTo(c.dx, c.dy + s)
      ..cubicTo(
        c.dx - s * 2,
        c.dy - s * 0.2,
        c.dx - s * 0.9,
        c.dy - s * 1.6,
        c.dx,
        c.dy - s * 0.5,
      )
      ..cubicTo(
        c.dx + s * 0.9,
        c.dy - s * 1.6,
        c.dx + s * 2,
        c.dy - s * 0.2,
        c.dx,
        c.dy + s,
      )
      ..close();
  }

  void _torch(Canvas canvas, Cell c) {
    final T = tile;
    final base = Offset((c.x + 0.5) * T, (c.y + 0.78) * T);
    final bracket = Paint()..color = const Color(0xFF1E1A22);
    canvas.drawRect(
      Rect.fromCenter(center: base, width: T * 0.1, height: T * 0.22),
      bracket,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: base - Offset(0, T * 0.12),
        width: T * 0.2,
        height: T * 0.07,
      ),
      Paint()..color = const Color(0xFF4A3B2A),
    );
    _flame(canvas, base - Offset(0, T * 0.15), 0.55, c.x * 1.3 + c.y);
  }

  void _flame(Canvas canvas, Offset bottom, double scale, double phase) {
    final T = tile;
    final pulse = engine.motion
        ? 0.9 +
              0.07 * math.sin(t * 11 + phase) +
              0.05 * math.sin(t * 6.3 + phase * 2)
        : 1.0;
    final heart = bottom - Offset(0, T * 0.3 * scale);
    _drawBloomPicture(
      canvas,
      heart,
      T * 0.75 * scale * pulse,
      const Color(0xFFFF8A2B),
      0.42,
    );
    // Each flame starts the loop at its own frame.
    art.vfx.flame(
      canvas,
      bottom + Offset(0, T * 0.04),
      T * 0.92 * scale * pulse,
      (engine.motion ? t : 0) + phase * 0.37,
    );
    art.vfx.stamp(
      canvas,
      'glow',
      heart,
      T * 0.7 * scale,
      T * 0.8 * scale,
      const Color(0xFFFF9A3C),
      alpha: 0.35 * pulse,
    );
  }

  void _prop(Canvas canvas, Prop prop) {
    switch (prop.kind) {
      case PropKind.portal:
        _portal(canvas, prop, sealed: _sealed(prop));
      case PropKind.sage:
        _sage(canvas, prop);
      case PropKind.chest:
        _chest(canvas, prop);
      case PropKind.crystal:
        _crystal(canvas, prop);
      case PropKind.brazier:
        _brazier(canvas, prop);
      case PropKind.pillar:
        _pillar(canvas, prop);
    }
  }

  /// Draws a rendered prop with its base on [feet]. False if it has not
  /// loaded, so the caller can draw its stand-in.
  bool _propArt(
    Canvas canvas,
    String name,
    Offset feet, {
    double scale = 1,
    bool flip = false,
  }) {
    final art = this.art.props[name];
    if (art == null) return false;
    final k = art.metersPerPx * tile / metersPerTile * scale;
    canvas.save();
    canvas.translate(feet.dx, feet.dy);
    canvas.scale(flip ? -k : k, k);
    canvas.drawImage(
      art.image,
      -art.pivot,
      Paint()..filterQuality = FilterQuality.medium,
    );
    canvas.restore();
    return true;
  }

  /// Barrels, crates, rubble and candles along the top walls of each room,
  /// placed the same way every time a level is drawn.
  List<_Decor> _decor() {
    final cached = _decorCache[map.id];
    if (cached != null) return cached;
    final r = math.Random(map.id.hashCode ^ 0x5eed);
    final taken = <Cell>{
      for (final p in map.props)
        for (var dy = -1; dy <= 2; dy++)
          for (var dx = -2; dx <= 2; dx++) Cell(p.at.x + dx, p.at.y + dy),
    };
    final out = <_Decor>[];
    const kinds = [
      'wine_barrel',
      'crate',
      'rock_a',
      'rock_b',
      'rock_c',
      'candles',
    ];
    for (var y = 1; y < map.height; y++) {
      for (var x = 1; x < map.width - 1; x++) {
        final c = Cell(x, y);
        if (!map.isFloor(c) || map.isFloor(Cell(x, y - 1))) continue;
        // Keep doorways clear: the wall must run on both sides.
        if (map.isFloor(Cell(x - 1, y - 1)) ||
            map.isFloor(Cell(x + 1, y - 1))) {
          continue;
        }
        if (!map.isFloor(Cell(x, y + 1)) || taken.contains(c)) continue;
        if (r.nextDouble() > 0.2) continue;
        final name = kinds[r.nextInt(kinds.length)];
        out.add(
          _Decor(
            name,
            Offset(x + 0.25 + r.nextDouble() * 0.5, y + 0.3),
            r.nextBool(),
          ),
        );
        taken.add(Cell(x + 1, y));
      }
    }
    return _decorCache[map.id] = out;
  }

  void _pillar(Canvas canvas, Prop prop) {
    final T = tile;
    final x = prop.at.x * T;
    final y = prop.at.y * T;
    _shadow(canvas, Offset(x + T / 2, y + T * 0.92), 1.1, 0.6);
    if (_propArt(canvas, 'pillar', Offset(x + T / 2, y + T * 0.85))) return;
    final shaft = Rect.fromLTRB(
      x + T * 0.24,
      y - T * 0.75,
      x + T * 0.76,
      y + T * 0.8,
    );
    canvas.drawRect(
      shaft,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF6A6175), Color(0xFF4A4352), Color(0xFF2A2530)],
          stops: [0, 0.45, 1],
        ).createShader(shaft),
    );
    final flute = Paint()
      ..color = Colors.black.withValues(alpha: 0.22)
      ..strokeWidth = math.max(1, T * 0.02);
    for (var i = 1; i < 4; i++) {
      final fx = shaft.left + shaft.width * i / 4;
      canvas.drawLine(
        Offset(fx, shaft.top + T * 0.1),
        Offset(fx, shaft.bottom - T * 0.05),
        flute,
      );
    }
    final cap = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF7A7085), Color(0xFF332D3A)],
      ).createShader(Rect.fromLTWH(x, y, T, T));
    canvas.drawRect(
      Rect.fromLTRB(x + T * 0.14, y - T * 0.9, x + T * 0.86, y - T * 0.72),
      cap,
    );
    canvas.drawRect(
      Rect.fromLTRB(x + T * 0.14, y + T * 0.76, x + T * 0.86, y + T * 0.96),
      cap,
    );
  }

  void _brazier(Canvas canvas, Prop prop) {
    final T = tile;
    final cx = (prop.at.x + 0.5) * T;
    final y = prop.at.y * T;
    _shadow(canvas, Offset(cx, y + T * 0.9), 0.8);
    if (_propArt(canvas, 'brazier', Offset(cx, y + T * 0.9))) {
      _flame(canvas, Offset(cx, y + T * 0.4), 0.9, prop.at.x + prop.at.y * 2.0);
      return;
    }
    final iron = Paint()
      ..color = const Color(0xFF241F28)
      ..strokeWidth = T * 0.05
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(cx - T * 0.2, y + T * 0.88),
      Offset(cx - T * 0.08, y + T * 0.5),
      iron,
    );
    canvas.drawLine(
      Offset(cx + T * 0.2, y + T * 0.88),
      Offset(cx + T * 0.08, y + T * 0.5),
      iron,
    );
    canvas.drawLine(Offset(cx, y + T * 0.9), Offset(cx, y + T * 0.5), iron);
    final bowl = Path()
      ..moveTo(cx - T * 0.3, y + T * 0.38)
      ..quadraticBezierTo(cx, y + T * 0.72, cx + T * 0.3, y + T * 0.38)
      ..close();
    canvas.drawPath(
      bowl,
      Paint()
        ..shader =
            const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF5A4A3E), Color(0xFF2A221E)],
            ).createShader(
              Rect.fromLTWH(cx - T * 0.3, y + T * 0.38, T * 0.6, T * 0.34),
            ),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, y + T * 0.38),
        width: T * 0.6,
        height: T * 0.12,
      ),
      Paint()..color = const Color(0xFFFF7A2E),
    );
    _flame(canvas, Offset(cx, y + T * 0.4), 0.9, prop.at.x + prop.at.y * 2.0);
  }

  void _portal(Canvas canvas, Prop prop, {bool sealed = false}) {
    final T = tile;
    final world = prop.world!;
    final color = sealed ? const Color(0xFF6B6577) : palette.world(world);
    final cx = (prop.at.x + 0.5) * T;
    final cy = (prop.at.y + 0.05) * T;
    final R = T * 0.78;
    final center = Offset(cx, cy);

    // The plinth it stands on.
    final plinth = Rect.fromCenter(
      center: Offset(cx, (prop.at.y + 0.82) * T),
      width: T * 1.3,
      height: T * 0.34,
    );
    _shadow(canvas, plinth.center + Offset(0, T * 0.05), 1.7, 0.6);
    canvas.drawRRect(
      RRect.fromRectAndRadius(plinth, Radius.circular(T * 0.05)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5E5568), Color(0xFF2B2631)],
        ).createShader(plinth),
    );
    // The vortex, with the project's picture swirling inside it.
    final inner = Rect.fromCircle(center: center, radius: R - T * 0.08);
    canvas.save();
    canvas.clipPath(Path()..addOval(inner));
    canvas.drawRect(
      inner,
      Paint()..color = Color.lerp(color, Colors.black, 0.75)!,
    );
    final img = art.portals[world];
    if (img != null) {
      final scale =
          math.max(inner.width / img.width, inner.height / img.height) * 1.15;
      final w = img.width * scale;
      final h = img.height * scale;
      canvas.save();
      canvas.translate(center.dx, center.dy);
      if (engine.motion) canvas.rotate(math.sin(t * 0.4) * 0.05);
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromCenter(center: Offset.zero, width: w, height: h),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Colors.white.withValues(
            alpha: sealed
                ? 0.25
                : (engine.cleared.contains(world) ? 0.85 : 0.6),
          ),
      );
      canvas.restore();
    }
    canvas.drawCircle(
      center,
      inner.width / 2,
      Paint()
        ..shader = SweepGradient(
          colors: [
            color.withValues(alpha: 0),
            color.withValues(alpha: 0.55),
            Colors.white.withValues(alpha: 0.25),
            color.withValues(alpha: 0),
            color.withValues(alpha: 0.45),
            color.withValues(alpha: 0),
          ],
          transform: GradientRotation(t * 1.6),
        ).createShader(inner),
    );
    canvas.drawCircle(
      center,
      inner.width / 2,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.35),
            color.withValues(alpha: 0.15),
            Colors.black.withValues(alpha: 0.55),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(inner),
    );
    canvas.restore();

    // The stone ring, its highlight and its runes.
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(1, 1.07);
    final ringDrawn = _propArt(canvas, 'arch', Offset.zero, scale: 0.8);
    canvas.restore();
    if (!ringDrawn) {
      canvas.drawCircle(
        center,
        R,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = T * 0.17
          ..shader = const SweepGradient(
            colors: [Color(0xFF6E6578), Color(0xFF2E2935), Color(0xFF6E6578)],
            transform: GradientRotation(-math.pi / 4),
          ).createShader(Rect.fromCircle(center: center, radius: R)),
      );
    }
    final pulse = 0.6 + 0.4 * math.sin(t * 2.4 + prop.at.x);
    final rune = Paint()
      ..color = color.withValues(alpha: 0.85 * pulse)
      ..strokeWidth = T * 0.03
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 10; i++) {
      final a = i / 10 * math.pi * 2 - math.pi / 2;
      final o = center + Offset(math.cos(a), math.sin(a)) * R;
      final tangent = Offset(-math.sin(a), math.cos(a)) * T * 0.04;
      canvas.drawLine(o - tangent, o + tangent, rune);
    }
    // Keystone with the world number.
    final key = center - Offset(0, R);
    canvas.drawPath(
      Path()
        ..moveTo(key.dx, key.dy - T * 0.16)
        ..lineTo(key.dx + T * 0.13, key.dy)
        ..lineTo(key.dx, key.dy + T * 0.16)
        ..lineTo(key.dx - T * 0.13, key.dy)
        ..close(),
      Paint()..color = color,
    );
    if (!sealed && engine.cleared.contains(world)) {
      final star = Paint()..color = const Color(0xFFFFD55A);
      canvas.drawCircle(key, T * 0.06, star);
    }
    if (sealed) {
      // A dark seal with a padlock over the vortex.
      canvas.drawCircle(
        center,
        R - T * 0.08,
        Paint()..color = Colors.black.withValues(alpha: 0.38),
      );
      final lock = Rect.fromCenter(
        center: center + Offset(0, T * 0.06),
        width: T * 0.34,
        height: T * 0.28,
      );
      canvas.drawArc(
        Rect.fromCenter(
          center: lock.topCenter,
          width: T * 0.22,
          height: T * 0.3,
        ),
        math.pi,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = T * 0.045
          ..color = const Color(0xFFB9AFC6),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(lock, Radius.circular(T * 0.04)),
        Paint()..color = const Color(0xFF8E849E),
      );
      canvas.drawCircle(
        lock.center,
        T * 0.03,
        Paint()..color = const Color(0xFF2B2631),
      );
    }
  }

  void _sage(Canvas canvas, Prop prop) {
    final T = tile;
    final feet = Offset((prop.at.x + 0.5) * T, (prop.at.y + 0.9) * T);
    _shadow(canvas, feet, 0.9);
    final sheet = SpriteBank.get('archivist');
    if (sheet != null) {
      final p = engine.player;
      final dx = p.x - (prop.at.x + 0.5);
      final dy = p.y - (prop.at.y + 0.9);
      final near = dx * dx + dy * dy < 9;
      // Turns to whoever comes near and talks with his hands.
      final anim = near ? 'talk' : 'idle';
      sheet.draw(
        canvas,
        anim,
        sheet.loopFrame(anim, t),
        near ? math.atan2(dy, dx) : math.pi / 2,
        feet,
        T,
        rims: _rims(feet),
        look: SpriteLook(ambient: _ambient),
      );
      return;
    }
    DungeonModels.drawSage(
      canvas,
      feet: feet,
      T: T,
      time: t,
      motion: engine.motion,
      faceLeft: engine.player.x < prop.at.x + 0.5,
    );
  }

  void _chest(Canvas canvas, Prop prop) {
    final T = tile;
    final x = prop.at.x * T;
    final y = prop.at.y * T;
    _shadow(canvas, Offset(x + T / 2, y + T * 0.9), 1.0, 0.6);
    if (_propArt(
      canvas,
      engine.chestOpen ? 'chest_open' : 'chest',
      Offset(x + T / 2, y + T * 0.82),
    )) {
      return;
    }
    final body = Rect.fromLTRB(
      x + T * 0.1,
      y + T * 0.42,
      x + T * 0.9,
      y + T * 0.88,
    );
    final wood = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF8A5530), Color(0xFF4A2A16)],
      ).createShader(body);
    final gold = Paint()..color = const Color(0xFFD8A845);
    final open = engine.chestOpen;
    if (open) {
      // Light spilling out of the open chest.
      final glow = Rect.fromCenter(
        center: Offset(x + T / 2, y + T * 0.3),
        width: T * 1.6,
        height: T * 1.4,
      );
      canvas.drawOval(
        glow,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFFFD55A).withValues(alpha: 0.55),
              const Color(0x00FFD55A),
            ],
          ).createShader(glow),
      );
      final lid = Path()
        ..moveTo(x + T * 0.1, y + T * 0.42)
        ..lineTo(x + T * 0.9, y + T * 0.42)
        ..lineTo(x + T * 0.84, y + T * 0.08)
        ..lineTo(x + T * 0.16, y + T * 0.08)
        ..close();
      canvas.drawPath(lid, Paint()..color = const Color(0xFF3A2010));
      canvas.drawRect(
        Rect.fromLTRB(x + T * 0.14, y + T * 0.36, x + T * 0.86, y + T * 0.46),
        Paint()..color = const Color(0xFFFFE08A),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(body, Radius.circular(T * 0.04)),
      wood,
    );
    if (!open) {
      final lid = Rect.fromLTRB(
        x + T * 0.08,
        y + T * 0.26,
        x + T * 0.92,
        y + T * 0.5,
      );
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          lid,
          topLeft: Radius.circular(T * 0.18),
          topRight: Radius.circular(T * 0.18),
        ),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFA0683A), Color(0xFF5E361C)],
          ).createShader(lid),
      );
      canvas.drawRect(
        Rect.fromLTRB(x + T * 0.08, y + T * 0.46, x + T * 0.92, y + T * 0.51),
        gold,
      );
    }
    for (final fx in [0.24, 0.76]) {
      canvas.drawRect(
        Rect.fromLTRB(
          x + T * (fx - 0.04),
          y + T * (open ? 0.42 : 0.28),
          x + T * (fx + 0.04),
          y + T * 0.88,
        ),
        gold,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(x + T / 2, y + T * 0.56),
          width: T * 0.14,
          height: T * 0.16,
        ),
        Radius.circular(T * 0.02),
      ),
      gold,
    );
  }

  void _crystal(Canvas canvas, Prop prop) {
    final T = tile;
    final cx = (prop.at.x + 0.5) * T;
    final base = (prop.at.y + 0.85) * T;
    // Pedestal.
    _shadow(canvas, Offset(cx, base), 1.2, 0.6);
    final ped = Rect.fromLTRB(
      cx - T * 0.32,
      base - T * 0.36,
      cx + T * 0.32,
      base,
    );
    canvas.drawRect(
      ped,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF6A6175), Color(0xFF2A2530)],
        ).createShader(ped),
    );
    canvas.drawRect(
      Rect.fromLTRB(
        cx - T * 0.4,
        base - T * 0.42,
        cx + T * 0.4,
        base - T * 0.34,
      ),
      Paint()..color = const Color(0xFF7A7085),
    );

    final float = engine.motion ? math.sin(t * 1.8) * 0.08 : 0.0;
    final center = Offset(cx, base - T * (1.15 + float));
    final r = T * 0.36;
    final h = T * 0.62;
    final a0 = engine.motion ? t * 0.9 : 0.6;
    final glowRect = Rect.fromCircle(center: center, radius: T * 1.1);
    canvas.drawCircle(
      center,
      T * 1.1,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            palette.pink.withValues(alpha: 0.4),
            palette.cyan.withValues(alpha: 0.12),
            Colors.transparent,
          ],
          stops: const [0, 0.5, 1],
        ).createShader(glowRect),
    );

    final eq = [
      for (var k = 0; k < 4; k++)
        (
          a: a0 + k * math.pi / 2,
          p:
              center +
              Offset(
                math.cos(a0 + k * math.pi / 2) * r,
                math.sin(a0 + k * math.pi / 2) * r * 0.32,
              ),
        ),
    ];
    final top = center - Offset(0, h);
    final bottom = center + Offset(0, h * 0.85);
    final faces = <(double, Path, double)>[];
    for (var k = 0; k < 4; k++) {
      final a = eq[k];
      final b = eq[(k + 1) % 4];
      final mid = (a.a + b.a) / 2;
      final depth = math.sin(mid);
      final light = (math.cos(mid - 0.8) + 1) / 2;
      faces.add((
        depth,
        Path()
          ..moveTo(top.dx, top.dy)
          ..lineTo(a.p.dx, a.p.dy)
          ..lineTo(b.p.dx, b.p.dy)
          ..close(),
        light,
      ));
      faces.add((
        depth,
        Path()
          ..moveTo(bottom.dx, bottom.dy)
          ..lineTo(a.p.dx, a.p.dy)
          ..lineTo(b.p.dx, b.p.dy)
          ..close(),
        light * 0.6,
      ));
    }
    faces.sort((a, b) => a.$1.compareTo(b.$1));
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, T * 0.015)
      ..color = Colors.white.withValues(alpha: 0.45);
    for (final f in faces) {
      final c = Color.lerp(palette.pink, palette.cyan, f.$3)!;
      canvas.drawPath(
        f.$2,
        Paint()
          ..color = Color.lerp(
            c,
            Colors.white,
            f.$3 * 0.35,
          )!.withValues(alpha: 0.92),
      );
      canvas.drawPath(f.$2, edge);
    }
  }

  // Particles ------------------------------------------------------------------

  void _particles(Canvas canvas) {
    final T = tile;
    final paint = Paint();
    for (final p in engine.particles) {
      final o = Offset(p.x * T, p.y * T);
      final a = p.fade;
      switch (p.kind) {
        case ParticleKind.ember:
        case ParticleKind.swirl:
          art.vfx.stamp(
            canvas,
            'glow',
            o,
            p.size * T * 6,
            p.size * T * 6,
            p.color,
            alpha: a,
          );
          paint
            ..blendMode = BlendMode.plus
            ..style = PaintingStyle.fill
            ..color = Colors.white.withValues(alpha: a * 0.7);
          canvas.drawCircle(o, p.size * T * 0.45, paint);
        case ParticleKind.dust:
          // A soft puff that swells as it thins out.
          final grow = 1 + (1 - a) * 1.6;
          art.vfx.stamp(
            canvas,
            'smoke',
            o,
            p.size * T * 3.2 * grow,
            p.size * T * 2.2 * grow,
            p.color,
            alpha: a * 0.42,
            turn: p.x * 3,
            blend: BlendMode.srcOver,
          );
        case ParticleKind.mote:
          paint
            ..blendMode = BlendMode.plus
            ..style = PaintingStyle.fill
            ..color = p.color.withValues(alpha: 0.35 * math.sin(a * math.pi));
          canvas.drawCircle(o, p.size * T, paint);
        case ParticleKind.spark:
          paint
            ..blendMode = BlendMode.plus
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1, T * 0.025)
            ..strokeCap = StrokeCap.round
            ..color = p.color.withValues(alpha: a);
          canvas.drawLine(o, o - Offset(p.vx, p.vy) * T * 0.03, paint);
        case ParticleKind.ink:
          // Flung drops, drawn along their flight.
          paint
            ..blendMode = BlendMode.srcOver
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.2, p.size * T * 0.55)
            ..strokeCap = StrokeCap.round
            ..color = p.color.withValues(alpha: a * 0.9);
          canvas.drawLine(o, o - Offset(p.vx, p.vy) * T * 0.022, paint);
        case ParticleKind.sparkle:
          paint
            ..blendMode = BlendMode.plus
            ..style = PaintingStyle.fill
            ..color = p.color.withValues(alpha: a);
          final s = p.size * T * 1.6;
          canvas.drawPath(
            Path()
              ..moveTo(o.dx, o.dy - s)
              ..lineTo(o.dx + s * 0.28, o.dy - s * 0.28)
              ..lineTo(o.dx + s, o.dy)
              ..lineTo(o.dx + s * 0.28, o.dy + s * 0.28)
              ..lineTo(o.dx, o.dy + s)
              ..lineTo(o.dx - s * 0.28, o.dy + s * 0.28)
              ..lineTo(o.dx - s, o.dy)
              ..lineTo(o.dx - s * 0.28, o.dy - s * 0.28)
              ..close(),
            paint,
          );
      }
    }
  }

  // Light ------------------------------------------------------------------------

  /// Every light on screen: its centre on screen, its radius in tiles and
  /// its colour, or null for the plain white light around the hero.
  List<(Offset, double, Color?)> _lights(Size size, Offset origin) {
    final T = tile;
    final full = Offset.zero & size;
    final lights = <(Offset, double, Color?)>[];
    Offset screen(double x, double y) => Offset(x * T, y * T) + origin;
    double flick(double phase) => engine.motion
        ? 0.92 +
              0.06 * math.sin(t * 11 + phase) +
              0.04 * math.sin(t * 5.7 + phase * 3)
        : 1.0;

    final pp = engine.player;
    lights.add((screen(pp.x, pp.y - 0.5), map.isHub ? 5.6 : 7.2, null));
    final w = engine.wisp;
    lights.add((screen(w.dx, w.dy), 3.0 * flick(1), const Color(0xFFFFB45A)));
    for (final e in engine.enemies) {
      if (!e.alive || e.passive || e.dummy) continue;
      final c = switch (e.kind) {
        EnemyKind.boss => (
          3.4,
          e.hp <= e.maxHp / 2 ? const Color(0xFFFF5A3C) : _realmColor,
        ),
        EnemyKind.sentinel => (2.6, _realmColor),
        EnemyKind.wisp => (2.6, const Color(0xFFB7A6FF)),
        EnemyKind.inkblot => (2.2, _realmColor),
      };
      lights.add((
        screen(e.x, e.y - (e.kind == EnemyKind.wisp ? 1.0 : 0.6)),
        c.$1,
        c.$2,
      ));
    }
    for (final q in engine.projectiles) {
      lights.add((screen(q.x, q.y - 0.4), 1.7, q.color));
    }
    for (final f in engine.fx) {
      if (f.kind == FxKind.nova) {
        lights.add((screen(f.x, f.y - 0.4), 2 + f.size * (1 - f.t), f.color));
      } else if (f.kind == FxKind.slash ||
          f.kind == FxKind.thrust ||
          f.kind == FxKind.crossSlash) {
        lights.add((
          screen(
            f.x + math.cos(f.angle) * 0.8,
            f.y - 0.5 + math.sin(f.angle) * 0.5,
          ),
          2.2 * (1 - f.t),
          f.color,
        ));
      } else if (f.kind == FxKind.arcanePulse) {
        lights.add((screen(f.x, f.y - 0.4), 1.4 + f.size * (1 - f.t), f.color));
      } else if (f.kind == FxKind.slam) {
        lights.add((screen(f.x, f.y), 2.6 * (1 - f.t), f.color));
      }
    }
    if (engine.gate > 0 && engine.gateChamber >= 0) {
      for (final c in map.chambers[engine.gateChamber].gates) {
        lights.add((screen(c.x + 0.5, c.y + 0.4), 1.15 * engine.gate, null));
      }
    }
    for (final p in map.props) {
      switch (p.kind) {
        case PropKind.brazier:
          lights.add((
            screen(p.at.x + 0.5, p.at.y + 0.2),
            3.0 * flick(p.at.x.toDouble()),
            const Color(0xFFFF8A2B),
          ));
        case PropKind.portal:
          if (!_sealed(p)) {
            lights.add((
              screen(p.at.x + 0.5, p.at.y + 0.1),
              2.8,
              palette.world(p.world!),
            ));
          }
        case PropKind.crystal:
          lights.add((screen(p.at.x + 0.5, p.at.y - 0.3), 3.2, palette.pink));
        case PropKind.sage:
          lights.add((
            screen(p.at.x + 0.5, p.at.y - 0.4),
            1.6,
            const Color(0xFFBFE3FF),
          ));
        case PropKind.chest:
          if (engine.chestOpen) {
            lights.add((
              screen(p.at.x + 0.5, p.at.y + 0.3),
              1.8,
              const Color(0xFFFFD55A),
            ));
          }
        case PropKind.pillar:
          break;
      }
    }
    for (final c in map.torches) {
      lights.add((
        screen(c.x + 0.5, c.y + 0.6),
        2.2 * flick(c.y.toDouble()),
        const Color(0xFFFF9A3C),
      ));
    }

    return lights
        .where((l) => full.inflate(l.$2 * T).contains(l.$1))
        .toList();
  }

  Color get _darkness =>
      (palette.dark ? const Color(0xFF040309) : const Color(0xFF0E0B16))
          .withValues(alpha: palette.dark ? (map.isHub ? 0.84 : 0.74) : 0.62);

  /// The darkness, the lights, their glow, fog, grain, lift and vignettes in
  /// one full-screen draw.
  void _sceneShade(
    ui.FragmentShader sh,
    Canvas canvas,
    Size size,
    Offset origin,
  ) {
    final T = tile;
    var lights = _lights(size, origin);
    if (lights.length > SceneShade.maxLights) {
      // Keep the ones nearest the middle of the screen.
      final mid = size.center(Offset.zero);
      lights.sort(
        (a, b) => (a.$1 - mid).distanceSquared.compareTo(
          (b.$1 - mid).distanceSquared,
        ),
      );
      lights = lights.sublist(0, SceneShade.maxLights);
    }
    for (var i = 0; i < lights.length; i++) {
      final (at, r, color) = lights[i];
      final rad = math.max(1.0, r * T);
      SceneShade.light[i].set(
        at.dx,
        at.dy,
        1 / (rad * rad),
        color == null ? 0 : 0.07,
      );
      final c = color ?? const Color(0xFFFFFFFF);
      SceneShade.tint[i].set(c.r, c.g, c.b, 1);
    }
    final dark = _darkness;
    final boss = engine.boss;
    final enraged = boss != null && boss.hp <= boss.maxHp / 2;
    final fogTint = enraged
        ? const Color(0xFFFF5A3C)
        : map.realm != null
        ? Color.lerp(palette.world(map.realm!), const Color(0xFFFFFFFF), 0.2)!
        : const Color(0xFF9C8CFF);
    final lift = _gradeTint;
    final p = engine.player;
    final low = p.hp <= 1 && !engine.dead;
    final red = engine.motion
        ? (p.hurt / 0.3).clamp(0.0, 1.0) * 0.5 +
              (low ? 0.12 + 0.06 * math.sin(t * 6) : 0)
        : 0.0;
    SceneShade.size.set(size.width, size.height);
    SceneShade.time.set(t);
    SceneShade.cam.set(-origin.dx, -origin.dy);
    SceneShade.dark.set(dark.r, dark.g, dark.b, dark.a);
    SceneShade.count.set(lights.length.toDouble());
    SceneShade.fog.set(fogTint.r, fogTint.g, fogTint.b, engine.motion ? 1 : 0);
    SceneShade.lift.set(lift.r, lift.g, lift.b, 1);
    SceneShade.hurt.set(
      red,
      engine.motion ? (p.hurt / 0.3).clamp(0.0, 1.0) : 0,
      labOff.contains('vignette') ? 0 : 1,
      0,
    );
    canvas.drawRect(Offset.zero & size, Paint()..shader = sh);
  }

  void _lighting(Canvas canvas, Size size, Offset origin) {
    final T = tile;
    final full = Offset.zero & size;
    final onScreen = _lights(size, origin);

    canvas.saveLayer(full, Paint());
    canvas.drawRect(full, Paint()..color = _darkness);
    final cutPic = _getCutPicture();
    for (final l in onScreen) {
      final r = l.$2 * T;
      canvas.save();
      canvas.translate(l.$1.dx, l.$1.dy);
      canvas.scale(r / 100.0);
      canvas.drawPicture(cutPic);
      canvas.restore();
    }
    canvas.restore();

    // Coloured bloom on top (reusing pre-recorded radial pictures).
    for (final l in onScreen) {
      final color = l.$3;
      if (color == null) continue;
      _drawBloomPicture(canvas, l.$1, l.$2 * T * 0.6, color, 0.07);
    }
  }

  /// Diagonal volumetric god-ray shafts over unsealed portals and the crystal.
  void _lightShafts(Canvas canvas, Size size, Offset origin) {
    final T = tile;
    final full = Offset.zero & size;
    for (final p in map.props) {
      if (p.kind != PropKind.portal && p.kind != PropKind.crystal) continue;
      if (_sealed(p)) continue;
      final base = Offset((p.at.x + 0.5) * T, (p.at.y + 0.35) * T) + origin;
      if (!full.inflate(T * 4).contains(base)) continue;
      final color = p.world != null ? palette.world(p.world!) : palette.pink;
      final breath = engine.motion
          ? 0.75 + 0.25 * math.sin(t * 1.8 + p.at.x)
          : 0.85;
      final topLeft = base + Offset(-T * 0.9, -T * 3.8);
      final topRight = base + Offset(T * 0.45, -T * 3.8);
      final shaft = Path()
        ..moveTo(base.dx - T * 0.55, base.dy)
        ..lineTo(topLeft.dx, topLeft.dy)
        ..lineTo(topRight.dx, topRight.dy)
        ..lineTo(base.dx + T * 0.55, base.dy)
        ..close();
      canvas.drawPath(
        shaft,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              color.withValues(alpha: 0.11 * breath),
              color.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromPoints(topLeft, base + Offset(T * 0.55, 0))),
      );
    }
  }

  /// A colour grade over the finished frame: the realm's colour washed in
  /// from one corner and a warm lamp-light from the other, so each realm
  /// reads as its own place. Recorded once per size and biome.
  Color get _gradeTint => map.realm != null
      ? Color.lerp(palette.world(map.realm!), const Color(0xFF6A7CFF), 0.25)!
      : const Color(0xFF7A6CFF);

  /// [lift] adds the glow in the middle, which the scene shader otherwise
  /// draws itself.
  void _grade(Canvas canvas, Size size, {bool lift = true}) {
    final full = Offset.zero & size;
    final key =
        'grade:$_biome:${palette.dark}:$lift:${size.width.toInt()}x${size.height.toInt()}';
    var pic = _vignetteCache[key];
    if (pic == null) {
      if (_vignetteCache.length > 8) _vignetteCache.clear();
      final tint = _gradeTint;
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.drawRect(
        full,
        Paint()
          ..blendMode = BlendMode.softLight
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              tint.withValues(alpha: 0.5),
              const Color(0x00000000),
              const Color(0xFFFFB45A).withValues(alpha: 0.4),
            ],
            stops: const [0.0, 0.5, 1.0],
          ).createShader(full),
      );
      // Lift the middle a touch so the lit floor glows against the dark.
      if (lift) {
        c.drawRect(
          full,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = RadialGradient(
              radius: 0.65,
              colors: [
                tint.withValues(alpha: 0.07),
                const Color(0x00000000),
              ],
            ).createShader(full),
        );
      }
      pic = _vignetteCache[key] = rec.endRecording();
    }
    canvas.drawPicture(pic);
    // A bloodied boss colours the whole room.
    final boss = engine.boss;
    if (engine.motion && boss != null && boss.hp <= boss.maxHp / 2) {
      canvas.drawRect(
        full,
        Paint()
          ..blendMode = BlendMode.softLight
          ..color = const Color(0xFFFF2A3A).withValues(
            alpha: 0.16 + 0.05 * math.sin(t * 3),
          ),
      );
    }
  }

  void _vignette(Canvas canvas, Size size) {
    final full = Offset.zero & size;
    final vKey = '${size.width.toInt()}x${size.height.toInt()}';
    var vPic = _vignetteCache[vKey];
    if (vPic == null) {
      if (_vignetteCache.length > 8) _vignetteCache.clear();
      final rec = ui.PictureRecorder();
      final c = Canvas(rec);
      c.drawRect(
        full,
        Paint()
          ..shader = RadialGradient(
            radius: 0.9,
            colors: [
              Colors.transparent,
              Colors.black.withValues(alpha: 0.28),
              Colors.black.withValues(alpha: 0.68),
            ],
            stops: const [0.5, 0.78, 1],
          ).createShader(full),
      );
      vPic = _vignetteCache[vKey] = rec.endRecording();
    }
    canvas.drawPicture(vPic);
    final hurt = engine.player.hurt;
    final low = engine.player.hp <= 1 && !engine.dead;
    final a = engine.motion
        ? (hurt / 0.3).clamp(0.0, 1.0) * 0.5 +
              (low ? 0.12 + 0.06 * math.sin(t * 6) : 0)
        : 0.0;
    if (a > 0) {
      canvas.drawRect(
        full,
        Paint()
          ..shader = RadialGradient(
            radius: 0.85,
            colors: [
              Colors.transparent,
              const Color(0xFFD01030).withValues(alpha: a),
            ],
            stops: const [0.45, 1],
          ).createShader(full),
      );
    }
  }

  /// Health bars over wounded enemies, drawn above the darkness.
  void _bars(Canvas canvas, Offset origin) {
    final T = tile;
    for (final e in engine.enemies) {
      if (!e.alive || e.passive || e.boss) continue;
      if (e.hp >= e.maxHp && !e.elite) continue;
      if (e.state == EnemyState.spawning) continue;
      final top = e.kind == EnemyKind.wisp || e.kind == EnemyKind.sentinel
          ? 1.75
          : 1.2;
      final c = Offset(e.x * T, (e.y - top) * T) + origin;
      final w = T * 0.62;
      final r = Rect.fromCenter(center: c, width: w, height: T * 0.075);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r.inflate(1.5), Radius.circular(T * 0.04)),
        Paint()..color = Colors.black.withValues(alpha: 0.7),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(r.left, r.top, w * e.hp / e.maxHp, r.height),
          Radius.circular(T * 0.03),
        ),
        Paint()
          ..color = e.elite ? _affixColor(e.affix) : const Color(0xFFFF5470),
      );
      if (e.elite) _tag(canvas, _affixGlyph(e.affix), _affixColor(e.affix), c);
    }
  }

  static Color _affixColor(Affix a) => switch (a) {
    Affix.swift => const Color(0xFF7FE8FF),
    Affix.armoured => const Color(0xFFC9D3E0),
    Affix.volatile => const Color(0xFFFF9A3C),
    Affix.none => const Color(0xFFFF5470),
  };

  static String _affixGlyph(Affix a) => switch (a) {
    Affix.swift => 'SWIFT',
    Affix.armoured => 'ARMOURED',
    Affix.volatile => 'VOLATILE',
    Affix.none => '',
  };

  /// A small line of text just above [at], kept so it is laid out once.
  void _tag(Canvas canvas, String text, Color color, Offset at) {
    final fs = (tile * 0.17).roundToDouble();
    final key = 'tag:$text:${color.toARGB32()}:$fs';
    var tp = _popTextCache[key];
    if (tp == null) {
      if (_popTextCache.length > 96) _popTextCache.clear();
      tp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: fs,
            fontWeight: FontWeight.w800,
            color: color,
            letterSpacing: 1.2,
            shadows: const [Shadow(color: Colors.black, blurRadius: 4)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      _popTextCache[key] = tp;
    }
    // Keep the line under the top of the screen.
    final y = math.max(at.dy - tp.height - tile * 0.06, 2.0);
    tp.paint(canvas, Offset(at.dx - tp.width / 2, y));
  }

  /// Floating damage numbers and combat callouts (`SLAM!`, `REFLECT!`).
  void _pops(Canvas canvas, Offset origin) {
    final T = tile;
    for (final p in engine.pops) {
      final pos = Offset(p.x * T, p.y * T) + origin;
      final aStep = (p.fade * 16).round().clamp(0, 16);
      if (aStep == 0) continue;
      final a = aStep / 16.0;
      final fs = (T * 0.26 * p.scale).roundToDouble();
      final key = '${p.text}:${p.color.toARGB32()}:$fs:$aStep';
      var tp = _popTextCache[key];
      if (tp == null) {
        if (_popTextCache.length > 96) _popTextCache.clear();
        tp = TextPainter(
          text: TextSpan(
            text: p.text,
            style: TextStyle(
              fontSize: fs,
              fontWeight: FontWeight.w800,
              color: p.color.withValues(alpha: a),
              letterSpacing: 0.8,
              shadows: [
                Shadow(
                  color: Colors.black.withValues(alpha: 0.85 * a),
                  blurRadius: 4,
                ),
              ],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        _popTextCache[key] = tp;
      }
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }
  }

  /// Crisp aim reticle when playing with the mouse.
  void _reticle(Canvas canvas, Offset origin) {
    final aim = engine.aimPoint;
    if (aim == null || engine.dead || engine.paused) return;
    final T = tile;
    final c = Offset(aim.dx * T, (aim.dy - 0.45) * T) + origin;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = const Color(0xFFFFE9B0).withValues(alpha: 0.7);
    canvas.drawCircle(c, T * 0.16, paint);
    canvas.drawCircle(
      c,
      2.2,
      Paint()..color = const Color(0xFFFFE9B0).withValues(alpha: 0.9),
    );
  }

  @override
  bool shouldRepaint(DungeonPainter old) =>
      old.tile != tile ||
      old.palette.dark != palette.dark ||
      old.visited.length != visited.length;
}

final Map<String, ui.Picture> _minimapBgCache = {};

/// The little map in the corner: what you have found, portals, and you.
class MinimapPainter extends CustomPainter {
  MinimapPainter({
    required this.engine,
    required this.palette,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final DungeonEngine engine;
  final AppPalette palette;

  ui.Picture _background(Size size) {
    final map = engine.map;
    final unlockedMask = map.isHub
        ? World.values.fold<int>(
            0,
            (m, w) => m | (engine.unlocked(w) ? (1 << w.index) : 0),
          )
        : 0;
    final key =
        '${map.id}:${size.width.toInt()}x${size.height.toInt()}:${engine.discovered.length}:${engine.seenChambers.length}:${engine.chambersCleared}:${engine.exitActive}:$unlockedMask';
    final cached = _minimapBgCache[key];
    if (cached != null) return cached;
    if (_minimapBgCache.length >= 12) {
      _minimapBgCache.remove(_minimapBgCache.keys.first);
    }

    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    final s = size.width / map.width;
    final known = Paint()..color = const Color(0xFF4A4256);
    final unknown = Paint()..color = const Color(0xFF221E29);
    Rect area(Area a) => Rect.fromLTRB(
      a.left * s,
      a.top * s,
      (a.right + 1) * s,
      (a.bottom + 1) * s,
    );
    if (map.isHub) {
      for (final a in map.corridors) {
        canvas.drawRect(area(a), unknown);
      }
      for (final e in map.rooms.entries) {
        final r = area(e.value);
        final found = engine.discovered.contains(e.key);
        canvas.drawRect(r, found ? known : unknown);
        if (found) {
          final w = worldOfRoom(e.key);
          canvas.drawRect(
            r.deflate(0.5),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = (w != null ? palette.world(w) : const Color(0xFFB88A3E))
                  .withValues(alpha: 0.8),
          );
        }
      }
      for (final p in map.props) {
        if (!engine.discovered.contains(map.roomAt(p.at))) continue;
        final c = Offset((p.at.x + 0.5) * s, (p.at.y + 0.5) * s);
        switch (p.kind) {
          case PropKind.portal:
            final open = engine.unlocked(p.world!);
            canvas.drawCircle(
              c,
              s * 0.9,
              Paint()
                ..color = open
                    ? palette.world(p.world!)
                    : const Color(0xFF6B6577),
            );
          case PropKind.crystal:
            canvas.drawCircle(c, s * 0.8, Paint()..color = palette.pink);
          case PropKind.chest:
          case PropKind.sage:
            canvas.drawCircle(
              c,
              s * 0.55,
              Paint()..color = const Color(0xFFE8C27A),
            );
          case PropKind.brazier:
          case PropKind.pillar:
            break;
        }
      }
    } else {
      final color = palette.world(map.realm!);
      for (var y = 0; y < map.height; y++) {
        for (var x = 0; x < map.width; x++) {
          if (!map.isFloor(Cell(x, y))) continue;
          final ch = map.chamberAt(Cell(x, y));
          final seen = ch < 0
              ? engine.seenChambers.isNotEmpty
              : engine.seenChambers.contains(ch);
          canvas.drawRect(
            Rect.fromLTWH(x * s, y * s, s + 0.4, s + 0.4),
            seen ? known : unknown,
          );
        }
      }
      for (var i = 0; i < map.chambers.length; i++) {
        final r = area(map.chambers[i].area);
        final done = engine.chamberDone(i);
        canvas.drawRect(
          r.deflate(0.5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = (done ? const Color(0xFF7BE0A8) : color).withValues(
              alpha: done || engine.seenChambers.contains(i) ? 0.9 : 0.35,
            ),
        );
      }
      final exit = map.exit;
      if (exit != null) {
        canvas.drawCircle(
          Offset((exit.at.x + 0.5) * s, (exit.at.y + 0.5) * s),
          s * 0.9,
          Paint()..color = engine.exitActive ? color : const Color(0xFF6B6577),
        );
      }
    }
    return _minimapBgCache[key] = rec.endRecording();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final map = engine.map;
    final s = size.width / map.width;
    canvas.drawPicture(_background(size));

    final pp = engine.player;
    final pc = Offset(pp.x * s, (pp.y - 0.4) * s);
    final pulse = engine.motion ? 0.5 + 0.5 * math.sin(engine.time * 5) : 1.0;
    canvas.drawCircle(
      pc,
      s * (1.2 + pulse * 0.6),
      Paint()..color = Colors.white.withValues(alpha: 0.25),
    );
    canvas.drawCircle(pc, s * 0.9, Paint()..color = Colors.white);
    for (final e in engine.enemies) {
      if (!e.alive || e.passive || e.dummy) continue;
      canvas.drawCircle(
        Offset(e.x * s, (e.y - 0.3) * s),
        s * (e.boss ? 1.1 : 0.6),
        Paint()..color = const Color(0xFFFF5470),
      );
    }
  }

  @override
  bool shouldRepaint(MinimapPainter old) => old.engine != engine;
}
