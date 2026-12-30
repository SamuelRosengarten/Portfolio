import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/dungeon/dungeon_engine.dart';
import 'package:portfolio/dungeon/dungeon_map.dart';
import 'package:portfolio/theme/palette.dart';

/// Runs the engine for [seconds] at 60 frames a second.
void run(DungeonEngine e, double seconds) {
  for (var i = 0; i < (seconds * 60).round(); i++) {
    e.tick(1 / 60);
  }
}

void place(DungeonEngine e, double x, double y) {
  e.player
    ..x = x
    ..y = y
    ..vx = 0
    ..vy = 0;
}

Enemy inkblotAt(DungeonEngine e, double x, double y) {
  final en = Enemy(EnemyKind.inkblot, x, y, maxHp: 3)
    ..state = EnemyState.chase
    ..timer = 0
    ..cooldown = 99;
  e.enemies.add(en);
  return en;
}

void main() {
  group('movement', () {
    test('the knight accelerates to about five tiles a second', () {
      final e = DungeonEngine(motion: false);
      final x0 = e.player.x;
      e.press(Dir.right);
      run(e, 0.8);
      expect(e.player.x, greaterThan(x0 + 2.5));
      expect(e.player.speed, closeTo(5.0, 0.5));
    });

    test('diagonals are no faster than straight lines', () {
      final e = DungeonEngine(motion: false);
      place(e, 13.5, 8.5); // clear of the pillars
      e
        ..press(Dir.right)
        ..press(Dir.down);
      run(e, 1.0);
      expect(e.player.speed, closeTo(5.0, 0.5));
    });

    test('the knight slides along a wall instead of sticking', () {
      final e = DungeonEngine(motion: false);
      // The hall's bottom wall is at y = 16; stand just above it.
      place(e, 9.6, 15.6);
      e
        ..press(Dir.down)
        ..press(Dir.right);
      final x0 = e.player.x;
      run(e, 0.5);
      expect(e.player.x, greaterThan(x0 + 1.2), reason: 'kept moving along');
      expect(e.player.y, lessThanOrEqualTo(16.0 - Hero.radius + 0.01));
      expect(e.map.isOpen(e.playerCell), isTrue);
    });

    test('walls and props stop the knight', () {
      final e = DungeonEngine(motion: false);
      place(e, 15.5, 8.5);
      e.press(Dir.left);
      run(e, 2);
      // The Archivist stands at (12, 8).
      expect(e.player.x, greaterThanOrEqualTo(13.0 + Hero.radius - 0.01));
    });

    test('a dash does not pass through a wall', () {
      final e = DungeonEngine(motion: false);
      place(e, 5.6, 11.5); // the hall's west side
      e.press(Dir.left);
      e.dash();
      run(e, 0.4);
      expect(e.map.isOpen(e.playerCell), isTrue);
      expect(e.player.x, greaterThan(5.0));
    });

    test('a dash covers ground fast, then has to recharge', () {
      final e = DungeonEngine(motion: false);
      place(e, 12.5, 11.5);
      e.press(Dir.right);
      run(e, 0.05);
      final x0 = e.player.x;
      e.dash();
      run(e, 0.2);
      expect(e.player.x - x0, greaterThan(2.2));
      final x1 = e.player.x;
      e.dash(); // still cooling down
      run(e, 0.1);
      expect(e.player.x - x1, lessThan(1.0));
      expect(e.player.dashCd, greaterThan(0));
    });
  });

  group('combat', () {
    test('three spear swings kill an inkblot', () {
      final e = DungeonEngine(motion: false);
      place(e, 15.5, 11.5);
      final b = inkblotAt(e, 16.4, 11.5);
      e.aimAt(const Offset(16.4, 11.05));
      for (var i = 0; i < 3 && b.alive; i++) {
        e.attack();
        run(e, 0.45);
      }
      expect(b.alive, isFalse);
      expect(e.kills, 1);
    });

    test('a swing hits what is in front, not what is behind', () {
      final e = DungeonEngine(motion: false);
      place(e, 15.5, 11.5);
      final front = inkblotAt(e, 16.6, 11.5);
      final behind = inkblotAt(e, 14.4, 11.5);
      e.aimAt(const Offset(17, 11.05));
      e.attack();
      run(e, 0.3);
      expect(front.hp, lessThan(3));
      expect(behind.hp, 3);
    });

    test('landing blows fills the burst meter, and the burst hurts all', () {
      final e = DungeonEngine(motion: false);
      place(e, 15.5, 11.5);
      expect(e.nova(), isFalse);
      e.player.charge = 100;
      final a = inkblotAt(e, 17.0, 11.5);
      final b = inkblotAt(e, 13.5, 12.5);
      expect(e.nova(), isTrue);
      expect(a.hp, 0);
      expect(b.hp, 0);
      expect(e.player.charge, 0);
    });

    test('the shield bash stuns and shoves', () {
      final e = DungeonEngine(motion: false);
      place(e, 15.5, 11.5);
      final b = inkblotAt(e, 16.5, 11.5);
      e.aimAt(const Offset(17, 11.05));
      e.bash();
      run(e, 0.3);
      expect(b.stun, greaterThan(0.5));
      expect(b.x, greaterThan(16.8));
      expect(e.player.bashCd, greaterThan(0));
    });

    test('a swing turns a shot around', () {
      final e = DungeonEngine(motion: false);
      place(e, 15.5, 11.5);
      e.projectiles.add(Projectile(17.0, 11.5, -4, 0));
      e.aimAt(const Offset(17, 11.05));
      e.attack();
      run(e, 0.2);
      expect(e.projectiles.single.friendly, isTrue);
      expect(e.projectiles.single.vx, greaterThan(0));
    });

    test('an inkblot winds up, lunges and costs a heart', () {
      final e = DungeonEngine(
        level: Levels.realm(World.synapse),
        motion: false,
      );
      place(e, 5.5, 11.5);
      final b = inkblotAt(e, 7.0, 11.5)
        ..cooldown = 0
        ..chamber = 0;
      e.active = 0; // keep the chamber awake so it does not reset
      run(e, 1.6);
      expect(e.player.hp, lessThan(Hero.baseHp));
      expect(b.state, isNot(EnemyState.spawning));
    });

    test('dashing through an attack avoids the damage', () {
      final e = DungeonEngine(
        level: Levels.realm(World.synapse),
        motion: false,
      );
      place(e, 5.5, 11.5);
      e.active = 0;
      final b = inkblotAt(e, 6.6, 11.5)
        ..cooldown = 0
        ..chamber = 0;
      e.aimAt(const Offset(6.6, 11.05));
      // The lunge starts at 0.5s; keep dashing away until it ends.
      for (var i = 0; i < 90; i++) {
        if (i % 50 == 0) e.dash();
        e.tick(1 / 60);
      }
      expect(b.alive, isTrue);
      expect(e.player.hp, Hero.baseHp);
    });

    test('losing every heart sends the knight back with a full bar', () {
      final e = DungeonEngine(
        level: Levels.realm(World.synapse),
        motion: false,
      );
      var died = false;
      var back = false;
      e
        ..onDeath = (() => died = true)
        ..onRespawn = (() => back = true);
      place(e, 5.5, 11.5);
      e.player.hp = 1;
      e.projectiles.add(Projectile(5.5, 11.1, 0, 0));
      run(e, 0.1);
      expect(died, isTrue);
      run(e, 2);
      expect(back, isTrue);
      expect(e.player.hp, Hero.baseHp);
      expect(e.deaths, 1);
    });
  });

  group('realms', () {
    test('every realm is connected and its spawns are on open floor', () {
      for (final w in World.values) {
        final m = Levels.realm(w);
        final start = Cell(m.spawn.dx.floor(), m.spawn.dy.floor());
        expect(m.isOpen(start), isTrue, reason: '$w spawn');
        for (final ch in m.chambers) {
          for (final s in ch.spawns) {
            final c = Cell(s.x.floor(), s.y.floor());
            expect(m.isOpen(c), isTrue, reason: '$w spawn at $c');
            expect(m.path(start, c), isNotNull, reason: '$w reach $c');
          }
          expect(ch.gates, isNotEmpty, reason: '$w doors');
        }
        final exit = m.exit!;
        final beside = Dir.values
            .map((d) => d.from(exit.at))
            .where((c) => m.isOpen(c) && m.path(start, c) != null);
        expect(beside, isNotEmpty, reason: '$w exit reachable');
        expect(m.chambers.length, 3);
        expect(m.chambers.last.boss, isTrue);
      }
    });

    test('the doors shut when a chamber wakes and open when it is clear', () {
      final cleared = <World>{};
      final e = DungeonEngine(
        level: Levels.realm(World.synapse),
        motion: false,
        cleared: cleared,
      );
      final started = <int>[];
      final done = <int>[];
      e
        ..onChamberStart = started.add
        ..onChamberClear = done.add;
      run(e, 1.2);
      expect(e.active, 0);
      expect(started, [0]);
      expect(e.gatesClosed, isTrue);
      final door = e.map.chambers[0].gates.first;
      expect(e.map.isFloor(door), isTrue);
      // Nothing gets past a closed door.
      place(e, e.map.chambers[0].area.right + 0.5, door.y + 0.5);
      e.press(Dir.right);
      run(e, 1);
      expect(e.player.x, lessThan(door.x + 0.1));
      e.release(Dir.right);

      for (final en in e.enemies) {
        en.hp = 0;
      }
      run(e, 0.1);
      expect(done, [0]);
      expect(e.gatesClosed, isFalse);
      expect(e.player.hp, Hero.baseHp, reason: 'healed');
    });

    test(
      'clearing the last chamber opens the exit and unseals the next realm',
      () {
        final cleared = <World>{};
        final realm = DungeonEngine(
          level: Levels.realm(World.synapse),
          motion: false,
          cleared: cleared,
        );
        var realmDone = 0;
        realm.onRealmClear = () => realmDone++;
        expect(realm.exitActive, isFalse);

        for (var i = 0; i < 3; i++) {
          final c = realm.map.chambers[i].area.center;
          place(realm, c.dx, c.dy);
          run(realm, 1.2);
          expect(realm.active, i, reason: 'chamber $i wakes');
          for (final en in realm.enemies) {
            en.hp = 0;
          }
          run(realm, 0.1);
        }
        expect(realm.realmCleared, isTrue);
        expect(realm.exitActive, isTrue);
        expect(realmDone, 1);
        expect(cleared, {World.synapse});

        final hub = DungeonEngine(motion: false, cleared: cleared);
        expect(hub.unlocked(World.synapse), isTrue);
        expect(hub.unlocked(World.centuries), isTrue);
        expect(hub.unlocked(World.canada), isFalse);
        expect(hub.unlocked(World.alef), isFalse);
      },
    );

    test('a sealed portal refuses entry', () {
      final e = DungeonEngine(motion: false);
      final used = <Prop>[];
      final refused = <Prop>[];
      e
        ..onUse = used.add
        ..onLocked = refused.add;
      final p = e.map.portalOf(World.centuries);
      place(e, p.at.x + 0.5, p.at.y + 1.4);
      expect(e.nearby, p);
      expect(e.interact(), isTrue);
      expect(used, isEmpty);
      expect(refused.single, p);

      // The first realm is open from the start.
      final first = e.map.portalOf(World.synapse);
      place(e, first.at.x + 0.5, first.at.y + 1.4);
      run(e, 1);
      e.interact();
      expect(used.single, first);
    });

    test('walking into an open portal goes through it', () {
      final e = DungeonEngine(motion: false);
      final used = <Prop>[];
      e.onUse = used.add;
      final p = e.map.portalOf(World.synapse);
      place(e, p.at.x + 0.5, p.at.y + 1.5);
      e.press(Dir.up);
      run(e, 1);
      expect(used, isNotEmpty);
      expect(used.first, p);
    });

    test('the sealed exit cannot be used until the realm is clear', () {
      final e = DungeonEngine(level: Levels.realm(World.alef), motion: false);
      final exit = e.map.exit!;
      place(e, exit.at.x + 0.5, exit.at.y + 0.5 + 1.0);
      expect(e.nearby, isNull);
    });

    test('the hub is reachable: every usable prop and coin', () {
      final map = Levels.hub;
      final start = Cell(map.spawn.dx.floor(), map.spawn.dy.floor());
      for (final p in map.props.where((p) => p.usable)) {
        final ok = Dir.values.any((d) {
          final n = d.from(p.at);
          return map.isOpen(n) && map.path(start, n) != null;
        });
        expect(ok, isTrue, reason: '${p.kind} at ${p.at}');
      }
      for (final c in map.coins) {
        expect(map.path(start, c), isNotNull, reason: 'coin at $c');
      }
    });

    test('picking up every coin and squashing every inkblot is possible', () {
      final e = DungeonEngine(motion: false);
      for (final c in e.pickups.where((p) => p.fixed).toList()) {
        place(e, c.x, c.y + 0.3);
        run(e, 0.05);
      }
      expect(e.coinsFound, e.coinsTotal);
      expect(e.hubCoinsDone, isTrue);
      for (final b in e.enemies) {
        b.hp = 0;
      }
      expect(e.bugsSquashed, e.bugsTotal);
    });
    test('dash-thrust executes a piercing lunge mid-dash', () {
      final e = DungeonEngine(motion: false);
      place(e, 15.5, 11.5);
      final b = inkblotAt(e, 17.6, 11.5);
      e.press(Dir.right);
      e.dash();
      run(e, 0.05);
      e.aimAt(const Offset(17.6, 11.05));
      e.attack();
      expect(e.player.combo, 2);
      expect(e.player.dashing, isFalse);
      run(e, 0.2);
      expect(b.hp, 1);
    });

    test('shield bash slams enemies into walls for bonus damage', () {
      final e = DungeonEngine(motion: false);
      // The hall's east wall is at x = 26.
      place(e, 24.0, 12.5);
      final b = inkblotAt(e, 25.1, 12.5);
      e.aimAt(const Offset(26.0, 12.05));
      e.bash();
      run(e, 0.4);
      // 1 from bash + 1 from wall-slam = 2 damage -> 1 hp left.
      expect(b.hp, 1);
      expect(b.stun, greaterThan(0.5));
    });

    test('reflecting a shot spawns a callout and charges burst meter', () {
      final e = DungeonEngine(motion: true);
      place(e, 15.5, 11.5);
      e.projectiles.add(Projectile(17.0, 11.5, -4, 0));
      e.aimAt(const Offset(17, 11.05));
      e.attack();
      run(e, 0.2);
      expect(e.projectiles.single.friendly, isTrue);
      expect(e.player.charge, greaterThanOrEqualTo(8));
      expect(e.pops.any((p) => p.text == 'REFLECT!'), isTrue);
    });

    test(
      'objectiveTarget points to the next uncleared chamber then the exit',
      () {
        final e = DungeonEngine(
          level: Levels.realm(World.synapse),
          motion: false,
        );
        expect(e.objectiveTarget, e.map.chambers[0].area.center);
        for (var i = 0; i < 3; i++) {
          final c = e.map.chambers[i].area.center;
          place(e, c.dx, c.dy);
          run(e, 1.2);
          expect(
            e.objectiveTarget,
            isNull,
            reason: 'hidden during active fight',
          );
          for (final en in e.enemies) {
            en.hp = 0;
          }
          run(e, 0.1);
        }
        expect(e.objectiveTarget, e.map.exit!.center);
      },
    );

    test(
      'sentinel blocks frontal pokes until flanked or guard-broken with bash',
      () {
        final e = DungeonEngine(motion: true);
        place(e, 14.0, 11.5);
        final s = Enemy(EnemyKind.sentinel, 15.2, 11.5, maxHp: 5)
          ..state = EnemyState.chase
          ..facingLeft = true
          ..timer = 0
          ..cooldown = 99;
        e.enemies.add(s);

        // Frontal poke clangs off tower shield.
        e.aimAt(const Offset(15.2, 11.05));
        e.attack();
        run(e, 0.3);
        expect(s.hp, 5);
        expect(e.pops.any((p) => p.text == 'BLOCKED!'), isTrue);

        // Shield bash breaks the guard and deals damage.
        e.bash();
        run(e, 0.3);
        expect(s.hp, 4);
        expect(s.stun, greaterThan(1.0));
        expect(e.pops.any((p) => p.text == 'GUARD BREAK!'), isTrue);
      },
    );

    test('perfect dash through a shot grants EVADE!, charge and dash cooldown refund', () {
      final e = DungeonEngine(motion: true);
      place(e, 15.5, 11.5);
      e.press(Dir.right);
      e.dash();
      final cdAfterDash = e.player.dashCd;
      e.projectiles.add(Projectile(e.player.x, e.player.y - 0.4, -3, 0));
      run(e, 0.05);
      expect(e.player.hp, Hero.baseHp);
      expect(e.player.charge, greaterThanOrEqualTo(12));
      expect(e.player.dashCd, lessThan(cdAfterDash - 0.2));
      expect(e.pops.any((p) => p.text == 'EVADE!'), isTrue);
    });

    test(
      'hub training dummy absorbs hits and resets without counting as a kill',
      () {
        final e = DungeonEngine(motion: true);
        final dummy = e.enemies.firstWhere((en) => en.dummy);
        place(e, dummy.x - 1.0, dummy.y);
        e.aimAt(Offset(dummy.x, dummy.y - 0.45));
        for (var i = 0; i < 8; i++) {
          e.attack();
          run(e, 0.5);
        }
        expect(e.kills, 0);
        expect(e.enemiesLeft, 0);
        expect(dummy.alive, isTrue);
      },
    );
  });

  group('hero classes', () {
    test('arcanist fires astral bolts with a piercing combo-3 finisher', () {
      final e = DungeonEngine(motion: true)..setHeroClass(HeroClass.arcanist);
      place(e, 14.0, 11.5);
      e.aimAt(const Offset(18.0, 11.05));

      e.attack();
      run(e, 0.08);
      expect(
        e.projectiles.any(
          (q) => q.friendly && q.style == ProjectileStyle.bolt && !q.piercing,
        ),
        isTrue,
      );
      run(e, 0.22);

      e.attack();
      run(e, 0.30);

      final e1 = inkblotAt(e, 15.4, 11.5)..stun = 99;
      final e2 = inkblotAt(e, 16.5, 11.5)..stun = 99;
      e.attack();
      run(e, 0.06);
      final piercingBolts = e.projectiles
          .where(
            (q) => q.friendly && q.style == ProjectileStyle.bolt && q.piercing,
          )
          .toList();
      expect(piercingBolts, isNotEmpty);
      expect(piercingBolts.last.damage, 2);

      run(e, 0.35);
      expect(e1.hp, 1);
      expect(e2.hp, 1);
    });

    test(
      'arcanist repulse wave breaks sentinel guard and stun-locks nearby foes',
      () {
        final e = DungeonEngine(motion: true)..setHeroClass(HeroClass.arcanist);
        place(e, 14.0, 11.5);
        final s = Enemy(EnemyKind.sentinel, 15.4, 11.5, maxHp: 5)
          ..state = EnemyState.chase
          ..facingLeft = true
          ..timer = 0
          ..cooldown = 99;
        e.enemies.add(s);

        e.bash();
        run(e, 0.25);
        expect(s.hp, 4);
        expect(s.stun, greaterThan(1.0));
        expect(e.pops.any((p) => p.text == 'GUARD BREAK!'), isTrue);
      },
    );

    test('arcanist phase blink warps immediately and respects solid walls', () {
      final e = DungeonEngine(motion: true)..setHeroClass(HeroClass.arcanist);
      place(e, 13.5, 11.5);
      e.press(Dir.right);
      e.dash();
      expect(e.player.x, greaterThan(15.5));
      expect(e.map.isFloor(e.playerCell), isTrue);

      Cell? edge;
      for (var y = 1; y < e.map.height - 1 && edge == null; y++) {
        for (var x = 1; x < e.map.width - 1; x++) {
          final c = Cell(x, y);
          if (e.map.isFloor(c) &&
              e.map.propAt(c) == null &&
              !e.map.isFloor(Cell(x, y - 1))) {
            edge = c;
            break;
          }
        }
      }
      expect(edge, isNotNull);
      place(e, edge!.x + 0.5, edge.y + 0.5);
      e.releaseAll();
      e.press(Dir.up);
      e.player.dashCd = 0;
      e.dash();
      expect(e.map.isFloor(e.playerCell), isTrue);
    });

    test('shadow moves faster, cuts with piercing cross-slash combo-3, and deflects with daggers', () {
      final van = DungeonEngine(motion: true);
      final sh = DungeonEngine(motion: true)..setHeroClass(HeroClass.shadow);
      expect(sh.activeDashCooldown, lessThan(van.activeDashCooldown));

      place(van, 13.0, 11.5);
      place(sh, 13.0, 11.5);
      van.press(Dir.right);
      sh.press(Dir.right);
      run(van, 0.5);
      run(sh, 0.5);
      expect(sh.player.x, greaterThan(van.player.x));

      final e = DungeonEngine(motion: true)..setHeroClass(HeroClass.shadow);
      place(e, 14.0, 11.5);
      e.aimAt(const Offset(16.0, 11.05));
      e.attack();
      run(e, 0.25);
      e.attack();
      run(e, 0.25);

      final s = Enemy(EnemyKind.sentinel, 15.1, 11.5, maxHp: 5)
        ..state = EnemyState.chase
        ..facingLeft = true
        ..timer = 0
        ..cooldown = 99;
      e.enemies.add(s);
      e.attack();
      expect(e.fx.any((f) => f.kind == FxKind.crossSlash), isTrue);
      run(e, 0.2);
      expect(s.hp, 3);
      expect(e.pops.any((p) => p.text == 'BLOCKED!'), isFalse);
      expect(e.pops.any((p) => p.text == '-2'), isTrue);

      // Fan of Knives fires 3 daggers and deflects an oncoming shot.
      place(e, 14.0, 11.5);
      e.enemies.clear();
      e.projectiles.clear();
      e.pops.clear();
      e.aimAt(const Offset(16.0, 11.05));
      final enemyShot = Projectile(16.0, 11.35, 0, 0);
      e.projectiles.add(enemyShot);
      e.bash();
      run(e, 0.14);
      expect(
        e.projectiles
            .where((q) => q.friendly && q.style == ProjectileStyle.dagger)
            .length,
        3,
      );
      run(e, 0.16);
      expect(e.pops.any((p) => p.text == 'DEFLECT!'), isTrue);

      // Tempest Dance fires 8 radial daggers and resets dash & skill cooldowns.
      e.projectiles.clear();
      e.player
        ..charge = 100
        ..dashCd = 0.5
        ..bashCd = 1.0;
      expect(e.nova(), isTrue);
      expect(e.player.dashCd, 0);
      expect(e.player.bashCd, 0);
      expect(
        e.projectiles
            .where((q) => q.friendly && q.style == ProjectileStyle.dagger)
            .length,
        8,
      );
    });
  });

  group('boons', () {
    DungeonEngine realm() =>
        DungeonEngine(level: Levels.realm(World.synapse), motion: false);

    test('three different boons are offered, never one already maxed', () {
      final e = realm();
      final roll = e.rollBoons();
      expect(roll, hasLength(3));
      expect(roll.toSet(), hasLength(3));
      for (var i = 0; i < Boon.maxStacks + 1; i++) {
        e.takeBoon(Boon.fury);
      }
      expect(e.player.stacks(Boon.fury), Boon.maxStacks);
      for (var i = 0; i < 20; i++) {
        expect(e.rollBoons(), isNot(contains(Boon.fury)));
      }
      expect(e.rollBoons(10), hasLength(Boon.values.length - 1));
    });

    test('each boon changes the stat it names', () {
      final e = realm();
      final speed = e.moveSpeed;
      final dashCd = e.activeDashCooldown;
      final bashCd = e.activeBashCooldown;
      final hearts = e.heartChance;
      e.player.hp = 2;

      e.takeBoon(Boon.vitality);
      expect(e.player.maxHp, Hero.baseHp + 1);
      expect(e.player.hp, Hero.baseHp + 1);

      e.takeBoon(Boon.swiftness);
      expect(e.moveSpeed, closeTo(speed * 1.1, 1e-9));

      e.takeBoon(Boon.quickstep);
      expect(e.activeDashCooldown, closeTo(dashCd * 0.8, 1e-9));
      expect(e.activeBashCooldown, closeTo(bashCd * 0.8, 1e-9));

      expect(e.critChance, 0);
      e.takeBoon(Boon.keenEdge);
      expect(e.critChance, closeTo(0.2, 1e-9));

      e.takeBoon(Boon.bloodthirst);
      expect(e.heartChance, greaterThan(hearts));
    });

    test('fury fills the ultimate faster', () {
      double chargeAfterHit(DungeonEngine e) {
        place(e, 5.5, 11.5);
        e.player.charge = 0;
        final b = inkblotAt(e, 6.3, 11.5)
          ..hp = 99
          ..chamber = 0;
        e.active = 0;
        e.aimAt(Offset(b.x, b.y));
        e.attack();
        run(e, 0.4);
        return e.player.charge;
      }

      final plain = chargeAfterHit(realm());
      final furious = realm()..takeBoon(Boon.fury);
      expect(plain, greaterThan(0));
      expect(chargeAfterHit(furious), closeTo(plain * 1.4, 1e-6));
    });

    test('ember brand sets enemies alight and the fire keeps hurting', () {
      final e = realm()..takeBoon(Boon.emberBrand);
      place(e, 5.5, 11.5);
      final b = inkblotAt(e, 6.3, 11.5)
        ..hp = 99
        ..chamber = 0;
      e.active = 0;
      e.aimAt(Offset(b.x, b.y));
      e.attack();
      run(e, 0.3);
      expect(b.burn, greaterThan(0));
      final hp = b.hp;
      run(e, 1.7);
      expect(b.hp, lessThan(hp));
      run(e, 4);
      expect(b.burn, lessThanOrEqualTo(0));

      final plain = realm();
      place(plain, 5.5, 11.5);
      final c = inkblotAt(plain, 6.3, 11.5)
        ..hp = 99
        ..chamber = 0;
      plain.active = 0;
      plain.aimAt(Offset(c.x, c.y));
      plain.attack();
      run(plain, 0.3);
      expect(c.burn, 0);
    });

    test('stormcall sends lightning from a kill to a neighbour', () {
      final e = realm()..takeBoon(Boon.stormcall);
      place(e, 5.5, 11.5);
      final weak = inkblotAt(e, 6.3, 11.5)
        ..hp = 1
        ..chamber = 0;
      final other = inkblotAt(e, 8.5, 11.5)
        ..hp = 5
        ..chamber = 0
        ..cooldown = 99;
      final far = inkblotAt(e, 14.5, 11.5)
        ..hp = 5
        ..chamber = 0;
      e.active = 0;
      e.aimAt(Offset(weak.x, weak.y));
      e.attack();
      run(e, 0.15);
      expect(weak.alive, isFalse);
      expect(other.hp, lessThan(5));
      expect(far.hp, 5);
    });

    test('wardstones circle the hero and strike what they touch', () {
      final e = realm()..takeBoon(Boon.wardstones);
      expect(e.orbs, hasLength(1));
      e.takeBoon(Boon.wardstones);
      expect(e.orbs, hasLength(2));
      place(e, 5.5, 11.5);
      final b = inkblotAt(e, 5.5 + DungeonEngine.orbitRadius, 11.5)
        ..hp = 99
        ..chamber = 0
        ..cooldown = 99;
      e.active = 0;
      run(e, 2.5);
      expect(b.hp, lessThan(99));
      expect(realm().orbs, isEmpty);
    });

    test('a new realm starts without boons', () {
      final e = realm()..takeBoon(Boon.vitality);
      expect(e.player.boons, isNotEmpty);
      expect(realm().player.boons, isEmpty);
    });
  });

  group('elites', () {
    DungeonEngine realm() =>
        DungeonEngine(level: Levels.realm(World.synapse), motion: false);

    test('a volatile elite bursts when it dies and hurts the knight', () {
      final e = realm();
      place(e, 5.5, 11.5);
      final b = inkblotAt(e, 6.2, 11.5)
        ..affix = Affix.volatile
        ..hp = 1
        ..chamber = 0
        ..cooldown = 99;
      e.active = 0;
      e.aimAt(Offset(b.x, b.y));
      final hp = e.player.hp;
      e.attack();
      run(e, 0.3);
      expect(b.alive, isFalse);
      // The blast is lit, and warns before it goes off.
      expect(e.blasts, hasLength(1));
      expect(e.player.hp, hp);
      place(e, 5.5, 11.5);
      run(e, Blast.fuse + 0.1);
      expect(e.blasts, isEmpty);
      expect(e.player.hp, hp - 1);
      expect(e.fx.any((f) => f.kind == FxKind.slam), isTrue);
    });

    test('the blast misses a knight who steps clear', () {
      final e = realm();
      place(e, 5.5, 11.5);
      final b = inkblotAt(e, 6.2, 11.5)
        ..affix = Affix.volatile
        ..hp = 1
        ..chamber = 0
        ..cooldown = 99;
      e.active = 0;
      e.aimAt(Offset(b.x, b.y));
      final hp = e.player.hp;
      e.attack();
      run(e, 0.3);
      place(e, 5.5, 11.5 + 3.5);
      run(e, Blast.fuse + 0.1);
      expect(e.player.hp, hp);
    });

    test('a swift elite closes in faster than a plain foot soldier', () {
      double gap(Affix affix) {
        final e = realm();
        place(e, 5.5, 11.5);
        final b = inkblotAt(e, 11.5, 11.5)
          ..affix = affix
          ..chamber = 0
          ..cooldown = 99;
        e.active = 0;
        run(e, 0.5);
        return (b.x - e.player.x).abs();
      }

      expect(gap(Affix.swift), lessThan(gap(Affix.none)));
    });

    test('every chamber after the first holds exactly one elite', () {
      final e = realm();
      e.skipToChamber(1);
      run(e, 2.5);
      final elites = e.enemies.where((x) => x.elite).toList();
      expect(elites, hasLength(1));
      expect(elites.single.kind, EnemyKind.inkblot);
    });
  });

  test('reduced motion keeps the fight running without effects', () {
    final e = DungeonEngine(level: Levels.realm(World.canada), motion: false);
    run(e, 1.5);
    expect(e.active, 0);
    run(e, 3);
    expect(e.particles, isEmpty);
    expect(e.shake, 0);
    expect(e.hitStop, 0);
    expect(e.busy, isTrue);
    expect(math.max(0, e.enemiesLeft), greaterThan(0));
  });

  group('a character that carries over', () {
    test('boons stay on the hero from one realm to the next and the hub', () {
      final hero = Hero();
      final first =
          DungeonEngine(level: Levels.realm(World.synapse), hero: hero)
            ..takeBoon(Boon.vitality)
            ..takeBoon(Boon.keenEdge)
            ..takeBoon(Boon.keenEdge);
      first.player.hp = 1;

      final second = DungeonEngine(
        level: Levels.realm(World.centuries),
        hero: hero,
      );
      expect(identical(second.player, first.player), isTrue);
      expect(second.player.stacks(Boon.vitality), 1);
      expect(second.player.stacks(Boon.keenEdge), 2);
      // Healed and standing at the new spawn, not mid-swing.
      expect(second.player.hp, second.player.maxHp);
      expect(second.player.maxHp, Hero.baseHp + 1);
      expect(second.player.x, second.map.spawn.dx);

      final hub = DungeonEngine(hero: hero);
      expect(hub.player.stacks(Boon.keenEdge), 2);
      expect(hub.critChance, closeTo(0.4, 1e-9));
    });

    test('dying and respawning keeps the boons', () {
      final e = DungeonEngine(level: Levels.realm(World.synapse), motion: false)
        ..takeBoon(Boon.fury);
      e.player.hp = 0;
      run(e, 4);
      expect(e.dead, isFalse);
      expect(e.player.stacks(Boon.fury), 1);
    });

    test('there are enough chambers for a boon at every step, never empty', () {
      var offers = 0;
      for (final w in World.values) {
        offers += Levels.realm(w).chambers.length - 1;
      }
      expect(offers, lessThan(Boon.values.length * Boon.maxStacks));
    });

    test('enemies grow tougher with each realm', () {
      expect(DungeonEngine.tierHp(3, 0), 3);
      var last = 0;
      for (var tier = 0; tier < World.values.length; tier++) {
        final hp = DungeonEngine.tierHp(5, tier);
        expect(hp, greaterThan(last == 0 ? 0 : last));
        last = hp;
      }
      expect(
        DungeonEngine.tierHp(5, 3),
        greaterThan(DungeonEngine.tierHp(5, 0)),
      );
      expect(DungeonEngine.bossHp(1), greaterThan(DungeonEngine.bossHp(0)));

      for (final w in World.values) {
        final e = DungeonEngine(level: Levels.realm(w), motion: false)
          ..skipToChamber(Levels.realm(w).chambers.length - 1);
        run(e, 2);
        final boss = e.boss;
        expect(boss, isNotNull, reason: '$w');
        expect(boss!.maxHp, DungeonEngine.bossHp(w.index), reason: '$w');
      }
    });
  });

  group('the boss at half health', () {
    DungeonEngine bossFight() {
      final w = World.synapse;
      final e = DungeonEngine(level: Levels.realm(w), motion: false)
        ..skipToChamber(Levels.realm(w).chambers.length - 1);
      run(e, 2);
      return e;
    }

    test('stops the fight once, when it falls to half', () {
      final e = bossFight();
      var calls = 0;
      e.onBossHalf = (_) => calls++;
      final boss = e.boss!;
      boss.hp = boss.maxHp ~/ 2 + 2;
      // One blow lands above half: nothing yet.
      e.damageForTest(boss, 1);
      expect(calls, 0);
      e.damageForTest(boss, 2);
      expect(boss.hp, lessThanOrEqualTo(boss.maxHp / 2));
      expect(calls, 1);
      // Further blows, above or below, never ask again.
      e.damageForTest(boss, 1);
      e.damageForTest(boss, 1);
      expect(calls, 1);
    });

    test('does not fire for a blow that kills it outright', () {
      final e = bossFight();
      var calls = 0;
      e.onBossHalf = (_) => calls++;
      final boss = e.boss!..hp = 1;
      e.damageForTest(boss, 5);
      expect(boss.alive, isFalse);
      expect(calls, 0);
    });
  });

  group('experience and levels', () {
    test('kills fill the bar, a full bar is a level, and it heals', () {
      final e = DungeonEngine(
        level: Levels.realm(World.synapse),
        motion: false,
      );
      final p = e.player;
      expect(p.level, 1);
      final levels = <int>[];
      e.onLevelUp = levels.add;
      p.hp = 1;
      final foe = inkblotAt(e, p.x + 1, p.y);
      e.damageForTest(foe, 99);
      expect(p.xp, 2);
      expect(levels, isEmpty);
      for (var i = 0; i < 4; i++) {
        e.damageForTest(inkblotAt(e, p.x + 1, p.y), 99);
      }
      expect(p.level, 2);
      expect(levels, [2]);
      expect(p.hp, p.maxHp);
      expect(p.xp, lessThan(p.xpNeeded));
    });

    test('levels carry through realms and make the hero stronger', () {
      final hero = Hero();
      final a = DungeonEngine(level: Levels.realm(World.synapse), hero: hero);
      final base = a.moveSpeed;
      hero.level = 5;
      expect(hero.maxHp, Hero.baseHp + 2);
      expect(a.moveSpeed, greaterThan(base));
      expect(a.critChance, greaterThan(0));
      final b = DungeonEngine(level: Levels.realm(World.alef), hero: hero);
      expect(b.player.level, 5);
      expect(b.player.hp, b.player.maxHp);
    });

    test('the level caps and the bar stays full', () {
      final e = DungeonEngine(motion: false);
      e.player.level = Hero.maxLevel;
      e.damageForTest(inkblotAt(e, e.player.x + 1, e.player.y), 99);
      expect(e.player.level, Hero.maxLevel);
      expect(e.player.xpFraction, 1.0);
    });
  });

  group('combat feel', () {
    test('a boss kill punches the camera in and slows time, then recovers', () {
      final w = World.synapse;
      final e = DungeonEngine(level: Levels.realm(w))
        ..skipToChamber(Levels.realm(w).chambers.length - 1);
      run(e, 2);
      final boss = e.boss!..hp = 1;
      e.damageForTest(boss, 5);
      expect(e.punch, greaterThan(0.5));
      expect(e.slow, greaterThan(0));
      final t0 = e.time;
      e.hitStop = 0;
      run(e, 0.5);
      // Slowed: less than half a second of game time passed in half a second.
      expect(e.time - t0, lessThan(0.4));
      run(e, 3);
      expect(e.slow, lessThanOrEqualTo(0));
      expect(e.punch, 0);
    });
  });
}
