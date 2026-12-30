import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game/game_state.dart';
import '../i18n/app_language.dart';
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';
import '../widgets/stage_fx.dart';
import 'projects_gallery.dart' show kStacks;
import 'world_layout.dart';

/// World 4: Alef Delve. The mini-game is one fight from the real game: name
/// the Hebrew letter to hit the Shade, using the game's own hero, enemy and
/// cave art.
class AlefWorld extends StatelessWidget {
  const AlefWorld({super.key});

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    return WorldLevel(
      world: World.alef,
      title: s.adTitle,
      subtitle: s.adSub,
      gameTitle: s.adGameTitle,
      gameHint: s.adQuestion,
      game: const LetterBattle(),
      loot: s.adLoot,
      stack: kStacks[World.alef]!,
      footer: LevelNote(s.adPlatform, icon: Icons.phone_iphone),
    );
  }
}

/// A Hebrew letter with its English and French names.
typedef Letter = ({String glyph, String en, String fr});

const List<Letter> kLetters = [
  (glyph: 'א', en: 'Alef', fr: 'Aleph'),
  (glyph: 'ב', en: 'Bet', fr: 'Beth'),
  (glyph: 'ג', en: 'Gimel', fr: 'Guimel'),
  (glyph: 'ד', en: 'Dalet', fr: 'Daleth'),
  (glyph: 'ה', en: 'He', fr: 'Hé'),
  (glyph: 'ו', en: 'Vav', fr: 'Vav'),
  (glyph: 'ז', en: 'Zayin', fr: 'Zayin'),
  (glyph: 'ח', en: 'Chet', fr: 'Heth'),
  (glyph: 'ט', en: 'Tet', fr: 'Teth'),
  (glyph: 'י', en: 'Yod', fr: 'Yod'),
  (glyph: 'כ', en: 'Kaf', fr: 'Kaf'),
  (glyph: 'ל', en: 'Lamed', fr: 'Lamed'),
  (glyph: 'מ', en: 'Mem', fr: 'Mem'),
  (glyph: 'נ', en: 'Nun', fr: 'Noun'),
  (glyph: 'ס', en: 'Samekh', fr: 'Samekh'),
  (glyph: 'ע', en: 'Ayin', fr: 'Ayin'),
  (glyph: 'פ', en: 'Pe', fr: 'Pé'),
  (glyph: 'צ', en: 'Tsadi', fr: 'Tsadi'),
  (glyph: 'ק', en: 'Qof', fr: 'Qof'),
  (glyph: 'ר', en: 'Resh', fr: 'Resh'),
  (glyph: 'ש', en: 'Shin', fr: 'Shin'),
  (glyph: 'ת', en: 'Tav', fr: 'Tav'),
];

enum _Phase { fighting, won, lost }

class LetterBattle extends StatefulWidget {
  const LetterBattle({super.key, this.seed});

  /// Fixes the questions, for tests.
  final int? seed;

  static const shadeHp = 5;
  static const hearts = 3;

  @override
  State<LetterBattle> createState() => _LetterBattleState();
}

class _LetterBattleState extends State<LetterBattle>
    with SingleTickerProviderStateMixin {
  late final StageFx _fx = StageFx(this);

  /// Where the two fighters' hearts are on the stage.
  static const _heroAt = Offset(0.24, 0.62);
  static const _shadeAt = Offset(0.78, 0.55);

  @override
  void dispose() {
    _fx.dispose();
    super.dispose();
  }

  late final math.Random _rng = math.Random(widget.seed);
  int _hp = LetterBattle.shadeHp;
  int _hearts = LetterBattle.hearts;
  int _combo = 0;
  int _hits = 0;
  int _hurts = 0;
  _Phase _phase = _Phase.fighting;
  late int _answer;
  late List<int> _options;
  String? _feedback;
  bool _lastRight = false;

  @override
  void initState() {
    super.initState();
    _next();
  }

  void _next() {
    var a = _rng.nextInt(kLetters.length);
    // Never ask the same letter twice in a row.
    if (_feedback != null && a == _answer) a = (a + 1) % kLetters.length;
    _answer = a;
    final pool = List.generate(kLetters.length, (i) => i)..remove(a);
    pool.shuffle(_rng);
    _options = [a, ...pool.take(3)]..shuffle(_rng);
  }

  String _name(Letter l) => languageOf(context) == AppLanguage.fr ? l.fr : l.en;

  void _pick(int i) {
    if (_phase != _Phase.fighting) return;
    final s = stringsOf(context);
    final right = i == _answer;
    final glyph = kLetters[_answer].glyph;
    setState(() {
      if (i == _answer) {
        _combo++;
        _hits++;
        _hp = (_hp - (_combo >= 3 ? 2 : 1)).clamp(0, LetterBattle.shadeHp);
        _lastRight = true;
        _feedback = _combo >= 3 ? '${s.adHit} COMBO x$_combo' : s.adHit;
        if (_hp == 0) _phase = _Phase.won;
      } else {
        _combo = 0;
        _hurts++;
        _hearts--;
        _lastRight = false;
        _feedback = s.adMiss(_name(kLetters[_answer]));
        if (_hearts == 0) _phase = _Phase.lost;
      }
      if (_phase == _Phase.fighting) _next();
    });
    _fx.still = reduceMotion(context);
    if (right) {
      _fx.shoot(
        _heroAt,
        _shadeAt,
        _combo >= 3 ? const Color(0xFFFF7A2C) : const Color(0xFFFFC35A),
        glyph: glyph,
      );
    } else {
      _fx.shoot(_shadeAt, _heroAt, const Color(0xFF7A6CFF));
    }
    if (_phase == _Phase.won) {
      GameScope.read(context).unlock(Achievement.scribe);
      final p = paletteOf(context);
      _fx.confetti([p.coin, p.pink, p.cyan, p.world(World.alef)]);
    }
  }

  static final _digits = [
    LogicalKeyboardKey.digit1,
    LogicalKeyboardKey.digit2,
    LogicalKeyboardKey.digit3,
    LogicalKeyboardKey.digit4,
  ];

  /// 1 to 4 answer, once anything in the game has the focus.
  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final n = _digits.indexOf(e.logicalKey);
    if (e is! KeyDownEvent || n < 0 || _phase != _Phase.fighting) {
      return KeyEventResult.ignored;
    }
    _pick(_options[n]);
    return KeyEventResult.handled;
  }

  void _restart() => setState(() {
    _hp = LetterBattle.shadeHp;
    _hearts = LetterBattle.hearts;
    _combo = 0;
    _feedback = null;
    _phase = _Phase.fighting;
    _next();
  });

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final c = p.world(World.alef);
    final motion = !reduceMotion(context);
    final shake = motion ? const Duration(milliseconds: 420) : Duration.zero;

    final stage = Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(8)),
      child: AspectRatio(
        aspectRatio: 16 / 10,
        child: LayoutBuilder(
          builder: (context, box) => Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                'assets/worlds/alef_caves.webp',
                fit: BoxFit.cover,
                alignment: const Alignment(0, 0.3),
                excludeFromSemantics: true,
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.15),
                      Colors.black.withValues(alpha: 0.55),
                    ],
                  ),
                ),
              ),
              // The hero, flinching when hurt.
              Positioned(
                left: box.maxWidth * 0.06,
                bottom: 0,
                height: box.maxHeight * 0.72,
                child: TweenAnimationBuilder<double>(
                  key: ValueKey('hurt$_hurts'),
                  tween: Tween(begin: _hurts == 0 ? 1 : 0, end: 1),
                  duration: shake,
                  builder: (context, v, child) => Transform.translate(
                    offset: Offset(
                      -math.sin(v * math.pi * 5) * (1 - v) * 10,
                      0,
                    ),
                    child: ColorFiltered(
                      colorFilter: ColorFilter.mode(
                        p.danger.withValues(alpha: (1 - v) * 0.6),
                        BlendMode.srcATop,
                      ),
                      child: child,
                    ),
                  ),
                  child: Image.asset(
                    'assets/worlds/alef_hero.webp',
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              // The Shade, shaking when hit and fading when beaten.
              Positioned(
                right: box.maxWidth * 0.08,
                bottom: box.maxHeight * 0.02,
                height: box.maxHeight * 0.78,
                child: AnimatedOpacity(
                  opacity: _phase == _Phase.won ? 0.12 : 1,
                  duration: motion
                      ? const Duration(milliseconds: 700)
                      : Duration.zero,
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey('hit$_hits'),
                    tween: Tween(begin: _hits == 0 ? 1 : 0, end: 1),
                    duration: shake,
                    builder: (context, v, child) => Transform.translate(
                      offset: Offset(
                        math.sin(v * math.pi * 6) * (1 - v) * 14,
                        0,
                      ),
                      child: ColorFiltered(
                        colorFilter: ColorFilter.mode(
                          Colors.white.withValues(alpha: (1 - v) * 0.7),
                          BlendMode.srcATop,
                        ),
                        child: child,
                      ),
                    ),
                    child: Image.asset(
                      'assets/worlds/alef_shade.webp',
                      excludeFromSemantics: true,
                    ),
                  ),
                ),
              ),
              // Health readouts.
              Positioned(
                left: 8,
                top: 8,
                child: Semantics(
                  label: s.adHearts(_hearts),
                  excludeSemantics: true,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    color: Colors.black.withValues(alpha: 0.65),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${s.adHero} ',
                          style: hudStyle(size: 11.5, color: Colors.white),
                        ),
                        for (var i = 0; i < LetterBattle.hearts; i++)
                          Icon(
                            i < _hearts
                                ? Icons.favorite
                                : Icons.favorite_border,
                            size: 14,
                            color: const Color(0xFFFF4F8B),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 8,
                top: 8,
                width: math.min(170, box.maxWidth * 0.42),
                child: Semantics(
                  label: s.adShadeHp(_hp),
                  excludeSemantics: true,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    color: Colors.black.withValues(alpha: 0.65),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.adShade,
                          style: hudStyle(size: 11.5, color: Colors.white),
                        ),
                        const SizedBox(height: 4),
                        SegmentMeter(
                          value: _hp / LetterBattle.shadeHp,
                          segments: LetterBattle.shadeHp,
                          color: const Color(0xFFFF5A5A),
                          height: 12,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: StageFxPainter(_fx)),
                ),
              ),
              if (_phase != _Phase.fighting)
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: _phase == _Phase.won ? p.coin : p.danger,
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                    child: Text(
                      _phase == _Phase.won ? s.adWin : s.adLose,
                      style: hudStyle(
                        size: 14,
                        color: _phase == _Phase.won
                            ? const Color(0xFF0D0A1F)
                            : Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    final letter = kLetters[_answer];
    final question = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFF9F0DB), Color(0xFFE9D8B2)],
        ),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: c, width: 2),
      ),
      child: Row(
        children: [
          Container(
            width: 84,
            height: 84,
            alignment: Alignment.center,
            child: Text(
              letter.glyph,
              textDirection: TextDirection.rtl,
              style: bodyStyle(
                size: 60,
                color: const Color(0xFF2A1D10),
                weight: FontWeight.w600,
                height: 1.1,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              s.adQuestion,
              style: bodyStyle(
                size: 16,
                color: const Color(0xFF2A1D10),
                weight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    return Focus(
      onKeyEvent: _onKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          stage,
          const SizedBox(height: 12),
          if (_phase == _Phase.fighting) question,
          const SizedBox(height: 12),
          if (_phase == _Phase.fighting)
            LayoutBuilder(
              builder: (context, box) {
                final w = (box.maxWidth - 10) / 2;
                return Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  children: [
                    for (final o in _options)
                      SizedBox(
                        width: w,
                        child: GameButton(
                          key: ValueKey(
                            o == _answer ? 'option-correct' : 'option-$o',
                          ),
                          label: _name(kLetters[o]),
                          semanticLabel: s.adOption(_name(kLetters[o])),
                          color: p.panel,
                          onPressed: () => _pick(o),
                        ),
                      ),
                  ],
                );
              },
            )
          else
            Align(
              alignment: Alignment.centerLeft,
              child: GameButton(
                label: s.adAgain,
                icon: Icons.replay,
                color: c,
                onPressed: _restart,
              ),
            ),
          if (_feedback != null) ...[
            const SizedBox(height: 10),
            Semantics(
              liveRegion: true,
              child: Text(
                _feedback!,
                style: hudStyle(
                  size: 12,
                  color: _lastRight ? p.mint : p.danger,
                  height: 1.6,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
