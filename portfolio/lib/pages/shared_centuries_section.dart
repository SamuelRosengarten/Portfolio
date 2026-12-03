import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/section_layout.dart';

/// Chapter 03: Shared Centuries, a bilingual-history site that walks through
/// four thousand years of Jewish and Muslim history, era by era.
class SharedCenturiesSection extends StatelessWidget {
  const SharedCenturiesSection({super.key});

  static final Uri _site = Uri.parse('https://sharedcenturies.ca');
  static final Uri _source = Uri.parse(
    'https://github.com/SamuelRosengarten/Muslim-Jew-History',
  );

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    final palette = paletteOf(context);
    final phone = isPhone(context);

    final features = [
      ('I.', s.scFeatureClaimsTitle, s.scFeatureClaimsBody),
      ('II.', s.scFeatureCompareTitle, s.scFeatureCompareBody),
      ('III.', s.scFeatureMapTitle, s.scFeatureMapBody),
    ];

    return PageSection(
      background: palette.bg,
      fitToScreen: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeading(
            chapter: '03',
            eyebrow: s.scEyebrow,
            headline: s.scHeadline,
            subhead: s.scSubhead,
          ),
          SizedBox(height: phone ? 32 : 48),
          const _EraStrip(),
          SizedBox(height: phone ? 40 : 64),
          AutoFitGrid(
            minItemWidth: 260,
            spacing: phone ? 24 : 40,
            runSpacing: 28,
            children: [
              for (final (numeral, title, body) in features)
                _Feature(numeral: numeral, title: title, body: body),
            ],
          ),
          SizedBox(height: phone ? 36 : 56),
          const Hairline(),
          SizedBox(height: phone ? 24 : 32),
          Wrap(
            spacing: 56,
            runSpacing: 24,
            children: [
              _Fact(
                label: s.scLegendLabel,
                child: Wrap(
                  spacing: 18,
                  runSpacing: 10,
                  children: [
                    _LegendDot(const Color(0xFF7FA779), s.scLabelEstablished),
                    _LegendDot(const Color(0xFFCF8A3E), s.scLabelDebated),
                    _LegendDot(const Color(0xFF8C8FC7), s.scLabelTradition),
                    _LegendDot(const Color(0xFFC0605A), s.scLabelNotSupported),
                  ],
                ),
              ),
              _Fact(
                label: s.scLanguagesLabel,
                child: Text(
                  'English · Français · עברית · العربية',
                  style: interStyle(size: 14, color: palette.secondary),
                ),
              ),
              _Fact(
                label: s.scStackLabel,
                child: Text(
                  'Next.js · Supabase · pagefind · MapLibre',
                  style: interStyle(size: 14, color: palette.secondary),
                ),
              ),
            ],
          ),
          SizedBox(height: phone ? 32 : 44),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              LinkButton(label: s.scVisit, uri: _site, primary: true),
              LinkButton(label: s.scSource, uri: _source),
            ],
          ),
        ],
      ),
    );
  }
}

/// The eight eras as a horizontal, draggable film strip of portrait plates.
class _EraStrip extends StatefulWidget {
  const _EraStrip();

  @override
  State<_EraStrip> createState() => _EraStripState();
}

class _EraStripState extends State<_EraStrip> {
  final _controller = ScrollController();

  static const _gap = 20.0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _cardWidth(BuildContext context) => isPhone(context) ? 220 : 280;

  void _step(int direction) {
    if (!_controller.hasClients) return;
    final position = _controller.position;
    final target = (_controller.offset + direction * (_cardWidth(context) + _gap))
        .clamp(position.minScrollExtent, position.maxScrollExtent);
    _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    final palette = paletteOf(context);
    final phone = isPhone(context);
    final cardWidth = _cardWidth(context);

    final eras = [
      ('patriarchs', s.scEraPatriarchs, s.scDatePatriarchs),
      ('kingdoms', s.scEraKingdoms, s.scDateKingdoms),
      ('rome', s.scEraRome, s.scDateRome),
      ('caliphates', s.scEraCaliphates, s.scDateCaliphates),
      ('crusades', s.scEraCrusades, s.scDateCrusades),
      ('ottomans', s.scEraOttomans, s.scDateOttomans),
      ('mandate', s.scEraMandate, s.scDateMandate),
      ('since-2000', s.scEraSince2000, s.scDateSince2000),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: MonoLabel(
                s.scErasLabel.toUpperCase(),
                color: palette.tertiary,
                size: phone ? 11 : 12,
              ),
            ),
            const Spacer(),
            if (!phone) ...[
              Flexible(
                child: Text(
                  s.scAiNote,
                  textAlign: TextAlign.right,
                  style: monoStyle(size: 11, color: palette.muted),
                ),
              ),
              const SizedBox(width: 20),
              _ArrowButton(
                icon: Icons.arrow_back_rounded,
                label: s.scPrevious,
                onTap: () => _step(-1),
              ),
              const SizedBox(width: 8),
              _ArrowButton(
                icon: Icons.arrow_forward_rounded,
                label: s.scNext,
                onTap: () => _step(1),
              ),
            ],
          ],
        ),
        const SizedBox(height: 18),
        ScrollConfiguration(
          // Let a mouse drag the strip too, not only touch and trackpads.
          behavior: ScrollConfiguration.of(context).copyWith(
            dragDevices: PointerDeviceKind.values.toSet(),
            scrollbars: false,
          ),
          child: SingleChildScrollView(
            controller: _controller,
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < eras.length; i++) ...[
                  if (i > 0) const SizedBox(width: _gap),
                  _EraCard(
                    width: cardWidth,
                    index: i + 1,
                    image: 'assets/shared_centuries/${eras[i].$1}.webp',
                    title: eras[i].$2,
                    date: eras[i].$3,
                  ),
                ],
              ],
            ),
          ),
        ),
        if (phone) ...[
          const SizedBox(height: 14),
          Text(s.scAiNote, style: monoStyle(size: 10, color: palette.muted)),
        ],
      ],
    );
  }
}

class _EraCard extends StatefulWidget {
  const _EraCard({
    required this.width,
    required this.index,
    required this.image,
    required this.title,
    required this.date,
  });

  final double width;
  final int index;
  final String image;
  final String title;
  final String date;

  @override
  State<_EraCard> createState() => _EraCardState();
}

class _EraCardState extends State<_EraCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final number = widget.index.toString().padLeft(2, '0');
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: SizedBox(
        width: widget.width,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 4 / 5,
              child: ClipRect(
                child: AnimatedScale(
                  scale: _hovering ? 1.04 : 1.0,
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeOutCubic,
                  child: Image.asset(
                    widget.image,
                    fit: BoxFit.cover,
                    semanticLabel: widget.title,
                    errorBuilder: (context, error, stack) =>
                        ColoredBox(color: palette.panel),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              '$number · ${widget.date}',
              style: monoStyle(
                size: 11,
                color: _hovering ? palette.accent : palette.tertiary,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.title,
              style: displayStyle(size: 24, color: palette.ink, height: 1.15),
            ),
          ],
        ),
      ),
    );
  }
}

/// Mouse-only paging control for the strip. Kept out of the tab order: the
/// strip itself scrolls, and keyboard users reach the links below directly.
class _ArrowButton extends StatefulWidget {
  const _ArrowButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  State<_ArrowButton> createState() => _ArrowButtonState();
}

class _ArrowButtonState extends State<_ArrowButton> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: Semantics(
        button: true,
        label: widget.label,
        excludeSemantics: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _hovering ? palette.accent : Colors.transparent,
              borderRadius: BorderRadius.circular(2),
              border: Border.all(
                color: _hovering ? palette.accent : palette.surface(0.3),
              ),
            ),
            child: Icon(
              widget.icon,
              size: 18,
              color: _hovering ? palette.onAccent : palette.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _Feature extends StatelessWidget {
  const _Feature({
    required this.numeral,
    required this.title,
    required this.body,
  });

  final String numeral;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(height: 1, color: palette.accent.withValues(alpha: 0.5)),
        const SizedBox(height: 18),
        Text(
          numeral,
          style: displayStyle(size: 22, color: palette.accent, italic: true),
        ),
        const SizedBox(height: 8),
        Text(
          title,
          style: displayStyle(size: 28, color: palette.ink, height: 1.1),
        ),
        const SizedBox(height: 10),
        Text(
          body,
          style: interStyle(size: 15, color: palette.secondary, height: 1.6),
        ),
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MonoLabel(label.toUpperCase(), size: 11),
        const SizedBox(height: 10),
        child,
      ],
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot(this.color, this.label);

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            label,
            style: interStyle(size: 14, color: palette.secondary),
          ),
        ),
      ],
    );
  }
}
