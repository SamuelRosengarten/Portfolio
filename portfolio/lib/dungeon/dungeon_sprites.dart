import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

import '../theme/palette.dart';
import 'dungeon_engine.dart';
import 'dungeon_map.dart';

/// How many metres of the scene one floor tile spans. The rendered
/// characters carry their size in metres, so this sets how big they stand.
const double metersPerTile = 0.85;

/// One animation in a sheet: a WebP atlas with a row per rendered direction
/// and a column per frame.
class SpriteClip {
  SpriteClip({
    required this.image,
    required this.frames,
    required this.fps,
    required this.loop,
    required this.cellW,
    required this.cellH,
    required this.pivotX,
    required this.pivotY,
  });

  final ui.Image image;
  final int frames;
  final double fps;
  final bool loop;

  /// One frame's size, and where the feet are inside it, in atlas pixels.
  final double cellW;
  final double cellH;
  final double pivotX;
  final double pivotY;
}

/// A pre-rendered 3D character: every animation it has, seen from the
/// game's camera in several directions. Directions that were not rendered
/// are drawn as the mirror image of their opposite.
class SpriteSheet {
  SpriteSheet._({
    required this.metersPerPx,
    required this.dirs,
    required this.rows,
    required this.clips,
  });

  final double metersPerPx;
  final int dirs;
  final List<int> rows;
  final Map<String, SpriteClip> clips;

  bool has(String anim) => clips.containsKey(anim);

  void dispose() {
    for (final c in clips.values) {
      SpriteShading.forget(c.image);
      c.image.dispose();
    }
  }

  static Future<SpriteSheet?> load(String dir) async {
    try {
      final meta = jsonDecode(
        await rootBundle.loadString('$dir/sheet.json'),
      ) as Map<String, dynamic>;
      final anims = (meta['anims'] as Map<String, dynamic>).entries.toList();
      final images = await Future.wait(
        anims.map((a) async {
          final data = await rootBundle.load('$dir/${a.key}.webp');
          final codec = await ui.instantiateImageCodec(
            data.buffer.asUint8List(),
          );
          return (await codec.getNextFrame()).image;
        }),
      );
      final clips = <String, SpriteClip>{};
      for (final (i, a) in anims.indexed) {
        final m = a.value as Map<String, dynamic>;
        final cell = (m['cell'] as List).cast<num>();
        final pivot = (m['pivot'] as List).cast<num>();
        clips[a.key] = SpriteClip(
          image: images[i],
          frames: m['frames'] as int,
          fps: (m['fps'] as num).toDouble(),
          loop: m['loop'] as bool,
          cellW: cell[0].toDouble(),
          cellH: cell[1].toDouble(),
          pivotX: pivot[0].toDouble(),
          pivotY: pivot[1].toDouble(),
        );
      }
      return SpriteSheet._(
        metersPerPx: (meta['meters_per_px'] as num).toDouble(),
        dirs: meta['dirs'] as int,
        rows: (meta['rows'] as List).cast<int>(),
        clips: clips,
      );
    } catch (_) {
      return null;
    }
  }

  /// The frame of a looping clip [seconds] into it.
  int loopFrame(String anim, double seconds) {
    final c = clips[anim];
    if (c == null) return 0;
    return (seconds * c.fps).floor() % c.frames;
  }

  /// The frame of a one-shot clip that is [progress] (0 to 1) through.
  int shotFrame(String anim, double progress) {
    final c = clips[anim];
    if (c == null) return 0;
    return (progress.clamp(0.0, 0.999) * c.frames).floor();
  }

  /// Draws [anim] frame [frame] facing [angle] (radians, 0 is right and
  /// pi/2 is down the screen) with its feet on [feet].
  void draw(
    Canvas canvas,
    String anim,
    int frame,
    double angle,
    Offset feet,
    double tile, {
    double scale = 1,
    double opacity = 1,
    double shade = 1,
    Color? flash,
    double flashAmount = 0,
    List<Rim> rims = const [],
    SpriteLook look = const SpriteLook(),
  }) {
    final c = clips[anim] ?? clips['idle'];
    if (c == null || opacity <= 0 || look.burn >= 1) return;
    final (row, flip) = _row(angle);
    final f = frame.clamp(0, c.frames - 1);
    final src = Rect.fromLTWH(f * c.cellW, row * c.cellH, c.cellW, c.cellH);
    final dst = Rect.fromLTWH(-c.pivotX, -c.pivotY, c.cellW, c.cellH);
    final s = metersPerPx * tile / metersPerTile * scale;

    final shader = SpriteShading.take(c.image);
    if (shader != null) {
      _drawShaded(
        shader,
        canvas,
        c,
        src,
        flip,
        feet,
        s,
        tile,
        opacity: opacity,
        shade: shade,
        flash: flash,
        flashAmount: flashAmount,
        rims: rims,
        look: look,
      );
      return;
    }
    // Until the shader has loaded, and wherever shaders are unavailable:
    // the plain frame, its rims as tinted silhouettes, and a fade for the
    // burn-away.
    opacity *= 1 - look.burn;

    canvas.save();
    canvas.translate(feet.dx, feet.dy);
    canvas.scale(flip ? -s : s, s);
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..color = Color.fromRGBO(255, 255, 255, opacity.clamp(0.0, 1.0));
    if (shade < 1) {
      final v = (shade.clamp(0.0, 1.0) * 255).round();
      paint.colorFilter = ColorFilter.mode(
        Color.fromARGB(255, v, v, v),
        BlendMode.modulate,
      );
    }
    canvas.drawImageRect(c.image, src, dst, paint);
    // Rim light: the model's edge that faces each light, as a thin crescent.
    // A flat tint of the silhouette, minus the silhouette nudged away from
    // the light, leaves just the lit edge.
    final k = 0.045 * tile / s;
    for (final r in rims) {
      if (r.amount <= 0.02) continue;
      final lx = flip ? -r.toward.dx : r.toward.dx;
      final ly = r.toward.dy;
      canvas.saveLayer(
        dst.inflate(k + 2),
        Paint()
          ..blendMode = BlendMode.plus
          ..color = Color.fromRGBO(
            255,
            255,
            255,
            (r.amount * opacity).clamp(0.0, 1.0),
          ),
      );
      canvas.drawImageRect(
        c.image,
        src,
        dst,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = ColorFilter.mode(r.color, BlendMode.srcIn),
      );
      canvas.drawImageRect(
        c.image,
        src,
        dst.shift(Offset(-lx * k, -ly * k)),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..blendMode = BlendMode.dstOut,
      );
      canvas.restore();
    }
    if (flash != null && flashAmount > 0) {
      canvas.drawImageRect(
        c.image,
        src,
        dst,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = ColorFilter.mode(
            flash.withValues(alpha: (flashAmount * opacity).clamp(0.0, 1.0)),
            BlendMode.srcATop,
          ),
      );
    }
    canvas.restore();
  }

  /// The model's shadow thrown along [toward]: its own outline, laid flat on
  /// the floor from the feet. [toward] is in model heights.
  void drawShadow(
    Canvas canvas,
    String anim,
    int frame,
    double angle,
    Offset feet,
    double tile,
    Offset toward, {
    double scale = 1,
    double opacity = 0.5,
  }) {
    final c = clips[anim] ?? clips['idle'];
    if (c == null || opacity <= 0.02) return;
    final (row, flip) = _row(angle);
    final f = frame.clamp(0, c.frames - 1);
    final s = metersPerPx * tile / metersPerTile * scale;
    // A shadow seen edge-on would vanish; keep it a little open.
    var vy = toward.dy;
    if (vy.abs() < 0.16) vy = vy < 0 ? -0.16 : 0.16;
    canvas.save();
    canvas.transform(
      Float64List.fromList([
        flip ? -s : s, 0, 0, 0, //
        -s * toward.dx, -s * vy, 0, 0, //
        0, 0, 1, 0, //
        feet.dx, feet.dy, 0, 1,
      ]),
    );
    canvas.drawImageRect(
      c.image,
      Rect.fromLTWH(f * c.cellW, row * c.cellH, c.cellW, c.cellH),
      Rect.fromLTWH(-c.pivotX, -c.pivotY, c.cellW, c.cellH),
      Paint()
        ..filterQuality = FilterQuality.low
        ..colorFilter = ColorFilter.mode(
          const Color(0xFF020104).withValues(alpha: opacity.clamp(0.0, 1.0)),
          BlendMode.srcIn,
        ),
    );
    canvas.restore();
  }

  /// The atlas row for a facing, and whether to mirror it.
  (int, bool) _row(double angle) {
    final step = 2 * math.pi / dirs;
    var d = (angle / step).round() % dirs;
    if (d < 0) d += dirs;
    final row = rows.indexOf(d);
    if (row >= 0) return (row, false);
    return (math.max(0, rows.indexOf(((dirs ~/ 2) - d) % dirs)), true);
  }

  /// One draw through the sprite shader. Local coordinates are set to atlas
  /// pixels, so the shader reads its frame directly.
  void _drawShaded(
    ui.FragmentShader sh,
    Canvas canvas,
    SpriteClip c,
    Rect src,
    bool flip,
    Offset feet,
    double s,
    double tile, {
    required double opacity,
    required double shade,
    required Color? flash,
    required double flashAmount,
    required List<Rim> rims,
    required SpriteLook look,
  }) {
    // Sizes on screen, in atlas pixels.
    final rim = 0.03 * tile / s;
    final outline = look.outlineWidth * tile / 64 / s;
    final key = rims.isNotEmpty ? rims[0] : null;
    final back = rims.length > 1 ? rims[1] : null;
    var lx = key?.toward.dx ?? -0.6;
    final ly = key?.toward.dy ?? -0.8;
    if (flip) lx = -lx;
    final kc = key?.color ?? const Color(0xFFFFC77A);
    final bc = back?.color ?? const Color(0xFF6C7BD6);
    final fc = flash ?? const Color(0xFFFFFFFF);
    final pivot = Offset(src.left + c.pivotX, src.top + c.pivotY);
    var i = 0;
    void put(double v) => sh.setFloat(i++, v);
    put(c.image.width.toDouble());
    put(c.image.height.toDouble());
    put(src.left + 0.5);
    put(src.top + 0.5);
    put(src.right - 0.5);
    put(src.bottom - 0.5);
    put(pivot.dx);
    put(pivot.dy);
    put(lx);
    put(ly);
    put(key?.amount ?? 0.2);
    put(rim);
    put(kc.r);
    put(kc.g);
    put(kc.b);
    put(look.volume);
    put(bc.r);
    put(bc.g);
    put(bc.b);
    put(back?.amount ?? 0);
    put(shade.clamp(0.0, 1.0));
    put(opacity.clamp(0.0, 1.0));
    put(look.knee);
    put(outline);
    put(fc.r);
    put(fc.g);
    put(fc.b);
    put(flash == null ? 0 : flashAmount.clamp(0.0, 1.0));
    put(look.outline.r);
    put(look.outline.g);
    put(look.outline.b);
    put(look.outline.a);
    put(look.burnColor.r);
    put(look.burnColor.g);
    put(look.burnColor.b);
    put(look.burn.clamp(0.0, 1.0));
    put(look.ambient.r);
    put(look.ambient.g);
    put(look.ambient.b);
    put(look.ambient.a);
    final lit = look.lit;
    put(lit?.$1 ?? 1);
    put(lit?.$2 ?? 1);
    put(lit?.$3 ?? 1);
    put(lit == null ? 0 : 1);

    canvas.save();
    canvas.translate(feet.dx, feet.dy);
    canvas.scale(flip ? -s : s, s);
    canvas.translate(-pivot.dx, -pivot.dy);
    canvas.drawRect(src.inflate(outline + 1), Paint()..shader = sh);
    canvas.restore();
  }
}

/// How the sprite shader finishes a model, beyond its lights.
class SpriteLook {
  const SpriteLook({
    this.outline = const Color(0x8C07040C),
    this.outlineWidth = 1.3,
    this.burn = 0,
    this.burnColor = const Color(0xFFFF8A3C),
    this.ambient = const Color(0x2E7A6CFF),
    this.knee = 0.55,
    this.volume = 0.32,
    this.lit,
  });

  /// The outline's colour; its alpha is how strongly it shows.
  final Color outline;

  /// The outline's width in screen pixels at a 64 pixel tile.
  final double outlineWidth;

  /// How far the model has burned away, 0 whole to 1 gone, and the colour
  /// of the edge that is burning.
  final double burn;
  final Color burnColor;

  /// The room's colour, worked into the shadows; alpha is how much.
  final Color ambient;

  /// Brightness where the highlights start to roll off.
  final double knee;

  /// How much the side facing the lamp lifts and the far side falls away.
  final double volume;

  /// The light falling where the model stands, red, green and blue, 1 being
  /// the light it was rendered in. Null leaves it as rendered.
  final (double, double, double)? lit;
}

/// The sprite shader, and a pool of its instances per atlas.
///
/// Every draw in a frame needs its own [ui.FragmentShader], since draws are
/// recorded first and rasterized later with whatever uniforms the shader
/// then holds. Each instance stays bound to one atlas, as binding an image
/// costs an allocation on the web. Two sets alternate by frame, so a frame
/// still being rasterized is never written over.
class SpriteShading {
  static ui.FragmentProgram? _program;
  static bool _tried = false;
  static final Map<ui.Image, List<ui.FragmentShader>> _pool = {};
  static final Map<ui.Image, int> _used = {};
  static int _parity = 0;

  /// For tests: draw the plain frames.
  static bool enabled = true;

  static void load() {
    if (_tried) return;
    _tried = true;
    ui.FragmentProgram.fromAsset('shaders/sprite.frag')
        .then((p) => _program = p, onError: (Object _) {});
  }

  /// Starts a new frame of draws.
  static void beginFrame() {
    _used.clear();
    _parity ^= 1;
  }

  /// A shader for one draw from [image], or null to draw plainly.
  static ui.FragmentShader? take(ui.Image image) {
    load();
    final program = _program;
    if (program == null || !enabled) return null;
    final list = _pool.putIfAbsent(image, () => []);
    final n = _used[image] ?? 0;
    _used[image] = n + 1;
    final at = n * 2 + _parity;
    // A runaway frame keeps reusing its last pair rather than growing.
    if (at >= 96) return list[list.length - 2 + _parity];
    while (list.length <= at) {
      list.add(
        program.fragmentShader()
          ..setImageSampler(0, image, filterQuality: FilterQuality.medium),
      );
    }
    return list[at];
  }

  /// Lets go of the shaders bound to [image], before it is disposed.
  static void forget(ui.Image image) {
    for (final sh in _pool.remove(image) ?? const <ui.FragmentShader>[]) {
      sh.dispose();
    }
    _used.remove(image);
  }
}

/// A light catching the edge of a model: which way the light is (a unit
/// vector on screen), its colour, and how strongly it shows.
class Rim {
  const Rim(this.toward, this.color, this.amount);

  final Offset toward;
  final Color color;
  final double amount;
}

/// Loads sheets on first use and keeps them. Until a sheet has arrived,
/// [get] answers null and the drawn models stand in.
class SpriteBank {
  static final Map<String, SpriteSheet?> _ready = {};
  static final Set<String> _pending = {};

  static SpriteSheet? get(String id) {
    final s = _ready[id];
    if (s != null || _ready.containsKey(id)) return s;
    if (_pending.add(id)) {
      SpriteSheet.load('assets/dungeon/sprites/$id').then((sheet) {
        _ready[id] = sheet;
      });
    }
    return null;
  }

  /// Lets go of every sheet not in [keep], so the GPU only holds what the
  /// current level and class can show. A dropped sheet loads again if it is
  /// asked for later.
  static void retain(Set<String> keep) {
    for (final id in _ready.keys.toList()) {
      if (keep.contains(id)) continue;
      _ready.remove(id)?.dispose();
      _pending.remove(id);
    }
  }

  static void preload(Iterable<String> ids) {
    for (final id in ids) {
      get(id);
    }
  }

  static String heroId(HeroClass c) => switch (c) {
    HeroClass.vanguard => 'vanguard',
    HeroClass.arcanist => 'arcanist',
    HeroClass.shadow => 'shadow',
  };

  /// Which monster plays [k] in [realm]. Each realm has its own foot
  /// soldier and its own boss; the hall uses the ghoul.
  static String enemyId(EnemyKind k, [World? realm]) => switch (k) {
    EnemyKind.inkblot => switch (realm) {
      World.centuries => 'parasite',
      World.canada => 'warzombie',
      World.alef => 'goblin',
      World.synapse || null => 'ghoul',
    },
    EnemyKind.wisp => 'warlock',
    EnemyKind.sentinel => 'brute',
    EnemyKind.boss => switch (realm) {
      World.synapse => 'maw',
      World.centuries => 'demon',
      World.alef => 'heraklios',
      World.canada || null => 'warlord',
    },
  };

  /// What the hero is doing, as a clip and a frame.
  static (String, int) heroPose(SpriteSheet s, DungeonEngine e) {
    final p = e.player;
    if (e.dead) {
      return ('death', s.shotFrame('death', e.deadT / 0.9));
    }
    if (p.ultT < ultDur && s.has('ult')) {
      return ('ult', s.shotFrame('ult', p.ultT / ultDur));
    }
    if (p.attacking && p.combo >= 0) {
      final anim = 'atk${p.combo + 1}';
      return (anim, s.shotFrame(anim, p.attackT / p.attackDur));
    }
    if (p.bashing) {
      return ('bash', s.shotFrame('bash', p.bashT / DungeonEngine.bashDur));
    }
    if (p.dashing) {
      return ('dash', s.shotFrame('dash', 1 - p.dashT / p.dashDur));
    }
    if (p.hurt > 0) {
      return ('hit', s.shotFrame('hit', 1 - p.hurt / 0.3));
    }
    if (p.speed > 0.8) {
      // Driven by distance, so the feet keep pace with the floor.
      final c = s.clips['run'];
      if (c != null) {
        return ('run', ((p.walk / runStride) * c.frames).floor() % c.frames);
      }
    }
    return ('idle', s.loopFrame('idle', e.time));
  }

  /// What an enemy is doing, as a clip and a frame.
  static (String, int) enemyPose(SpriteSheet s, Enemy en, double time) {
    if (!en.alive) {
      return ('death', s.shotFrame('death', en.dying / 1.1));
    }
    if (en.state == EnemyState.spawning) {
      if (s.has('spawn')) return ('spawn', s.shotFrame('spawn', en.appear));
      return ('idle', s.loopFrame('idle', time));
    }
    const attack = 'attack';
    switch (en.state) {
      case EnemyState.windup:
        final k = (1 - en.timer / math.max(0.01, en.dur)).clamp(0.0, 1.0);
        return (attack, s.shotFrame(attack, k * 0.45));
      case EnemyState.lunge:
        return (
          attack,
          s.shotFrame(
            attack,
            0.45 + 0.4 * (1 - en.timer / 0.34).clamp(0.0, 1.0),
          ),
        );
      case EnemyState.recover:
        if (en.flash <= 0) {
          return (
            attack,
            s.shotFrame(attack, 0.85 + 0.15 * (1 - en.timer).clamp(0.0, 1.0)),
          );
        }
      default:
        break;
    }
    if (en.flash > 0 && s.has('hit')) {
      return ('hit', s.shotFrame('hit', 1 - en.flash / 0.14));
    }
    if (en.moving > 0.4 || en.state == EnemyState.charge) {
      return ('run', s.loopFrame('run', time + en.phase));
    }
    return ('idle', s.loopFrame('idle', time + en.phase));
  }

  static const double ultDur = 0.75;

  /// Tiles covered by one full run cycle.
  static const double runStride = 3.4;
}
