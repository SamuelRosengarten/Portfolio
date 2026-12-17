import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../game/game_state.dart';
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';
import 'world_layout.dart';

/// World 3: Across Canada. The mini-game drives a pixel car from Victoria to
/// St. John's past the app's own painted biome scenes, stamping a passport
/// at each province.
class CanadaWorld extends StatelessWidget {
  const CanadaWorld({super.key});

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    return WorldLevel(
      world: World.canada,
      alt: true,
      title: s.acTitle,
      subtitle: s.acSub,
      gameTitle: s.acGameTitle,
      gameHint: s.acGameHint,
      game: const RoadTrip(),
      loot: s.acLoot,
      stack: const [
        'React 19',
        'TypeScript',
        'Vite',
        'Supabase',
        'MapLibre',
        'Three.js',
        'Vitest',
      ],
      footer: LevelNote(s.acPrivate),
    );
  }
}

class RoadTrip extends StatefulWidget {
  const RoadTrip({super.key});

  static const codes = [
    'BC',
    'AB',
    'SK',
    'MB',
    'ON',
    'QC',
    'NB',
    'NS',
    'PE',
    'NL',
  ];

  /// The painted scene for each province, from the Across Canada app.
  static const scenes = [
    'rockies',
    'rockies',
    'prairies',
    'prairies',
    'shield',
    'shield',
    'maritimes',
    'maritimes',
    'maritimes',
    'maritimes',
  ];

  /// Victoria to St. John's on the Trans-Canada Highway, roughly.
  static const totalKm = 7821;

  @override
  State<RoadTrip> createState() => _RoadTripState();
}

class _RoadTripState extends State<RoadTrip>
    with SingleTickerProviderStateMixin {
  static const _speed = 0.075; // of the trip per second of gas
  static const _tap = 0.025;

  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  double _progress = 0;
  bool _gas = false;
  final _focus = FocusNode(debugLabel: 'road trip');

  bool get _done => _progress >= 1;
  int get _province => (_progress * 10).floor().clamp(0, 9);

  @override
  void dispose() {
    _ticker.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _tick(Duration elapsed) {
    final dt = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    if (!_gas) return;
    _advance(_speed * dt);
  }

  void _advance(double by) {
    if (_done) return;
    setState(() => _progress = (_progress + by).clamp(0.0, 1.0));
    if (_done) {
      _setGas(false);
      GameScope.read(context).unlock(Achievement.coastToCoast);
    }
  }

  void _setGas(bool on) {
    if (on == _gas) return;
    _gas = on && !_done;
    if (_gas) {
      _last = Duration.zero;
      if (!_ticker.isActive) _ticker.start();
    } else if (_ticker.isActive) {
      _ticker.stop();
    }
    if (mounted) setState(() {});
  }

  void _reset() {
    _setGas(false);
    setState(() => _progress = 0);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    final k = e.logicalKey;
    if (k != LogicalKeyboardKey.arrowRight && k != LogicalKeyboardKey.space) {
      return KeyEventResult.ignored;
    }
    if (e is KeyDownEvent) _setGas(true);
    if (e is KeyUpEvent) _setGas(false);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final c = p.world(World.canada);
    final scene = _done ? 'aurora' : RoadTrip.scenes[_province];
    final km = (_progress * RoadTrip.totalKm).round();
    final motion = !reduceMotion(context);

    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: p.edge, width: 3),
            ),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: LayoutBuilder(
                builder: (context, box) => Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedSwitcher(
                      duration: motion
                          ? const Duration(milliseconds: 600)
                          : Duration.zero,
                      child: Image.asset(
                        'assets/worlds/canada_$scene.webp',
                        key: ValueKey(scene),
                        fit: BoxFit.cover,
                        width: box.maxWidth,
                        height: box.maxHeight,
                        excludeFromSemantics: true,
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: box.maxHeight * 0.22,
                      child: CustomPaint(
                        painter: _RoadPainter(offset: _progress * 6000),
                      ),
                    ),
                    Positioned(
                      left:
                          box.maxWidth * 0.12 + box.maxWidth * 0.5 * _progress,
                      bottom: box.maxHeight * 0.08,
                      width: box.maxWidth * 0.2,
                      height: box.maxWidth * 0.1,
                      child: Transform.translate(
                        offset: Offset(
                          0,
                          _gas && motion && (km ~/ 40).isEven ? -2 : 0,
                        ),
                        child: CustomPaint(
                          painter: _CarPainter(color: c, turn: _progress * 160),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 8,
                      top: 8,
                      right: 8,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Flexible(
                            child: _Chip(
                              _done
                                  ? s.acArrived
                                  : '${s.acNow}: ${s.acProvinces[_province]}',
                              color: _done ? p.mint : p.panel,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _Chip(
                            '${km.toString().padLeft(4, '0')} KM',
                            color: p.panel,
                          ),
                        ],
                      ),
                    ),
                  ],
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
                onPointerDown: (_) => _setGas(true),
                onPointerUp: (_) => _setGas(false),
                onPointerCancel: (_) => _setGas(false),
                child: GameButton(
                  key: const ValueKey('gas'),
                  label: s.acGas,
                  icon: Icons.local_gas_station,
                  color: c,
                  onPressed: _done
                      ? null
                      : () {
                          _focus.requestFocus();
                          _advance(_tap);
                        },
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
  const _Chip(this.text, {required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: p.edge, width: 2),
      ),
      child: Text(text, style: hudStyle(size: 11.5, color: p.onFill(color))),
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

class _RoadPainter extends CustomPainter {
  _RoadPainter({required this.offset});

  final double offset;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF2B2B33),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, 4),
      Paint()..color = const Color(0xFF8C8C96),
    );
    final dash = Paint()..color = const Color(0xFFFFD23F);
    final y = size.height * 0.5 - 2;
    const step = 46.0;
    for (double x = -(offset % step); x < size.width; x += step) {
      canvas.drawRect(Rect.fromLTWH(x, y, 24, 4), dash);
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.offset != offset;
}

/// The road-trip car, side on: a painted body, glass with a sky reflection,
/// turning wheels and a headlight beam.
class _CarPainter extends CustomPainter {
  _CarPainter({required this.color, required this.turn});

  final Color color;

  /// How far the wheels have turned, in radians.
  final double turn;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Shadow on the road.
    final shadow = Rect.fromLTWH(w * 0.04, h * 0.86, w * 0.92, h * 0.14);
    canvas.drawOval(
      shadow,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.black.withValues(alpha: 0.55), Colors.transparent],
        ).createShader(shadow),
    );
    // Headlight beam.
    final beam = Path()
      ..moveTo(w * 0.97, h * 0.52)
      ..lineTo(w * 1.6, h * 0.36)
      ..lineTo(w * 1.6, h * 0.86)
      ..close();
    canvas.drawPath(
      beam,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFFFFF1B8).withValues(alpha: 0.5),
            Colors.transparent,
          ],
        ).createShader(Rect.fromLTWH(w * 0.97, h * 0.36, w * 0.63, h * 0.5)),
    );

    final body = Path()
      ..moveTo(w * 0.03, h * 0.72)
      ..lineTo(w * 0.03, h * 0.5)
      ..quadraticBezierTo(w * 0.04, h * 0.42, w * 0.12, h * 0.4)
      ..lineTo(w * 0.26, h * 0.38)
      ..quadraticBezierTo(w * 0.33, h * 0.12, w * 0.45, h * 0.1)
      ..lineTo(w * 0.66, h * 0.1)
      ..quadraticBezierTo(w * 0.74, h * 0.12, w * 0.8, h * 0.36)
      ..lineTo(w * 0.92, h * 0.42)
      ..quadraticBezierTo(w * 0.99, h * 0.46, w * 0.98, h * 0.6)
      ..lineTo(w * 0.97, h * 0.72)
      ..close();
    final bodyRect = Rect.fromLTWH(0, h * 0.1, w, h * 0.62);
    canvas.drawPath(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(color, Colors.white, 0.35)!,
            color,
            Color.lerp(color, Colors.black, 0.45)!,
          ],
          stops: const [0, 0.45, 1],
        ).createShader(bodyRect),
    );
    // Glass.
    final glass = Path()
      ..moveTo(w * 0.3, h * 0.38)
      ..quadraticBezierTo(w * 0.36, h * 0.17, w * 0.46, h * 0.16)
      ..lineTo(w * 0.65, h * 0.16)
      ..quadraticBezierTo(w * 0.71, h * 0.18, w * 0.76, h * 0.38)
      ..close();
    canvas.drawPath(
      glass,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFBFE9FF), Color(0xFF3A6E9A), Color(0xFF1A2B44)],
        ).createShader(Rect.fromLTWH(w * 0.3, h * 0.16, w * 0.46, h * 0.22)),
    );
    canvas.drawRect(
      Rect.fromLTWH(w * 0.53, h * 0.16, w * 0.025, h * 0.22),
      Paint()..color = Color.lerp(color, Colors.black, 0.5)!,
    );
    // Shine along the roof and a door line.
    canvas.drawLine(
      Offset(w * 0.12, h * 0.45),
      Offset(w * 0.9, h * 0.47),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.35)
        ..strokeWidth = h * 0.025,
    );
    canvas.drawLine(
      Offset(w * 0.54, h * 0.4),
      Offset(w * 0.54, h * 0.68),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.3)
        ..strokeWidth = 1,
    );
    // Lights.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.9, h * 0.48, w * 0.07, h * 0.08),
        Radius.circular(h * 0.03),
      ),
      Paint()..color = const Color(0xFFFFF1B8),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.025, h * 0.48, w * 0.04, h * 0.09),
        Radius.circular(h * 0.02),
      ),
      Paint()..color = const Color(0xFFFF3B3B),
    );
    // Wheels.
    for (final cx in [w * 0.24, w * 0.77]) {
      final c = Offset(cx, h * 0.74);
      final r = h * 0.17;
      canvas.drawCircle(c, r * 1.12, Paint()..color = const Color(0xFF0E0C12));
      canvas.drawCircle(c, r, Paint()..color = const Color(0xFF26222C));
      canvas.drawCircle(
        c,
        r * 0.62,
        Paint()
          ..shader = const RadialGradient(
            colors: [Color(0xFFE8E6EE), Color(0xFF8C8896)],
          ).createShader(Rect.fromCircle(center: c, radius: r * 0.62)),
      );
      final spoke = Paint()
        ..color = const Color(0xFF55515E)
        ..strokeWidth = math.max(1, r * 0.12);
      for (var k = 0; k < 5; k++) {
        final a = turn + k * math.pi * 2 / 5;
        canvas.drawLine(
          c,
          c + Offset(math.cos(a), math.sin(a)) * r * 0.55,
          spoke,
        );
      }
      canvas.drawCircle(c, r * 0.14, Paint()..color = const Color(0xFF3A3640));
    }
  }

  @override
  bool shouldRepaint(_CarPainter old) => old.turn != turn || old.color != color;
}
