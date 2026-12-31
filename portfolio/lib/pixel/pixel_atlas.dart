/// Pixel art loaded from `assets/pixel`: pictures with their colours in the
/// top half and, under them, the surface the light falls on. Made by the
/// scripts in `tools/pixel`.
library;

import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

/// One named picture in an atlas, with its frames side by side.
class PixelSprite {
  const PixelSprite(this.src, this.frames, this.pivot);

  /// The first frame, in atlas pixels.
  final ui.Rect src;
  final int frames;

  /// The point that stands on the spot it is drawn at.
  final ui.Offset pivot;
}

class PixelAtlas {
  PixelAtlas(this.image, this.sprites);

  final ui.Image image;
  final Map<String, PixelSprite> sprites;

  PixelSprite? operator [](String name) => sprites[name];

  static final Map<String, Future<PixelAtlas?>> _loading = {};
  static final Map<String, PixelAtlas> _ready = {};

  /// The atlas called [name], or null until it has arrived. Asking for it is
  /// what starts it loading; [onReady] is called once it is there.
  static PixelAtlas? get(String name, {ui.VoidCallback? onReady}) {
    final have = _ready[name];
    if (have != null) return have;
    final f = _loading.putIfAbsent(name, () => _load(name));
    if (onReady != null) f.then((_) => onReady());
    return null;
  }

  /// The same, to wait for.
  static Future<PixelAtlas?> load(String name) =>
      _loading.putIfAbsent(name, () => _load(name));

  static Future<PixelAtlas?> _load(String name) async {
    try {
      final (image, text) = await (
        loadPixels('assets/pixel/$name.webp'),
        rootBundle.loadString('assets/pixel/$name.json'),
      ).wait;
      final meta = jsonDecode(text) as Map<String, dynamic>;
      return _ready[name] = PixelAtlas(image, {
        for (final e in meta.entries) e.key: _sprite(e.value),
      });
    } catch (_) {
      return null;
    }
  }

  static PixelSprite _sprite(dynamic m) {
    final at = (m['at'] as List).cast<num>();
    final pivot = (m['pivot'] as List).cast<num>();
    return PixelSprite(
      ui.Rect.fromLTWH(
        at[0].toDouble(),
        at[1].toDouble(),
        at[2].toDouble(),
        at[3].toDouble(),
      ),
      m['frames'] as int,
      ui.Offset(pivot[0].toDouble(), pivot[1].toDouble()),
    );
  }
}

/// Decodes one picture from the bundle.
Future<ui.Image> loadPixels(String asset) async {
  final data = await rootBundle.load(asset);
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
  return (await codec.getNextFrame()).image;
}
