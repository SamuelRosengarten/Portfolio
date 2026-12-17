import 'dart:convert';
import 'dart:math' as math;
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
  }) {
    final c = clips[anim] ?? clips['idle'];
    if (c == null || opacity <= 0) return;
    final step = 2 * math.pi / dirs;
    var d = (angle / step).round() % dirs;
    if (d < 0) d += dirs;
    var row = rows.indexOf(d);
    var flip = false;
    if (row < 0) {
      row = rows.indexOf(((dirs ~/ 2) - d) % dirs);
      flip = true;
      if (row < 0) row = 0;
    }
    final f = frame.clamp(0, c.frames - 1);
    final src = Rect.fromLTWH(f * c.cellW, row * c.cellH, c.cellW, c.cellH);
    final dst = Rect.fromLTWH(-c.pivotX, -c.pivotY, c.cellW, c.cellH);
    final s = metersPerPx * tile / metersPerTile * scale;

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
