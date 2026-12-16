import 'package:flutter/material.dart';

import '../game/game_state.dart';
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';

/// The player sprite: a welder with goggles pushed up and a leather apron.
final List<String> kPlayerSprite = mirrored(const [
  '...kkk',
  '..khhh',
  '.khhhh',
  '.kgggg',
  '.kgwgk',
  '.kssss',
  '.ksess',
  '.kssss',
  '..kssm',
  '...kss',
  '..kbbb',
  '.kbbbo',
  'kssboo',
  '.kkooo',
  '..kook',
  '..kkk.',
]);

Map<String, Color> playerColors(AppPalette p) => {
  'k': const Color(0xFF0D0A1F),
  'h': const Color(0xFF4A3222),
  'g': p.dark ? const Color(0xFF43C6FF) : const Color(0xFF1C8FD0),
  'w': Colors.white,
  's': const Color(0xFFF2C29B),
  'e': const Color(0xFF0D0A1F),
  'm': const Color(0xFFC97B63),
  'b': p.dark ? const Color(0xFFFF4F8B) : const Color(0xFFD6246A),
  'o': const Color(0xFF8A5A2B),
};

/// The title screen (one window tall) followed by the player card.
class AboutSection extends StatefulWidget {
  const AboutSection({super.key, this.startSignal});

  /// Bumped by `Home` when Enter is pressed on the title screen.
  final Listenable? startSignal;

  @override
  State<AboutSection> createState() => _AboutSectionState();
}

class _AboutSectionState extends State<AboutSection> {
  final _playerKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    widget.startSignal?.addListener(_start);
  }

  @override
  void dispose() {
    widget.startSignal?.removeListener(_start);
    super.dispose();
  }

  void _start() {
    GameScope.read(context).unlock(Achievement.pressStart);
    final target = _playerKey.currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      duration: reduceMotion(context)
          ? Duration.zero
          : const Duration(milliseconds: 650),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _TitleScreen(onStart: _start),
        KeyedSubtree(key: _playerKey, child: const _PlayerCard()),
      ],
    );
  }
}

class _TitleScreen extends StatelessWidget {
  const _TitleScreen({required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final phone = isPhone(context);
    final viewport = ViewportHeight.maybeOf(context) ?? 700;
    final width = MediaQuery.sizeOf(context).width;
    // Short windows (a laptop with the browser chrome, a phone on its side)
    // get a tighter title so PRESS START stays above the fold.
    final short = viewport < 720;
    final ground = viewport * (short ? 0.16 : 0.28);
    final big = phone ? 44.0 : (short ? 64.0 : 96.0);
    final mid = phone ? 26.0 : (short ? 38.0 : 54.0);
    final gap = short ? 0.6 : 1.0;

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: viewport),
      child: Container(
        color: p.bg,
        width: double.infinity,
        child: Stack(
          children: [
            Positioned.fill(
              child: Ticking(
                builder: (context, t) => CustomPaint(
                  painter: SkyPainter(t: t, palette: p),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: ground,
              child: CustomPaint(painter: MountainsPainter(palette: p)),
            ),
            Positioned(
              left: pageGutter(width),
              bottom: ground * 6 / 16,
              width: phone ? 44 : 64,
              height: phone ? 58 : 85,
              child: ExcludeSemantics(
                child: Ticking(
                  builder: (context, t) => Transform.translate(
                    offset: Offset(0, (t * 2).floor().isEven ? 0 : -3),
                    child: CustomPaint(
                      painter: SpritePainter(kPlayerSprite, playerColors(p)),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                pageGutter(width),
                (phone ? 48 : 72) * gap,
                pageGutter(width),
                ground + 24 * gap,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 980),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        s.titleKicker,
                        textAlign: TextAlign.center,
                        style: pixelStyle(size: phone ? 8 : 12, color: p.cyan),
                      ),
                      SizedBox(height: (phone ? 22 : 32) * gap),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'SAMUEL',
                          style: pixelStyle(
                            size: big,
                            color: p.ink,
                            height: 1.1,
                            shadows: [
                              Shadow(color: p.pink, offset: Offset(phone ? 4 : 8, phone ? 4 : 8)),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: (phone ? 10 : 16) * gap),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'ROSENGARTEN',
                          style: pixelStyle(
                            size: mid,
                            color: p.coin,
                            height: 1.1,
                            shadows: [
                              Shadow(color: p.shadow, offset: Offset(phone ? 3 : 6, phone ? 3 : 6)),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: (phone ? 28 : 40) * gap),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 620),
                        child: PixelPanel(
                          shadow: 6,
                          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '▶ ${s.heroGreeting}',
                                style: bodyStyle(
                                  size: phone ? 18 : 20,
                                  color: p.ink,
                                  weight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                s.heroTagline,
                                style: bodyStyle(
                                  size: phone ? 15.5 : 17,
                                  color: p.dim,
                                  height: 1.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: (phone ? 28 : 36) * gap),
                      PixelButton(
                        label: s.pressStart,
                        icon: Icons.play_arrow_rounded,
                        onPressed: onStart,
                      ),
                      const SizedBox(height: 14),
                      Blink(
                        child: Text(
                          s.pressStartHint,
                          style: pixelStyle(size: 10, color: p.dim),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard();

  static const _tools = [
    'TypeScript',
    'React',
    'Next.js',
    'Flutter',
    'Dart',
    'Swift',
    'SwiftUI',
    'PostgreSQL',
    'Supabase',
    'SQLite',
    'Tauri',
    'Ollama',
    'Three.js',
    'MapLibre',
    'Vitest',
    'Git',
  ];

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final phone = isPhone(context);

    final character = PixelPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(s.playerEyebrow, color: p.pink),
          const SizedBox(height: 16),
          Center(
            child: Container(
              width: 150,
              height: 150,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: p.inset,
                border: Border.all(color: p.edge, width: 3),
              ),
              child: ExcludeSemantics(
                child: CustomPaint(
                  painter: SpritePainter(kPlayerSprite, playerColors(p)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Samuel Rosengarten',
            style: bodyStyle(size: 22, color: p.ink, weight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(s.playerClass, style: bodyStyle(size: 15, color: p.dim, height: 1.4)),
          Text(s.homeBase, style: bodyStyle(size: 15, color: p.dim, height: 1.4)),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            color: p.mint,
            child: Text(
              s.openToInternships,
              style: pixelStyle(size: 8, color: p.onFill(p.mint), height: 1.6),
            ),
          ),
          const SizedBox(height: 22),
          Text(s.statsLabel, style: pixelStyle(size: 10, color: p.coin)),
          const SizedBox(height: 12),
          for (final (label, value, color) in [
            (s.statWeb, 0.9, p.pink),
            (s.statMobile, 0.8, p.cyan),
            (s.statAi, 0.7, p.world(World.synapse)),
            (s.statCraft, 1.0, p.coin),
          ]) ...[
            Text(label, style: bodyStyle(size: 14, color: p.ink, weight: FontWeight.w500)),
            const SizedBox(height: 6),
            SegmentMeter(value: value, color: color),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );

    final bio = PixelPanel(
      child: Text(s.aboutBio, style: bodyStyle(size: phone ? 16 : 17.5, color: p.ink, height: 1.6)),
    );

    final inventory = PixelPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(s.inventoryLabel, color: p.cyan),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final t in _tools) ItemSlot(t)],
          ),
        ],
      ),
    );

    final quests = PixelPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(s.questLog, color: p.mint),
          const SizedBox(height: 14),
          _Quest(status: s.questCleared, color: p.mint, done: true, title: s.pathBeforeTitle, body: s.pathBeforeBody),
          _Quest(status: s.questActive, color: p.coin, title: s.pathNowTitle, body: s.pathNowBody),
          _Quest(status: s.questNext, color: p.pink, title: s.pathNextTitle, body: s.pathNextBody),
          _Quest(status: s.questLocked, color: p.dim, title: s.pathAfterTitle, body: s.pathAfterBody, last: true),
        ],
      ),
    );

    return SectionFrame(
      background: p.deep,
      child: phone || MediaQuery.sizeOf(context).width < 980
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                character,
                const SizedBox(height: 16),
                bio,
                const SizedBox(height: 16),
                inventory,
                const SizedBox(height: 16),
                quests,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 360, child: character),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      bio,
                      const SizedBox(height: 16),
                      inventory,
                      const SizedBox(height: 16),
                      quests,
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _Quest extends StatelessWidget {
  const _Quest({
    required this.status,
    required this.color,
    required this.title,
    required this.body,
    this.done = false,
    this.last = false,
  });

  final String status;
  final Color color;
  final String title;
  final String body;
  final bool done;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            margin: const EdgeInsets.only(top: 2),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: done ? color : Colors.transparent,
              border: Border.all(color: color, width: 3),
            ),
            child: done
                ? Text('✓', style: bodyStyle(size: 12, color: p.onFill(color), weight: FontWeight.w900))
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(status, style: pixelStyle(size: 8, color: color)),
                const SizedBox(height: 4),
                Text(title, style: bodyStyle(size: 16, color: p.ink, weight: FontWeight.w700)),
                Text(body, style: bodyStyle(size: 14.5, color: p.dim, height: 1.45)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
