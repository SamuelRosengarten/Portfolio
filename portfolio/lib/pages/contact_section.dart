import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/game_state.dart';
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';
import '../widgets/link_target.dart';

/// The save point: contact details as a game menu, the run's progress, and a
/// CONTINUE? countdown that loops forever.
class ContactSection extends StatelessWidget {
  const ContactSection({super.key});

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final game = GameScope.of(context);
    final wide = MediaQuery.sizeOf(context).width >= 980;

    final menu = PixelPanel(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MenuEntry(
            icon: Icons.mail_outline_rounded,
            label: 'Email',
            value: 'samrosengarten1@gmail.com',
            url: Uri(scheme: 'mailto', path: 'samrosengarten1@gmail.com'),
          ),
          _MenuEntry(
            icon: Icons.code_rounded,
            label: 'GitHub',
            value: 'github.com/SamuelRosengarten',
            url: Uri.parse('https://github.com/SamuelRosengarten'),
          ),
          _MenuEntry(
            icon: Icons.work_outline_rounded,
            label: 'LinkedIn',
            value: 'linkedin.com/in/samuel-rosengarten',
            url: Uri.parse('https://linkedin.com/in/samuel-rosengarten'),
          ),
          _MenuEntry(
            icon: Icons.place_outlined,
            label: s.locationLabel,
            value: 'Longueuil, QC',
          ),
        ],
      ),
    );

    final crystal = Column(
      children: [
        SizedBox(
          width: 120,
          height: 120,
          child: ExcludeSemantics(
            child: Ticking(
              builder: (context, t) => CustomPaint(
                painter: _CrystalPainter(t: t, palette: p),
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
        Blink(
          period: 1400,
          child: Text(s.continueLabel, style: pixelStyle(size: 14, color: p.coin)),
        ),
        const SizedBox(height: 10),
        Ticking(
          builder: (context, t) => Text(
            '${reduceMotion(context) ? 9 : 9 - (t.floor() % 10)}',
            style: pixelStyle(size: 40, color: p.ink, shadows: [
              Shadow(color: p.pink, offset: const Offset(4, 4)),
            ]),
          ),
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(border: Border(top: BorderSide(color: p.pink, width: 6))),
      child: SectionFrame(
        background: p.deep,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SectionTitle(
                          eyebrow: s.saveEyebrow,
                          title: s.contactHeadline,
                          subtitle: s.contactSubhead,
                        ),
                        const SizedBox(height: 32),
                        menu,
                      ],
                    ),
                  ),
                  const SizedBox(width: 64),
                  SizedBox(width: 240, child: crystal),
                ],
              )
            else ...[
              SectionTitle(
                eyebrow: s.saveEyebrow,
                title: s.contactHeadline,
                subtitle: s.contactSubhead,
              ),
              const SizedBox(height: 28),
              menu,
              const SizedBox(height: 32),
              crystal,
            ],
            const SizedBox(height: 40),
            Container(height: 3, color: p.faint),
            const SizedBox(height: 18),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 12,
              children: [
                Text(
                  s.progress(game.unlocked.length, Achievement.values.length),
                  style: pixelStyle(size: 9, color: p.coin),
                ),
                Text(
                  '© 2026 Samuel Rosengarten · ${s.thanks}',
                  style: bodyStyle(size: 13, color: p.dim),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One line of the menu. Entries with a [url] are links; Location is not.
class _MenuEntry extends StatelessWidget {
  const _MenuEntry({
    required this.icon,
    required this.label,
    required this.value,
    this.url,
  });

  final IconData icon;
  final String label;
  final String value;
  final Uri? url;

  Widget _row(BuildContext context, bool highlighted) {
    final p = paletteOf(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 100),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      color: highlighted ? p.pink : Colors.transparent,
      child: Row(
        children: [
          SizedBox(
            width: 16,
            child: Text(
              highlighted ? '▶' : '',
              style: pixelStyle(size: 9, color: p.onFill(p.pink)),
            ),
          ),
          Icon(icon, size: 20, color: highlighted ? p.onFill(p.pink) : p.dim),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: pixelStyle(size: 8, color: highlighted ? p.onFill(p.pink) : p.coin),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: bodyStyle(
                    size: 16,
                    color: highlighted ? p.onFill(p.pink) : p.ink,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (url != null)
            Icon(Icons.arrow_outward, size: 16, color: highlighted ? p.onFill(p.pink) : p.dim),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final target = url;
    if (target == null) return _row(context, false);
    return LinkTarget(
      uri: target,
      semanticLabel: '$label: $value',
      builder: _row,
    );
  }
}

/// A spinning save crystal, drawn as stepped pixel rows.
class _CrystalPainter extends CustomPainter {
  _CrystalPainter({required this.t, required this.palette});

  final double t;
  final AppPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final bob = math.sin(t * 2) * 6;
    final cy = size.height / 2 + bob;
    final squash = math.cos(t * 1.6).abs() * 0.7 + 0.3;
    const rows = 12;
    final px = size.height / (rows * 1.6);
    final fill = Paint();
    for (var r = 0; r < rows; r++) {
      final k = r < rows / 2 ? r + 1 : rows - r;
      final w = (k * px * 2 * squash).roundToDouble().clamp(px, size.width);
      final y = cy - rows * px / 2 + r * px * 1.1;
      fill.color = Color.lerp(palette.cyan, palette.pink, r / rows)!;
      canvas.drawRect(Rect.fromCenter(center: Offset(cx, y), width: w, height: px), fill);
      fill.color = Colors.white.withValues(alpha: 0.5);
      canvas.drawRect(Rect.fromLTWH(cx - w / 2, y - px / 2, px * 0.6, px), fill);
    }
    fill.color = palette.coin.withValues(alpha: 0.35);
    canvas.drawRect(
      Rect.fromCenter(center: Offset(cx, size.height - 6), width: 60 - bob * 2, height: 6),
      fill,
    );
  }

  @override
  bool shouldRepaint(_CrystalPainter old) => old.t != t || old.palette.dark != palette.dark;
}
