import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../game/game_state.dart';
import '../i18n/strings.dart';
import '../pages/about_section.dart' show kInventory;
import '../theme/palette.dart';
import '../widgets/arcade.dart';
import 'dungeon_engine.dart';
import 'dungeon_map.dart';
import 'dungeon_painter.dart';

/// Lets a world section send the visitor back into the dungeon. `Home`
/// provides it.
class ReturnToDungeon extends InheritedWidget {
  const ReturnToDungeon({
    super.key,
    required this.onReturn,
    required super.child,
  });

  final VoidCallback onReturn;

  static VoidCallback? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ReturnToDungeon>()?.onReturn;

  @override
  bool updateShouldNotify(ReturnToDungeon oldWidget) => false;
}

/// The dungeon is always lit like night, so its HUD always uses the Night
/// colours, whatever the page theme.
const _hud = AppPalette(dark: true);

class _Frame extends ChangeNotifier {
  void ping() => notifyListeners();
}

/// What the dialogue box is showing.
class _Talk {
  _Talk({
    required this.name,
    required this.lines,
    this.loot = false,
    this.portrait,
  });

  final String name;
  final List<String> lines;
  final bool loot;
  final String? portrait;
  int page = 0;
}

/// The playable dungeon: a knight you walk around a hub of rooms, with a
/// portal to each project, a sage who tells you about Samuel, a chest with
/// his tools, bugs to squash and coins to pick up. Walking into the save
/// crystal goes to the contact section.
///
/// Under it, a row of plain buttons reaches every project without playing.
class DungeonSection extends StatefulWidget {
  const DungeonSection({
    super.key,
    required this.focusNode,
    required this.onEnterWorld,
    required this.onSave,
  });

  final FocusNode focusNode;
  final ValueChanged<World> onEnterWorld;
  final VoidCallback onSave;

  @override
  State<DungeonSection> createState() => DungeonSectionState();
}

class DungeonSectionState extends State<DungeonSection>
    with SingleTickerProviderStateMixin {
  final DungeonEngine engine = DungeonEngine();
  final DungeonArt _art = DungeonArt();
  late final Ticker _ticker = createTicker(_tick);
  final _frame = _Frame();
  Duration? _last;

  bool _visible = false;
  ScrollPosition? _scroll;
  bool _focused = false;

  _Talk? _talk;
  double _talkStart = 0;

  Color? _flash;
  double _flashT = 0;
  VoidCallback? _afterFlash;

  Room _room = Room.hall;
  double _roomAt = -10;

  Size _view = Size.zero;
  double _tile = 64;

  /// For tests: the player's tile.
  @visibleForTesting
  Cell get playerCell => engine.player.cell;

  @override
  void initState() {
    super.initState();
    engine
      ..onBump = _onBump
      ..onCoin = _onCoin;
    widget.focusNode.addListener(_onFocus);
    _loadArt();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    engine.motion = !reduceMotion(context);
    final pos = Scrollable.maybeOf(context)?.position;
    if (pos != _scroll) {
      _scroll?.removeListener(_checkVisible);
      _scroll = pos;
      _scroll?.addListener(_checkVisible);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkVisible());
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    _scroll?.removeListener(_checkVisible);
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (!mounted) return;
    setState(() => _focused = widget.focusNode.hasFocus);
    if (!_focused) {
      for (final d in Dir.values) {
        engine.release(d);
      }
    }
  }

  Future<void> _loadArt() async {
    Future<ui.Image?> load(String asset) async {
      try {
        final data = await rootBundle.load(asset);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        return (await codec.getNextFrame()).image;
      } catch (_) {
        return null;
      }
    }

    final results = await Future.wait([
      load('assets/worlds/alef_hero.webp'),
      load('assets/dungeon/sage.webp'),
      load('assets/dungeon/bug.webp'),
      load('assets/dungeon/wisp.webp'),
      load('assets/worlds/synapse_today.webp'),
      load('assets/shared_centuries/rome.webp'),
      load('assets/worlds/canada_rockies.webp'),
      load('assets/worlds/alef_caves.webp'),
    ]);
    if (!mounted) return;
    _art
      ..hero = results[0]
      ..sage = results[1]
      ..bug = results[2]
      ..wisp = results[3];
    for (final (i, w) in World.values.indexed) {
      final img = results[4 + i];
      if (img != null) _art.portals[w] = img;
    }
    _frame.ping();
  }

  // Running ---------------------------------------------------------------------

  void _checkVisible() {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final screen = MediaQuery.sizeOf(context).height;
    final visible = top < screen && top + box.size.height > 0;
    if (visible == _visible) return;
    _visible = visible;
    if (visible) {
      _wake();
    } else {
      _ticker.stop();
      _last = null;
    }
  }

  void _wake() {
    if (!_visible || _ticker.isActive) return;
    _last = null;
    _ticker.start();
  }

  Size get _viewTiles => Size(_view.width / _tile, _view.height / _tile);

  void _tick(Duration elapsed) {
    final dt = _last == null
        ? 1 / 60
        : ((elapsed - _last!).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    final vt = _viewTiles;
    engine.tick(
      dt,
      Rect.fromLTWH(engine.camera.dx, engine.camera.dy, vt.width, vt.height),
    );
    engine.follow(vt, dt);

    final room = engine.room;
    if (room != Room.corridor && room != _room) {
      _room = room;
      _roomAt = engine.time;
      setState(() {});
    }

    if (_flash != null) {
      _flashT += dt;
      if (_flashT >= 0.3 && _afterFlash != null) {
        final after = _afterFlash!;
        _afterFlash = null;
        after();
      }
      if (_flashT > 0.75) setState(() => _flash = null);
    }
    _frame.ping();

    if (!engine.motion && !engine.busy && _flash == null) {
      _ticker.stop();
      _last = null;
    }
  }

  void _flashThen(Color color, VoidCallback then) {
    if (!engine.motion) {
      then();
      return;
    }
    setState(() {
      _flash = color;
      _flashT = 0;
      _afterFlash = then;
    });
    _wake();
  }

  // Game events -----------------------------------------------------------------

  void _onBump(Bump bump) {
    switch (bump) {
      case UsedProp(:final prop):
        _use(prop);
      case SquashedBug():
        final game = GameScope.read(context);
        game.addBonus(25);
        if (engine.bugsSquashed == engine.bugsTotal) {
          game.unlock(Achievement.debugger);
        }
        HapticFeedback.mediumImpact();
        setState(() {});
      case HitWall():
      case Moved():
        break;
    }
  }

  void _onCoin() {
    final game = GameScope.read(context);
    game.addBonus(10);
    if (engine.coins.isEmpty) game.unlock(Achievement.treasure);
    setState(() {});
  }

  void _use(Prop prop) {
    final p = _hud;
    final s = stringsOf(context);
    switch (prop.kind) {
      case PropKind.portal:
        final w = prop.world!;
        engine.celebrate(prop.at, p.world(w));
        _flashThen(p.world(w), () => widget.onEnterWorld(w));
      case PropKind.crystal:
        engine.celebrate(prop.at, p.pink);
        _flashThen(p.pink, widget.onSave);
      case PropKind.sage:
        _openTalk(
          _Talk(
            name: s.sageName,
            lines: s.sageLines,
            portrait: 'assets/dungeon/sage.webp',
          ),
        );
      case PropKind.chest:
        if (!engine.chestOpen) {
          engine.chestOpen = true;
          engine.celebrate(prop.at, const Color(0xFFFFD55A));
        }
        _openTalk(_Talk(name: s.chestName, lines: [s.chestFound], loot: true));
      case PropKind.brazier:
      case PropKind.pillar:
        break;
    }
  }

  void _openTalk(_Talk talk) {
    for (final d in Dir.values) {
      engine.release(d);
    }
    setState(() {
      _talk = talk;
      _talkStart = engine.time;
    });
    _wake();
  }

  int _shownChars(_Talk talk) {
    final line = talk.lines[talk.page];
    if (!engine.motion) return line.length;
    return math.min(line.length, ((engine.time - _talkStart) * 60).floor());
  }

  void _advanceTalk() {
    final talk = _talk;
    if (talk == null) return;
    if (_shownChars(talk) < talk.lines[talk.page].length) {
      _talkStart = -1000;
      _frame.ping();
      return;
    }
    if (talk.page < talk.lines.length - 1) {
      setState(() {
        talk.page++;
        _talkStart = engine.time;
      });
    } else {
      setState(() => _talk = null);
    }
  }

  // Input -------------------------------------------------------------------------

  static Dir? _dirOf(LogicalKeyboardKey k) {
    if (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.keyW) {
      return Dir.up;
    }
    if (k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.keyS) {
      return Dir.down;
    }
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.keyA) {
      return Dir.left;
    }
    if (k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.keyD) {
      return Dir.right;
    }
    return null;
  }

  static bool _isAction(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.keyE ||
      k == LogicalKeyboardKey.enter ||
      k == LogicalKeyboardKey.numpadEnter ||
      k == LogicalKeyboardKey.space;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final k = event.logicalKey;
    final d = _dirOf(k);
    final action = _isAction(k);
    if (event is KeyDownEvent) {
      if (k == LogicalKeyboardKey.escape) {
        if (_talk != null) {
          setState(() => _talk = null);
        } else {
          node.unfocus();
        }
        return KeyEventResult.handled;
      }
      if (_talk != null) {
        if (action) _advanceTalk();
        return d != null || action
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      }
      if (d != null) {
        engine.press(d);
        _wake();
        return KeyEventResult.handled;
      }
      if (action) {
        engine.interact();
        _wake();
        return KeyEventResult.handled;
      }
    } else if (event is KeyRepeatEvent) {
      if (d != null || action) return KeyEventResult.handled;
    } else if (event is KeyUpEvent) {
      if (d != null) {
        engine.release(d);
        return KeyEventResult.handled;
      }
      if (action) return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// The prop drawn under a point, counting the parts drawn above its tile.
  Prop? _propUnder(Offset world) {
    for (final p in engine.map.props) {
      if (!p.usable) continue;
      final top = switch (p.kind) {
        PropKind.portal => -0.85,
        PropKind.crystal => -1.4,
        PropKind.sage => -1.0,
        _ => 0.0,
      };
      final r = Rect.fromLTRB(
        p.at.x - 0.2,
        p.at.y + top,
        p.at.x + 1.2,
        p.at.y + 1.0,
      );
      if (r.contains(world)) return p;
    }
    return null;
  }

  void _onTap(Offset local) {
    widget.focusNode.requestFocus();
    if (_talk != null) {
      _advanceTalk();
      return;
    }
    final world = local / _tile + engine.camera;
    final prop = _propUnder(world);
    engine.walkTo(prop?.at ?? Cell(world.dx.floor(), world.dy.floor()));
    _wake();
  }

  void _padDown(Dir d) {
    if (_talk != null) return;
    engine.press(d);
    _wake();
  }

  void _act() {
    if (_talk != null) {
      _advanceTalk();
    } else {
      engine.interact();
    }
    _wake();
  }

  // Build -------------------------------------------------------------------------

  /// The tile size for a viewport: big on desktop, smaller on a phone.
  static double tileFor(Size view) =>
      math.min(view.height / 12, view.width / 13).clamp(44.0, 72.0);

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    final s = stringsOf(context);
    final game = GameScope.of(context);
    final phone = isPhone(context);
    final touch =
        phone ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.android;
    final viewport = ViewportHeight.maybeOf(context) ?? 760;
    final height = viewport.clamp(460.0, 1000.0);

    final playfield = SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, box) {
          final size = box.biggest;
          if (size != _view) {
            _view = size;
            _tile = tileFor(size);
            engine.follow(_viewTiles, 0);
          }
          return Focus(
            focusNode: widget.focusNode,
            onKeyEvent: _onKey,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTapUp: (d) => _onTap(d.localPosition),
                        child: RepaintBoundary(
                          child: CustomPaint(
                            painter: DungeonPainter(
                              engine: engine,
                              art: _art,
                              palette: paletteOf(context),
                              tile: _tile,
                              visited: {...game.visited},
                              repaint: _frame,
                            ),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: ListenableBuilder(
                    listenable: _frame,
                    builder: (context, _) => Stack(
                      children: [?_prompt(context), ?_areaTitle(context)],
                    ),
                  ),
                ),
                Positioned(
                  left: phone ? 10 : 20,
                  top: phone ? 10 : 20,
                  child: _QuestCard(
                    room: _room,
                    engine: engine,
                    visited: game.visited.length,
                    compact: phone,
                  ),
                ),
                Positioned(
                  right: phone ? 10 : 20,
                  top: phone ? 10 : 20,
                  child: _Minimap(
                    engine: engine,
                    frame: _frame,
                    width: phone ? 96 : 168,
                  ),
                ),
                if (!touch && _talk == null)
                  Positioned(
                    left: 20,
                    bottom: 18,
                    child: IgnorePointer(
                      child: _Chip(text: s.dungeonControls, color: p.dim),
                    ),
                  ),
                if (!touch && !_focused && _talk == null)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 64,
                    child: IgnorePointer(
                      child: Center(
                        child: Blink(
                          period: 1600,
                          child: _Chip(
                            text: '▶  ${s.dungeonClickToPlay}',
                            color: p.coin,
                            big: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                if (touch && _talk == null) ...[
                  Positioned(
                    left: 14,
                    bottom: 14,
                    child: _DPad(onDown: _padDown, onUp: engine.release),
                  ),
                  Positioned(
                    right: 18,
                    bottom: 30,
                    child: _ActionButton(label: s.padAction, onTap: _act),
                  ),
                ],
                if (_talk != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: phone ? 12 : 22,
                    child: Center(child: _dialogue(context, _talk!)),
                  ),
                Positioned.fill(
                  child: IgnorePointer(
                    child: AnimatedOpacity(
                      opacity: _focused && !touch ? 1 : 0,
                      duration: const Duration(milliseconds: 200),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: p.coin.withValues(alpha: 0.55),
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (_flash != null)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: ListenableBuilder(
                        listenable: _frame,
                        builder: (context, _) {
                          final t = _flashT;
                          final a = t < 0.3
                              ? t / 0.3
                              : (1 - (t - 0.3) / 0.45).clamp(0.0, 1.0);
                          return ColoredBox(
                            color: _flash!.withValues(alpha: a * 0.85),
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );

    return Column(
      children: [
        Semantics(container: true, label: s.dungeonLabel, child: playfield),
        _SkipBar(onWorld: widget.onEnterWorld, onSave: widget.onSave),
      ],
    );
  }

  Widget? _prompt(BuildContext context) {
    if (_talk != null || engine.player.moving || _flash != null) return null;
    final prop = engine.nearby;
    if (prop == null) return null;
    final p = _hud;
    final s = stringsOf(context);
    final (
      String name,
      String kind,
      String verb,
      Color color,
    ) = switch (prop.kind) {
      PropKind.portal => (
        s.worldName(prop.world!),
        s.worldKind(prop.world!),
        s.dungeonEnter,
        p.world(prop.world!),
      ),
      PropKind.crystal => (
        s.crystalName,
        s.crystalKind,
        s.dungeonSaveAction,
        p.pink,
      ),
      PropKind.sage => (
        s.sageName,
        s.sageKind,
        s.dungeonTalk,
        const Color(0xFFBFE3FF),
      ),
      _ => (s.chestName, s.chestKind, s.dungeonOpen, p.coin),
    };
    final above = switch (prop.kind) {
      PropKind.portal => 1.0,
      PropKind.crystal => 1.9,
      PropKind.sage => 1.25,
      _ => 0.2,
    };
    final x = (prop.at.x + 0.5 - engine.camera.dx) * _tile;
    final y = (prop.at.y - above - engine.camera.dy) * _tile;
    final w = math.min(250.0, _view.width - 16);
    final blurb = prop.world != null ? s.worldBlurb(prop.world!) : null;
    // Room the card needs: more with a blurb, more again in a narrow card.
    final need = (blurb != null ? 190.0 : 110.0) * (w < 250 ? 1.15 : 1);
    final card = _PromptCard(
      key: const ValueKey('dungeon-prompt'),
      name: name,
      kind: kind,
      blurb: blurb,
      verb: verb,
      color: color,
      onTap: () {
        widget.focusNode.requestFocus();
        engine.interact();
        _wake();
      },
    );
    double clampX(double v) =>
        v.clamp(8.0, math.max(8.0, _view.width - w - 8)).toDouble();
    double clampY(double v) =>
        v.clamp(8.0, math.max(8.0, _view.height - need - 8)).toDouble();

    // Above the prop when there is room for the whole card.
    if (y >= need + 8) {
      return Positioned(
        left: clampX(x - w / 2),
        bottom: (_view.height - y)
            .clamp(8.0, math.max(8.0, _view.height - need - 8))
            .toDouble(),
        width: w,
        child: card,
      );
    }
    // Near the top of the map: beside the prop, or below the player.
    final middle = (prop.at.y + 0.3 - engine.camera.dy) * _tile;
    final right = x + _tile * 0.95;
    final leftSide = x - _tile * 0.95 - w;
    if (right + w <= _view.width - 8 || leftSide >= 8) {
      return Positioned(
        left: clampX(right + w <= _view.width - 8 ? right : leftSide),
        top: clampY(middle - need / 2),
        width: w,
        child: card,
      );
    }
    final below = (engine.player.pos.dy + 1.15 - engine.camera.dy) * _tile;
    return Positioned(
      left: clampX(x - w / 2),
      top: clampY(below),
      width: w,
      child: card,
    );
  }

  Widget? _areaTitle(BuildContext context) {
    if (!engine.motion) return null;
    final age = engine.time - _roomAt;
    if (age > 2.6 || age < 0) return null;
    final a = age < 0.4 ? age / 0.4 : (age > 1.9 ? (2.6 - age) / 0.7 : 1.0);
    final p = _hud;
    final s = stringsOf(context);
    final w = worldOfRoom(_room);
    final name = w != null ? s.worldName(w) : s.roomName(_room.name);
    final color = w != null ? p.world(w) : p.coin;
    return Positioned(
      left: 0,
      right: 0,
      top: _view.height * 0.2,
      child: IgnorePointer(
        child: Opacity(
          opacity: a.clamp(0.0, 1.0),
          child: Column(
            children: [
              if (w != null)
                Text(
                  s.worldNumber(w.index + 1),
                  style: hudStyle(size: 13, color: color, letterSpacing: 4),
                ),
              const SizedBox(height: 6),
              Text(
                name,
                textAlign: TextAlign.center,
                style: displayStyle(
                  size: isPhone(context) ? 30 : 46,
                  color: Colors.white,
                  shadows: [
                    Shadow(color: color.withValues(alpha: 0.9), blurRadius: 24),
                    const Shadow(color: Colors.black, blurRadius: 8),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: 220 * a.clamp(0.0, 1.0),
                height: 2,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      color.withValues(alpha: 0),
                      color,
                      color.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dialogue(BuildContext context, _Talk talk) {
    final p = _hud;
    final s = stringsOf(context);
    final phone = isPhone(context);
    final last = talk.page == talk.lines.length - 1;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: phone ? _view.width - 24 : 760),
      child: GestureDetector(
        onTap: _advanceTalk,
        child: GamePanel(
          glow: p.coin,
          padding: EdgeInsets.all(phone ? 14 : 20),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (talk.portrait != null && !phone) ...[
                Container(
                  width: 92,
                  height: 112,
                  decoration: BoxDecoration(
                    gradient: const RadialGradient(
                      colors: [Color(0xFF34406A), Color(0xFF120F18)],
                    ),
                    border: Border.all(color: p.edge.withValues(alpha: 0.6)),
                  ),
                  child: Image.asset(talk.portrait!, fit: BoxFit.contain),
                ),
                const SizedBox(width: 18),
              ],
              if (talk.loot && !phone) ...[
                Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      colors: [
                        p.coin.withValues(alpha: 0.5),
                        const Color(0xFF120F18),
                      ],
                    ),
                    border: Border.all(color: p.edge.withValues(alpha: 0.6)),
                  ),
                  child: Icon(
                    Icons.inventory_2_outlined,
                    size: 44,
                    color: p.coin,
                  ),
                ),
                const SizedBox(width: 18),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      talk.name.toUpperCase(),
                      style: hudStyle(
                        size: 12,
                        color: p.coin,
                        letterSpacing: 2.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ListenableBuilder(
                      listenable: _frame,
                      builder: (context, _) {
                        final line = talk.lines[talk.page];
                        final n = _shownChars(talk);
                        return Stack(
                          children: [
                            // The full line, invisible, holds the height steady.
                            Opacity(
                              opacity: 0,
                              child: Text(
                                line,
                                style: bodyStyle(
                                  size: phone ? 15.5 : 18,
                                  color: p.ink,
                                  height: 1.5,
                                ),
                              ),
                            ),
                            Semantics(
                              liveRegion: true,
                              label: line,
                              child: ExcludeSemantics(
                                child: Text(
                                  line.substring(0, n),
                                  style: bodyStyle(
                                    size: phone ? 15.5 : 18,
                                    color: p.ink,
                                    height: 1.5,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    if (talk.loot) ...[
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final t in kInventory)
                            ItemSlot(t, color: p.coin),
                        ],
                      ),
                    ],
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Text(
                          '${talk.page + 1}/${talk.lines.length}',
                          style: hudStyle(size: 11, color: p.faintText),
                        ),
                        const Spacer(),
                        GameButton(
                          label: last ? s.dungeonCloseDialog : s.dungeonNext,
                          icon: last ? Icons.close : Icons.play_arrow_rounded,
                          compact: true,
                          color: p.coin,
                          onPressed: _advanceTalk,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// HUD pieces ----------------------------------------------------------------------

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.color, this.big = false});

  final String text;
  final Color color;
  final bool big;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: big ? 18 : 12,
        vertical: big ? 10 : 7,
      ),
      decoration: BoxDecoration(
        color: const Color(0xCC0B0910),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Text(
        text,
        style: hudStyle(size: big ? 13 : 11, color: color, letterSpacing: 1.2),
      ),
    );
  }
}

class _QuestCard extends StatelessWidget {
  const _QuestCard({
    required this.room,
    required this.engine,
    required this.visited,
    required this.compact,
  });

  final Room room;
  final DungeonEngine engine;
  final int visited;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    final s = stringsOf(context);
    final w = worldOfRoom(room);
    final color = w != null ? p.world(w) : p.coin;
    final name = w != null ? s.worldName(w) : s.roomName(room.name);
    Widget line(IconData icon, String text, bool done) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            done ? Icons.check_circle : icon,
            size: compact ? 13 : 15,
            color: done ? p.mint : p.dim,
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: bodyStyle(
              size: compact ? 12 : 13.5,
              color: done ? p.mint : p.ink,
            ),
          ),
        ],
      ),
    );
    return Container(
      padding: EdgeInsets.fromLTRB(
        compact ? 10 : 14,
        compact ? 8 : 12,
        compact ? 12 : 18,
        compact ? 10 : 14,
      ),
      decoration: BoxDecoration(
        color: const Color(0xD90B0910),
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name.toUpperCase(),
            style: hudStyle(
              size: compact ? 10 : 12,
              color: color,
              letterSpacing: 2,
            ),
          ),
          if (!compact) ...[
            line(
              Icons.bug_report_outlined,
              s.dungeonBugs(engine.bugsSquashed, engine.bugsTotal),
              engine.bugsSquashed == engine.bugsTotal,
            ),
            line(
              Icons.toll_outlined,
              s.dungeonCoins(engine.coinsFound, engine.coinsTotal),
              engine.coins.isEmpty,
            ),
            line(
              Icons.blur_circular,
              s.dungeonPortals(visited, World.values.length),
              visited == World.values.length,
            ),
          ] else
            line(
              Icons.bug_report_outlined,
              '${engine.bugsSquashed}/${engine.bugsTotal} · ${engine.coinsFound}/${engine.coinsTotal}',
              false,
            ),
        ],
      ),
    );
  }
}

class _Minimap extends StatelessWidget {
  const _Minimap({
    required this.engine,
    required this.frame,
    required this.width,
  });

  final DungeonEngine engine;
  final Listenable frame;
  final double width;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    final height = width * DungeonMap.height / DungeonMap.width;
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: const Color(0xD90B0910),
          border: Border.all(color: p.edge.withValues(alpha: 0.5)),
        ),
        child: SizedBox(
          width: width,
          height: height,
          child: CustomPaint(
            painter: MinimapPainter(engine: engine, palette: p, repaint: frame),
          ),
        ),
      ),
    );
  }
}

class _PromptCard extends StatelessWidget {
  const _PromptCard({
    super.key,
    required this.name,
    required this.kind,
    required this.verb,
    required this.color,
    required this.onTap,
    this.blurb,
  });

  final String name;
  final String kind;
  final String? blurb;
  final String verb;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: const Color(0xF00E0C14),
            border: Border.all(color: color.withValues(alpha: 0.8)),
            boxShadow: [
              BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 24),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(name, style: displayStyle(size: 18, color: Colors.white)),
              const SizedBox(height: 2),
              Text(
                kind,
                style: bodyStyle(
                  size: 12.5,
                  color: color,
                  weight: FontWeight.w600,
                ),
              ),
              if (blurb != null) ...[
                const SizedBox(height: 6),
                Text(
                  blurb!,
                  style: bodyStyle(size: 12.5, color: p.dim, height: 1.4),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: color),
                      color: color.withValues(alpha: 0.15),
                    ),
                    child: Text('E', style: hudStyle(size: 11, color: color)),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    verb.toUpperCase(),
                    style: hudStyle(
                      size: 11,
                      color: Colors.white,
                      letterSpacing: 2,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DPad extends StatelessWidget {
  const _DPad({required this.onDown, required this.onUp});

  final ValueChanged<Dir> onDown;
  final ValueChanged<Dir> onUp;

  @override
  Widget build(BuildContext context) {
    final s = stringsOf(context);
    Widget key(Dir d, IconData icon, String label) => _PadKey(
      icon: icon,
      label: label,
      onDown: () => onDown(d),
      onUp: () => onUp(d),
    );
    const gap = SizedBox(width: 50, height: 50);
    // Claim every pointer on the pad straight away, so holding and sliding
    // a thumb across it steers the hero instead of scrolling the page.
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        EagerGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
              EagerGestureRecognizer.new,
              (_) {},
            ),
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [gap, key(Dir.up, Icons.keyboard_arrow_up, s.padUp), gap],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              key(Dir.left, Icons.keyboard_arrow_left, s.padLeft),
              gap,
              key(Dir.right, Icons.keyboard_arrow_right, s.padRight),
            ],
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              gap,
              key(Dir.down, Icons.keyboard_arrow_down, s.padDown),
              gap,
            ],
          ),
        ],
      ),
    );
  }
}

class _PadKey extends StatefulWidget {
  const _PadKey({
    required this.icon,
    required this.label,
    required this.onDown,
    required this.onUp,
  });

  final IconData icon;
  final String label;
  final VoidCallback onDown;
  final VoidCallback onUp;

  @override
  State<_PadKey> createState() => _PadKeyState();
}

class _PadKeyState extends State<_PadKey> {
  bool _down = false;

  void _set(bool v) {
    if (v == _down) return;
    setState(() => _down = v);
    v ? widget.onDown() : widget.onUp();
  }

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    return Semantics(
      button: true,
      label: widget.label,
      onTap: () {
        widget.onDown();
        widget.onUp();
      },
      child: Listener(
        onPointerDown: (_) => _set(true),
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false),
        child: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: _down
                ? p.coin.withValues(alpha: 0.35)
                : const Color(0xB30B0910),
            border: Border.all(
              color: p.edge.withValues(alpha: _down ? 0.9 : 0.4),
            ),
          ),
          child: Icon(widget.icon, color: Colors.white, size: 30),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 72,
          height: 72,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [p.coin, Color.lerp(p.coin, Colors.black, 0.45)!],
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.6),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(color: p.coin.withValues(alpha: 0.45), blurRadius: 18),
            ],
          ),
          child: Text(
            label.toUpperCase(),
            style: hudStyle(
              size: 13,
              color: const Color(0xFF1A1206),
              letterSpacing: 1,
            ),
          ),
        ),
      ),
    );
  }
}

/// Plain buttons under the dungeon for anyone who would rather not play.
class _SkipBar extends StatelessWidget {
  const _SkipBar({required this.onWorld, required this.onSave});

  final ValueChanged<World> onWorld;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final p = paletteOf(context);
    final s = stringsOf(context);
    final width = MediaQuery.sizeOf(context).width;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: p.deep,
        border: Border(
          top: BorderSide(color: p.edge.withValues(alpha: 0.35)),
          bottom: BorderSide(color: p.edge.withValues(alpha: 0.35)),
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: pageGutter(width),
        vertical: 18,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kMaxContentWidth),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(
                  s.dungeonSkip,
                  style: bodyStyle(size: 14.5, color: p.dim),
                ),
              ),
              for (final w in World.values)
                GameButton(
                  label: s.worldName(w),
                  compact: true,
                  color: p.world(w),
                  onPressed: () => onWorld(w),
                ),
              GameButton(
                label: 'Contact',
                compact: true,
                color: p.pink,
                onPressed: onSave,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
