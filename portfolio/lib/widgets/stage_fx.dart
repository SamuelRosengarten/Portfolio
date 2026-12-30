import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Short-lived sparks, shots and rings for the mini-games' stages. Positions
/// are fractions of the stage, so an effect lands in the same place whatever
/// size it is drawn at. Ticks only while something is alive.
class StageFx extends ChangeNotifier {
  StageFx(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  Duration _last = Duration.zero;
  final List<_Bit> _bits = [];
  final List<_Shot> _shots = [];
  final math.Random _rnd = math.Random(3);

  /// Set from the visitor's reduced-motion setting; then nothing is spawned,
  /// and shots land at once.
  bool still = false;

  void _wake() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    for (final b in _bits) {
      b.life -= dt;
      b.at += b.v * dt;
      b.v = Offset(b.v.dx * (1 - 1.6 * dt), b.v.dy + b.gravity * dt);
      b.turn += b.spin * dt;
    }
    _bits.removeWhere((b) => b.life <= 0);
    for (final s in _shots.toList()) {
      s.t += dt / s.seconds;
      if (s.t < 1) {
        if (_rnd.nextDouble() < 0.8) {
          _bits.add(
            _Bit(
              s.at,
              Offset(_rnd.nextDouble() - 0.5, _rnd.nextDouble() - 0.5) * 0.12,
              0.4,
              0.012 + _rnd.nextDouble() * 0.012,
              s.color,
            ),
          );
        }
        continue;
      }
      _shots.remove(s);
      burst(s.to, s.color, n: 34);
      s.onLand?.call();
    }
    if (_bits.isEmpty && _shots.isEmpty) _ticker.stop();
    notifyListeners();
  }

  /// Sparks thrown out from [at].
  void burst(Offset at, Color color, {int n = 26, double speed = 0.55}) {
    if (still) return;
    for (var i = 0; i < n; i++) {
      final a = _rnd.nextDouble() * math.pi * 2;
      final k = speed * (0.25 + _rnd.nextDouble());
      final life = 0.35 + _rnd.nextDouble() * 0.5;
      _bits.add(
        _Bit(
          at,
          Offset(math.cos(a) * k * 0.7, math.sin(a) * k),
          life,
          0.008 + _rnd.nextDouble() * 0.018,
          Color.lerp(color, Colors.white, _rnd.nextDouble() * 0.6)!,
          gravity: 0.5,
        ),
      );
    }
    _wake();
  }

  /// Paper squares raining over the whole stage, for a win.
  void confetti(List<Color> colors, {int n = 90}) {
    if (still) return;
    for (var i = 0; i < n; i++) {
      _bits.add(
        _Bit(
          Offset(_rnd.nextDouble(), -0.05 - _rnd.nextDouble() * 0.35),
          Offset(
            (_rnd.nextDouble() - 0.5) * 0.2,
            0.25 + _rnd.nextDouble() * 0.4,
          ),
          2.2 + _rnd.nextDouble(),
          0.012 + _rnd.nextDouble() * 0.012,
          colors[i % colors.length],
          gravity: 0.12,
          paper: true,
          spin: (_rnd.nextDouble() - 0.5) * 14,
        ),
      );
    }
    _wake();
  }

  /// Sends [glyph] (or a plain orb) from [from] to [to], calling [onLand]
  /// when it gets there.
  void shoot(
    Offset from,
    Offset to,
    Color color, {
    String? glyph,
    double seconds = 0.38,
    VoidCallback? onLand,
  }) {
    if (still) {
      onLand?.call();
      return;
    }
    _shots.add(_Shot(from, to, color, seconds, glyph, onLand));
    _wake();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }
}

class _Bit {
  _Bit(
    this.at,
    this.v,
    this.life,
    this.size,
    this.color, {
    this.gravity = 0,
    this.paper = false,
    this.spin = 0,
  }) : max = life;

  Offset at;
  Offset v;
  double life;
  final double max;
  final double size;
  final Color color;
  final double gravity;
  final bool paper;
  final double spin;
  double turn = 0;
}

class _Shot {
  _Shot(this.from, this.to, this.color, this.seconds, this.glyph, this.onLand);

  final Offset from;
  final Offset to;
  final Color color;
  final double seconds;
  final String? glyph;
  final VoidCallback? onLand;
  double t = 0;

  /// A shallow arc from one side to the other.
  Offset get at {
    final p = Offset.lerp(from, to, t)!;
    return Offset(p.dx, p.dy - math.sin(t * math.pi) * 0.12);
  }
}

class StageFxPainter extends CustomPainter {
  StageFxPainter(this.fx) : super(repaint: fx);

  final StageFx fx;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    for (final b in fx._bits) {
      final c = Offset(b.at.dx * size.width, b.at.dy * size.height);
      final a = (b.life / b.max).clamp(0.0, 1.0);
      final r = b.size * size.height;
      if (b.paper) {
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(b.turn);
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: r * 1.8, height: r),
          paint
            ..blendMode = BlendMode.srcOver
            ..color = b.color.withValues(alpha: math.min(1, a * 2)),
        );
        canvas.restore();
        continue;
      }
      paint.blendMode = BlendMode.plus;
      canvas.drawCircle(
        c,
        r * 1.9,
        paint..color = b.color.withValues(alpha: 0.22 * a),
      );
      canvas.drawCircle(
        c,
        r * 0.7,
        paint..color = b.color.withValues(alpha: a),
      );
    }
    for (final s in fx._shots) {
      final c = Offset(s.at.dx * size.width, s.at.dy * size.height);
      final r = size.height * 0.11;
      canvas.drawCircle(
        c,
        r * 1.8,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(
            colors: [
              Colors.white.withValues(alpha: 0.9),
              s.color.withValues(alpha: 0.6),
              s.color.withValues(alpha: 0),
            ],
            stops: const [0, 0.28, 1],
          ).createShader(Rect.fromCircle(center: c, radius: r * 1.8)),
      );
      final glyph = s.glyph;
      if (glyph == null) continue;
      final tp = TextPainter(
        text: TextSpan(
          text: glyph,
          style: TextStyle(
            fontSize: r * 1.7,
            height: 1,
            fontWeight: FontWeight.w900,
            color: const Color(0xFF3A1604),
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
      tp.dispose();
    }
  }

  @override
  bool shouldRepaint(StageFxPainter old) => old.fx != fx;
}
