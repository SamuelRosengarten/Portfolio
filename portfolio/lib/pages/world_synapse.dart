import 'package:flutter/material.dart';

import '../game/game_state.dart';
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';
import 'world_layout.dart';

/// World 1: Synapse OS. The mini-game is a tiny version of the real
/// departures board, with its two real warnings: a guide booked on two
/// departures at once, and a departure with no lead guide.
class SynapseWorld extends StatelessWidget {
  const SynapseWorld({super.key});

  static final Uri site = Uri.parse('https://synapse-os.ca');

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    return WorldLevel(
      world: World.synapse,
      alt: true,
      title: s.synTitle,
      subtitle: s.synSub,
      gameTitle: s.synGameTitle,
      gameHint: s.synGameHint,
      game: const DispatchBoard(),
      loot: s.synLoot,
      stack: const [
        'Next.js 16',
        'React 19',
        'TypeScript',
        'Supabase',
        'Tauri',
        'Vitest',
        'pgTAP',
      ],
      extra: GamePanel(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 360),
              child: Image.asset(
                'assets/worlds/synapse_today.webp',
                semanticLabel: s.synShot,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(height: 8),
            Text(s.synShot, style: bodyStyle(size: 13, color: p.dim)),
          ],
        ),
      ),
      footer: Align(
        alignment: Alignment.centerLeft,
        child: GameLinkButton(
          label: s.synVisit,
          uri: site,
          color: p.world(World.synapse),
        ),
      ),
    );
  }
}

class DispatchBoard extends StatefulWidget {
  const DispatchBoard({super.key});

  static const guides = ['Léa', 'Marc', 'Amira'];

  /// Start and end of each departure, in minutes after midnight.
  static const slots = [(510, 690), (600, 750), (780, 960)];

  @override
  State<DispatchBoard> createState() => _DispatchBoardState();
}

class _DispatchBoardState extends State<DispatchBoard> {
  /// The guide index leading each departure, or null for nobody. Starts with
  /// Léa double-booked and the afternoon tour uncovered.
  final List<int?> _lead = [0, 0, null];

  static String _time(int m) =>
      '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  /// The warning for departure [i], or null when it is fine.
  String? _warning(Strings s, int i) {
    final g = _lead[i];
    if (g == null) return s.synNoLead;
    final (a0, a1) = DispatchBoard.slots[i];
    for (var j = 0; j < _lead.length; j++) {
      if (j == i || _lead[j] != g) continue;
      final (b0, b1) = DispatchBoard.slots[j];
      if (a0 < b1 && b0 < a1) return s.synConflict(DispatchBoard.guides[g]);
    }
    return null;
  }

  void _cycle(int i) {
    setState(() {
      final g = _lead[i];
      _lead[i] = g == null
          ? 0
          : (g + 1 < DispatchBoard.guides.length ? g + 1 : null);
    });
    final s = stringsOf(context);
    final clear = [for (var i = 0; i < _lead.length; i++) _warning(s, i)]
        .every((w) => w == null);
    if (clear) GameScope.read(context).unlock(Achievement.dispatcher);
  }

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final c = p.world(World.synapse);
    final warnings = [for (var i = 0; i < _lead.length; i++) _warning(s, i)];
    final count = warnings.whereType<String>().length;
    final narrow = MediaQuery.sizeOf(context).width < 520;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          color: count == 0 ? p.mint : p.inset,
          child: Text(
            count == 0 ? '★ ${s.synReady}' : '⚠ ${s.synWarnings(count)}',
            style: hudStyle(
              size: 13,
              color: count == 0 ? p.onFill(p.mint) : p.danger,
            ),
          ),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < _lead.length; i++) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: p.inset,
              border: Border.all(
                color: warnings[i] == null ? p.faint : p.danger,
                width: 3,
              ),
            ),
            child: Flex(
              direction: narrow ? Axis.vertical : Axis.horizontal,
              crossAxisAlignment: narrow
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              children: [
                Flexible(
                  flex: narrow ? 0 : 1,
                  fit: narrow ? FlexFit.loose : FlexFit.tight,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${_time(DispatchBoard.slots[i].$1)}–${_time(DispatchBoard.slots[i].$2)}',
                        style: hudStyle(size: 12, color: c),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        s.synDepartures[i],
                        style: bodyStyle(
                          size: 16,
                          color: p.ink,
                          weight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        warnings[i] == null
                            ? '✓ ${s.synOk}'
                            : '⚠ ${warnings[i]}',
                        style: bodyStyle(
                          size: 13.5,
                          color: warnings[i] == null ? p.mint : p.danger,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: narrow ? 0 : 12, height: narrow ? 12 : 0),
                GameButton(
                  key: ValueKey('dispatch-$i'),
                  compact: true,
                  color: _lead[i] == null ? p.faint : c,
                  icon: Icons.person,
                  label: _lead[i] == null
                      ? s.synUnassigned
                      : DispatchBoard.guides[_lead[i]!],
                  semanticLabel:
                      '${s.synLeadLabel}, ${s.synDepartures[i]}: ${_lead[i] == null ? s.synUnassigned : DispatchBoard.guides[_lead[i]!]}',
                  onPressed: () => _cycle(i),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}
