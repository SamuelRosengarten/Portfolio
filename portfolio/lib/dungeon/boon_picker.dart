import 'package:flutter/material.dart';

import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';
import 'dungeon_engine.dart';

/// The dungeon HUD is always lit like night.
const _hud = AppPalette(dark: true);

IconData boonIcon(Boon b) => switch (b) {
  Boon.vitality => Icons.favorite,
  Boon.swiftness => Icons.directions_run,
  Boon.quickstep => Icons.fast_forward_rounded,
  Boon.keenEdge => Icons.gps_fixed,
  Boon.fury => Icons.flash_on,
  Boon.bloodthirst => Icons.water_drop,
  Boon.emberBrand => Icons.local_fire_department,
  Boon.stormcall => Icons.thunderstorm,
  Boon.wardstones => Icons.blur_circular,
};

Color boonColor(Boon b) => switch (b) {
  Boon.vitality => const Color(0xFFFF6B8B),
  Boon.swiftness => const Color(0xFF4ADE9F),
  Boon.quickstep => const Color(0xFF9FD8FF),
  Boon.keenEdge => const Color(0xFFFF9A3C),
  Boon.fury => const Color(0xFFFFD55A),
  Boon.bloodthirst => const Color(0xFFE0364F),
  Boon.emberBrand => const Color(0xFFFF6A2B),
  Boon.stormcall => const Color(0xFF8FB8FF),
  Boon.wardstones => const Color(0xFF5CE1E6),
};

/// Shown after each chamber but the last: three boons to choose one from.
/// The keys 1 to 3 pick too; the dungeon view handles those.
class BoonPicker extends StatelessWidget {
  const BoonPicker({
    super.key,
    required this.choices,
    required this.stacks,
    required this.onPick,
  });

  final List<Boon> choices;

  /// How many of each boon the hero already has.
  final int Function(Boon) stacks;
  final ValueChanged<Boon> onPick;

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return Container(
      color: const Color(0xB0050409),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              s.boonTitle,
              textAlign: TextAlign.center,
              style: displayStyle(
                size: 30,
                color: Colors.white,
                letterSpacing: 2,
                shadows: const [
                  Shadow(color: Color(0xAAFFD55A), blurRadius: 18),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              s.boonHint,
              textAlign: TextAlign.center,
              style: bodyStyle(size: 13.5, color: _hud.dim),
            ),
            const SizedBox(height: 20),
            // One row of equal cards, scaled down if the window is narrow.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: IntrinsicHeight(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, b) in choices.indexed) ...[
                      if (i > 0) const SizedBox(width: 14),
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: still ? 1 : 0, end: 1),
                        duration: Duration(milliseconds: 380 + 90 * i),
                        curve: Curves.easeOutBack,
                        builder: (context, t, child) => Opacity(
                          opacity: t.clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(0, 40 * (1 - t)),
                            child: child,
                          ),
                        ),
                        child: _BoonCard(
                          boon: b,
                          keyLabel: '${i + 1}',
                          rank: stacks(b) + 1,
                          onTap: () => onPick(b),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BoonCard extends StatefulWidget {
  const _BoonCard({
    required this.boon,
    required this.keyLabel,
    required this.rank,
    required this.onTap,
  });

  final Boon boon;
  final String keyLabel;
  final int rank;
  final VoidCallback onTap;

  @override
  State<_BoonCard> createState() => _BoonCardState();
}

class _BoonCardState extends State<_BoonCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    final c = boonColor(widget.boon);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: 214,
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
          transform: Matrix4.translationValues(0, _hover ? -6 : 0, 0),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.lerp(const Color(0xFF17121D), c, 0.1)!,
                const Color(0xFF0C0A10),
              ],
            ),
            border: Border.all(
              color: c.withValues(alpha: _hover ? 0.95 : 0.5),
              width: _hover ? 1.5 : 1,
            ),
            boxShadow: [
              BoxShadow(
                color: c.withValues(alpha: _hover ? 0.4 : 0.16),
                blurRadius: _hover ? 30 : 18,
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      c.withValues(alpha: 0.45),
                      c.withValues(alpha: 0.08),
                    ],
                  ),
                  border: Border.all(color: c.withValues(alpha: 0.8)),
                  boxShadow: [
                    BoxShadow(color: c.withValues(alpha: 0.4), blurRadius: 20),
                  ],
                ),
                child: Icon(
                  boonIcon(widget.boon),
                  color: Colors.white,
                  size: 30,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                s.boonName(widget.boon),
                textAlign: TextAlign.center,
                style: displayStyle(size: 19, color: Colors.white),
              ),
              const SizedBox(height: 2),
              Text(
                s.boonRank(widget.rank).toUpperCase(),
                style: hudStyle(size: 10, color: c, letterSpacing: 1.6),
              ),
              const SizedBox(height: 10),
              Text(
                s.boonText(widget.boon),
                textAlign: TextAlign.center,
                style: bodyStyle(
                  size: 13,
                  color: Colors.white.withValues(alpha: 0.8),
                  height: 1.4,
                ),
              ),
              const Spacer(),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                decoration: BoxDecoration(
                  border: Border.all(color: c.withValues(alpha: 0.7)),
                ),
                child: Text(
                  widget.keyLabel,
                  style: hudStyle(size: 12, color: c),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
