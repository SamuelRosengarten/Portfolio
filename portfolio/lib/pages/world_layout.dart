import 'package:flutter/material.dart';

import '../dungeon/dungeon_view.dart';
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';

/// The shared shape of a world's level: a heading, the playable mini-game in
/// the big panel, and the project's loot (features), stack and link beside it.
class WorldLevel extends StatelessWidget {
  const WorldLevel({
    super.key,
    required this.world,
    required this.title,
    required this.subtitle,
    required this.gameTitle,
    required this.gameHint,
    required this.game,
    required this.loot,
    required this.stack,
    required this.footer,
    this.extra,
    this.alt = false,
  });

  final World world;
  final String title;
  final String subtitle;
  final String gameTitle;
  final String gameHint;
  final Widget game;
  final List<String> loot;
  final List<String> stack;

  /// The project link, or a note on why there isn't one.
  final Widget footer;

  /// Anything else for the side column (a screenshot, a legend).
  final Widget? extra;

  /// Use the alternate band colour.
  final bool alt;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final c = p.world(world);
    final wide = MediaQuery.sizeOf(context).width >= 980;
    final back = ReturnToDungeon.maybeOf(context);

    final gamePanel = GamePanel(
      glow: c,
      padding: EdgeInsets.all(isPhone(context) ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Eyebrow(gameTitle, color: c),
          const SizedBox(height: 8),
          Text(
            gameHint,
            style: bodyStyle(size: 14.5, color: p.dim, height: 1.45),
          ),
          const SizedBox(height: 16),
          game,
        ],
      ),
    );

    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GamePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Eyebrow(s.lootLabel, color: p.coin),
              const SizedBox(height: 12),
              for (final item in loot)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 7),
                        child: Transform.rotate(
                          angle: 0.785,
                          child: Container(width: 7, height: 7, color: c),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          item,
                          style: bodyStyle(
                            size: 15,
                            color: p.ink,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              Eyebrow(s.stackLabel, color: p.cyan),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final t in stack) ItemSlot(t, color: c)],
              ),
            ],
          ),
        ),
        if (extra != null) ...[const SizedBox(height: 16), extra!],
        const SizedBox(height: 16),
        footer,
      ],
    );

    return Container(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: c.withValues(alpha: 0.8), width: 2),
        ),
      ),
      child: SectionFrame(
        background: alt ? p.deep : p.bg,
        backdrop: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.9, -1),
                radius: 1.1,
                colors: [
                  c.withValues(alpha: p.dark ? 0.14 : 0.1),
                  Colors.transparent,
                ],
              ),
            ),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionTitle(
              eyebrow:
                  '${s.worldNumber(world.index + 1)} · ${s.worldName(world).toUpperCase()}',
              title: title,
              subtitle: subtitle,
              color: c,
            ),
            if (back != null) ...[
              const SizedBox(height: 24),
              GameButton(
                label: s.backToDungeon,
                icon: Icons.keyboard_double_arrow_up_rounded,
                compact: true,
                color: p.dark
                    ? const Color(0xFF3A3346)
                    : const Color(0xFFD8CCB2),
                onPressed: back,
              ),
            ],
            const SizedBox(height: 36),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: gamePanel),
                  const SizedBox(width: 24),
                  Expanded(flex: 2, child: side),
                ],
              )
            else ...[
              gamePanel,
              const SizedBox(height: 16),
              side,
            ],
          ],
        ),
      ),
    );
  }
}

/// A plain note in place of a link, for projects that are not public.
class LevelNote extends StatelessWidget {
  const LevelNote(this.text, {super.key, this.icon = Icons.lock_outline});

  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return Row(
      children: [
        Icon(icon, size: 16, color: p.dim),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: bodyStyle(size: 14, color: p.dim, height: 1.4),
          ),
        ),
      ],
    );
  }
}
