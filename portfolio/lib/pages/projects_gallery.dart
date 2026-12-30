import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../dungeon/wall_banner.dart';
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';
import 'world_centuries.dart';
import 'world_synapse.dart';

/// What the visitor chose in the gallery: a project, and whether to land on
/// its mini-game.
typedef GalleryPick = ({World world, bool play});

/// The tools behind each project, most telling first.
const Map<World, List<String>> kStacks = {
  World.synapse: [
    'Next.js 16',
    'React 19',
    'TypeScript',
    'Supabase',
    'Tauri',
    'Vitest',
    'pgTAP',
  ],
  World.centuries: [
    'Next.js 16',
    'TypeScript',
    'next-intl',
    'MapLibre',
    'Three.js',
    'Pagefind',
    'Zod',
  ],
  World.canada: [
    'React 19',
    'TypeScript',
    'Vite',
    'Supabase',
    'MapLibre',
    'Three.js',
    'Vitest',
  ],
  World.alef: ['Swift', 'SwiftUI', 'WidgetKit', 'Speech', 'XcodeGen', 'XCTest'],
};

/// All four projects on one page, for someone who came for the work and not
/// for the game. Pops with a [GalleryPick] when one is opened.
class ProjectsGallery extends StatelessWidget {
  const ProjectsGallery({super.key});

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final width = MediaQuery.sizeOf(context).width;
    final phone = isPhone(context);
    final cards = [for (final w in World.values) _ProjectCard(w)];
    return ColoredBox(
      color: p.bg,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          pageGutter(width),
          phone ? 28 : 40,
          pageGutter(width),
          40,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 48),
              child: SectionTitle(
                eyebrow: s.navProjects.toUpperCase(),
                title: s.galleryTitle,
                subtitle: s.gallerySub,
              ),
            ),
            SizedBox(height: phone ? 24 : 30),
            if (width >= 1200)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, w) in World.values.indexed) ...[
                      if (i > 0) const SizedBox(width: 16),
                      Expanded(child: _ProjectCard(w, narrow: true)),
                    ],
                  ],
                ),
              )
            else if (width >= 900)
              for (var row = 0; row < 2; row++) ...[
                if (row > 0) const SizedBox(height: 22),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: cards[row * 2]),
                      const SizedBox(width: 22),
                      Expanded(child: cards[row * 2 + 1]),
                    ],
                  ),
                ),
              ]
            else
              for (final (i, card) in cards.indexed) ...[
                if (i > 0) const SizedBox(height: 18),
                card,
              ],
          ],
        ),
      ),
    );
  }
}

class _ProjectCard extends StatefulWidget {
  const _ProjectCard(this.world, {this.narrow = false});

  final World world;

  /// One of four across: a shorter cover, and buttons stacked at the foot.
  final bool narrow;

  @override
  State<_ProjectCard> createState() => _ProjectCardState();
}

class _ProjectCardState extends State<_ProjectCard> {
  bool _hover = false;

  void _open({bool play = false}) =>
      Navigator.of(context).pop<GalleryPick>((world: widget.world, play: play));

  Widget _body(BuildContext context, List<Widget> buttons) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final w = widget.world;
    final c = p.world(w);
    final narrow = widget.narrow;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        narrow ? 16 : 20,
        narrow ? 8 : 16,
        narrow ? 16 : 20,
        narrow ? 16 : 20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.worldName(w),
            style: displayStyle(size: narrow ? 21 : 25, color: p.ink),
          ),
          const SizedBox(height: 3),
          Text(
            s.worldKind(w),
            style: bodyStyle(
              size: narrow ? 12.5 : 13.5,
              color: c,
              weight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            s.worldBlurb(w),
            style: bodyStyle(
              size: narrow ? 14 : 15.5,
              color: p.dim,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in kStacks[w]!.take(narrow ? 4 : 5))
                ItemSlot(t, color: c),
            ],
          ),
          if (narrow) const Spacer(),
          SizedBox(height: narrow ? 16 : 18),
          if (narrow)
            for (final (i, b) in buttons.indexed) ...[
              if (i > 0) const SizedBox(height: 8),
              SizedBox(width: double.infinity, child: b),
            ]
          else
            Wrap(spacing: 10, runSpacing: 10, children: buttons),
        ],
      ),
    );
  }

  List<Widget> _buttons(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final w = widget.world;
    final quiet = p.dark ? const Color(0xFF3A3346) : const Color(0xFFD8CCB2);
    final site = switch (w) {
      World.synapse => (s.synVisit, SynapseWorld.site),
      World.centuries => (s.scVisit, CenturiesWorld.site),
      _ => null,
    };
    return [
      GameButton(
        key: ValueKey('gallery-open-${w.name}'),
        label: s.viewProject,
        compact: true,
        icon: Icons.arrow_forward_rounded,
        color: p.world(w),
        semanticLabel: '${s.viewProject}: ${s.worldName(w)}',
        onPressed: _open,
      ),
      GameButton(
        key: ValueKey('gallery-play-${w.name}'),
        label: s.playMiniGame,
        compact: true,
        icon: Icons.sports_esports_rounded,
        color: quiet,
        semanticLabel: '${s.playMiniGame}: ${s.worldName(w)}',
        onPressed: () => _open(play: true),
      ),
      if (site != null)
        GameLinkButton(
          label: site.$1,
          uri: site.$2,
          compact: true,
          color: quiet,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final w = widget.world;
    final c = p.world(w);
    final motion = !reduceMotion(context);
    final narrow = widget.narrow;
    final buttons = _buttons(context);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        onTap: _open,
        // The button below says the same to a screen reader.
        excludeFromSemantics: true,
        child: AnimatedContainer(
          duration: motion ? const Duration(milliseconds: 200) : Duration.zero,
          decoration: BoxDecoration(
            color: p.panel,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: c.withValues(alpha: _hover ? 0.95 : 0.4),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: c.withValues(alpha: _hover ? 0.35 : 0.08),
                blurRadius: _hover ? 34 : 18,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8.5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: narrow ? 138 : (isPhone(context) ? 168 : 190),
                  child: ClipRect(
                    child: AnimatedScale(
                      scale: _hover && motion ? 1.045 : 1,
                      duration: const Duration(milliseconds: 420),
                      curve: Curves.easeOutCubic,
                      child: WorldCover(w),
                    ),
                  ),
                ),
                if (narrow)
                  Expanded(child: _body(context, buttons))
                else
                  _body(context, buttons),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A project's cover: its own art, washed into its colour at the foot.
/// Decorative, so screen readers skip it.
class WorldCover extends StatelessWidget {
  const WorldCover(this.world, {super.key, this.bare = false});

  final World world;

  /// Just the art: no wash at the foot and no device in the corner.
  final bool bare;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final c = p.world(world);
    Widget art(String asset, [Alignment at = Alignment.center]) =>
        Image.asset(asset, fit: BoxFit.cover, alignment: at);
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, box) {
          final h = box.maxHeight;
          final w = box.maxWidth;
          return Stack(
            fit: StackFit.expand,
            clipBehavior: Clip.hardEdge,
            children: [
              ...switch (world) {
                World.synapse => [
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFF2A1D5E), Color(0xFF120C28)],
                      ),
                    ),
                  ),
                  const CustomPaint(painter: _CircuitPainter()),
                  // The app itself, a phone leaning into the frame.
                  for (final (x, top, turn) in [
                    (0.30, 0.34, -0.12),
                    (0.60, 0.12, 0.08),
                  ])
                    Positioned(
                      left: w * x,
                      top: h * top,
                      width: math.max(96, h * 0.62),
                      child: Transform.rotate(
                        angle: turn,
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: const Color(0xFF453C66),
                              width: 3,
                            ),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0xAA000000),
                                blurRadius: 24,
                                offset: Offset(0, 10),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(11),
                            child: Image.asset(
                              'assets/worlds/synapse_today.webp',
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
                World.centuries => [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final (i, name) in const [
                        'kingdoms',
                        'rome',
                        'caliphates',
                        'ottomans',
                      ].indexed) ...[
                        if (i > 0) Container(width: 2, color: p.panel),
                        Expanded(
                          child: art('assets/shared_centuries/$name.webp'),
                        ),
                      ],
                    ],
                  ),
                ],
                World.canada => [
                  art(
                    'assets/worlds/canada_rockies.webp',
                    const Alignment(0, 0.1),
                  ),
                ],
                World.alef => [
                  art(
                    'assets/worlds/alef_caves.webp',
                    const Alignment(0, 0.25),
                  ),
                  Positioned(
                    left: w * 0.14,
                    bottom: -h * 0.18,
                    height: h * 1.05,
                    child: Image.asset('assets/worlds/alef_hero.webp'),
                  ),
                  Positioned(
                    right: w * 0.14,
                    bottom: -h * 0.12,
                    height: h * 1.05,
                    child: Image.asset('assets/worlds/alef_shade.webp'),
                  ),
                  Center(
                    child: Text(
                      'א',
                      style:
                          bodyStyle(
                            size: h * 0.42,
                            color: const Color(0xFFFFD08A),
                            weight: FontWeight.w700,
                          ).copyWith(
                            shadows: const [
                              Shadow(color: Color(0xFFFF7A1C), blurRadius: 26),
                            ],
                          ),
                    ),
                  ),
                ],
              },
              if (!bare)
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        c.withValues(alpha: 0.10),
                        c.withValues(alpha: 0),
                        p.panel.withValues(alpha: 0.85),
                        p.panel,
                      ],
                      stops: const [0, 0.45, 0.93, 1],
                    ),
                  ),
                ),
              if (!bare)
                Positioned(
                  left: 14,
                  top: 14,
                  width: 38,
                  height: 38,
                  child: CustomPaint(painter: _DevicePainter(world, c)),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// The realm's device in a dark roundel, the same one its banners carry.
class _DevicePainter extends CustomPainter {
  const _DevicePainter(this.world, this.color);

  final World world;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = const Color(0xE00E0B14));
    canvas.drawCircle(
      c,
      r - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = color,
    );
    realmDevice(canvas, world, c, r * 0.5, color);
  }

  @override
  bool shouldRepaint(_DevicePainter old) =>
      old.world != world || old.color != color;
}

/// Faint traces behind the Synapse phones.
class _CircuitPainter extends CustomPainter {
  const _CircuitPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(4);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0x55A78BFA);
    final dot = Paint()..color = const Color(0x99C9B8FF);
    for (var i = 0; i < 26; i++) {
      var x = (r.nextInt(30) / 30) * size.width;
      var y = (r.nextInt(12) / 12) * size.height;
      final path = Path()..moveTo(x, y);
      for (var k = 0; k < 3; k++) {
        if (k.isEven) {
          x += (r.nextInt(7) - 3) * size.width / 24;
        } else {
          y += (r.nextInt(5) - 2) * size.height / 10;
        }
        path.lineTo(x, y);
      }
      canvas.drawPath(path, line);
      canvas.drawCircle(Offset(x, y), 2.2, dot);
    }
  }

  @override
  bool shouldRepaint(_CircuitPainter old) => false;
}
