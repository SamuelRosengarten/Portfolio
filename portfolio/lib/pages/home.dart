import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dungeon/dungeon_view.dart';
import '../game/game_state.dart';
import '../i18n/app_language.dart';
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';
import '../widgets/site_header.dart';
import 'about_section.dart' show PlayerCardWindow;
import 'contact_section.dart';
import 'popups.dart';
import 'projects_gallery.dart';
import 'world_alef.dart';
import 'world_canada.dart';
import 'world_centuries.dart';
import 'world_layout.dart' show OpenAtGame;
import 'world_synapse.dart';

/// The whole page is the game: a pinned HUD above the dungeon, filling the
/// window. The projects, the player card and the contact card are windows
/// that open over it, from the HUD, the drawer, a realm's boss at half
/// health or a cleared realm's exit.
///
/// Home also runs the game layer: it marks worlds as visited as their window
/// opens, shows a toast for each new achievement, and listens for the secret
/// code.
class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final _active = ValueNotifier(SiteSection.dungeon);
  final _burst = ValueNotifier(0);
  final _dungeonFocus = FocusNode(debugLabel: 'dungeon');
  final _dungeon = GlobalKey<DungeonSectionState>();

  static const _code = [
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.keyB,
    LogicalKeyboardKey.keyA,
  ];
  int _codeProgress = 0;
  bool _windowOpen = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _dungeonFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _active.dispose();
    _burst.dispose();
    _dungeonFocus.dispose();
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    final key = event.logicalKey;
    // The first key pressed is the visitor pressing start.
    GameScope.read(context).unlock(Achievement.pressStart);
    if (key == _code[_codeProgress]) {
      _codeProgress++;
      if (_codeProgress == _code.length) {
        _codeProgress = 0;
        GameScope.read(context).unlock(Achievement.secretCode);
        _burst.value++;
      }
    } else {
      _codeProgress = key == _code.first ? 1 : 0;
    }
    return false;
  }

  /// Opens a window over the game and waits for it to close. Only one at a
  /// time, and the game takes the keyboard back afterwards.
  Future<T?> _window<T>(
    SiteSection section,
    Widget child,
    Color accent,
    String label,
  ) async {
    if (_windowOpen || !mounted) return null;
    _windowOpen = true;
    _dungeon.currentState?.covered(true);
    _active.value = section;
    final game = GameScope.read(context);
    final world = worldOf(section);
    if (world != null) game.visit(world);
    if (section == SiteSection.contact) game.unlock(Achievement.savePoint);
    try {
      return await showGameWindow<T>(
        context,
        child: child,
        accent: accent,
        label: label,
      );
    } finally {
      _windowOpen = false;
      if (mounted) {
        _dungeon.currentState?.covered(false);
        _active.value = SiteSection.dungeon;
        _dungeonFocus.requestFocus();
      }
    }
  }

  /// Opens a project; with [play], scrolled to its mini-game.
  Future<void> _openWorld(World w, {bool play = false}) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    return _window<void>(
      sectionOf(w),
      OpenAtGame(
        play: play,
        child: switch (w) {
          World.synapse => const SynapseWorld(),
          World.centuries => const CenturiesWorld(),
          World.canada => const CanadaWorld(),
          World.alef => const AlefWorld(),
        },
      ),
      p.world(w),
      s.worldName(w),
    );
  }

  /// The gallery, and whatever is opened from it. Closing a project comes
  /// back here; closing the gallery goes back to the game.
  Future<void> _openGallery() async {
    final color = paletteOf(context).coin;
    final label = stringsOf(context).navProjects;
    while (mounted) {
      final pick = await _window<GalleryPick>(
        SiteSection.projects,
        const ProjectsGallery(),
        color,
        label,
      );
      if (pick == null || !mounted) return;
      await _openWorld(pick.world, play: pick.play);
    }
  }

  Future<void> _openContact() {
    final p = paletteOf(context);
    return _window<void>(
      SiteSection.contact,
      const ContactSection(),
      p.pink,
      'Contact',
    );
  }

  Future<void> _onSelected(SiteSection section) {
    final p = paletteOf(context);
    final w = worldOf(section);
    if (w != null) return _openWorld(w);
    switch (section) {
      case SiteSection.contact:
        return _openContact();
      case SiteSection.projects:
        return _openGallery();
      case SiteSection.about:
        return _window<void>(
          section,
          const PlayerCardWindow(),
          p.coin,
          navLabel(languageOf(context), section),
        );
      default:
        _dungeon.currentState?.start();
        _dungeonFocus.requestFocus();
        return Future.value();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: NavDrawer(onSelected: _onSelected),
      backgroundColor: paletteOf(context).bg,
      body: Stack(
        children: [
          Column(
            children: [
              SiteHeader(active: _active, onSelected: _onSelected),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) => ViewportHeight(
                    height: constraints.maxHeight,
                    child: DungeonSection(
                      key: _dungeon,
                      focusNode: _dungeonFocus,
                      onEnterWorld: _openWorld,
                      onSave: _openContact,
                      onProjects: _openGallery,
                      onStart: () =>
                          GameScope.read(context)
                              .unlock(Achievement.pressStart),
                    ),
                  ),
                ),
              ),
            ],
          ),
          Positioned.fill(
            child: IgnorePointer(child: _ConfettiBurst(trigger: _burst)),
          ),
          const _AchievementToast(),
        ],
      ),
    );
  }
}

/// Slides an "achievement unlocked" card in at the top for a few seconds
/// whenever [GameState.fresh] is set.
class _AchievementToast extends StatefulWidget {
  const _AchievementToast();

  @override
  State<_AchievementToast> createState() => _AchievementToastState();
}

class _AchievementToastState extends State<_AchievementToast> {
  Achievement? _showing;
  Timer? _timer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final game = GameScope.of(context);
    final fresh = game.fresh;
    if (fresh != null) {
      game.clearFresh();
      _showing = fresh;
      _timer?.cancel();
      _timer = Timer(const Duration(milliseconds: 3200), () {
        if (mounted) setState(() => _showing = null);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final phone = isPhone(context);
    final a = _showing;
    return Positioned(
      top: phone ? 120 : 84,
      left: phone ? 12 : null,
      right: phone ? 12 : 24,
      child: IgnorePointer(
        child: AnimatedSwitcher(
          duration: reduceMotion(context)
              ? Duration.zero
              : const Duration(milliseconds: 260),
          transitionBuilder: (child, anim) => SlideTransition(
            position: Tween(
              begin: const Offset(0, -0.4),
              end: Offset.zero,
            ).animate(anim),
            child: FadeTransition(opacity: anim, child: child),
          ),
          child: a == null
              ? const SizedBox.shrink()
              : Semantics(
                  liveRegion: true,
                  key: ValueKey(a),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 380),
                    child: GamePanel(
                      glow: p.coin,
                      shadow: 6,
                      padding: const EdgeInsets.fromLTRB(14, 14, 20, 14),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  Color.lerp(p.coin, Colors.white, 0.45)!,
                                  p.coin,
                                  Color.lerp(p.coin, Colors.black, 0.3)!,
                                ],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: p.coin.withValues(alpha: 0.6),
                                  blurRadius: 16,
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.emoji_events,
                              size: 22,
                              color: p.onAccent,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${s.achievementUnlocked} +100',
                                  style: hudStyle(size: 11.5, color: p.coin),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  s.achievementTitle(a),
                                  style: bodyStyle(
                                    size: 16,
                                    color: p.ink,
                                    weight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  s.achievementBody(a),
                                  style: bodyStyle(size: 13, color: p.dim),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// A one-shot shower of square pixel confetti, fired by bumping [trigger].
class _ConfettiBurst extends StatefulWidget {
  const _ConfettiBurst({required this.trigger});

  final ValueNotifier<int> trigger;

  @override
  State<_ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<_ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void initState() {
    super.initState();
    widget.trigger.addListener(_fire);
  }

  void _fire() {
    if (reduceMotion(context)) return;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    widget.trigger.removeListener(_fire);
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) => _c.isAnimating
          ? CustomPaint(
              painter: _ConfettiPainter(_c.value, [
                p.pink,
                p.coin,
                p.mint,
                p.cyan,
                p.world(World.synapse),
              ]),
            )
          : const SizedBox.shrink(),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t, this.colors);

  final double t;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(11);
    final paint = Paint();
    for (var i = 0; i < 160; i++) {
      final x0 = r.nextDouble() * size.width;
      final vy = 0.6 + r.nextDouble() * 0.8;
      final sway = math.sin(t * 8 + i) * 18;
      final y = -20 + t * vy * size.height * 1.2;
      paint.color = colors[i % colors.length].withValues(alpha: 1 - t * 0.6);
      final s = i % 3 == 0 ? 8.0 : 5.0;
      canvas.drawRect(
        Rect.fromLTWH(x0 + sway, y - r.nextDouble() * 200, s, s),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
