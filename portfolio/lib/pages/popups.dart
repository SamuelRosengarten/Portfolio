import 'package:flutter/material.dart';

import '../dungeon/dungeon_view.dart' show ReturnToDungeon;
import '../i18n/strings.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';

/// Opens [child] in a framed window over the game, and completes when it is
/// closed. The window scrolls on its own, shows [accent] on its frame, and
/// anything inside that asks to go "back to the dungeon" just closes it.
Future<T?> showGameWindow<T>(
  BuildContext context, {
  required Widget child,
  required Color accent,
  required String label,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: label,
    barrierColor: const Color(0xCC050308),
    transitionDuration: reduceMotion(context)
        ? Duration.zero
        : const Duration(milliseconds: 260),
    pageBuilder: (dialogContext, _, _) =>
        _GameWindow(accent: accent, label: label, child: child),
    transitionBuilder: (context, anim, _, page) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: 0.94, end: 1.0).animate(curved),
          child: page,
        ),
      );
    },
  );
}

class _GameWindow extends StatelessWidget {
  const _GameWindow({
    required this.accent,
    required this.label,
    required this.child,
  });

  final Color accent;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final size = MediaQuery.sizeOf(context);
    final phone = isPhone(context);
    final margin = phone ? 8.0 : 28.0;
    final height = size.height - margin * 2;
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: kMaxContentWidth + 120,
            maxHeight: height,
          ),
          child: Padding(
            padding: EdgeInsets.all(margin),
            child: Semantics(
              scopesRoute: true,
              explicitChildNodes: true,
              namesRoute: true,
              label: label,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: PixelBox(
                  fill: p.bg,
                  trim: accent,
                  block: 3,
                  lift: 3,
                ),
                child: ClipRect(
                  child: Material(
                    color: Colors.transparent,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ViewportHeight(
                            height: height,
                            child: ReturnToDungeon(
                              onReturn: () => Navigator.of(context).pop(),
                              child: SingleChildScrollView(child: child),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 10,
                          right: 10,
                          child: Tooltip(
                            message: s.dungeonCloseDialog,
                            child: InkWell(
                              onTap: () => Navigator.of(context).pop(),
                              child: Container(
                                padding: const EdgeInsets.all(9),
                                decoration: PixelBox(
                                  fill: p.panel,
                                  trim: accent,
                                  lift: 0,
                                ),
                                child: Icon(
                                  Icons.close_sharp,
                                  size: 22,
                                  color: p.ink,
                                  semanticLabel: s.dungeonCloseDialog,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
