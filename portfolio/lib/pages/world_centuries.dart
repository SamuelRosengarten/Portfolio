import 'package:flutter/material.dart';

import '../game/game_state.dart';
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';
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
      game: const TimeWarp(),
      loot: s.scLoot,
      stack: const [
        'Next.js 16',
        'TypeScript',
        'next-intl',
        'MapLibre',
        'Three.js',
        'Pagefind',
        'Zod',
      ],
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
