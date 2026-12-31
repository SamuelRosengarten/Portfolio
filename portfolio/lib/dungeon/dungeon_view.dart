import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide Hero;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import '../game/game_state.dart';
import '../i18n/strings.dart';
import '../pages/about_section.dart' show kInventory;
import '../pages/intro.dart';
import '../pixel/pixel_stage.dart';
import '../pixel/realm_game.dart';
import '../realms/canada_race.dart';
import '../realms/centuries_platformer.dart';
import '../realms/synapse_defence.dart';
import '../theme/palette.dart';
import '../widgets/arcade.dart';
import 'dungeon_engine.dart';
import 'dungeon_map.dart';
import 'dungeon_sprites.dart';
import 'boon_picker.dart';
import 'dungeon_hud.dart';
import 'pixel_dungeon.dart';
import 'realm_reward_card.dart';
import 'world_shade.dart' show ShadeNews;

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

/// A short-lived floating banner in the upper third of the playfield.
class _Banner {
  _Banner({
    this.kicker,
    required this.title,
    this.subtitle,
    required this.color,
    required this.startedAt,
    this.duration = 2.6,
  });

  final String? kicker;
  final String title;
  final String? subtitle;
  final Color color;
  final double startedAt;
  final double duration;
}

/// Summary shown when the knight steps through a cleared realm's exit.
class _Results {
  const _Results({
    required this.world,
    required this.elapsed,
    required this.kills,
    required this.hits,
  });

  final World world;
  final double elapsed;
  final int kills;
  final int hits;
}

/// The playable hall: a dungeon with portals to four realms, each guarding one
/// portfolio project and each a different kind of game. Alef Delve is the
/// dungeon crawl; the others are a [RealmGame] played over the hall. All four
/// are open from the start, and winning one opens its project.
///
/// Under it, a row of plain buttons reaches every project without playing.
class DungeonSection extends StatefulWidget {
  const DungeonSection({
    super.key,
    required this.focusNode,
    required this.onEnterWorld,
    required this.onSave,
    required this.onProjects,
    this.onStart,
  });

  final FocusNode focusNode;

  /// Opens a realm's project in a window over the game. The game stays
  /// paused until the returned future completes.
  final Future<void> Function(World world) onEnterWorld;

  /// Opens the contact window, the same way.
  final Future<void> Function() onSave;

  /// Opens the gallery of every project, the same way.
  final Future<void> Function() onProjects;

  /// The visitor left the title screen for the game.
  final VoidCallback? onStart;

  @override
  State<DungeonSection> createState() => DungeonSectionState();
}

class DungeonSectionState extends State<DungeonSection>
    with SingleTickerProviderStateMixin {
  final Set<World> _cleared = {};

  /// The one knight, handed to every level so boons stay on the character.
  final Hero _hero = Hero();
  late final DungeonEngine _hub = _attach(
    DungeonEngine(cleared: _cleared, hero: _hero),
  );
  late DungeonEngine engine = _hub;

  /// Paints [engine]'s level. The hall's is kept, as it is always there to
  /// come back to.
  late final PixelDungeon _hall = PixelDungeon(_hub, dark: true);
  late PixelDungeon _scene = _hall;

  /// The realm being played as a game of its own, over the hall, or null.
  World? _playing;
  final _playFocus = FocusNode(debugLabel: 'realm game');
  late final Ticker _ticker = createTicker(_tick);
  final _frame = _Frame();
  Duration? _last;
  double _uiTime = 0;

  bool _visible = false;
  bool _motion = true;
  ScrollPosition? _scroll;
  bool _focused = false;
  bool _touch = false;
  bool _menuDisabled = false;
  bool _paused = false;

  /// The title screen is up. The hall runs behind it.
  bool _intro = true;

  /// A project window is open over the game.
  bool _popupOpen = false;
  HeroClass _heroClass = HeroClass.vanguard;

  _Talk? _talk;
  double _talkStart = 0;

  _Banner? _banner;
  _Results? _results;

  /// The boons on offer after a chamber, while the player chooses.
  List<Boon>? _boonChoice;

  Color? _flash;
  double _flashT = 0;
  double _flashHeld = 0;
  VoidCallback? _afterFlash;

  Room _room = Room.hall;

  Size _view = Size.zero;
  double _tile = 64;
  double _devicePixels = 1;

  /// Device pixels to one of the dungeon's.
  int _zoom = 4;

  /// For tests: the player's tile.
  @visibleForTesting
  Cell get playerCell => engine.playerCell;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
    StageShaders.instance.addListener(_frame.ping);
    ShadeNews.instance.addListener(_frame.ping);
    _syncSprites();
    if (_lab) _openLabScene();
  }

  /// For screenshots while developing. Built with
  /// `--dart-define=DUNGEON_LAB=true`, the page address picks the scene:
  /// `?start=alef&chamber=2&class=shadow` opens that chamber with a hero
  /// who cannot die, and `&show=results` or `&show=boons` opens that
  /// screen; `&speed=0.1` slows time. None of it is compiled into a normal
  /// build.
  static const _lab = bool.fromEnvironment('DUNGEON_LAB');
  World? _labWorld;

  /// Slows the whole game, so a screenshot can catch a swing.
  double _labSpeed = 1;

  void _openLabScene() {
    final q = Uri.base.queryParameters;
    // `&perf=1` prints frame build and raster times every few seconds.
    if (q['perf'] == '1') _reportTimings();
    _labWorld = World.values.where((w) => w.name == q['start']).firstOrNull;
    if (q.containsKey('start') || q.containsKey('play')) _intro = false;
    final w = _labWorld;
    final at = (q['at'] ?? '').split(',').map(double.tryParse).toList();
    if (w == null && at.length == 2 && at[0] != null && at[1] != null) {
      // Stand somewhere in the hall.
      Future<void>.delayed(const Duration(milliseconds: 2500), () {
        _hub.player.x = at[0]!;
        _hub.player.y = at[1]!;
      });
    }
    if (w == null) return;
    _heroClass =
        HeroClass.values.where((c) => c.name == q['class']).firstOrNull ??
        _heroClass;
    WidgetsBinding.instance.addPostFrameCallback((_) => _enterRealm(w));
  }

  void _reportTimings() {
    final build = <int>[];
    final raster = <int>[];
    var since = DateTime.now();
    SchedulerBinding.instance.addTimingsCallback((timings) {
      for (final t in timings) {
        build.add(t.buildDuration.inMicroseconds);
        raster.add(t.rasterDuration.inMicroseconds);
      }
      if (DateTime.now().difference(since).inMilliseconds < 3000) return;
      since = DateTime.now();
      String stats(List<int> v) {
        v.sort();
        final mean = v.reduce((a, b) => a + b) / v.length / 1000;
        final p95 = v[(v.length * 0.95).floor().clamp(0, v.length - 1)] / 1000;
        return 'mean ${mean.toStringAsFixed(2)} p95 ${p95.toStringAsFixed(2)}';
      }

      if (build.isNotEmpty) {
        debugPrint(
          'PERF n=${build.length} build ${stats(build)} raster ${stats(raster)}',
        );
      }
      build.clear();
      raster.clear();
    });
  }

  Future<void> _playLabScene() async {
    final w = _labWorld;
    if (w == null) return;
    _labWorld = null;
    final q = Uri.base.queryParameters;
    engine.immortal = true;
    engine.player.charge = 100;
    for (final name in (q['give'] ?? '').split(',')) {
      final b = Boon.values.where((b) => b.name == name).firstOrNull;
      if (b != null) engine.takeBoon(b);
    }
    final chamber = int.tryParse(q['chamber'] ?? '');
    if (chamber != null) engine.skipToChamber(chamber);
    final speed = double.tryParse(q['speed'] ?? '');
    if (speed != null) {
      // Let the chamber wake at full speed first.
      Future<void>.delayed(const Duration(milliseconds: 1800), () {
        _labSpeed = speed;
      });
    }
    final show = q['show'];
    if (show == null) return;
    if (show == 'bolt') {
      await Future<void>.delayed(const Duration(milliseconds: 3500));
      final hostile = engine.enemies.where((e) => e.hostile).toList();
      for (final e in hostile) {
        engine.fx.add(
          Fx(
            FxKind.lightning,
            engine.player.x,
            engine.player.y - 0.5,
            toX: e.x,
            toY: e.y - 0.5,
            life: 99,
            color: const Color(0xFF9CC4FF),
          ),
        );
      }
      _labSpeed = 0;
      return;
    }
    if (show == 'telegraph') {
      // Freeze every enemy mid wind-up so the warning on the floor can be
      // photographed.
      await Future<void>.delayed(const Duration(milliseconds: 3500));
      for (final e in engine.enemies) {
        if (!e.hostile) continue;
        e.state = EnemyState.windup;
        e.dur = 1;
        e.timer = 0.35;
      }
      _labSpeed = 0;
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 1500));
    if (!mounted) return;
    setState(() {
      if (show == 'boons') {
        engine.takeBoon(Boon.vitality);
        engine.takeBoon(Boon.keenEdge);
        _boonChoice = engine.rollBoons();
      } else {
        _results = _Results(world: w, elapsed: 142.6, kills: 31, hits: 4);
      }
      _syncPaused();
    });
  }

  DungeonEngine _attach(DungeonEngine e) => e
    ..motion = _motion
    ..onUse = _onUse
    ..onChamberStart = _onChamberStart
    ..onChamberClear = _onChamberClear
    ..onRealmClear = _onRealmClear
    ..onBossHalf = _onBossHalf
    ..onLevelUp = _onLevelUp
    ..onKill = _onKill
    ..onCoin = _onCoin
    ..onHurt = _onStateEvent
    ..onDeath = _onStateEvent
    ..onRespawn = _onStateEvent;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion = !reduceMotion(context);
    _hub.motion = _motion;
    engine.motion = _motion;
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
    if (kIsWeb && _menuDisabled) {
      _menuDisabled = false;
      BrowserContextMenu.enableContextMenu();
    }
    StageShaders.instance.removeListener(_frame.ping);
    ShadeNews.instance.removeListener(_frame.ping);
    if (_scene != _hall) _scene.dispose();
    _hall.dispose();
    _playFocus.dispose();
    widget.focusNode.removeListener(_onFocus);
    _scroll?.removeListener(_checkVisible);
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (!mounted) return;
    setState(() => _focused = widget.focusNode.hasFocus);
    if (kIsWeb) {
      final disable = _focused && !_touch;
      if (disable && !_menuDisabled) {
        _menuDisabled = true;
        BrowserContextMenu.disableContextMenu();
      } else if (!disable && _menuDisabled) {
        _menuDisabled = false;
        BrowserContextMenu.enableContextMenu();
      }
    }
    if (!_focused) {
      engine.releaseAll();
    }
  }

  void _selectClass(HeroClass c) {
    widget.focusNode.requestFocus();
    if (_heroClass == c) return;
    setState(() {
      _heroClass = c;
      _hub.setHeroClass(c);
      engine.setHeroClass(c);
    });
    _syncSprites();
    _wake();
  }

  /// Keeps in memory only the rendered models this level and class can show,
  /// and starts fetching any that are missing.
  void _syncSprites() {
    final keep = {
      SpriteBank.heroId(_heroClass),
      if (engine.map.isHub) ...[
        SpriteBank.enemyId(EnemyKind.inkblot),
        'archivist',
      ] else
        for (final k in EnemyKind.values)
          SpriteBank.enemyId(k, engine.map.realm),
    };
    SpriteBank.retain(keep);
    SpriteBank.preload(keep);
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
      engine.releaseAll();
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

  void _syncView() {
    if (_view != Size.zero) {
      _zoom = zoomFor(_view, _devicePixels, hub: engine.map.isHub);
      _tile = kTile * _zoom / _devicePixels;
    }
    if (_view != Size.zero) engine.follow(_viewTiles, 0);
  }

  /// Leaves the title screen and hands over the controls.
  void start() => _start();

  void _start() {
    if (!_intro || _touch) return;
    setState(() => _intro = false);
    _controlsUntil = _uiTime + 14;
    widget.onStart?.call();
    widget.focusNode.requestFocus();
    _wake();
  }

  /// The line of controls shows for a while after the game starts, and
  /// whenever a realm begins; after that it only clutters the view.
  double _controlsUntil = 0;

  /// When the lit world first appeared.
  double? _litAt;

  /// The hub's portal or crystal under a point in the playfield, if any:
  /// they can simply be clicked.
  Prop? _clickable(Offset local) {
    if (!engine.map.isHub) return null;
    final at = local / _tile + engine.camera;
    for (final prop in engine.map.props) {
      if (prop.kind != PropKind.portal && prop.kind != PropKind.crystal) {
        continue;
      }
      if ((at - Offset(prop.at.x + 0.5, prop.at.y - 0.5)).distance < 1.2) {
        return prop;
      }
    }
    return null;
  }

  bool _overProp = false;

  void _openProp(Prop prop) {
    final w = prop.world;
    _showPopup(w == null ? widget.onSave : () => widget.onEnterWorld(w));
  }

  void _syncPaused() {
    final p =
        _talk != null ||
        _paused ||
        _popupOpen ||
        _results != null ||
        _boonChoice != null ||
        _playing != null;
    engine.paused = p;
    if (p) engine.releaseAll();
  }

  void _tick(Duration elapsed) {
    var dt = _last == null
        ? 1 / 60
        : ((elapsed - _last!).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
    StageShaders.pace(dt);
    if (_lab) dt *= _labSpeed;
    _uiTime += dt;

    final vt = _viewTiles;
    engine.tick(
      dt,
      Rect.fromLTWH(engine.camera.dx, engine.camera.dy, vt.width, vt.height),
    );
    engine.follow(vt, dt);

    if (engine.map.isHub) {
      final room = engine.room;
      if (room != Room.corridor && room != _room) {
        _room = room;
        final s = stringsOf(context);
        // The alcoves have their names over the door and a card beside it.
        if (room == Room.undercroft) {
          _showBanner(title: s.roomName(room.name), color: _hud.coin);
        }
        setState(() {});
      }
    }

    if (_banner != null && _uiTime - _banner!.startedAt > _banner!.duration) {
      setState(() => _banner = null);
    }

    if (_flash != null) {
      // Once the level has changed, stay at the flash's height until the new
      // one has been lit, but never for long.
      if (_flashT < 0.36 || _scene.ready || _flashHeld > 1.2) {
        _flashT += dt;
      } else {
        _flashHeld += dt;
      }
      if (_flashT >= 0.3 && _afterFlash != null) {
        final after = _afterFlash!;
        _afterFlash = null;
        _flashHeld = 0;
        after();
      }
      if (_flashT > 0.75) setState(() => _flash = null);
    }
    _frame.ping();

    final talkTyping =
        _talk != null && _shownChars(_talk!) < _talk!.lines[_talk!.page].length;
    if (!engine.motion &&
        !engine.busy &&
        _flash == null &&
        !talkTyping &&
        _banner == null) {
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

  void _showBanner({
    String? kicker,
    required String title,
    String? subtitle,
    required Color color,
    double duration = 2.6,
  }) {
    if (!_motion && subtitle == null) return;
    _banner = _Banner(
      kicker: kicker,
      title: title,
      subtitle: subtitle,
      color: color,
      startedAt: _uiTime,
      duration: duration,
    );
    _wake();
  }

  // Level transitions -----------------------------------------------------------

  void _enterRealm(World w) {
    final color = _hud.world(w);
    engine.releaseAll();
    _flashThen(color, () {
      if (!mounted) return;
      final s = stringsOf(context);
      setState(() {
        _talk = null;
        _paused = false;
        _results = null;
        _boonChoice = null;
        _banner = null;
        if (w != World.alef) {
          // A game of its own kind: the hall waits underneath.
          _playing = w;
          _syncPaused();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _playing != null) _playFocus.requestFocus();
          });
          return;
        }
        engine = _attach(
          DungeonEngine(
            level: Levels.realm(w),
            motion: _motion,
            cleared: _cleared,
            hero: _hero,
          )..setHeroClass(_heroClass),
        );
        _scene = PixelDungeon(engine, dark: _hall.dark);
        _syncView();
        _syncSprites();
        _showBanner(
          kicker: s.worldNumber(w.index + 1),
          title: s.worldName(w),
          color: color,
        );
        _controlsUntil = _uiTime + 9;
      });
      _wake();
      if (_playing != null) return;
      if (_lab && _labWorld == w) _playLabScene();
    });
  }

  /// The realm being played, whichever kind of game it is.
  World? get _realmHere => _playing ?? engine.map.realm;

  void _returnToHub({World? near}) {
    _hub
      ..releaseAll()
      ..paused = false;
    if (near != null) {
      final p = _hub.map.portalOf(near);
      _hub.player
        ..x = p.at.x + 0.5
        ..y = p.at.y + 1.5
        ..vx = 0
        ..vy = 0
        ..hp = _hub.player.maxHp
        ..attackT = 99
        ..bashT = 99
        ..dashT = 0;
    }
    if (_scene != _hall) _scene.dispose();
    setState(() {
      _paused = false;
      _results = null;
      _boonChoice = null;
      _talk = null;
      _banner = null;
      _playing = null;
      _scene = _hall;
      engine = _hub;
      _room = engine.room;
      _syncView();
    });
    _syncSprites();
    widget.focusNode.requestFocus();
    _wake();
  }

  /// A realm's own game has been won.
  void _onGameWon(World w, RealmStats stats) {
    if (!mounted || _playing != w) return;
    _cleared.add(w);
    if (_cleared.length == World.values.length) {
      GameScope.read(context).unlock(Achievement.champion);
    }
    GameScope.read(context).addBonus(100);
    setState(() {
      _results = _Results(
        world: w,
        elapsed: stats.elapsed,
        kills: stats.score,
        hits: stats.hits,
      );
      _syncPaused();
    });
  }

  void _finishRealm(World w, {required bool goToProject}) {
    final color = _hud.world(w);
    _flashThen(color, () {
      if (!mounted) return;
      _returnToHub(near: w);
      if (goToProject) _showPopup(() => widget.onEnterWorld(w));
    });
  }

  // Game events -----------------------------------------------------------------

  void _onStateEvent() {
    if (mounted) setState(() {});
  }

  void _onChamberStart(int i) {
    final w = engine.map.realm;
    if (w == null) return;
    final s = stringsOf(context);
    setState(() {
      _showBanner(
        kicker: s.chamberKicker(i, engine.chamberCount),
        title: s.chamberTitle(i, engine.chamberCount, w),
        color: _hud.world(w),
      );
    });
  }

  void _onChamberClear(int i) {
    if (!mounted) return;
    final s = stringsOf(context);
    final more = engine.chambersCleared < engine.chamberCount;
    setState(() {
      if (more) {
        _showBanner(title: s.chamberCleared, color: _hud.mint, duration: 2.0);
      }
    });
    if (more) _offerBoons();
  }

  /// A moment after a chamber falls, three boons to choose one from.
  Future<void> _offerBoons() async {
    final run = engine;
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    // Wait out the pause menu or a dialogue rather than open over them.
    while (mounted &&
        engine == run &&
        (_paused || _talk != null || _popupOpen)) {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    if (!mounted || engine != run || run.dead || _results != null) return;
    final choices = run.rollBoons();
    if (choices.isEmpty) return;
    setState(() {
      _banner = null;
      _boonChoice = choices;
      _syncPaused();
    });
  }

  void _pickBoon(Boon b) {
    if (_boonChoice == null) return;
    engine.takeBoon(b);
    setState(() {
      _boonChoice = null;
      _syncPaused();
    });
    widget.focusNode.requestFocus();
    _wake();
  }

  /// Freezes the fight while a window opened from the header covers it.
  void covered(bool on) {
    if (!mounted) return;
    // Home hands the keyboard to the hall as its window closes; a game that
    // was running wants it back.
    if (!on && _playing != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _playing != null) _playFocus.requestFocus();
      });
    }
    if (_popupOpen == on) return;
    setState(() {
      _popupOpen = on;
      _syncPaused();
    });
    if (!on) _wake();
  }

  /// Opens a window over the game and keeps the fight frozen until it is
  /// closed. [open] shows the window and completes when it is dismissed.
  Future<void> _showPopup(Future<void> Function() open) async {
    if (_popupOpen) return;
    setState(() {
      _banner = null;
      _popupOpen = true;
      _syncPaused();
    });
    try {
      await open();
    } finally {
      if (mounted) {
        setState(() {
          _popupOpen = false;
          _syncPaused();
        });
        widget.focusNode.requestFocus();
        _wake();
      }
    }
  }

  /// The boss is at half health: stop the fight and put the realm's project
  /// in a window over the game.
  void _onBossHalf(Enemy boss) {
    final w = engine.map.realm;
    if (!mounted || w == null) return;
    if (_results != null) return;
    engine.releaseAll();
    _showPopup(() => widget.onEnterWorld(w));
  }

  void _onLevelUp(int level) {
    if (!mounted) return;
    final s = stringsOf(context);
    setState(() {
      _showBanner(
        kicker: s.levelUpHint,
        title: s.levelUpTitle(level),
        color: _hud.coin,
        duration: 2.2,
      );
    });
    HapticFeedback.mediumImpact();
  }

  void _onRealmClear() {
    if (!mounted) return;
    final w = engine.map.realm;
    final s = stringsOf(context);
    final game = GameScope.read(context);
    if (_cleared.length == World.values.length) {
      game.unlock(Achievement.champion);
    }
    setState(() {
      _showBanner(
        kicker: w != null ? s.worldName(w) : null,
        title: s.realmClearedTitle,
        subtitle: s.realmClearedHint,
        color: _hud.mint,
        duration: 3.6,
      );
    });
  }

  void _onKill(Enemy e) {
    final game = GameScope.read(context);
    if (e.passive) {
      game.addBonus(25);
      if (engine.bugsSquashed == engine.bugsTotal) {
        game.unlock(Achievement.debugger);
      }
      HapticFeedback.mediumImpact();
    } else {
      game.addBonus(e.boss ? 100 : 15);
    }
    setState(() {});
  }

  void _onCoin() {
    final game = GameScope.read(context);
    game.addBonus(10);
    if (engine.map.isHub && engine.hubCoinsDone) {
      game.unlock(Achievement.treasure);
    }
    setState(() {});
  }

  void _onUse(Prop prop) {
    final p = _hud;
    final s = stringsOf(context);
    switch (prop.kind) {
      case PropKind.portal:
        final w = prop.world!;
        if (engine.map.isHub) {
          engine.celebrate(prop.at, p.world(w));
          _enterRealm(w);
        } else {
          engine.celebrate(prop.at, p.world(w));
          setState(() {
            _banner = null;
            _results = _Results(
              world: w,
              elapsed: engine.elapsed,
              kills: engine.kills,
              hits: engine.hitsTaken,
            );
            _syncPaused();
          });
        }
      case PropKind.crystal:
        engine.celebrate(prop.at, p.pink);
        _flashThen(p.pink, () => _showPopup(widget.onSave));
      case PropKind.sage:
        _openTalk(
          _Talk(
            name: s.sageName,
            lines: s.sageLines,
            portrait: 'assets/pixel/portrait_archivist.webp',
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
    setState(() {
      _talk = talk;
      _talkStart = _uiTime;
      _syncPaused();
    });
    _wake();
  }

  int _shownChars(_Talk talk) {
    final line = talk.lines[talk.page];
    if (!engine.motion) return line.length;
    return math.min(line.length, ((_uiTime - _talkStart) * 60).floor());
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
        _talkStart = _uiTime;
      });
      _wake();
    } else {
      setState(() {
        _talk = null;
        _syncPaused();
      });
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

  static bool _isUse(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.keyE ||
      k == LogicalKeyboardKey.enter ||
      k == LogicalKeyboardKey.numpadEnter;

  static bool _isDash(LogicalKeyboardKey k) =>
      k == LogicalKeyboardKey.space ||
      k == LogicalKeyboardKey.shiftLeft ||
      k == LogicalKeyboardKey.shiftRight;

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final k = event.logicalKey;
    final d = _dirOf(k);
    final use = _isUse(k);
    final dash = _isDash(k);
    final bash = k == LogicalKeyboardKey.keyF || k == LogicalKeyboardKey.keyK;
    final nova = k == LogicalKeyboardKey.keyQ || k == LogicalKeyboardKey.keyR;
    final attack = k == LogicalKeyboardKey.keyJ;
    final heroClass = switch (k) {
      LogicalKeyboardKey.digit1 ||
      LogicalKeyboardKey.numpad1 => HeroClass.vanguard,
      LogicalKeyboardKey.digit2 ||
      LogicalKeyboardKey.numpad2 => HeroClass.arcanist,
      LogicalKeyboardKey.digit3 ||
      LogicalKeyboardKey.numpad3 => HeroClass.shadow,
      _ => null,
    };

    // The realm's game has the keys; what it leaves is not the hall's.
    if (_playing != null) {
      if (event is KeyDownEvent && k == LogicalKeyboardKey.escape) {
        _togglePause();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    if (event is KeyDownEvent) {
      if (_intro && !_touch) {
        // Tab walks the title screen's buttons and Enter presses them. Any
        // other key, with nothing picked, starts the game.
        if (!node.hasPrimaryFocus ||
            k == LogicalKeyboardKey.tab ||
            k == LogicalKeyboardKey.escape ||
            HardwareKeyboard.instance.isControlPressed ||
            HardwareKeyboard.instance.isMetaPressed ||
            HardwareKeyboard.instance.isAltPressed) {
          return KeyEventResult.ignored;
        }
        _start();
      }
      if (k == LogicalKeyboardKey.keyV &&
          engine.map.isHub &&
          _talk == null &&
          !_popupOpen) {
        final near = engine.nearby;
        if (near?.kind == PropKind.portal) {
          _openProp(near!);
          return KeyEventResult.handled;
        }
      }
      if (k == LogicalKeyboardKey.escape) {
        if (_talk != null) {
          setState(() {
            _talk = null;
            _syncPaused();
          });
        } else if (_results != null || _boonChoice != null) {
          return KeyEventResult.handled;
        } else if (!engine.map.isHub) {
          _togglePause();
        } else {
          node.unfocus();
        }
        return KeyEventResult.handled;
      }
      final boons = _boonChoice;
      if (boons != null) {
        if (heroClass != null && heroClass.index < boons.length) {
          _pickBoon(boons[heroClass.index]);
        }
        return KeyEventResult.handled;
      }
      if (_paused || _results != null) {
        return d != null || dash
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      }
      if (_talk != null) {
        if (use || dash) _advanceTalk();
        return d != null || use || dash
            ? KeyEventResult.handled
            : KeyEventResult.ignored;
      }
      if (heroClass != null) {
        _selectClass(heroClass);
        return KeyEventResult.handled;
      }
      if (d != null) {
        engine.press(d);
        _wake();
        return KeyEventResult.handled;
      }
      if (dash) {
        engine.dash();
        _wake();
        return KeyEventResult.handled;
      }
      if (bash) {
        engine.bash();
        _wake();
        return KeyEventResult.handled;
      }
      if (nova) {
        engine.nova();
        _wake();
        return KeyEventResult.handled;
      }
      if (attack) {
        engine.attack();
        engine.attackHeld = true;
        _wake();
        return KeyEventResult.handled;
      }
      if (use) {
        engine.interact();
        _wake();
        return KeyEventResult.handled;
      }
    } else if (event is KeyRepeatEvent) {
      if (d != null ||
          use ||
          dash ||
          bash ||
          nova ||
          attack ||
          heroClass != null) {
        return KeyEventResult.handled;
      }
    } else if (event is KeyUpEvent) {
      if (d != null) {
        engine.release(d);
        return KeyEventResult.handled;
      }
      if (attack) {
        engine.attackHeld = false;
        return KeyEventResult.handled;
      }
      if (use || dash || bash || nova || heroClass != null) {
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  void _togglePause() {
    if (_results != null) return;
    setState(() {
      _paused = !_paused;
      _syncPaused();
    });
    if (!_paused) _focusGame();
  }

  void _focusGame() =>
      (_playing != null ? _playFocus : widget.focusNode).requestFocus();

  Widget _game(World w) {
    final frozen = _paused || _popupOpen || _results != null;
    void done(RealmStats stats) => _onGameWon(w, stats);
    return switch (w) {
      World.synapse => SynapseDefence(
        focusNode: _playFocus,
        paused: frozen,
        onDone: done,
        onPause: _togglePause,
      ),
      World.centuries => CenturiesPlatformer(
        focusNode: _playFocus,
        paused: frozen,
        onDone: done,
        onPause: _togglePause,
      ),
      World.canada => CanadaRally(
        focusNode: _playFocus,
        paused: frozen,
        onDone: done,
        onPause: _togglePause,
      ),
      World.alef => throw StateError('Alef Delve is played in the dungeon'),
    };
  }

  void _aimAt(Offset local) {
    engine.aimAt(local / _tile + engine.camera);
  }

  void _onPointerDown(PointerDownEvent e) {
    widget.focusNode.requestFocus();
    if (_talk != null) {
      _advanceTalk();
      return;
    }
    if (_paused || _results != null || _boonChoice != null) return;
    final prop = _clickable(e.localPosition);
    if (prop != null && (e.buttons & kPrimaryButton) != 0) {
      _openProp(prop);
      return;
    }
    if (_intro) return _start();
    if ((e.buttons & kSecondaryButton) != 0) {
      _aimAt(e.localPosition);
      engine.bash();
      _wake();
      return;
    }
    if ((e.buttons & kPrimaryButton) != 0) {
      _aimAt(e.localPosition);
      engine.attack();
      engine.attackHeld = true;
      _wake();
    }
  }

  // Build -------------------------------------------------------------------------

  /// How many device pixels one of the dungeon's takes: a whole number, so
  /// they all stay square. The hall is fitted across the window, so all four
  /// portals are in view.
  static int zoomFor(Size view, double devicePixels, {bool hub = false}) {
    final w = view.width * devicePixels / kTile;
    final h = view.height * devicePixels / kTile;
    return math.max(
      1,
      math.min((h / 12.4 + 0.35).floor(), w ~/ (hub ? 20 : 14)),
    );
  }

  /// A tile's size on screen, in logical pixels.
  static double tileFor(
    Size view, {
    bool hub = false,
    double devicePixels = 1,
  }) => kTile * zoomFor(view, devicePixels, hub: hub) / devicePixels;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    final s = stringsOf(context);
    _scene.dark = paletteOf(context).dark;
    final phone = isPhone(context);
    final touch =
        phone ||
        (kIsWeb &&
            (defaultTargetPlatform == TargetPlatform.iOS ||
                defaultTargetPlatform == TargetPlatform.android));
    _touch = touch;
    final viewport = ViewportHeight.maybeOf(context) ?? 760;
    final height = viewport.clamp(420.0, 2000.0);

    final playfield = SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, box) {
          final size = box.biggest;
          final dpr = MediaQuery.devicePixelRatioOf(context);
          if (size != _view || dpr != _devicePixels) {
            _view = size;
            _devicePixels = dpr;
            _syncView();
          }
          final overlayOpen =
              _talk != null ||
              _paused ||
              _popupOpen ||
              _results != null ||
              _boonChoice != null;
          return Focus(
            focusNode: widget.focusNode,
            onKeyEvent: _onKey,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: MouseRegion(
                      cursor:
                          !touch &&
                              _focused &&
                              !overlayOpen &&
                              !_intro &&
                              !_overProp
                          ? SystemMouseCursors.precise
                          : SystemMouseCursors.click,
                      onHover: touch
                          ? null
                          : (e) {
                              if (overlayOpen) return;
                              _aimAt(e.localPosition);
                              final over = _clickable(e.localPosition) != null;
                              if (over != _overProp) {
                                setState(() => _overProp = over);
                              }
                            },
                      onExit: touch ? null : (_) => engine.aimAt(null),
                      child: Listener(
                        behavior: HitTestBehavior.opaque,
                        onPointerDown: touch ? null : _onPointerDown,
                        onPointerMove: touch
                            ? null
                            : (e) {
                                if (!overlayOpen) _aimAt(e.localPosition);
                              },
                        onPointerUp: touch
                            ? null
                            : (_) => engine.attackHeld = false,
                        onPointerCancel: touch
                            ? null
                            : (_) => engine.attackHeld = false,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // A realm's own game covers the hall: no need to
                            // light and film it underneath.
                            if (_playing == null) ...[
                              PixelStage(
                                paint: _scene.paint,
                                repaint: _frame,
                                zoom: _zoom,
                              ),
                              RepaintBoundary(
                                child: CustomPaint(
                                  painter: DungeonLabels(
                                    dungeon: _scene,
                                    tile: _tile,
                                    repaint: _frame,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                // A curtain until the lit hall is ready, rather than a flash
                // of the plain one; it lifts regardless after a moment.
                Positioned.fill(
                  child: IgnorePointer(
                    child: ListenableBuilder(
                      listenable: _frame,
                      builder: (context, _) {
                        if (_litAt == null && (_scene.ready || _uiTime > 2.5)) {
                          _litAt = _uiTime;
                        }
                        final since = _litAt;
                        final k = since == null
                            ? 1.0
                            : 1 - ((_uiTime - since) / 0.9).clamp(0.0, 1.0);
                        return k <= 0
                            ? const SizedBox.shrink()
                            : ColoredBox(
                                color: Color.fromRGBO(6, 4, 9, _motion ? k : 0),
                              );
                      },
                    ),
                  ),
                ),
                if (_intro || touch)
                  Positioned.fill(
                    child: IntroOverlay(
                      touch: touch,
                      onPlay: _start,
                      onProjects: () => _showPopup(widget.onProjects),
                      onContact: () => _showPopup(widget.onSave),
                    ),
                  ),
                if (_playing != null)
                  Positioned.fill(
                    key: const ValueKey('realm-game'),
                    child: _game(_playing!),
                  ),
                // The HUD's own type is already large; big system text grows it
                // only as far as it still fits beside the fight.
                if (!touch && !_intro)
                  Positioned.fill(
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.25,
                      child: Stack(
                        children: [
                          if (_playing == null)
                            Positioned.fill(
                              child: ListenableBuilder(
                                listenable: _frame,
                                builder: (context, _) => Stack(
                                  children: [
                                    ?_prompt(context),
                                    ?_bannerOverlay(context),
                                    ?_bossBar(context),
                                  ],
                                ),
                              ),
                            ),
                          if (_playing == null)
                            Positioned(
                              left: 18,
                              bottom: 16,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ListenableBuilder(
                                    listenable: _frame,
                                    builder: (context, _) => HeroStatus(
                                      room: _room,
                                      engine: engine,
                                      clearedCount: _cleared.length,
                                    ),
                                  ),
                                  if (!overlayOpen) ...[
                                    const SizedBox(height: 8),
                                    ClassSelector(
                                      selected: _heroClass,
                                      onSelect: _selectClass,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          if (_playing == null)
                            Positioned(
                              right: 18,
                              bottom: 16,
                              child: RealmMinimap(
                                engine: engine,
                                frame: _frame,
                              ),
                            ),
                          if ((_playing != null || !engine.map.isHub) &&
                              _results == null)
                            Positioned(
                              right: 18,
                              top: 16,
                              child: PauseButton(onPressed: _togglePause),
                            ),
                          if (!overlayOpen && _playing == null)
                            Positioned(
                              left: 236,
                              right: 236,
                              bottom: 16,
                              child: IgnorePointer(
                                child: Center(
                                  child: ListenableBuilder(
                                    listenable: _frame,
                                    builder: (context, _) => AbilityBar(
                                      engine: engine,
                                      showControls: _uiTime < _controlsUntil,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (!_focused && !overlayOpen && _playing == null)
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 118,
                              child: IgnorePointer(
                                child: Center(
                                  child: Blink(
                                    period: 1600,
                                    child: HudChip(
                                      text: '▶  ${s.dungeonClickToPlay}',
                                      color: p.coin,
                                      big: true,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (engine.dead)
                            Positioned.fill(
                              child: IgnorePointer(
                                child: Container(
                                  color: const Color(0x9910040A),
                                  alignment: Alignment.center,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        s.dungeonFell,
                                        style: displayStyle(
                                          size: 38,
                                          color: p.danger,
                                          letterSpacing: 3,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        s.dungeonFellHint,
                                        style: bodyStyle(
                                          size: 15,
                                          color: p.ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          if (_talk != null)
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 22,
                              child: Center(child: _dialogue(context, _talk!)),
                            ),
                          if (_paused && _realmHere != null)
                            Positioned.fill(
                              child: PauseOverlay(
                                world: _realmHere!,
                                onResume: _togglePause,
                                onLeave: () {
                                  final w = _realmHere!;
                                  _flashThen(
                                    p.world(w),
                                    () => _returnToHub(near: w),
                                  );
                                },
                                onSkip: () => _finishRealm(
                                  _realmHere!,
                                  goToProject: true,
                                ),
                              ),
                            ),
                          if (_boonChoice != null)
                            Positioned.fill(
                              child: BoonPicker(
                                choices: _boonChoice!,
                                stacks: engine.player.stacks,
                                onPick: _pickBoon,
                              ),
                            ),
                          if (_results != null)
                            Positioned.fill(
                              child: RealmRewardCard(
                                world: _results!.world,
                                elapsed: _results!.elapsed,
                                kills: _results!.kills,
                                hits: _results!.hits,
                                onViewProject: () => _finishRealm(
                                  _results!.world,
                                  goToProject: true,
                                ),
                                onReturnHub: () => _finishRealm(
                                  _results!.world,
                                  goToProject: false,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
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

    return Semantics(container: true, label: s.dungeonLabel, child: playfield);
  }

  Widget? _prompt(BuildContext context) {
    if (_talk != null ||
        _paused ||
        _popupOpen ||
        _results != null ||
        _boonChoice != null ||
        engine.dead ||
        _flash != null) {
      return null;
    }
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
        engine.map.isHub ? s.worldKind(prop.world!) : s.realmClearedTitle,
        engine.map.isHub
            ? '${s.dungeonEnter} · ${s.worldGenre(prop.world!)}'
            : s.viewProject,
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
      PropKind.portal => 2.2,
      PropKind.crystal => 2.0,
      PropKind.sage => 1.25,
      _ => 0.2,
    };
    final x = (prop.at.x + 0.5 - engine.camera.dx) * _tile;
    final y = (prop.at.y - above - engine.camera.dy) * _tile;
    final w = math.min(250.0, _view.width - 16);
    final blurb = prop.world != null && engine.map.isHub
        ? s.worldBlurb(prop.world!)
        : null;
    final project = prop.kind == PropKind.portal && engine.map.isHub;
    final card = PromptCard(
      key: const ValueKey('dungeon-prompt'),
      name: name,
      kind: kind,
      blurb: blurb,
      verb: verb,
      color: color,
      alternative: project ? s.viewProject : null,
      onAlternative: () => _openProp(prop),
      onTap: () {
        widget.focusNode.requestFocus();
        engine.interact();
        _wake();
      },
    );
    return Positioned.fill(
      child: CustomSingleChildLayout(
        delegate: PromptPlacement(
          prop: Offset(x, (prop.at.y + 0.3 - engine.camera.dy) * _tile),
          top: y,
          below: (engine.player.y + 1.15 - engine.camera.dy) * _tile,
          side: _tile * 0.95,
          width: w,
        ),
        child: card,
      ),
    );
  }

  Widget? _bossBar(BuildContext context) {
    final w = engine.map.realm;
    final boss = engine.boss;
    if (w == null || boss == null || engine.active != engine.chamberCount - 1) {
      return null;
    }
    final p = _hud;
    final s = stringsOf(context);
    final color = p.world(w);
    final frac = (boss.hp / boss.maxHp).clamp(0.0, 1.0);
    return Positioned(
      left: 0,
      right: 0,
      top: 20,
      child: IgnorePointer(
        child: Center(
          child: SizedBox(
            width: math.min(460.0, _view.width - 420).clamp(200.0, 460.0),
            child: BossBar(
              name: s.bossName(w),
              color: color,
              fraction: frac,
              enraged: frac <= 0.5,
            ),
          ),
        ),
      ),
    );
  }

  Widget? _bannerOverlay(BuildContext context) {
    final b = _banner;
    if (b == null) return null;
    final age = _uiTime - b.startedAt;
    if (age < 0 || age > b.duration) return null;
    final fadeOut = b.duration - 0.7;
    final a = !engine.motion
        ? 1.0
        : (age < 0.35
              ? age / 0.35
              : (age > fadeOut ? (b.duration - age) / 0.7 : 1.0));
    final op = a.clamp(0.0, 1.0);
    return Positioned(
      left: 24,
      right: 24,
      top: _view.height * 0.09,
      child: IgnorePointer(
        child: Opacity(
          opacity: op,
          child: Column(
            children: [
              if (b.kicker != null) ...[
                Text(
                  b.kicker!,
                  style: hudStyle(size: 13, color: b.color, letterSpacing: 4),
                ),
                const SizedBox(height: 6),
              ],
              Text(
                b.title,
                textAlign: TextAlign.center,
                style: displayStyle(
                  size: isPhone(context) ? 24 : 34,
                  color: Colors.white,
                  shadows: [
                    Shadow(
                      color: b.color.withValues(alpha: 0.9),
                      blurRadius: 24,
                    ),
                    const Shadow(color: Colors.black, blurRadius: 8),
                  ],
                ),
              ),
              if (b.subtitle != null) ...[
                const SizedBox(height: 8),
                Text(
                  b.subtitle!,
                  textAlign: TextAlign.center,
                  style: bodyStyle(size: 15, color: _hud.ink),
                ),
              ],
              const SizedBox(height: 10),
              Container(
                width: 220 * op,
                height: 2,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      b.color.withValues(alpha: 0),
                      b.color,
                      b.color.withValues(alpha: 0),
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
                  child: Image.asset(
                    talk.portrait!,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.none,
                  ),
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
