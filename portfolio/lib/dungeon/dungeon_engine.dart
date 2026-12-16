import 'dart:math' as math;
import 'dart:ui';

import 'dungeon_map.dart';

/// Something that walks tile to tile, easing between them.
class Walker {
  Walker(this.cell) : from = cell;

  Cell cell;
  Cell from;

  /// Progress of the current step, 0 to 1. At 1 the walker is standing still.
  double t = 1;

  Dir facing = Dir.down;

  /// The last sideways direction, so the sprite keeps facing left or right
  /// while walking up and down.
  bool facingLeft = false;

  bool get moving => t < 1;

  /// Where it is drawn, in tile units (the top-left of its tile).
  Offset get pos {
    final e = _easeInOutSine(t);
    return Offset(
      from.x + (cell.x - from.x) * e,
      from.y + (cell.y - from.y) * e,
    );
  }

  void stepTo(Cell next, Dir d) {
    from = cell;
    cell = next;
    t = 0;
    face(d);
  }

  void face(Dir d) {
    facing = d;
    if (d == Dir.left) facingLeft = true;
    if (d == Dir.right) facingLeft = false;
  }
}

class Bug extends Walker {
  Bug(super.cell, this.phase) : home = cell;

  final Cell home;
  final double phase;
  double wait = 0;
  bool alive = true;

  /// Seconds since it was squashed, for the burst.
  double dying = 0;
}

enum ParticleKind { ember, spark, ink, sparkle, mote, swirl }

class Particle {
  Particle({
    required this.kind,
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.size,
    required this.color,
    this.gravity = 0,
  }) : max = life;

  final ParticleKind kind;
  double x;
  double y;
  double vx;
  double vy;
  double life;
  final double max;
  final double size;
  final Color color;
  final double gravity;

  double get fade => (life / max).clamp(0.0, 1.0);
}

/// What the player bumped into this step.
sealed class Bump {}

class UsedProp extends Bump {
  UsedProp(this.prop);
  final Prop prop;
}

class SquashedBug extends Bump {}

class HitWall extends Bump {}

class Moved extends Bump {}

/// The whole running game, without any widgets: the player, the bugs, the
/// coins and the particles. `DungeonView` drives it with a ticker and paints
/// it; the tests drive it directly.
class DungeonEngine {
  DungeonEngine({this.motion = true}) {
    for (var i = 0; i < map.bugs.length; i++) {
      bugs.add(Bug(map.bugs[i], i * 1.7)..wait = 0.6 + i * 0.35);
    }
  }

  final DungeonMap map = DungeonMap.instance;
  late final Walker player = Walker(map.spawn)..facing = Dir.up;
  final List<Bug> bugs = [];
  late final Set<Cell> coins = {...map.coins};
  final List<Particle> particles = [];
  final Set<Room> discovered = {Room.hall};
  final math.Random _rnd = math.Random(5);

  /// When false (reduced motion) nothing moves on its own: no particles, no
  /// wandering bugs, and the camera jumps instead of gliding.
  bool motion;

  static const double stepSeconds = 0.15;
  static const double bugStepSeconds = 0.32;

  double time = 0;

  /// The direction held down on the keyboard or the D-pad.
  Dir? held;

  /// A walk queued by tapping a tile, and what to bump into at the end.
  List<Cell> path = [];
  Cell? pathBump;

  /// Screen shake, in tiles. Decays to zero.
  double shake = 0;

  /// A quick lunge toward [player.facing] when hitting something, 0 to 1.
  double lunge = 0;

  bool chestOpen = false;

  /// The floating lamp that follows the player, in tile units.
  late Offset wisp = Offset(map.spawn.x - 0.6, map.spawn.y - 0.9);

  /// The top-left of the camera, in tile units.
  Offset camera = Offset.zero;
  bool _cameraPlaced = false;

  /// Called with whatever the player bumped into.
  void Function(Bump bump)? onBump;
  void Function(Room room)? onRoom;
  void Function()? onCoin;

  int get coinsTotal => map.coins.length;
  int get coinsFound => coinsTotal - coins.length;
  int get bugsTotal => bugs.length;
  int get bugsSquashed => bugs.where((b) => !b.alive).length;

  Room get room => map.roomAt(player.cell);

  /// True while something is still animating because of the player.
  bool get busy =>
      player.moving ||
      (held != null && !_heldBlocked) ||
      path.isNotEmpty ||
      pathBump != null ||
      shake > 0 ||
      lunge > 0;

  Bug? _bugAt(Cell c) {
    for (final b in bugs) {
      if (b.alive && (b.cell == c || (b.moving && b.from == c))) return b;
    }
    return null;
  }

  /// Tries to walk one tile in [d]. Walking into a bug squashes it; walking
  /// into a portal, the sage, the chest or the crystal uses it.
  Bump? step(Dir d) {
    if (player.moving) return null;
    player.face(d);
    final next = d.from(player.cell);

    final bug = _bugAt(next);
    if (bug != null) {
      _squash(bug);
      return _report(SquashedBug());
    }
    final prop = map.propAt(next);
    if (prop != null) {
      lunge = 1;
      if (prop.usable) {
        path = [];
        pathBump = null;
        return _report(UsedProp(prop));
      }
      _sparks(next, d);
      return _report(HitWall());
    }
    if (!map.isFloor(next)) {
      lunge = 1;
      _sparks(next, d);
      path = [];
      pathBump = null;
      return _report(HitWall());
    }
    player.stepTo(next, d);
    return _report(Moved());
  }

  Bump _report(Bump b) {
    onBump?.call(b);
    return b;
  }

  /// The usable prop next to the player, preferring the one it faces.
  Prop? get nearby {
    final ahead = map.propAt(player.facing.from(player.cell));
    if (ahead != null && ahead.usable) return ahead;
    for (final d in Dir.values) {
      final p = map.propAt(d.from(player.cell));
      if (p != null && p.usable) return p;
    }
    return null;
  }

  /// Uses the prop next to the player, if there is one.
  Bump? interact() {
    if (player.moving) return null;
    final p = nearby;
    if (p == null) return null;
    final d = Dir.values.firstWhere((d) => d.from(player.cell) == p.at);
    return step(d);
  }

  /// Walks to [target]. If something stands there, walks next to it and then
  /// bumps into it.
  void walkTo(Cell target) {
    held = null;
    final blockedTarget = !map.isOpen(target) || _bugAt(target) != null;
    if (!blockedTarget) {
      path = map.path(player.cell, target) ?? [];
      pathBump = null;
      _advance();
      return;
    }
    if (!map.isFloor(target) && map.propAt(target) == null) return;
    List<Cell>? best;
    for (final d in Dir.values) {
      final n = d.from(target);
      if (n == player.cell) {
        best = const [];
        break;
      }
      if (!map.isOpen(n)) continue;
      final p = map.path(player.cell, n);
      if (p != null && (best == null || p.length < best.length)) best = p;
    }
    if (best == null) return;
    path = [...best];
    pathBump = target;
    _advance();
  }

  void _advance() {
    if (player.moving) return;
    if (path.isNotEmpty) {
      final next = path.removeAt(0);
      final d = Dir.values.firstWhere(
        (d) => d.from(player.cell) == next,
        orElse: () => Dir.down,
      );
      if (d.from(player.cell) != next) {
        path = [];
        return;
      }
      final r = step(d);
      if (r is! Moved) {
        path = [];
        pathBump = null;
      }
      return;
    }
    if (pathBump != null) {
      final target = pathBump!;
      pathBump = null;
      for (final d in Dir.values) {
        if (d.from(player.cell) == target) {
          step(d);
          return;
        }
      }
      return;
    }
    if (held != null && !_heldBlocked) {
      if (step(held!) is! Moved) _heldBlocked = true;
    }
  }

  /// Set once holding a direction runs into something, so it does not keep
  /// bumping every frame. Cleared by the next press.
  bool _heldBlocked = false;

  void press(Dir d) {
    held = d;
    path = [];
    pathBump = null;
    _heldBlocked = false;
    if (!player.moving) {
      if (step(d) is! Moved) _heldBlocked = true;
    }
  }

  void release(Dir d) {
    if (held == d) held = null;
  }

  void _arrived() {
    final c = player.cell;
    if (coins.remove(c)) {
      _burst(c, ParticleKind.sparkle, const Color(0xFFFFD55A), 14);
      onCoin?.call();
    }
    final r = map.roomAt(c);
    if (r != Room.corridor && discovered.add(r)) {
      onRoom?.call(r);
    }
  }

  void _squash(Bug b) {
    b.alive = false;
    b.dying = 0;
    lunge = 1;
    if (motion) shake = 0.12;
    _burst(b.cell, ParticleKind.ink, const Color(0xFF2A4BC4), 22);
    _burst(b.cell, ParticleKind.spark, const Color(0xFFFFE6A0), 10);
  }

  void _sparks(Cell at, Dir d) {
    if (!motion) return;
    shake = math.max(shake, 0.04);
    final x = player.cell.x + 0.5 + d.dx * 0.5;
    final y = player.cell.y + 0.5 + d.dy * 0.5;
    for (var i = 0; i < 9; i++) {
      final a = _rnd.nextDouble() * math.pi * 2;
      final s = 2 + _rnd.nextDouble() * 4;
      particles.add(
        Particle(
          kind: ParticleKind.spark,
          x: x,
          y: y,
          vx: math.cos(a) * s - d.dx * 2,
          vy: math.sin(a) * s - d.dy * 2 - 1.5,
          life: 0.25 + _rnd.nextDouble() * 0.3,
          size: 0.03,
          color: const Color(0xFFFFE6A0),
          gravity: 9,
        ),
      );
    }
  }

  void _burst(Cell at, ParticleKind kind, Color color, int n) {
    if (!motion) return;
    for (var i = 0; i < n; i++) {
      final a = _rnd.nextDouble() * math.pi * 2;
      final s = kind == ParticleKind.sparkle
          ? 0.6 + _rnd.nextDouble() * 1.4
          : 1.5 + _rnd.nextDouble() * 3.5;
      particles.add(
        Particle(
          kind: kind,
          x: at.x + 0.5,
          y: at.y + 0.5,
          vx: math.cos(a) * s,
          vy: math.sin(a) * s - (kind == ParticleKind.sparkle ? 1.6 : 2),
          life: 0.5 + _rnd.nextDouble() * 0.5,
          size: kind == ParticleKind.ink
              ? 0.05 + _rnd.nextDouble() * 0.07
              : 0.04 + _rnd.nextDouble() * 0.04,
          color: color,
          gravity: kind == ParticleKind.sparkle ? -0.5 : 7,
        ),
      );
    }
  }

  /// Bursts of sparkles from the chest, the crystal or a portal.
  void celebrate(Cell at, Color color) =>
      _burst(at, ParticleKind.sparkle, color, 26);

  /// Advances everything by [dt] seconds. [view] is the visible area in tile
  /// units, so ambient particles are only made where someone can see them.
  void tick(double dt, Rect view) {
    time += dt;

    if (player.moving) {
      player.t = math.min(1, player.t + dt / stepSeconds);
      if (!player.moving) {
        _arrived();
        _advance();
      }
    } else if (path.isNotEmpty ||
        pathBump != null ||
        (held != null && !_heldBlocked)) {
      _advance();
    }

    lunge = math.max(0, lunge - dt * 6);
    shake = math.max(0, shake - dt * 0.6);

    final target = Offset(
      player.pos.dx + (player.facingLeft ? 0.75 : -0.35),
      player.pos.dy - 0.75,
    );
    if (motion) {
      final k = 1 - math.exp(-dt * 4);
      wisp = Offset.lerp(wisp, target, k)!;
    } else {
      wisp = target;
    }

    for (final b in bugs) {
      if (!b.alive) {
        b.dying += dt;
        continue;
      }
      if (!motion) continue;
      if (b.moving) {
        b.t = math.min(1, b.t + dt / bugStepSeconds);
        continue;
      }
      b.wait -= dt;
      if (b.wait > 0) continue;
      b.wait = 0.7 + _rnd.nextDouble() * 1.5;
      final d = Dir.values[_rnd.nextInt(4)];
      final n = d.from(b.cell);
      final far = (n.x - b.home.x).abs() + (n.y - b.home.y).abs() > 2;
      if (far ||
          !map.isOpen(n) ||
          n == player.cell ||
          n == player.from ||
          _bugAt(n) != null) {
        b.face(d);
        continue;
      }
      b.stepTo(n, d);
    }

    if (motion) _ambient(dt, view);

    for (final p in particles) {
      p.life -= dt;
      p.vy += p.gravity * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      if (p.kind == ParticleKind.ink || p.kind == ParticleKind.spark) {
        p.vx *= 1 - dt * 2;
      }
    }
    particles.removeWhere((p) => p.life <= 0);
    if (particles.length > 420) {
      particles.removeRange(0, particles.length - 420);
    }
  }

  void _ambient(double dt, Rect view) {
    final area = view.inflate(2);
    bool seen(double x, double y) => area.contains(Offset(x, y));

    for (final p in map.props) {
      if (p.kind == PropKind.brazier && seen(p.at.x + 0.5, p.at.y + 0.3)) {
        if (_rnd.nextDouble() < dt * 7) _ember(p.at.x + 0.5, p.at.y + 0.25, 1);
      } else if (p.kind == PropKind.portal &&
          seen(p.at.x + 0.5, p.at.y.toDouble())) {
        if (_rnd.nextDouble() < dt * 10) {
          final a = _rnd.nextDouble() * math.pi * 2;
          particles.add(
            Particle(
              kind: ParticleKind.swirl,
              x: p.at.x + 0.5 + math.cos(a) * 0.9,
              y: p.at.y - 0.05 + math.sin(a) * 0.9,
              vx: -math.cos(a) * 0.9 - math.sin(a) * 0.9,
              vy: -math.sin(a) * 0.9 + math.cos(a) * 0.9,
              life: 0.9,
              size: 0.035,
              color: const Color(0xFFFFFFFF),
            ),
          );
        }
      }
    }
    for (final t in map.torches) {
      if (seen(t.x + 0.5, t.y + 0.5) && _rnd.nextDouble() < dt * 3) {
        _ember(t.x + 0.5, t.y + 0.45, 0.6);
      }
    }
    // Dust drifting through the lamp light.
    if (_rnd.nextDouble() < dt * 5) {
      particles.add(
        Particle(
          kind: ParticleKind.mote,
          x: player.pos.dx + 0.5 + (_rnd.nextDouble() - 0.5) * 6,
          y: player.pos.dy + 0.5 + (_rnd.nextDouble() - 0.5) * 5,
          vx: (_rnd.nextDouble() - 0.5) * 0.3,
          vy: -0.05 - _rnd.nextDouble() * 0.15,
          life: 3 + _rnd.nextDouble() * 2,
          size: 0.018 + _rnd.nextDouble() * 0.02,
          color: const Color(0xFFFFE2B0),
        ),
      );
    }
  }

  void _ember(double x, double y, double scale) {
    particles.add(
      Particle(
        kind: ParticleKind.ember,
        x: x + (_rnd.nextDouble() - 0.5) * 0.2,
        y: y,
        vx: (_rnd.nextDouble() - 0.5) * 0.4,
        vy: -0.6 - _rnd.nextDouble() * 0.9,
        life: (0.8 + _rnd.nextDouble() * 0.9) * scale,
        size: (0.018 + _rnd.nextDouble() * 0.025) * scale,
        color: _rnd.nextBool()
            ? const Color(0xFFFFB347)
            : const Color(0xFFFF6A2B),
      ),
    );
  }

  /// Moves the camera toward the player. [view] is the visible size in tiles.
  void follow(Size view, double dt) {
    double axis(double p, double span, int total) {
      if (span >= total) return (total - span) / 2;
      return (p + 0.5 - span / 2).clamp(0.0, total - span);
    }

    final goal = Offset(
      axis(player.pos.dx, view.width, DungeonMap.width),
      axis(player.pos.dy - 0.3, view.height, DungeonMap.height),
    );
    if (!motion || !_cameraPlaced) {
      camera = goal;
      _cameraPlaced = true;
      return;
    }
    final k = 1 - math.exp(-dt * 7);
    camera = Offset.lerp(camera, goal, k)!;
  }
}

double _easeInOutSine(double t) => -(math.cos(math.pi * t) - 1) / 2;
