/// Textured effects: sword streaks, rings, runes, glows and flames, drawn
/// from the pictures `tools/make_vfx.py` makes.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

/// The effect pictures, by file name. Anything not loaded yet simply does
/// not draw.
class Vfx {
  static const names = [
    'slash',
    'slash_core',
    'ring',
    'rune',
    'glow',
    'smoke',
    'flame',
    'blood',
    'scorch',
    'macro',
  ];

  final Map<String, ui.Image> images = {};
  final Map<String, ui.Shader> _shaders = {};

  bool has(String name) => images.containsKey(name);

  ui.Shader _shader(String name) => _shaders[name] ??= ui.ImageShader(
    images[name]!,
    ui.TileMode.clamp,
    ui.TileMode.clamp,
    Float64List.fromList(const [
      1,
      0,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      0,
      1,
    ]),
    filterQuality: ui.FilterQuality.medium,
  );

  /// Draws [name] centred on [at], [width] by [height], tinted [color].
  /// [turn] spins the picture before it is squashed, so a circle painted on
  /// the floor keeps its perspective while it rotates.
  void stamp(
    ui.Canvas canvas,
    String name,
    ui.Offset at,
    double width,
    double height,
    ui.Color color, {
    double alpha = 1,
    double turn = 0,
    ui.BlendMode blend = ui.BlendMode.plus,
    ui.Rect? source,
  }) {
    final img = images[name];
    if (img == null || alpha <= 0.004 || width <= 0 || height <= 0) return;
    final src =
        source ??
        ui.Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(1, height / width);
    if (turn != 0) canvas.rotate(turn);
    canvas.drawImageRect(
      img,
      src,
      ui.Rect.fromCenter(center: ui.Offset.zero, width: width, height: width),
      ui.Paint()
        ..blendMode = blend
        ..filterQuality = ui.FilterQuality.medium
        ..colorFilter = ui.ColorFilter.mode(
          color.withValues(alpha: alpha.clamp(0.0, 1.0)),
          ui.BlendMode.modulate,
        ),
    );
    canvas.restore();
  }

  /// A strip of the streak picture between matching points of two edges.
  /// The picture's left (tail) is at the first pair and its bright outer
  /// edge follows [outer].
  void strip(
    ui.Canvas canvas,
    String name,
    List<ui.Offset> outer,
    List<ui.Offset> inner,
    ui.Color color, {
    double alpha = 1,
    ui.BlendMode blend = ui.BlendMode.plus,
  }) {
    final img = images[name];
    if (img == null || alpha <= 0.004 || outer.length < 2) return;
    final w = img.width - 1.0;
    final h = img.height - 1.0;
    final points = <ui.Offset>[];
    final coords = <ui.Offset>[];
    for (var i = 0; i < outer.length; i++) {
      final u = w * i / (outer.length - 1);
      points
        ..add(outer[i])
        ..add(inner[i]);
      coords
        ..add(ui.Offset(u, 0))
        ..add(ui.Offset(u, h));
    }
    final tint = color.withValues(alpha: alpha.clamp(0.0, 1.0));
    canvas.drawVertices(
      ui.Vertices(
        ui.VertexMode.triangleStrip,
        points,
        textureCoordinates: coords,
        colors: List.filled(points.length, tint),
      ),
      ui.BlendMode.modulate,
      ui.Paint()
        ..blendMode = blend
        ..shader = _shader(name),
    );
  }

  /// A sword's arc from angle [from] to [to] around [c], flattened by
  /// [squash] to lie in the floor's perspective.
  void arc(
    ui.Canvas canvas,
    ui.Offset c,
    double outer,
    double inner,
    double from,
    double to,
    ui.Color color, {
    double alpha = 1,
    double squash = 0.75,
  }) {
    if ((to - from).abs() < 0.02) return;
    const steps = 20;
    List<ui.Offset> ring(double r) => [
      for (var i = 0; i <= steps; i++)
        c +
            ui.Offset(
              math.cos(from + (to - from) * i / steps) * r,
              math.sin(from + (to - from) * i / steps) * r * squash,
            ),
    ];
    final edge = ring(outer);
    final back = ring(inner);
    strip(canvas, 'slash', edge, back, color, alpha: alpha);
    strip(canvas, 'slash', edge, back, color, alpha: alpha * 0.6);
    strip(
      canvas,
      'slash_core',
      edge,
      back,
      const ui.Color(0xFFFFFFFF),
      alpha: alpha,
    );
  }

  /// A straight streak whose bright head is at [to], [width] wide.
  void beam(
    ui.Canvas canvas,
    ui.Offset from,
    ui.Offset to,
    double width,
    ui.Color color, {
    double alpha = 1,
  }) {
    final d = to - from;
    if (d.distance < 1) return;
    final n = ui.Offset(-d.dy, d.dx) / d.distance * (width / 2);
    final mid = [from, ui.Offset.lerp(from, to, 0.5)!, to];
    for (final side in [n, -n]) {
      // The picture's bright line sits just inside its outer edge, so the
      // centre of the beam is that edge.
      final out = [for (final p in mid) p];
      final back = [for (final p in mid) p + side];
      strip(canvas, 'slash', out, back, color, alpha: alpha);
      strip(
        canvas,
        'slash_core',
        out,
        back,
        const ui.Color(0xFFFFFFFF),
        alpha: alpha * 0.9,
      );
    }
  }

  static const _flameFrames = 16;

  /// One frame of the looping flame, standing on [foot] and [height] tall.
  void flame(ui.Canvas canvas, ui.Offset foot, double height, double time) {
    final img = images['flame'];
    if (img == null) return;
    final frame = (time * 18).floor() % _flameFrames;
    final fw = img.width / (_flameFrames / 2);
    final fh = img.height / 2;
    final width = height * fw / fh;
    canvas.drawImageRect(
      img,
      ui.Rect.fromLTWH(
        fw * (frame % (_flameFrames ~/ 2)),
        fh * (frame ~/ (_flameFrames ~/ 2)),
        fw,
        fh,
      ),
      ui.Rect.fromLTWH(foot.dx - width / 2, foot.dy - height, width, height),
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
  }
}
