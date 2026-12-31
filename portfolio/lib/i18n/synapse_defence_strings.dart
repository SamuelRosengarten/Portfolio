import '../realms/synapse_engine.dart' show FoeKind, GuideKind;
import 'app_language.dart';
import 'strings.dart';

/// The words of the Synapse OS tower defence.
extension SynapseDefenceStrings on Strings {
  bool get _french => lang == AppLanguage.fr;

  String get defGoal => _french
      ? 'Poste des guides sur les socles pour arrêter les réservations en '
            'double avant le comptoir des départs.'
      : 'Post guides on the pads to stop the double-bookings before they '
            'reach the departures desk.';
  String get defHintMouse => _french ? 'Souris' : 'Mouse';
  String get defHintMouseBody => _french
      ? 'Clique sur un socle, puis choisis un guide.'
      : 'Click a pad, then pick a guide.';
  String get defHintKeys => _french ? 'Clavier' : 'Keyboard';
  String get defHintKeysBody => _french
      ? 'Flèches pour choisir un socle, 1 2 3 pour poster un guide, '
            'Espace pour lancer la vague.'
      : 'Arrows to pick a pad, 1 2 3 to post a guide, Space to start the '
            'wave.';

  String defWave(int n, int total) =>
      _french ? 'VAGUE $n/$total' : 'WAVE $n/$total';
  String get defStart => _french ? 'Lancer la vague' : 'Start the wave';
  String get defPostFirst =>
      _french ? "Poste d'abord un guide" : 'Post a guide first';
  String defStartBonus(int coins) =>
      _french ? 'Lancer la vague (+$coins)' : 'Start the wave (+$coins)';
  String defLeft(int n) =>
      _french ? (n == 1 ? 'Encore 1' : 'Encore $n') : '$n left';
  String get defSpeed => _french ? 'Vitesse' : 'Speed';
  String defHearts(int n) => _french ? '$n cœurs' : '$n hearts';

  String get defUpgrade => _french ? 'Former' : 'Train';
  String get defSell => _french ? 'Libérer' : 'Release';
  String get defTopLevel => _french ? 'Niveau maximum' : 'Top level';
  String defLevel(int n) => _french ? 'Niveau $n' : 'Level $n';

  String defGuide(GuideKind k) => switch (k) {
    GuideKind.lea => 'Léa',
    GuideKind.marc => 'Marc',
    GuideKind.amira => 'Amira',
  };
  String defGuideDoes(GuideKind k) => switch (k) {
    GuideKind.lea => _french ? 'Rapide, une cible' : 'Fast, one target',
    GuideKind.marc => _french ? 'Lent, toute la zone' : 'Slow, hits an area',
    GuideKind.amira => _french ? 'Lumière qui ralentit' : 'Light that slows',
  };

  /// Said the first time each kind of foe walks in.
  String? defNews(FoeKind k) => switch (k) {
    FoeKind.duplicate =>
      _french
          ? 'Les doublons se séparent en deux quand on les arrête.'
          : 'Duplicates split in two when stopped.',
    FoeKind.late =>
      _french
          ? 'Les retardataires filent vite. Amira les ralentit.'
          : 'Latecomers run fast. Amira slows them down.',
    FoeKind.overbook =>
      _french
          ? 'La surréservation est blindée. Marc et Amira passent au travers.'
          : 'Overbookings wear armour. Marc and Amira get through it.',
    _ => null,
  };
  String get defSecondGate => _french
      ? "Une deuxième porte s'ouvre en haut."
      : 'A second gate opens at the top.';
  String get defBossSplits => _french
      ? 'Il se dédouble : la cloche de Marc touche les deux.'
      : 'It splits in two: Marc’s bell hits both halves.';

  String get defWaveClear => _french ? 'VAGUE ARRÊTÉE' : 'WAVE STOPPED';
  String get defLost => _french ? 'LE COMPTOIR DÉBORDE' : 'THE DESK IS SWAMPED';
  String get defLostBody => _french
      ? 'On reprend cette vague. Tes guides restent en poste et tu reçois des '
            'pièces de plus.'
      : 'Same wave again. Your guides stay posted and you get extra coins.';
  String get defWon => _french ? 'SAISON SAUVÉE' : 'SEASON SAVED';
  String get defWonBody =>
      _french ? 'Chaque départ a son guide.' : 'Every departure has its guide.';
}
