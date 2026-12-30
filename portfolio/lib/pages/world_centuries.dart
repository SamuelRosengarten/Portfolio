import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/game_state.dart';
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';
import '../widgets/stage_fx.dart';
import 'projects_gallery.dart' show kStacks;
import 'world_layout.dart';

/// World 2: Shared Centuries. The mini-game warps through the site's eight
/// eras, using the site's own era illustrations.
class CenturiesWorld extends StatelessWidget {
  const CenturiesWorld({super.key});

  static final Uri site = Uri.parse('https://sharedcenturies.ca');

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final labels = [
      (s.scLabelEstablished, p.mint),
      (s.scLabelDebated, p.coin),
      (s.scLabelTradition, p.cyan),
      (s.scLabelNotSupported, p.danger),
    ];
    return WorldLevel(
      world: World.centuries,
      title: s.scHeadline,
      subtitle: s.scSubhead,
      gameTitle: s.scGameTitle,
      gameHint: s.scGameHint,
      game: const _TimeGames(),
      loot: s.scLoot,
      stack: kStacks[World.centuries]!,
      extra: GamePanel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Eyebrow(s.scLegendLabel, color: p.cyan),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (label, color) in labels)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: color, width: 2),
                      color: color.withValues(alpha: 0.14),
                    ),
                    child: Text(
                      label,
                      style: bodyStyle(
                        size: 13.5,
                        color: p.ink,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      footer: Align(
        alignment: Alignment.centerLeft,
        child: GameLinkButton(
          label: s.scVisit,
          uri: site,
          color: p.world(World.centuries),
        ),
      ),
    );
  }
}

class TimeWarp extends StatefulWidget {
  const TimeWarp({super.key});

  static const images = [
    'patriarchs',
    'kingdoms',
    'rome',
    'caliphates',
    'crusades',
    'ottomans',
    'mandate',
    'since-2000',
  ];

  @override
  State<TimeWarp> createState() => _TimeWarpState();
}

class _TimeWarpState extends State<TimeWarp> {
  int _era = 0;
  final Set<int> _seen = {0};

  void _go(int i) {
    if (i < 0 || i >= TimeWarp.images.length) return;
    setState(() {
      _era = i;
      _seen.add(i);
    });
    if (_seen.length == TimeWarp.images.length) {
      GameScope.read(context).unlock(Achievement.timeTraveler);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final c = p.world(World.centuries);
    final era = s.scEras[_era];
    final motion = !reduceMotion(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: p.edge, width: 3),
          ),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: ClipRect(
              child: AnimatedSwitcher(
                duration: motion
                    ? const Duration(milliseconds: 420)
                    : Duration.zero,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: ScaleTransition(
                    scale: Tween(begin: 1.18, end: 1.0).animate(
                      CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
                    ),
                    child: child,
                  ),
                ),
                child: Stack(
                  key: ValueKey(_era),
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/shared_centuries/${TimeWarp.images[_era]}.webp',
                      fit: BoxFit.cover,
                      semanticLabel: era.title,
                    ),
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        color: Colors.black.withValues(alpha: 0.6),
                        child: Text(
                          s.scAiNote,
                          style: bodyStyle(size: 11, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(14),
          color: p.inset,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(era.date, style: hudStyle(size: 12, color: c)),
              const SizedBox(height: 6),
              Text(
                era.title,
                style: bodyStyle(
                  size: 18,
                  color: p.ink,
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        // The timeline: one stop per era, filled once seen.
        Row(
          children: [
            for (var i = 0; i < TimeWarp.images.length; i++) ...[
              if (i > 0)
                Expanded(
                  child: Container(
                    height: 3,
                    color: _seen.contains(i) ? c : p.faint,
                  ),
                ),
              Semantics(
                button: true,
                selected: i == _era,
                label: '${s.scEraButton(i + 1)}: ${s.scEras[i].title}',
                excludeSemantics: true,
                child: GestureDetector(
                  onTap: () => _go(i),
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: i == _era
                            ? p.coin
                            : (_seen.contains(i) ? c : p.inset),
                        border: Border.all(color: p.edge, width: 2),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            GameButton(
              label: '◀',
              compact: true,
              color: c,
              semanticLabel: s.scPrevious,
              onPressed: _era > 0 ? () => _go(_era - 1) : null,
            ),
            GameButton(
              label: '▶',
              compact: true,
              color: c,
              semanticLabel: s.scNext,
              onPressed: _era < TimeWarp.images.length - 1
                  ? () => _go(_era + 1)
                  : null,
            ),
            Text(
              s.scSeen(_seen.length),
              style: hudStyle(size: 12, color: p.ink),
            ),
          ],
        ),
      ],
    );
  }
}

/// The two ways to play with the eras, behind a pair of tabs.
class _TimeGames extends StatefulWidget {
  const _TimeGames();

  @override
  State<_TimeGames> createState() => _TimeGamesState();
}

class _TimeGamesState extends State<_TimeGames> {
  bool _order = false;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final c = p.world(World.centuries);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (label, icon, order) in [
              (s.scExplore, Icons.travel_explore_rounded, false),
              (s.scOrder, Icons.swap_vert_rounded, true),
            ])
              GameButton(
                key: ValueKey(order ? 'time-order' : 'time-explore'),
                label: label,
                icon: icon,
                compact: true,
                color: _order == order ? c : p.faint,
                onPressed: () => setState(() => _order = order),
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (_order) const EraOrder() else const TimeWarp(),
      ],
    );
  }
}

/// Five of the eras, shuffled and undated, to tap from oldest to newest.
class EraOrder extends StatefulWidget {
  const EraOrder({super.key, this.seed});

  /// Fixes the shuffle, for tests.
  final int? seed;

  static const count = 5;

  @override
  State<EraOrder> createState() => _EraOrderState();
}

class _EraOrderState extends State<EraOrder>
    with SingleTickerProviderStateMixin {
  late final math.Random _rng = math.Random(widget.seed);
  late final StageFx _fx = StageFx(this);
  late List<int> _cards;
  final List<int> _placed = [];
  int _misses = 0;
  int? _wrong;

  @override
  void initState() {
    super.initState();
    _deal();
  }

  @override
  void dispose() {
    _fx.dispose();
    super.dispose();
  }

  void _deal() {
    final all = List.generate(TimeWarp.images.length, (i) => i)..shuffle(_rng);
    _cards = all.take(EraOrder.count).toList();
    _placed.clear();
    _misses = 0;
    _wrong = null;
  }

  bool get _won => _placed.length == _cards.length;

  void _tap(int era) {
    if (_placed.contains(era)) return;
    final next = _cards.where((e) => !_placed.contains(e)).reduce(math.min);
    setState(() {
      if (era == next) {
        _placed.add(era);
        _wrong = null;
      } else {
        _misses++;
        _wrong = era;
      }
    });
    if (_won) {
      final p = paletteOf(context);
      _fx
        ..still = reduceMotion(context)
        ..confetti([p.coin, p.cyan, p.mint, p.pink]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final c = p.world(World.centuries);
    final motion = !reduceMotion(context);
    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              liveRegion: true,
              child: Text(
                _won
                    ? '★ ${s.scOrderWon(_misses)}'
                    : _wrong != null
                    ? s.scOrderWrong
                    : s.scOrderHint,
                style: bodyStyle(
                  size: 15.5,
                  color: _won ? p.mint : (_wrong != null ? p.danger : p.ink),
                  weight: FontWeight.w600,
                ),
              ),
            ),
            const SizedBox(height: 12),
            for (final era in _cards) ...[
              TweenAnimationBuilder<double>(
                key: ValueKey('era-$era-${_wrong == era ? _misses : 0}'),
                tween: Tween(begin: _wrong == era && motion ? 0 : 1, end: 1),
                duration: const Duration(milliseconds: 380),
                builder: (context, v, child) => Transform.translate(
                  offset: Offset(math.sin(v * math.pi * 5) * (1 - v) * 9, 0),
                  child: child,
                ),
                child: _EraCard(
                  key: ValueKey('era-card-$era'),
                  image: TimeWarp.images[era],
                  title: s.scEras[era].title,
                  date: _placed.contains(era) ? s.scEras[era].date : null,
                  rank: _placed.indexOf(era) + 1,
                  color: c,
                  onTap: () => _tap(era),
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (_won)
              Align(
                alignment: Alignment.centerLeft,
                child: GameButton(
                  label: s.scShuffle,
                  icon: Icons.shuffle_rounded,
                  compact: true,
                  color: p.coin,
                  onPressed: () => setState(_deal),
                ),
              ),
          ],
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(painter: StageFxPainter(_fx)),
          ),
        ),
      ],
    );
  }
}

class _EraCard extends StatelessWidget {
  const _EraCard({
    super.key,
    required this.image,
    required this.title,
    required this.date,
    required this.rank,
    required this.color,
    required this.onTap,
  });

  final String image;
  final String title;

  /// Shown once the card is in its place.
  final String? date;
  final int rank;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final placed = date != null;
    return Semantics(
      button: true,
      enabled: !placed,
      label: placed ? '$rank. $title, $date' : title,
      excludeSemantics: true,
      onTap: placed ? null : onTap,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: placed ? null : onTap,
          child: Ink(
            decoration: BoxDecoration(
              color: p.inset,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: placed ? p.coin : color.withValues(alpha: 0.5),
                width: 1.5,
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 64),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(6.5),
                    ),
                    child: Image.asset(
                      'assets/shared_centuries/$image.webp',
                      width: 104,
                      height: 64,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            style: bodyStyle(
                              size: 15,
                              color: p.ink,
                              weight: FontWeight.w600,
                            ),
                          ),
                          if (placed)
                            Text(
                              date!,
                              style: hudStyle(size: 11.5, color: p.coin),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (placed)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Text(
                        '$rank',
                        style: displayStyle(size: 24, color: p.coin),
                      ),
                    )
                  else
                    const SizedBox(width: 12),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
