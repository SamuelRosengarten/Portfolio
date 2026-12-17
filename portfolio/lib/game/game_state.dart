import 'package:flutter/material.dart';

import '../theme/palette.dart';

/// Everything a visitor can unlock while exploring the site.
enum Achievement {
  pressStart,
  explorer,
  dispatcher,
  timeTraveler,
  coastToCoast,
  scribe,
  savePoint,
  secretCode,
  debugger,
  treasure,
  champion,
}

/// The visitor's run: which achievements they unlocked and which worlds they
/// have entered. Lives only for the visit; nothing is stored or sent.
class GameState extends ChangeNotifier {
  final Set<Achievement> unlocked = {};
  final Set<World> visited = {};

  /// The most recent unlock, for the toast. Cleared once it has been shown.
  Achievement? fresh;

  /// Coins picked up and bugs squashed in the dungeon.
  int bonus = 0;

  int get coins => unlocked.length * 100 + bonus;

  void addBonus(int n) {
    bonus += n;
    notifyListeners();
  }

  /// Unlocks [a] if it is new. Returns whether it was.
  bool unlock(Achievement a) {
    if (!unlocked.add(a)) return false;
    fresh = a;
    notifyListeners();
    return true;
  }

  void visit(World w) {
    if (!visited.add(w)) return;
    notifyListeners();
    if (visited.length == World.values.length) unlock(Achievement.explorer);
  }

  void clearFresh() => fresh = null;
}

class GameScope extends InheritedNotifier<GameState> {
  const GameScope({super.key, required GameState state, required super.child})
    : super(notifier: state);

  /// Subscribes the caller to changes.
  static GameState of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<GameScope>();
    assert(scope != null, 'No GameScope found in context');
    return scope!.notifier!;
  }

  /// Reads without subscribing, for callbacks.
  static GameState read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<GameScope>();
    assert(scope != null, 'No GameScope found in context');
    return scope!.notifier!;
  }
}
