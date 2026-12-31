import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:portfolio/dungeon/dungeon_engine.dart';
import 'package:portfolio/dungeon/dungeon_map.dart';
import 'package:portfolio/dungeon/dungeon_sprites.dart';
import 'package:portfolio/pixel/pixel_atlas.dart';
import 'package:portfolio/theme/palette.dart';

/// A sheet that fails to load leaves its character undrawn, so a missing
/// pubspec line or clip would ship unnoticed. These catch that.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Map<String, dynamic>> sheet(String id) async => jsonDecode(
    await rootBundle.loadString('assets/pixel/sprites/$id/sheet.json'),
  ) as Map<String, dynamic>;

  Future<void> expectClips(String id, List<String> clips) async {
    final meta = await sheet(id);
    final anims = meta['anims'] as Map<String, dynamic>;
    for (final c in clips) {
      expect(anims, contains(c), reason: '$id has no $c clip');
      final a = anims[c] as Map<String, dynamic>;
      expect((a['cell'] as List).length, 2);
      expect((a['pivot'] as List).length, 2);
      final bytes = await rootBundle.load('assets/pixel/sprites/$id/$c.webp');
      expect(bytes.lengthInBytes, greaterThan(100), reason: '$id/$c.webp');
      // Colours over their surface, a row to each of three facings.
      final image = await loadPixels('assets/pixel/sprites/$id/$c.webp');
      final cell = (a['cell'] as List).cast<int>();
      expect(image.width, cell[0] * (a['frames'] as int), reason: '$id/$c');
      expect(image.height, cell[1] * 3 * 2, reason: '$id/$c');
    }
    expect(meta['meters_per_px'], isA<num>());
    expect(meta['dirs'], 4);
    expect(meta['rows'], [0, 1, 3]);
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

  test('every icon the HUD asks for is in its atlas', () async {
    final icons = (await PixelAtlas.load('icons'))!;
    for (final name in [
      for (final b in Boon.values) b.name,
      ...['blade', 'dash', 'shield', 'sun', 'bolt', 'blink', 'wave', 'star'],
      ...['daggers', 'moon', 'knives', 'cyclone', 'pause'],
    ]) {
      expect(icons[name], isNotNull, reason: name);
    }
  });

  test('the dungeon has a banner for every realm', () async {
    final art = (await PixelAtlas.load('dungeon'))!;
    for (final name in ['hub', for (final w in World.values) w.name]) {
      expect(art['banner_$name'], isNotNull, reason: name);
    }
  });
}
