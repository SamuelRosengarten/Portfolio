import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/palette.dart';
import 'dungeon_engine.dart';
import 'dungeon_map.dart';

/// A square mark centred on [c], [r] each way, on whole pixels.
Rect _block(Offset c, double r) => Rect.fromLTRB(
  (c.dx - r).roundToDouble(),
  (c.dy - r).roundToDouble(),
  (c.dx + r).roundToDouble(),
  (c.dy + r).roundToDouble(),
);

final Map<String, ui.Picture> _minimapBgCache = {};

/// The little map in the corner: what you have found, portals, and you.
class MinimapPainter extends CustomPainter {
  MinimapPainter({
    required this.engine,
    required this.palette,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final DungeonEngine engine;
  final AppPalette palette;

  ui.Picture _background(Size size) {
    final map = engine.map;
    final key =
        '${map.id}:${size.width.toInt()}x${size.height.toInt()}:${engine.discovered.length}:${engine.seenChambers.length}:${engine.chambersCleared}:${engine.exitActive}';
    final cached = _minimapBgCache[key];
    if (cached != null) return cached;
    if (_minimapBgCache.length >= 12) {
      _minimapBgCache.remove(_minimapBgCache.keys.first);
    }

    final rec = ui.PictureRecorder();
    final canvas = Canvas(rec);
    final s = size.width / map.width;
    final known = Paint()..color = const Color(0xFF4A4256);
    final unknown = Paint()..color = const Color(0xFF221E29);
    Rect area(Area a) => Rect.fromLTRB(
      a.left * s,
      a.top * s,
      (a.right + 1) * s,
      (a.bottom + 1) * s,
    );
    if (map.isHub) {
      for (final a in map.corridors) {
        canvas.drawRect(area(a), unknown);
      }
      for (final e in map.rooms.entries) {
        final r = area(e.value);
        final found = engine.discovered.contains(e.key);
        canvas.drawRect(r, found ? known : unknown);
        if (found) {
          final w = worldOfRoom(e.key);
          canvas.drawRect(
            r.deflate(0.5),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = (w != null ? palette.world(w) : const Color(0xFFB88A3E))
                  .withValues(alpha: 0.8),
          );
        }
      }
      for (final p in map.props) {
        if (!engine.discovered.contains(map.roomAt(p.at))) continue;
        final c = Offset((p.at.x + 0.5) * s, (p.at.y + 0.5) * s);
        switch (p.kind) {
          case PropKind.portal:
            canvas.drawRect(
              _block(c, s * 0.9),
              Paint()..color = palette.world(p.world!),
            );
          case PropKind.crystal:
            canvas.drawRect(_block(c, s * 0.8), Paint()..color = palette.pink);
          case PropKind.chest:
          case PropKind.sage:
            canvas.drawRect(
              _block(c, s * 0.55),
              Paint()..color = const Color(0xFFE8C27A),
            );
          case PropKind.brazier:
          case PropKind.pillar:
            break;
        }
      }
    } else {
      final color = palette.world(map.realm!);
      for (var y = 0; y < map.height; y++) {
        for (var x = 0; x < map.width; x++) {
          if (!map.isFloor(Cell(x, y))) continue;
          final ch = map.chamberAt(Cell(x, y));
          final seen = ch < 0
              ? engine.seenChambers.isNotEmpty
              : engine.seenChambers.contains(ch);
          canvas.drawRect(
            Rect.fromLTWH(x * s, y * s, s + 0.4, s + 0.4),
            seen ? known : unknown,
          );
        }
      }
      for (var i = 0; i < map.chambers.length; i++) {
        final r = area(map.chambers[i].area);
        final done = engine.chamberDone(i);
        canvas.drawRect(
          r.deflate(0.5),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = (done ? const Color(0xFF7BE0A8) : color).withValues(
              alpha: done || engine.seenChambers.contains(i) ? 0.9 : 0.35,
            ),
        );
      }
      final exit = map.exit;
      if (exit != null) {
        canvas.drawRect(
          _block(Offset((exit.at.x + 0.5) * s, (exit.at.y + 0.5) * s), s * 0.9),
          Paint()..color = engine.exitActive ? color : const Color(0xFF6B6577),
        );
      }
    }
    return _minimapBgCache[key] = rec.endRecording();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final map = engine.map;
    final s = size.width / map.width;
    canvas.drawPicture(_background(size));

    final pp = engine.player;
    final pc = Offset(pp.x * s, (pp.y - 0.4) * s);
    final pulse = engine.motion ? 0.5 + 0.5 * math.sin(engine.time * 5) : 1.0;
    canvas.drawRect(
      _block(pc, s * (1.2 + pulse * 0.6)),
      Paint()..color = Colors.white.withValues(alpha: 0.25),
    );
    canvas.drawRect(_block(pc, s * 0.9), Paint()..color = Colors.white);
    for (final e in engine.enemies) {
      if (!e.alive || e.passive || e.dummy) continue;
      canvas.drawRect(
        _block(Offset(e.x * s, (e.y - 0.3) * s), s * (e.boss ? 1.1 : 0.6)),
        Paint()..color = const Color(0xFFFF5470),
      );
    }
  }

  @override
  bool shouldRepaint(MinimapPainter old) => old.engine != engine;
}
