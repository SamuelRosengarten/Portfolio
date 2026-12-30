import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart' show visibleForTesting;

import '../theme/palette.dart';
import 'dungeon_map.dart';

enum HeroClass { vanguard, arcanist, shadow }

enum ProjectileStyle { orb, bolt, dagger }

/// The knight. Position is where the feet are, in tile units.
/// A blessing taken between chambers. Each stacks up to [Boon.maxStacks]
/// times and lasts until the realm is left.
enum Boon {
  vitality,
  swiftness,
  quickstep,
  keenEdge,
  fury,
  bloodthirst,

  /// Blows set the enemy alight.
  emberBrand,

  /// A fallen enemy sends lightning on to those nearby.
  stormcall,

  /// Stones circle the hero and strike whatever they touch.
  wardstones;

  static const int maxStacks = 3;
}

/// What sets an elite foot soldier apart from the rest of its chamber.
enum Affix {
  none,

  /// Moves and strikes faster.
  swift,

  /// Tougher, and not knocked about.
  armoured,

  /// Bursts when it dies, hurting anyone close.
  volatile,
}

/// A volatile elite's last gasp: a circle that goes off after [fuse] seconds.
class Blast {
  Blast(this.x, this.y);

  static const double fuse = 0.7;
  static const double radius = 1.8;

  final double x;
  final double y;
  double timer = fuse;

  /// 0 when it is lit, 1 when it goes off.
  double get progress => (1 - timer / fuse).clamp(0.0, 1.0);
}

class Hero {
  static const int baseHp = 5;
  static const double radius = 0.28;

  HeroClass heroClass = HeroClass.vanguard;

  double x = 0;
  double y = 0;
  double vx = 0;
  double vy = 0;

  /// Where the next swing goes, in radians (0 is right, pi/2 is down).
  double aim = math.pi / 2;
  bool facingLeft = false;

  int hp = baseHp;

  /// Boons taken so far, and how many times each. They stay with the hero
  /// through every realm and the hub.
  final Map<Boon, int> boons = {};

  int stacks(Boon b) => boons[b] ?? 0;

  /// Experience from the fallen. The level, like the boons, stays with the
  /// hero through every realm.
  int level = 1;
  int xp = 0;
  static const int maxLevel = 12;

  /// Experience needed to go from [level] to the next.
  int get xpNeeded => 6 + level * 4;

  /// How full the experience bar is, 0 to 1.
  double get xpFraction =>
      level >= maxLevel ? 1.0 : (xp / xpNeeded).clamp(0.0, 1.0);

  /// A heart for every second level.
  int get maxHp => baseHp + stacks(Boon.vitality) + (level - 1) ~/ 2;

  /// Seconds of invulnerability left, and the red flash after a hit.
  double invuln = 0;
  double hurt = 0;

  double dashT = 0;
  double dashDur = 0.17;
  double dashCd = 0;
  double dashDx = 0;
  double dashDy = 0;

  /// The spear combo: which swing (0, 1 or 2), how long ago it began, how
  /// long it lasts, and when its blow lands.
  int combo = -1;
  double attackT = 99;
  double attackDur = 0;
  double hitAt = 0;
  bool hitDone = true;
  double comboWindow = 0;

  /// The shield bash.
  double bashT = 99;
  double bashCd = 0;
  bool bashHit = true;

  /// The burst meter, 0 to 100.
  double charge = 0;

  /// Seconds since the last ultimate.
  double ultT = 99;

  /// Which way the body is turned: toward the swing while fighting, along
  /// the run while moving, and left where it was when standing still.
  double face = math.pi / 2;

  /// Walk cycle, advanced by distance travelled.
  double walk = 0;

  /// Clears what belongs to a single moment (a swing, a dash, a hit) and
  /// heals, for stepping into a new level. Boons and class are kept.
  void settle() {
    hp = maxHp;
    vx = 0;
    vy = 0;
    invuln = 0;
    hurt = 0;
    dashT = 0;
    dashCd = 0;
    bashT = 99;
    bashCd = 0;
    attackT = 99;
    combo = -1;
    comboWindow = 0;
    hitDone = true;
    ultT = 99;
  }

  bool get dashing => dashT > 0;
  bool get attacking => attackT < attackDur;
  bool get bashing => bashT < DungeonEngine.bashDur;
  double get speed => math.sqrt(vx * vx + vy * vy);
}

enum EnemyState {
  spawning,
  wander,
  chase,
  windup,
  lunge,
  recover,
  charge,
  dead,
}

class Enemy {
  Enemy(
    this.kind,
    this.x,
    this.y, {
    required this.maxHp,
    this.passive = false,
    this.dummy = false,
  }) : hp = maxHp,
       homeX = x,
       homeY = y;

  final EnemyKind kind;
  double x;
  double y;
  double vx = 0;
  double vy = 0;
  final double homeX;
  final double homeY;

  int hp;
  final int maxHp;

  /// Harmless: the hub's inkblots only wander about waiting to be squashed.
  final bool passive;

  /// Practice dummy in the hub: absorbs combos and resets instead of dying.
  final bool dummy;

  EnemyState state = EnemyState.spawning;
  double timer = 0.7;

  /// How long the current wind-up or charge lasts, for drawing its progress.
  double dur = 1;
  double cooldown = 0.6;
  double stun = 0;
  double flash = 0;
  double dying = 0;
  double age = 0;
  double phase = 0;
  bool facingLeft = false;

  /// The direction locked in at the start of a wind-up.
  double aimX = 0;
  double aimY = 1;

  bool hitPlayer = false;
  bool summoned = false;

  /// Which way the body is turned, in radians.
  double face = math.pi / 2;

  /// How fast it moved on its last step, in tiles a second.
  double moving = 0;
  int volley = 0;
  double volleyCd = 5;

  /// Remaining time during which hitting a wall from a shield bash causes a
  /// wall-slam.
  double bashKnock = 0;

  /// Whether the boss has already been stopped at half health.
  bool halfShown = false;

  /// Elites carry one of these; everything else is [Affix.none].
  Affix affix = Affix.none;
  bool get elite => affix != Affix.none;

  /// Seconds of burning left, and the time to its next scorch.
  double burn = 0;
  double burnTick = 0;

  /// Time before the circling stones can strike this enemy again.
  double orbitCd = 0;

  /// Hit-recoil spring angle for the training dummy.
  double wobble = 0;

  /// Which chamber woke it, or -1.
  int chamber = -1;

  bool get alive => hp > 0;
  bool get boss => kind == EnemyKind.boss;
  bool get hostile => alive && state != EnemyState.spawning;

  double get radius => switch (kind) {
    EnemyKind.boss => 0.6,
    EnemyKind.sentinel => 0.4,
    EnemyKind.wisp => 0.3,
    EnemyKind.inkblot => 0.32,
  };

  /// 0 to 1 over the spawn-in.
  double get appear =>
      state == EnemyState.spawning ? (1 - timer / 0.7).clamp(0.0, 1.0) : 1.0;
}

class Projectile {
  Projectile(
    this.x,
    this.y,
    this.vx,
    this.vy, {
    this.friendly = false,
    this.damage = 1,
    this.color = const Color(0xFFB7A6FF),
    this.style = ProjectileStyle.orb,
    this.piercing = false,
    this.life = 4,
  }) : angle = math.atan2(vy, vx);

  double x;
  double y;
  double vx;
  double vy;
  double life;
  double age = 0;
  double angle;
  bool friendly;
  int damage;
  Color color;
  final ProjectileStyle style;
  final bool piercing;
  final Set<Enemy> hitEnemies = {};
  static const double radius = 0.16;
}

enum PickupKind { coin, heart }

class Pickup {
  Pickup(
    this.kind,
    this.x,
    this.y, {
    this.fixed = false,
    this.vx = 0,
    this.vy = 0,
  }) : age = 0;

  final PickupKind kind;
  double x;
  double y;
  double vx;
  double vy;
  double age;

  /// Lying where the level put it, rather than dropped by an enemy.
  final bool fixed;
}

enum FxKind {
  slash,
  thrust,
  crossSlash,
  bash,
  arcanePulse,
  nova,
  ring,
  ghost,
  slam,

  /// A bolt from (x, y) to ([Fx.toX], [Fx.toY]).
  lightning,
}

/// A short-lived picture: a slash, a shockwave, a dash afterimage.
class Fx {
  Fx(
    this.kind,
    this.x,
    this.y, {
    this.angle = 0,
    this.life = 0.25,
    this.size = 1.7,
    this.spread = 1.2,
    this.flip = false,
    this.color = const Color(0xFFFFE9B0),
    this.ghostClass = HeroClass.vanguard,
    this.toX = 0,
    this.toY = 0,
  }) : max = life;

  final FxKind kind;
  final double x;
  final double y;
  final double angle;
  double life;
  final double max;
  final double size;
  final double spread;
  final bool flip;
  final Color color;
  final HeroClass ghostClass;

  /// Where a lightning bolt ends.
  final double toX;
  final double toY;

  /// Whether this blast has already scorched the floor.
  bool scorched = false;

  /// 0 when it starts, 1 when it is gone.
  double get t => (1 - life / max).clamp(0.0, 1.0);
}

/// A mark left on the floor: blood where something was hurt, soot where a
/// blast landed. Fades away after [life] seconds.
class Decal {
  Decal(this.x, this.y, this.size, {this.scorch = false, this.variant = 0});

  static const double life = 24;
  static const int cap = 70;

  final double x;
  final double y;
  final double size;
  final bool scorch;
  final int variant;
  double age = 0;
}

enum ParticleKind { ember, spark, ink, sparkle, mote, swirl, dust }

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

/// Floating combat number or callout (`SLAM!`, `REFLECT!`).
class PopText {
  PopText(
    this.text,
    this.x,
    this.y, {
    required this.color,
    this.vx = 0,
    this.vy = -1.6,
    this.scale = 1.0,
    this.life = 0.75,
  }) : max = life;

  final String text;
  double x;
  double y;
  double vx;
  double vy;
  final Color color;
  final double scale;
  double life;
  final double max;

  double get fade => (life / max).clamp(0.0, 1.0);
}

/// The whole running game for one level, without any widgets: the knight,
/// the enemies, the pickups and the particles. `DungeonView` drives it with a
/// ticker and paints it; the tests drive it directly.
class DungeonEngine {
  DungeonEngine({
    LevelMap? level,
    this.motion = true,
    Set<World>? cleared,
    int seed = 5,
    Hero? hero,
  }) : map = level ?? Levels.hub,
       cleared = cleared ?? {},
       player = hero ?? Hero(),
       _rnd = math.Random(seed) {
    player
      ..settle()
      ..x = map.spawn.dx
      ..y = map.spawn.dy;
    for (final c in map.coins) {
      pickups.add(Pickup(PickupKind.coin, c.x + 0.5, c.y + 0.6, fixed: true));
    }
    coinsTotal = pickups.length;
    for (final s in map.critters) {
      enemies.add(
        Enemy(s.kind, s.x, s.y, maxHp: 1, passive: true)
          ..state = EnemyState.wander
          ..timer = 0.5 + _rnd.nextDouble() * 2
          ..phase = _rnd.nextDouble() * 6,
      );
    }
    crittersTotal = enemies.length;
    if (map.dummy != null) {
      enemies.add(
        Enemy(
            EnemyKind.inkblot,
            map.dummy!.dx,
            map.dummy!.dy,
            maxHp: 8,
            dummy: true,
          )
          ..state = EnemyState.wander
          ..timer = 0,
      );
    }
    _chamberDone = List.filled(map.chambers.length, false);
    wisp = Offset(player.x - 0.8, player.y - 1.5);
  }

  final LevelMap map;

  /// The realms beaten so far. Shared with whoever owns the run.
  final Set<World> cleared;

  /// The knight. One [Hero] can be handed from level to level, so the boons
  /// taken in one realm stay on the character in the next.
  final Hero player;
  final List<Enemy> enemies = [];
  final List<Projectile> projectiles = [];
  final List<Pickup> pickups = [];
  final List<Fx> fx = [];
  final List<Blast> blasts = [];
  final List<Particle> particles = [];
  final List<PopText> pops = [];
  final math.Random _rnd;

  /// When false (reduced motion) there is no shake, hit-stop, flash or
  /// particles and the camera jumps. The fight itself still runs.
  bool motion;

  /// Frozen while the dialogue or the pause menu is up.
  bool paused = false;

  final List<Decal> decals = [];

  void _mark(double x, double y, double size, {bool scorch = false}) {
    if (!motion) return;
    decals.add(Decal(x, y, size, scorch: scorch, variant: _rnd.nextInt(4)));
    if (decals.length > Decal.cap) decals.removeAt(0);
  }

  /// A short camera punch-in after a heavy blow, 0 to 1, for the painter.
  double punch = 0;

  /// Seconds of slow motion left and how fast time runs during it.
  double slow = 0;
  double slowScale = 1;

  /// The hero shrugs off every blow. Only the screenshot lab sets this.
  bool immortal = false;

  /// Jumps to chamber [i], counting the ones before it as cleared.
  void skipToChamber(int i) {
    if (i < 0 || i >= map.chambers.length) return;
    for (var k = 0; k < i; k++) {
      _chamberDone[k] = true;
    }
    enemies.removeWhere((e) => !e.dummy && !e.passive && e.chamber != i);
    active = -1;
    final c = map.chambers[i].area.center;
    player
      ..x = c.dx
      ..y = c.dy + 1.5
      ..vx = 0
      ..vy = 0;
    _camSnap = true;
  }

  static const double bashDur = 0.34;

  /// How long a fallen enemy lies on the floor before it is cleared away.
  static const double corpseTime = 1.6;
  static const double _dashSpeed = 15.5;
  static const double _dashTime = 0.17;
  static const double dashCooldown = 0.85;
  static const double bashCooldown = 2.6;

  /// Quickstep takes a fifth off the dash and skill cooldowns per stack.
  double get _cooldownScale => 1 - 0.2 * player.stacks(Boon.quickstep);

  double get activeDashCooldown =>
      _cooldownScale *
      switch (player.heroClass) {
        HeroClass.vanguard => 0.85,
        HeroClass.arcanist => 1.0,
        HeroClass.shadow => 0.62,
      };

  double get activeBashCooldown =>
      _cooldownScale *
      switch (player.heroClass) {
        HeroClass.vanguard => 2.4,
        HeroClass.arcanist => 2.6,
        HeroClass.shadow => 1.8,
      };

  double get moveSpeed =>
      (1 + 0.1 * player.stacks(Boon.swiftness) + 0.012 * (player.level - 1)) *
      switch (player.heroClass) {
        HeroClass.vanguard => 5.0,
        HeroClass.arcanist => 4.85,
        HeroClass.shadow => 5.65,
      };

  /// The chance a heart drops from a fallen enemy.
  double get heartChance => 0.14 + 0.12 * player.stacks(Boon.bloodthirst);

  /// The chance one of the hero's blows lands a critical, adding one damage.
  double get critChance =>
      0.2 * player.stacks(Boon.keenEdge) + 0.015 * (player.level - 1);

  /// How far the circling stones have turned, in radians.
  double orbitAngle = 0;

  static const double orbitRadius = 1.25;

  /// Where each of the hero's circling stones is, in tile units.
  List<Offset> get orbs {
    final n = player.stacks(Boon.wardstones);
    return [
      for (var i = 0; i < n; i++)
        Offset(
          player.x + math.cos(orbitAngle + i * 2 * math.pi / n) * orbitRadius,
          player.y -
              0.5 +
              math.sin(orbitAngle + i * 2 * math.pi / n) * orbitRadius * 0.7,
        ),
    ];
  }

  bool _chaining = false;

  /// Up to [n] different boons that can still be taken, in random order.
  List<Boon> rollBoons([int n = 3, math.Random? rnd]) {
    final open = [
      for (final b in Boon.values)
        if (player.stacks(b) < Boon.maxStacks) b,
    ]..shuffle(rnd ?? _rnd);
    return open.take(n).toList();
  }

  /// Takes a boon: stacks it and shows it on the hero.
  void takeBoon(Boon b) {
    final p = player;
    if (p.stacks(b) >= Boon.maxStacks) return;
    p.boons[b] = p.stacks(b) + 1;
    if (b == Boon.vitality) p.hp = p.maxHp;
    p
      ..dashCd = math.min(p.dashCd, activeDashCooldown)
      ..bashCd = math.min(p.bashCd, activeBashCooldown);
    _burst(p.x, p.y - 0.5, ParticleKind.sparkle, const Color(0xFFFFD55A), 24);
    fx.add(
      Fx(
        FxKind.ring,
        p.x,
        p.y,
        life: 0.5,
        size: 1.8,
        color: const Color(0xFFFFD55A),
      ),
    );
  }

  /// Switches the knight's combat class and weapons on the fly.
  void setHeroClass(HeroClass cls) {
    final p = player;
    if (dead || p.heroClass == cls) return;
    p
      ..heroClass = cls
      ..attackT = 99
      ..bashT = 99
      ..combo = -1
      ..comboWindow = 0
      ..dashCd = math.min(p.dashCd, activeDashCooldown)
      ..bashCd = math.min(p.bashCd, activeBashCooldown);
    final color = switch (cls) {
      HeroClass.vanguard => const Color(0xFFFFE9B0),
      HeroClass.arcanist => const Color(0xFF5CC8FF),
      HeroClass.shadow => const Color(0xFF4ADE9F),
    };
    fx.add(Fx(FxKind.ring, p.x, p.y, life: 0.35, size: 1.35, color: color));
    _burst(p.x, p.y - 0.5, ParticleKind.sparkle, color, 14);
  }

  double time = 0;

  /// Time spent in this level, for the results card.
  double elapsed = 0;

  final Set<Dir> held = {};
  bool attackHeld = false;
  bool _buffered = false;

  /// Where the pointer is, in tile units, or null for keyboard play.
  Offset? aimPoint;

  double shake = 0;
  double hitStop = 0;
  double _useCd = 0;
  double _evadeCd = 0;

  bool chestOpen = false;

  /// The floating lamp that follows the knight, in tile units.
  late Offset wisp;

  /// The top-left of the camera, in tile units.
  Offset camera = Offset.zero;
  bool _cameraPlaced = false;

  // Realm progress -------------------------------------------------------------

  late final List<bool> _chamberDone;

  /// The chamber that is awake right now, or -1.
  int active = -1;

  /// The doors' progress, 0 open to 1 shut, and whose doors they are.
  double gate = 0;
  int gateChamber = -1;

  /// For the minimap: hub rooms and realm chambers the knight has seen.
  final Set<Room> discovered = {Room.hall};
  final Set<int> seenChambers = {};
  bool get gatesClosed => active >= 0;

  /// True once every chamber is clear and the exit is open.
  bool realmCleared = false;
  bool get exitActive => realmCleared;

  int kills = 0;
  int hitsTaken = 0;
  int deaths = 0;
  double deadT = 0;
  bool get dead => player.hp <= 0;

  /// Consecutive hostile hits landed without getting hit or timing out.
  int streak = 0;
  double streakT = 0;

  /// Where to go next in a realm when between fights.
  Offset? get objectiveTarget {
    if (map.isHub || active >= 0) return null;
    if (realmCleared) return map.exit?.center;
    for (var i = 0; i < map.chambers.length; i++) {
      if (!_chamberDone[i]) return map.chambers[i].area.center;
    }
    return null;
  }

  // Hub counters ---------------------------------------------------------------

  int coinsTotal = 0;
  int coinsFound = 0;
  int crittersTotal = 0;

  int get bugsTotal => crittersTotal;
  int get bugsSquashed => enemies.where((e) => e.passive && !e.alive).length;

  bool get hubCoinsDone => coinsTotal > 0 && coinsFound >= coinsTotal;

  /// Whether the portal to [w] has been unsealed: the first realm always is,
  /// the others once the one before has been cleared.
  bool unlocked(World w) =>
      w.index == 0 || cleared.contains(World.values[w.index - 1]);

  // Callbacks ------------------------------------------------------------------

  void Function(Prop prop)? onUse;
  void Function(Prop prop)? onLocked;
  void Function(int chamber)? onChamberStart;
  void Function(int chamber)? onChamberClear;
  void Function()? onRealmClear;

  /// The realm's boss has just dropped to half health, once per boss.
  void Function(Enemy boss)? onBossHalf;
  void Function(Enemy e)? onKill;

  /// The hero has just reached [level].
  void Function(int level)? onLevelUp;
  void Function()? onCoin;
  void Function()? onHurt;
  void Function()? onDeath;
  void Function()? onRespawn;

  // Queries --------------------------------------------------------------------

  Cell get playerCell => Cell(player.x.floor(), player.y.floor());

  Room get room => map.roomAt(playerCell);

  int get chamberHere => map.chamberAt(playerCell);

  int get enemiesLeft =>
      enemies.where((e) => !e.passive && !e.dummy && e.alive).length;

  int get chamberCount => map.chambers.length;
  int get chambersCleared => _chamberDone.where((d) => d).length;
  bool chamberDone(int i) => _chamberDone[i];

  Enemy? get boss {
    for (final e in enemies) {
      if (e.boss && e.alive) return e;
    }
    return null;
  }

  /// True while something is still moving because of the player, so the
  /// ticker has to keep running even without motion.
  bool get busy =>
      paused == false &&
      (player.speed > 0.05 ||
          held.isNotEmpty ||
          attackHeld ||
          player.attacking ||
          player.bashing ||
          player.dashing ||
          dead ||
          shake > 0 ||
          projectiles.isNotEmpty ||
          fx.isNotEmpty ||
          pops.isNotEmpty ||
          enemies.any(
            (e) => (!e.passive && !e.dummy && e.alive) || e.speed > 0.05,
          ) ||
          pickups.any((p) => !p.fixed));

  bool _gateClosed(Cell c) {
    if (active < 0) return false;
    return map.chambers[active].gates.contains(c);
  }

  bool _solid(int x, int y) {
    final c = Cell(x, y);
    if (!map.isFloor(c)) return true;
    if (map.propAt(c) != null) return true;
    return _gateClosed(c);
  }

  /// Pushes a circle out of any wall, prop or closed door.
  Offset _resolve(double x, double y, double r) {
    for (var iter = 0; iter < 3; iter++) {
      var moved = false;
      final cx = x.floor();
      final cy = y.floor();
      for (var j = cy - 1; j <= cy + 1; j++) {
        for (var i = cx - 1; i <= cx + 1; i++) {
          if (!_solid(i, j)) continue;
          final nx = x.clamp(i.toDouble(), i + 1.0);
          final ny = y.clamp(j.toDouble(), j + 1.0);
          final dx = x - nx;
          final dy = y - ny;
          final d2 = dx * dx + dy * dy;
          if (d2 >= r * r) continue;
          if (d2 > 1e-9) {
            final d = math.sqrt(d2);
            x += dx / d * (r - d);
            y += dy / d * (r - d);
          } else {
            final l = x - i;
            final rr = i + 1 - x;
            final t = y - j;
            final b = j + 1 - y;
            final m = math.min(math.min(l, rr), math.min(t, b));
            if (m == l) {
              x = i - r;
            } else if (m == rr) {
              x = i + 1 + r;
            } else if (m == t) {
              y = j - r;
            } else {
              y = j + 1 + r;
            }
          }
          moved = true;
        }
      }
      if (!moved) break;
    }
    return Offset(x, y);
  }

  /// Moves a circle by (dx, dy) in small steps so nothing tunnels through a
  /// wall, sliding along whatever it runs into.
  Offset _slide(double x, double y, double dx, double dy, double r) {
    final steps = math.max(1, (math.max(dx.abs(), dy.abs()) / 0.18).ceil());
    final sx = dx / steps;
    final sy = dy / steps;
    for (var i = 0; i < steps; i++) {
      final o = _resolve(x + sx, y + sy, r);
      x = o.dx;
      y = o.dy;
    }
    return Offset(x, y);
  }

  // Input ----------------------------------------------------------------------

  void press(Dir d) => held.add(d);
  void release(Dir d) => held.remove(d);
  void releaseAll() {
    held.clear();
    attackHeld = false;
  }

  /// Points the knight's attacks at a spot in tile units. The point is
  /// where the pointer is on the sprites, so it is lowered to foot level.
  void aimAt(Offset? worldPoint) {
    aimPoint = worldPoint == null ? null : worldPoint + const Offset(0, 0.45);
  }

  Offset get _input {
    var x = 0.0;
    var y = 0.0;
    if (held.contains(Dir.left)) x -= 1;
    if (held.contains(Dir.right)) x += 1;
    if (held.contains(Dir.up)) y -= 1;
    if (held.contains(Dir.down)) y += 1;
    if (x != 0 && y != 0) {
      x *= math.sqrt1_2;
      y *= math.sqrt1_2;
    }
    return Offset(x, y);
  }

  void _updateAim() {
    final p = player;
    final a = aimPoint;
    if (a != null) {
      final dx = a.dx - p.x;
      final dy = a.dy - p.y;
      if (dx * dx + dy * dy > 0.04) p.aim = math.atan2(dy, dx);
    } else {
      final i = _input;
      if (i != Offset.zero) p.aim = math.atan2(i.dy, i.dx);
    }
  }

  // Abilities --------------------------------------------------------------------

  /// Class primary attack: three-hit combo. Pressing again during a swing queues
  /// the next one. Attacking mid-dash turns into a combo-3 finisher.
  void attack() {
    final p = player;
    if (dead || paused || p.bashing) return;
    final dashStrike = p.dashing;
    if (dashStrike) {
      p.dashT = 0;
      p.attackT = 99;
    } else if (p.attacking) {
      _buffered = true;
      return;
    }
    _updateAim();
    final cont = p.comboWindow > 0;
    p.combo = dashStrike ? 2 : (cont ? (p.combo + 1) % 3 : 0);
    p
      ..hitDone = false
      ..comboWindow = 0
      ..facingLeft = math.cos(p.aim) < 0;

    switch (p.heroClass) {
      case HeroClass.vanguard:
        p
          ..attackT = 0
          ..attackDur = p.combo == 2 ? 0.44 : 0.3
          ..hitAt = dashStrike ? 0.08 : (p.combo == 2 ? 0.15 : 0.07);
        final lunge = dashStrike ? 12.0 : (p.combo == 2 ? 9.0 : 4.5);
        p.vx += math.cos(p.aim) * lunge;
        p.vy += math.sin(p.aim) * lunge;
        if (p.combo == 2) {
          fx.add(
            Fx(
              FxKind.thrust,
              p.x,
              p.y,
              angle: p.aim,
              life: 0.26,
              size: dashStrike ? 2.85 : 2.5,
              spread: 0.5,
              color: dashStrike
                  ? const Color(0xFFBFE3FF)
                  : const Color(0xFFFFE9B0),
            ),
          );
        } else {
          fx.add(
            Fx(
              FxKind.slash,
              p.x,
              p.y,
              angle: p.aim,
              life: 0.22,
              size: 1.85,
              spread: 1.3,
              flip: p.combo == 1,
            ),
          );
        }
      case HeroClass.arcanist:
        p
          ..attackT = 0
          ..attackDur = p.combo == 2 ? 0.38 : 0.25
          ..hitAt = 0.05;
        p.vx += math.cos(p.aim) * 1.2;
        p.vy += math.sin(p.aim) * 1.2;
        fx.add(
          Fx(
            FxKind.arcanePulse,
            p.x + math.cos(p.aim) * 0.45,
            p.y + math.sin(p.aim) * 0.3,
            life: 0.22,
            size: p.combo == 2 ? 0.95 : 0.6,
            color: p.combo == 2
                ? const Color(0xFFFFE9B0)
                : const Color(0xFF5CC8FF),
          ),
        );
      case HeroClass.shadow:
        p
          ..attackT = 0
          ..attackDur = p.combo == 2 ? 0.34 : 0.21
          ..hitAt = dashStrike ? 0.06 : (p.combo == 2 ? 0.09 : 0.05);
        final lunge = dashStrike ? 13.0 : (p.combo == 2 ? 10.5 : 5.5);
        p.vx += math.cos(p.aim) * lunge;
        p.vy += math.sin(p.aim) * lunge;
        if (p.combo == 2) {
          fx.add(
            Fx(
              FxKind.crossSlash,
              p.x,
              p.y,
              angle: p.aim,
              life: 0.24,
              size: dashStrike ? 2.35 : 2.1,
              spread: 1.1,
              color: const Color(0xFF4ADE9F),
            ),
          );
        } else {
          fx.add(
            Fx(
              FxKind.slash,
              p.x,
              p.y,
              angle: p.aim,
              life: 0.18,
              size: 1.65,
              spread: 1.2,
              flip: p.combo == 1,
              color: const Color(0xFF4ADE9F),
            ),
          );
        }
    }
  }

  void _swingHit() {
    final p = player;
    p.hitDone = true;
    final heavy = p.combo == 2;
    switch (p.heroClass) {
      case HeroClass.vanguard:
        final range = heavy ? 2.5 : 1.85;
        final half = heavy ? 0.5 : 1.25;
        final dmg = heavy ? 2 : 1;
        var hit = 0;
        for (final e in enemies) {
          if (!e.alive || e.state == EnemyState.spawning) continue;
          if (_inCone(p.x, p.y, p.aim, range + e.radius * 0.4, half, e)) {
            final a = math.atan2(e.y - p.y, e.x - p.x);
            _damageEnemy(
              e,
              dmg,
              math.cos(a),
              math.sin(a),
              heavy ? 11 : 6.5,
              piercing: heavy,
            );
            hit++;
          }
        }
        for (final q in projectiles) {
          if (!q.friendly &&
              _pointInCone(p.x, p.y, p.aim, range, half + 0.3, q.x, q.y)) {
            _reflect(q);
            hit++;
          }
        }
        if (hit > 0 && motion) {
          hitStop = heavy ? 0.085 : 0.05;
          shake = math.max(shake, heavy ? 0.1 : 0.04);
        }
      case HeroClass.arcanist:
        final ox = p.x + math.cos(p.aim) * 0.45;
        final oy = p.y - 0.15 + math.sin(p.aim) * 0.35;
        final speed = heavy ? 13.5 : 11.5;
        final color = heavy ? const Color(0xFFFFE9B0) : const Color(0xFF5CC8FF);
        projectiles.add(
          Projectile(
            ox,
            oy,
            math.cos(p.aim) * speed,
            math.sin(p.aim) * speed,
            friendly: true,
            damage: heavy ? 2 : 1,
            color: color,
            style: ProjectileStyle.bolt,
            piercing: heavy,
            life: 2.2,
          ),
        );
        // Close-range staff pulse reflects shots right in front of the mage.
        for (final q in projectiles) {
          if (!q.friendly &&
              _pointInCone(p.x, p.y, p.aim, 1.25, 1.2, q.x, q.y)) {
            _reflect(q);
          }
        }
        if (heavy && motion) shake = math.max(shake, 0.05);
      case HeroClass.shadow:
        final range = heavy ? 2.15 : 1.75;
        final half = heavy ? 1.05 : 1.25;
        final dmg = heavy ? 2 : 1;
        var hit = 0;
        for (final e in enemies) {
          if (!e.alive || e.state == EnemyState.spawning) continue;
          if (_inCone(p.x, p.y, p.aim, range + e.radius * 0.4, half, e)) {
            final a = math.atan2(e.y - p.y, e.x - p.x);
            _damageEnemy(
              e,
              dmg,
              math.cos(a),
              math.sin(a),
              heavy ? 8.5 : 5.0,
              piercing: heavy,
            );
            hit++;
          }
        }
        for (final q in projectiles) {
          if (!q.friendly &&
              _pointInCone(p.x, p.y, p.aim, range, half + 0.3, q.x, q.y)) {
            _reflect(q);
            hit++;
          }
        }
        if (hit > 0 && motion) {
          hitStop = heavy ? 0.065 : 0.035;
          shake = math.max(shake, heavy ? 0.08 : 0.03);
        }
    }
  }

  bool _inCone(
    double ox,
    double oy,
    double aim,
    double range,
    double half,
    Enemy e,
  ) {
    final dx = e.x - ox;
    final dy = e.y - oy;
    final d = math.sqrt(dx * dx + dy * dy);
    if (d - e.radius > range) return false;
    if (d < 0.7) return true;
    var da = (math.atan2(dy, dx) - aim).abs();
    if (da > math.pi) da = 2 * math.pi - da;
    // Bigger bodies are easier to catch on the edge of the arc.
    return da <= half + math.atan2(e.radius, d);
  }

  bool _pointInCone(
    double ox,
    double oy,
    double aim,
    double range,
    double half,
    double px,
    double py,
  ) {
    final dx = px - ox;
    final dy = py - oy;
    final d = math.sqrt(dx * dx + dy * dy);
    if (d > range) return false;
    if (d < 0.5) return true;
    var da = (math.atan2(dy, dx) - aim).abs();
    if (da > math.pi) da = 2 * math.pi - da;
    return da <= half;
  }

  /// Knocks a shot back the way it came, now on the knight's side.
  void _reflect(Projectile q) {
    final s = math.sqrt(q.vx * q.vx + q.vy * q.vy) * 1.5;
    final a = player.aim;
    q
      ..vx = math.cos(a) * s
      ..vy = math.sin(a) * s
      ..angle = a
      ..friendly = true
      ..damage = 2
      ..color = const Color(0xFFFFE9B0)
      ..life = 3;
    player.charge = math.min(100, player.charge + 8);
    _burst(q.x, q.y, ParticleKind.spark, const Color(0xFFFFE9B0), 8);
    _pop('REFLECT!', q.x, q.y - 0.3, const Color(0xFF9FD8FF), scale: 1.1);
  }

  /// Class movement skill: Vanguard Aegis Dash, Arcanist Phase Blink, or
  /// Shadow Step.
  void dash() {
    final p = player;
    if (dead || paused || p.dashing || p.dashCd > 0) return;
    var i = _input;
    if (i == Offset.zero) {
      _updateAim();
      i = Offset(math.cos(p.aim), math.sin(p.aim));
    }
    if (i.dx.abs() > 0.1) p.facingLeft = i.dx < 0;

    if (p.heroClass == HeroClass.arcanist) {
      // Phase Blink: instant spatial warp across hazards without wall tunneling.
      fx.add(
        Fx(
          FxKind.arcanePulse,
          p.x,
          p.y,
          life: 0.3,
          size: 0.95,
          color: const Color(0xFF5CC8FF),
        ),
      );
      _burst(p.x, p.y - 0.4, ParticleKind.swirl, const Color(0xFF5CC8FF), 12);
      final dest = _slide(p.x, p.y, i.dx * 2.75, i.dy * 2.75, Hero.radius);
      p
        ..x = dest.dx
        ..y = dest.dy
        ..vx = 0
        ..vy = 0
        ..dashT = 0.10
        ..dashDur = 0.10
        ..dashCd = activeDashCooldown
        ..dashDx = 0
        ..dashDy = 0
        ..invuln = math.max(p.invuln, 0.28);
      fx.add(
        Fx(
          FxKind.arcanePulse,
          p.x,
          p.y,
          life: 0.34,
          size: 1.15,
          color: const Color(0xFFBFE3FF),
        ),
      );
      _burst(p.x, p.y - 0.4, ParticleKind.sparkle, const Color(0xFF5CC8FF), 12);
      return;
    }

    final isShadow = p.heroClass == HeroClass.shadow;
    final dur = isShadow ? 0.18 : _dashTime;
    final ringColor = isShadow
        ? const Color(0xFF4ADE9F)
        : const Color(0xFFBFE3FF);
    p
      ..dashT = dur
      ..dashDur = dur
      ..dashCd = activeDashCooldown
      ..dashDx = i.dx
      ..dashDy = i.dy
      ..invuln = math.max(p.invuln, dur + 0.1);
    fx.add(Fx(FxKind.ring, p.x, p.y, life: 0.3, size: 1.1, color: ringColor));
    _burst(p.x, p.y, ParticleKind.mote, ringColor, 8);
  }

  /// Class secondary skill: Vanguard Shield Bash, Arcanist Repulse Wave, or
  /// Shadow Fan of Knives.
  void bash() {
    final p = player;
    if (dead || paused || p.dashing || p.bashing || p.bashCd > 0) return;
    _updateAim();
    p
      ..bashT = 0
      ..bashHit = false
      ..bashCd = activeBashCooldown
      ..attackT = 99
      ..facingLeft = math.cos(p.aim) < 0
      ..invuln = math.max(
        p.invuln,
        p.heroClass == HeroClass.vanguard ? bashDur : 0.22,
      );

    switch (p.heroClass) {
      case HeroClass.vanguard:
        p.vx += math.cos(p.aim) * 6;
        p.vy += math.sin(p.aim) * 6;
        fx.add(
          Fx(
            FxKind.bash,
            p.x,
            p.y,
            angle: p.aim,
            life: 0.3,
            size: 2.0,
            spread: 1.0,
            color: const Color(0xFF9FD8FF),
          ),
        );
      case HeroClass.arcanist:
        fx.add(
          Fx(
            FxKind.arcanePulse,
            p.x,
            p.y,
            life: 0.36,
            size: 2.45,
            color: const Color(0xFF5CC8FF),
          ),
        );
      case HeroClass.shadow:
        // Agile slight back-hop as blades fan out.
        p.vx -= math.cos(p.aim) * 3.5;
        p.vy -= math.sin(p.aim) * 3.5;
        fx.add(
          Fx(
            FxKind.slash,
            p.x,
            p.y,
            angle: p.aim,
            life: 0.2,
            size: 1.5,
            spread: 1.1,
            color: const Color(0xFF4ADE9F),
          ),
        );
    }
  }

  void _bashHit() {
    final p = player;
    p.bashHit = true;
    var hit = 0;
    switch (p.heroClass) {
      case HeroClass.vanguard:
        for (final e in enemies) {
          if (!e.alive || e.state == EnemyState.spawning) continue;
          if (_inCone(p.x, p.y, p.aim, 2.0 + e.radius * 0.4, 1.0, e)) {
            final a = math.atan2(e.y - p.y, e.x - p.x);
            e.bashKnock = 0.45;
            _damageEnemy(
              e,
              1,
              math.cos(a),
              math.sin(a),
              13,
              stun: e.boss ? 0.6 : 2.0,
              piercing: true,
            );
            hit++;
          }
        }
        for (final q in projectiles) {
          if (!q.friendly &&
              _pointInCone(p.x, p.y, p.aim, 2.2, 1.3, q.x, q.y)) {
            _reflect(q);
            hit++;
          }
        }
      case HeroClass.arcanist:
        const radius = 2.45;
        for (final e in enemies) {
          if (!e.alive || e.state == EnemyState.spawning) continue;
          final dx = e.x - p.x;
          final dy = e.y - p.y;
          final d = math.sqrt(dx * dx + dy * dy);
          if (d - e.radius > radius) continue;
          final a = math.atan2(dy, dx);
          e.bashKnock = 0.45;
          _damageEnemy(
            e,
            1,
            math.cos(a),
            math.sin(a),
            12,
            stun: e.boss ? 0.5 : 1.7,
            piercing: true,
          );
          hit++;
        }
        for (final q in projectiles) {
          if (q.friendly) continue;
          final dx = q.x - p.x;
          final dy = q.y - p.y;
          if (dx * dx + dy * dy <= 2.6 * 2.6) {
            final s = math.sqrt(q.vx * q.vx + q.vy * q.vy) * 1.4;
            final a = math.atan2(dy, dx);
            q
              ..vx = math.cos(a) * s
              ..vy = math.sin(a) * s
              ..angle = a
              ..friendly = true
              ..damage = 2
              ..color = const Color(0xFF5CC8FF)
              ..life = 3;
            p.charge = math.min(100, p.charge + 8);
            _pop('REFLECT!', q.x, q.y - 0.3, const Color(0xFF5CC8FF));
            hit++;
          }
        }
      case HeroClass.shadow:
        for (final off in [-0.2, 0.0, 0.2]) {
          final a = p.aim + off;
          projectiles.add(
            Projectile(
              p.x + math.cos(a) * 0.35,
              p.y - 0.15 + math.sin(a) * 0.25,
              math.cos(a) * 12.5,
              math.sin(a) * 12.5,
              friendly: true,
              damage: 1,
              color: const Color(0xFF4ADE9F),
              style: ProjectileStyle.dagger,
              piercing: true,
              life: 1.4,
            ),
          );
        }
        for (final q in projectiles) {
          if (!q.friendly &&
              _pointInCone(p.x, p.y, p.aim, 1.5, 1.1, q.x, q.y)) {
            _reflect(q);
            hit++;
          }
        }
    }
    if (motion) {
      shake = math.max(shake, hit > 0 ? 0.14 : 0.05);
      if (hit > 0) hitStop = 0.07;
    }
  }

  /// Class burst ultimate: Vanguard Dawn Burst, Arcanist Starfall, or Shadow
  /// Tempest Dance. Needs a full meter (100).
  bool nova() {
    final p = player;
    if (dead || paused || p.charge < 100) return false;
    p
      ..charge = 0
      ..ultT = 0
      ..face = p.aim
      ..invuln = math.max(p.invuln, 0.7);

    switch (p.heroClass) {
      case HeroClass.vanguard:
        const range = 4.3;
        for (final e in enemies) {
          if (!e.alive || e.state == EnemyState.spawning) continue;
          final dx = e.x - p.x;
          final dy = e.y - p.y;
          final d = math.sqrt(dx * dx + dy * dy);
          if (d - e.radius > range) continue;
          final a = math.atan2(dy, dx);
          _damageEnemy(
            e,
            3,
            math.cos(a),
            math.sin(a),
            10,
            stun: 1.2,
            charge: false,
            piercing: true,
          );
        }
        projectiles.removeWhere(
          (q) =>
              !q.friendly &&
              (q.x - p.x).abs() + (q.y - p.y).abs() < range * 1.4,
        );
        fx.add(
          Fx(
            FxKind.nova,
            p.x,
            p.y,
            life: 0.55,
            size: range,
            color: const Color(0xFFFFD98A),
          ),
        );
        _burst(p.x, p.y, ParticleKind.sparkle, const Color(0xFFFFD98A), 36);
      case HeroClass.arcanist:
        const range = 3.6;
        for (final e in enemies) {
          if (!e.alive || e.state == EnemyState.spawning) continue;
          final dx = e.x - p.x;
          final dy = e.y - p.y;
          final d = math.sqrt(dx * dx + dy * dy);
          if (d - e.radius > range) continue;
          final a = math.atan2(dy, dx);
          _damageEnemy(
            e,
            2,
            math.cos(a),
            math.sin(a),
            9,
            stun: 1.0,
            charge: false,
            piercing: true,
          );
        }
        projectiles.removeWhere(
          (q) =>
              !q.friendly &&
              (q.x - p.x).abs() + (q.y - p.y).abs() < range * 1.4,
        );
        for (var i = 0; i < 10; i++) {
          final a = p.aim + i / 10 * math.pi * 2;
          projectiles.add(
            Projectile(
              p.x,
              p.y - 0.15,
              math.cos(a) * 9.5,
              math.sin(a) * 9.5,
              friendly: true,
              damage: 2,
              color: const Color(0xFF5CC8FF),
              style: ProjectileStyle.bolt,
              piercing: true,
              life: 2.0,
            ),
          );
        }
        fx.add(
          Fx(
            FxKind.nova,
            p.x,
            p.y,
            life: 0.55,
            size: range,
            color: const Color(0xFF5CC8FF),
          ),
        );
        _burst(p.x, p.y, ParticleKind.sparkle, const Color(0xFF5CC8FF), 36);
      case HeroClass.shadow:
        const range = 4.1;
        for (final e in enemies) {
          if (!e.alive || e.state == EnemyState.spawning) continue;
          final dx = e.x - p.x;
          final dy = e.y - p.y;
          final d = math.sqrt(dx * dx + dy * dy);
          if (d - e.radius > range) continue;
          final a = math.atan2(dy, dx);
          _damageEnemy(
            e,
            3,
            math.cos(a),
            math.sin(a),
            9,
            stun: 1.0,
            charge: false,
            piercing: true,
          );
        }
        projectiles.removeWhere(
          (q) =>
              !q.friendly &&
              (q.x - p.x).abs() + (q.y - p.y).abs() < range * 1.4,
        );
        for (var i = 0; i < 8; i++) {
          final a = p.aim + i / 8 * math.pi * 2;
          projectiles.add(
            Projectile(
              p.x,
              p.y - 0.15,
              math.cos(a) * 11.5,
              math.sin(a) * 11.5,
              friendly: true,
              damage: 1,
              color: const Color(0xFF4ADE9F),
              style: ProjectileStyle.dagger,
              piercing: true,
              life: 1.4,
            ),
          );
        }
        p
          ..dashCd = 0
          ..bashCd = 0;
        fx.add(
          Fx(
            FxKind.nova,
            p.x,
            p.y,
            life: 0.5,
            size: range,
            color: const Color(0xFF4ADE9F),
          ),
        );
        fx.add(
          Fx(
            FxKind.crossSlash,
            p.x,
            p.y,
            angle: p.aim,
            life: 0.3,
            size: 2.8,
            spread: 1.3,
            color: const Color(0xFF4ADE9F),
          ),
        );
        _burst(p.x, p.y, ParticleKind.sparkle, const Color(0xFF4ADE9F), 36);
    }

    if (motion) {
      shake = 0.25;
      hitStop = 0.09;
    }
    return true;
  }

  // Using things ------------------------------------------------------------------

  double _distToTile(Prop p, double x, double y) {
    final nx = x.clamp(p.at.x.toDouble(), p.at.x + 1.0);
    final ny = y.clamp(p.at.y.toDouble(), p.at.y + 1.0);
    final dx = x - nx;
    final dy = y - ny;
    return math.sqrt(dx * dx + dy * dy);
  }

  /// The usable prop the knight is standing next to, if any.
  Prop? get nearby {
    Prop? best;
    var bestD = 0.85;
    for (final p in map.props) {
      if (!p.usable) continue;
      if (p == map.exit && !exitActive) continue;
      final d = _distToTile(p, player.x, player.y);
      if (d < bestD) {
        bestD = d;
        best = p;
      }
    }
    return best;
  }

  /// Uses the prop next to the knight, if there is one. Returns whether it
  /// did anything.
  bool interact() {
    if (dead || paused) return false;
    final p = nearby;
    if (p == null) return false;
    _use(p);
    return true;
  }

  void _use(Prop p) {
    if (_useCd > 0) return;
    _useCd = 0.6;
    final w = p.world;
    if (p.kind == PropKind.portal && map.isHub && w != null && !unlocked(w)) {
      onLocked?.call(p);
      return;
    }
    onUse?.call(p);
  }

  // The tick --------------------------------------------------------------------

  /// Advances everything by [dt] seconds. [view] is the visible area in tile
  /// units, so ambient particles are only made where someone can see them.
  void tick(double dt, [Rect? view]) {
    if (paused) return;
    punch = math.max(0, punch - dt * 5);
    if (hitStop > 0) {
      hitStop -= dt;
      return;
    }
    if (slow > 0) {
      slow -= dt;
      dt *= slowScale;
    }
    time += dt;
    if (!map.isHub && !realmCleared) elapsed += dt;
    _useCd = math.max(0, _useCd - dt);
    _evadeCd = math.max(0, _evadeCd - dt);

    _updateHero(dt);
    _updateChambers();
    gate = (gate + dt * (active >= 0 ? 4 : -4)).clamp(0.0, 1.0);
    final r = room;
    if (r != Room.corridor) discovered.add(r);
    final ch = chamberHere;
    if (ch >= 0) seenChambers.add(ch);
    for (final e in enemies) {
      _updateEnemy(e, dt);
    }
    _updateOrbs(dt);
    for (final b in blasts) {
      b.timer -= dt;
      if (b.timer > 0) continue;
      fx.add(
        Fx(
          FxKind.slam,
          b.x,
          b.y,
          size: Blast.radius,
          life: 0.45,
          color: const Color(0xFFFF8A3C),
        ),
      );
      _burst(b.x, b.y - 0.3, ParticleKind.spark, const Color(0xFFFFB05A), 18);
      if (motion) shake = math.max(shake, 0.12);
      final dx = player.x - b.x;
      final dy = player.y - b.y;
      if (dx * dx + dy * dy < Blast.radius * Blast.radius) {
        _hurtPlayer(1, b.x, b.y);
      }
    }
    blasts.removeWhere((b) => b.timer <= 0);
    _updateProjectiles(dt);
    _updatePickups(dt);

    for (final f in fx) {
      f.life -= dt;
    }
    fx.removeWhere((f) => f.life <= 0);
    for (final f in fx) {
      if (f.scorched || (f.kind != FxKind.slam && f.kind != FxKind.nova)) {
        continue;
      }
      f.scorched = true;
      _mark(f.x, f.y, math.min(f.size, 3.2) * 0.9, scorch: true);
    }
    for (final d in decals) {
      d.age += dt;
    }
    decals.removeWhere((d) => d.age >= Decal.life);
    shake = math.max(0, shake - dt * 0.7);
    if (streak > 0) {
      streakT -= dt;
      if (streakT <= 0) streak = 0;
    }
    for (final p in pops) {
      p.life -= dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vy *= math.exp(-dt * 3);
    }
    pops.removeWhere((p) => p.life <= 0);

    final target = Offset(
      player.x + (player.facingLeft ? 0.8 : -0.8),
      player.y - 1.5,
    );
    wisp = motion ? Offset.lerp(wisp, target, 1 - math.exp(-dt * 4))! : target;

    if (motion) _ambient(dt, view);
    for (final p in particles) {
      p.life -= dt;
      p.vy += p.gravity * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      if (p.kind == ParticleKind.ink || p.kind == ParticleKind.spark) {
        p.vx *= 1 - dt * 2;
      } else if (p.kind == ParticleKind.dust) {
        final drag = math.exp(-dt * 3.5);
        p.vx *= drag;
        p.vy *= drag;
      }
    }
    particles.removeWhere((p) => p.life <= 0);
    if (particles.length > 420) {
      particles.removeRange(0, particles.length - 420);
    }
    enemies.removeWhere((e) => !e.alive && e.dying > corpseTime);
  }

  void _updateHero(double dt) {
    final p = player;
    if (dead) {
      deadT += dt;
      p.vx *= 0.8;
      p.vy *= 0.8;
      if (deadT > 1.5) _respawn();
      return;
    }
    p.invuln = math.max(0, p.invuln - dt);
    p.hurt = math.max(0, p.hurt - dt);
    p.ultT += dt;
    p.dashCd = math.max(0, p.dashCd - dt);
    p.bashCd = math.max(0, p.bashCd - dt);
    if (p.attacking) {
      p.attackT += dt;
      if (!p.attacking) p.comboWindow = 0.5;
    } else {
      p.comboWindow = math.max(0, p.comboWindow - dt);
      p.attackT = 99;
    }
    if (p.bashing) p.bashT += dt;

    if (!p.attacking && !p.bashing) _updateAim();
    final i = _input;
    final slow = p.bashing ? 0.3 : (p.attacking ? 0.55 : 1.0);

    if (p.dashing) {
      final dashSpd = p.heroClass == HeroClass.shadow ? 17.5 : _dashSpeed;
      p.vx = p.dashDx * dashSpd;
      p.vy = p.dashDy * dashSpd;
      p.dashT = math.max(0, p.dashT - dt);
      if (motion && (p.dashDx != 0 || p.dashDy != 0)) {
        fx.add(
          Fx(
            FxKind.ghost,
            p.x,
            p.y,
            life: 0.28,
            flip: p.facingLeft,
            angle: p.face,
            size: 1 - p.dashT / p.dashDur,
            color: p.heroClass == HeroClass.shadow
                ? const Color(0xFF4ADE9F)
                : const Color(0xFF9FD8FF),
            ghostClass: p.heroClass,
          ),
        );
      }
    } else {
      final tx = i.dx * moveSpeed * slow;
      final ty = i.dy * moveSpeed * slow;
      final k = 1 - math.exp(-(i == Offset.zero ? 11 : 17) * dt);
      p.vx += (tx - p.vx) * k;
      p.vy += (ty - p.vy) * k;
      if (!p.attacking && !p.bashing) {
        if (aimPoint != null) {
          p.facingLeft = math.cos(p.aim) < 0;
        } else if (i.dx.abs() > 0.1) {
          p.facingLeft = i.dx < 0;
        }
      }
    }

    if (p.attacking && !p.hitDone && p.attackT >= p.hitAt) _swingHit();
    if (p.bashing && !p.bashHit && p.bashT >= 0.1) _bashHit();
    if (!p.attacking && (_buffered || attackHeld)) {
      _buffered = false;
      attack();
    } else if (!p.attacking) {
      _buffered = false;
    }

    final from = Offset(p.x, p.y);
    final o = _slide(p.x, p.y, p.vx * dt, p.vy * dt, Hero.radius);
    p.x = o.dx;
    p.y = o.dy;
    // Whatever stopped us took the speed with it.
    if ((o.dx - from.dx - p.vx * dt).abs() > 1e-4) p.vx *= 0.3;
    if ((o.dy - from.dy - p.vy * dt).abs() > 1e-4) p.vy *= 0.3;
    p.walk += p.speed * dt;
    _kickUpDust(dt);
    if (p.attacking || p.bashing || p.ultT < 0.5) {
      p.face = p.aim;
    } else if (p.dashing && (p.dashDx != 0 || p.dashDy != 0)) {
      p.face = math.atan2(p.dashDy, p.dashDx);
    } else if (p.speed > 0.8) {
      p.face = math.atan2(p.vy, p.vx);
    }

    _touchProps(i);
    _collect();
  }

  double _dustT = 0;

  /// Puffs of dust off the knight's heels while running, thicker in a dash.
  void _kickUpDust(double dt) {
    final p = player;
    if (!motion || dead || p.speed < 2.0) {
      _dustT = 0;
      return;
    }
    _dustT -= dt;
    if (_dustT > 0) return;
    _dustT = p.dashing ? 0.025 : 0.13;
    final away = math.atan2(p.vy, p.vx) + math.pi;
    final spread = (_rnd.nextDouble() - 0.5) * 1.2;
    particles.add(
      Particle(
        kind: ParticleKind.dust,
        x: p.x + (_rnd.nextDouble() - 0.5) * 0.18,
        y: p.y - 0.03,
        vx: math.cos(away + spread) * (0.3 + _rnd.nextDouble() * 0.5),
        vy: math.sin(away + spread) * 0.2 - 0.25,
        life: 0.45 + _rnd.nextDouble() * 0.3,
        size: p.dashing ? 0.14 : 0.1,
        color: map.realm == null
            ? const Color(0xFFB8AEC4)
            : Color.lerp(const Color(0xFFB8AEC4), _dustTint, 0.35)!,
      ),
    );
    if (particles.length > 400) particles.removeAt(0);
  }

  Color get _dustTint => switch (map.realm) {
    World.synapse => const Color(0xFF8C7AD6),
    World.centuries => const Color(0xFF7AA0D6),
    World.canada => const Color(0xFFA9D2E8),
    World.alef => const Color(0xFFD6A46A),
    null => const Color(0xFFB8AEC4),
  };

  /// Walking into a portal or the crystal uses it, like a doorway.
  void _touchProps(Offset input) {
    if (input == Offset.zero || _useCd > 0) return;
    for (final prop in map.props) {
      if (prop.kind != PropKind.portal && prop.kind != PropKind.crystal) {
        continue;
      }
      if (prop == map.exit && !exitActive) continue;
      if (_distToTile(prop, player.x, player.y) > Hero.radius + 0.06) continue;
      final c = prop.center;
      final dx = c.dx - player.x;
      final dy = c.dy - player.y;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d == 0 || (dx * input.dx + dy * input.dy) / d < 0.35) continue;
      _use(prop);
      return;
    }
  }

  void _collect() {
    final p = player;
    for (final c in pickups.toList()) {
      final dx = c.x - p.x;
      final dy = c.y - (p.y - 0.3);
      final d = math.sqrt(dx * dx + dy * dy);
      if (d > 0.55) continue;
      if (c.kind == PickupKind.heart) {
        if (p.hp >= p.maxHp) continue;
        p.hp++;
        _burst(c.x, c.y, ParticleKind.sparkle, const Color(0xFFFF7A9A), 10);
      } else {
        if (c.fixed) coinsFound++;
        _burst(c.x, c.y, ParticleKind.sparkle, const Color(0xFFFFD55A), 8);
        onCoin?.call();
      }
      pickups.remove(c);
    }
  }

  void _updatePickups(double dt) {
    final p = player;
    for (final c in pickups) {
      c.age += dt;
      if (!c.fixed) {
        c.x += c.vx * dt;
        c.y += c.vy * dt;
        c.vx *= 1 - dt * 3;
        c.vy *= 1 - dt * 3;
      }
      // Loot drifts to the knight once they are close.
      if (c.age > 0.5 || c.fixed) {
        final dx = p.x - c.x;
        final dy = p.y - 0.3 - c.y;
        final d = math.sqrt(dx * dx + dy * dy);
        final reach = c.fixed ? 1.4 : 2.6;
        if (d < reach && d > 0.01 && !dead) {
          final pull = (reach - d) / reach * 9 * dt + 0.02;
          c.x += dx / d * pull * (c.fixed ? 0.6 : 1);
          c.y += dy / d * pull * (c.fixed ? 0.6 : 1);
        }
      }
    }
  }

  // Chambers --------------------------------------------------------------------

  /// Boons carry from realm to realm, so the enemies grow with the realm:
  /// [base] health gains 30% for every realm already behind the knight.
  static int tierHp(int base, int tier) => (base * (1 + 0.3 * tier)).round();

  /// A realm's boss: tougher than the chambers before it, and than the
  /// previous realm's.
  static int bossHp(int tier) => 28 + tier * 8;

  void _updateChambers() {
    if (map.chambers.isEmpty) return;
    if (active < 0 && !dead && time > 1.0) {
      for (var i = 0; i < map.chambers.length; i++) {
        if (_chamberDone[i]) continue;
        if (map.chambers[i].area.containsPoint(
          Offset(player.x, player.y),
          margin: 1.7,
        )) {
          _wake(i);
          break;
        }
      }
    }
    if (active >= 0) {
      final left = enemies.where((e) => e.chamber == active && e.alive).length;
      if (left == 0) _finishChamber(active);
    }
  }

  void _wake(int i) {
    active = i;
    gateChamber = i;
    final ch = map.chambers[i];
    final index = map.realm?.index ?? 0;
    var elites = 0;
    // One foot soldier in every chamber after the first is an elite, and the
    // last two realms field a second.
    final eliteCap = index >= 2 ? 2 : 1;
    for (final s in ch.spawns) {
      final affix = elites < eliteCap && i >= 1 && s.kind == EnemyKind.inkblot
          ? Affix.values[1 + (index + i + elites) % 3]
          : Affix.none;
      if (affix != Affix.none) elites++;
      final e = switch (s.kind) {
        EnemyKind.inkblot => Enemy(
          s.kind,
          s.x,
          s.y,
          maxHp: tierHp(switch (affix) {
            Affix.none => 3,
            Affix.armoured => 7,
            _ => 5,
          }, index),
        ),
        EnemyKind.wisp => Enemy(s.kind, s.x, s.y, maxHp: tierHp(2, index)),
        EnemyKind.sentinel => Enemy(
          s.kind,
          s.x,
          s.y,
          maxHp: tierHp(5, index),
        ),
        EnemyKind.boss => Enemy(s.kind, s.x, s.y, maxHp: bossHp(index)),
      };
      e
        ..affix = affix
        ..chamber = i
        ..timer = 0.7 + _rnd.nextDouble() * 0.5
        ..phase = _rnd.nextDouble() * 6
        ..cooldown = 0.8 + _rnd.nextDouble() * 0.6;
      if (e.boss) e.timer = 1.4;
      enemies.add(e);
      _burst(s.x, s.y, ParticleKind.swirl, const Color(0xFFB7A6FF), 12);
    }
    if (motion) shake = math.max(shake, 0.08);
    onChamberStart?.call(i);
  }

  void _finishChamber(int i) {
    _chamberDone[i] = true;
    active = -1;
    player.hp = player.maxHp;
    projectiles.clear();
    final c = map.chambers[i].area.center;
    _burst(c.dx, c.dy, ParticleKind.sparkle, const Color(0xFFFFD55A), 30);
    onChamberClear?.call(i);
    if (_chamberDone.every((d) => d) && !realmCleared) {
      realmCleared = true;
      final w = map.realm;
      if (w != null) cleared.add(w);
      final e = map.exit;
      if (e != null) {
        _burst(
          e.center.dx,
          e.center.dy,
          ParticleKind.sparkle,
          const Color(0xFFFFFFFF),
          40,
        );
      }
      onRealmClear?.call();
    }
  }

  void _die() {
    deaths++;
    deadT = 0;
    held.clear();
    attackHeld = false;
    _buffered = false;
    _burst(
      player.x,
      player.y - 0.5,
      ParticleKind.sparkle,
      const Color(0xFFFF7A9A),
      20,
    );
    onDeath?.call();
  }

  void _respawn() {
    final p = player;
    // Back to the doorway of the room that beat us, with the room reset.
    final i = active >= 0 ? active : math.max(0, chamberHere);
    final at = i <= 0 ? map.spawn : map.chambers[i - 1].area.center;
    if (active >= 0) {
      enemies.removeWhere((e) => e.chamber == active);
      active = -1;
    }
    projectiles.clear();
    p
      ..hp = p.maxHp
      ..x = at.dx
      ..y = at.dy
      ..vx = 0
      ..vy = 0
      ..invuln = 1.5
      ..dashT = 0
      ..attackT = 99
      ..bashT = 99;
    deadT = 0;
    _camSnap = true;
    onRespawn?.call();
  }

  bool _camSnap = false;

  // Enemies ---------------------------------------------------------------------

  /// For tests: one plain blow on [e].
  @visibleForTesting
  void damageForTest(Enemy e, int dmg) =>
      _damageEnemy(e, dmg, 0, 0, 0, charge: false, piercing: true);

  void _damageEnemy(
    Enemy e,
    int dmg,
    double dx,
    double dy,
    double knock, {
    double stun = 0.25,
    bool charge = true,
    bool piercing = false,
    bool ignite = true,
    bool interrupt = true,
  }) {
    if (!e.alive) return;
    if (!piercing &&
        e.kind == EnemyKind.sentinel &&
        e.stun <= 0 &&
        e.state == EnemyState.chase &&
        (player.x < e.x) == e.facingLeft) {
      // Blocked by the sentinel's tower shield!
      e.vx += dx * 2.0;
      _burst(e.x, e.y - 0.5, ParticleKind.spark, const Color(0xFFBFE3FF), 8);
      _pop('BLOCKED!', e.x, e.y - 1.1, const Color(0xFFBFE3FF), scale: 1.05);
      if (motion) hitStop = math.max(hitStop, 0.03);
      return;
    }
    final brokeGuard =
        e.kind == EnemyKind.sentinel && e.stun <= 0 && stun >= 1.5;
    final crit = charge && critChance > 0 && _rnd.nextDouble() < critChance;
    if (crit) dmg += 1;
    final brand = player.stacks(Boon.emberBrand);
    if (ignite && brand > 0 && charge && !e.dummy && !e.passive) {
      e.burn = 1.6 + 0.9 * brand;
      if (e.burnTick <= 0) e.burnTick = 0.8;
    }
    e.hp -= dmg;
    e.flash = 0.14;
    if (motion && !e.dummy && !e.passive) {
      punch = math.max(punch, crit ? 0.55 : (e.boss ? 0.3 : 0.16));
    }
    if (e.dummy) e.wobble = (dx.abs() > 0.1 ? dx.sign : 1.0) * 0.45;
    final k = e.boss
        ? knock * 0.2
        : (e.dummy || e.affix == Affix.armoured ? knock * 0.35 : knock);
    e.vx += dx * k;
    e.vy += dy * k;
    e.stun = math.max(e.stun, e.boss ? math.min(stun, 0.6) : stun);
    if (interrupt &&
        e.affix != Affix.armoured &&
        (e.state == EnemyState.windup || e.state == EnemyState.charge)) {
      e.state = EnemyState.recover;
      e.timer = 0.4;
    }
    _burst(e.x, e.y - 0.45, ParticleKind.spark, const Color(0xFFFFE6A0), 7);
    if (!e.dummy) {
      _burst(e.x, e.y - 0.4, ParticleKind.ink, const Color(0xFF7A0A12), 5);
      if (_rnd.nextDouble() < 0.45) {
        _mark(e.x + dx * 0.45, e.y + dy * 0.3, 0.55);
      }
    }
    if (brokeGuard) {
      _pop(
        'GUARD BREAK!',
        e.x,
        e.y - 1.35,
        const Color(0xFFFFD55A),
        scale: 1.15,
      );
    }
    _pop(
      crit ? '-$dmg!' : '-$dmg',
      e.x,
      e.y - (e.boss ? 1.8 : 0.9),
      crit
          ? const Color(0xFFFF9A3C)
          : dmg >= 2
          ? const Color(0xFFFFD55A)
          : const Color(0xFFFFFFFF),
      scale: crit ? 1.4 : (dmg >= 2 ? 1.25 : 1.0),
    );
    if (charge && !e.passive) {
      streak++;
      streakT = 3.5;
      final bonus = streak >= 3 ? 2.0 : 0.0;
      final fury = 1 + 0.4 * player.stacks(Boon.fury);
      player.charge = math.min(
        100,
        player.charge + ((e.hp <= 0 ? 16 : 9) + bonus) * fury,
      );
    }
    if (e.hp <= 0) {
      _kill(e);
    } else if (e.boss && !e.halfShown && e.hp <= e.maxHp / 2) {
      e.halfShown = true;
      _pop('HALF WAY!', e.x, e.y - 2.2, const Color(0xFFFFD55A), scale: 1.3);
      if (motion) {
        shake = math.max(shake, 0.35);
        punch = math.max(punch, 0.8);
      }
      onBossHalf?.call(e);
    }
  }

  void _kill(Enemy e) {
    if (e.dummy) {
      e.hp = e.maxHp;
      e.state = EnemyState.wander;
      _burst(e.x, e.y - 0.5, ParticleKind.sparkle, const Color(0xFFFFD55A), 14);
      _pop('RESET!', e.x, e.y - 1.2, const Color(0xFFFFD55A), scale: 1.1);
      return;
    }
    e.hp = 0;
    e.dying = 0;
    e.state = EnemyState.dead;
    kills++;
    _burst(e.x, e.y - 0.4, ParticleKind.ink, const Color(0xFF7A0A12), 16);
    _mark(e.x, e.y, e.boss ? 3.0 : 1.35);
    _burst(e.x, e.y - 0.4, ParticleKind.spark, const Color(0xFFFFE6A0), 10);
    if (!e.passive) {
      final n = e.boss ? 10 : 1 + _rnd.nextInt(2);
      for (var i = 0; i < n; i++) {
        final a = _rnd.nextDouble() * math.pi * 2;
        final s = 1.5 + _rnd.nextDouble() * 2.5;
        pickups.add(
          Pickup(
            PickupKind.coin,
            e.x,
            e.y - 0.3,
            vx: math.cos(a) * s,
            vy: math.sin(a) * s,
          ),
        );
      }
      if (!e.boss &&
          player.hp < player.maxHp &&
          _rnd.nextDouble() < heartChance) {
        pickups.add(Pickup(PickupKind.heart, e.x, e.y - 0.3, vy: -1.5));
      }
    }
    if (motion) {
      shake = math.max(shake, e.boss ? 0.3 : 0.07);
      hitStop = math.max(hitStop, e.boss ? 0.16 : 0.04);
      punch = math.max(punch, e.boss ? 0.9 : 0.3);
      if (e.boss) _slowMo(0.9, 0.22);
    }
    if (!e.passive) _gainXp(_xpFor(e));
    if (e.affix == Affix.volatile) blasts.add(Blast(e.x, e.y));
    if (!_chaining) _chainLightning(e);
    onKill?.call(e);
  }

  /// Time runs at [scale] for [seconds], for a moment worth savouring.
  void _slowMo(double seconds, double scale) {
    if (!motion) return;
    slow = math.max(slow, seconds);
    slowScale = scale;
  }

  /// What a fallen enemy is worth, and a little more deeper in.
  int _xpFor(Enemy e) {
    final base = switch (e.kind) {
      EnemyKind.boss => 24,
      EnemyKind.sentinel => 4,
      EnemyKind.wisp => 2,
      EnemyKind.inkblot => e.elite ? 5 : 2,
    };
    return base + (map.realm?.index ?? 0) ~/ 2 * (e.boss ? 0 : 1);
  }

  /// Adds experience, with a level-up (or several) when the bar fills.
  void _gainXp(int n) {
    final p = player;
    if (p.level >= Hero.maxLevel || n <= 0) return;
    p.xp += n;
    while (p.level < Hero.maxLevel && p.xp >= p.xpNeeded) {
      p.xp -= p.xpNeeded;
      p.level++;
      p.hp = p.maxHp;
      _pop('LEVEL UP!', p.x, p.y - 1.6, const Color(0xFFFFD55A), scale: 1.5);
      _burst(p.x, p.y - 0.5, ParticleKind.sparkle, const Color(0xFFFFE08A), 36);
      fx.add(
        Fx(
          FxKind.ring,
          p.x,
          p.y,
          life: 0.7,
          size: 2.8,
          color: const Color(0xFFFFD55A),
        ),
      );
      fx.add(
        Fx(
          FxKind.nova,
          p.x,
          p.y,
          life: 0.5,
          size: 2.0,
          color: const Color(0xFFFFD55A),
        ),
      );
      if (motion) punch = math.max(punch, 0.5);
      onLevelUp?.call(p.level);
    }
    if (p.level >= Hero.maxLevel) p.xp = 0;
  }

  /// Stormcall: the dead enemy's last spark leaps to the nearest living ones.
  void _chainLightning(Enemy from) {
    final stacks = player.stacks(Boon.stormcall);
    if (stacks == 0 || from.dummy || from.passive) return;
    final near =
        [
          for (final o in enemies)
            if (o != from &&
                o.hostile &&
                !o.passive &&
                !o.dummy &&
                math.pow(o.x - from.x, 2) + math.pow(o.y - from.y, 2) <
                    4.8 * 4.8)
              o,
        ]..sort((a, b) {
          double d(Enemy o) =>
              math.pow(o.x - from.x, 2) + math.pow(o.y - from.y, 2).toDouble();
          return d(a).compareTo(d(b));
        });
    _chaining = true;
    for (final o in near.take(stacks + 1)) {
      fx.add(
        Fx(
          FxKind.lightning,
          from.x,
          from.y - 0.5,
          toX: o.x,
          toY: o.y - 0.5,
          life: 0.3,
          color: const Color(0xFF9CC4FF),
        ),
      );
      _damageEnemy(o, 1, 0, 0, 0, stun: 0.35, charge: false, piercing: true);
      _burst(o.x, o.y - 0.5, ParticleKind.spark, const Color(0xFFBFE0FF), 6);
    }
    _chaining = false;
  }

  /// Wardstones: the stones turn around the hero and hit what they touch.
  void _updateOrbs(double dt) {
    final n = player.stacks(Boon.wardstones);
    orbitAngle = (orbitAngle + dt * (3.2 + 0.5 * n)) % (math.pi * 2);
    for (final e in enemies) {
      if (e.orbitCd > 0) e.orbitCd -= dt;
    }
    if (n == 0 || dead) return;
    for (final orb in orbs) {
      for (final e in enemies) {
        if (!e.hostile || e.passive || e.dummy || e.orbitCd > 0) continue;
        final dx = e.x - orb.dx;
        final dy = (e.y - 0.5) - orb.dy;
        final reach = e.radius + 0.3;
        if (dx * dx + dy * dy > reach * reach) continue;
        e.orbitCd = 0.7;
        final len = math.max(0.01, math.sqrt(dx * dx + dy * dy));
        _damageEnemy(
          e,
          1,
          dx / len,
          dy / len,
          3.0,
          stun: 0.2,
          charge: false,
          piercing: true,
        );
        _burst(
          orb.dx,
          orb.dy,
          ParticleKind.sparkle,
          const Color(0xFF7FF0F0),
          8,
        );
      }
    }
  }

  bool _hurtPlayer(int dmg, double fromX, double fromY) {
    final p = player;
    if (dead || immortal) return false;
    if (p.invuln > 0) {
      if (p.dashing && _evadeCd <= 0) {
        _evadeCd = 0.45;
        p.dashCd = math.max(0, p.dashCd - 0.45);
        p.charge = math.min(100, p.charge + 12);
        _pop('EVADE!', p.x, p.y - 1.25, const Color(0xFF9FD8FF), scale: 1.15);
        fx.add(
          Fx(
            FxKind.ring,
            p.x,
            p.y,
            life: 0.35,
            size: 1.4,
            color: const Color(0xFF9FD8FF),
          ),
        );
      }
      return false;
    }
    p.hp = math.max(0, p.hp - dmg);
    p.invuln = 1.0;
    p.hurt = 0.3;
    streak = 0;
    streakT = 0;
    hitsTaken++;
    _pop('-$dmg', p.x, p.y - 1.1, const Color(0xFFFF5F5F), scale: 1.15);
    final dx = p.x - fromX;
    final dy = p.y - fromY;
    final d = math.max(0.01, math.sqrt(dx * dx + dy * dy));
    p.vx += dx / d * 7;
    p.vy += dy / d * 7;
    p.attackT = 99;
    if (motion) {
      shake = math.max(shake, 0.18);
      hitStop = math.max(hitStop, 0.06);
      punch = math.max(punch, 0.6);
    }
    _burst(p.x, p.y - 0.5, ParticleKind.spark, const Color(0xFFFF7A9A), 12);
    onHurt?.call();
    if (p.hp <= 0) _die();
    return true;
  }

  void _updateEnemy(Enemy e, double dt) {
    if (e.burn > 0 && e.alive) {
      e.burn -= dt;
      e.burnTick -= dt;
      if (e.burnTick <= 0) {
        e.burnTick = 0.8;
        _damageEnemy(
          e,
          1,
          0,
          0,
          0,
          stun: 0,
          charge: false,
          piercing: true,
          ignite: false,
          interrupt: false,
        );
        if (!e.alive) return;
      }
    }
    e.age += dt;
    e.flash = math.max(0, e.flash - dt);
    e.wobble *= math.exp(-dt * 8);
    if (!e.alive) {
      e.dying += dt;
      return;
    }
    if (e.state == EnemyState.spawning) {
      e.timer -= dt;
      if (e.timer <= 0) {
        e.state = e.passive ? EnemyState.wander : EnemyState.chase;
        e.timer = 0;
      }
      return;
    }

    // Shoved about by blows, and held still while stunned.
    var mx = e.vx;
    var my = e.vy;
    e.vx *= math.exp(-dt * (e.boss ? 9 : 7));
    e.vy *= math.exp(-dt * (e.boss ? 9 : 7));

    if (e.dummy) {
      mx += (e.homeX - e.x) * 6;
      my += (e.homeY - e.y) * 6;
    } else if (e.stun > 0) {
      e.stun -= dt;
    } else if (!dead || e.passive) {
      final (ax, ay) = switch (e.kind) {
        EnemyKind.inkblot => e.passive ? _wander(e, dt) : _inkblot(e, dt),
        EnemyKind.wisp => _wisp(e, dt),
        EnemyKind.sentinel => _sentinel(e, dt),
        EnemyKind.boss => _boss(e, dt),
      };
      mx += ax;
      my += ay;
    }

    // Keep apart from the others.
    for (final o in enemies) {
      if (identical(o, e) || !o.alive) continue;
      final dx = e.x - o.x;
      final dy = e.y - o.y;
      final d2 = dx * dx + dy * dy;
      final min = e.radius + o.radius;
      if (d2 < min * min && d2 > 1e-6) {
        final d = math.sqrt(d2);
        mx += dx / d * (min - d) * 6;
        my += dy / d * (min - d) * 6;
      }
    }

    if (e.bashKnock > 0) e.bashKnock = math.max(0, e.bashKnock - dt);
    if (!e.dummy && mx.abs() > 0.05) e.facingLeft = mx < 0;
    e.moving = math.sqrt(mx * mx + my * my);
    if (e.state == EnemyState.windup ||
        e.state == EnemyState.lunge ||
        e.state == EnemyState.charge) {
      e.face = math.atan2(e.aimY, e.aimX);
    } else if (e.moving > 0.4 && e.stun <= 0) {
      e.face = math.atan2(my, mx);
    } else if (!e.passive && !e.dummy) {
      e.face = math.atan2(player.y - e.y, player.x - e.x);
    }
    final from = Offset(e.x, e.y);
    final o = _slide(e.x, e.y, mx * dt, my * dt, e.radius * 0.8);
    e.x = o.dx;
    e.y = o.dy;
    final hitX = (o.dx - from.dx - mx * dt).abs() > 1e-4;
    final hitY = (o.dy - from.dy - my * dt).abs() > 1e-4;
    if (hitX) e.vx = 0;
    if (hitY) e.vy = 0;
    if ((hitX || hitY) && e.bashKnock > 0 && e.alive && !e.passive) {
      e.bashKnock = 0;
      _pop('SLAM!', e.x, e.y - 1.1, const Color(0xFF9FD8FF), scale: 1.2);
      fx.add(
        Fx(
          FxKind.ring,
          e.x,
          e.y,
          life: 0.25,
          size: 0.9,
          color: const Color(0xFF9FD8FF),
        ),
      );
      _damageEnemy(e, 1, 0, 0, 0, stun: 0.8, charge: false, piercing: true);
    }
  }

  double _tx(Enemy e) => player.x - e.x;
  double _ty(Enemy e) => player.y - e.y;

  (double, double) _wander(Enemy e, double dt) {
    if (!motion) return (0, 0);
    e.timer -= dt;
    if (e.timer <= 0) {
      e.timer = 0.8 + _rnd.nextDouble() * 1.8;
      final a = _rnd.nextDouble() * math.pi * 2;
      final r = _rnd.nextDouble() * 1.6;
      final gx = e.homeX + math.cos(a) * r;
      final gy = e.homeY + math.sin(a) * r;
      final dx = gx - e.x;
      final dy = gy - e.y;
      final d = math.max(0.01, math.sqrt(dx * dx + dy * dy));
      e.aimX = dx / d;
      e.aimY = dy / d;
      e.cooldown = _rnd.nextBool() ? 0 : 1;
    }
    if (e.cooldown <= 0) return (0, 0);
    return (e.aimX * 1.1, e.aimY * 1.1);
  }

  (double, double) _inkblot(Enemy e, double dt) {
    final index = (map.realm?.index ?? 0) * 0.12;
    final dx = _tx(e);
    final dy = _ty(e);
    final d = math.max(0.01, math.sqrt(dx * dx + dy * dy));
    e.cooldown = math.max(0, e.cooldown - dt);
    switch (e.state) {
      case EnemyState.chase:
        if (d < 1.15 && e.cooldown <= 0) {
          e.state = EnemyState.windup;
          e.timer = e.affix == Affix.swift ? 0.34 : 0.5;
          e.dur = e.timer;
          e.aimX = dx / d;
          e.aimY = dy / d;
          e.hitPlayer = false;
          return (0, 0);
        }
        // Keep a little weave in the approach so they do not stack in a line.
        final w = math.sin(e.age * 2.4 + e.phase) * 0.45;
        final sx = dx / d + (-dy / d) * w;
        final sy = dy / d + (dx / d) * w;
        final run = e.affix == Affix.swift ? 1.5 : 1.0;
        return (sx * (2.5 + index) * run, sy * (2.5 + index) * run);
      case EnemyState.windup:
        e.timer -= dt;
        if (e.timer <= 0) {
          e.state = EnemyState.lunge;
          e.timer = 0.22;
          e.vx = e.aimX * 10;
          e.vy = e.aimY * 10;
        }
        return (0, 0);
      case EnemyState.lunge:
        e.timer -= dt;
        if (!e.hitPlayer && d < e.radius + Hero.radius + 0.12) {
          e.hitPlayer = true;
          _hurtPlayer(1, e.x, e.y);
        }
        if (e.timer <= 0) {
          e.state = EnemyState.recover;
          e.timer = 0.55;
          e.cooldown = 0.9;
        }
        return (0, 0);
      case EnemyState.recover:
        e.timer -= dt;
        if (e.timer <= 0) e.state = EnemyState.chase;
        return (0, 0);
      default:
        e.state = EnemyState.chase;
        return (0, 0);
    }
  }

  (double, double) _wisp(Enemy e, double dt) {
    final dx = _tx(e);
    final dy = _ty(e);
    final d = math.max(0.01, math.sqrt(dx * dx + dy * dy));
    e.cooldown = math.max(0, e.cooldown - dt);
    switch (e.state) {
      case EnemyState.chase:
        if (e.cooldown <= 0 && d < 8) {
          e.state = EnemyState.charge;
          e.timer = 0.65;
          e.dur = e.timer;
          return (0, 0);
        }
        // Hold a ring around the knight and drift sideways.
        final side = math.sin(e.age * 0.9 + e.phase) > 0 ? 1.0 : -1.0;
        var vx = -dy / d * side * 1.2;
        var vy = dx / d * side * 1.2;
        if (d < 3.2) {
          vx -= dx / d * 2.4;
          vy -= dy / d * 2.4;
        } else if (d > 5) {
          vx += dx / d * 2.2;
          vy += dy / d * 2.2;
        }
        return (vx, vy);
      case EnemyState.charge:
        e.timer -= dt;
        if (e.timer <= 0) {
          _shoot(e.x, e.y - 0.7, dx / d, dy / d, 4.6, const Color(0xFFB7A6FF));
          e.state = EnemyState.recover;
          e.timer = 0.45;
          e.cooldown = 2.2 + _rnd.nextDouble() * 1.2;
        }
        return (0, 0);
      case EnemyState.recover:
        e.timer -= dt;
        if (e.timer <= 0) e.state = EnemyState.chase;
        return (0, 0);
      default:
        e.state = EnemyState.chase;
        return (0, 0);
    }
  }

  (double, double) _sentinel(Enemy e, double dt) {
    final dx = _tx(e);
    final dy = _ty(e);
    final d = math.max(0.01, math.sqrt(dx * dx + dy * dy));
    e.cooldown = math.max(0, e.cooldown - dt);
    switch (e.state) {
      case EnemyState.chase:
        e.facingLeft = dx < 0;
        if (d < 1.55 && e.cooldown <= 0) {
          e.state = EnemyState.windup;
          e.timer = 0.65;
          e.dur = e.timer;
          e.aimX = dx / d;
          e.aimY = dy / d;
          e.hitPlayer = false;
          return (0, 0);
        }
        return (dx / d * 1.75, dy / d * 1.75);
      case EnemyState.windup:
        e.timer -= dt;
        if (e.timer <= 0) {
          e.state = EnemyState.lunge;
          e.timer = 0.25;
          e.vx = e.aimX * 8;
          e.vy = e.aimY * 8;
          fx.add(
            Fx(
              FxKind.slash,
              e.x,
              e.y,
              angle: math.atan2(e.aimY, e.aimX),
              life: 0.22,
              size: 1.7,
              spread: 1.1,
              color: const Color(0xFFFF6A5B),
            ),
          );
        }
        return (0, 0);
      case EnemyState.lunge:
        e.timer -= dt;
        if (!e.hitPlayer && d < e.radius + Hero.radius + 0.4) {
          e.hitPlayer = true;
          _hurtPlayer(1, e.x, e.y);
        }
        if (e.timer <= 0) {
          e.state = EnemyState.recover;
          e.timer = 0.7;
          e.cooldown = 1.25;
        }
        return (0, 0);
      case EnemyState.recover:
        e.timer -= dt;
        if (e.timer <= 0) e.state = EnemyState.chase;
        return (0, 0);
      default:
        e.state = EnemyState.chase;
        return (0, 0);
    }
  }

  (double, double) _boss(Enemy e, double dt) {
    final dx = _tx(e);
    final dy = _ty(e);
    final d = math.max(0.01, math.sqrt(dx * dx + dy * dy));
    final enraged = e.hp <= e.maxHp / 2;
    final realm = map.realm ?? World.synapse;
    e.cooldown = math.max(0, e.cooldown - dt);
    e.volleyCd -= dt;

    if (enraged && !e.summoned) {
      e.summoned = true;
      _summon(e, 2, wisp: realm == World.alef);
      fx.add(
        Fx(
          FxKind.slam,
          e.x,
          e.y,
          life: 0.45,
          size: 2.8,
          color: const Color(0xFFFF5A3C),
        ),
      );
      if (motion) shake = math.max(shake, 0.2);
    }

    switch (e.state) {
      case EnemyState.chase:
        if (e.volleyCd <= 0) {
          e.state = EnemyState.charge;
          e.timer = enraged ? 0.7 : 0.9;
          e.dur = e.timer;
          return (0, 0);
        }
        final meleeRange = realm == World.canada ? 4.4 : 2.2;
        if (d < meleeRange && e.cooldown <= 0) {
          e.state = EnemyState.windup;
          e.timer = enraged ? 0.55 : 0.75;
          e.dur = e.timer;
          e.aimX = dx / d;
          e.aimY = dy / d;
          e.hitPlayer = false;
          return (0, 0);
        }
        final s = enraged ? 2.6 : 2.0;
        return (dx / d * s, dy / d * s);
      case EnemyState.windup:
        e.timer -= dt;
        if (e.timer <= 0) {
          if (realm == World.canada && d > 2.0) {
            // The Black-Ice Warden bull-rushes along the locked line.
            e.state = EnemyState.lunge;
            e.timer = 0.34;
            e.vx = e.aimX * 12.5;
            e.vy = e.aimY * 12.5;
          } else {
            fx.add(
              Fx(
                FxKind.slam,
                e.x,
                e.y,
                life: 0.4,
                size: 2.4,
                color: const Color(0xFFFF8A6B),
              ),
            );
            if (d < 2.4) _hurtPlayer(2, e.x, e.y);
            if (motion) shake = math.max(shake, 0.22);
            if (realm == World.synapse) {
              // Double-Booking fires a quick side-slash burst on recovery!
              final base = math.atan2(e.aimY, e.aimX);
              for (final a in [base - 0.35, base + 0.35]) {
                _shoot(
                  e.x,
                  e.y - 0.7,
                  math.cos(a),
                  math.sin(a),
                  4.5,
                  const Color(0xFFA78BFA),
                );
              }
            }
            e.state = EnemyState.recover;
            e.timer = enraged ? 0.6 : 0.9;
            e.cooldown = enraged ? 1.1 : 1.8;
          }
        }
        return (0, 0);
      case EnemyState.lunge:
        e.timer -= dt;
        if (motion) {
          _burst(
            e.x,
            e.y - 0.2,
            ParticleKind.spark,
            const Color(0xFF9FD8FF),
            2,
          );
        }
        if (!e.hitPlayer && d < e.radius + Hero.radius + 0.3) {
          e.hitPlayer = true;
          _hurtPlayer(2, e.x, e.y);
        }
        if (e.timer <= 0) {
          fx.add(
            Fx(
              FxKind.slam,
              e.x,
              e.y,
              life: 0.35,
              size: 2.0,
              color: const Color(0xFFFF5468),
            ),
          );
          if (d < 2.0) _hurtPlayer(1, e.x, e.y);
          e.state = EnemyState.recover;
          e.timer = enraged ? 0.6 : 0.85;
          e.cooldown = enraged ? 1.3 : 2.0;
        }
        return (0, 0);
      case EnemyState.charge:
        e.timer -= dt;
        if (e.timer <= 0) {
          switch (realm) {
            case World.centuries:
              // Paradox Wraith blinks across the lair before firing a star ring.
              _teleportBoss(e);
              final n = enraged ? 10 : 8;
              final off = (e.volley++ % 2) * math.pi / n;
              for (var i = 0; i < n; i++) {
                final a = off + i / n * math.pi * 2;
                _shoot(
                  e.x,
                  e.y - 0.8,
                  math.cos(a),
                  math.sin(a),
                  3.8,
                  const Color(0xFF5CC8FF),
                );
              }
            case World.alef:
              // Hollow Archivist fires an aimed 5-bolt sweeping arcane fan.
              final base = math.atan2(_ty(e), _tx(e));
              final count = enraged ? 7 : 5;
              for (var i = 0; i < count; i++) {
                final off = (i - (count - 1) / 2) * 0.24;
                final a = base + off;
                _shoot(
                  e.x,
                  e.y - 0.8,
                  math.cos(a),
                  math.sin(a),
                  4.3,
                  const Color(0xFFFFA552),
                );
              }
              e.volley++;
            case World.synapse:
            case World.canada:
              final n = enraged ? 12 : 8;
              final off = (e.volley++ % 2) * math.pi / n;
              final color = realm == World.synapse
                  ? const Color(0xFFA78BFA)
                  : const Color(0xFFFF9A6B);
              for (var i = 0; i < n; i++) {
                final a = off + i / n * math.pi * 2;
                _shoot(e.x, e.y - 0.8, math.cos(a), math.sin(a), 3.6, color);
              }
          }
          e.state = EnemyState.recover;
          e.timer = 0.7;
          e.volleyCd = enraged ? 4.0 : 5.6;
        }
        return (0, 0);
      case EnemyState.recover:
        e.timer -= dt;
        if (e.timer <= 0) e.state = EnemyState.chase;
        return (0, 0);
      default:
        e.state = EnemyState.chase;
        return (0, 0);
    }
  }

  void _teleportBoss(Enemy boss) {
    if (boss.chamber < 0 || boss.chamber >= map.chambers.length) return;
    final area = map.chambers[boss.chamber].area;
    for (var tries = 0; tries < 25; tries++) {
      final x =
          area.left + 1.5 + _rnd.nextDouble() * (area.right - area.left - 2);
      final y =
          area.top + 1.5 + _rnd.nextDouble() * (area.bottom - area.top - 2);
      if (_solid(x.floor(), y.floor())) continue;
      if ((x - player.x).abs() + (y - player.y).abs() < 3.5) continue;
      fx.add(
        Fx(
          FxKind.ring,
          boss.x,
          boss.y,
          life: 0.35,
          size: 1.5,
          color: const Color(0xFF5CC8FF),
        ),
      );
      _burst(
        boss.x,
        boss.y - 0.6,
        ParticleKind.swirl,
        const Color(0xFF5CC8FF),
        14,
      );
      boss.x = x;
      boss.y = y;
      fx.add(
        Fx(
          FxKind.ring,
          x,
          y,
          life: 0.35,
          size: 1.5,
          color: const Color(0xFF5CC8FF),
        ),
      );
      _burst(x, y - 0.6, ParticleKind.swirl, const Color(0xFF5CC8FF), 14);
      break;
    }
  }

  void _summon(Enemy boss, int n, {bool wisp = false}) {
    final area = map.chambers[boss.chamber].area;
    for (var i = 0; i < n; i++) {
      for (var tries = 0; tries < 30; tries++) {
        final x =
            area.left + 1.5 + _rnd.nextDouble() * (area.right - area.left - 2);
        final y =
            area.top + 1.5 + _rnd.nextDouble() * (area.bottom - area.top - 2);
        if (_solid(x.floor(), y.floor())) continue;
        if ((x - player.x).abs() + (y - player.y).abs() < 4) continue;
        final kind = wisp && i == 0 ? EnemyKind.wisp : EnemyKind.inkblot;
        final e = Enemy(kind, x, y, maxHp: tierHp(kind == EnemyKind.wisp ? 2 : 3, map.realm?.index ?? 0))
          ..chamber = boss.chamber
          ..phase = _rnd.nextDouble() * 6;
        enemies.add(e);
        _burst(x, y, ParticleKind.swirl, const Color(0xFFB7A6FF), 10);
        break;
      }
    }
  }

  void _shoot(
    double x,
    double y,
    double dx,
    double dy,
    double speed,
    Color color,
  ) {
    projectiles.add(Projectile(x, y, dx * speed, dy * speed, color: color));
  }

  void _updateProjectiles(double dt) {
    final p = player;
    for (final q in projectiles) {
      q.life -= dt;
      q.age += dt;
      q.x += q.vx * dt;
      q.y += q.vy * dt;
      if (_solid(q.x.floor(), q.y.floor())) {
        q.life = 0;
        _burst(q.x, q.y, ParticleKind.spark, q.color, 5);
        continue;
      }
      if (q.friendly) {
        if (q.style == ProjectileStyle.dagger) {
          for (final o in projectiles) {
            if (o.friendly || o.life <= 0) continue;
            final dx = o.x - q.x;
            final dy = o.y - q.y;
            if (dx * dx + dy * dy < 0.34 * 0.34) {
              o.life = 0;
              _burst(o.x, o.y, ParticleKind.spark, const Color(0xFF4ADE9F), 6);
              _pop('DEFLECT!', o.x, o.y - 0.3, const Color(0xFF4ADE9F));
            }
          }
        }
        for (final e in enemies) {
          if (!e.hostile || q.hitEnemies.contains(e)) continue;
          final dx = e.x - q.x;
          final dy = (e.y - 0.4) - q.y;
          if (dx * dx + dy * dy < math.pow(e.radius + Projectile.radius, 2)) {
            q.hitEnemies.add(e);
            final knockDir = q.vx.abs() > 0.1 ? q.vx.sign : math.cos(q.angle);
            _damageEnemy(e, q.damage, knockDir, 0, 4, piercing: q.piercing);
            if (!q.piercing || q.style != ProjectileStyle.bolt || e.boss) {
              q.life = 0;
              break;
            }
          }
        }
      } else if (!dead) {
        final dx = p.x - q.x;
        final dy = (p.y - 0.4) - q.y;
        if (dx * dx + dy * dy < math.pow(Hero.radius + Projectile.radius, 2)) {
          if (p.invuln <= 0 || p.dashing) {
            if (_hurtPlayer(q.damage, q.x, q.y)) q.life = 0;
          }
        }
      }
    }
    projectiles.removeWhere((q) => q.life <= 0);
  }

  // Particles -------------------------------------------------------------------

  void _pop(
    String text,
    double x,
    double y,
    Color color, {
    double scale = 1.0,
  }) {
    if (!motion) return;
    pops.add(
      PopText(
        text,
        x + (_rnd.nextDouble() - 0.5) * 0.3,
        y,
        color: color,
        vx: (_rnd.nextDouble() - 0.5) * 0.5,
        scale: scale,
      ),
    );
    if (pops.length > 32) pops.removeRange(0, pops.length - 32);
  }

  void _burst(double x, double y, ParticleKind kind, Color color, int n) {
    if (!motion) return;
    for (var i = 0; i < n; i++) {
      final a = _rnd.nextDouble() * math.pi * 2;
      final s = switch (kind) {
        ParticleKind.sparkle => 0.6 + _rnd.nextDouble() * 1.8,
        ParticleKind.swirl => 0.5 + _rnd.nextDouble() * 0.8,
        ParticleKind.mote => 0.3 + _rnd.nextDouble() * 0.6,
        _ => 1.5 + _rnd.nextDouble() * 3.5,
      };
      particles.add(
        Particle(
          kind: kind,
          x: x,
          y: y,
          vx: math.cos(a) * s,
          vy: math.sin(a) * s - (kind == ParticleKind.sparkle ? 1.6 : 1.2),
          life: 0.5 + _rnd.nextDouble() * 0.5,
          size: kind == ParticleKind.ink
              ? 0.05 + _rnd.nextDouble() * 0.07
              : 0.04 + _rnd.nextDouble() * 0.04,
          color: color,
          gravity: kind == ParticleKind.sparkle
              ? -0.5
              : (kind == ParticleKind.swirl || kind == ParticleKind.mote
                    ? 0
                    : 7),
        ),
      );
    }
  }

  /// Bursts of sparkles from the chest, the crystal or a portal.
  void celebrate(Cell at, Color color) =>
      _burst(at.x + 0.5, at.y + 0.5, ParticleKind.sparkle, color, 26);

  void _ambient(double dt, Rect? view) {
    final area =
        (view ??
                Rect.fromCenter(
                  center: Offset(player.x, player.y),
                  width: 24,
                  height: 16,
                ))
            .inflate(2);
    bool seen(double x, double y) => area.contains(Offset(x, y));

    for (final p in map.props) {
      if (p.kind == PropKind.brazier && seen(p.at.x + 0.5, p.at.y + 0.3)) {
        if (_rnd.nextDouble() < dt * 7) _ember(p.at.x + 0.5, p.at.y + 0.25, 1);
      } else if (p.kind == PropKind.portal &&
          (p != map.exit || exitActive) &&
          seen(p.at.x + 0.5, p.at.y.toDouble()) &&
          (!map.isHub || unlocked(p.world!))) {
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
        _ember(t.x + 0.5, t.y + 0.12, 0.6);
      }
    }
    // Dust drifting through the lamp light.
    if (_rnd.nextDouble() < dt * 5) {
      particles.add(
        Particle(
          kind: ParticleKind.mote,
          x: player.x + (_rnd.nextDouble() - 0.5) * 6,
          y: player.y - 0.5 + (_rnd.nextDouble() - 0.5) * 5,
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

  /// Moves the camera toward the knight. [view] is the visible size in tiles.
  void follow(Size view, double dt) {
    double axis(double p, double span, int total) {
      if (span >= total) return (total - span) / 2;
      return (p - span / 2).clamp(0.0, total - span);
    }

    final p = player;
    final goal = Offset(
      axis(p.x + math.cos(p.aim) * 0.35, view.width, map.width),
      // The hall is watched from a little further up, so the portals on its
      // back wall are in view from the start.
      axis(
        p.y - (map.isHub ? 1.9 : 0.6) + math.sin(p.aim) * 0.25,
        view.height,
        map.height,
      ),
    );
    if (!motion || !_cameraPlaced || _camSnap) {
      camera = goal;
      _cameraPlaced = true;
      _camSnap = false;
      return;
    }
    final k = 1 - math.exp(-dt * 8);
    camera = Offset.lerp(camera, goal, k)!;
  }
}

extension on Enemy {
  double get speed => math.sqrt(vx * vx + vy * vy);
}
