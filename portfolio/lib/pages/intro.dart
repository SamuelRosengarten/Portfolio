import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';

/// The opening screen, laid over the living hall: who this is, and two ways
/// in. Someone hiring wants the work; everyone else gets a dungeon.
///
/// It covers only the lower part of the window, so the four portals glow
/// above it. On a touch screen, where the dungeon cannot be played, it stays
/// up and leads to the projects and their mini-games instead.
class IntroOverlay extends StatelessWidget {
  const IntroOverlay({
    super.key,
    required this.touch,
    required this.onPlay,
    required this.onProjects,
    required this.onContact,
  });

  final bool touch;
  final VoidCallback onPlay;
  final VoidCallback onProjects;
  final VoidCallback onContact;

  /// The dungeon behind is always dark, so this always wears Night colours.
  static const _p = AppPalette(dark: true);

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    final size = MediaQuery.sizeOf(context);
    final phone = isPhone(context);
    final quiet = const Color(0xFF3A3346);

    final name = ShaderMask(
      blendMode: BlendMode.srcIn,
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFFFFF6DF), Color(0xFFF2C14E), Color(0xFFB47C22)],
        stops: [0.1, 0.62, 1],
      ).createShader(r),
      child: Text(
        phone ? 'SAMUEL\nROSENGARTEN' : 'SAMUEL ROSENGARTEN',
        textAlign: TextAlign.center,
        style: displayStyle(
          size: phone ? 40 : 70,
          color: Colors.white,
          height: 1.04,
          letterSpacing: phone ? 1 : 4,
          weight: FontWeight.w800,
        ),
      ),
    );

    final block = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: _p.mint.withValues(alpha: 0.12),
            border: Border.all(color: _p.mint.withValues(alpha: 0.6)),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            s.openToInternships,
            style: bodyStyle(size: 13, color: _p.mint, weight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 14),
        name,
        const SizedBox(height: 10),
        SizedBox(
          width: phone ? math.min(340, size.width - 40) : 620,
          child: Text(
            s.heroTagline,
            textAlign: TextAlign.center,
            style: bodyStyle(
              size: phone ? 15.5 : 18,
              color: const Color(0xFFD9D0C0),
              height: 1.5,
            ),
          ),
        ),
        SizedBox(height: phone ? 22 : 26),
        Flex(
          direction: phone ? Axis.vertical : Axis.horizontal,
          mainAxisSize: MainAxisSize.min,
          children: [
            GameButton(
              key: const ValueKey('intro-projects'),
              label: s.skipGame,
              icon: Icons.grid_view_rounded,
              color: _p.coin,
              onPressed: onProjects,
            ),
            const SizedBox(width: 14, height: 12),
            if (!touch)
              GameButton(
                key: const ValueKey('intro-play'),
                label: s.introPlay,
                icon: Icons.play_arrow_rounded,
                color: const Color(0xFF8E2F45),
                onPressed: onPlay,
              ),
            if (!touch) const SizedBox(width: 14, height: 12),
            GameButton(
              key: const ValueKey('intro-contact'),
              label: s.contactMe,
              icon: Icons.mail_outline_rounded,
              color: quiet,
              onPressed: onContact,
            ),
          ],
        ),
        const SizedBox(height: 18),
        if (touch) ...[
          Text(
            s.desktopOnlyTitle,
            textAlign: TextAlign.center,
            style: hudStyle(size: 12.5, color: _p.coin),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: math.min(340, size.width - 40),
            child: Text(
              s.desktopOnlyBody,
              textAlign: TextAlign.center,
              style: bodyStyle(size: 13, color: _p.dim, height: 1.45),
            ),
          ),
        ] else
          Text(
            s.introHint,
            textAlign: TextAlign.center,
            style: bodyStyle(size: 13.5, color: _p.dim),
          ),
      ],
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [
            Color(0x00060409),
            Color(0x66060409),
            Color(0xE6060409),
            Color(0xF5060409),
          ],
          stops: phone ? const [0, 0.12, 0.34, 1] : const [0.2, 0.36, 0.56, 1],
        ),
      ),
      child: Align(
        alignment: const Alignment(0, 1),
        child: FractionallySizedBox(
          heightFactor: phone ? 0.86 : 0.64,
          widthFactor: 1,
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, phone ? 20 : 26),
            // Shrinks rather than scrolls, so big text and short windows
            // still get every button.
            child: FittedBox(fit: BoxFit.scaleDown, child: block),
          ),
        ),
      ),
    );
  }
}
