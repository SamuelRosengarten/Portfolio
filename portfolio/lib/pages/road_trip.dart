import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../game/game_state.dart';
import '../i18n/strings.dart';
import '../pixel/pixel_stage.dart';
import '../realms/canada_engine.dart';
import '../realms/road_scene.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';

/// Victoria to St. John's behind the wheel: steer, take photos, mind the
/// moose, and stamp every province. The car keeps rolling once it has
/// started, so a visitor who only taps still arrives.
class RoadTrip extends StatefulWidget {
  const RoadTrip({super.key});

  static const codes = [
    'BC', 'AB', 'SK', 'MB', 'ON', 'QC', 'NB', 'NS', 'PE', 'NL', //
  ];

  /// Victoria to St. John's on the Trans-Canada Highway, roughly.
  static const totalKm = 7821;

  /// Photos waiting along the way.
  static const photos = 20;

  @override
  State<RoadTrip> createState() => _RoadTripState();
}

class _Frame extends ChangeNotifier {
  void ping() => notifyListeners();
}

class _RoadTripState extends State<RoadTrip>
    with SingleTickerProviderStateMixin {
  /// Road units from coast to coast.
  static const _length = 5200.0;
  static const _cruise = 0.036; // of the trip per second
  static const _fast = 0.062;
  static const _tap = 0.025;

  late final Ticker _ticker = createTicker(_tick);
  final _frame = _Frame();
  final _focus = FocusNode(debugLabel: 'road trip');
  Duration _last = Duration.zero;

  double _progress = 0;
  double _speed = 0;
  double _x = 0.35;
  double _lean = 0;
  double _bump = 0;
  double _time = 0;
  double _wobble = 0;
  int _shots = 0;
  int _streak = 0;
  double _flash = 0;
  bool _rolling = false;
  bool _gas = false;
  int _steer = 0;
  final Set<LogicalKeyboardKey> _held = {};
  late List<RoadThing> _things = _layOut();
  final _scene = RoadScene();

  bool get _done => _progress >= 1;
  int get _province => (_progress * 10).floor().clamp(0, 9);

  @override
  void dispose() {
    _ticker.dispose();
    _focus.dispose();
    _frame.dispose();
    super.dispose();
  }

  static List<RoadThing> _layOut() {
    final r = math.Random(11);
    const lanes = [-0.62, -0.05, 0.55];
    return [
      for (var i = 1; i < 10; i++)
        RoadThing(RoadKind.sign, _length * i / 10, 1.6, province: i),
      for (var i = 0; i < RoadTrip.photos; i++)
        RoadThing(
          RoadKind.photo,
          _length * (i + 0.7) / (RoadTrip.photos + 0.6),
          lanes[r.nextInt(3)],
        ),
      for (var i = 0; i < 17; i++)
        RoadThing(
          i.isEven ? RoadKind.moose : RoadKind.cone,
          _length * (i + 1.35) / 18.2,
          lanes[r.nextInt(3)],
        ),
    ]..sort((a, b) => a.z.compareTo(b.z));
  }

  PixelMood _paint(PixelCanvas c) => _scene.paint(
    c,
    RoadView(
      z: _progress * _length,
      length: _length,
      x: _x,
      time: _time,
      lean: _lean,
      speed: _speed / _cruise,
      bump: _bump,
      spin: _wobble,
      flash: _flash,
      done: _done,
      motion: !reduceMotion(context),
      things: _things,
    ),
  );

  void _tick(Duration elapsed) {
    var left = ((elapsed - _last).inMicroseconds / 1e6).clamp(0.0, 4.0);
    _last = elapsed;
    final before = _province;
    while (left > 0) {
      final dt = math.min(left, 1 / 60);
      left -= dt;
      _step(dt);
    }
    if (_province != before || _done) setState(() {});
    _frame.ping();
  }

  void _step(double dt) {
    _time += dt;
    final goal = _done || !_rolling ? 0.0 : (_gas ? _fast : _cruise);
    _speed += (goal - _speed) * (1 - math.exp(-dt * (goal > _speed ? 2.2 : 3)));
    _lean += (_steer - _lean) * (1 - math.exp(-dt * 9));
    final pace = _speed / _cruise;
    // The road's own bend pushes the car outward.
    _x += (_lean * 1.75 - bendAt(_progress * _length) * 0.32) * dt * pace;
    final edge = _x.abs() > 0.98;
    if (edge) _speed *= 1 - 0.9 * dt;
    _x = _x.clamp(-1.35, 1.35);
    _bump = edge ? math.sin(_time * 50) * 0.5 : _bump * (1 - 6 * dt);
    _wobble = math.max(0, _wobble - dt * 1.6);
    _flash = math.max(0, _flash - dt * 3);
    if (_rolling) _travel(_speed * dt);
    if (_done && _speed < 0.0005 && _flash <= 0 && _ticker.isActive) {
      _ticker.stop();
    }
  }

  void _travel(double by) {
    if (_done) return;
    final z0 = _progress * _length;
    _progress = math.min(1, _progress + by);
    if (_progress > 0.99999) _progress = 1;
    final z1 = _progress * _length;
    for (final t in _things) {
      if (t.gone || t.z < z0 + 2 || t.z >= z1 + 2) continue;
      if (t.kind == RoadKind.sign) continue;
      final near = (t.x - _x).abs();
      if (near > (t.kind == RoadKind.photo ? 0.42 : 0.33)) {
        if (t.kind == RoadKind.photo) _streak = 0;
        continue;
      }
      t.gone = true;
      if (t.kind == RoadKind.photo) {
        _shots++;
        _streak++;
        _flash = 1;
        HapticFeedback.selectionClick();
      } else {
        _streak = 0;
        _speed *= 0.25;
        _wobble = 1;
        HapticFeedback.mediumImpact();
      }
    }
    if (_done) {
      _gas = false;
      _held.clear();
      _steer = 0;
      GameScope.read(context).unlock(Achievement.coastToCoast);
    }
  }

  void _roll() {
    if (_done || _rolling) return;
    _rolling = true;
    _speed = math.max(_speed, _cruise * 0.8);
    _last = Duration.zero;
    if (!_ticker.isActive) _ticker.start();
    setState(() {});
  }

  /// One press of the pedal: a shove forward that also starts the car.
  void _pedal() {
    _focus.requestFocus();
    _roll();
    setState(() => _travel(_tap));
    _frame.ping();
  }

  void _reset() {
    _ticker.stop();
    setState(() {
      _progress = 0;
      _speed = 0;
      _x = 0.35;
      _lean = 0;
      _shots = 0;
      _streak = 0;
      _wobble = 0;
      _flash = 0;
      _rolling = false;
      _gas = false;
      _things = _layOut();
    });
    _frame.ping();
  }

  static final _left = {LogicalKeyboardKey.arrowLeft, LogicalKeyboardKey.keyA};
  static final _right = {
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.keyD,
  };
  static final _go = {
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.keyW,
    LogicalKeyboardKey.space,
  };

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final k = e.logicalKey;
    if (!_left.contains(k) && !_right.contains(k) && !_go.contains(k)) {
      return KeyEventResult.ignored;
    }
    // Space on a button inside the game presses the button.
    if (k == LogicalKeyboardKey.space && !node.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }
    if (e is KeyDownEvent) {
      _held.add(k);
      _roll();
    } else if (e is KeyUpEvent) {
      _held.remove(k);
    }
    _steer =
        (_held.any(_right.contains) ? 1 : 0) -
        (_held.any(_left.contains) ? 1 : 0);
    _gas = _held.any(_go.contains);
    return KeyEventResult.handled;
  }

  void _hold(int side) {
    _focus.requestFocus();
    if (side != 0) _roll();
    _steer = side;
  }

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final c = p.world(World.canada);

    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.zero,
            child: AspectRatio(
              aspectRatio: 16 / 10,
              child: LayoutBuilder(
                builder: (context, box) => Listener(
                  behavior: HitTestBehavior.opaque,
                  // Hold either half of the picture to steer that way.
                  onPointerDown: (e) =>
                      _hold(e.localPosition.dx < box.maxWidth / 2 ? -1 : 1),
                  onPointerMove: (e) {
                    if (e.down) {
                      _hold(e.localPosition.dx < box.maxWidth / 2 ? -1 : 1);
                    }
                  },
                  onPointerUp: (_) => _hold(0),
                  onPointerCancel: (_) => _hold(0),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PixelStage(paint: _paint, repaint: _frame, rows: 200),
                      Positioned(
                        left: 10,
                        top: 10,
                        right: 10,
                        child: ListenableBuilder(
                          listenable: _frame,
                          builder: (context, _) => Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    _Chip(
                                      _done
                                          ? s.acArrived
                                          : '${s.acNow}: ${s.acProvinces[_province]}',
                                      color: _done ? p.mint : null,
                                    ),
                                    _Chip(
                                      '${(_progress * RoadTrip.totalKm).round().toString().padLeft(4, '0')} KM',
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              _Chip(
                                '$_shots/${RoadTrip.photos}',
                                icon: Icons.photo_camera_rounded,
                                color: _streak >= 3 ? p.coin : null,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (!_rolling && !_done)
                        Center(
                          child: IgnorePointer(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: _Chip(s.acStart),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(s.acPassport, style: hudStyle(size: 12, color: p.coin)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var i = 0; i < RoadTrip.codes.length; i++)
                _Stamp(
                  RoadTrip.codes[i],
                  stamped:
                      _done ||
                      i < _province ||
                      (i == _province && _progress > 0),
                  color: c,
                  tilt: i.isEven ? -0.06 : 0.05,
                ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Listener(
                onPointerDown: (_) => _gas = true,
                onPointerUp: (_) => _gas = false,
                onPointerCancel: (_) => _gas = false,
                child: GameButton(
                  key: const ValueKey('gas'),
                  label: s.acGas,
                  icon: Icons.local_gas_station,
                  color: c,
                  onPressed: _done ? null : _pedal,
                ),
              ),
              if (_progress > 0)
                GameButton(
                  label: s.acAgain,
                  compact: true,
                  icon: Icons.replay,
                  color: p.faint,
                  onPressed: _reset,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text, {this.color, this.icon});

  final String text;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final fill = color ?? const Color(0xD912101A);
    final ink = color == null ? Colors.white : p.onFill(fill);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.zero,
        border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: ink),
            const SizedBox(width: 5),
          ],
          Flexible(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: hudStyle(size: 11.5, color: ink),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stamp extends StatelessWidget {
  const _Stamp(
    this.code, {
    required this.stamped,
    required this.color,
    required this.tilt,
  });

  final String code;
  final bool stamped;
  final Color color;
  final double tilt;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return AnimatedScale(
      scale: stamped ? 1 : 0.92,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutBack,
      child: Transform.rotate(
        angle: stamped ? tilt : 0,
        child: Container(
          width: 40,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: stamped ? color : p.inset,
            borderRadius: BorderRadius.zero,
            border: Border.all(color: stamped ? p.edge : p.faint, width: 2),
          ),
          child: Text(
            code,
            style: hudStyle(
              size: 11.5,
              color: stamped ? p.onFill(color) : p.dim,
            ),
          ),
        ),
      ),
    );
  }
}
