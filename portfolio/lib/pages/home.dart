import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../dungeon/dungeon_view.dart';
import '../game/game_state.dart';
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';
import '../widgets/site_header.dart';
import 'about_section.dart';
import 'contact_section.dart';
import 'world_alef.dart';
import 'world_canada.dart';
import 'world_centuries.dart';
import 'world_synapse.dart';

/// The whole page: a pinned HUD above one continuously scrolling column of
/// sections. Picking a section in the HUD (or the drawer on a phone) scrolls to
/// it, and the HUD highlights whichever section is at the top of the viewport.
///
/// Home also runs the game layer: it marks worlds as visited as they scroll
/// into view, shows a toast for each new achievement, and listens for the
/// secret code.
class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final _scroll = ScrollController();
  final _viewportKey = GlobalKey();
  final _sectionKeys = {for (final s in SiteSection.values) s: GlobalKey()};
  final _active = ValueNotifier(SiteSection.about);
  final _burst = ValueNotifier(0);
  final _start = ValueNotifier(0);
  final _dungeonFocus = FocusNode(debugLabel: 'dungeon');

  static const _activeThreshold = 140.0;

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

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_updateActive);
    _active.addListener(_onActiveChanged);
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _scroll
      ..removeListener(_updateActive)
      ..dispose();
    _active.dispose();
    _burst.dispose();
    _start.dispose();
    _dungeonFocus.dispose();
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    final key = event.logicalKey;
    final focus = FocusManager.instance.primaryFocus;
    if ((key == LogicalKeyboardKey.enter ||
            key == LogicalKeyboardKey.numpadEnter) &&
        _active.value == SiteSection.about &&
        (focus == null || focus is FocusScopeNode)) {
      _start.value++;
    }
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

  void _onActiveChanged() {
    final game = GameScope.read(context);
    final world = worldOf(_active.value);
    if (world != null) game.visit(world);
    if (_active.value == SiteSection.contact) {
      game.unlock(Achievement.savePoint);
    }
  }

  void _updateActive() {
    final viewport = _viewportKey.currentContext?.findRenderObject();
    if (viewport is! RenderBox || !viewport.attached || !_scroll.hasClients) {
      return;
    }
    if (_scroll.position.pixels >= _scroll.position.maxScrollExtent - 8) {
      _active.value = SiteSection.values.last;
      return;
    }
    final viewportTop = viewport.localToGlobal(Offset.zero).dy;
    var current = SiteSection.about;
    for (final section in SiteSection.values) {
      final box = _sectionKeys[section]!.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      if (box.localToGlobal(Offset.zero).dy - viewportTop <= _activeThreshold) {
        current = section;
      }
    }
    _active.value = current;
  }

  Future<void> _onSelected(SiteSection section) async {
    final context = _sectionKeys[section]!.currentContext;
    if (context == null) return;
    await Scrollable.ensureVisible(
      context,
      duration: reduceMotion(this.context)
          ? Duration.zero
          : const Duration(milliseconds: 550),
      curve: Curves.easeOutCubic,
    );
  }

  /// Scrolls to the dungeon and hands it the keyboard.
  void _enterDungeon() {
    _dungeonFocus.requestFocus();
    _onSelected(SiteSection.dungeon).then((_) {
      if (mounted) _dungeonFocus.requestFocus();
    });
  }

  Widget _keyed(SiteSection s, Widget child) =>
      KeyedSubtree(key: _sectionKeys[s], child: child);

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
                    child: ReturnToDungeon(
                      onReturn: _enterDungeon,
                      child: SingleChildScrollView(
                        key: _viewportKey,
                        controller: _scroll,
                        child: Column(
                          children: [
                            _keyed(
                              SiteSection.about,
                              AboutSection(
                                startSignal: _start,
                                onStart: _enterDungeon,
                                onSkip: () => _onSelected(SiteSection.synapse),
                              ),
                            ),
                            _keyed(
                              SiteSection.dungeon,
                              DungeonSection(
                                focusNode: _dungeonFocus,
                                onEnterWorld: (w) => _onSelected(sectionOf(w)),
                                onSave: () => _onSelected(SiteSection.contact),
                              ),
                            ),
                            _keyed(SiteSection.synapse, const SynapseWorld()),
                            _keyed(
                              SiteSection.centuries,
                              const CenturiesWorld(),
                            ),
                            _keyed(SiteSection.canada, const CanadaWorld()),
                            _keyed(SiteSection.alef, const AlefWorld()),
                            _keyed(SiteSection.contact, const ContactSection()),
                          ],
                        ),
                      ),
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
