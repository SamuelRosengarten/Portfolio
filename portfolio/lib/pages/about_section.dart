import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/game_state.dart';
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';

/// Every language and tool, shown in the player card and in the dungeon's
/// chest.
const kInventory = [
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

/// The title screen (one window tall) followed by the player card.
class AboutSection extends StatefulWidget {
  const AboutSection({super.key, this.startSignal, this.onStart, this.onSkip});

  /// Bumped by `Home` when Enter is pressed on the title screen.
  final Listenable? startSignal;

  /// Takes the visitor into the dungeon.
  final VoidCallback? onStart;

  /// Skips the game and goes straight to the first project.
  final VoidCallback? onSkip;

  @override
  State<AboutSection> createState() => _AboutSectionState();
}

class _AboutSectionState extends State<AboutSection> {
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
    widget.onStart?.call();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _TitleScreen(onStart: _start, onSkip: widget.onSkip),
        const _PlayerCard(),
      ],
    );
  }
}

class _TitleScreen extends StatelessWidget {
  const _TitleScreen({required this.onStart, this.onSkip});

  final VoidCallback onStart;
  final VoidCallback? onSkip;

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
    final big = phone ? 40.0 : (short ? 64.0 : 88.0);
    final gap = short ? 0.6 : 1.0;
    final wideArt = width >= 1100;
    final forge = p.dark ? const Color(0xFFFF8A2B) : const Color(0xFFE07A1F);

    final title = ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (r) => LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: p.dark
            ? const [Color(0xFFFFF4D6), Color(0xFFF2C14E), Color(0xFFB07A22)]
            : const [Color(0xFF5A3A0E), Color(0xFF946510), Color(0xFF5A3A0E)],
      ).createShader(r),
      child: Text(
        'SAMUEL\nROSENGARTEN',
        textAlign: TextAlign.center,
        style: displayStyle(
          size: big,
          color: Colors.white,
          height: 1.02,
          letterSpacing: phone ? 1 : 3,
          weight: FontWeight.w800,
        ),
      ),
    );

    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: viewport),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, 0.9),
            radius: 1.25,
            colors: p.dark
                ? [const Color(0xFF3A1A10), const Color(0xFF140D14), p.bg]
                : [const Color(0xFFF6D9A8), const Color(0xFFEFE2C8), p.bg],
            stops: const [0, 0.45, 1],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: ExcludeSemantics(
                child: CustomPaint(painter: _ArchPainter(dark: p.dark)),
              ),
            ),
            Positioned.fill(
              child: ExcludeSemantics(
                child: Ticking(
                  builder: (context, t) => CustomPaint(
                    painter: EmberPainter(
                      t: t,
                      color: forge,
                      count: phone ? 45 : 90,
                    ),
                  ),
                ),
              ),
            ),
            if (wideArt)
              Positioned(
                right: pageGutter(width) * 0.6,
                bottom: 0,
                height: viewport * 0.58,
                width: viewport * 0.58 * 0.75,
                child: const ExcludeSemantics(child: _Knight()),
              ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                pageGutter(width),
                (phone ? 44 : 64) * gap,
                pageGutter(width),
                (phone ? 40 : 56) * gap,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        s.titleKicker,
                        textAlign: TextAlign.center,
                        style: hudStyle(
                          size: phone ? 11 : 13.5,
                          color: p.coin,
                          letterSpacing: phone ? 2.4 : 4,
                        ),
                      ),
                      SizedBox(height: (phone ? 22 : 30) * gap),
                      FittedBox(fit: BoxFit.scaleDown, child: title),
                      SizedBox(height: (phone ? 20 : 26) * gap),
                      _Divider(color: p.coin),
                      SizedBox(height: (phone ? 20 : 26) * gap),
                      Text(
                        s.heroGreeting,
                        textAlign: TextAlign.center,
                        style: displayStyle(
                          size: phone ? 20 : 26,
                          color: p.ink,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 10),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Text(
                          s.heroTagline,
                          textAlign: TextAlign.center,
                          style: bodyStyle(
                            size: phone ? 16 : 18.5,
                            color: p.dim,
                            height: 1.55,
                          ),
                        ),
                      ),
                      SizedBox(height: (phone ? 30 : 40) * gap),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 14,
                        runSpacing: 12,
                        children: [
                          GameButton(
                            label: s.pressStart,
                            icon: Icons.play_arrow_rounded,
                            onPressed: onStart,
                          ),
                          if (onSkip != null)
                            GameButton(
                              label: s.skipGame,
                              icon: Icons.south_rounded,
                              color: p.dark
                                  ? const Color(0xFF3A3346)
                                  : const Color(0xFFD8CCB2),
                              onPressed: onSkip,
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Blink(
                        child: Text(
                          s.pressStartHint,
                          style: hudStyle(
                            size: 12,
                            color: p.dim,
                            letterSpacing: 2,
                          ),
                        ),
                      ),
                      if (!wideArt) ...[
                        SizedBox(height: 28 * gap),
                        SizedBox(
                          height: phone ? 150 : 190,
                          width: phone ? 112 : 142,
                          child: const ExcludeSemantics(child: _Knight()),
                        ),
                      ],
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

/// The knight (the player's avatar in the dungeon), lit by the forge.
class _Knight extends StatelessWidget {
  const _Knight();

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        FractionallySizedBox(
          widthFactor: 1.6,
          heightFactor: 0.14,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                colors: [
                  Colors.black.withValues(alpha: 0.6),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Image.asset(
            'assets/worlds/alef_hero.webp',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ],
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    Widget rule(bool left) => Container(
      width: 90,
      height: 1.5,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: left
              ? [color.withValues(alpha: 0), color]
              : [color, color.withValues(alpha: 0)],
        ),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        rule(true),
        const SizedBox(width: 12),
        Transform.rotate(
          angle: math.pi / 4,
          child: Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
              border: Border.all(color: color, width: 1.5),
            ),
          ),
        ),
        const SizedBox(width: 12),
        rule(false),
      ],
    );
  }
}

/// A great stone arch behind the title, like the mouth of the dungeon.
class _ArchPainter extends CustomPainter {
  _ArchPainter({required this.dark});

  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = math.min(size.width * 0.78, 980.0);
    final cx = size.width / 2;
    final top = size.height * 0.08;
    final bottom = size.height;
    final r = w / 2;
    final arch = Path()
      ..moveTo(cx - r, bottom)
      ..lineTo(cx - r, top + r)
      ..arcToPoint(Offset(cx + r, top + r), radius: Radius.circular(r))
      ..lineTo(cx + r, bottom);
    final stone = dark ? const Color(0xFF2A2230) : const Color(0xFFCDBB98);
    canvas.drawPath(
      arch,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 26
        ..color = stone.withValues(alpha: dark ? 0.55 : 0.5),
    );
    canvas.drawPath(
      arch,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = (dark ? const Color(0xFFC9A55C) : const Color(0xFF9A7432))
            .withValues(alpha: 0.35),
    );
    // Voussoir joints around the curve.
    final joint = Paint()
      ..strokeWidth = 2
      ..color = (dark ? Colors.black : const Color(0xFF8C7A58)).withValues(
        alpha: 0.45,
      );
    for (var i = 1; i < 12; i++) {
      final a = math.pi + i / 12 * math.pi;
      final c = Offset(cx, top + r);
      canvas.drawLine(
        c + Offset(math.cos(a), math.sin(a)) * (r - 13),
        c + Offset(math.cos(a), math.sin(a)) * (r + 13),
        joint,
      );
    }
    // Ground haze.
    final haze = Rect.fromLTWH(
      0,
      size.height * 0.7,
      size.width,
      size.height * 0.3,
    );
    canvas.drawRect(
      haze,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            (dark ? const Color(0xFF0C0A10) : const Color(0xFFEFE7D6))
                .withValues(alpha: 0.85),
          ],
        ).createShader(haze),
    );
  }

  @override
  bool shouldRepaint(_ArchPainter old) => old.dark != dark;
}

/// The player card on its own, for the About window.
class PlayerCardWindow extends StatelessWidget {
  const PlayerCardWindow({super.key});

  @override
  Widget build(BuildContext context) => const _PlayerCard();
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard();

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final phone = isPhone(context);

    final character = GamePanel(
      glow: p.coin,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(s.playerEyebrow, color: p.coin),
          const SizedBox(height: 18),
          Center(
            child: Container(
              width: 190,
              height: 210,
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, 0.3),
                  colors: p.dark
                      ? [const Color(0xFF4A2A18), const Color(0xFF110E16)]
                      : [const Color(0xFFF6D9A8), p.inset],
                ),
                border: Border.all(color: p.edge.withValues(alpha: 0.5)),
              ),
              padding: const EdgeInsets.only(top: 12),
              child: const ExcludeSemantics(
                child: Image(
                  image: AssetImage('assets/worlds/alef_hero.webp'),
                  fit: BoxFit.contain,
                  filterQuality: FilterQuality.medium,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Samuel Rosengarten',
            style: displayStyle(size: 24, color: p.ink),
          ),
          const SizedBox(height: 8),
          Text(
            s.playerClass,
            style: bodyStyle(size: 15, color: p.dim, height: 1.45),
          ),
          Text(
            s.homeBase,
            style: bodyStyle(size: 15, color: p.dim, height: 1.45),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: p.mint.withValues(alpha: 0.12),
              border: Border.all(color: p.mint.withValues(alpha: 0.6)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: p.mint,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: p.mint, blurRadius: 8)],
                  ),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    s.openToInternships,
                    style: hudStyle(
                      size: 11.5,
                      color: p.mint,
                      letterSpacing: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text(
            s.statsLabel,
            style: hudStyle(size: 13, color: p.coin, letterSpacing: 2.6),
          ),
          const SizedBox(height: 12),
          for (final (label, value, color) in [
            (s.statWeb, 0.9, p.pink),
            (s.statMobile, 0.8, p.cyan),
            (s.statAi, 0.7, p.world(World.synapse)),
            (s.statCraft, 1.0, p.coin),
          ]) ...[
            Text(
              label,
              style: bodyStyle(size: 14, color: p.ink, weight: FontWeight.w500),
            ),
            const SizedBox(height: 6),
            SegmentMeter(value: value, color: color),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );

    final bio = GamePanel(
      child: Text(
        s.aboutBio,
        style: bodyStyle(size: phone ? 16 : 18, color: p.ink, height: 1.7),
      ),
    );

    final inventory = GamePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(s.inventoryLabel, color: p.cyan),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final t in kInventory) ItemSlot(t)],
          ),
        ],
      ),
    );

    final quests = GamePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Eyebrow(s.questLog, color: p.mint),
          const SizedBox(height: 16),
          _Quest(
            status: s.questCleared,
            color: p.mint,
            done: true,
            title: s.pathBeforeTitle,
            body: s.pathBeforeBody,
          ),
          _Quest(
            status: s.questActive,
            color: p.coin,
            title: s.pathNowTitle,
            body: s.pathNowBody,
          ),
          _Quest(
            status: s.questNext,
            color: p.pink,
            title: s.pathNextTitle,
            body: s.pathNextBody,
          ),
          _Quest(
            status: s.questLocked,
            color: p.dim,
            title: s.pathAfterTitle,
            body: s.pathAfterBody,
            last: true,
          ),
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
                const SizedBox(height: 18),
                bio,
                const SizedBox(height: 18),
                inventory,
                const SizedBox(height: 18),
                quests,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(width: 370, child: character),
                const SizedBox(width: 26),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      bio,
                      const SizedBox(height: 18),
                      inventory,
                      const SizedBox(height: 18),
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
      padding: EdgeInsets.only(bottom: last ? 0 : 16),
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
              border: Border.all(color: color, width: 2),
              shape: BoxShape.circle,
              boxShadow: done && p.dark
                  ? [
                      BoxShadow(
                        color: color.withValues(alpha: 0.5),
                        blurRadius: 10,
                      ),
                    ]
                  : null,
            ),
            child: done
                ? Icon(Icons.check, size: 14, color: p.onFill(color))
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  status,
                  style: hudStyle(size: 11, color: color, letterSpacing: 2),
                ),
                const SizedBox(height: 4),
                Text(
                  title,
                  style: bodyStyle(
                    size: 16.5,
                    color: p.ink,
                    weight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: bodyStyle(size: 14.5, color: p.dim, height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
