import 'dart:collection';
import 'dart:math' as math;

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

/// The named areas of the dungeon. The four world rooms each hold the portal
/// to one project; the hall is where the player starts.
enum Room { hall, shrine, synapse, centuries, canada, alef, corridor }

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

/// Something that stands on a tile and blocks it. Walking into one that can
/// be used (a portal, the sage, the chest, the crystal) uses it.
class Prop {
  const Prop(this.kind, this.at, {this.world});

  final PropKind kind;
  final Cell at;
  final World? world;

  bool get usable => kind != PropKind.brazier && kind != PropKind.pillar;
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
}

/// The whole level: which tiles are floor, what stands where, and where the
/// coins and bugs start. Laid out as a hub: the hall in the middle, the save
/// shrine north of it, and one project room in each corner.
class DungeonMap {
  DungeonMap._();

  static final DungeonMap instance = DungeonMap._().._build();

  static const int width = 31;
  static const int height = 23;

  final List<List<bool>> _floor = List.generate(
    height,
    (_) => List.filled(width, false),
  );

  final List<Prop> props = [];
  final Map<Cell, Prop> _propAt = {};

  /// The rooms, in the order they are checked. Corridors are what is left.
  final Map<Room, Area> rooms = {
    Room.synapse: const Area(1, 1, 7, 6),
    Room.centuries: const Area(23, 1, 29, 6),
    Room.canada: const Area(1, 16, 7, 21),
    Room.alef: const Area(23, 16, 29, 21),
    Room.shrine: const Area(12, 1, 18, 4),
    Room.hall: const Area(10, 7, 20, 15),
  };

  static const corridors = [
    Area(14, 5, 16, 6),
    Area(3, 7, 5, 15),
    Area(25, 7, 27, 15),
    Area(6, 10, 9, 12),
    Area(21, 10, 24, 12),
  ];

  final Cell spawn = const Cell(15, 12);

  /// Torches fixed to walls that face the camera.
  final List<Cell> torches = const [
    Cell(2, 0),
    Cell(6, 0),
    Cell(24, 0),
    Cell(28, 0),
    Cell(13, 0),
    Cell(17, 0),
    Cell(11, 6),
    Cell(19, 6),
    Cell(1, 15),
    Cell(7, 15),
    Cell(23, 15),
    Cell(29, 15),
    Cell(7, 9),
    Cell(23, 9),
  ];

  final List<Cell> coins = const [
    Cell(2, 5),
    Cell(6, 3),
    Cell(28, 5),
    Cell(24, 3),
    Cell(2, 17),
    Cell(6, 20),
    Cell(28, 17),
    Cell(24, 20),
    Cell(15, 5),
    Cell(4, 12),
    Cell(26, 12),
    Cell(17, 15),
  ];

  final List<Cell> bugs = const [
    Cell(6, 5),
    Cell(24, 5),
    Cell(2, 19),
    Cell(28, 19),
    Cell(19, 13),
  ];

  /// The hall runner, from the spawn point up through the shrine corridor.
  final Area carpet = const Area(15, 5, 15, 14);

  void _build() {
    for (final a in [...rooms.values, ...corridors]) {
      for (var y = a.top; y <= a.bottom; y++) {
        for (var x = a.left; x <= a.right; x++) {
          _floor[y][x] = true;
        }
      }
    }
    void put(Prop p) {
      props.add(p);
      _propAt[p.at] = p;
    }

    put(const Prop(PropKind.portal, Cell(4, 2), world: World.synapse));
    put(const Prop(PropKind.portal, Cell(26, 2), world: World.centuries));
    put(const Prop(PropKind.portal, Cell(4, 19), world: World.canada));
    put(const Prop(PropKind.portal, Cell(26, 19), world: World.alef));
    put(const Prop(PropKind.crystal, Cell(15, 2)));
    put(const Prop(PropKind.sage, Cell(12, 8)));
    put(const Prop(PropKind.chest, Cell(18, 8)));
    for (final c in const [
      Cell(12, 10),
      Cell(18, 10),
      Cell(12, 14),
      Cell(18, 14),
    ]) {
      put(Prop(PropKind.pillar, c));
    }
    for (final c in const [
      Cell(10, 7),
      Cell(20, 7),
      Cell(10, 15),
      Cell(20, 15),
      Cell(1, 1),
      Cell(7, 1),
      Cell(23, 1),
      Cell(29, 1),
      Cell(1, 21),
      Cell(7, 21),
      Cell(23, 21),
      Cell(29, 21),
      Cell(12, 1),
      Cell(18, 1),
    ]) {
      put(Prop(PropKind.brazier, c));
    }
  }

  bool inBounds(Cell c) => c.x >= 0 && c.y >= 0 && c.x < width && c.y < height;

  bool isFloor(Cell c) => inBounds(c) && _floor[c.y][c.x];

  Prop? propAt(Cell c) => _propAt[c];

  /// Floor with nothing standing on it. Bugs and coins are not counted here.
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

  /// The shortest walk from [from] to [to] over open tiles, not counting
  /// [from]. Tiles in [blocked] are avoided. Returns null when there is none.
  List<Cell>? path(Cell from, Cell to, {Set<Cell> blocked = const {}}) {
    if (from == to) return const [];
    final prev = <Cell, Cell>{};
    final queue = Queue<Cell>()..add(from);
    final seen = {from};
    while (queue.isNotEmpty) {
      final c = queue.removeFirst();
      for (final d in Dir.values) {
        final n = d.from(c);
        if (seen.contains(n) || !isOpen(n) || blocked.contains(n)) continue;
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
