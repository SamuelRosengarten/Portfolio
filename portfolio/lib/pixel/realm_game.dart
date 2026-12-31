import 'package:flutter/widgets.dart';

/// How a realm's game went, for the reward card.
class RealmStats {
  const RealmStats({
    required this.elapsed,
    required this.score,
    required this.hits,
  });

  /// Seconds played.
  final double elapsed;

  /// Foes stopped, pages found, photos taken: whatever the game counts.
  final int score;

  /// Times the player was hit, or let something through.
  final int hits;
}

/// A realm that is a game of its own kind, played over the hall in place of
/// the dungeon crawl. The host shows the pause menu, the reward card and the
/// project window; the game only plays.
abstract class RealmGame extends StatefulWidget {
  const RealmGame({
    super.key,
    required this.focusNode,
    required this.paused,
    required this.onDone,
    required this.onPause,
  });

  /// The keyboard. The game puts its [Focus] on this node, and the host
  /// gives it the focus.
  final FocusNode focusNode;

  /// Hold everything still: a menu or a window is open over the game.
  final bool paused;

  /// The realm is won. Called once.
  final ValueChanged<RealmStats> onDone;

  /// The player pressed Escape.
  final VoidCallback onPause;
}
