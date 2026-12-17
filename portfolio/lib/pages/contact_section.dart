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

    final menu = GamePanel(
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
          width: 170,
          height: 190,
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
          child: Text(
            s.continueLabel,
            style: hudStyle(size: 18, color: p.coin, letterSpacing: 4),
          ),
        ),
        const SizedBox(height: 10),
        Ticking(
          builder: (context, t) => Text(
            '${reduceMotion(context) ? 9 : 9 - (t.floor() % 10)}',
            style: displayStyle(
              size: 56,
              color: p.ink,
              shadows: [
                Shadow(color: p.pink.withValues(alpha: 0.8), blurRadius: 24),
              ],
            ),
          ),
        ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: p.pink.withValues(alpha: 0.8), width: 2),
        ),
      ),
      child: SectionFrame(
        background: p.deep,
        backdrop: IgnorePointer(
          child: Stack(
            fit: StackFit.expand,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0.6, 0),
                    radius: 0.9,
                    colors: [
                      p.pink.withValues(alpha: p.dark ? 0.12 : 0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
              ExcludeSemantics(
                child: Ticking(
                  builder: (context, t) => CustomPaint(
                    painter: EmberPainter(
                      t: t,
                      color: p.dark ? const Color(0xFFFF8FB0) : p.pink,
                      count: 40,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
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
            Container(
              height: 1,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    p.edge.withValues(alpha: 0),
                    p.edge,
                    p.edge.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 12,
              children: [
                Text(
                  s.progress(game.unlocked.length, Achievement.values.length),
                  style: hudStyle(size: 12, color: p.coin),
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
    final ink = p.ink;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      decoration: BoxDecoration(
        gradient: highlighted
            ? LinearGradient(
                colors: [
                  p.pink.withValues(alpha: 0.28),
                  p.pink.withValues(alpha: 0.02),
                ],
              )
            : null,
        border: Border(
          left: BorderSide(
            color: highlighted ? p.pink : Colors.transparent,
            width: 3,
          ),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: p.inset,
              border: Border.all(
                color: (highlighted ? p.pink : p.edge).withValues(alpha: 0.6),
              ),
            ),
            child: Icon(icon, size: 19, color: highlighted ? p.pink : p.dim),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label.toUpperCase(),
                  style: hudStyle(
                    size: 11.5,
                    color: highlighted ? p.pink : p.coin,
                    letterSpacing: 2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: bodyStyle(
                    size: 16.5,
                    color: ink,
                    weight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (url != null)
            Icon(
              Icons.arrow_outward,
              size: 17,
              color: highlighted ? p.pink : p.dim,
            ),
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

/// The save crystal: a faceted octahedron turning slowly over its glow.
class _CrystalPainter extends CustomPainter {
  _CrystalPainter({required this.t, required this.palette});

  final double t;
  final AppPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final bob = math.sin(t * 1.8) * 6;
    final center = Offset(cx, size.height * 0.44 + bob);
    final r = size.width * 0.3;
    final h = size.height * 0.36;

    final glow = Rect.fromCircle(center: center, radius: size.width * 0.62);
    canvas.drawCircle(
      center,
      size.width * 0.62,
      Paint()
        ..shader = RadialGradient(
          colors: [
            palette.pink.withValues(alpha: 0.45),
            palette.cyan.withValues(alpha: 0.12),
            Colors.transparent,
          ],
          stops: const [0, 0.5, 1],
        ).createShader(glow),
    );
    final base = Rect.fromCenter(
      center: Offset(cx, size.height - 8),
      width: size.width * 0.6 - bob * 2,
      height: 12,
    );
    canvas.drawOval(
      base,
      Paint()
        ..shader = RadialGradient(
          colors: [palette.pink.withValues(alpha: 0.5), Colors.transparent],
        ).createShader(base),
    );

    final a0 = t * 0.8 + 0.6;
    final eq = [
      for (var k = 0; k < 4; k++)
        (
          a: a0 + k * math.pi / 2,
          p:
              center +
              Offset(
                math.cos(a0 + k * math.pi / 2) * r,
                math.sin(a0 + k * math.pi / 2) * r * 0.3,
              ),
        ),
    ];
    final top = center - Offset(0, h);
    final bottom = center + Offset(0, h * 0.9);
    final faces = <(double, Path, double)>[];
    for (var k = 0; k < 4; k++) {
      final a = eq[k];
      final b = eq[(k + 1) % 4];
      final mid = (a.a + b.a) / 2;
      final depth = math.sin(mid);
      final light = (math.cos(mid - 0.8) + 1) / 2;
      faces.add((
        depth,
        Path()
          ..moveTo(top.dx, top.dy)
          ..lineTo(a.p.dx, a.p.dy)
          ..lineTo(b.p.dx, b.p.dy)
          ..close(),
        light,
      ));
      faces.add((
        depth,
        Path()
          ..moveTo(bottom.dx, bottom.dy)
          ..lineTo(a.p.dx, a.p.dy)
          ..lineTo(b.p.dx, b.p.dy)
          ..close(),
        light * 0.6,
      ));
    }
    faces.sort((a, b) => a.$1.compareTo(b.$1));
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = Colors.white.withValues(alpha: 0.5);
    for (final f in faces) {
      final c = Color.lerp(palette.pink, palette.cyan, f.$3)!;
      canvas.drawPath(
        f.$2,
        Paint()
          ..color = Color.lerp(
            c,
            Colors.white,
            f.$3 * 0.35,
          )!.withValues(alpha: 0.94),
      );
      canvas.drawPath(f.$2, edge);
    }
  }

  @override
  bool shouldRepaint(_CrystalPainter old) =>
      old.t != t || old.palette.dark != palette.dark;
}
