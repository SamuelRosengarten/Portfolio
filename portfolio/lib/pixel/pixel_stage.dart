import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import 'pixel_atlas.dart';
import 'pixel_canvas.dart';

export 'pixel_atlas.dart';
export 'pixel_canvas.dart';

/// What drifts through the air in front of the scene.
enum Weather { none, data, dust, snow, embers }

/// Which colour table the lens grades the scene with.
enum Grade { neutral, hub, synapse, centuries, canada, alef }

/// A level's own light and walls, for scenes that have them: pictures with
/// some samples to a tile, covering the whole map.
class LevelMaps {
  const LevelMaps({
    required this.light,
    required this.lean,
    required this.field,
    required this.tiles,
    required this.camera,
    required this.tile,
  });

  final ui.Image light;
  final ui.Image lean;
  final ui.Image field;

  /// The map's size, and the tile at the stage's top left corner.
  final Size tiles;
  final Offset camera;

  /// Pixels to a tile.
  final double tile;
}

/// How one frame is lit and filmed. A painter answers with one of these.
class PixelMood {
  const PixelMood({
    this.ambient = const Color(0xFF6A6A86),
    this.ambientPower = 1,
    this.grade = Grade.neutral,
    this.level,
    this.wet = 0,
    this.fog = const Color(0xFF38405C),
    this.fogDensity = 0,
    this.fogTop = 0,
    this.weather = Weather.none,
    this.weatherAmount = 1,
    this.bloom = 0.9,
    this.depthOfField = 0.6,
    this.focus = 0.52,
    this.focusHeight = 0.26,
    this.fringe = 0.6,
    this.vignette = 0.5,
    this.sun,
    this.shafts = 0,
    this.flare = 0,
    this.exposure = 1,
    this.haze = 0,
    this.hurt = 0,
    this.flash = 0,
    this.flashColor = const Color(0xFFFFFFFF),
    this.scroll = Offset.zero,
    this.camera = Offset.zero,
    this.time = 0,
  });

  /// The light everywhere, before any lamp.
  final Color ambient;
  final double ambientPower;
  final Grade grade;
  final LevelMaps? level;

  /// How strongly puddles and ice reflect, 0 to 1.
  final double wet;

  final Color fog;

  /// 0 none to 1 thick. [fogTop] keeps it below that share of the height.
  final double fogDensity;
  final double fogTop;

  final Weather weather;
  final double weatherAmount;

  final double bloom;

  /// How far the top and bottom of the picture fall out of focus. The band
  /// in focus is [focusHeight] either side of [focus], as shares of height.
  final double depthOfField;
  final double focus;
  final double focusHeight;

  /// Colour fringes toward the corners, in stage pixels.
  final double fringe;
  final double vignette;

  /// Where the shafts of light and lens flares come from, in stage pixels.
  final Offset? sun;
  final double shafts;
  final double flare;

  final double exposure;

  /// Heat haze, in pixels of sway.
  final double haze;

  /// The red edge when the player is hurt, and a full-screen flash.
  final double hurt;
  final double flash;
  final Color flashColor;

  /// The part of a pixel the camera is past a whole one, 0 to 1 each way.
  /// The stage is drawn with its camera on a whole pixel, and slid by this,
  /// so it scrolls smoothly.
  final Offset scroll;

  /// Where the camera is, in stage pixels, so fog and snow stay put.
  final Offset camera;
  final double time;
}

/// Draws one frame on [c] and says how it is lit.
typedef PixelPaint = PixelMood Function(PixelCanvas c);

/// How a stage fits its widget: how many device pixels each of its pixels
/// takes (always a whole number) and how many of them there are.
class StageFit {
  StageFit._(this.zoom, this.width, this.height, this.pixel);

  /// Fits a stage about [rows] pixels tall into [view], and at least
  /// [columns] wide if that is given.
  factory StageFit(
    Size view,
    double devicePixels, {
    double rows = 216,
    double columns = 0,
  }) {
    final dw = view.width * devicePixels;
    final dh = view.height * devicePixels;
    var zoom = (dh / rows).round();
    if (columns > 0) zoom = math.min(zoom, (dw / columns).floor());
    return StageFit.zoomed(view, devicePixels, zoom);
  }

  /// A stage whose pixels take exactly [zoom] device pixels each.
  factory StageFit.zoomed(Size view, double devicePixels, int zoom) {
    zoom = math.max(1, zoom);
    final dw = view.width * devicePixels;
    final dh = view.height * devicePixels;
    return StageFit._(
      zoom,
      // One more each way, for the part pixel it slides by.
      (dw / zoom).ceil() + 1,
      (dh / zoom).ceil() + 1,
      zoom / devicePixels,
    );
  }

  final int zoom;
  final int width;
  final int height;

  /// A stage pixel's size in logical pixels.
  final double pixel;

  /// From a point in the widget to one on the stage.
  Offset toStage(Offset local) => local / pixel;
}

/// The pixel stage's shaders and the pictures they need. They load once, in
/// the background; until then, and wherever shaders do not run, the stage is
/// shown unlit.
class StageShaders extends ChangeNotifier {
  StageShaders._();

  static final StageShaders instance = StageShaders._();

  static const int maxLights = 24;

  ui.FragmentShader? _light;

  /// Two, used in turn, so a frame still on its way to the screen is never
  /// written over.
  List<ui.FragmentShader>? _lens;
  int _turn = 0;
  ui.Image? _table;
  ui.Image? _blank;
  bool _tried = false;

  /// For tests: show the stage unlit.
  static bool enabled = true;

  /// False on a machine that cannot keep up, which leaves out the costlier
  /// lens effects.
  static bool fine = true;
  static double _slow = 0;

  /// Told how long each frame took. A machine that stays under forty frames
  /// a second for two seconds gets the plainer lens for good.
  static void pace(double dt) {
    if (!fine || !instance.ready) return;
    _slow = dt > 1 / 38 ? _slow + dt : math.max(0, _slow - dt * 2);
    if (_slow > 2) fine = false;
  }

  bool get ready =>
      enabled &&
      _light != null &&
      _lens != null &&
      _table != null &&
      _blank != null;

  /// Asks every stage for another frame: something it needed has arrived.
  void notify() => notifyListeners();

  Future<void> load() async {
    if (_tried) return;
    _tried = true;
    try {
      final (light, lens, table) = await (
        ui.FragmentProgram.fromAsset('shaders/pixel_light.frag'),
        ui.FragmentProgram.fromAsset('shaders/pixel_lens.frag'),
        loadPixels('assets/pixel/tables.webp'),
      ).wait;
      final rec = ui.PictureRecorder();
      ui.Canvas(rec).drawRect(
        const Rect.fromLTWH(0, 0, 1, 1),
        ui.Paint()..color = const Color(0xFF000000),
      );
      _blank = await rec.endRecording().toImage(1, 1);
      _table = table;
      _light = light.fragmentShader();
      _lens = [lens.fragmentShader(), lens.fragmentShader()];
      notifyListeners();
    } catch (_) {
      // The unlit stage it is.
    }
  }

  static double _lin(double v) => v * v;

  /// The stage lit, over its own glow. The caller disposes it.
  ui.Image light(ui.Image stage, PixelCanvas c, PixelMood m) {
    final sh = _light!;
    final w = c.width.toDouble();
    final h = c.height.toDouble();
    var i = 0;
    void put(double v) => sh.setFloat(i++, v);
    put(w);
    put(h);
    put(m.time % 3600);
    put(_lin(m.ambient.r) * m.ambientPower);
    put(_lin(m.ambient.g) * m.ambientPower);
    put(_lin(m.ambient.b) * m.ambientPower);
    put(m.wet);
    final level = m.level;
    put(level?.camera.dx ?? 0);
    put(level?.camera.dy ?? 0);
    put(level?.tile ?? 16);
    put(level == null ? 0 : 1);
    put(level?.tiles.width ?? 1);
    put(level?.tiles.height ?? 1);
    final lights = [
      for (final l in c.lights)
        if (l.x > -l.radius &&
            l.y > -l.radius &&
            l.x < w + l.radius &&
            l.y < h + l.radius)
          l,
    ];
    if (lights.length > maxLights) {
      final mid = Offset(w / 2, h / 2);
      double far(PixelLight l) => (Offset(l.x, l.y) - mid).distanceSquared;
      lights.sort((a, b) => far(a).compareTo(far(b)));
    }
    final n = math.min(lights.length, maxLights);
    put(n.toDouble());
    for (var k = 0; k < maxLights; k++) {
      final l = k < n ? lights[k] : null;
      put(l?.x ?? 0);
      put(l?.y ?? 0);
      put(l == null ? 1 : math.max(1, l.radius));
      put(l?.height ?? 1);
    }
    for (var k = 0; k < maxLights; k++) {
      final l = k < n ? lights[k] : null;
      put(l == null ? 0 : _lin(l.color.r) * l.power);
      put(l == null ? 0 : _lin(l.color.g) * l.power);
      put(l == null ? 0 : _lin(l.color.b) * l.power);
      put(l != null && l.shadows ? 1 : 0);
    }
    sh.setImageSampler(0, stage);
    for (final (slot, image) in [
      (1, level?.light),
      (2, level?.lean),
      (3, level?.field),
    ]) {
      sh.setImageSampler(
        slot,
        image ?? _blank!,
        filterQuality: ui.FilterQuality.low,
      );
    }
    final rec = ui.PictureRecorder();
    ui.Canvas(rec)
        .drawRect(Rect.fromLTWH(0, 0, w, h * 2), ui.Paint()..shader = sh);
    final pic = rec.endRecording();
    final out = pic.toImageSync(c.width, c.height * 2);
    pic.dispose();
    return out;
  }

  /// Films [lit] onto [canvas].
  void film(
    Canvas canvas,
    Size view,
    ui.Image lit,
    PixelCanvas c,
    PixelMood m,
    StageFit fit,
  ) {
    final sh = _lens![_turn ^= 1];
    var i = 0;
    void put(double v) => sh.setFloat(i++, v);
    void rgb(Color k, double a) {
      put(k.r);
      put(k.g);
      put(k.b);
      put(a);
    }

    put(view.width);
    put(view.height);
    put(c.width.toDouble());
    put(c.height.toDouble());
    put(1 / fit.pixel);
    put(m.scroll.dx);
    put(m.scroll.dy);
    put(0);
    put(m.time % 3600);
    put(m.bloom);
    put(fine ? m.depthOfField : 0);
    put(fine ? m.fringe : 0);
    put(m.vignette);
    put(m.focus);
    put(m.focusHeight);
    put(m.hurt.clamp(0, 1));
    put(m.flash.clamp(0, 1));
    final sun = m.sun;
    put(sun?.dx ?? 0);
    put(sun?.dy ?? 0);
    put(sun == null || !fine ? 0 : m.shafts);
    put(fine ? m.flare : 0);
    rgb(m.fog, m.fogDensity);
    put(m.weather.index.toDouble());
    put(m.weather == Weather.none ? 0 : m.weatherAmount);
    put(m.fogTop);
    put(m.grade.index.toDouble());
    put(m.camera.dx);
    put(m.camera.dy);
    put(0);
    put(m.exposure);
    put(m.haze);
    put(0);
    rgb(m.flashColor, 1);
    sh.setImageSampler(0, lit, filterQuality: ui.FilterQuality.low);
    sh.setImageSampler(1, _table!, filterQuality: ui.FilterQuality.low);
    canvas.drawRect(Offset.zero & view, ui.Paint()..shader = sh);
  }
}

/// Draws a frame of a pixel scene into [size] on [canvas]: the scene at its
/// own small size, lit, then filmed at the screen's.
void paintStage(Canvas canvas, Size size, StageFit fit, PixelPaint paint) {
  if (size.isEmpty) return;
  final c = PixelCanvas(fit.width, fit.height);
  final mood = paint(c);
  final pic = c.finish();
  final stage = pic.toImageSync(fit.width, fit.height * 2);
  pic.dispose();
  canvas.save();
  canvas.clipRect(Offset.zero & size, doAntiAlias: false);
  final shaders = StageShaders.instance;
  if (shaders.ready) {
    final lit = shaders.light(stage, c, mood);
    shaders.film(canvas, size, lit, c, mood, fit);
    lit.dispose();
  } else {
    canvas.drawImageRect(
      stage,
      Rect.fromLTWH(0, 0, c.width.toDouble(), c.height.toDouble()),
      Rect.fromLTWH(
        -mood.scroll.dx * fit.pixel,
        -mood.scroll.dy * fit.pixel,
        c.width * fit.pixel,
        c.height * fit.pixel,
      ),
      ui.Paint()..filterQuality = ui.FilterQuality.none,
    );
  }
  canvas.restore();
  stage.dispose();
}

/// A widget filled with a pixel scene. [paint] is called every time
/// [repaint] fires, and once whenever art or shaders arrive.
class PixelStage extends StatefulWidget {
  const PixelStage({
    super.key,
    required this.paint,
    required this.repaint,
    this.rows = 216,
    this.columns = 0,
    this.zoom,
  });

  final PixelPaint paint;
  final Listenable repaint;

  /// Device pixels to a stage pixel, for a scene that works that out itself.
  final int? zoom;

  /// About how many pixels tall the scene is, and the fewest it may be wide.
  final double rows;
  final double columns;

  /// The fit a stage of this size gets, for turning pointer positions into
  /// stage pixels.
  static StageFit fitOf(
    BuildContext context,
    Size view, {
    double rows = 216,
    double columns = 0,
  }) => StageFit(
    view,
    MediaQuery.devicePixelRatioOf(context),
    rows: rows,
    columns: columns,
  );

  @override
  State<PixelStage> createState() => _PixelStageState();
}

class _PixelStageState extends State<PixelStage> {
  @override
  void initState() {
    super.initState();
    unawaited(StageShaders.instance.load());
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      isComplex: true,
      willChange: true,
      painter: _StagePainter(
        widget.paint,
        MediaQuery.devicePixelRatioOf(context),
        widget.rows,
        widget.columns,
        widget.zoom,
        Listenable.merge([widget.repaint, StageShaders.instance]),
      ),
      child: const SizedBox.expand(),
    ),
  );
}

class _StagePainter extends CustomPainter {
  _StagePainter(
    this.scene,
    this.devicePixels,
    this.rows,
    this.columns,
    this.zoom,
    Listenable repaint,
  ) : super(repaint: repaint);

  final PixelPaint scene;
  final double devicePixels;
  final double rows;
  final double columns;
  final int? zoom;

  @override
  void paint(Canvas canvas, Size size) => paintStage(
    canvas,
    size,
    zoom == null
        ? StageFit(size, devicePixels, rows: rows, columns: columns)
        : StageFit.zoomed(size, devicePixels, zoom!),
    scene,
  );

  @override
  bool shouldRepaint(_StagePainter old) => true;
}

/// One picture from an atlas as a widget, for readouts and menus. Each of its
/// pixels is [scale] logical pixels, and stays square.
class AtlasPicture extends StatefulWidget {
  const AtlasPicture(
    this.atlas,
    this.name, {
    super.key,
    this.scale = 2,
    this.frame = 0,
  });

  final String atlas;
  final String name;
  final double scale;
  final int frame;

  @override
  State<AtlasPicture> createState() => _AtlasPictureState();
}

class _AtlasPictureState extends State<AtlasPicture> {
  void _arrived() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final art = PixelAtlas.get(widget.atlas, onReady: _arrived);
    final s = art?[widget.name];
    if (art == null || s == null) {
      return SizedBox.square(dimension: 16 * widget.scale);
    }
    return CustomPaint(
      size: s.src.size * widget.scale,
      painter: _AtlasPainter(art, s, widget.frame),
    );
  }
}

class _AtlasPainter extends CustomPainter {
  const _AtlasPainter(this.art, this.sprite, this.frame);

  final PixelAtlas art;
  final PixelSprite sprite;
  final int frame;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawImageRect(
    art.image,
    sprite.src.translate(sprite.src.width * (frame % sprite.frames), 0),
    Offset.zero & size,
    ui.Paint()..filterQuality = ui.FilterQuality.none,
  );

  @override
  bool shouldRepaint(_AtlasPainter old) =>
      old.art != art || old.sprite != sprite || old.frame != frame;
}
