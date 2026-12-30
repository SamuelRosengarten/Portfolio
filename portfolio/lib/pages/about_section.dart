import 'package:flutter/material.dart';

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
