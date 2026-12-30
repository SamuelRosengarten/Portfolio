import 'dart:collection';
import 'dart:math' as math;
import 'dart:ui' show Offset;

import '../theme/palette.dart';

/// A tile coordinate on the dungeon grid.
typedef Cell = math.Point<int>;

enum Dir {
  up(0, -1),
  down(0, 1),
  left(-1, 0),
  right(1, 0);

  const Dir(this.dx, this.dy);
  final int dx;
  final int dy;

  Cell from(Cell c) => Cell(c.x + dx, c.y + dy);
}

/// The named areas of the hub. The four world alcoves each hold the portal to
/// one realm; the hall is where the player starts.
enum Room {
  hall,
  shrine,
  undercroft,
  synapse,
  centuries,
  canada,
  alef,
  corridor,
}

Room? roomOfWorld(World w) => switch (w) {
  World.synapse => Room.synapse,
  World.centuries => Room.centuries,
  World.canada => Room.canada,
  World.alef => Room.alef,
};

World? worldOfRoom(Room r) => switch (r) {
  Room.synapse => World.synapse,
  Room.centuries => World.centuries,
  Room.canada => World.canada,
  Room.alef => World.alef,
  _ => null,
};

enum PropKind { portal, sage, chest, crystal, brazier, pillar }

/// Something that stands on a tile and blocks it. Walking up to one that can
/// be used (a portal, the sage, the chest, the crystal) and pressing E uses it.
class Prop {
  const Prop(this.kind, this.at, {this.world});

  final PropKind kind;
  final Cell at;
  final World? world;

  bool get usable => kind != PropKind.brazier && kind != PropKind.pillar;

  /// The middle of the tile, in tile units.
  Offset get center => Offset(at.x + 0.5, at.y + 0.5);
}

/// An inclusive rectangle of tiles.
class Area {
  const Area(this.left, this.top, this.right, this.bottom);

  final int left;
  final int top;
  final int right;
  final int bottom;

  bool contains(Cell c) =>
      c.x >= left && c.x <= right && c.y >= top && c.y <= bottom;

  /// Whether a point in tile units lies at least [margin] tiles inside.
  bool containsPoint(Offset p, {double margin = 0}) =>
      p.dx >= left + margin &&
      p.dx <= right + 1 - margin &&
      p.dy >= top + margin &&
      p.dy <= bottom + 1 - margin;

  Offset get center => Offset((left + right + 1) / 2, (top + bottom + 1) / 2);
}

enum EnemyKind { inkblot, wisp, sentinel, boss }

/// Where an enemy appears when its chamber wakes, in tile units.
class Spawn {
  const Spawn(this.kind, this.x, this.y);
  final EnemyKind kind;
  final double x;
  final double y;
}

/// A room of a realm. Stepping well inside shuts its doors and wakes its
/// enemies; the doors open again when they are all down.
class Chamber {
  Chamber(this.area, this.spawns, {this.boss = false});

  final Area area;
  final List<Spawn> spawns;
  final bool boss;

  /// The corridor tiles just outside the room, closed while it is awake.
  final List<Cell> gates = [];
}

/// One level: which tiles are floor, what stands where, and (in a realm) the
/// chambers to clear. The hub is the level with no [realm].
class LevelMap {
  LevelMap._(this.id, this.width, this.height, {this.realm})
    : _floor = List.generate(height, (_) => List.filled(width, false));

  final String id;
  final int width;
  final int height;

  /// The project this level belongs to, or null for the hub.
  final World? realm;

  final List<List<bool>> _floor;

  final List<Prop> props = [];
  final Map<Cell, Prop> _propAt = {};

  /// Hub only: the rooms, in the order they are checked.
  final Map<Room, Area> rooms = {};
  final List<Area> corridors = [];

  /// Torches fixed to walls that face the camera.
  final List<Cell> torches = [];

  /// Coins lying around at the start.
  final List<Cell> coins = [];

  /// Hub only: harmless inkblots to squash.
  final List<Spawn> critters = [];

  /// Cloth banners on the walls that face the camera, clear of the torches.
  late final List<Cell> banners = [
    for (var y = 0; y < height; y++)
      for (var x = 1; x < width - 1; x++)
        if (x % 4 == 3 && _hangs(x, y)) Cell(x, y),
  ];

  bool _hangs(int x, int y) {
    for (var i = -1; i <= 1; i++) {
      if (isFloor(Cell(x + i, y)) || !isFloor(Cell(x + i, y + 1))) return false;
    }
    return !torches.contains(Cell(x, y)) &&
        !props.any((p) => (p.at.x - x).abs() <= 1 && p.at.y == y + 1);
  }

  /// The hall runner, in the hub.
  Area? carpet;

  /// Where the player starts, in tile units.
  Offset spawn = Offset.zero;

  /// Hub only: a practice dummy in the Great Hall for testing combos.
  Offset? dummy;

  final List<Chamber> chambers = [];

  /// A realm's exit portal, sealed until every chamber is clear.
  Prop? exit;

  bool get isHub => realm == null;

  bool inBounds(Cell c) => c.x >= 0 && c.y >= 0 && c.x < width && c.y < height;

  bool isFloor(Cell c) => inBounds(c) && _floor[c.y][c.x];

  Prop? propAt(Cell c) => _propAt[c];

  /// Floor with nothing standing on it.
  bool isOpen(Cell c) => isFloor(c) && _propAt[c] == null;

  Prop portalOf(World w) =>
      props.firstWhere((p) => p.kind == PropKind.portal && p.world == w);

  Prop get crystal => props.firstWhere((p) => p.kind == PropKind.crystal);

  Room roomAt(Cell c) {
    for (final e in rooms.entries) {
      if (e.value.contains(c)) return e.key;
    }
    return Room.corridor;
  }

  /// The chamber whose room contains [c], or -1.
  int chamberAt(Cell c) {
    for (var i = 0; i < chambers.length; i++) {
      if (chambers[i].area.contains(c)) return i;
    }
    return -1;
  }

  void _carve(Area a) {
    for (var y = a.top; y <= a.bottom; y++) {
      for (var x = a.left; x <= a.right; x++) {
        _floor[y][x] = true;
      }
    }
  }

  void _put(Prop p) {
    props.add(p);
    _propAt[p.at] = p;
  }

  /// The shortest walk from [from] to [to] over open tiles, not counting
  /// [from]. Returns null when there is none.
  List<Cell>? path(Cell from, Cell to) {
    if (from == to) return const [];
    final prev = <Cell, Cell>{};
    final queue = Queue<Cell>()..add(from);
    final seen = {from};
    while (queue.isNotEmpty) {
      final c = queue.removeFirst();
      for (final d in Dir.values) {
        final n = d.from(c);
        if (seen.contains(n) || !isOpen(n)) continue;
        seen.add(n);
        prev[n] = c;
        if (n == to) {
          final out = <Cell>[n];
          var k = c;
          while (k != from) {
            out.add(k);
            k = prev[k]!;
          }
          return out.reversed.toList();
        }
        queue.add(n);
      }
    }
    return null;
  }
}

/// The hub and the four realms. Built once, on first use.
class Levels {
  Levels._();

  static final LevelMap hub = _buildHub();

  static final Map<World, LevelMap> _realms = {};

  static LevelMap realm(World w) =>
      _realms.putIfAbsent(w, () => _buildRealm(w));

  // The hub --------------------------------------------------------------------

  /// One great hall that fits in the opening view. Along its back wall five
  /// alcoves hold the four portals and, in the middle, the save crystal. A
  /// stair south leads to the undercroft, where the bugs and coins are.
  static LevelMap _buildHub() {
    final m = LevelMap._('hub', 31, 26);
    m.rooms.addAll({
      Room.synapse: const Area(6, 5, 8, 6),
      Room.centuries: const Area(10, 5, 12, 6),
      Room.shrine: const Area(14, 5, 16, 6),
      Room.canada: const Area(18, 5, 20, 6),
      Room.alef: const Area(22, 5, 24, 6),
      Room.hall: const Area(5, 7, 25, 15),
      Room.undercroft: const Area(8, 19, 22, 23),
    });
    m.corridors.add(const Area(14, 16, 16, 18));
    for (final a in [...m.rooms.values, ...m.corridors]) {
      m._carve(a);
    }
    m.spawn = const Offset(15.5, 10.9);
    m.dummy = const Offset(8.5, 11.6);
    m.carpet = const Area(15, 7, 15, 15);
    m.torches.addAll(const [
      Cell(5, 6),
      Cell(9, 6),
      Cell(13, 6),
      Cell(17, 6),
      Cell(21, 6),
      Cell(25, 6),
      Cell(11, 18),
      Cell(19, 18),
    ]);
    m.coins.addAll(const [
      Cell(6, 14),
      Cell(24, 14),
      Cell(10, 9),
      Cell(20, 9),
      Cell(15, 13),
      Cell(15, 17),
      Cell(10, 20),
      Cell(12, 22),
      Cell(15, 21),
      Cell(18, 22),
      Cell(20, 20),
      Cell(15, 23),
    ]);
    for (final c in const [
      Cell(22, 11),
      Cell(10, 21),
      Cell(13, 20),
      Cell(17, 20),
      Cell(20, 22),
    ]) {
      m.critters.add(Spawn(EnemyKind.inkblot, c.x + 0.5, c.y + 0.5));
    }

    m._put(const Prop(PropKind.portal, Cell(7, 5), world: World.synapse));
    m._put(const Prop(PropKind.portal, Cell(11, 5), world: World.centuries));
    m._put(const Prop(PropKind.portal, Cell(19, 5), world: World.canada));
    m._put(const Prop(PropKind.portal, Cell(23, 5), world: World.alef));
    m._put(const Prop(PropKind.crystal, Cell(15, 5)));
    m._put(const Prop(PropKind.sage, Cell(12, 8)));
    m._put(const Prop(PropKind.chest, Cell(18, 8)));
    for (final c in const [
      Cell(8, 14),
      Cell(12, 14),
      Cell(18, 14),
      Cell(22, 14),
    ]) {
      m._put(Prop(PropKind.pillar, c));
    }
    for (final c in const [
      Cell(5, 9),
      Cell(25, 9),
      Cell(5, 15),
      Cell(25, 15),
      Cell(8, 19),
      Cell(22, 19),
      Cell(8, 23),
      Cell(22, 23),
    ]) {
      m._put(Prop(PropKind.brazier, c));
    }
    return m;
  }

  // The realms -----------------------------------------------------------------

  /// Every realm is the same three-chamber chain (an antechamber, a pillared
  /// arena and the boss's lair) drawn once in "authoring space" and then
  /// mirrored or turned so the four dungeons do not look alike.
  static const int _aw = 47;
  static const int _ah = 23;

  static const _ante = Area(2, 6, 12, 16);
  static const _arena = Area(17, 4, 29, 18);
  static const _lair = Area(34, 5, 44, 17);

  static const _anteSlots = [(9.5, 8.5), (9.5, 14.5), (11.0, 11.5), (7.5, 6.8)];
  static const _arenaInk = [
    (20.5, 6.5),
    (20.5, 16.5),
    (26.5, 6.5),
    (26.5, 16.5),
    (23.5, 11.5),
    (19.0, 11.5),
    (28.0, 11.5),
  ];
  static const _arenaWisp = [(23.5, 5.6), (23.5, 17.6), (18.6, 5.6)];
  static const _arenaSent = [(23.5, 8.5), (23.5, 14.5)];

  static LevelMap _buildRealm(World w) {
    final (flip, turn, ante, arenaInk, arenaWisp, arenaSent) = switch (w) {
      World.synapse => (false, false, 3, 4, 1, 1),
      World.centuries => (false, true, 3, 3, 2, 1),
      World.canada => (true, false, 4, 5, 1, 2),
      World.alef => (true, true, 4, 4, 3, 2),
    };

    Cell cell(int x, int y) {
      final fx = flip ? _aw - 1 - x : x;
      return turn ? Cell(y, fx) : Cell(fx, y);
    }

    Offset pt(double x, double y) {
      final fx = flip ? _aw - x : x;
      return turn ? Offset(y, fx) : Offset(fx, y);
    }

    Area area(Area a) {
      final p = cell(a.left, a.top);
      final q = cell(a.right, a.bottom);
      return Area(
        math.min(p.x, q.x),
        math.min(p.y, q.y),
        math.max(p.x, q.x),
        math.max(p.y, q.y),
      );
    }

    Spawn spawn(EnemyKind k, double x, double y) {
      final o = pt(x, y);
      return Spawn(k, o.dx, o.dy);
    }

    final m = LevelMap._(
      'realm-${w.name}',
      turn ? _ah : _aw,
      turn ? _aw : _ah,
      realm: w,
    );

    // Rooms and the corridors between them.
    final a1 = area(_ante);
    final a2 = area(_arena);
    final a3 = area(_lair);
    m._carve(a1);
    m._carve(a2);
    m._carve(a3);
    m._carve(area(const Area(13, 10, 16, 12)));
    m._carve(area(const Area(30, 10, 33, 12)));

    m.spawn = pt(5.5, 11.5);

    // Pillars and braziers.
    for (final c in const [
      Cell(21, 9),
      Cell(21, 14),
      Cell(26, 9),
      Cell(26, 14),
    ]) {
      m._put(Prop(PropKind.pillar, cell(c.x, c.y)));
    }
    for (final c in const [
      Cell(37, 8),
      Cell(37, 14),
      Cell(41, 8),
      Cell(41, 14),
    ]) {
      m._put(Prop(PropKind.pillar, cell(c.x, c.y)));
    }
    for (final r in const [_ante, _arena, _lair]) {
      for (final c in [
        Cell(r.left, r.top),
        Cell(r.right, r.top),
        Cell(r.left, r.bottom),
        Cell(r.right, r.bottom),
      ]) {
        m._put(Prop(PropKind.brazier, cell(c.x, c.y)));
      }
    }

    // What lives where.
    m.chambers
      ..add(
        Chamber(a1, [
          for (var i = 0; i < ante; i++)
            spawn(EnemyKind.inkblot, _anteSlots[i].$1, _anteSlots[i].$2),
        ]),
      )
      ..add(
        Chamber(a2, [
          for (var i = 0; i < arenaInk; i++)
            spawn(EnemyKind.inkblot, _arenaInk[i].$1, _arenaInk[i].$2),
          for (var i = 0; i < arenaWisp; i++)
            spawn(EnemyKind.wisp, _arenaWisp[i].$1, _arenaWisp[i].$2),
          for (var i = 0; i < arenaSent; i++)
            spawn(EnemyKind.sentinel, _arenaSent[i].$1, _arenaSent[i].$2),
        ]),
      )
      ..add(Chamber(a3, [spawn(EnemyKind.boss, 41.5, 11.5)], boss: true));

    // The corridor tiles touching each room are its doors.
    for (final ch in m.chambers) {
      final a = ch.area;
      for (var y = a.top - 1; y <= a.bottom + 1; y++) {
        for (var x = a.left - 1; x <= a.right + 1; x++) {
          final c = Cell(x, y);
          if (a.contains(c) || !m.isFloor(c)) continue;
          final touches = Dir.values.any((d) => a.contains(d.from(c)));
          if (touches) ch.gates.add(c);
        }
      }
    }

    // The exit, against the lair's back wall.
    final exitAt = cell(39, 6);
    m.exit = Prop(PropKind.portal, exitAt, world: w);
    m._put(m.exit!);

    // Torches on every fourth wall tile that faces the room.
    for (var y = 0; y < m.height - 1; y++) {
      for (var x = 0; x < m.width; x++) {
        final c = Cell(x, y);
        if (!m.isFloor(c) && m.isFloor(Cell(x, y + 1)) && x % 4 == 1) {
          m.torches.add(c);
        }
      }
    }
    return m;
  }
}
