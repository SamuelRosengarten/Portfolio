import 'dart:ui' as ui;

import 'world_shade.dart' show ShadeNews;

/// The portal shader, with one instance per portal on screen: a draw is
/// rasterized after all of them have been recorded, so they cannot share.
class PortalShade {
  PortalShade._();

  static ui.FragmentProgram? _program;
  static bool _tried = false;
  static final Map<String, ui.FragmentShader> _made = {};
  static final Map<String, ui.Image> _bound = {};

  /// Fills a circle of [radius] at [center] with the view through a portal.
  /// Answers false while the shader is loading or unavailable.
  static bool paint(
    ui.Canvas canvas, {
    required String id,
    required ui.Offset center,
    required double radius,
    required ui.Image? picture,
    required ui.Image? noise,
    required ui.Color color,
    required double power,
    required double time,
  }) {
    if (!_tried) {
      _tried = true;
      ui.FragmentProgram.fromAsset('shaders/portal.frag').then((p) {
        _program = p;
        ShadeNews.instance.ring();
      }, onError: (Object _) {});
    }
    final program = _program;
    if (program == null || picture == null || noise == null) return false;
    final sh = _made[id] ??= program.fragmentShader();
    if (!identical(_bound[id], picture)) {
      _bound[id] = picture;
      sh
        ..setImageSampler(0, picture, filterQuality: ui.FilterQuality.medium)
        ..setImageSampler(1, noise, filterQuality: ui.FilterQuality.low);
    }
    sh
      ..setFloat(0, radius * 2)
      ..setFloat(1, time % 3600)
      ..setFloat(2, color.r)
      ..setFloat(3, color.g)
      ..setFloat(4, color.b)
      ..setFloat(5, power)
      ..setFloat(6, picture.width.toDouble())
      ..setFloat(7, picture.height.toDouble());
    canvas.save();
    canvas.translate(center.dx - radius, center.dy - radius);
    canvas.drawRect(
      ui.Rect.fromLTWH(0, 0, radius * 2, radius * 2),
      ui.Paint()..shader = sh,
    );
    canvas.restore();
    return true;
  }
}
