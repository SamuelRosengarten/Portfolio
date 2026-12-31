import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../i18n/strings.dart';
import '../pixel/pixel_stage.dart';
import '../pixel/realm_game.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';
import 'canada_engine.dart';
import 'road_scene.dart';

const _hud = AppPalette(dark: true);

/// Across Canada as a race: Victoria to St. John's against seven other cars,
/// with the Black-Ice Warden's plough to pass before the coast.
class CanadaRally extends RealmGame {
  const CanadaRally({
    super.key,
    required super.focusNode,
    required super.paused,
    required super.onDone,
    required super.onPause,
  });

  @override
  State<CanadaRally> createState() => CanadaRallyState();
}

class _Frame extends ChangeNotifier {
  void ping() => notifyListeners();
}

/// A line that shows for a moment in the middle of the picture.
typedef _Shout = ({String text, String? small, Color color, double until});

class CanadaRallyState extends State<CanadaRally>
    with SingleTickerProviderStateMixin {
  @visibleForTesting
  final CanadaRace race = CanadaRace();
  final _scene = RoadScene();
  final _frame = _Frame();
  late final Ticker _ticker;
  final Set<LogicalKeyboardKey> _held = {};
  Duration? _last;
  double _time = 0;
  bool _motion = true;
  bool _told = false;
  _Shout? _shout;

  static final _left = {LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.keyA};
  static final _right = {
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.keyD,
  };
  static final _gas = {LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.keyW};
  static final _brake = {LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.keyS};
  static final _all = {
    ..._left,
    ..._right,
    ..._gas,
    ..._brake,
    LogicalKeyboardKey.space,
  };

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion = !reduceMotion(context);
  }

  @override
  void didUpdateWidget(CanadaRally oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.paused && !oldWidget.paused) {
      _held.clear();
      _apply();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    final dt = _last == null
        ? 1 / 60
        : ((now - _last!).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = now;
    if (widget.paused) return;
    _time += dt;
    race.tick(dt);
    _hear();
    if (race.coast > 1.8 && !_told) {
      _told = true;
      widget.onDone(
        RealmStats(elapsed: race.elapsed, score: race.photos, hits: race.hits),
      );
    }
    _frame.ping();
  }

  void _hear() {
    if (race.news.isEmpty) return;
    final s = stringsOf(context);
    for (final n in race.news) {
      switch (n) {
        case RaceNews.go:
          _say(s.raceGo, _hud.mint, 1);
        case RaceNews.province:
          _say(
            s.acProvinces[race.province],
            Colors.white,
            2.2,
            small: '${race.km} KM',
          );
        case RaceNews.wardenAhead:
          _say(s.bossName(World.canada), _hud.cyan, 3, small: s.raceWarden);
        case RaceNews.wardenBeaten:
          _say(s.raceWardenBeaten, _hud.mint, 2.4);
        case RaceNews.finish:
          _say(
            s.raceFinish,
            _hud.coin,
            9,
            small: s.racePlace(race.place, race.field),
          );
        case RaceNews.crash:
          HapticFeedback.mediumImpact();
        case RaceNews.photo || RaceNews.boost || RaceNews.passed:
          HapticFeedback.selectionClick();
      }
    }
    race.news.clear();
  }

  void _say(String text, Color color, double seconds, {String? small}) =>
      _shout = (text: text, small: small, color: color, until: _time + seconds);

  void _apply() {
    race
      ..steer =
          (_held.any(_right.contains) ? 1 : 0) -
          (_held.any(_left.contains) ? 1 : 0)
      ..gas = _held.any(_gas.contains)
      ..brake = _held.any(_brake.contains);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.escape) {
      if (e is KeyDownEvent) widget.onPause();
      return KeyEventResult.handled;
    }
    if (!_all.contains(k)) return KeyEventResult.ignored;
    if (widget.paused) return KeyEventResult.handled;
    if (e is KeyDownEvent) {
      if (k == LogicalKeyboardKey.space) race.useBoost();
      _held.add(k);
    } else if (e is KeyUpEvent) {
      _held.remove(k);
    }
    _apply();
    return KeyEventResult.handled;
  }

  /// The mouse steers too: hold either side of the picture.
  void _point(PointerEvent e, double width) {
    widget.focusNode.requestFocus();
    if (widget.paused) return;
    race
      ..steer = e.localPosition.dx < width / 2 ? -1 : 1
      ..gas = true;
  }

  PixelMood _paint(PixelCanvas c) => _scene.paint(
    c,
    RoadView(
      z: race.z,
      length: CanadaRace.length,
      x: race.x,
      time: _time,
      lean: race.lean,
      speed: race.speed / CanadaRace.top,
      bump: race.bump,
      spin: race.spin,
      boost: math.min(1, race.boost),
      flash: race.flash,
      braking: race.brake || race.done,
      done: race.done,
      motion: _motion,
      things: race.things,
      rivals: race.rivals,
    ),
  );

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: widget.focusNode,
    autofocus: true,
    onKeyEvent: _onKey,
    child: LayoutBuilder(
      builder: (context, box) => Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) => _point(e, box.maxWidth),
        onPointerMove: (e) {
          if (e.down) _point(e, box.maxWidth);
        },
        onPointerUp: (_) => _apply(),
        onPointerCancel: (_) => _apply(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            PixelStage(paint: _paint, repaint: _frame),
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.25,
              child: ListenableBuilder(
                listenable: _frame,
                builder: (context, _) => Stack(
                  fit: StackFit.expand,
                  children: _readouts(stringsOf(context)),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  List<Widget> _readouts(Strings s) {
    final shout = _shout;
    final count = race.countdown.ceil();
    final warden = race.warden;
    return [
      Positioned(
        left: 18,
        top: 16,
        child: PixelPanel(
          padding: const EdgeInsets.fromLTRB(16, 10, 18, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                s.racePlace(race.place, race.field),
                style: displayStyle(
                  size: 26,
                  color: race.place == 1 ? _hud.coin : Colors.white,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${race.kmh} KM/H',
                style: hudStyle(size: 15, color: _hud.dim),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 3; i++)
                    Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Opacity(
                        opacity: i < race.tins ? 1 : 0.22,
                        child: const AtlasPicture('canada', 'syrup', scale: 1),
                      ),
                    ),
                  const SizedBox(width: 8),
                  const AtlasPicture('canada', 'camera', scale: 1),
                  const SizedBox(width: 4),
                  Text(
                    '${race.photos}/${race.photosTotal}',
                    style: hudStyle(size: 15, color: _hud.ink),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      Positioned(
        left: 230,
        right: 230,
        top: 16,
        child: Center(
          child: PixelPanel(
            padding: const EdgeInsets.fromLTRB(14, 9, 14, 11),
            child: SizedBox(
              width: 340,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${s.acProvinces[race.province]} · ${race.km} KM',
                      style: hudStyle(size: 15, color: _hud.ink),
                    ),
                  ),
                  const SizedBox(height: 7),
                  _RouteBar(
                    progress: race.progress,
                    warden: warden == null || warden.passed
                        ? null
                        : (warden.z / CanadaRace.length).clamp(0.0, 1.0),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      if (!race.started || race.elapsed < 7)
        Positioned(
          left: 20,
          right: 20,
          bottom: 22,
          child: Center(
            child: PixelPanel(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(
                s.raceControls,
                textAlign: TextAlign.center,
                style: bodyStyle(size: 14.5, color: _hud.ink),
              ),
            ),
          ),
        ),
      if (!race.started)
        Center(
          child: IgnorePointer(
            child: Text(
              count > 3 ? s.raceReady : '$count',
              style: _loud(count > 3 ? 44 : 96, _hud.coin),
            ),
          ),
        )
      else if (shout != null && _time < shout.until)
        Align(
          alignment: const Alignment(0, -0.34),
          child: IgnorePointer(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    shout.text,
                    textAlign: TextAlign.center,
                    style: _loud(42, shout.color),
                  ),
                  if (shout.small != null)
                    Text(
                      shout.small!,
                      textAlign: TextAlign.center,
                      style: _loud(20, Colors.white),
                    ),
                ],
              ),
            ),
          ),
        ),
    ];
  }

  static TextStyle _loud(double size, Color color) => displayStyle(
    size: size,
    color: color,
    shadows: [
      for (final o in const [
        Offset(3, 0),
        Offset(-3, 0),
        Offset(0, 3),
        Offset(0, -3),
        Offset(3, 3),
      ])
        Shadow(color: const Color(0xFF140C1C), offset: o),
    ],
  );
}

/// The way from coast to coast, with a notch at each province.
class _RouteBar extends StatelessWidget {
  const _RouteBar({required this.progress, this.warden});

  final double progress;
  final double? warden;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 12,
    width: double.infinity,
    child: CustomPaint(painter: _RoutePainter(progress, warden)),
  );
}

class _RoutePainter extends CustomPainter {
  const _RoutePainter(this.progress, this.warden);

  final double progress;
  final double? warden;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = false;
    final w = size.width;
    Rect bar(double from, double to) => Rect.fromLTRB(
      (from * w).roundToDouble(),
      4,
      (to * w).roundToDouble(),
      8,
    );
    canvas
      ..drawRect(bar(0, 1), paint..color = const Color(0xFF372A47))
      ..drawRect(bar(0, progress), paint..color = const Color(0xFFEA6C50));
    for (var i = 0; i <= 10; i++) {
      canvas.drawRect(
        Rect.fromLTWH((i / 10 * (w - 2)).roundToDouble(), 2, 2, 8),
        paint
          ..color = progress >= i / 10
              ? const Color(0xFFF9A977)
              : const Color(0xFF625770),
      );
    }
    void marker(double at, Color c) {
      final x = (at * (w - 8)).roundToDouble();
      canvas
        ..drawRect(
          Rect.fromLTWH(x, 0, 8, 12),
          paint..color = const Color(0xFF140C1C),
        )
        ..drawRect(Rect.fromLTWH(x + 2, 2, 4, 8), paint..color = c);
    }

    if (warden != null) marker(warden!, const Color(0xFF7FE0FF));
    marker(progress, const Color(0xFFFFF3AC));
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.progress != progress || old.warden != warden;
}
