import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../i18n/strings.dart';
import '../i18n/synapse_defence_strings.dart';
import '../pixel/pixel_stage.dart';
import '../pixel/realm_game.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';
import 'synapse_engine.dart';

/// The crypt is always dark, so its HUD always wears the Night colours.
const _p = AppPalette(dark: true);
const _violet = Color(0xFFA78BFA);
const _heartRed = Color(0xFFFF6B7A);

/// The scene is at least this wide, which keeps the art a whole size bigger
/// on most windows. Everything that matters on the board is inside it.
const double kSynapseRows = 216;
const double kSynapseColumns = 340;

/// Synapse OS as a tower defence: guides posted beside the traces of a
/// circuit-board crypt, keeping double-bookings off the departures desk.
class SynapseDefence extends RealmGame {
  const SynapseDefence({
    super.key,
    required super.focusNode,
    required super.paused,
    required super.onDone,
    required super.onPause,
    this.engine,
  });

  /// A game already under way, for tests.
  @visibleForTesting
  final SynapseEngine? engine;

  @override
  State<SynapseDefence> createState() => _SynapseDefenceState();
}

class _Repaint extends ChangeNotifier {
  void fire() => notifyListeners();
}

class _SynapseDefenceState extends State<SynapseDefence>
    with SingleTickerProviderStateMixin {
  late final SynapseEngine _game = widget.engine ?? SynapseEngine();
  late final SynapseScene _scene = SynapseScene(_game);
  final _repaint = _Repaint();
  late final Ticker _ticker = createTicker(_tick)..start();
  Duration _last = Duration.zero;

  bool _reported = false;

  /// The pad the keyboard or the mouse has picked, and whether its menu is
  /// open.
  int? _pad;
  bool _open = false;

  /// The guide whose reach is shown while choosing.
  GuideKind _offer = GuideKind.lea;

  final Set<FoeKind> _met = {};
  bool _splitTold = false;
  String? _news;
  double _newsFor = 0;

  /// What the HUD last showed. It is only built again when this changes.
  Object? _shown;

  @override
  void initState() {
    super.initState();
    for (final name in ['synapse', 'dungeon']) {
      PixelAtlas.get(name, onReady: _arrived);
    }
    // Starts it.
    _ticker;
  }

  void _arrived() {
    if (!mounted) return;
    setState(() {});
    _repaint.fire();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scene.still = reduceMotion(context);
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scene.dispose();
    _repaint.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (widget.paused) return;
    // Coming back to a hidden tab is one long frame, not a slow machine.
    StageShaders.pace(math.min(dt, 0.1));
    _game.tick(dt);
    if (_newsFor > 0) _newsFor -= dt;
    for (final e in _game.fx) {
      _scene.show(e);
      if (e.kind == FxKind.split && !_splitTold) {
        _splitTold = true;
        _tell(stringsOf(context).defBossSplits);
      }
      if (e.kind == FxKind.waveStart && e.value == 3) {
        _tell(stringsOf(context).defSecondGate);
      }
      if (e.kind == FxKind.lost || e.kind == FxKind.won) _open = false;
    }
    _game.fx.clear();
    for (final f in _game.foes) {
      if (_met.add(f.kind)) _tell(stringsOf(context).defNews(f.kind));
    }
    _scene
      ..pad = _open ? _pad : null
      ..cursor = _pad
      ..offer = _offer
      ..tick(dt.clamp(0, 0.1), _game.speed);
    _repaint.fire();
    _refresh();
    if (_game.done && !_reported) {
      _reported = true;
      widget.onDone(
        RealmStats(
          elapsed: _game.elapsed,
          score: _game.stopped,
          hits: _game.heartsLost,
        ),
      );
    }
  }

  void _tell(String? text) {
    if (text == null) return;
    _news = text;
    _newsFor = 6;
  }

  void _refresh() {
    final boss = _game.boss;
    final now = (
      _game.phase,
      _game.wave,
      _game.coins,
      _game.hearts,
      _game.left,
      _game.earlyBonus,
      _game.speed,
      boss == null ? -1 : (boss.hp / boss.maxHp * 40).ceil(),
      _newsFor > 0 ? _news : null,
      _game.phase == Phase.ready && _game.phaseTime < 2.2,
      (_open, _pad, _offer, _game.hasGuides),
    );
    if (now == _shown) return;
    setState(() => _shown = now);
  }

  // What the player does --------------------------------------------------------

  void _pick(int? pad) {
    if (_game.phase == Phase.won || _game.phase == Phase.lost) return;
    _pad = pad ?? _pad;
    _open = pad != null;
    _offer = GuideKind.lea;
    _refresh();
  }

  void _post(GuideKind kind) {
    final pad = _pad;
    if (pad == null) {
      _pick(0);
      return;
    }
    if (_game.post(pad, kind)) {
      _open = false;
    } else {
      _scene.refuse();
    }
    _refresh();
  }

  void _upgrade() {
    final pad = _pad;
    if (pad == null || !_game.upgrade(pad)) _scene.refuse();
    _refresh();
  }

  void _sell() {
    final pad = _pad;
    if (pad != null && _game.sell(pad)) _open = false;
    _refresh();
  }

  void _start() {
    if (_game.startWave()) _open = false;
    _refresh();
  }

  void _faster() {
    _game.speed = _game.speed == 1 ? 2 : 1;
    _refresh();
  }

  void _move(int dx, int dy) {
    _scene.keys = true;
    _pick(_pad == null ? 0 : Board.step(_pad!, dx, dy));
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    // The menu over the game has the keyboard.
    if (widget.paused) return KeyEventResult.ignored;
    final k = event.logicalKey;
    final onButton = !widget.focusNode.hasPrimaryFocus;
    final enter =
        k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.numpadEnter;
    // A button reached with Tab keeps its own keys.
    if (onButton && (enter || k == LogicalKeyboardKey.space)) {
      return KeyEventResult.ignored;
    }
    final VoidCallback? act = switch (k) {
      LogicalKeyboardKey.escape => widget.onPause,
      LogicalKeyboardKey.arrowLeft ||
      LogicalKeyboardKey.keyA => () => _move(-1, 0),
      LogicalKeyboardKey.arrowRight ||
      LogicalKeyboardKey.keyD => () => _move(1, 0),
      LogicalKeyboardKey.arrowUp ||
      LogicalKeyboardKey.keyW => () => _move(0, -1),
      LogicalKeyboardKey.arrowDown ||
      LogicalKeyboardKey.keyS => () => _move(0, 1),
      LogicalKeyboardKey.digit1 ||
      LogicalKeyboardKey.numpad1 => () => _post(GuideKind.lea),
      LogicalKeyboardKey.digit2 ||
      LogicalKeyboardKey.numpad2 => () => _post(GuideKind.marc),
      LogicalKeyboardKey.digit3 ||
      LogicalKeyboardKey.numpad3 => () => _post(GuideKind.amira),
      LogicalKeyboardKey.keyU => _upgrade,
      LogicalKeyboardKey.keyX => _sell,
      LogicalKeyboardKey.keyF => _faster,
      LogicalKeyboardKey.space => _start,
      _ when enter => () => _pick(_open ? null : _pad ?? 0),
      _ => null,
    };
    if (act == null) return KeyEventResult.ignored;
    // Held keys are swallowed, but only the press itself does anything.
    if (event is KeyDownEvent) act();
    return KeyEventResult.handled;
  }

  /// The pad under a point of the stage. A guide's whole body counts.
  int? _padAt(Offset at) {
    int? best;
    var near = double.infinity;
    for (var i = 0; i < Board.pads.length; i++) {
      final d = at - Board.pads[i];
      final tall = _game.guides[i] == null ? 14 : 34;
      if (d.dx.abs() > 19 || d.dy > 13 || d.dy < -tall) continue;
      if (d.distance < near) {
        near = d.distance;
        best = i;
      }
    }
    return best;
  }

  // The screen --------------------------------------------------------------------

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: widget.focusNode,
    onKeyEvent: _key,
    child: LayoutBuilder(
      builder: (context, box) {
        final view = box.biggest;
        final fit = PixelStage.fitOf(
          context,
          view,
          rows: kSynapseRows,
          columns: kSynapseColumns,
        );
        final origin = SynapseScene.originOf(fit.width, fit.height);
        Offset toBoard(Offset local) => fit.toStage(local) - origin;
        final screen = Stack(
          children: [
            Positioned.fill(
              child: MouseRegion(
                onHover: (e) {
                  final pad = _padAt(toBoard(e.localPosition));
                  if ((pad == null) != (_scene.hover == null)) setState(() {});
                  _scene
                    ..hover = pad
                    ..keys = false;
                },
                onExit: (_) => _scene.hover = null,
                cursor: _scene.hover == null
                    ? SystemMouseCursors.basic
                    : SystemMouseCursors.click,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) {
                    widget.focusNode.requestFocus();
                    final pad = _padAt(toBoard(d.localPosition));
                    _pick(_open && pad == _pad ? null : pad);
                  },
                  child: PixelStage(
                    rows: kSynapseRows,
                    columns: kSynapseColumns,
                    repaint: _repaint,
                    paint: _scene.paint,
                  ),
                ),
              ),
            ),
            ..._hud(context, view, fit, origin),
          ],
        );
        return IgnorePointer(
          ignoring: widget.paused,
          child: ExcludeFocus(excluding: widget.paused, child: screen),
        );
      },
    ),
  );

  List<Widget> _hud(
    BuildContext context,
    Size view,
    StageFit fit,
    Offset origin,
  ) {
    final s = stringsOf(context);
    final boss = _game.boss;
    final hint = !_game.hasGuides && _game.wave == 0;
    return [
      Positioned(
        left: 12,
        top: 12,
        // The pause button has the corner.
        right: 116,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Status(game: _game),
            const SizedBox(width: 12),
            Expanded(
              child: boss == null
                  ? const SizedBox()
                  : Center(
                      child: _BossBar(
                        name: s.bossName(World.synapse),
                        health: boss.hp / boss.maxHp,
                      ),
                    ),
            ),
          ],
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        top: view.height * 0.2,
        child: IgnorePointer(child: Center(child: _banner(s))),
      ),
      Positioned(
        left: 12,
        bottom: 12,
        right: 12,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: IgnorePointer(
                child: Align(
                  alignment: Alignment.bottomLeft,
                  child: hint
                      ? _Hint(s)
                      : _newsFor > 0 && _news != null
                      ? _Glass(
                          edge: _p.coin,
                          child: Text(
                            _news!,
                            style: bodyStyle(size: 14, color: _p.ink),
                          ),
                        )
                      : const SizedBox(),
                ),
              ),
            ),
            const SizedBox(width: 12),
            _controls(s),
          ],
        ),
      ),
      if (_open && _pad != null) _menu(context, view, fit, origin),
    ];
  }

  Widget _controls(Strings s) {
    final ready = _game.phase == Phase.ready;
    final bonus = _game.earlyBonus;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Tooltip(
          message: '${s.defSpeed} (F)',
          child: GameButton(
            key: const ValueKey('defence-speed'),
            compact: true,
            color: _game.speed == 1 ? const Color(0xFF4A3F6B) : _violet,
            label: _game.speed == 1 ? '1×' : '2×',
            semanticLabel: '${s.defSpeed} ${_game.speed.round()}×',
            icon: Icons.fast_forward,
            onPressed: _faster,
          ),
        ),
        const SizedBox(width: 10),
        if (ready)
          GameButton(
            key: const ValueKey('defence-start'),
            compact: true,
            label: !_game.hasGuides
                ? s.defPostFirst
                : bonus > 0
                ? s.defStartBonus(bonus)
                : s.defStart,
            icon: Icons.play_arrow,
            onPressed: _game.canStart ? _start : null,
          )
        else if (_game.phase == Phase.wave)
          _Glass(
            edge: _violet,
            child: Text(
              s.defLeft(_game.left),
              style: hudStyle(size: 13, color: _p.ink),
            ),
          ),
      ],
    );
  }

  Widget _banner(Strings s) => switch (_game.phase) {
    Phase.won => _Banner(s.defWon, body: s.defWonBody, color: _p.coin),
    Phase.lost => _Banner(s.defLost, body: s.defLostBody, color: _heartRed),
    Phase.ready
        when _game.wave > 0 && _game.tries == 0 && _game.phaseTime < 2.2 =>
      _Banner(s.defWaveClear, color: _p.mint),
    _ => const SizedBox(),
  };

  Widget _menu(BuildContext context, Size view, StageFit fit, Offset origin) {
    final pad = _pad!;
    final guide = _game.guides[pad];
    final at = (Board.pads[pad] + origin) * fit.pixel;
    // Above the board's middle the menu hangs under the pad, and below it
    // the menu stands over the guide's head.
    final below = Board.pads[pad].dy < Board.height / 2;
    return CustomSingleChildLayout(
      delegate: _ByPad(
        at:
            at +
            Offset(0, (below ? 14 : (guide == null ? -16 : -44)) * fit.pixel),
        below: below,
      ),
      child: guide == null
          ? _PostMenu(
              game: _game,
              offer: _offer,
              onOffer: (k) {
                _offer = k;
                _refresh();
              },
              onPost: _post,
            )
          : _GuideMenu(
              game: _game,
              guide: guide,
              onUpgrade: _upgrade,
              onSell: _sell,
            ),
    );
  }
}

/// Puts a menu by its pad and keeps it inside the window.
class _ByPad extends SingleChildLayoutDelegate {
  _ByPad({required this.at, required this.below});

  final Offset at;
  final bool below;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints box) =>
      BoxConstraints.loose(Size(box.maxWidth - 24, box.maxHeight - 24));

  @override
  Offset getPositionForChild(Size size, Size child) => Offset(
    (at.dx - child.width / 2).clamp(
      12.0,
      math.max(12, size.width - child.width - 12),
    ),
    (below ? at.dy : at.dy - child.height).clamp(
      64.0,
      math.max(64, size.height - child.height - 12),
    ),
  );

  @override
  bool shouldRelayout(_ByPad old) => old.at != at || old.below != below;
}

// The HUD's pieces -----------------------------------------------------------------

/// A compact dark plate, its trim quiet enough to read over.
class _Glass extends StatelessWidget {
  const _Glass({
    required this.child,
    this.edge = _violet,
    this.padding = const EdgeInsets.symmetric(horizontal: 15, vertical: 11),
  });

  final Widget child;
  final Color edge;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => PixelPanel(
    trim: Color.lerp(edge, const Color(0xFF241A30), 0.4)!,
    padding: padding,
    child: child,
  );
}

/// A picture from an atlas in the HUD, at a whole size, unlit.
class _Icon extends StatelessWidget {
  const _Icon(this.atlas, this.name, {this.scale = 2, this.crop});

  final String atlas;
  final String name;
  final double scale;

  /// Part of the picture, in its own pixels.
  final Rect? crop;

  @override
  Widget build(BuildContext context) {
    final a = PixelAtlas.get(atlas);
    final sprite = a?[name];
    if (sprite == null) return SizedBox.square(dimension: 10 * scale);
    final src = crop?.shift(sprite.src.topLeft) ?? sprite.src;
    return CustomPaint(
      size: src.size * scale,
      painter: _IconPainter(a!.image, src),
    );
  }
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.image, this.src);

  final ui.Image image;
  final Rect src;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawImageRect(
    image,
    src,
    Offset.zero & size,
    Paint()..filterQuality = FilterQuality.none,
  );

  @override
  bool shouldRepaint(_IconPainter old) => old.image != image || old.src != src;
}

/// Hearts, coins and which wave it is.
class _Status extends StatelessWidget {
  const _Status({required this.game});

  final SynapseEngine game;

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    return _Glass(
      padding: const EdgeInsets.fromLTRB(12, 7, 14, 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: s.defHearts(game.hearts),
            child: Row(
              children: [
                for (var i = 0; i < kHearts; i++)
                  _Icon(
                    'dungeon',
                    i < game.hearts ? 'heart' : 'heart_empty',
                    crop: const Rect.fromLTWH(1, 0, 10, 11),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          const _Icon('dungeon', 'coin'),
          const SizedBox(width: 5),
          Text(
            '${game.coins}',
            style: hudStyle(size: 15, color: _p.coin, letterSpacing: 0.6),
          ),
          const SizedBox(width: 16),
          Text(
            s.defWave(game.wave + 1, kWaves.length),
            style: hudStyle(size: 12.5, color: _violet),
          ),
        ],
      ),
    );
  }
}

class _BossBar extends StatelessWidget {
  const _BossBar({required this.name, required this.health});

  final String name;
  final double health;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 360),
    child: _Glass(
      edge: _p.pink,
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 9),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: hudStyle(size: 12.5, color: _p.ink),
          ),
          const SizedBox(height: 4),
          SegmentMeter(value: health, color: _p.pink, segments: 20, height: 11),
        ],
      ),
    ),
  );
}

class _Banner extends StatelessWidget {
  const _Banner(this.title, {this.body, required this.color});

  final String title;
  final String? body;
  final Color color;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 460),
    child: _Glass(
      edge: color,
      padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: displayStyle(size: 25, color: color, letterSpacing: 2),
          ),
          if (body != null) ...[
            const SizedBox(height: 5),
            Text(
              body!,
              textAlign: TextAlign.center,
              style: bodyStyle(size: 14.5, color: _p.ink, height: 1.4),
            ),
          ],
        ],
      ),
    ),
  );
}

/// What to do, until the first guide is posted.
class _Hint extends StatelessWidget {
  const _Hint(this.s);

  final Strings s;

  @override
  Widget build(BuildContext context) {
    TextSpan line(String head, String body) => TextSpan(
      children: [
        TextSpan(
          text: '$head  ',
          style: bodyStyle(size: 13, color: _violet, weight: FontWeight.w600),
        ),
        TextSpan(text: body),
      ],
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: _Glass(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              s.defGoal,
              style: bodyStyle(size: 14.5, color: _p.ink, height: 1.3),
            ),
            const SizedBox(height: 5),
            Text.rich(
              line(s.defHintMouse, s.defHintMouseBody),
              style: bodyStyle(size: 13, color: _p.dim, height: 1.35),
            ),
            Text.rich(
              line(s.defHintKeys, s.defHintKeysBody),
              style: bodyStyle(size: 13, color: _p.dim, height: 1.35),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small key cap.
class _Cap extends StatelessWidget {
  const _Cap(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: const PixelBox(
      fill: Color(0xFF3A3263),
      trim: Color(0xFF7A72B8),
      block: 1,
      lift: 1,
    ),
    child: Text(
      label,
      style: bodyStyle(size: 11.5, color: _p.ink, weight: FontWeight.w600),
    ),
  );
}

class _Price extends StatelessWidget {
  const _Price(this.coins, {this.enough = true, this.back = false});

  final int coins;
  final bool enough;
  final bool back;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const _Icon('dungeon', 'coin', scale: 1),
      const SizedBox(width: 4),
      Text(
        back ? '+$coins' : '$coins',
        style: hudStyle(
          size: 13,
          color: enough ? _p.coin : _p.danger,
          letterSpacing: 0.4,
        ),
      ),
    ],
  );
}

/// A choice in a pad's menu: a plate that lights up under the pointer.
class _Choice extends StatefulWidget {
  const _Choice({
    super.key,
    required this.label,
    required this.child,
    required this.onTap,
    this.lit = false,
    this.enabled = true,
    this.onHover,
  });

  final String label;
  final Widget child;
  final VoidCallback onTap;
  final bool lit;
  final bool enabled;
  final VoidCallback? onHover;

  @override
  State<_Choice> createState() => _ChoiceState();
}

class _ChoiceState extends State<_Choice> {
  bool _over = false;

  void _light(bool on) {
    if (on) widget.onHover?.call();
    if (on != _over) setState(() => _over = on);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: widget.enabled,
    label: widget.label,
    excludeSemantics: true,
    onTap: widget.enabled ? widget.onTap : null,
    child: FocusableActionDetector(
      mouseCursor: widget.enabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.forbidden,
      onShowHoverHighlight: _light,
      onShowFocusHighlight: _light,
      actions: {
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) {
            widget.onTap();
            return null;
          },
        ),
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
          decoration: PixelBox(
            fill: _over || widget.lit
                ? const Color(0xFF3A3263)
                : const Color(0xFF1B1430),
            trim: _over || widget.lit ? _violet : const Color(0xFF3A3263),
            lift: 0,
          ),
          child: Opacity(
            opacity: widget.enabled ? 1 : 0.5,
            child: widget.child,
          ),
        ),
      ),
    ),
  );
}

/// The three guides, to post one on an empty pad.
class _PostMenu extends StatelessWidget {
  const _PostMenu({
    required this.game,
    required this.offer,
    required this.onOffer,
    required this.onPost,
  });

  final SynapseEngine game;
  final GuideKind offer;
  final ValueChanged<GuideKind> onOffer;
  final ValueChanged<GuideKind> onPost;

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    return _Glass(
      padding: const EdgeInsets.all(8),
      child: IntrinsicHeight(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final k in GuideKind.values) ...[
              if (k.index > 0) const SizedBox(width: 6),
              _Choice(
                key: ValueKey('defence-post-${k.name}'),
                label:
                    '${s.defGuide(k)}, ${s.defGuideDoes(k)}, '
                    '${kGuides[k]!.first.cost}',
                enabled: game.coins >= kGuides[k]!.first.cost,
                lit: k == offer,
                onHover: () => onOffer(k),
                onTap: () => onPost(k),
                child: SizedBox(
                  width: 116,
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _Cap('${k.index + 1}'),
                          _Price(
                            kGuides[k]!.first.cost,
                            enough: game.coins >= kGuides[k]!.first.cost,
                          ),
                        ],
                      ),
                      _Icon(
                        'synapse',
                        '${k.name}_0_idle',
                        crop: const Rect.fromLTWH(8, 14, 28, 29),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        s.defGuide(k),
                        style: hudStyle(size: 13, color: _p.ink),
                      ),
                      Text(
                        s.defGuideDoes(k),
                        textAlign: TextAlign.center,
                        style: bodyStyle(size: 12, color: _p.dim),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Training or releasing a guide who is already posted.
class _GuideMenu extends StatelessWidget {
  const _GuideMenu({
    required this.game,
    required this.guide,
    required this.onUpgrade,
    required this.onSell,
  });

  final SynapseEngine game;
  final Guide guide;
  final VoidCallback onUpgrade;
  final VoidCallback onSell;

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    final next = guide.next;
    Widget act(String cap, String label, Widget price) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Cap(cap),
        const SizedBox(width: 7),
        Text(
          label,
          style: bodyStyle(size: 13.5, color: _p.ink, weight: FontWeight.w500),
        ),
        const SizedBox(width: 9),
        price,
      ],
    );
    return _Glass(
      padding: const EdgeInsets.all(9),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${s.defGuide(guide.kind)} · ${s.defLevel(guide.level + 1)}',
            style: hudStyle(size: 13, color: _violet),
          ),
          const SizedBox(height: 7),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (next != null)
                _Choice(
                  key: const ValueKey('defence-upgrade'),
                  label: '${s.defUpgrade}, ${next.cost}',
                  enabled: game.coins >= next.cost,
                  onTap: onUpgrade,
                  child: act(
                    'U',
                    s.defUpgrade,
                    _Price(next.cost, enough: game.coins >= next.cost),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    s.defTopLevel,
                    style: bodyStyle(size: 13, color: _p.mint),
                  ),
                ),
              const SizedBox(width: 6),
              _Choice(
                key: const ValueKey('defence-sell'),
                label: '${s.defSell}, ${guide.refund}',
                onTap: onSell,
                child: act('X', s.defSell, _Price(guide.refund, back: true)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// The scene ------------------------------------------------------------------------

class _Spark {
  double x = 0, y = 0, vx = 0, vy = 0, life = 0, fall = 0;
  int tint = 0;
}

class _Pop {
  _Pop(this.text, this.at);

  final String text;
  final Offset at;
  double age = 0;
}

class _Wave {
  _Wave(this.at, this.reach, this.color, {this.time = 0.45});

  final Offset at;
  final double reach;
  final Color color;
  final double time;
  double age = 0;
}

/// Something that stands on the floor, drawn from the back of the room to
/// the front.
class _Stand {
  _Stand(this.y, this.draw);

  final double y;
  final void Function() draw;
}

/// Draws the crypt from a [SynapseEngine], with the sparks and shakes that
/// the rules know nothing about.
class SynapseScene {
  SynapseScene(this.game);

  final SynapseEngine game;

  /// Reduced motion: no shake, no flash, no weather, nothing looping.
  bool still = false;

  /// The pad whose menu is open, the one the keyboard is on, and the one
  /// under the pointer.
  int? pad;
  int? cursor;
  int? hover;

  /// Whether the player is on the keyboard, which shows its cursor.
  bool keys = false;
  GuideKind offer = GuideKind.lea;

  double _time = 0;
  double _shake = 0;
  double _hurt = 0;
  double _joy = 0;
  double _refused = 0;

  /// The still part of the scene, the stage it was drawn for, and how far it
  /// runs past the edges, so a shake shows no gap.
  ui.Image? _still;
  (int, int)? _stillFor;
  static const _margin = 8;

  final _random = math.Random(3);
  final List<_Spark> _sparks = [];
  final List<_Pop> _pops = [];
  final List<_Wave> _waves = [];
  final List<_Stand> _stands = [];

  static const _tints = [
    Color(0xFFFCC34A),
    Color(0xFFFAF0CD),
    Color(0xFF57D6FF),
    Color(0xFFA784EA),
    Color(0xFFF187A5),
    Color(0xFFFFF6BD),
  ];

  /// Where the board's corner is on a stage of this size.
  static Offset originOf(int width, int height) => Offset(
    ((width - 1 - Board.width) / 2).floorToDouble(),
    ((height - 1 - Board.height) / 2).floorToDouble(),
  );

  // What happens -------------------------------------------------------------------

  void _burst(
    Offset at,
    int count,
    int tint, {
    double speed = 50,
    double life = 0.45,
    double fall = 90,
  }) {
    for (var i = 0; i < (still ? count ~/ 3 : count); i++) {
      if (_sparks.length >= 220) return;
      final a = _random.nextDouble() * math.pi * 2;
      final v = speed * (0.35 + _random.nextDouble() * 0.65);
      _sparks.add(
        _Spark()
          ..x = at.dx
          ..y = at.dy
          ..vx = math.cos(a) * v
          ..vy = math.sin(a) * v * 0.8 - speed * 0.35
          ..life = life * (0.6 + _random.nextDouble() * 0.6)
          ..fall = fall
          ..tint = tint,
      );
    }
  }

  void refuse() => _refused = 0.35;

  void show(Fx e) {
    final head = e.at - const Offset(0, 10);
    switch (e.kind) {
      case FxKind.hit:
        _burst(head, 3, 1, speed: 38, life: 0.3);
      case FxKind.ring:
        _waves.add(_Wave(e.at, e.value, const Color(0xFFFCC34A)));
      case FxKind.stopped:
        _burst(head, e.foe == FoeKind.overbook ? 22 : 10, 1);
        _burst(head, 5, e.foe == FoeKind.late ? 2 : 3, speed: 65);
        if (e.value > 0) {
          _pops.add(_Pop('+${e.value.round()}', head));
        }
        if (e.foe == FoeKind.overbook) _shake = 2;
        if (e.foe == FoeKind.boss) _shake = 5;
      case FxKind.heart:
        _burst(Board.desk - const Offset(18, 18), 14, 4, speed: 70);
        _hurt = 0.7;
        _shake = 3;
      case FxKind.posted || FxKind.trained:
        _burst(head, 14, e.kind == FxKind.trained ? 0 : 3, fall: -20);
        _waves.add(_Wave(e.at, 26, const Color(0xFF7DFFCF), time: 0.35));
      case FxKind.sold:
        _burst(head, 8, 3);
        _pops.add(_Pop('+${e.value.round()}', head));
      case FxKind.coins || FxKind.waveClear:
        _pops.add(_Pop('+${e.value.round()}', e.at - const Offset(0, 56)));
        _burst(e.at - const Offset(0, 40), 12, 0, fall: 60);
      case FxKind.split || FxKind.joined:
        _burst(head, 26, 4, speed: 85);
        _waves.add(_Wave(e.at, 44, const Color(0xFFF187A5)));
        _shake = 3;
      case FxKind.lost:
        _burst(Board.desk - const Offset(0, 30), 40, 4, speed: 100);
        _hurt = 1;
        _shake = 6;
      case FxKind.waveStart:
        break;
      case FxKind.won:
        _joy = 0.001;
        _shake = 4;
        for (var i = 0; i < 3; i++) {
          _waves.add(
            _Wave(
              Board.desk - const Offset(0, 20),
              120.0 + i * 70,
              _tints[i * 2],
              time: 0.9 + i * 0.35,
            ),
          );
        }
    }
  }

  void tick(double dt, double speed) {
    if (!still) _time += dt;
    _shake = math.max(0, _shake - dt * 12);
    _hurt = math.max(0, _hurt - dt * 1.3);
    _refused = math.max(0, _refused - dt);
    if (_joy > 0) {
      _joy += dt;
      // Confetti from the desk and from every guide in turn.
      if (_random.nextDouble() < dt * 14) {
        final g = game.guides[_random.nextInt(game.guides.length)];
        _burst(
          (g?.at ?? Board.desk) - const Offset(0, 26),
          9,
          _random.nextInt(_tints.length),
          speed: 75,
          life: 0.9,
          fall: 70,
        );
      }
    }
    final d = dt * speed;
    for (final s in _sparks) {
      s
        ..x += s.vx * d
        ..y += s.vy * d
        ..vy += s.fall * d
        ..vx *= 1 - 1.6 * d
        ..life -= d;
    }
    _sparks.removeWhere((s) => s.life <= 0);
    for (final p in _pops) {
      p.age += dt;
    }
    _pops.removeWhere((p) => p.age > 0.9);
    for (final w in _waves) {
      w.age += d;
    }
    _waves.removeWhere((w) => w.age > w.time);
  }

  // The picture ---------------------------------------------------------------------

  /// Racks along the walls and in the corners: x, y, which one.
  static const _racks = [
    (-66.0, 45.0, 1),
    (-36.0, 46.0, 0),
    (-8.0, 45.0, 2),
    (66.0, 43.0, 0),
    (92.0, 43.0, 1),
    (118.0, 41.0, 2),
    (212.0, 43.0, 1),
    (238.0, 43.0, 0),
    (312.0, 43.0, 0),
    (338.0, 43.0, 1),
    (364.0, 45.0, 2),
    (402.0, 45.0, 0),
    (430.0, 46.0, 1),
    (22.0, 118.0, 2),
    (14.0, 196.0, 0),
    (372.0, 198.0, 1),
    (-30.0, 130.0, 1),
    (414.0, 128.0, 2),
  ];
  static const _torches = [142.0, 187.0];
  static const _banners = [264.0, 288.0];

  PixelMood paint(PixelCanvas c) {
    final art = PixelAtlas.get('synapse');
    final hall = PixelAtlas.get('dungeon');
    final o = originOf(c.width, c.height);
    final jolt = still || _shake <= 0
        ? Offset.zero
        : Offset(
            math.sin(_time * 71) * _shake * 0.6,
            math.cos(_time * 57) * _shake * 0.5,
          );
    final ox = o.dx + jolt.dx.roundToDouble();
    final oy = o.dy + jolt.dy.roundToDouble();
    if (art == null || hall == null) {
      c.rect(
        0,
        0,
        c.width.toDouble(),
        c.height.toDouble(),
        const Color(0xFF140C1C),
      );
      return const PixelMood();
    }
    c
      ..save()
      ..translate(ox, oy);
    c.blit(
      _ground(art, hall, c.width, c.height),
      Rect.fromLTWH(0, 0, c.width + _margin * 2.0, c.height + _margin * 2.0),
      -o - Offset(_margin.toDouble(), _margin.toDouble()),
    );
    _signals(c);
    _marks(c);
    _standing(c, art, hall);
    _air(c, art);
    c.restore();
    _lamps(c, ox, oy);
    final dark = game.phase == Phase.lost;
    final glad = _joy > 0;
    return PixelMood(
      ambient: dark ? const Color(0xFF5A4488) : const Color(0xFF9D8DC0),
      ambientPower: glad ? 1.25 : 1.05,
      grade: Grade.synapse,
      fog: const Color(0xFF4A3C86),
      fogDensity: still ? 0 : 0.16,
      weather: still ? Weather.none : Weather.data,
      weatherAmount: 0.7,
      bloom: 1.15,
      depthOfField: 0.35,
      focusHeight: 0.44,
      fringe: 0.4,
      vignette: 0.42,
      hurt: still ? 0 : _hurt,
      flash: still || !glad ? 0 : math.max(0, 0.35 - _joy * 0.9),
      flashColor: const Color(0xFFFFE9B0),
      time: _time,
    );
  }

  /// Everything that never moves, drawn once for each size of stage: the
  /// floor, the wall and what stands against it.
  ui.Image _ground(PixelAtlas art, PixelAtlas hall, int width, int height) {
    if (_still != null && _stillFor == (width, height)) return _still!;
    _still?.dispose();
    final w = width + _margin * 2;
    final h = height + _margin * 2;
    final o =
        originOf(width, height) +
        Offset(_margin.toDouble(), _margin.toDouble());
    final left = -o.dx;
    final top = -o.dy;
    final c = PixelCanvas(w, h)..translate(o.dx, o.dy);
    for (var y = (top / 128).floor() * 128.0; y < top + h; y += 128) {
      for (var x = (left / 128).floor() * 128.0; x < left + w; x += 128) {
        c.sprite(art, 'floor', x, y);
      }
    }
    c.sprite(art, 'board', 0, 0);
    for (var x = (left / 64).floor() * 64.0; x < left + w; x += 64) {
      for (var y = -62.0; y > top - 64; y -= 64) {
        c.sprite(art, 'rock', x, y);
      }
      c.sprite(art, 'wall', x, 2);
    }
    // The wall's own shade on the floor.
    c.color.drawRect(
      Rect.fromLTWH(left, 32, w.toDouble(), 5),
      Paint()..color = const Color(0x66100818),
    );
    c
      ..sprite(art, 'chip', 120, 192)
      ..sprite(art, 'chip', 246, 190)
      ..sprite(art, 'chip', -40, 180)
      ..sprite(art, 'chip', 420, 178);
    for (final x in _banners) {
      c.sprite(hall, 'banner_synapse', x, 6);
    }
    for (final (x, y, n) in _racks) {
      c
        ..shadow(x, y - 1, 30, 0.45)
        ..sprite(art, 'rack_$n', x, y);
    }
    c
      ..sprite(art, 'coil', 30, 190)
      ..sprite(art, 'coil', 350, 184);
    final pic = c.finish();
    _still = pic.toImageSync(w, h * 2);
    _stillFor = (width, height);
    pic.dispose();
    return _still!;
  }

  void dispose() {
    _still?.dispose();
    _still = null;
  }

  /// Light running along the copper toward the desk.
  void _signals(PixelCanvas c) {
    final tail = <Offset>[];
    final head = <Offset>[];
    final rush = game.phase == Phase.wave ? 1.0 : 0.6;
    for (var t = 0; t < (game.secondGate ? 2 : 1); t++) {
      final trace = Board.traces[t];
      final own = t == 0 ? trace.length : 118.0;
      for (var d = (_time * 62 * rush + t * 20) % 58; d < own; d += 58) {
        for (var i = 0; i < 9; i++) {
          if (d - i > 0) tail.add(trace.at(d - i));
        }
        head.add(trace.at(d));
      }
    }
    c
      ..dots(tail, const Color(0xFF57D6FF), glow: 0.8)
      ..dots(head, const Color(0xFFC8FFF0), glow: 1, size: 2);
  }

  void _marks(PixelCanvas c) {
    final planning = game.phase == Phase.ready;
    // Free pads breathe while there is money to post someone.
    if (game.coins >= 50 && (planning || pad != null)) {
      // Brightest while it is the only thing to do.
      final strong = game.hasGuides && pad == null ? 0.5 : 1.0;
      final a = strong * (still ? 0.6 : 0.5 + 0.35 * math.sin(_time * 3.2));
      for (var i = 0; i < Board.pads.length; i++) {
        if (game.guides[i] != null) continue;
        final p = Board.pads[i];
        c.ring(p.dx, p.dy, 18, 12, Color.fromRGBO(125, 255, 207, a), glow: a);
      }
    }
    for (final (i, open) in [(pad, true), (hover, false)]) {
      if (i == null || (!open && i == pad)) continue;
      final g = game.guides[i];
      if (g == null && !open) {
        _bracket(c, Board.pads[i], const Color(0xFFFFFFFF));
        continue;
      }
      final reach = g?.stats.range ?? kGuides[offer]!.first.range;
      final p = Board.pads[i];
      final k = _refused > 0
          ? const Color(0xFFFF6B7A)
          : const Color(0xFFFFE08A);
      c
        ..ellipse(p.dx, p.dy, reach, reach, k.withValues(alpha: 0.16))
        ..ring(p.dx, p.dy, reach, reach, k, glow: 0.35);
      final next = g?.next;
      if (next != null && open) {
        c.ring(
          p.dx,
          p.dy,
          next.range,
          next.range,
          const Color(0x907DFFCF),
          dashes: 40,
        );
      }
      _bracket(c, p, k);
    }
    if (keys && cursor != null && cursor != pad) {
      _bracket(c, Board.pads[cursor!], const Color(0xFFFFFFFF));
    }
  }

  void _bracket(PixelCanvas c, Offset p, Color k) {
    c.dots(
      [
        for (final (sx, sy) in const [(-1, -1), (1, -1), (-1, 1), (1, 1)])
          for (var i = 0; i < 5; i++) ...[
            p + Offset(sx * (20.0 - i), sy * 14.0),
            p + Offset(sx * 20.0, sy * (14.0 - i)),
          ],
      ],
      k,
      glow: 0.8,
    );
  }

  int _frame(double fps, [double offset = 0]) =>
      still ? 0 : ((_time + offset) * fps).floor();

  static const _plinth = [3.0, 6.0, 9.0];

  void _standing(PixelCanvas c, PixelAtlas art, PixelAtlas hall) {
    _stands.clear();
    for (final x in _torches) {
      c.sprite(hall, 'torch', x, 27, frame: _frame(9, x));
    }
    _stands
      ..add(_Stand(48, () => c.sprite(art, 'gate', 36, 50, frame: _frame(9))))
      ..add(
        _Stand(
          42,
          () => c.sprite(
            art,
            game.secondGate ? 'gate' : 'gate_shut',
            164,
            44,
            frame: _frame(9, 0.3),
          ),
        ),
      )
      ..add(
        _Stand(Board.desk.dy, () {
          final at = Board.desk;
          c
            ..shadow(at.dx, at.dy, 58, 0.5)
            ..sprite(
              art,
              game.phase == Phase.lost ? 'desk_dark' : 'desk',
              at.dx,
              at.dy,
              frame: _frame(5),
            );
        }),
      );
    for (final g in game.guides) {
      if (g != null) _stands.add(_Stand(g.at.dy, () => _guide(c, art, g)));
    }
    for (final f in game.foes) {
      if (f.kind == FoeKind.boss) {
        for (var i = 0; i < 2; i++) {
          _stands.add(_Stand(f.spots[i].dy + i, () => _half(c, art, f, i)));
        }
      } else {
        _stands.add(_Stand(f.spots[0].dy, () => _foe(c, art, f)));
      }
    }
    _stands.sort((a, b) => a.y.compareTo(b.y));
    for (final s in _stands) {
      s.draw();
    }
  }

  void _guide(PixelCanvas c, PixelAtlas art, Guide g) {
    final at = g.at;
    final lift = _plinth[g.level];
    // They drop onto the pad, and hop when trained and when it is all over.
    final drop = still ? 0.0 : math.max(0, 0.16 - g.fresh) * 90;
    final hop = _joy > 0 && !still
        ? (math.sin(_joy * 9 + at.dx).abs() * 5)
        : 0.0;
    c
      ..shadow(at.dx, at.dy + 1, 32, 0.5)
      ..sprite(art, 'plinth_${g.level}', at.dx, at.dy + 3);
    final (String pose, int frame) = switch (g.kind) {
      GuideKind.amira =>
        g.beams.isEmpty ? ('idle', _frame(4, at.dx)) : ('act', _frame(8)),
      GuideKind.lea when g.since < 0.32 => (
        'act',
        // Wind up, throw, follow through.
        1 + (g.since / 0.11).floor(),
      ),
      GuideKind.marc when g.since < 0.6 => ('act', (g.since / 0.15).floor()),
      _ => ('idle', _frame(4, at.dx)),
    };
    c.sprite(
      art,
      '${g.kind.name}_${g.level}_$pose',
      at.dx,
      at.dy + 2 - lift - drop - hop,
      frame: frame,
      flip: g.left && pose == 'act' && g.kind != GuideKind.marc,
      flash: const Color(0xFFFFFFFF),
      flashAmount: still ? 0 : math.max(0, 0.9 - g.fresh * 3.5),
    );
    // An arrow over anyone there is money to train.
    if (game.phase == Phase.ready && game.canUpgrade(g.pad)) {
      final y =
          at.dy -
          36 -
          lift -
          (still
              ? 0
              : _frame(3).isEven
              ? 1
              : 0);
      c.dots(
        [
          for (var i = 0; i < 3; i++) ...[
            Offset(at.dx - i, y + i),
            Offset(at.dx + i, y + i),
            Offset(at.dx, y + i * 2 + 1),
            Offset(at.dx, y + i * 2 + 2),
          ],
        ],
        const Color(0xFF7DFFCF),
        glow: 1,
      );
    }
  }

  /// Fades in through the gate, and flashes when struck.
  double _seen(Foe f) => (f.age / 0.35).clamp(0.0, 1.0);

  void _foe(PixelCanvas c, PixelAtlas art, Foe f) {
    final at = f.spots[0];
    final (wide, tall, fps) = switch (f.kind) {
      FoeKind.duplicate => (18.0, 22.0, 7.0),
      FoeKind.copy => (12.0, 15.0, 9.0),
      FoeKind.late => (18.0, 24.0, 12.0),
      _ => (36.0, 36.0, 4.0),
    };
    c
      ..shadow(at.dx, at.dy + 1, wide, 0.45 * _seen(f))
      ..sprite(
        art,
        f.kind.name,
        at.dx,
        at.dy + 3,
        frame: (f.age * fps * f.slow + f.id).floor(),
        flip: f.left,
        opacity: _seen(f),
        flash: const Color(0xFFFFFFFF),
        flashAmount: !still && f.sinceHit < 0.08 ? 0.75 : 0,
      );
    if (f.slowFor > 0) _held(c, at, wide * 0.6);
    if (f.hp < f.maxHp) _bar(c, at.dx, at.dy - tall, f.hp / f.maxHp);
  }

  void _held(PixelCanvas c, Offset at, double r) => c.ring(
    at.dx,
    at.dy + 1,
    r,
    r * 0.4,
    const Color(0xFFFCC34A),
    glow: 0.7,
    dashes: 5,
    turn: _time * 2,
  );

  void _bar(PixelCanvas c, double x, double y, double k) {
    c
      ..rect(x - 7, y, 14, 3, const Color(0xFF1B1022))
      ..rect(
        x - 6,
        y + 1,
        12 * k.clamp(0.0, 1.0),
        1,
        k > 0.5
            ? const Color(0xFF7DFFCF)
            : k > 0.25
            ? const Color(0xFFFCC34A)
            : const Color(0xFFFF5F6E),
        glow: 0.6,
      );
  }

  /// One half of the boss. Together, they stand a few pixels off each other,
  /// like a page printed twice.
  void _half(PixelCanvas c, PixelAtlas art, Foe f, int half) {
    final near = 1 - f.apart;
    final wobble = still ? 0.0 : math.sin(_time * 2.4) * 1.5;
    final at =
        f.spots[half] +
        Offset(half == 0 ? 5 + wobble : -5 - wobble, half == 0 ? 1 : -3) * near;
    c
      ..shadow(at.dx, at.dy + 2, 38, 0.4 * _seen(f))
      ..sprite(
        art,
        half == 0 ? 'boss_a' : 'boss_b',
        at.dx,
        at.dy + 6,
        frame: still ? 0 : (f.age * 7).floor() + half * 3,
        flip: half == 1,
        opacity: _seen(f) * (half == 0 ? 0.92 : 0.85),
        flash: const Color(0xFFFFFFFF),
        flashAmount: !still && f.sinceHit < 0.06 ? 0.45 : 0,
      );
    if (f.slowFor > 0) _held(c, at, 20);
  }

  /// Where a guide's light comes from.
  Offset _lampOf(Guide g) =>
      g.at + Offset(g.left ? -11 : 11, -9 - _plinth[g.level]);

  void _air(PixelCanvas c, PixelAtlas art) {
    for (final g in game.guides) {
      if (g == null) continue;
      for (final b in g.beams) {
        final from = _lampOf(g);
        final to = b.foe.spots[b.half] - const Offset(0, 9);
        final wide = 3.0 + g.level;
        c
          ..line(
            from.dx,
            from.dy,
            to.dx,
            to.dy,
            const Color(0x58F3802F),
            size: wide + 2,
          )
          ..line(
            from.dx,
            from.dy,
            to.dx,
            to.dy,
            const Color(0xFFFCC34A),
            glow: 0.9,
            size: g.level == 0 ? 1 : 2,
          )
          ..ring(to.dx, to.dy, 4, 4, const Color(0xFFFFF6BD), glow: 1);
      }
    }
    for (final t in game.tickets) {
      c.sprite(
        art,
        'ticket',
        t.at.dx,
        t.at.dy,
        frame: still ? 0 : (t.age * 22).floor(),
        glow: 0.35,
      );
    }
    for (final w in _waves) {
      final k = Curves.easeOut.transform((w.age / w.time).clamp(0.0, 1.0));
      final color = w.color.withValues(alpha: 1 - k * 0.7);
      c.ring(
        w.at.dx,
        w.at.dy,
        w.reach * k,
        w.reach * k,
        color,
        glow: 1 - k * 0.5,
        size: 2,
      );
      if (w.reach > 30) {
        c.ring(
          w.at.dx,
          w.at.dy,
          w.reach * k * 0.72,
          w.reach * k * 0.72,
          color.withValues(alpha: color.a * 0.6),
          glow: 0.4,
        );
      }
    }
    for (var i = 0; i < _tints.length; i++) {
      for (final big in const [true, false]) {
        c.dots(
          [
            for (final s in _sparks)
              if (s.tint == i && (s.life > 0.25) == big) Offset(s.x, s.y),
          ],
          _tints[i],
          glow: 0.9,
          size: big ? 2 : 1,
        );
      }
    }
    for (final p in _pops) {
      final y = p.at.dy - 12 - Curves.easeOut.transform(p.age / 0.9) * 14;
      final x = p.at.dx - p.text.length * 2.0;
      for (var i = 0; i < p.text.length; i++) {
        final ch = p.text.codeUnitAt(i) - 48;
        c.sprite(
          art,
          'digits',
          x + i * 4.0,
          y,
          frame: ch < 0 ? 10 : ch,
          glow: 0.5,
        );
      }
    }
  }

  void _lamps(PixelCanvas c, double ox, double oy) {
    void lamp(
      Offset at,
      double radius,
      Color k,
      double power, [
      double height = 14,
    ]) => c.light(at.dx + ox, at.dy + oy, radius, k, power, height: height);
    final flicker = still
        ? 0.0
        : math.sin(_time * 7.3) * 0.08 + math.sin(_time * 12.9) * 0.05;
    if (game.phase != Phase.lost) {
      lamp(
        Board.desk - const Offset(0, 40),
        _joy > 0 ? 190 : 96,
        const Color(0xFFFFB05A),
        2.1 + flicker + (_joy > 0 ? 0.8 : 0),
        22,
      );
    }
    lamp(const Offset(36, 52), 62, const Color(0xFF8A6CFF), 1.4, 12);
    if (game.secondGate) {
      lamp(const Offset(164, 46), 62, const Color(0xFF8A6CFF), 1.4, 12);
    }
    for (final x in _torches) {
      lamp(Offset(x, 20), 54, const Color(0xFFFFA050), 1.5 + flicker);
    }
    for (final g in game.guides) {
      if (g == null) continue;
      switch (g.kind) {
        case GuideKind.amira:
          lamp(
            _lampOf(g),
            44 + g.level * 8,
            const Color(0xFFFFC060),
            1.5 + g.level * 0.3 + flicker,
          );
        case GuideKind.marc when g.since < 0.35:
          lamp(
            g.at,
            g.stats.range + 14,
            const Color(0xFFFFD27A),
            2.4 * (1 - g.since / 0.35),
          );
        case _:
          // Just enough to lift them off the dark floor.
          lamp(
            g.at - const Offset(8, 22),
            34 + g.level * 5,
            const Color(0xFFFFE2C0),
            1.3,
            20,
          );
      }
    }
    final boss = game.boss;
    if (boss != null) {
      for (var i = 0; i < boss.halves; i++) {
        lamp(
          boss.spots[i] - const Offset(0, 24),
          58,
          i == 0 ? const Color(0xFFB48CFF) : const Color(0xFFFF8CC0),
          1.1,
          18,
        );
      }
    }
  }
}
