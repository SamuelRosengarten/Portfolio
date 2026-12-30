import 'package:flutter/material.dart';

import '../i18n/strings.dart';
import '../theme/palette.dart';
import 'road_trip.dart';
import 'projects_gallery.dart' show kStacks;
import 'world_layout.dart';

/// World 3: Across Canada. The mini-game drives from Victoria to St. John's
/// past the app's own painted scenes, stamping a passport at each province.
class CanadaWorld extends StatelessWidget {
  const CanadaWorld({super.key});

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    return WorldLevel(
      world: World.canada,
      alt: true,
      title: s.acTitle,
      subtitle: s.acSub,
      gameTitle: s.acGameTitle,
      gameHint: s.acGameHint,
      game: const RoadTrip(),
      loot: s.acLoot,
      stack: kStacks[World.canada]!,
      footer: LevelNote(s.acPrivate),
    );
  }
}
