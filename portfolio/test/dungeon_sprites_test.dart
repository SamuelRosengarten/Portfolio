import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/dungeon/dungeon_engine.dart';
import 'package:portfolio/dungeon/dungeon_map.dart';
import 'package:portfolio/dungeon/dungeon_sprites.dart';
import 'package:portfolio/theme/palette.dart';

/// The rendered models load silently and fall back to the drawn ones, so a
/// missing pubspec line or clip would ship unnoticed. These catch that.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Map<String, dynamic>> sheet(String id) async => jsonDecode(
    await rootBundle.loadString('assets/dungeon/sprites/$id/sheet.json'),
  ) as Map<String, dynamic>;

  Future<void> expectClips(String id, List<String> clips) async {
    final meta = await sheet(id);
    final anims = meta['anims'] as Map<String, dynamic>;
    for (final c in clips) {
      expect(anims, contains(c), reason: '$id has no $c clip');
      final a = anims[c] as Map<String, dynamic>;
      expect((a['cell'] as List).length, 2);
      expect((a['pivot'] as List).length, 2);
      final bytes = await rootBundle.load('assets/dungeon/sprites/$id/$c.webp');
      expect(bytes.lengthInBytes, greaterThan(1000), reason: '$id/$c.webp');
    }
    expect(meta['meters_per_px'], isA<num>());
    expect(meta['dirs'], 8);
  }

  test('every hero class has a sheet with every move', () async {
    for (final c in HeroClass.values) {
      await expectClips(SpriteBank.heroId(c), [
        'idle',
        'run',
        'atk1',
        'atk2',
        'atk3',
        'dash',
        'bash',
        'ult',
        'hit',
        'death',
      ]);
    }
  });

  test('every enemy in every realm has a sheet it can fight with', () async {
    final ids = {
      for (final k in EnemyKind.values)
        for (final w in [null, ...World.values]) SpriteBank.enemyId(k, w),
    };
    for (final id in ids) {
      await expectClips(id, ['idle', 'run', 'attack', 'hit', 'death']);
    }
  });

  test('the archivist has a sheet', () async {
    await expectClips('archivist', ['idle', 'talk']);
  });

  test('the baked stone is there for every biome', () async {
    for (final key in [
      'top',
      'hub_floor',
      'hub_wall',
      for (final w in World.values) ...['${w.name}_floor', '${w.name}_wall'],
    ]) {
      final bytes = await rootBundle.load('assets/dungeon/env/$key.webp');
      expect(bytes.lengthInBytes, greaterThan(1000), reason: key);
    }
  });
}
