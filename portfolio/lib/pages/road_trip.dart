import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../game/game_state.dart';
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';

/// The land beside the road in one part of the country.
class _Land {
  const _Land(this.scene, this.near, this.far, this.trees, {this.snow = 0});

  /// The painted scene on the horizon, from the Across Canada app.
  final String scene;
  final Color near;
  final Color far;

  /// How thick the woods are, 0 to 1.
  final double trees;

  /// How hard it is snowing, 0 to 1.
  final double snow;
}

const _rockies = _Land('rockies', Color(0xFF2F5A35), Color(0xFF5E8A5C), 0.9);
const _prairies = _Land('prairies', Color(0xFFB98A2E), Color(0xFFE2BE62), 0.06);
const _shield = _Land('shield', Color(0xFF6A5A2C), Color(0xFFA88C4C), 0.75);
const _maritimes = _Land(
  'maritimes',
  Color(0xFF3E6B4C),
  Color(0xFF7DA586),
  0.35,
);
const _north = _Land(
  'aurora',
  Color(0xFF9FB4C8),
  Color(0xFF5C748E),
  0.7,
  snow: 1,
);

const _lands = [
  _rockies,
  _rockies,
  _prairies,
  _prairies,
  _shield,
  _shield,
  _maritimes,
  _maritimes,
  _maritimes,
  _north,
];

enum _ThingKind { photo, moose, cone, sign }

/// Something on or beside the road.
class _Thing {
  _Thing(this.kind, this.z, this.x, [this.province = 0]);

  final _ThingKind kind;

  /// Distance from the start, in road units.
  final double z;

  /// Across the road: -1 is the left edge, 1 the right.
  final double x;
  final int province;
  bool gone = false;
}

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
  late List<_Thing> _things = _layOut();

  final Map<String, ui.Image> _art = {};

  bool get _done => _progress >= 1;
  int get _province => (_progress * 10).floor().clamp(0, 9);

  @override
  void initState() {
    super.initState();
    for (final l in {..._lands.map((l) => l.scene)}) {
      _load(l, 'assets/worlds/canada_$l.webp');
    }
    for (final n in ['canada_spruce', 'canada_inukshuk', 'rock_b']) {
      _load(n, 'assets/dungeon/props/$n.webp');
    }
  }

  Future<void> _load(String key, String asset) async {
    try {
      final data = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final image = (await codec.getNextFrame()).image;
      if (!mounted) return image.dispose();
      _art[key] = image;
      _frame.ping();
    } catch (_) {
      // The road still draws without it.
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _focus.dispose();
    _frame.dispose();
    for (final i in _art.values) {
      i.dispose();
    }
    super.dispose();
  }

  static List<_Thing> _layOut() {
    final r = math.Random(11);
    const lanes = [-0.62, -0.05, 0.55];
    return [
      for (var i = 1; i < 10; i++)
        _Thing(_ThingKind.sign, _length * i / 10, 1.55, i),
      for (var i = 0; i < RoadTrip.photos; i++)
        _Thing(
          _ThingKind.photo,
          _length * (i + 0.7) / (RoadTrip.photos + 0.6),
          lanes[r.nextInt(3)],
        ),
      for (var i = 0; i < 17; i++)
        _Thing(
          i.isEven ? _ThingKind.moose : _ThingKind.cone,
          _length * (i + 1.35) / 18.2,
          lanes[r.nextInt(3)],
        ),
    ];
  }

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
      if (t.kind == _ThingKind.sign) continue;
      final near = (t.x - _x).abs();
      if (near > (t.kind == _ThingKind.photo ? 0.42 : 0.33)) {
        if (t.kind == _ThingKind.photo) _streak = 0;
        continue;
      }
      t.gone = true;
      if (t.kind == _ThingKind.photo) {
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
    final motion = !reduceMotion(context);

    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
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
                      CustomPaint(
                        painter: _DrivePainter(this, s.acProvinces, motion),
                      ),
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

/// How hard the road bends at a distance: long, lazy curves, never the same
/// twice in a trip.
double bendAt(double z) =>
    math.sin(z * 0.0061) * 0.9 + math.sin(z * 0.0143 + 1.3) * 0.75;

/// How high the road rises there.
double _hillAt(double z) =>
    math.sin(z * 0.0083 + 0.7) * 0.5 + math.sin(z * 0.019) * 0.28;

class _DrivePainter extends CustomPainter {
  _DrivePainter(this.game, this.provinces, this.motion)
    : super(repaint: game._frame);

  final _RoadTripState game;
  final List<String> provinces;
  final bool motion;

  static const _depth = 150.0; // road units in view
  static const _rows = 110;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final w = size.width;
    final h = size.height;
    final z0 = game._progress * _RoadTripState._length;
    final at = game._progress * 10;
    final i0 = at.floor().clamp(0, 9);
    final i1 = math.min(9, i0 + 1);
    // The country changes over the last stretch of each province.
    final blend = game._done ? 1.0 : ((at - i0 - 0.72) / 0.28).clamp(0.0, 1.0);
    final a = _lands[i0];
    final b = _lands[game._done ? 9 : i1];
    final snow = a.snow + (b.snow - a.snow) * blend;
    final dark = snow; // The north is driven at night.
    final horizon = h * 0.47;

    // The sky and the far country, sliding against the bend.
    var drift = 0.0;
    for (var i = 0; i < 6; i++) {
      drift += bendAt(z0 + i * 22);
    }
    void scene(_Land l, double alpha) {
      final img = game._art[l.scene];
      if (img == null || alpha <= 0) return;
      final iw = img.width.toDouble();
      final ih = img.height.toDouble();
      final dw = w * 1.35;
      final dh = dw * ih / iw;
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, iw, ih),
        Rect.fromLTWH(
          -w * 0.175 - drift * w * 0.012,
          horizon - dh * 0.74,
          dw,
          dh,
        ),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..color = Colors.white.withValues(alpha: alpha),
      );
    }

    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF8FB8D8),
    );
    scene(a, 1);
    scene(b, blend);

    final near = Color.lerp(a.near, b.near, blend)!;
    final far = Color.lerp(a.far, b.far, blend)!;
    // Haze where the painted country meets the driven one.
    final haze = Rect.fromLTRB(0, horizon - h * 0.16, w, horizon + h * 0.03);
    canvas.drawRect(
      haze,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            far.withValues(alpha: 0),
            Color.lerp(far, const Color(0xFF26364A), dark)!,
          ],
        ).createShader(haze),
    );

    // Project every row of the road, near to far: where its middle is on
    // screen, how wide it is and how high.
    final ys = List<double>.filled(_rows + 1, 0);
    final xs = List<double>.filled(_rows + 1, 0);
    final ws = List<double>.filled(_rows + 1, 0);
    final hill0 = _hillAt(z0);
    var bend = 0.0;
    var slide = 0.0;
    double depth(int i) => 3.2 + math.pow(i / _rows, 2.1) * _depth;
    for (var i = 0; i <= _rows; i++) {
      final z = depth(i);
      final k = 3.2 / z;
      final dz = i == 0 ? 0.0 : z - depth(i - 1);
      bend += bendAt(z0 + z) * dz * 0.0042;
      slide += bend * dz * 0.14;
      ws[i] = w * 0.62 * k;
      xs[i] = w / 2 + slide * w * k * 0.5 - game._x * ws[i] * 0.86;
      ys[i] =
          horizon +
          (h - horizon) * 1.08 * k -
          (_hillAt(z0 + z) - hill0) * h * 0.10 * (1 - k);
    }

    // Ground and road, far to near, hidden behind any rise in front.
    final paint = Paint();
    var top = h;
    final clip = List<double>.filled(_rows + 1, 0);
    for (var i = 0; i <= _rows; i++) {
      top = math.min(top, ys[i]);
      clip[i] = top;
    }
    for (var i = _rows - 1; i >= 0; i--) {
      final y0 = ys[i];
      final y1 = ys[i + 1];
      if (y1 >= y0) continue;
      final z = z0 + depth(i);
      final fog = (i / _rows) * 0.75;
      final stripe = (z / 9).floor().isEven;
      Color tone(Color c, [double k = 1]) => Color.lerp(
        Color.lerp(c, Colors.black, (stripe ? 0 : 0.07 * k) + 0.38 * dark)!,
        Color.lerp(far, const Color(0xFF26364A), dark)!,
        fog,
      )!;
      // A hair of overlap hides the joins.
      final yb = y0 + 0.6;
      canvas.drawRect(
        Rect.fromLTRB(0, y1, w, yb),
        paint..color = tone(Color.lerp(near, far, i / _rows)!, 1.6),
      );
      void quad(double l0, double r0, double l1, double r1, Color c) {
        canvas.drawPath(
          Path()
            ..moveTo(l0, yb)
            ..lineTo(r0, yb)
            ..lineTo(r1, y1)
            ..lineTo(l1, y1)
            ..close(),
          paint..color = c,
        );
      }

      void strip(double from, double to, Color c) => quad(
        xs[i] + ws[i] * from,
        xs[i] + ws[i] * to,
        xs[i + 1] + ws[i + 1] * from,
        xs[i + 1] + ws[i + 1] * to,
        c,
      );
      strip(-1.22, 1.22, tone(const Color(0xFF8D8472)));
      strip(-1.04, 1.04, tone(const Color(0xFF3B3C44)));
      strip(-0.985, -0.955, tone(const Color(0xFFF2F2F2)));
      strip(0.955, 0.985, tone(const Color(0xFFF2F2F2)));
      if ((z / 7).floor() % 3 != 0) {
        strip(-0.018, 0.018, tone(const Color(0xFFFFC928)));
      }
      if (snow > 0.05) {
        final drift = 0.10 + 0.05 * math.sin(z * 0.21);
        final c = tone(const Color(0xFFE9F1FA)).withValues(alpha: snow * 0.85);
        strip(-1.22, -1.0 + drift, c);
        strip(1.0 - drift, 1.22, c);
      }
    }

    // Where a thing at depth [z], [x] across the road, lands on screen.
    (Offset, double, int)? place(double z, double x) {
      if (z < 3.2 || z > _depth) return null;
      final f = math.pow((z - 3.2) / _depth, 1 / 2.1) * _rows;
      final i = f.floor().clamp(0, _rows - 1);
      final t = f - i;
      final ww = ws[i] + (ws[i + 1] - ws[i]) * t;
      return (
        Offset(
          xs[i] + (xs[i + 1] - xs[i]) * t + ww * x,
          ys[i] + (ys[i + 1] - ys[i]) * t,
        ),
        ww,
        i,
      );
    }

    // Everything standing by or on the road, far to near.
    final draws = <(double, VoidCallback)>[];
    final trees = a.trees + (b.trees - a.trees) * blend;
    const gap = 5.5;
    for (var n = ((z0 + _depth) / gap).floor(); n * gap > z0 + 3.4; n--) {
      final z = n * gap - z0;
      for (final side in const [-1, 1]) {
        final r = math.Random(n * 2 + (side > 0 ? 1 : 0));
        final roll = r.nextDouble();
        if (roll > 0.12 + trees * 0.85) continue;
        final x = side * (1.5 + r.nextDouble() * 2.6);
        final kind = r.nextDouble() < 0.05
            ? 'canada_inukshuk'
            : (r.nextDouble() < 0.12 || trees < 0.15
                  ? 'rock_b'
                  : 'canada_spruce');
        final spot = place(z, x);
        final img = game._art[kind];
        if (spot == null || img == null) continue;
        final (o, ww, i) = spot;
        if (o.dy > clip[i] + 2) continue;
        final tall =
            ww *
            (kind == 'canada_spruce'
                ? 1.15 + r.nextDouble() * 0.6
                : (kind == 'rock_b' ? 0.22 : 0.5));
        draws.add((
          z,
          () {
            final wide = tall * img.width / img.height;
            // Summer woods: the snow on the boughs is tinted away.
            final shade = Color.lerp(
              Color.lerp(
                const Color(0xFF6E9468),
                const Color(0xFFFFFFFF),
                kind == 'canada_spruce' ? snow : 0.8,
              ),
              Color.lerp(far, const Color(0xFF22324A), dark),
              math.min(0.82, z / _depth),
            )!;
            canvas.drawImageRect(
              img,
              Rect.fromLTWH(0, 0, img.width * 1.0, img.height * 1.0),
              Rect.fromLTWH(o.dx - wide / 2, o.dy - tall * 0.96, wide, tall),
              Paint()
                ..filterQuality = FilterQuality.medium
                ..colorFilter = ColorFilter.mode(shade, BlendMode.modulate),
            );
          },
        ));
      }
    }
    for (final t in game._things) {
      if (t.gone) continue;
      final z = t.z - z0;
      final spot = place(z, t.x);
      if (spot == null) continue;
      final (o, ww, i) = spot;
      if (o.dy > clip[i] + 3) continue;
      draws.add((
        z,
        () => switch (t.kind) {
          _ThingKind.photo => _photo(canvas, o, ww),
          _ThingKind.moose => _moose(canvas, o, ww * 0.5),
          _ThingKind.cone => _cone(canvas, o, ww * 0.2),
          _ThingKind.sign => _sign(canvas, o, ww, provinces[t.province]),
        },
      ));
    }
    draws.sort((a, b) => b.$1.compareTo(a.$1));
    for (final d in draws) {
      d.$2();
    }

    if (dark > 0.05) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = const Color(0xFF0A1630).withValues(alpha: 0.34 * dark),
      );
      _beams(canvas, size, dark);
    }
    _car(canvas, size, dark);
    if (snow > 0 && motion) _snowfall(canvas, size, snow);
    _rush(canvas, size);
    if (game._flash > 0 && motion) {
      canvas.drawRect(
        Offset.zero & size,
        Paint()..color = Colors.white.withValues(alpha: game._flash * 0.28),
      );
    }
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = RadialGradient(
          radius: 0.95,
          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.42)],
          stops: const [0.6, 1],
        ).createShader(Offset.zero & size),
    );
  }

  /// A photo waiting to be taken: a floating frame with a pin of light.
  void _photo(Canvas canvas, Offset o, double ww) {
    final s = ww * 0.24;
    final lift = motion ? math.sin(game._time * 4 + o.dy * 0.02) * 0.08 : 0.0;
    final c = o - Offset(0, s * (1.0 + lift));
    canvas.drawOval(
      Rect.fromCenter(center: o, width: s * 1.1, height: s * 0.2),
      Paint()..color = const Color(0x55000000),
    );
    canvas.drawCircle(
      c,
      s * 1.1,
      Paint()
        ..shader = RadialGradient(
          colors: [const Color(0x99FFD75A), const Color(0x00FFD75A)],
        ).createShader(Rect.fromCircle(center: c, radius: s * 1.1)),
    );
    final frame = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c, width: s * 1.25, height: s),
      Radius.circular(s * 0.1),
    );
    canvas.drawRRect(frame, Paint()..color = const Color(0xFFFFF7E2));
    final view = Rect.fromCenter(
      center: c - Offset(0, s * 0.05),
      width: s * 1.05,
      height: s * 0.7,
    );
    canvas.drawRect(
      view,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF6EC3F4), Color(0xFFBFE6F5), Color(0xFF3E8A57)],
          stops: [0, 0.6, 0.62],
        ).createShader(view),
    );
    canvas.drawPath(
      Path()
        ..moveTo(view.left, view.bottom - view.height * 0.38)
        ..lineTo(view.left + view.width * 0.32, view.top + view.height * 0.22)
        ..lineTo(view.left + view.width * 0.55, view.bottom - view.height * 0.4)
        ..lineTo(view.left + view.width * 0.72, view.top + view.height * 0.4)
        ..lineTo(view.right, view.bottom - view.height * 0.38)
        ..close(),
      Paint()..color = const Color(0xFF5B6F8C),
    );
  }

  void _moose(Canvas canvas, Offset o, double s) {
    if (s < 1.5) return;
    final step = motion ? math.sin(game._time * 5) * 0.03 : 0.0;
    canvas.drawOval(
      Rect.fromCenter(center: o, width: s * 1.5, height: s * 0.2),
      Paint()..color = const Color(0x66000000),
    );
    canvas.save();
    canvas.translate(o.dx, o.dy);
    canvas.scale(s);
    final hide = Paint()..color = const Color(0xFF4A3020);
    final dark = Paint()..color = const Color(0xFF2E1D13);
    for (final (x, k) in [(-0.38, 1), (-0.24, -1), (0.2, 1), (0.34, -1)]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x + step * k - 0.035, -0.56, 0.08, 0.56),
          const Radius.circular(0.03),
        ),
        k > 0 ? hide : dark,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(-0.5, -0.62)
        ..cubicTo(-0.52, -0.98, -0.2, -0.96, 0.05, -1.0)
        ..cubicTo(0.24, -1.16, 0.4, -1.06, 0.48, -0.92)
        ..cubicTo(0.5, -0.66, 0.4, -0.52, 0.2, -0.5)
        ..cubicTo(-0.05, -0.44, -0.4, -0.44, -0.5, -0.62)
        ..close(),
      hide,
    );
    // Neck, long face and beard.
    canvas.drawPath(
      Path()
        ..moveTo(0.36, -1.02)
        ..lineTo(0.6, -1.3)
        ..lineTo(0.72, -1.3)
        ..lineTo(0.98, -1.04)
        ..lineTo(0.94, -0.94)
        ..lineTo(0.8, -0.96)
        ..lineTo(0.68, -0.8)
        ..lineTo(0.62, -0.98)
        ..lineTo(0.46, -0.78)
        ..close(),
      dark,
    );
    // Palmate antlers.
    final bone = Paint()..color = const Color(0xFFD9BE92);
    for (final flip in const [1.0, -1.0]) {
      canvas.save();
      canvas.translate(0.64, -1.28);
      canvas.scale(flip * 0.95, 1);
      canvas.drawPath(
        Path()
          ..moveTo(0, 0)
          ..quadraticBezierTo(0.16, -0.02, 0.2, -0.16)
          ..lineTo(0.18, -0.4)
          ..lineTo(0.27, -0.24)
          ..lineTo(0.32, -0.46)
          ..lineTo(0.37, -0.22)
          ..lineTo(0.48, -0.36)
          ..quadraticBezierTo(0.44, 0.02, 0.06, 0.06)
          ..close(),
        bone,
      );
      canvas.restore();
    }
    canvas.drawCircle(const Offset(0.72, -1.17), 0.022, Paint());
    canvas.restore();
  }

  void _cone(Canvas canvas, Offset o, double s) {
    canvas.drawOval(
      Rect.fromCenter(center: o, width: s * 1.5, height: s * 0.35),
      Paint()..color = const Color(0x55000000),
    );
    canvas.drawPath(
      Path()
        ..moveTo(o.dx - s * 0.5, o.dy)
        ..lineTo(o.dx - s * 0.1, o.dy - s * 1.5)
        ..lineTo(o.dx + s * 0.1, o.dy - s * 1.5)
        ..lineTo(o.dx + s * 0.5, o.dy)
        ..close(),
      Paint()..color = const Color(0xFFFF6A1F),
    );
    canvas.drawPath(
      Path()
        ..moveTo(o.dx - s * 0.36, o.dy - s * 0.52)
        ..lineTo(o.dx - s * 0.25, o.dy - s * 0.94)
        ..lineTo(o.dx + s * 0.25, o.dy - s * 0.94)
        ..lineTo(o.dx + s * 0.36, o.dy - s * 0.52)
        ..close(),
      Paint()..color = const Color(0xFFFDF6EC),
    );
  }

  /// A green highway sign at the provincial line.
  void _sign(Canvas canvas, Offset o, double ww, String text) {
    final wide = ww * 1.5;
    final tall = ww * 0.52;
    final foot = ww * 0.6;
    final board = Rect.fromLTWH(
      o.dx - wide * 0.3,
      o.dy - foot - tall,
      wide,
      tall,
    );
    final post = Paint()
      ..color = const Color(0xFF8E939B)
      ..strokeWidth = ww * 0.05;
    for (final k in const [0.2, 0.8]) {
      final x = board.left + wide * k;
      canvas.drawLine(Offset(x, o.dy), Offset(x, board.top), post);
    }
    final shape = RRect.fromRectAndRadius(board, Radius.circular(ww * 0.04));
    canvas.drawRRect(shape, Paint()..color = const Color(0xFF0C6B3F));
    canvas.drawRRect(
      shape.deflate(ww * 0.025),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ww * 0.014
        ..color = Colors.white,
    );
    if (ww < 26) return;
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: ww * 0.17,
          height: 1.05,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
      textAlign: TextAlign.center,
      maxLines: 2,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: wide * 0.92);
    tp.paint(canvas, board.center - Offset(tp.width / 2, tp.height / 2));
    tp.dispose();
  }

  Offset _carAt(Size size) => Offset(
    size.width / 2 + game._lean * size.width * 0.012,
    size.height * 0.945 + game._bump * 3,
  );

  void _beams(Canvas canvas, Size size, double k) {
    final c = _carAt(size) - Offset(0, size.height * 0.10);
    final reach = Rect.fromCenter(
      center: c - Offset(0, size.height * 0.12),
      width: size.width * 0.75,
      height: size.height * 0.62,
    );
    canvas.drawOval(
      reach,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFE2A8).withValues(alpha: 0.34 * k),
            const Color(0x00FFE2A8),
          ],
        ).createShader(reach),
    );
  }

  /// The car from behind: it leans into a turn and slews when it hits
  /// something.
  void _car(Canvas canvas, Size size, double dark) {
    final o = _carAt(size);
    final s = size.width * 0.105;
    final roll =
        game._lean * 0.045 +
        (motion ? math.sin(game._wobble * 22) * game._wobble * 0.14 : 0);
    canvas.drawOval(
      Rect.fromCenter(center: o, width: s * 2.35, height: s * 0.34),
      Paint()..color = const Color(0x8C000000),
    );
    canvas.save();
    canvas.translate(o.dx, o.dy - s * 0.04);
    canvas.rotate(roll);
    canvas.skew(-game._lean * 0.07, 0);
    canvas.scale(s);
    final tyre = Paint()..color = const Color(0xFF15131A);
    for (final x in const [-0.82, 0.82]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, -0.16), width: 0.34, height: 0.38),
          const Radius.circular(0.08),
        ),
        tyre,
      );
    }
    const red = Color(0xFFE0293F);
    // Cabin and rear window.
    canvas.drawPath(
      Path()
        ..moveTo(-0.78, -0.68)
        ..cubicTo(-0.68, -1.14, -0.56, -1.24, -0.4, -1.26)
        ..lineTo(0.4, -1.26)
        ..cubicTo(0.56, -1.24, 0.68, -1.14, 0.78, -0.68)
        ..close(),
      Paint()..color = const Color(0xFF9E1628),
    );
    const glass = Rect.fromLTRB(-0.6, -1.17, 0.6, -0.72);
    canvas.drawPath(
      Path()
        ..moveTo(-0.62, -0.72)
        ..lineTo(-0.47, -1.16)
        ..lineTo(0.47, -1.16)
        ..lineTo(0.62, -0.72)
        ..close(),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFBFE6FF), Color(0xFF3C5F80), Color(0xFF182636)],
        ).createShader(glass),
    );
    // Luggage on the roof.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-0.44, -1.48, 0.12, -1.25),
        const Radius.circular(0.05),
      ),
      Paint()..color = const Color(0xFF8A5A2C),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(0.15, -1.42, 0.46, -1.25),
        const Radius.circular(0.05),
      ),
      Paint()..color = const Color(0xFF2F6E63),
    );
    // Body.
    const body = Rect.fromLTRB(-1, -0.76, 1, -0.1);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        body,
        topLeft: const Radius.circular(0.2),
        topRight: const Radius.circular(0.2),
        bottomLeft: const Radius.circular(0.1),
        bottomRight: const Radius.circular(0.1),
      ),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(red, Colors.white, 0.4)!,
            red,
            Color.lerp(red, Colors.black, 0.5)!,
          ],
          stops: const [0, 0.35, 1],
        ).createShader(body),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-1.02, -0.26, 1.02, -0.1),
        const Radius.circular(0.05),
      ),
      Paint()..color = const Color(0xFF2A2630),
    );
    // Lights, brighter while braking after a knock.
    final hot = game._wobble > 0.05 || game._speed < 0.004;
    for (final x in const [-0.8, 0.8]) {
      final lamp = Rect.fromCenter(
        center: Offset(x, -0.52),
        width: 0.3,
        height: 0.16,
      );
      canvas.drawCircle(
        lamp.center,
        0.5,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(
            colors: [
              Color.fromRGBO(255, 40, 40, hot ? 0.75 : 0.25 + 0.3 * dark),
              const Color(0x00FF2828),
            ],
          ).createShader(Rect.fromCircle(center: lamp.center, radius: 0.5)),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(lamp, const Radius.circular(0.05)),
        Paint()
          ..color = hot ? const Color(0xFFFF7A6A) : const Color(0xFFD41F2C),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTRB(-0.24, -0.5, 0.24, -0.33),
        const Radius.circular(0.03),
      ),
      Paint()..color = const Color(0xFFF1EFE8),
    );
    canvas.restore();
  }

  void _snowfall(Canvas canvas, Size size, double k) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.8 * k);
    for (var i = 0; i < 90; i++) {
      final r = math.Random(i);
      final speed = 0.25 + r.nextDouble() * 0.5;
      final y = (r.nextDouble() + game._time * speed) % 1.0;
      final x =
          (r.nextDouble() +
              math.sin(game._time * 0.8 + i) * 0.02 +
              (r.nextDouble() - 0.5) * y * game._speed * 14) %
          1.0;
      canvas.drawCircle(
        Offset(x * size.width, y * size.height),
        size.width * (0.0012 + r.nextDouble() * 0.0026),
        paint,
      );
    }
  }

  /// Streaks at the edges when the pedal is down.
  void _rush(Canvas canvas, Size size) {
    final k = ((game._speed - _RoadTripState._cruise * 1.1) / 0.02).clamp(
      0.0,
      1.0,
    );
    if (k <= 0 || !motion) return;
    final c = Offset(size.width / 2, size.height * 0.47);
    final paint = Paint()
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: 0.22 * k);
    for (var i = 0; i < 26; i++) {
      final r = math.Random(i * 31);
      final a = r.nextDouble() * math.pi * 2;
      final t = (r.nextDouble() + game._time * 1.9) % 1.0;
      final d = Offset(math.cos(a) * size.width, math.sin(a) * size.height);
      canvas.drawLine(
        c + d * (0.34 + t * 0.4),
        c + d * (0.4 + t * 0.46),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DrivePainter old) =>
      old.game != game || old.provinces != provinces || old.motion != motion;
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
        borderRadius: BorderRadius.circular(6),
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
            borderRadius: BorderRadius.circular(4),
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
