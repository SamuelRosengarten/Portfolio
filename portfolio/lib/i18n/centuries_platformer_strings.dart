import 'app_language.dart';
import 'strings.dart';

/// The words of the Shared Centuries platformer. The eras, the evidence
/// labels and the Wraith's name come from [Strings], as on the site.
extension CenturiesPlatformerStrings on Strings {
  bool get _fr => lang == AppLanguage.fr;

  String get cpRun => _fr ? 'courir' : 'run';
  String get cpJump => _fr ? 'sauter, deux fois' : 'jump, twice';
  String get cpDash => _fr ? 'foncer' : 'dash';
  String get cpSpaceKey => _fr ? 'Espace' : 'Space';
  String get cpShiftKey => _fr ? 'Maj' : 'Shift';
  String get cpGoal => _fr
      ? 'Retrouve les pages perdues et rallume les lanternes.'
      : 'Find the lost pages and light the lanterns.';

  String cpPages(int n, int all) =>
      _fr ? '$n pages retrouvées sur $all' : '$n of $all pages found';
  String cpHearts(int n, int all) =>
      _fr ? '$n cœurs sur $all' : '$n of $all hearts';
  String cpLanterns(int n, int all) =>
      _fr ? '$n grandes lanternes sur $all' : '$n of $all great lanterns';

  String get cpSealed => _fr ? 'AFFIRMATION SCELLÉE' : 'SEALED CLAIM';
  String get cpChoose => _fr
      ? 'Que disent les sources ? Saute sur la bonne réponse.'
      : 'What does the evidence say? Jump onto the answer.';
  String get cpTryAgain => _fr
      ? 'Pas tout à fait. Essaie une autre réponse.'
      : 'Not quite. Try another answer.';

  /// The claim of each era, and why its label is the right one.
  List<({String claim, String why})> get cpClaims => _fr
      ? const [
          (
            claim:
                "L'hébreu et l'arabe font partie de la même famille de "
                'langues.',
            why:
                'Ce sont deux langues sémitiques. «\u00A0Shalom\u00A0» et «\u00A0salam\u00A0» '
                'ont la même racine.',
          ),
          (
            claim:
                'La légende raconte que Rome fut fondée par des jumeaux '
                'nourris par une louve.',
            why:
                "Les Romains aimaient ce récit, mais aucune trace ne le "
                "confirme\u00A0: c'est une tradition.",
          ),
          (
            claim:
                "L'art de fabriquer le papier est arrivé à Bagdad par "
                "l'est.",
            why:
                'Né en Chine, il est passé par Samarcande. Vers 800, Bagdad '
                'faisait son propre papier.',
          ),
          (
            claim:
                'Avant 1492, les savants croyaient que la Terre était '
                'plate.',
            why:
                "Ils la savaient ronde depuis l'Antiquité, et en avaient "
                'même mesuré le tour.',
          ),
        ]
      : const [
          (
            claim: 'Hebrew and Arabic belong to the same family of languages.',
            why:
                'Both are Semitic languages. “Shalom” and “salam” grow from '
                'the same root.',
          ),
          (
            claim:
                'Legend tells that Rome was founded by twins raised by a '
                'wolf.',
            why:
                'Romans loved the story, but nothing found so far confirms '
                'it: it is a tradition.',
          ),
          (
            claim: 'The craft of making paper reached Baghdad from the east.',
            why:
                'It began in China and came through Samarkand. By about 800, '
                'Baghdad made its own.',
          ),
          (
            claim: 'Before 1492, scholars believed that the Earth was flat.',
            why:
                'They had known it was round since ancient times, and had '
                'even measured it.',
          ),
        ];

  String get cpWraithHint => _fr
      ? "On n'arrête pas le temps, on l'éclaire. Touche les quatre lanternes, "
            "l'une après l'autre."
      : 'Time cannot be fought, only lit. Reach the four lanterns, one after '
            'the other.';
  String get cpOutside => _fr ? 'Hors du temps' : 'Outside time';
  String get cpUndone =>
      _fr ? 'Le temps reprend son cours' : 'Time runs true again';
  String get cpCarried => _fr
      ? 'La dernière lanterne te ramène.'
      : 'The last lantern brings you back.';
}
