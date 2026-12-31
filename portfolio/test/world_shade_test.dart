import 'dart:ui' show Color;

import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/dungeon/dungeon_map.dart';
import 'package:portfolio/dungeon/world_shade.dart';
import 'package:portfolio/theme/palette.dart';

double _sum((double, double, double) l) => l.$1 + l.$2 + l.$3;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('baked light fades with distance and does not pass through walls', () {
    final map = Levels.hub;
    final lit = LevelLight.bake(map, [
      GlowLight.of(8, 11.5, 6, const Color(0xFFFFFFFF), 3),
    ]);
    final near = _sum(lit.at(8.5, 11.5));
    final far = _sum(lit.at(12.5, 11.5));
    expect(near, greaterThan(far));
    expect(far, greaterThan(0));
    // Straight down through the hall's bottom wall, into the undercroft.
    final below = LevelLight.bake(map, [
      GlowLight.of(10, 15.5, 6, const Color(0xFFFFFFFF), 3),
    ]);
    expect(_sum(below.at(10.5, 19.6)), 0);
    expect(_sum(below.at(10.5, 12.0)), greaterThan(0));
    lit.dispose();
    below.dispose();
  });

  test('bounced light fills in shade, and still stays in its room', () {
    final map = Levels.hub;
    final lamp = [GlowLight.of(10, 15.5, 6, const Color(0xFFFFFFFF), 3)];
    final plain = LevelLight.bake(map, lamp);
    final full = LevelLight.bake(map, lamp, bounce: true);
    expect(_sum(full.at(6.5, 12)), greaterThan(_sum(plain.at(6.5, 12))));
    expect(_sum(full.at(10.5, 20.5)), 0);
    plain.dispose();
    full.dispose();
  });

  test('a pillar throws a shadow', () {
    final map = Levels.realm(World.synapse);
    // A pillar stands at (21, 9); the light is level with it, to the west.
    expect(map.propAt(const Cell(21, 9))?.kind, PropKind.pillar);
    final lit = LevelLight.bake(map, [
      GlowLight.of(19.0, 9.62, 8, const Color(0xFFFFFFFF), 3),
    ]);
    final shaded = _sum(lit.at(22.6, 9.62));
    final open = _sum(lit.at(22.6, 7.2));
    expect(open, greaterThan(shaded * 3));
    lit.dispose();
  });

  test('every level has room above its walls for their faces', () {
    // A wall face is drawn 1.5 tiles tall over solid rock. If another room
    // were closer than that, the face would cover its floor.
    for (final m in [
      Levels.hub,
      for (final w in World.values) Levels.realm(w),
    ]) {
      for (var y = 0; y < m.height; y++) {
        for (var x = 0; x < m.width; x++) {
          if (!m.isFloor(Cell(x, y)) || m.isFloor(Cell(x, y - 1))) continue;
          expect(m.isFloor(Cell(x, y - 2)), isFalse, reason: '${m.id} $x,$y');
          expect(y, greaterThanOrEqualTo(2), reason: '${m.id} $x,$y');
        }
      }
    }
  });
}
