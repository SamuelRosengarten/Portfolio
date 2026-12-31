/// Shared Centuries as a side-scrolling platformer: one run through four
/// eras, from dawn to moonlight, and the hourglass at the end of them.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../i18n/app_language.dart';
import '../i18n/centuries_platformer_strings.dart';
import '../i18n/strings.dart';
import '../pixel/pixel_stage.dart';
import '../pixel/realm_game.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';
import 'centuries_engine.dart';
import 'centuries_levels.dart';

const double _rows = 216;
const double _columns = 320;
const _p = AppPalette(dark: true);

class CenturiesPlatformer extends RealmGame {
  const CenturiesPlatformer({
    super.key,
    required super.focusNode,
    required super.paused,
    required super.onDone,
    required super.onPause,
    this.engine,
  });

  /// For tests: a game already under way.
  final CenturiesEngine? engine;

  @override
  State<CenturiesPlatformer> createState() => _CenturiesPlatformerState();
}

class _Beat extends ChangeNotifier {
  void call() => notifyListeners();
}

class _CenturiesPlatformerState extends State<CenturiesPlatformer>
    with SingleTickerProviderStateMixin {
  late final _engine = widget.engine ?? CenturiesEngine();
  late final _scene = CenturiesScene(_engine);
  final _beat = _Beat();
  late final Ticker _ticker;
  Duration _last = Duration.zero;

  /// Which way keys are held, the latest last: it wins.
  final List<int> _ways = [];
  final Set<LogicalKeyboardKey> _down = {};
  bool _ran = false;
  bool _jumped = false;
  bool _dashed = false;

  /// Seconds since the win, on the game's own clock so a pause holds it.
  double _after = 0;
  bool _told = false;

  int _era = 0;
  double _banner = 0;
  Object? _shown;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
    widget.focusNode.addListener(_focusChanged);
  }

  @override
  void didUpdateWidget(CenturiesPlatformer old) {
    super.didUpdateWidget(old);
    if (old.focusNode != widget.focusNode) {
      old.focusNode.removeListener(_focusChanged);
      widget.focusNode.addListener(_focusChanged);
    }
    if (widget.paused && !old.paused) _release();
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_focusChanged);
    _ticker.dispose();
    _beat.dispose();
    super.dispose();
  }

  void _focusChanged() {
    if (!widget.focusNode.hasFocus) _release();
  }

  void _release() {
    _ways.clear();
    _down.clear();
    _engine.release();
  }

  void _tick(Duration now) {
    final dt = math.min(0.05, (now - _last).inMicroseconds / 1e6);
    _last = now;
    if (widget.paused || dt <= 0) return;
    StageShaders.pace(dt);
    _engine.tick(dt);
    _scene.update(dt);
    final era = _engine.sectionAt(_engine.hero.x);
    if (era > _era) {
      _era = era;
      _banner = 0;
    }
    if (_engine.started) _banner += dt;
    if (_engine.won && !_told) {
      _after += dt;
      if (_after >= 1.5) {
        _told = true;
        widget.onDone(
          RealmStats(
            elapsed: _engine.elapsed,
            score: _engine.found,
            hits: _engine.hits,
          ),
        );
      }
    }
    // The panels are rebuilt only when what they say changes.
    final shown = (
      _engine.health,
      _engine.found,
      _engine.rooms.where((r) => r.solved).length,
      _engine.wraith.awake,
      _engine.wraith.lit,
      _engine.wraith.undone >= 0,
      _banner < _bannerFor,
      _era,
      _hinting,
      _engine.away > 0,
      _scene.reading == null,
    );
    if (shown != _shown) setState(() => _shown = shown);
    _beat();
  }

  static const double _bannerFor = 4;

  bool get _hinting =>
      !(_ran && _jumped && _dashed) && _engine.hero.x < 40 * kTile;

  static final _keys = <LogicalKeyboardKey, String>{
    LogicalKeyboardKey.arrowLeft: 'left',
    LogicalKeyboardKey.keyA: 'left',
    LogicalKeyboardKey.arrowRight: 'right',
    LogicalKeyboardKey.keyD: 'right',
    LogicalKeyboardKey.space: 'jump',
    LogicalKeyboardKey.keyW: 'jump',
    LogicalKeyboardKey.arrowUp: 'jump',
    LogicalKeyboardKey.shiftLeft: 'dash',
    LogicalKeyboardKey.shiftRight: 'dash',
    LogicalKeyboardKey.keyK: 'dash',
    // Nothing to do, but it must not scroll the page either.
    LogicalKeyboardKey.arrowDown: 'none',
    LogicalKeyboardKey.keyS: 'none',
  };

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) widget.onPause();
      return KeyEventResult.handled;
    }
    final does = _keys[key];
    if (does == null) return KeyEventResult.ignored;
    if (widget.paused) return KeyEventResult.ignored;
    if (event is KeyRepeatEvent) return KeyEventResult.handled;
    final pressed = event is KeyDownEvent;
    pressed ? _down.add(key) : _down.remove(key);
    bool held(String what) => _down.any((k) => _keys[k] == what);
    switch (does) {
      case 'left' || 'right':
        final way = does == 'left' ? -1 : 1;
        _ways.remove(way);
        if (held(does)) _ways.add(way);
        _engine.move = _ways.isEmpty ? 0 : _ways.last.toDouble();
        _ran = _ran || pressed;
      case 'jump':
        if (pressed) {
          _engine.pressJump();
          _jumped = true;
        } else if (!held('jump')) {
          _engine.releaseJump();
        }
      case 'dash':
        if (pressed) {
          _engine.pressDash();
          _dashed = true;
        }
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    _scene.calm = reduceMotion(context);
    final s = Strings(languageOf(context));
    return Focus(
      focusNode: widget.focusNode,
      onKeyEvent: _onKey,
      child: Listener(
        onPointerDown: (_) => widget.focusNode.requestFocus(),
        child: LayoutBuilder(
          builder: (context, box) {
            final fit = PixelStage.fitOf(
              context,
              box.biggest,
              rows: _rows,
              columns: _columns,
            );
            return Stack(
              fit: StackFit.expand,
              children: [
                PixelStage(
                  paint: _scene.paint,
                  repaint: _beat,
                  rows: _rows,
                  columns: _columns,
                ),
                ClipRect(
                  child: AnimatedBuilder(
                    animation: _beat,
                    builder: (context, _) => _signs(s, fit),
                  ),
                ),
                Positioned(left: 14, top: 14, child: _status(s)),
                _bannerOver(s, box.biggest),
                _hintOver(s, box.biggest),
              ],
            );
          },
        ),
      ),
    );
  }

  /// The words on the tablet and the plinths, laid over the stage where the
  /// stones are.
  Widget _signs(Strings s, StageFit fit) {
    final scene = _scene;
    final k = (fit.pixel / 3.2).clamp(1.0, 1.7);
    final near = _engine.rooms.where(
      (r) => (r.tabletX - scene.camX - fit.width / 2).abs() < fit.width,
    );
    final labels = [
      s.scLabelEstablished,
      s.scLabelDebated,
      s.scLabelTradition,
      s.scLabelNotSupported,
    ];
    Widget at(double x, double y, double w, double h, Widget child) =>
        Positioned(
          left: (x - scene.camX) * fit.pixel,
          top: (y - scene.camY) * fit.pixel,
          width: w * fit.pixel,
          height: h * fit.pixel,
          child: Center(child: child),
        );
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final r in near) ...[
          at(
            r.tabletX - 92,
            CenturiesScene.tabletY + scene.bob(r) - 22,
            184,
            43,
            FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(width: 176 * fit.pixel, child: _tablet(s, r, k)),
            ),
          ),
          for (var i = 0; i < 4; i++)
            at(
              r.plinths[i].x - 23,
              r.plinths[i].y + 11 + scene.sunk(r, i),
              46,
              10,
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  labels[i].toUpperCase(),
                  maxLines: 1,
                  style: hudStyle(
                    size: 12.5 * k,
                    letterSpacing: 0.8,
                    height: 1.1,
                    color: r.solved
                        ? (i == r.answer.index ? _p.coin : _p.faintText)
                        : r.wrong == i
                        ? _p.danger
                        : _p.ink,
                  ),
                ),
              ),
            ),
        ],
        for (final pop in scene.pops)
          Positioned(
            left: (pop.x - scene.camX) * fit.pixel - 40,
            top: (pop.y - scene.camY - pop.age * 22) * fit.pixel - 12,
            width: 80,
            child: Opacity(
              opacity: (1.6 - pop.age * 1.6).clamp(0, 1),
              child: Text(
                '+1',
                textAlign: TextAlign.center,
                style: hudStyle(
                  size: 17,
                  color: _p.coin,
                  shadows: const [Shadow(blurRadius: 4)],
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// [k] is how big the stones are on this screen.
  Widget _tablet(Strings s, ClaimRoom r, double k) {
    final (:claim, :why) = s.cpClaims[r.section];
    final (note, tint) = r.solved
        ? (why, _p.mint)
        : r.wrong >= 0
        ? (s.cpTryAgain, _p.danger)
        : (s.cpChoose, _p.dim);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          r.solved
              ? [
                  s.scLabelEstablished,
                  s.scLabelDebated,
                  s.scLabelTradition,
                  s.scLabelNotSupported,
                ][r.answer.index].toUpperCase()
              : s.cpSealed,
          style: hudStyle(
            size: 12 * k,
            color: _p.coin,
            letterSpacing: 2.4,
            height: 1.2,
          ),
        ),
        SizedBox(height: 5 * k),
        Text(
          claim,
          textAlign: TextAlign.center,
          style: bodyStyle(
            size: 18 * k,
            color: _p.ink,
            weight: FontWeight.w500,
            height: 1.25,
          ),
        ),
        SizedBox(height: 6 * k),
        Text(
          note,
          textAlign: TextAlign.center,
          style: bodyStyle(size: 14.5 * k, color: tint, height: 1.25),
        ),
      ],
    );
  }

  Widget _status(Strings s) {
    final e = _engine;
    final solved = e.rooms.where((r) => r.solved).length;
    Widget gap() => const SizedBox(width: 14);
    return PixelPanel(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            label: s.cpHearts(e.health, CenturiesEngine.hearts),
            child: Row(
              children: [
                for (var i = 0; i < CenturiesEngine.hearts; i++)
                  _Icon(i < e.health ? 'heart' : 'heart_gone', _scene, 26, 24),
              ],
            ),
          ),
          gap(),
          _Icon('page', _scene, 22, 26, from: const Offset(3, 2)),
          const SizedBox(width: 6),
          Semantics(
            label: s.cpPages(e.found, e.pages.length),
            excludeSemantics: true,
            child: Text(
              '${e.found}/${e.pages.length}',
              style: hudStyle(size: 15, color: _p.ink, letterSpacing: 0.6),
            ),
          ),
          gap(),
          Semantics(
            label: s.cpLanterns(solved, e.rooms.length),
            child: Row(
              children: [
                for (final r in e.rooms)
                  _Icon(r.solved ? 'mark_lit' : 'mark', _scene, 20, 28),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _bannerOver(Strings s, Size box) {
    final done = _engine.wraith.undone >= 0;
    final show =
        done ||
        _engine.started &&
            _scene.reading == null &&
            _banner < _bannerFor &&
            _engine.away <= 0;
    final (title, line) = switch (_era) {
      _ when done => (s.cpUndone, null),
      4 => (s.bossName(World.centuries), s.cpOutside),
      _ => () {
        final era = s.scEras[const [0, 1, 3, 5][_era]];
        return (era.title, era.date);
      }(),
    };
    return Positioned(
      top: box.height * 0.13,
      left: 0,
      right: 0,
      child: IgnorePointer(
        child: AnimatedOpacity(
          opacity: show ? 1 : 0,
          duration: const Duration(milliseconds: 450),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.width * 0.72),
              child: PixelPanel(
                trim: _p.edge,
                padding: const EdgeInsets.fromLTRB(26, 12, 26, 14),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: displayStyle(size: 27, color: _p.ink),
                    ),
                    if (line != null) ...[
                      const SizedBox(height: 5),
                      Text(
                        line,
                        textAlign: TextAlign.center,
                        style: hudStyle(
                          size: 14,
                          color: _p.coin,
                          letterSpacing: 2,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _hintOver(Strings s, Size box) {
    final Widget? child;
    if (_engine.away > 0) {
      child = _line(s.cpCarried);
    } else if (_engine.wraith.awake) {
      child = _engine.wraith.lit < 2 ? _line(s.cpWraithHint) : null;
    } else if (_hinting) {
      child = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _line(s.cpGoal),
          const SizedBox(height: 10),
          Wrap(
            spacing: 22,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _keysFor(['A', 'D', '←', '→'], s.cpRun, _ran),
              _keysFor([s.cpSpaceKey], s.cpJump, _jumped),
              _keysFor([s.cpShiftKey], s.cpDash, _dashed),
            ],
          ),
        ],
      );
    } else {
      child = null;
    }
    return Positioned(
      left: 16,
      right: 16,
      bottom: 14,
      child: IgnorePointer(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: child == null
              ? const SizedBox.shrink()
              : Center(
                  key: ValueKey((_engine.away > 0, _engine.wraith.awake)),
                  child: PixelPanel(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: math.min(720, box.width - 80),
                      ),
                      child: child,
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _line(String text) => Text(
    text,
    textAlign: TextAlign.center,
    style: bodyStyle(size: 15, color: _p.ink, height: 1.35),
  );

  Widget _keysFor(List<String> keys, String does, bool used) => Opacity(
    opacity: used ? 0.4 : 1,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final k in keys)
          Container(
            margin: const EdgeInsets.only(right: 4),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: PixelBox(
              fill: _p.faint,
              trim: const Color(0xFF8A6A4E),
              lift: 0,
            ),
            child: Text(
              k,
              style: bodyStyle(
                size: 13,
                color: _p.ink,
                weight: FontWeight.w600,
              ),
            ),
          ),
        const SizedBox(width: 4),
        Text(does, style: bodyStyle(size: 14, color: _p.dim)),
      ],
    ),
  );
}

/// A picture from the atlas in a panel, at twice its size.
class _Icon extends StatelessWidget {
  const _Icon(
    this.name,
    this.scene,
    this.width,
    this.height, {
    this.from = Offset.zero,
  });

  final String name;
  final CenturiesScene scene;
  final double width;
  final double height;

  /// The empty margin to leave out, in the picture's own pixels.
  final Offset from;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size(width, height),
    painter: _IconPainter(name, scene, from),
  );
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.name, this.scene, this.from) : super(repaint: scene.loaded);

  final String name;
  final CenturiesScene scene;
  final Offset from;

  @override
  void paint(Canvas canvas, Size size) {
    final art = scene.art;
    final sprite = art?[name];
    if (sprite == null) return;
    canvas.drawImageRect(
      art!.image,
      (sprite.src.topLeft + from) & (size / 2),
      Offset.zero & size,
      Paint()..filterQuality = FilterQuality.none,
    );
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.name != name;
}

// The picture -----------------------------------------------------------------

/// How an era is lit: one long day, from dawn to the moon.
class _Air {
  const _Air({
    required this.ambient,
    required this.power,
    required this.sun,
    required this.sunPower,
    required this.sunX,
    required this.sunY,
    required this.sunSize,
    required this.disc,
    required this.fog,
    required this.fogAmount,
    required this.shafts,
    required this.haze,
    required this.cloud,
    required this.floor,
    required this.exposure,
  });

  final Color ambient;
  final double power;
  final Color sun;
  final double sunPower;

  /// Where the sun stands: a share of the width, and pixels up from the
  /// bottom of the stage.
  final double sunX;
  final double sunY;
  final double sunSize;
  final Color disc;
  final Color fog;
  final double fogAmount;
  final double shafts;

  /// What shows under the far hills, and under everything.
  final Color haze;
  final Color floor;

  /// What the clouds are tinted.
  final Color cloud;
  final double exposure;

  static _Air lerp(_Air a, _Air b, double t) {
    double n(double x, double y) => x + (y - x) * t;
    Color c(Color x, Color y) => Color.lerp(x, y, t)!;
    return _Air(
      ambient: c(a.ambient, b.ambient),
      power: n(a.power, b.power),
      sun: c(a.sun, b.sun),
      sunPower: n(a.sunPower, b.sunPower),
      sunX: n(a.sunX, b.sunX),
      sunY: n(a.sunY, b.sunY),
      sunSize: n(a.sunSize, b.sunSize),
      disc: c(a.disc, b.disc),
      fog: c(a.fog, b.fog),
      fogAmount: n(a.fogAmount, b.fogAmount),
      shafts: n(a.shafts, b.shafts),
      haze: c(a.haze, b.haze),
      floor: c(a.floor, b.floor),
      cloud: c(a.cloud, b.cloud),
      exposure: n(a.exposure, b.exposure),
    );
  }

  static const eras = [
    _Air(
      ambient: Color(0xFFB89CC0),
      power: 0.95,
      sun: Color(0xFFFFD9A0),
      sunPower: 0.85,
      sunX: 0.3,
      sunY: 100,
      sunSize: 13,
      disc: Color(0xFFFFF0C0),
      fog: Color(0xFFE8B088),
      fogAmount: 0.1,
      shafts: 0.65,
      haze: Color(0xFFDBA37E),
      floor: Color(0xFF6A4256),
      cloud: Color(0xFFF2A890),
      exposure: 0.84,
    ),
    _Air(
      ambient: Color(0xFFD0DCE8),
      power: 1.05,
      sun: Color(0xFFFFF2CC),
      sunPower: 0.8,
      sunX: 0.56,
      sunY: 182,
      sunSize: 9,
      disc: Color(0xFFFFFBE0),
      fog: Color(0xFFD8E8D8),
      fogAmount: 0.03,
      shafts: 0.5,
      haze: Color(0xFFC4D8B4),
      floor: Color(0xFF3E6E54),
      cloud: Color(0xFFFFFFFF),
      exposure: 0.94,
    ),
    _Air(
      ambient: Color(0xFFB090B4),
      power: 0.95,
      sun: Color(0xFFFFA868),
      sunPower: 1.2,
      sunX: 0.72,
      sunY: 96,
      sunSize: 17,
      disc: Color(0xFFFFD890),
      fog: Color(0xFFC86870),
      fogAmount: 0.12,
      shafts: 0.75,
      haze: Color(0xFFB4647A),
      floor: Color(0xFF33214F),
      cloud: Color(0xFFD8607C),
      exposure: 0.88,
    ),
    _Air(
      ambient: Color(0xFF7C92CC),
      power: 0.95,
      sun: Color(0xFFB8D0FF),
      sunPower: 0.75,
      sunX: 0.76,
      sunY: 172,
      sunSize: 10,
      disc: Color(0xFFF4F6E8),
      fog: Color(0xFF46608C),
      fogAmount: 0.14,
      shafts: 0.22,
      haze: Color(0xFF375180),
      floor: Color(0xFF141C3E),
      cloud: Color(0xFF2C4274),
      exposure: 0.98,
    ),
    _Air(
      ambient: Color(0xFF9478C4),
      power: 0.95,
      sun: Color(0xFFC8A0FF),
      sunPower: 0.4,
      sunX: 0.5,
      sunY: 134,
      sunSize: 0,
      disc: Color(0xFFFFE6A0),
      fog: Color(0xFF5A3480),
      fogAmount: 0.3,
      shafts: 0.6,
      haze: Color(0xFF3A2460),
      floor: Color(0xFF1F1240),
      cloud: Color(0xFF6A3E8C),
      exposure: 0.95,
    ),
  ];
}

/// What a speck is made of: its colour and whether it glows.
enum _Grit {
  dust(Color(0xFFE8CFA0), 0, 1),
  puff(Color(0xFFF3E6CC), 0, 2),
  spark(Color(0xFFFCC34A), 0.9, 1),
  ember(Color(0xFFF3802F), 0.8, 2),
  paper(Color(0xFFFAF0CD), 0.25, 2),
  ink(Color(0xFF241A30), 0, 2),
  stone(Color(0xFF857A8E), 0, 2),
  hurt(Color(0xFFEA6C50), 0.6, 2),
  violet(Color(0xFFA784EA), 0.7, 1);

  const _Grit(this.color, this.glow, this.size);

  final Color color;
  final double glow;
  final double size;
}

class _Speck {
  _Speck(this.kind, this.x, this.y, this.vx, this.vy, this.pull, this.life);

  final _Grit kind;
  double x;
  double y;
  double vx;
  double vy;
  final double pull;
  double life;
}

class Pop {
  Pop(this.x, this.y);

  final double x;
  final double y;
  double age = 0;
}

/// Sixteen columns of the map as one batch of tiles.
class _Chunk {
  _Chunk(this.at, this.src, this.under);

  final Float32List at;
  final Float32List src;
  final Float32List under;
}

/// Films the engine: the camera, the backdrops, the particles and the light.
class CenturiesScene {
  CenturiesScene(this.engine) {
    PixelAtlas.get('centuries', onReady: loaded.call);
    PixelAtlas.get('centuries_back', onReady: loaded.call);
    _scatter();
  }

  final CenturiesEngine engine;
  final loaded = _Beat();

  PixelAtlas? get art => PixelAtlas.get('centuries');
  PixelAtlas? get back => PixelAtlas.get('centuries_back');

  /// The visitor asked for less motion.
  bool calm = false;

  static const double tabletY = 78;
  static const double _mapHeight = kRows * kTile;

  /// The world's corner on the stage, in whole pixels.
  int camX = 0;
  int camY = 0;
  double _camX = double.nan;
  double _camY = 0;
  double _ahead = 0;
  double _w = 360;
  double _h = 226;
  double _time = 0;
  double _shake = 0;
  double _hurt = 0;
  double _dark = 0;
  double _wake = 0;

  final _rnd = math.Random(7);
  final List<_Speck> _specks = [];
  final List<Pop> pops = [];

  /// The tablet hangs in the air, breathing.
  double bob(ClaimRoom r) =>
      calm ? 0 : (math.sin(_time * 1.4 + r.section) * 1.6).roundToDouble();

  /// How far a plinth has sunk under a wrong answer.
  double sunk(ClaimRoom r, int i) =>
      r.wrong == i ? (r.wrongFor > 0.25 ? 3 : 1) : 0;

  // Small growth along the ground, the same every time.
  final List<({double x, double y, int era, int k})> _tufts = [];

  void _scatter() {
    final g = math.Random(11);
    for (var c = 1; c < engine.cols - 1; c++) {
      for (var r = 1; r < kRows; r++) {
        if (!engine.groundAt(c, r) || engine.groundAt(c, r - 1)) continue;
        final many = engine.sectionAt(c * kTile) == 3 ? 0.08 : 0.24;
        if (engine.spikeAt(c, r - 1) || g.nextDouble() > many) continue;
        _tufts.add((
          x: (c + g.nextDouble()) * kTile,
          y: r * kTile,
          era: engine.sectionAt(c * kTile),
          k: g.nextInt(3),
        ));
      }
    }
  }

  // Motion --------------------------------------------------------------------

  void update(double dt) {
    _time += dt;
    for (final f in engine.fx) {
      _show(f);
    }
    engine.fx.clear();
    _shake = math.max(0, _shake - dt * 14);
    _hurt = math.max(0, _hurt - dt * 1.8);
    final away = engine.away;
    final dark = away > 0
        ? math.sin(away / CenturiesEngine.carried * math.pi) * 0.85
        : 0.0;
    _dark += (dark - _dark) * math.min(1, dt * 16);
    _wake += ((engine.wraith.awake ? 1 : 0) - _wake) * math.min(1, dt * 1.6);
    for (final s in _specks) {
      s
        ..life -= dt
        ..vy += s.pull * dt
        ..x += s.vx * dt
        ..y += s.vy * dt;
    }
    _specks.removeWhere((s) => s.life <= 0);
    for (final p in pops) {
      p.age += dt;
    }
    pops.removeWhere((p) => p.age > 1);
    _emit(dt);
    _follow(dt);
  }

  double _due = 0;

  /// What sheds specks without being asked.
  void _emit(double dt) {
    _due += dt;
    if (_due < 0.05) return;
    _due = 0;
    final h = engine.hero;
    if (h.grounded && h.vx.abs() > 90 && _rnd.nextDouble() < 0.4) {
      _throw(_Grit.dust, h.x - h.facing * 4, h.y - 1, 1, 14, 0.35, up: 12);
    }
    if (h.dashing > 0) {
      _throw(_Grit.spark, h.x, h.y - 10, 2, 26, 0.35);
    }
    for (final l in engine.lanterns) {
      if (l.lit && _seen(l.x) && _rnd.nextDouble() < 0.1) {
        _throw(
          _Grit.spark,
          l.x,
          l.y - (l.great ? 44 : 26),
          1,
          7,
          0.9,
          up: 18,
          pull: -8,
        );
      }
    }
    if (engine.away > 0) {
      final k = 1 - engine.away / CenturiesEngine.carried;
      _throw(
        _Grit.spark,
        h.x + (engine.back.$1 - h.x) * k,
        math.min(h.y, 190) + (engine.back.$2 - math.min(h.y, 190)) * k - 14,
        4,
        20,
        0.5,
      );
    }
    final w = engine.wraith;
    if (w.undone >= 0 && w.undone < 3.4) {
      _throw(_Grit.paper, w.x, Wraith.heart, 3, 120, 1.6, up: 40, pull: 30);
      _throw(_Grit.spark, w.x, Wraith.heart, 5, 90, 1.2, up: 30);
    }
  }

  bool _seen(double x) => x > camX - 30 && x < camX + _w + 30;

  void _throw(
    _Grit kind,
    double x,
    double y,
    int n,
    double speed,
    double life, {
    double up = 0,
    double pull = 0,
  }) {
    if (_specks.length > 420) return;
    for (var i = 0; i < n; i++) {
      final a = _rnd.nextDouble() * math.pi * 2;
      final v = speed * (0.35 + 0.65 * _rnd.nextDouble());
      _specks.add(
        _Speck(
          kind,
          x + _rnd.nextDouble() * 4 - 2,
          y + _rnd.nextDouble() * 4 - 2,
          math.cos(a) * v,
          math.sin(a) * v - up,
          pull,
          life * (0.5 + 0.5 * _rnd.nextDouble()),
        ),
      );
    }
  }

  void _shakeBy(double px) {
    if (!calm) _shake = math.max(_shake, px);
  }

  void _show(Fx f) {
    void puff(int n, double speed) =>
        _throw(_Grit.puff, f.x, f.y - 2, n, speed, 0.4, up: 10);
    switch (f.kind) {
      case FxKind.jump:
        puff(5, 30);
      case FxKind.airJump:
        _throw(_Grit.spark, f.x, f.y, 10, 55, 0.4);
        puff(4, 40);
      case FxKind.land:
        puff(f.n > 220 ? 9 : 5, 42);
      case FxKind.dash:
        puff(8, 50);
      case FxKind.spring:
        puff(7, 60);
        _throw(_Grit.spark, f.x, f.y, 6, 60, 0.4);
      case FxKind.page:
        pops.add(Pop(f.x, f.y));
        _throw(_Grit.spark, f.x, f.y, 14, 70, 0.6);
        _throw(_Grit.paper, f.x, f.y, 6, 50, 0.6, pull: 60);
      case FxKind.stompMoth:
        _throw(_Grit.paper, f.x, f.y, 16, 80, 0.8, up: 20, pull: 130);
        _shakeBy(1.5);
      case FxKind.stompInk:
        _throw(_Grit.ink, f.x, f.y, 18, 90, 0.7, up: 40, pull: 260);
        _throw(_Grit.violet, f.x, f.y, 8, 70, 0.5, up: 30, pull: 200);
        _shakeBy(1.5);
      case FxKind.hurt:
        _throw(_Grit.hurt, f.x, f.y, 14, 100, 0.5);
        _hurt = 1;
        _shakeBy(4);
      case FxKind.faint:
        _throw(_Grit.paper, f.x, f.y, 24, 110, 0.9);
      case FxKind.fell:
        _throw(_Grit.puff, f.x, f.y - 8, 14, 90, 0.7, up: 90, pull: 240);
      case FxKind.back:
        _throw(_Grit.spark, f.x, f.y - 10, 22, 70, 0.6);
      case FxKind.lantern:
        _throw(_Grit.ember, f.x, f.y, f.n > 0 ? 24 : 8, 80, 0.8, up: 30);
        _throw(_Grit.spark, f.x, f.y, f.n > 0 ? 50 : 18, 100, 1, up: 20);
      case FxKind.crumble:
        _throw(_Grit.stone, f.x, f.y + 4, 9, 40, 0.8, pull: 320);
        _shakeBy(1);
      case FxKind.wrong:
        _throw(_Grit.puff, f.x, f.y, 22, 70, 0.7, up: 20);
        _shakeBy(1.5);
      case FxKind.right:
        _throw(_Grit.spark, f.x, f.y, 40, 120, 0.9, up: 40, pull: 90);
        _throw(_Grit.paper, f.x, f.y, 14, 90, 1, up: 50, pull: 90);
        _shakeBy(2);
      case FxKind.clockPop:
        _throw(_Grit.spark, f.x, f.y, 10, 70, 0.45);
      case FxKind.reel:
        _throw(_Grit.violet, f.x, f.y, 50, 150, 0.9);
        _throw(_Grit.spark, f.x, f.y, 40, 130, 0.9);
        _shakeBy(4);
      case FxKind.undone:
        _throw(_Grit.paper, f.x, f.y, 60, 190, 1.6, up: 40, pull: 60);
        _shakeBy(6);
    }
  }

  /// The claim in front of the archivist: still sealed, or just answered and
  /// worth a moment to read why.
  ClaimRoom? get reading {
    final x = engine.hero.x;
    for (final r in engine.rooms) {
      if (r.solved && r.great.since < 4 && x > r.left && x < r.great.x) {
        return r;
      }
    }
    return engine.room;
  }

  /// The camera leads a little the way the archivist runs, rests on a sealed
  /// claim, and frames the whole of the finale where it fits.
  void _follow(double dt) {
    final h = engine.hero;
    final away = engine.away > 0;
    final (x, y) = away ? engine.back : (h.x, h.y);
    _ahead +=
        (h.facing * 18 + h.vx * 0.16 - _ahead) * (1 - math.exp(-dt * 2.4));
    var aim = x - _w / 2 + _ahead;
    final room = reading;
    if (away) {
      aim = x - _w / 2;
    } else if (engine.wraith.awake) {
      final left = (engine.starts[4] + 4) * kTile;
      final right = left + 24 * kTile;
      aim = _w >= right - left
          ? (left + right - _w) / 2
          : aim.clamp(left, right - _w);
      // Never past the archivist, who may walk back to the way in.
      aim = math.min(aim, x - 40);
    } else if (room != null) {
      aim = room.middle - _w / 2;
    }
    aim = aim.clamp(0, math.max(0, engine.width - _w));
    final rest = _mapHeight - _h;
    final high = math.min(rest, y - 74);
    if (_camX.isNaN) {
      _camX = aim;
      _camY = rest;
    }
    _camX += (aim - _camX) * (1 - math.exp(-dt * (away ? 9 : 6)));
    _camY += (high - _camY) * (1 - math.exp(-dt * 5));
    // Rounded together with the archivist, who would else tremble against
    // the ground while running.
    camX = h.x.round() - (h.x - _camX).round();
    camY = _camY.round();
  }

  // Drawing -------------------------------------------------------------------

  final Map<int, _Chunk> _chunks = {};

  _Chunk _chunk(int n) => _chunks.putIfAbsent(n, () {
    final a = art!;
    final under = a.image.height / 2;
    final at = <double>[];
    final src = <double>[];
    void put(
      String name,
      double sx,
      double sy,
      double w,
      double h,
      double x,
      double y,
    ) {
      final from = a[name]!.src;
      at.addAll([1, 0, x, y]);
      src.addAll([
        from.left + sx,
        from.top + sy,
        from.left + sx + w,
        from.top + sy + h,
      ]);
    }

    final e = engine;
    bool solid(int c, int r) => e.groundAt(c, math.min(r, kRows - 1));
    for (var pass = 0; pass < 2; pass++) {
      for (var c = n * 16; c < math.min(e.cols, n * 16 + 16); c++) {
        final era = e.sectionAt(c * kTile);
        final x = c * kTile;
        // Past the map's top and bottom, for the tallest windows.
        for (var r = -3; r <= kRows; r++) {
          final y = r * kTile;
          if (solid(c, r)) {
            if (pass == 0) {
              put('fill$era', c % 4 * 16, r % 4 * 16, 16, 16, x, y);
              if (!solid(c - 1, r)) put('left$era', 0, 0, 16, 16, x, y);
              if (!solid(c + 1, r)) put('right$era', 0, 0, 16, 16, x, y);
            } else if (r > 0 && !solid(c, r - 1)) {
              put('cap$era', c % 4 * 16, 0, 16, 20, x, y - 6);
            }
          } else if (pass == 1 && r >= 0 && r < kRows) {
            if (e.ledgeAt(c, r)) {
              final part = !e.ledgeAt(c - 1, r)
                  ? 0.0
                  : e.ledgeAt(c + 1, r)
                  ? 16.0
                  : 32.0;
              put('ledge$era', part, 0, 16, 14, x, y - 1);
            } else if (e.spikeAt(c, r)) {
              put('spikes', 0, 0, 16, 14, x, y + 3);
            }
          }
        }
      }
    }
    final from = Float32List.fromList(src);
    final below = Float32List.fromList(src);
    for (var i = 1; i < below.length; i += 2) {
      below[i] += under;
    }
    return _Chunk(Float32List.fromList(at), from, below);
  });

  static final _plain = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;

  static const _black = Color(0xFF0A0614);

  /// The surface everything far away has: it shines with its own colour, so
  /// no lantern lights the hills.
  static const double _far = 0.04;

  PixelMood paint(PixelCanvas c) {
    _w = c.width.toDouble();
    _h = c.height.toDouble();
    if (_camX.isNaN) _follow(0);
    final t = calm ? 0.0 : _time;
    final middle = camX + _w / 2;
    var era = 0;
    while (era < 4 && middle > engine.starts[era + 1] * kTile - 80) {
      era++;
    }
    // How far this era has taken over from the last.
    final turn = era == 0
        ? 1.0
        : ((middle - engine.starts[era] * kTile + 80) / 200).clamp(0.0, 1.0);
    var air = turn >= 1
        ? _Air.eras[era]
        : _Air.lerp(_Air.eras[era - 1], _Air.eras[era], turn);
    final freed = engine.wraith.undone;
    if (freed > 0) {
      // Time runs again: the night outside it turns to morning.
      air = _Air.lerp(air, _Air.eras[0], (freed / 3.6).clamp(0, 0.8));
    }

    c.save();
    if (_shake > 0.5) {
      final s = _shake;
      c.translate(
        math.sin(_time * 71) * s * 0.7,
        math.cos(_time * 57) * s * 0.7,
      );
    }
    final a = art;
    final b = back;
    final sun = Offset(
      (_w * air.sunX).roundToDouble(),
      (_h - air.sunY).roundToDouble(),
    );
    c.rect(-8, -8, _w + 16, _h + 16, air.floor, glow: _far);
    if (b != null) _backdrop(c, b, air, era, turn, sun, t, freed);
    if (a != null) {
      c.save();
      c.translate(-camX.toDouble(), -camY.toDouble());
      _world(c, a, t, freed);
      c.restore();
    }
    c.restore();
    _lights(c, air, sun);

    final w = engine.wraith;
    final heart = Offset(w.x - camX, Wraith.heart - camY);
    final finale = _wake;
    final reading = this.reading != null;
    final sealed = reading || finale > 0.5;
    return PixelMood(
      ambient: air.ambient,
      ambientPower: air.power,
      grade: Grade.centuries,
      fog: air.fog,
      fogDensity: air.fogAmount,
      wet: 0.8,
      fogTop: 0.5,
      weather: calm ? Weather.none : Weather.dust,
      bloom: 0.65,
      depthOfField: sealed ? 0.12 : 0.8,
      focus: 0.68,
      focusHeight: 0.33,
      fringe: calm ? 0 : 0.35,
      vignette: 0.45,
      sun: finale > 0.5 ? heart : sun,
      shafts: air.shafts * (reading ? 0.35 : 1),
      flare: calm || reading ? 0 : 0.35,
      exposure: air.exposure,
      hurt: calm ? 0 : _hurt * 0.7,
      flash: _dark > 0.02 ? _dark : 0,
      flashColor: _black,
      camera: Offset(camX.toDouble(), camY.toDouble()),
      time: t,
    );
  }

  /// One landscape right across, its foot at [foot], sliding [move] as fast
  /// as the ground.
  void _strip(
    PixelCanvas c,
    PixelAtlas b,
    String name,
    double move,
    double foot,
    double opacity, {
    bool lit = false,
  }) {
    final s = b[name];
    if (s == null || opacity <= 0.01) return;
    final w = s.src.width;
    var x = -((camX * move) % w);
    for (; x < _w + 8; x += w) {
      c.blit(
        b.image,
        s.src,
        Offset(x, foot - s.src.height),
        opacity: opacity,
        glow: lit ? 0 : _far,
      );
    }
  }

  void _backdrop(
    PixelCanvas c,
    PixelAtlas b,
    _Air air,
    int era,
    double turn,
    Offset sun,
    double t,
    double freed,
  ) {
    // As the camera rises, what is near drops faster than what is far.
    final rise = _mapHeight - _h - camY;
    void sky(int e, double opacity) {
      final s = b['sky$e']!;
      for (var x = 0.0; x < _w; x += 64) {
        c.blit(
          b.image,
          s.src,
          Offset(x, _h - 256),
          opacity: opacity,
          glow: _far,
        );
      }
    }

    sky(turn < 1 ? era - 1 : era, 1);
    if (turn < 1) sky(era, turn);
    if (freed > 0) sky(0, (freed / 3).clamp(0, 0.8));

    // Stars, over the last two eras.
    final night = era >= 3 ? (era == 3 ? turn : 1.0) : 0.0;
    if (night > 0.3) {
      final few = <Offset>[];
      final many = <Offset>[];
      for (var i = 0; i < 70; i++) {
        final x = (i * 97.3 - camX * 0.015) % _w;
        final y = (i * i * 13.7) % (_h - 110);
        final shy = math.sin(t * (0.8 + i % 5 * 0.3) + i * 2.1) > 0.55;
        (i % 6 == 0 && !shy ? many : few).add(Offset(x, y));
      }
      c.dots(few, const Color(0xFF8FA0D8), glow: 0.3);
      c.dots(many, const Color(0xFFF4F0DC), glow: 0.9);
    }
    final clear = era == 4 ? 1 - turn : 1.0;
    for (var i = 0; i < 6; i++) {
      final s = b['cloud${i % 3}']!;
      final span = _w + 200;
      final x =
          (i * 173.0 + t * (1.5 + i % 3) - camX * (0.03 + 0.01 * (i % 3))) %
          span;
      c.blit(
        b.image,
        s.src,
        Offset(x - 160, _h - 212 + (i * 37 % 5) * 15 + rise * 0.06),
        opacity: 0.9 * clear,
        flash: air.cloud,
        flashAmount: era >= 3 ? 0.72 : 0.5,
        glow: _far,
      );
    }
    if (air.sunSize >= 1) {
      c.ellipse(
        sun.dx,
        sun.dy,
        air.sunSize + 3,
        air.sunSize + 3,
        air.disc.withValues(alpha: 0.3),
      );
      c.ellipse(sun.dx, sun.dy, air.sunSize, air.sunSize, air.disc, glow: 1);
    }

    for (final (e, opacity) in [
      if (turn < 1) (era - 1, math.min(1.0, (1 - turn) * 2)),
      (era, math.min(1.0, turn * 2)),
    ]) {
      final from = _Air.eras[e];
      _strip(c, b, 'far$e', 0.06, _h - 44 + rise * 0.1, opacity);
      _under(c, _h - 45 + rise * 0.1, from.haze, opacity);
      _strip(c, b, 'mid$e', 0.18, _h - 20 + rise * 0.22, opacity);
      _strip(c, b, 'near$e', 0.4, _h - 4 + rise * 0.42, opacity);
      if (opacity > 0.5) {
        _strip(c, b, 'lit$e', 0.4, _h - 4 + rise * 0.42, opacity, lit: true);
      }
      _under(c, _h - 5 + rise * 0.42, from.floor, opacity);
    }
  }

  void _under(PixelCanvas c, double y, Color k, double opacity) {
    if (y >= _h) return;
    c.rect(
      -8,
      y,
      _w + 16,
      _h - y + 8,
      k.withValues(alpha: opacity),
      glow: opacity > 0.5 ? _far : 0,
    );
  }

  void _world(PixelCanvas c, PixelAtlas a, double t, double freed) {
    final e = engine;
    final beat = calm ? 0 : (_time * 9).floor();

    for (final r in e.rooms) {
      if (!_seen(r.tabletX) && (r.tabletX - camX - _w / 2).abs() > _w) continue;
      for (final p in r.plinths) {
        c.sprite(a, 'bay${r.section}', p.x - 32, 12 * kTile);
      }
    }
    for (final p in e.props) {
      if (p.x < camX - 50 || p.x > camX + _w + 50) continue;
      if (p.kind == 'N') {
        c.sprite(a, 'lamp', p.x, p.y - kTile - 9, frame: beat ~/ 2);
      } else {
        c.sprite(a, '${p.kind}${p.section}', p.x, p.y);
      }
    }
    if (e.wraith.x < camX + _w + 160) _wraith(c, a, t, freed);
    for (final r in e.rooms) {
      if ((r.tabletX - camX - _w / 2).abs() > _w) continue;
      for (var i = 0; i < 4; i++) {
        final p = r.plinths[i];
        c.sprite(a, 'plinth${r.section}', p.x, p.y + sunk(r, i));
        if (r.solved && i == r.answer.index) {
          c.rect(p.x - 25, p.y + 9, 50, 1, const Color(0xFFFCC34A), glow: 1);
          c.rect(p.x - 25, p.y + 22, 50, 1, const Color(0xFFFCC34A), glow: 1);
        }
      }
      c.sprite(a, 'tablet', r.tabletX, tabletY + bob(r));
      if (r.solved) {
        c.rect(
          r.tabletX - 96,
          tabletY + bob(r) - 24,
          192,
          1,
          const Color(0xFFFCC34A),
          glow: 0.9,
        );
      }
      if (r.open < 1) {
        // It climbs into the wall above it.
        c.save();
        c.clipRect(Rect.fromLTWH(r.gateX - 12, 8 * kTile, 24, 4 * kTile));
        c.sprite(a, 'gate', r.gateX, 12 * kTile - r.open * 66);
        c.restore();
      }
    }

    for (final l in e.lanterns) {
      if (!_seen(l.x)) continue;
      final name = l.great ? 'great' : 'lantern';
      c.sprite(a, l.lit ? '${name}_lit' : name, l.x, l.y, frame: beat);
      if (l.turn >= 0 && l.turn == e.wraith.lit && _wake > 0.3) {
        _beckon(c, l, t);
      }
    }

    for (
      var n = math.max(0, camX ~/ 256);
      n <= (camX + _w) ~/ 256 && n * 16 < e.cols;
      n++
    ) {
      final k = _chunk(n);
      c.color.drawRawAtlas(a.image, k.at, k.src, null, null, null, _plain);
      c.surface.drawRawAtlas(a.image, k.at, k.under, null, null, null, _plain);
    }
    for (final f in _tufts) {
      if (_seen(f.x)) c.sprite(a, 'tuft${f.era}', f.x, f.y, frame: f.k);
    }
    _ledges(c, a);
    _water(c);

    for (final p in e.pages) {
      if (p.taken || !_seen(p.x)) continue;
      final y = p.y - 7 + (calm ? 0 : math.sin(_time * 2.6 + p.x) * 2);
      c.sprite(
        a,
        'page',
        p.x,
        y,
        frame: calm ? 0 : (_time * 7 + p.x).floor(),
        glow: 0.22,
      );
    }
    for (final f in e.foes) {
      if (f.gone || !_seen(f.x)) continue;
      final moth = f.kind == FoeKind.moth;
      c.sprite(
        a,
        moth ? 'moth' : 'ink',
        f.x,
        f.y,
        frame: moth ? (_time * 11 + f.homeX).floor() : beat ~/ 2,
        flip: f.way < 0,
      );
    }
    _hero(c, a);
    for (final k in e.wraith.clocks) {
      c.sprite(a, 'clock', k.x, k.y, frame: (k.age * 12).floor(), glow: 0.3);
    }
    _grit(c);
  }

  void _ledges(PixelCanvas c, PixelAtlas a) {
    for (final l in engine.ledges) {
      if (!_seen(l.x)) continue;
      final era = engine.sectionAt(l.homeX);
      switch (l.kind) {
        case LedgeKind.crumble:
          if (l.worn >= Ledge.holds) continue;
          final loose = l.worn >= 0;
          final jig = loose && !calm ? math.sin(_time * 60).round() : 0;
          c.sprite(
            a,
            'crumble$era',
            l.x + jig,
            l.y,
            frame: loose ? 1 + (l.worn / Ledge.holds * 1.99).floor() : 0,
          );
        case LedgeKind.awning:
          final f = l.since < 0.09
              ? 1
              : l.since < 0.22
              ? 2
              : l.since < 0.3
              ? 1
              : 0;
          c.sprite(a, 'awning', l.x, l.y, frame: f);
        case LedgeKind.mover:
          final boat = era == 3 && l.acrossX > 0;
          if (!boat) {
            // Its ropes, up into the dark.
            for (final side in const [-20.0, 20.0]) {
              c.line(
                l.x + side,
                camY - 4.0,
                l.x + side,
                l.y,
                const Color(0xFF50302C),
              );
            }
          }
          c.sprite(a, boat ? 'boat' : 'lift', l.x, l.y);
        case LedgeKind.tilt:
          final step = (l.slope / 0.06).round();
          c.sprite(
            a,
            'tilt',
            l.x,
            l.y,
            frame: step.abs().clamp(0, 5),
            flip: step < 0,
          );
        case LedgeKind.plinth:
          break;
      }
    }
  }

  /// The canals of the river city and the harbour, over the boats' keels.
  void _water(PixelCanvas c) {
    for (final (from, to) in engine.gaps) {
      final x = from * kTile;
      final w = (to - from) * kTile;
      final era = engine.sectionAt(x);
      if (era != 2 && era != 3 || x > camX + _w || x + w < camX) continue;
      const y = 12 * kTile + 11;
      final deep = era == 2 ? const Color(0xFF4B2C60) : const Color(0xFF25406A);
      final lit = era == 2 ? const Color(0xFFF7A070) : const Color(0xFF9FC0DC);
      c.rect(x, y, w, _mapHeight - y + 12, deep, gloss: 0.46);
      final crest = <Offset>[];
      for (var i = 0.0; i < w; i++) {
        final swell = calm ? 0 : math.sin(i * 0.22 + _time * 2.2);
        if (swell > -0.55) crest.add(Offset(x + i, y - (swell > 0.6 ? 1 : 0)));
        if ((i + (calm ? 0 : _time * 5)) % 23 < 6) {
          crest.add(Offset(x + i, y + 6));
        }
        if ((i * 1.7 + 9 - (calm ? 0 : _time * 4)) % 31 < 7) {
          crest.add(Offset(x + i, y + 12));
        }
      }
      c.dots(crest, lit);
    }
  }

  /// The lantern whose turn it is: a thread of light from the sand to it.
  void _beckon(PixelCanvas c, Lantern l, double t) {
    final at = <Offset>[];
    final w = engine.wraith;
    for (var i = 0; i < 26; i++) {
      final k = (i / 26 + t * 0.12) % 1;
      at.add(
        Offset(
          w.x + (l.x - w.x) * k,
          Wraith.heart +
              (l.y - 28 - Wraith.heart) * k -
              math.sin(k * math.pi) * 22,
        ),
      );
    }
    c.dots(at, const Color(0xFFFCC34A), glow: 0.9);
    final y = l.y - 48 + (calm ? 0 : math.sin(_time * 5) * 2);
    for (var j = 0; j < 5; j++) {
      c.rect(
        l.x - 4 + j,
        y + j,
        9 - j * 2,
        1,
        const Color(0xFFFFF6BD),
        glow: 1,
      );
    }
  }

  static const _sandDark = Color(0xFFCFA866);
  static const _sandLight = Color(0xFFFFE9A8);

  /// Half the glass's width, a row at a time: the rule in `centuries.py`.
  static double _bulb(double j) {
    final u = (j - 48).abs() / 48;
    return u < 0.8
        ? 2.5 + 31.5 * math.pow(math.sin(math.pi / 2 * u / 0.8), 1.25)
        : 34 - (u - 0.8) * 22;
  }

  void _wraith(PixelCanvas c, PixelAtlas a, double t, double freed) {
    final w = engine.wraith;
    // Once undone, it thins into the morning.
    final here = freed < 0 ? 1.0 : (1 - (freed - 1.2) / 1.6).clamp(0.0, 1.0);
    final sway = calm ? 0.0 : math.sin(_time * 0.9) * 3;
    final reel = w.reel > 0 && !calm ? math.sin(_time * 50) * 2 * w.reel : 0.0;
    final x = (w.x + reel).roundToDouble();
    final y = (Wraith.heart + sway).roundToDouble();

    // The dial behind it, its hands running backward.
    if (here > 0.5) {
      const violet = Color(0xFFA784EA);
      final spin = freed < 0 ? -t * 0.5 : t * 1.5;
      c.ring(x, y, 76, 76, violet, glow: 0.7, size: 2, dashes: 30, turn: spin);
      c.ring(x, y, 70, 70, const Color(0xFF7650C0), glow: 0.4);
      for (var i = 0; i < 12; i++) {
        final k = i * math.pi / 6 + spin;
        c.line(
          x + math.cos(k) * 62,
          y + math.sin(k) * 62,
          x + math.cos(k) * (i % 3 == 0 ? 54 : 58),
          y + math.sin(k) * (i % 3 == 0 ? 54 : 58),
          const Color(0xFFF7CF5B),
          glow: 0.6,
          size: 2,
        );
      }
      for (final (long, rate) in const [(66.0, -1.3), (48.0, -0.2)]) {
        final k = t * (freed < 0 ? rate : -rate * 2) - 1.2;
        c.line(
          x,
          y,
          x + math.cos(k) * long,
          y + math.sin(k) * long,
          const Color(0xFFF7CF5B),
          glow: 0.5,
          size: 2,
        );
      }
    }

    c.sprite(a, 'glass_back', x, y, opacity: here);
    if (here > 0.5) {
      // Time has all run down. Each lantern sends a quarter of it back up.
      final last = engine.lanterns
          .where((l) => l.turn >= 0 && l.lit)
          .fold(9.0, (m, l) => math.min(m, l.since));
      final up =
          ((w.lit - 1 + (last / 1.6).clamp(0, 1)) / 4).clamp(0.0, 1.0) *
          (w.lit > 0 ? 1 : 0);
      final top = y - 48;
      void sand(double from, double to) {
        for (final (inset, color, glow) in const [
          (1.0, _sandDark, 0.35),
          (9.0, _sandLight, 0.6),
        ]) {
          final path = Path();
          for (var j = from.ceil(); j < to; j++) {
            final half = _bulb(j.toDouble()) - inset;
            if (half < 1) continue;
            path.addRect(
              Rect.fromLTRB(
                (x - half).roundToDouble(),
                top + j,
                (x + half * (inset > 1 ? 0.2 : 1)).roundToDouble(),
                top + j + 1,
              ),
            );
          }
          c.color.drawPath(
            path,
            Paint()
              ..isAntiAlias = false
              ..color = color,
          );
          c.surface.drawPath(
            path,
            Paint()
              ..isAntiAlias = false
              ..color = PixelCanvas.matter(glow: glow),
          );
        }
      }

      sand(44 - 34 * math.sqrt(up), 47);
      sand(94 - 34 * math.sqrt(1 - up), 94);
      // The thread through the neck, falling up while it is being undone.
      c.line(x, top + 46, x, top + 94, _sandLight, glow: 0.8);
    }
    c.sprite(a, 'glass', x, y, opacity: here);
    if (here > 0.3) {
      final wind = w.awake && freed < 0 ? 1.0 : 0.6;
      final gold = <Offset>[];
      final pale = <Offset>[];
      final front = <Offset>[];
      for (var i = 0; i < 150; i++) {
        final k = i * 2.39996 + t * (1.1 + (i % 7) * 0.12) * wind;
        final tall = (i / 150 - 0.5) * 130;
        final wide = 50 + 16 * math.sin(i * 0.7) + tall.abs() * 0.25;
        final p = Offset(x + math.cos(k) * wide, y + tall + math.sin(k) * 9);
        if (math.sin(k) > 0.2) {
          front.add(p);
        } else {
          (i.isEven ? gold : pale).add(p);
        }
      }
      c.dots(gold, _sandDark, glow: 0.3);
      c.dots(pale, const Color(0xFFA784EA), glow: 0.6);
      c.dots(front, _sandLight, glow: 0.6, size: 2);
    }
    // A clock on its way: the neck gathers light first.
    if (w.awake && freed < 0 && w.throwIn < Wraith.windUp) {
      final k = 1 - w.throwIn / Wraith.windUp;
      c.ellipse(x, y, 3 + k * 7, 3 + k * 7, const Color(0xFFFFF6BD), glow: 1);
      c.ring(x, y, 30 - k * 20, 30 - k * 20, const Color(0xFFFCC34A), glow: 1);
    }
  }

  final List<(double, double, double)> _trail = [];

  void _hero(PixelCanvas c, PixelAtlas a) {
    final h = engine.hero;
    if (engine.away > 0) {
      _trail.clear();
      return;
    }
    var frame = 0;
    final String name;
    if (engine.wraith.undone >= 0 && h.grounded) {
      name = 'hero_cheer';
      frame = (_time * 7).floor();
    } else if (h.dazed > 0) {
      name = 'hero_hurt';
    } else if (h.dashing > 0) {
      name = 'hero_dash';
      frame = (_time * 16).floor();
    } else if (!h.grounded) {
      name = h.vy < 30 ? 'hero_jump' : 'hero_fall';
      frame = (_time * 10).floor();
    } else if (h.vx.abs() > 14) {
      name = 'hero_run';
      frame = (h.x / 7).floor();
    } else if (h.landed < 0.16) {
      name = 'hero_land';
      frame = h.landed < 0.08 ? 0 : 1;
    } else {
      name = 'hero_idle';
      frame = (_time * 4).floor();
    }
    final flip = h.facing < 0;
    if (h.dashing > 0) {
      _trail.add((h.x, h.y, _time));
    }
    _trail.removeWhere((g) => _time - g.$3 > 0.2);
    for (final g in _trail) {
      c.sprite(
        a,
        'hero_dash',
        g.$1,
        g.$2,
        flip: flip,
        opacity: 0.12,
        flash: const Color(0xFF62AEE4),
        flashAmount: 0.8,
      );
    }
    final faint = h.safe > 0 && h.dazed <= 0 && (calm || (_time * 14) % 2 < 1);
    // Down with a plinth that gives under a wrong answer.
    var dip = 0.0;
    for (final r in engine.rooms) {
      if (r.wrong >= 0 && identical(h.on, r.plinths[r.wrong])) {
        dip = sunk(r, r.wrong);
      }
    }
    c.sprite(
      a,
      name,
      h.x,
      h.y + dip,
      frame: frame,
      flip: flip,
      opacity: faint ? 0.7 : 1,
      flash: const Color(0xFFFFFFFF),
      flashAmount: h.dazed > 0 && !calm ? 0.55 : 0,
    );
  }

  void _grit(PixelCanvas c) {
    if (_specks.isEmpty) return;
    final by = List.generate(_Grit.values.length, (_) => <Offset>[]);
    for (final s in _specks) {
      by[s.kind.index].add(Offset(s.x, s.y));
    }
    for (final k in _Grit.values) {
      c.dots(by[k.index], k.color, glow: k.glow, size: k.size);
    }
  }

  void _lights(PixelCanvas c, _Air air, Offset sun) {
    const flame = Color(0xFFFFB060);
    // The sun, from far off, so it rakes across every stone.
    c.light(sun.dx, sun.dy - 30, 900, air.sun, air.sunPower, height: 260);
    final flick = calm ? 0.0 : math.sin(_time * 9) * 0.08;
    for (final l in engine.lanterns) {
      if (!l.lit || l.x < camX - 110 || l.x > camX + _w + 110) continue;
      final pop = math.max(0.0, 1 - l.since * 1.2);
      c.light(
        l.x - camX,
        l.y - (l.great ? 46 : 26) - camY,
        (l.great ? 130 : 78) + pop * 60,
        flame,
        (l.great ? 1.9 : 1.4) + flick + pop * 1.6,
        height: 16,
      );
    }
    for (final p in engine.props) {
      if (p.kind == 'N' && _seen(p.x)) {
        c.light(p.x - camX, p.y - 6 - camY, 64, flame, 1.3 + flick, height: 12);
      }
    }
    final h = engine.hero;
    if (engine.away <= 0) {
      // Whoever carries the pages carries a little light too.
      c.light(
        h.x - camX,
        h.y - 16 - camY,
        54,
        const Color(0xFFFFE8C0),
        0.35,
        height: 26,
      );
    }
    for (final r in engine.rooms) {
      if (r.solved && _seen(r.tabletX)) {
        c.light(
          r.tabletX - camX,
          tabletY - camY + 30,
          120,
          const Color(0xFFFFD890),
          0.6,
          height: 24,
        );
      }
    }
    final w = engine.wraith;
    if (w.x < camX + _w + 160) {
      final gone = w.undone < 0 ? 0.0 : (w.undone / 2.6).clamp(0.0, 1.0);
      c.light(
        w.x - camX,
        Wraith.heart - camY,
        170 + 120 * gone,
        Color.lerp(const Color(0xFFC090FF), const Color(0xFFFFE0A0), gone)!,
        0.6 + gone * 1.2,
        height: 60,
      );
      for (final k in w.clocks) {
        c.light(
          k.x - camX,
          k.y - camY,
          40,
          const Color(0xFFFFD070),
          1,
          height: 10,
        );
      }
    }
  }
}
