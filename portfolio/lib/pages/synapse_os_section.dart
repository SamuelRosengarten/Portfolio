import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/section_layout.dart';
import '../widgets/synapse_os_demo.dart';

/// Chapter 02, Synapse OS, spanning two to three screens:
/// - Screen 1: Full-window interactive workstation demo with 4 live switchable views.
/// - Screen 2: System Architecture deep dive & comparative benchmark matrix.
/// - Screen 3: Core feature pillars, software craftsmanship philosophy & action links.
class SynapseOsSection extends StatelessWidget {
  const SynapseOsSection({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final phone = isPhone(context);

    return PageSection(
      background: palette.altBg,
      bordered: true,
      fitToScreen: false, // Allows natural continuous scrolling across 2-3 screen heights
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // SCREEN 1: Full-window interactive workstation demo stage
          const _WorkstationHeroScreen(),
          SizedBox(height: phone ? 48 : 96),

          // SCREEN 2: Technical Architecture & Comparative Benchmark Matrix
          const _ArchitectureAndBenchmarkScreen(),
          SizedBox(height: phone ? 48 : 96),

          // SCREEN 3: Core Feature Pillars, Craftsmanship Philosophy & Action CTA
          const _PhilosophyAndFeaturesScreen(),
        ],
      ),
    );
  }
}

/// Muted sage used for "passing" signals, in step with the brass accent.
const _sage = Color(0xFF7FA779);

// =============================================================================
// SCREEN 1: FULL-WINDOW WORKSTATION DEMO STAGE
// =============================================================================
class _WorkstationHeroScreen extends StatelessWidget {
  const _WorkstationHeroScreen();

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final s = stringsOf(context);
    final phone = isPhone(context);
    final viewportHeight = ViewportHeight.maybeOf(context) ?? 780.0;

    // Sized so that on desktop the section opening + demo comfortably fills
    // the window height below the header.
    final targetDemoHeight = phone
        ? 520.0
        : math.max(540.0, viewportHeight - (phone ? 180.0 : 210.0));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeading(
          chapter: '02',
          eyebrow: s.projectEyebrow,
          headline: s.projectHeadline,
          subhead: s.projectSubhead,
        ),
        SizedBox(height: phone ? 18 : 26),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Pill(
              s.tagLocalFirstOs,
              background: Colors.transparent,
              borderColor: palette.surface(0.2),
              color: palette.ink,
            ),
            Pill(
              s.tagZeroCloudAi,
              background: palette.accent.withValues(alpha: 0.14),
              borderColor: palette.accent.withValues(alpha: 0.4),
              color: palette.accentText,
            ),
            Pill(
              s.tagNextJsSqlite,
              background: Colors.transparent,
              borderColor: palette.surface(0.2),
              color: palette.tertiary,
            ),
            Pill(
              s.demoStatusTests,
              background: _sage.withValues(alpha: 0.12),
              borderColor: _sage.withValues(alpha: 0.4),
              color: _sage,
            ),
          ],
        ),
        SizedBox(height: phone ? 22 : 32),
        SizedBox(
          height: targetDemoHeight,
          child: const SynapseOsDemo(),
        ),
      ],
    );
  }
}

// =============================================================================
// SCREEN 2: TECHNICAL ARCHITECTURE & BENCHMARK MATRIX
// =============================================================================
class _ArchitectureAndBenchmarkScreen extends StatelessWidget {
  const _ArchitectureAndBenchmarkScreen();

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    final phone = isPhone(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeading(
          eyebrow: s.archSectionEyebrow,
          headline: s.archSectionHeadline,
          subhead: s.archSectionSubhead,
        ),
        SizedBox(height: phone ? 28 : 44),
        // 3 Architecture Pillars Grid
        AutoFitGrid(
          minItemWidth: 320,
          spacing: phone ? 16 : 20,
          children: [
            _ArchCard(
              index: 'A',
              icon: Icons.storage_rounded,
              title: s.archCardSqliteTitle,
              body: s.archCardSqliteBody,
              codeSnippet: 'better-sqlite3 · PRAGMA journal_mode = WAL;',
            ),
            _ArchCard(
              index: 'B',
              icon: Icons.bolt_rounded,
              title: s.archCardFts5Title,
              body: s.archCardFts5Body,
              codeSnippet: 'CREATE VIRTUAL TABLE notes_fts USING fts5(content, tokenize="porter");',
            ),
            _ArchCard(
              index: 'C',
              icon: Icons.sync_rounded,
              title: s.archCardWatcherTitle,
              body: s.archCardWatcherBody,
              codeSnippet: 'fs.watch(vaultDir, { recursive: true }, onAtomicChange);',
            ),
          ],
        ),
        SizedBox(height: phone ? 32 : 56),
        // Comparative Benchmark Matrix
        const _BenchmarkMatrixCard(),
      ],
    );
  }
}

class _ArchCard extends StatelessWidget {
  const _ArchCard({
    required this.index,
    required this.icon,
    required this.title,
    required this.body,
    required this.codeSnippet,
  });

  final String index;
  final IconData icon;
  final String title;
  final String body;
  final String codeSnippet;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final phone = isPhone(context);

    return Container(
      padding: EdgeInsets.all(phone ? 20 : 26),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: palette.surface(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              MonoLabel(index, size: 12),
              const Spacer(),
              Icon(icon, size: 18, color: palette.accent),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            title,
            style: displayStyle(
              size: phone ? 24 : 28,
              color: palette.ink,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: interStyle(
              size: 14,
              color: palette.secondary,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: palette.surface(0.04),
              borderRadius: BorderRadius.circular(2),
              border: Border(
                left: BorderSide(color: palette.accent, width: 2),
              ),
            ),
            child: Text(
              codeSnippet,
              style: monoStyle(
                size: 11,
                color: palette.tertiary,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BenchmarkMatrixCard extends StatelessWidget {
  const _BenchmarkMatrixCard();

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final s = stringsOf(context);
    final phone = isPhone(context);

    final rows = [
      (
        s.benchRowSearchLatency,
        s.benchValSynapseLatency,
        s.benchValCloudLatency,
        s.benchValPluginLatency,
      ),
      (
        s.benchRowDataPrivacy,
        s.benchValSynapsePrivacy,
        s.benchValCloudPrivacy,
        s.benchValPluginPrivacy,
      ),
      (
        s.benchRowOfflineReady,
        s.benchValSynapseOffline,
        s.benchValCloudOffline,
        s.benchValPluginOffline,
      ),
      (
        s.benchRowVendorLockin,
        s.benchValSynapseLockin,
        s.benchValCloudLockin,
        s.benchValPluginLockin,
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: palette.surface(0.1)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: phone ? 16 : 26,
              vertical: phone ? 16 : 20,
            ),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: palette.surface(0.1))),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.compare_arrows_rounded,
                  size: 18,
                  color: palette.accent,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    s.benchTitle,
                    style: displayStyle(
                      size: phone ? 22 : 26,
                      color: palette.ink,
                      height: 1.1,
                    ),
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: phone ? 620 : 800,
              ),
              child: Table(
                columnWidths: const {
                  0: FlexColumnWidth(2.0),
                  1: FlexColumnWidth(2.3),
                  2: FlexColumnWidth(2.2),
                  3: FlexColumnWidth(2.2),
                },
                children: [
                  TableRow(
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: palette.surface(0.1))),
                    ),
                    children: [
                      _TableCellHeader(s.benchColMetric),
                      _TableCellHeader(s.benchColSynapse, isHighlight: true),
                      _TableCellHeader(s.benchColCloud),
                      _TableCellHeader(s.benchColPlugins),
                    ],
                  ),
                  for (final row in rows)
                    TableRow(
                      decoration: BoxDecoration(
                        border: Border(bottom: BorderSide(color: palette.surface(0.06))),
                      ),
                      children: [
                        _TableCellText(row.$1, isLabel: true),
                        _TableCellText(row.$2, isHighlight: true),
                        _TableCellText(row.$3),
                        _TableCellText(row.$4),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TableCellHeader extends StatelessWidget {
  const _TableCellHeader(this.text, {this.isHighlight = false});
  final String text;
  final bool isHighlight;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Text(
        text.toUpperCase(),
        style: monoStyle(
          size: 11,
          letterSpacing: 1,
          color: isHighlight ? palette.accent : palette.tertiary,
        ),
      ),
    );
  }
}

class _TableCellText extends StatelessWidget {
  const _TableCellText(
    this.text, {
    this.isLabel = false,
    this.isHighlight = false,
  });

  final String text;
  final bool isLabel;
  final bool isHighlight;

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    return Container(
      color: isHighlight ? palette.accent.withValues(alpha: 0.06) : null,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Text(
        text,
        style: isLabel
            ? interStyle(size: 13.5, color: palette.ink, weight: FontWeight.w500)
            : monoStyle(
                size: 12,
                weight: isHighlight ? FontWeight.w600 : FontWeight.w400,
                color: isHighlight ? palette.accentText : palette.tertiary,
              ),
      ),
    );
  }
}

// =============================================================================
// SCREEN 3: CORE FEATURES, CRAFTSMANSHIP & ACTION CALL
// =============================================================================
class _PhilosophyAndFeaturesScreen extends StatelessWidget {
  const _PhilosophyAndFeaturesScreen();

  @override
  Widget build(BuildContext context) {
    final palette = paletteOf(context);
    final s = stringsOf(context);
    final phone = isPhone(context);

    final features = [
      (
        icon: Icons.psychology_outlined,
        title: s.featureHintsTitle,
        body: s.featureHintsBody,
      ),
      (
        icon: Icons.hub_outlined,
        title: s.featureDashboardTitle,
        body: s.featureDashboardBody,
      ),
      (
        icon: Icons.search_rounded,
        title: s.featureReportsTitle,
        body: s.featureReportsBody,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 3 Core Features, set like magazine columns under an accent rule
        AutoFitGrid(
          minItemWidth: 300,
          spacing: phone ? 24 : 40,
          runSpacing: 32,
          children: [
            for (final f in features)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 1,
                    color: palette.accent.withValues(alpha: 0.5),
                  ),
                  const SizedBox(height: 18),
                  Icon(f.icon, size: 20, color: palette.accent),
                  const SizedBox(height: 14),
                  Text(
                    f.title,
                    style: displayStyle(
                      size: phone ? 24 : 28,
                      color: palette.ink,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    f.body,
                    style: interStyle(
                      size: 14.5,
                      color: palette.secondary,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
          ],
        ),
        SizedBox(height: phone ? 40 : 72),

        // Craftsmanship & Sovereignty Banner
        Container(
          padding: EdgeInsets.all(phone ? 24 : 48),
          decoration: BoxDecoration(
            color: palette.card,
            borderRadius: BorderRadius.circular(2),
            border: Border.all(color: palette.surface(0.12)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              MonoLabel(s.craftSectionEyebrow.toUpperCase(), size: phone ? 11 : 12),
              SizedBox(height: phone ? 14 : 20),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Text(
                  s.craftSectionHeadline,
                  style: displayStyle(
                    size: phone ? 32 : 48,
                    color: palette.ink,
                    height: 1.05,
                    letterSpacing: -0.6,
                  ),
                ),
              ),
              SizedBox(height: phone ? 14 : 20),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Text(
                  s.craftSectionBody,
                  style: interStyle(
                    size: phone ? 14.5 : 16,
                    color: palette.secondary,
                    height: 1.65,
                  ),
                ),
              ),
              SizedBox(height: phone ? 24 : 36),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  LinkButton(
                    label: s.viewWebsite,
                    uri: Uri.parse('https://synapse-os.ca'),
                    primary: true,
                  ),
                  LinkButton(
                    label: s.sourceOnGitHub,
                    uri: Uri.parse('https://github.com/SamuelRosengarten/Synapse-OS'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
