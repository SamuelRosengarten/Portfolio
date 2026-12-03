import 'package:flutter/material.dart';

import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/section_layout.dart';
import '../widgets/site_header.dart';

/// Chapter 01, the hero: an oversized serif greeting, a short bio beside an
/// index of languages and tools, and the four-step path along the bottom.
class AboutSection extends StatelessWidget {
  const AboutSection({super.key, required this.onSelected});

  /// Scrolls to another section — the hero's two buttons use it.
  final ValueChanged<SiteSection> onSelected;

  @override
  Widget build(BuildContext context) {
    final phone = isPhone(context);
    return PageSection(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _Masthead(),
          SizedBox(height: phone ? 28 : 40),
          LayoutBuilder(
            builder: (context, constraints) {
              final intro = _Intro(onSelected: onSelected);
              const tools = _ToolIndex();
              if (constraints.maxWidth >= 880) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 5, child: intro),
                    const SizedBox(width: 72),
                    const Expanded(flex: 4, child: tools),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  intro,
                  SizedBox(height: phone ? 32 : 48),
                  tools,
                ],
              );
            },
          ),
          SizedBox(height: phone ? 36 : 64),
          const _Path(),
        ],
      ),
    );
  }
}

/// Chapter mark, availability, greeting and tagline.
class _Masthead extends StatelessWidget {
  const _Masthead();

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final s = stringsOf(context);
    final phone = isPhone(context);
    final width = MediaQuery.sizeOf(context).width;
    final greeting = phone ? 60.0 : (width * 0.1).clamp(72.0, 148.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            MonoLabel('01', size: phone ? 11 : 12),
            const SizedBox(width: 14),
            SizedBox(
              width: phone ? 28 : 56,
              child: Divider(height: 1, thickness: 1, color: palette.accent),
            ),
            const SizedBox(width: 14),
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: const Color(0xFF7FA779),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF7FA779).withValues(alpha: 0.5),
                    blurRadius: 8,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                s.openToInternships.toUpperCase(),
                style: monoStyle(
                  size: phone ? 11 : 12,
                  color: palette.tertiary,
                  letterSpacing: 1.2,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: phone ? 20 : 28),
        Text(
          '${s.heroGreeting}.',
          style: displayStyle(
            size: greeting,
            color: palette.ink,
            height: 0.95,
            letterSpacing: phone ? -1.2 : -3,
          ),
        ),
        SizedBox(height: phone ? 6 : 10),
        Text(
          s.heroTagline,
          style: displayStyle(
            size: (greeting * 0.42).roundToDouble(),
            color: palette.accentText,
            height: 1.15,
            italic: true,
          ),
        ),
      ],
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro({required this.onSelected});

  final ValueChanged<SiteSection> onSelected;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final s = stringsOf(context);
    final phone = isPhone(context);
    final width = MediaQuery.sizeOf(context).width;
    final buttons = phone
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PillButton(
                label: s.seeMyWork,
                filled: true,
                expand: true,
                onPressed: () => onSelected(SiteSection.synapseOs),
              ),
              const SizedBox(height: 10),
              PillButton(
                label: s.getInTouch,
                expand: true,
                onPressed: () => onSelected(SiteSection.contact),
              ),
            ],
          )
        : Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              PillButton(
                label: s.seeMyWork,
                filled: true,
                icon: Icons.arrow_downward_rounded,
                onPressed: () => onSelected(SiteSection.synapseOs),
              ),
              PillButton(
                label: s.getInTouch,
                onPressed: () => onSelected(SiteSection.contact),
              ),
            ],
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Text(
            s.aboutBio,
            style: interStyle(
              size: phone ? 16 : (width * 0.014).clamp(16.0, 19.0),
              color: palette.secondary,
              height: 1.65,
            ),
          ),
        ),
        SizedBox(height: phone ? 24 : 32),
        buttons,
      ],
    );
  }
}

const _tools = [
  'TypeScript',
  'Next.js',
  'SQLite',
  'Ollama',
  'Flutter',
  'Dart',
  'C#',
  'Node.js',
];

/// The languages and tools as a numbered two-column index, ruled like the
/// contents page of a book.
class _ToolIndex extends StatelessWidget {
  const _ToolIndex();

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final s = stringsOf(context);
    final phone = isPhone(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonoLabel(
          s.languagesAndTools.toUpperCase(),
          size: phone ? 11 : 12,
          color: palette.tertiary,
        ),
        const SizedBox(height: 14),
        const Hairline(alpha: 0.2),
        AutoFitGrid(
          minItemWidth: 150,
          spacing: 28,
          runSpacing: 0,
          children: [
            for (var i = 0; i < _tools.length; i++)
              _ToolEntry(number: i + 1, name: _tools[i]),
          ],
        ),
      ],
    );
  }
}

class _ToolEntry extends StatelessWidget {
  const _ToolEntry({required this.number, required this.name});

  final int number;
  final String name;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: palette.surface(0.1))),
      ),
      child: Row(
        children: [
          Text(
            number.toString().padLeft(2, '0'),
            style: monoStyle(size: 11, color: palette.accent),
          ),
          const SizedBox(width: 14),
          Flexible(
            child: Text(
              name,
              overflow: TextOverflow.ellipsis,
              style: displayStyle(size: 22, color: palette.ink, height: 1.2),
            ),
          ),
        ],
      ),
    );
  }
}

/// Before / now / next / after: a horizontal timeline on desktop, a vertical
/// rail on a phone.
class _Path extends StatelessWidget {
  const _Path();

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final s = stringsOf(context);
    final phone = isPhone(context);

    final steps = [
      (s.pathBefore, s.pathBeforeTitle, s.pathBeforeBody, false),
      (
        s.pathNow,
        phone ? s.pathNowShort : s.pathNowTitle,
        phone ? null : s.pathNowBody,
        true,
      ),
      (s.pathNext, s.pathNextTitle, s.pathNextBody, false),
      (s.pathAfter, s.pathAfterTitle, s.pathAfterBody, false),
    ];

    if (phone) {
      return Container(
        padding: const EdgeInsets.only(left: 20),
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: palette.surface(0.16))),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < steps.length; i++) ...[
              if (i > 0) const SizedBox(height: 22),
              _PathStep(
                label: '0${i + 1} · ${steps[i].$1}',
                title: steps[i].$2,
                body: steps[i].$3,
                current: steps[i].$4,
                rail: false,
              ),
            ],
          ],
        ),
      );
    }
    return AutoFitGrid(
      minItemWidth: 200,
      spacing: 0,
      runSpacing: 28,
      children: [
        for (var i = 0; i < steps.length; i++)
          _PathStep(
            label: '0${i + 1} · ${steps[i].$1}',
            title: steps[i].$2,
            body: steps[i].$3,
            current: steps[i].$4,
            rail: true,
          ),
      ],
    );
  }
}

class _PathStep extends StatelessWidget {
  const _PathStep({
    required this.label,
    required this.title,
    required this.body,
    required this.current,
    required this.rail,
  });

  final String label;
  final String title;
  final String? body;
  final bool current;

  /// Draw the dot-and-line timeline above the step (desktop only).
  final bool rail;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final phone = isPhone(context);
    return Padding(
      padding: EdgeInsets.only(right: rail ? 28 : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (rail) ...[
            Row(
              children: [
                Container(
                  width: 11,
                  height: 11,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: current ? palette.accent : palette.bg,
                    border: Border.all(
                      color: current ? palette.accent : palette.surface(0.35),
                      width: 1.5,
                    ),
                  ),
                ),
                Expanded(
                  child: Container(height: 1, color: palette.surface(0.14)),
                ),
              ],
            ),
            const SizedBox(height: 18),
          ],
          Text(
            label.toUpperCase(),
            style: monoStyle(
              size: phone ? 11 : 11.5,
              color: current ? palette.accent : palette.tertiary,
              letterSpacing: 1,
            ),
          ),
          SizedBox(height: phone ? 4 : 8),
          Text(
            title,
            style: displayStyle(
              size: phone ? 22 : 26,
              color: palette.ink,
              height: 1.1,
            ),
          ),
          if (body != null) ...[
            const SizedBox(height: 8),
            Text(
              body!,
              style: interStyle(size: 14, color: palette.tertiary, height: 1.55),
            ),
          ],
        ],
      ),
    );
  }
}
