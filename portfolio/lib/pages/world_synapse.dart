import 'package:flutter/material.dart';

import '../game/game_state.dart';
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';
import '../widgets/stage_fx.dart';
import 'projects_gallery.dart' show kStacks;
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
      stack: kStacks[World.synapse]!,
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

/// One departure on the board: which one, and when it runs, in minutes
/// after midnight.
typedef _Slot = ({int name, int from, int to});

class DispatchBoard extends StatefulWidget {
  const DispatchBoard({super.key});

  static const guides = ['Léa', 'Marc', 'Amira'];

  /// Three days, each busier than the last. The first is the real product's
  /// own example: Léa on two departures at once, and one with nobody.
  static const List<(List<_Slot>, List<int?>)> days = [
    (
      [
        (name: 0, from: 510, to: 690),
        (name: 1, from: 600, to: 750),
        (name: 2, from: 780, to: 960),
      ],
      [0, 0, null],
    ),
    (
      [
        (name: 3, from: 480, to: 660),
        (name: 0, from: 540, to: 690),
        (name: 5, from: 630, to: 780),
        (name: 7, from: 720, to: 900),
        (name: 2, from: 840, to: 990),
      ],
      [1, 1, 1, null, 2],
    ),
    (
      [
        (name: 4, from: 480, to: 720),
        (name: 7, from: 510, to: 630),
        (name: 1, from: 570, to: 690),
        (name: 5, from: 660, to: 810),
        (name: 3, from: 735, to: 900),
        (name: 2, from: 780, to: 930),
        (name: 6, from: 945, to: 1050),
      ],
      [0, 0, null, 0, 2, 2, null],
    ),
  ];

  @override
  State<DispatchBoard> createState() => _DispatchBoardState();
}

class _DispatchBoardState extends State<DispatchBoard>
    with SingleTickerProviderStateMixin {
  late final StageFx _fx = StageFx(this);
  int _day = 0;
  int _taps = 0;

  /// The guide index leading each departure, or null for nobody.
  late List<int?> _lead = [...DispatchBoard.days[0].$2];

  List<_Slot> get _slots => DispatchBoard.days[_day].$1;

  static const _colors = [
    Color(0xFFF2C14E),
    Color(0xFF5CC8FF),
    Color(0xFF4ADE9F),
  ];

  @override
  void dispose() {
    _fx.dispose();
    super.dispose();
  }

  static String _time(int m) =>
      '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  static String _name(Strings s, int i) => i < s.synDepartures.length
      ? s.synDepartures[i]
      : s.synMoreDepartures[i - s.synDepartures.length];

  /// Whether departure [i]'s guide is on another one at the same time.
  bool _clash(int i) {
    final g = _lead[i];
    if (g == null) return false;
    for (var j = 0; j < _lead.length; j++) {
      if (j == i || _lead[j] != g) continue;
      if (_slots[i].from < _slots[j].to && _slots[j].from < _slots[i].to) {
        return true;
      }
    }
    return false;
  }

  /// The warning for departure [i], or null when it is fine.
  String? _warning(Strings s, int i) {
    final g = _lead[i];
    if (g == null) return s.synNoLead;
    return _clash(i) ? s.synConflict(DispatchBoard.guides[g]) : null;
  }

  bool get _clear =>
      _lead.every((g) => g != null) &&
      !List.generate(_lead.length, _clash).contains(true);

  void _cycle(int i) {
    setState(() {
      _taps++;
      final g = _lead[i];
      _lead[i] = g == null
          ? 0
          : (g + 1 < DispatchBoard.guides.length ? g + 1 : null);
    });
    if (!_clear) return;
    GameScope.read(context).unlock(Achievement.dispatcher);
    _fx
      ..still = reduceMotion(context)
      ..confetti([..._colors, paletteOf(context).world(World.synapse)]);
  }

  void _open(int day) => setState(() {
    _day = day;
    _taps = day == 0 ? 0 : _taps;
    _lead = [...DispatchBoard.days[day].$2];
  });

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final c = p.world(World.synapse);
    final warnings = [for (var i = 0; i < _lead.length; i++) _warning(s, i)];
    final count = warnings.whereType<String>().length;
    final narrow = MediaQuery.sizeOf(context).width < 520;
    final last = _day == DispatchBoard.days.length - 1;

    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 6,
              children: [
                Text(
                  s.synDay(_day + 1, DispatchBoard.days.length),
                  style: hudStyle(size: 13, color: c),
                ),
                Text(
                  '${s.synTaps}: $_taps',
                  style: bodyStyle(size: 13, color: p.dim),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ExcludeSemantics(
              child: _Timeline(slots: _slots, lead: _lead, clash: _clash),
            ),
            const SizedBox(height: 12),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: count == 0 ? p.mint : p.inset,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                count == 0 ? '★ ${s.synReady}' : '⚠ ${s.synWarnings(count)}',
                style: hudStyle(
                  size: 13,
                  color: count == 0 ? p.onFill(p.mint) : p.danger,
                ),
              ),
            ),
            if (count == 0) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: GameButton(
                  key: const ValueKey('dispatch-next'),
                  label: last ? s.synReplay : s.synNextDay,
                  icon: last ? Icons.replay : Icons.arrow_forward_rounded,
                  compact: true,
                  color: p.coin,
                  onPressed: () => _open(last ? 0 : _day + 1),
                ),
              ),
            ],
            const SizedBox(height: 10),
            for (var i = 0; i < _lead.length; i++) ...[
              AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.fromLTRB(14, 10, 12, 10),
                decoration: BoxDecoration(
                  color: p.inset,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: warnings[i] == null
                        ? p.faint
                        : p.danger.withValues(alpha: 0.75),
                    width: 1.5,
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
                            '${_time(_slots[i].from)}–${_time(_slots[i].to)}',
                            style: hudStyle(size: 12, color: c),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            _name(s, _slots[i].name),
                            style: bodyStyle(
                              size: 16,
                              color: p.ink,
                              weight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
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
                    SizedBox(width: narrow ? 0 : 12, height: narrow ? 10 : 0),
                    GameButton(
                      key: ValueKey('dispatch-$i'),
                      compact: true,
                      color: _lead[i] == null ? p.faint : _colors[_lead[i]!],
                      icon: Icons.person,
                      label: _lead[i] == null
                          ? s.synUnassigned
                          : DispatchBoard.guides[_lead[i]!],
                      semanticLabel:
                          '${s.synLeadLabel}, ${_name(s, _slots[i].name)}: ${_lead[i] == null ? s.synUnassigned : DispatchBoard.guides[_lead[i]!]}',
                      onPressed: () => _cycle(i),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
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

/// The day at a glance: a lane for each guide and one for departures nobody
/// leads, with overlaps in red.
class _Timeline extends StatelessWidget {
  const _Timeline({
    required this.slots,
    required this.lead,
    required this.clash,
  });

  final List<_Slot> slots;
  final List<int?> lead;
  final bool Function(int) clash;

  static const _from = 450;
  static const _to = 1115;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final motion = !reduceMotion(context);
    const lane = 26.0;
    const names = 74.0;
    final lanes = [...DispatchBoard.guides, s.synUnassigned];
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.15,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: p.inset,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: p.faint),
        ),
        child: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth - names;
            double x(int m) => names + (m - _from) / (_to - _from) * w;
            return SizedBox(
              height: lane * lanes.length + 16,
              child: Stack(
                children: [
                  for (var h = 8; h <= 18; h += 2) ...[
                    Positioned(
                      left: x(h * 60),
                      top: 14,
                      bottom: 0,
                      width: 1,
                      child: ColoredBox(color: p.faint),
                    ),
                    Positioned(
                      left: x(h * 60) - 14,
                      top: 0,
                      width: 28,
                      child: Text(
                        '$h',
                        textAlign: TextAlign.center,
                        style: bodyStyle(size: 10, color: p.faintText),
                      ),
                    ),
                  ],
                  for (final (i, name) in lanes.indexed)
                    Positioned(
                      left: 0,
                      top: 16 + lane * i,
                      width: names - 6,
                      height: lane,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: bodyStyle(
                            size: 12.5,
                            color: i < 3 ? p.ink : p.dim,
                            weight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  for (var i = 0; i < slots.length; i++)
                    AnimatedPositioned(
                      key: ValueKey(i),
                      duration: motion
                          ? const Duration(milliseconds: 280)
                          : Duration.zero,
                      curve: Curves.easeOutBack,
                      left: x(slots[i].from),
                      width: x(slots[i].to) - x(slots[i].from) - 2,
                      top: 16 + lane * (lead[i] ?? 3) + 4,
                      height: lane - 8,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(5),
                          color: lead[i] == null
                              ? p.faint
                              : clash(i)
                              ? p.danger.withValues(alpha: 0.8)
                              : _DispatchBoardState._colors[lead[i]!],
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.35),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
