import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart' hide Hero;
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
import 'dungeon_sprites.dart';
import 'dungeon_vfx.dart';
import 'boon_picker.dart';
import 'realm_reward_card.dart';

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
    this.unlockedNext,
  });

  final World world;
  final double elapsed;
  final int kills;
  final int hits;
  final World? unlockedNext;
}

/// The playable action-RPG dungeon: a hub with portals to four combat realms,
/// each guarding one portfolio project. Clearing every chamber in a realm
/// unseals its exit onto the project and unlocks the next realm.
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

  /// Opens a realm's project in a window over the game. The game stays
  /// paused until the returned future completes.
  final Future<void> Function(World world) onEnterWorld;

  /// Opens the contact window, the same way.
  final Future<void> Function() onSave;

  @override
  State<DungeonSection> createState() => DungeonSectionState();
}

class DungeonSectionState extends State<DungeonSection>
    with SingleTickerProviderStateMixin {
  final Set<World> _cleared = {};
  final Set<World> _announcedUnlocks = {};
  /// The one knight, handed to every level so boons stay on the character.
  final Hero _hero = Hero();
  late final DungeonEngine _hub = _attach(
    DungeonEngine(cleared: _cleared, hero: _hero),
  );
  late DungeonEngine engine = _hub;

  final DungeonArt _art = DungeonArt();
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
  VoidCallback? _afterFlash;

  Room _room = Room.hall;

  Size _view = Size.zero;
  double _tile = 64;

  /// For tests: the player's tile.
  @visibleForTesting
  Cell get playerCell => engine.playerCell;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
    _loadArt();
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
    // `&off=rims,light` leaves those passes out, to time what each costs;
    // `&perf=1` prints frame build and raster times every few seconds.
    DungeonPainter.labOff = (q['off'] ?? '').split(',').toSet();
    if (q['perf'] == '1') _reportTimings();
    _labWorld = World.values.where((w) => w.name == q['start']).firstOrNull;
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
        _results = _Results(
          world: w,
          elapsed: 142.6,
          kills: 31,
          hits: 4,
          unlockedNext: w.index + 1 < World.values.length
              ? World.values[w.index + 1]
              : null,
        );
      }
      _syncPaused();
    });
  }

  DungeonEngine _attach(DungeonEngine e) => e
    ..motion = _motion
    ..onUse = _onUse
    ..onLocked = _onLocked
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

    // The effect pictures.
    for (final name in Vfx.names) {
      final img = await load('assets/dungeon/vfx/$name.webp');
      if (!mounted) return;
      if (img != null) _art.vfx.images[name] = img;
    }

    // The rendered furniture.
    try {
      final meta = jsonDecode(
        await rootBundle.loadString('assets/dungeon/props/props.json'),
      ) as Map<String, dynamic>;
      for (final e in meta.entries) {
        final img = await load('assets/dungeon/props/${e.key}.webp');
        if (!mounted) return;
        if (img == null) continue;
        final m = e.value as Map<String, dynamic>;
        final pivot = (m['pivot'] as List).cast<num>();
        _art.props[e.key] = PropSprite(
          img,
          Offset(pivot[0].toDouble(), pivot[1].toDouble()),
          (m['meters_per_px'] as num).toDouble(),
        );
      }
    } catch (_) {
      // The drawn shapes stand in.
    }
    _frame.ping();

    // The stone for every biome. The static layer is redrawn as each set
    // arrives; until then the drawn tiles stand in.
    final env = [
      'top',
      'hub_floor',
      'hub_wall',
      for (final w in World.values) ...['${w.name}_floor', '${w.name}_wall'],
    ];
    for (final key in env) {
      final img = await load('assets/dungeon/env/$key.webp');
      if (!mounted) return;
      if (img != null) _art.env[key] = img;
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
    if (_view != Size.zero) engine.follow(_viewTiles, 0);
  }

  void _syncPaused() {
    final p =
        _talk != null ||
        _paused ||
        _popupOpen ||
        _results != null ||
        _boonChoice != null;
    engine.paused = p;
    if (p) engine.releaseAll();
  }

  void _tick(Duration elapsed) {
    var dt = _last == null
        ? 1 / 60
        : ((elapsed - _last!).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = elapsed;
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
        final w = worldOfRoom(room);
        _showBanner(
          kicker: w != null ? s.worldNumber(w.index + 1) : null,
          title: w != null ? s.worldName(w) : s.roomName(room.name),
          color: w != null ? _hud.world(w) : _hud.coin,
        );
        setState(() {});
      }
    }

    if (_banner != null && _uiTime - _banner!.startedAt > _banner!.duration) {
      setState(() => _banner = null);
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
        engine = _attach(
          DungeonEngine(
            level: Levels.realm(w),
            motion: _motion,
            cleared: _cleared,
            hero: _hero,
          )..setHeroClass(_heroClass),
        );
        _syncView();
        _syncSprites();
        _showBanner(
          kicker: s.worldNumber(w.index + 1),
          title: s.worldName(w),
          color: color,
        );
      });
      _wake();
      if (_lab && _labWorld == w) _playLabScene();
    });
  }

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
    setState(() {
      _paused = false;
      _results = null;
      _boonChoice = null;
      _talk = null;
      _banner = null;
      engine = _hub;
      _room = engine.room;
      _syncView();
    });
    _syncSprites();
    _wake();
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

  void _onLocked(Prop prop) {
    final w = prop.world;
    if (w == null || w.index == 0) return;
    final prev = World.values[w.index - 1];
    final s = stringsOf(context);
    setState(() {
      _showBanner(title: s.dungeonSealed(prev), color: _hud.dim, duration: 2.2);
    });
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

  /// Opens a window over the game and keeps the fight frozen until it is
  /// closed. [open] shows the window and completes when it is dismissed.
  Future<void> _showPopup(Future<void> Function() open) async {
    if (_popupOpen) return;
    setState(() {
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
          World? unlockedNext;
          if (w.index + 1 < World.values.length) {
            final next = World.values[w.index + 1];
            if (_announcedUnlocks.add(next)) unlockedNext = next;
          }
          setState(() {
            _banner = null;
            _results = _Results(
              world: w,
              elapsed: engine.elapsed,
              kills: engine.kills,
              hits: engine.hitsTaken,
              unlockedNext: unlockedNext,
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

    if (event is KeyDownEvent) {
      if (k == LogicalKeyboardKey.escape) {
        if (_talk != null) {
          setState(() {
            _talk = null;
            _syncPaused();
          });
        } else if (_results != null || _boonChoice != null) {
          return KeyEventResult.handled;
        } else if (!engine.map.isHub) {
          setState(() {
            _paused = !_paused;
            _syncPaused();
          });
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
          if (size != _view) {
            _view = size;
            _tile = tileFor(size);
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
                      cursor: !touch && _focused && !overlayOpen
                          ? SystemMouseCursors.precise
                          : SystemMouseCursors.click,
                      onHover: touch
                          ? null
                          : (e) {
                              if (!overlayOpen) _aimAt(e.localPosition);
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
                        child: RepaintBoundary(
                          child: CustomPaint(
                            isComplex: true,
                            willChange: true,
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
                if (touch)
                  Positioned.fill(
                    child: Container(
                      color: const Color(0xAA050409),
                      alignment: Alignment.center,
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(20),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: GamePanel(
                            glow: p.coin,
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.computer_rounded,
                                  size: 36,
                                  color: p.coin,
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  s.desktopOnlyTitle,
                                  textAlign: TextAlign.center,
                                  style: displayStyle(
                                    size: 20,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  s.desktopOnlyBody,
                                  textAlign: TextAlign.center,
                                  style: bodyStyle(
                                    size: 14.5,
                                    color: p.dim,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                if (!touch) ...[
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
                  Positioned(
                    left: 20,
                    top: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListenableBuilder(
                          listenable: _frame,
                          builder: (context, _) => _QuestCard(
                            room: _room,
                            engine: engine,
                            clearedCount: _cleared.length,
                          ),
                        ),
                        if (!overlayOpen) ...[
                          const SizedBox(height: 8),
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: math.max(220.0, size.width - 200),
                            ),
                            child: _ClassSelector(
                              selected: _heroClass,
                              onSelect: _selectClass,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Positioned(
                    right: 20,
                    top: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _Minimap(engine: engine, frame: _frame),
                        if (!engine.map.isHub && _results == null) ...[
                          const SizedBox(height: 8),
                          _PauseButton(
                            onPressed: () {
                              setState(() {
                                _paused = !_paused;
                                _syncPaused();
                              });
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!overlayOpen)
                    Positioned(
                      left: 16,
                      right: 16,
                      bottom: 14,
                      child: IgnorePointer(
                        child: Center(
                          child: ListenableBuilder(
                            listenable: _frame,
                            builder: (context, _) =>
                                _AbilityBar(engine: engine),
                          ),
                        ),
                      ),
                    ),
                  if (!_focused && !overlayOpen)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 92,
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
                                style: bodyStyle(size: 15, color: p.ink),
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
                  if (_paused && engine.map.realm != null)
                    Positioned.fill(
                      child: _PauseOverlay(
                        world: engine.map.realm!,
                        onResume: () {
                          setState(() {
                            _paused = false;
                            _syncPaused();
                          });
                          widget.focusNode.requestFocus();
                        },
                        onLeave: () => _flashThen(
                          p.world(engine.map.realm!),
                          () => _returnToHub(near: engine.map.realm!),
                        ),
                        onSkip: () =>
                            _finishRealm(engine.map.realm!, goToProject: true),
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
                        unlockedNext: _results!.unlockedNext,
                        onViewProject: () =>
                            _finishRealm(_results!.world, goToProject: true),
                        onReturnHub: () =>
                            _finishRealm(_results!.world, goToProject: false),
                      ),
                    ),
                ],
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
    final sealed =
        prop.kind == PropKind.portal &&
        engine.map.isHub &&
        !engine.unlocked(prop.world!);

    final (
      String name,
      String kind,
      String verb,
      Color color,
    ) = switch (prop.kind) {
      PropKind.portal =>
        sealed
            ? (
                s.worldName(prop.world!),
                s.dungeonSealed(World.values[prop.world!.index - 1]),
                s.questLocked,
                p.dim,
              )
            : (
                s.worldName(prop.world!),
                engine.map.isHub
                    ? s.worldKind(prop.world!)
                    : s.realmClearedTitle,
                engine.map.isHub ? s.dungeonEnter : s.viewProject,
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
    final blurb = prop.world != null && engine.map.isHub && !sealed
        ? s.worldBlurb(prop.world!)
        : null;
    final need = (blurb != null ? 190.0 : 110.0) * (w < 250 ? 1.15 : 1);
    final card = _PromptCard(
      key: const ValueKey('dungeon-prompt'),
      name: name,
      kind: kind,
      blurb: blurb,
      verb: verb,
      color: color,
      locked: sealed,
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
    final below = (engine.player.y + 1.15 - engine.camera.dy) * _tile;
    return Positioned(
      left: clampX(x - w / 2),
      top: clampY(below),
      width: w,
      child: card,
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
          child: Container(
            width: math.min(340.0, _view.width - 420).clamp(180.0, 340.0),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xD90B0910),
              border: Border.all(color: color.withValues(alpha: 0.7)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  s.bossName(w).toUpperCase(),
                  style: hudStyle(size: 11, color: color, letterSpacing: 2),
                ),
                const SizedBox(height: 6),
                ClipRect(
                  child: Container(
                    height: 8,
                    color: const Color(0xFF201B29),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: frac,
                      child: Container(color: color),
                    ),
                  ),
                ),
              ],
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
      top: _view.height * 0.2,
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
                  size: isPhone(context) ? 28 : 44,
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
    required this.clearedCount,
  });

  final Room room;
  final DungeonEngine engine;
  final int clearedCount;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    final s = stringsOf(context);
    final realm = engine.map.realm;
    final w = realm ?? worldOfRoom(room);
    final color = w != null ? p.world(w) : p.coin;
    final name = w != null ? s.worldName(w) : s.roomName(room.name);
    Widget line(IconData icon, String text, bool done) => Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            done ? Icons.check_circle : icon,
            size: 15,
            color: done ? p.mint : p.dim,
          ),
          const SizedBox(width: 8),
          Text(
            text,
            style: bodyStyle(size: 13.5, color: done ? p.mint : p.ink),
          ),
        ],
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 18, 14),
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
            style: hudStyle(size: 12, color: color, letterSpacing: 2),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < engine.player.maxHp; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 3),
                  child: Icon(
                    i < engine.player.hp
                        ? Icons.favorite
                        : Icons.favorite_border,
                    size: 15,
                    color: i < engine.player.hp ? p.pink : p.dim,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                s.levelLabel(engine.player.level),
                style: hudStyle(size: 11, color: p.coin, letterSpacing: 1),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 84,
                height: 6,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xFF241F2E),
                    border: Border.all(color: p.coin.withValues(alpha: 0.5)),
                  ),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: engine.player.xpFraction,
                      child: ColoredBox(color: p.coin),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (engine.player.boons.isNotEmpty) ...[
            const SizedBox(height: 6),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final MapEntry(key: b, value: n)
                    in engine.player.boons.entries)
                  Tooltip(
                    message: '${s.boonName(b)} · ${s.boonRank(n)}',
                    child: Container(
                      margin: const EdgeInsets.only(right: 4),
                      padding: const EdgeInsets.fromLTRB(4, 2, 5, 2),
                      decoration: BoxDecoration(
                        color: boonColor(b).withValues(alpha: 0.14),
                        border: Border.all(
                          color: boonColor(b).withValues(alpha: 0.6),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(boonIcon(b), size: 12, color: boonColor(b)),
                          if (n > 1) ...[
                            const SizedBox(width: 2),
                            Text(
                              '$n',
                              style: hudStyle(size: 10, color: boonColor(b)),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (engine.map.isHub) ...[
            line(
              Icons.shield_outlined,
              s.dungeonRealms(clearedCount, World.values.length),
              clearedCount == World.values.length,
            ),
            line(
              Icons.bug_report_outlined,
              s.dungeonBugs(engine.bugsSquashed, engine.bugsTotal),
              engine.bugsSquashed == engine.bugsTotal,
            ),
            line(
              Icons.toll_outlined,
              s.dungeonCoins(engine.coinsFound, engine.coinsTotal),
              engine.hubCoinsDone,
            ),
          ] else ...[
            line(
              Icons.door_front_door_outlined,
              s.chambersDone(engine.chambersCleared, engine.chamberCount),
              engine.realmCleared,
            ),
            if (engine.active >= 0)
              line(
                Icons.warning_amber_rounded,
                s.enemiesLeft(engine.enemiesLeft),
                false,
              )
            else if (engine.realmCleared)
              line(Icons.auto_awesome, s.realmClearedTitle, true),
            if (engine.streak >= 2)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  s.comboStreak(engine.streak).toUpperCase(),
                  style: hudStyle(size: 11, color: p.coin, letterSpacing: 1.5),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _Minimap extends StatelessWidget {
  const _Minimap({required this.engine, required this.frame});

  final DungeonEngine engine;
  final Listenable frame;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    final map = engine.map;
    final scale = math.min(168.0 / map.width, 132.0 / map.height);
    final width = map.width * scale;
    final height = map.height * scale;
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

class _PauseButton extends StatelessWidget {
  const _PauseButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    return Semantics(
      button: true,
      label: stringsOf(context).pausedTitle,
      child: GestureDetector(
        onTap: onPressed,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xD90B0910),
              border: Border.all(color: p.edge.withValues(alpha: 0.5)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.pause_rounded, size: 15, color: p.ink),
                const SizedBox(width: 6),
                Text('ESC', style: hudStyle(size: 10, color: p.dim)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Color _classAccent(HeroClass c) => switch (c) {
  HeroClass.vanguard => const Color(0xFFFFD878),
  HeroClass.arcanist => const Color(0xFF9CD4FF),
  HeroClass.shadow => const Color(0xFFDE8BFF),
};

class _ClassSelector extends StatelessWidget {
  const _ClassSelector({required this.selected, required this.onSelect});

  final HeroClass selected;
  final ValueChanged<HeroClass> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    final s = stringsOf(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final c in HeroClass.values)
          _ClassPill(
            key: ValueKey('class-${c.name}'),
            index: c.index + 1,
            label: s.heroClassName(c),
            color: _classAccent(c),
            active: selected == c,
            dim: p.dim,
            edge: p.edge,
            onTap: () => onSelect(c),
          ),
      ],
    );
  }
}

class _ClassPill extends StatelessWidget {
  const _ClassPill({
    super.key,
    required this.index,
    required this.label,
    required this.color,
    required this.active,
    required this.dim,
    required this.edge,
    required this.onTap,
  });

  final int index;
  final String label;
  final Color color;
  final bool active;
  final Color dim;
  final Color edge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: active
                ? color.withValues(alpha: 0.18)
                : const Color(0xD90B0910),
            border: Border.all(
              color: (active ? color : edge).withValues(
                alpha: active ? 0.95 : 0.45,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  border: Border.all(
                    color: (active ? color : dim).withValues(alpha: 0.7),
                  ),
                  color: color.withValues(alpha: active ? 0.25 : 0.06),
                ),
                child: Text(
                  '$index',
                  style: hudStyle(
                    size: 9,
                    color: active ? color : dim,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label.toUpperCase(),
                style: hudStyle(
                  size: 9.5,
                  color: active ? Colors.white : dim,
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AbilityBar extends StatelessWidget {
  const _AbilityBar({required this.engine});

  final DungeonEngine engine;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    final s = stringsOf(context);
    final h = engine.player;
    final cls = h.heroClass;
    final accent = _classAccent(cls);
    final dashMax = engine.activeDashCooldown;
    final bashMax = engine.activeBashCooldown;
    final dashReady = 1 - (h.dashCd / dashMax).clamp(0.0, 1.0);
    final bashReady = 1 - (h.bashCd / bashMax).clamp(0.0, 1.0);
    final novaReady = (h.charge / 100).clamp(0.0, 1.0);
    final activeCombo = (h.attacking || h.comboWindow > 0) ? h.combo + 1 : 0;

    Widget slot({
      required String keyLabel,
      required String name,
      required double fill,
      required Color color,
      required bool lit,
      String? status,
      int? comboStep,
    }) {
      return Container(
        constraints: const BoxConstraints(minWidth: 96),
        padding: const EdgeInsets.fromLTRB(9, 6, 9, 7),
        decoration: BoxDecoration(
          color: const Color(0xD90B0910),
          border: Border.all(
            color: (lit ? color : p.edge).withValues(alpha: lit ? 0.95 : 0.4),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    border: Border.all(color: color.withValues(alpha: 0.7)),
                    color: color.withValues(alpha: lit ? 0.25 : 0.08),
                  ),
                  child: Text(
                    keyLabel,
                    style: hudStyle(size: 9.5, color: color, letterSpacing: 1),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  name,
                  style: bodyStyle(
                    size: 12,
                    color: lit ? Colors.white : p.dim,
                    weight: FontWeight.w500,
                  ),
                ),
                if (status != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    status,
                    style: hudStyle(
                      size: 9,
                      color: lit ? color : p.dim,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 5),
            if (comboStep != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 1; i <= 3; i++) ...[
                    if (i > 1) const SizedBox(width: 3),
                    Container(
                      width: 26,
                      height: 3,
                      color: i <= comboStep ? color : const Color(0xFF221D2B),
                    ),
                  ],
                ],
              )
            else
              SizedBox(
                width: 84,
                height: 3,
                child: Stack(
                  children: [
                    Container(color: const Color(0xFF221D2B)),
                    FractionallySizedBox(
                      widthFactor: fill.clamp(0.0, 1.0),
                      child: Container(
                        color: lit ? color : color.withValues(alpha: 0.5),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: [
            slot(
              keyLabel: 'LMB',
              name: s.primaryAbility(cls),
              fill: h.attacking ? 1.0 : (h.comboWindow > 0 ? 0.65 : 1.0),
              color: accent,
              lit: activeCombo > 0,
              status: activeCombo > 0 ? '$activeCombo/3' : null,
              comboStep: activeCombo,
            ),
            slot(
              keyLabel: 'SPACE',
              name: s.dashAbility(cls),
              fill: dashReady,
              color: const Color(0xFFBFE3FF),
              lit: dashReady >= 1,
              status: h.dashCd > 0.05
                  ? '${h.dashCd.toStringAsFixed(1)}s'
                  : null,
            ),
            slot(
              keyLabel: 'RMB/F',
              name: s.secondaryAbility(cls),
              fill: bashReady,
              color: cls == HeroClass.vanguard
                  ? const Color(0xFF9FD8FF)
                  : accent,
              lit: bashReady >= 1,
              status: h.bashCd > 0.05
                  ? '${h.bashCd.toStringAsFixed(1)}s'
                  : null,
            ),
            slot(
              keyLabel: 'Q',
              name: s.ultAbility(cls),
              fill: novaReady,
              color: p.coin,
              lit: novaReady >= 1,
              status: '${h.charge.round().clamp(0, 100)}%',
            ),
          ],
        ),
        const SizedBox(height: 6),
        _Chip(text: s.dungeonControls, color: p.dim),
      ],
    );
  }
}

class _PauseOverlay extends StatelessWidget {
  const _PauseOverlay({
    required this.world,
    required this.onResume,
    required this.onLeave,
    required this.onSkip,
  });

  final World world;
  final VoidCallback onResume;
  final VoidCallback onLeave;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final p = _hud;
    final s = stringsOf(context);
    final c = p.world(world);
    return Container(
      color: const Color(0xB3050409),
      alignment: Alignment.center,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: GamePanel(
          glow: c,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Eyebrow(s.worldName(world), color: c),
              const SizedBox(height: 6),
              Text(
                s.pausedTitle,
                style: displayStyle(size: 28, color: Colors.white),
              ),
              const SizedBox(height: 20),
              GameButton(
                label: s.pauseResume,
                icon: Icons.play_arrow_rounded,
                color: c,
                onPressed: onResume,
              ),
              const SizedBox(height: 10),
              GameButton(
                label: s.pauseLeave,
                icon: Icons.door_back_door_outlined,
                color: p.dim,
                onPressed: onLeave,
              ),
              const SizedBox(height: 10),
              GameButton(
                label: s.pauseSkip,
                icon: Icons.fast_forward_rounded,
                color: p.coin,
                onPressed: onSkip,
              ),
            ],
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
    this.locked = false,
  });

  final String name;
  final String kind;
  final String? blurb;
  final String verb;
  final Color color;
  final VoidCallback onTap;
  final bool locked;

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
                    child: locked
                        ? Icon(Icons.lock_outline, size: 12, color: color)
                        : Text('E', style: hudStyle(size: 11, color: color)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      verb.toUpperCase(),
                      style: hudStyle(
                        size: 11,
                        color: Colors.white,
                        letterSpacing: 1.5,
                      ),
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
