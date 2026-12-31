/// The rules of the Synapse OS tower defence, with nothing drawn: guides
/// posted beside a trace, bookings gone wrong marching along it toward the
/// departures desk. Distances are stage pixels on a 384 by 216 board.
library;

import 'dart:math' as math;
import 'dart:ui' show Offset;

/// The three guides, posted as towers.
enum GuideKind {
  /// Quick, one target: throws tickets.
  lea,

  /// Slow, everything in reach: rings a bell.
  marc,

  /// A steady beam of lantern light that slows.
  amira,
}

/// What comes down the traces.
enum FoeKind { duplicate, copy, late, overbook, boss }

enum Phase {
  /// Waiting for the player to call the next wave.
  ready,
  wave,

  /// The desk fell: a short pause, then the wave starts over.
  lost,
  won,
}

/// What a guide does at one level.
class GuideStats {
  const GuideStats({
    required this.cost,
    required this.range,
    required this.damage,
    this.every = 0,
    this.slow = 1,
    this.beams = 0,
  });

  /// To post the guide, or to reach this level from the one before.
  final int cost;
  final double range;

  /// For each hit, or each second for a beam.
  final double damage;

  /// Seconds between throws or rings.
  final double every;

  /// What a beam leaves of a foe's speed, and how many it holds at once.
  final double slow;
  final int beams;
}

const Map<GuideKind, List<GuideStats>> kGuides = {
  GuideKind.lea: [
    GuideStats(cost: 50, range: 56, damage: 8, every: 0.55),
    GuideStats(cost: 45, range: 62, damage: 13, every: 0.48),
    GuideStats(cost: 80, range: 70, damage: 20, every: 0.38),
  ],
  GuideKind.marc: [
    GuideStats(cost: 80, range: 46, damage: 18, every: 1.8),
    GuideStats(cost: 65, range: 52, damage: 30, every: 1.65),
    GuideStats(cost: 100, range: 58, damage: 48, every: 1.5),
  ],
  GuideKind.amira: [
    GuideStats(cost: 65, range: 60, damage: 10, slow: 0.6, beams: 1),
    GuideStats(cost: 55, range: 66, damage: 18, slow: 0.5, beams: 1),
    GuideStats(cost: 85, range: 74, damage: 26, slow: 0.42, beams: 2),
  ],
};

class FoeStats {
  const FoeStats(this.hp, this.speed, this.coins, this.toll, [this.armour = 0]);

  final double hp;
  final double speed;
  final int coins;

  /// Hearts it takes from the desk.
  final int toll;

  /// Taken off every ticket and every ring. Light goes straight through.
  final double armour;
}

const Map<FoeKind, FoeStats> kFoes = {
  FoeKind.duplicate: FoeStats(38, 26, 5, 1),
  FoeKind.copy: FoeStats(13, 33, 2, 1),
  FoeKind.late: FoeStats(32, 46, 5, 1),
  FoeKind.overbook: FoeStats(170, 17, 16, 2, 4),
  FoeKind.boss: FoeStats(1800, 12, 0, kHearts, 2),
};

const int kHearts = 10;
const int kStartCoins = 120;

/// A line the foes walk, measured along its length.
class Trace {
  Trace(this.points) {
    var d = 0.0;
    for (var i = 0; i < points.length; i++) {
      if (i > 0) d += (points[i] - points[i - 1]).distance;
      _at.add(d);
    }
  }

  final List<Offset> points;
  final List<double> _at = [];

  double get length => _at.last;

  Offset at(double d) {
    if (d <= 0) return points.first;
    for (var i = 1; i < points.length; i++) {
      if (d <= _at[i]) {
        final k = (d - _at[i - 1]) / (_at[i] - _at[i - 1]);
        return Offset.lerp(points[i - 1], points[i], k)!;
      }
    }
    return points.last;
  }
}

/// The board: two traces that share their second half, and the pads.
class Board {
  static const double width = 384;
  static const double height = 216;

  /// Where the desk stands, at the end of both traces.
  static const Offset desk = Offset(335, 134);

  static final List<Trace> traces = [
    Trace(const [
      Offset(36, 50),
      Offset(36, 62),
      Offset(116, 62),
      Offset(116, 108),
      Offset(52, 108),
      Offset(52, 162),
      Offset(212, 162),
      Offset(212, 74),
      Offset(276, 74),
      Offset(276, 126),
      Offset(315, 126),
    ]),
    Trace(const [
      Offset(164, 44),
      Offset(164, 162),
      Offset(212, 162),
      Offset(212, 74),
      Offset(276, 74),
      Offset(276, 126),
      Offset(315, 126),
    ]),
  ];

  /// Where guides can be posted: the spot under their feet.
  static const List<Offset> pads = [
    Offset(84, 88),
    Offset(140, 84),
    Offset(84, 138),
    Offset(132, 138),
    Offset(188, 66),
    Offset(188, 118),
    Offset(244, 102),
    Offset(244, 146),
    Offset(300, 92),
    Offset(300, 162),
  ];

  /// The pad next to [from] toward ([dx], [dy]), or [from] itself at the
  /// edge of the board.
  static int step(int from, int dx, int dy) {
    var best = from;
    var score = double.infinity;
    for (var i = 0; i < pads.length; i++) {
      if (i == from) continue;
      final d = pads[i] - pads[from];
      final along = d.dx * dx + d.dy * dy;
      final across = (d.dx * dy).abs() + (d.dy * dx).abs();
      if (along < 8 || across > along * 2.5) continue;
      final s = along + across * 1.6;
      if (s < score) {
        score = s;
        best = i;
      }
    }
    return best;
  }
}

/// Some foes entering one after another.
class Squad {
  const Squad(
    this.kind,
    this.count, {
    this.at = 0,
    this.gap = 1.6,
    this.trace = 0,
  });

  final FoeKind kind;
  final int count;

  /// Seconds into the wave, and between one and the next.
  final double at;
  final double gap;
  final int trace;
}

const List<List<Squad>> kWaves = [
  [Squad(FoeKind.duplicate, 5, gap: 3)],
  [
    Squad(FoeKind.duplicate, 6, gap: 2.2),
    Squad(FoeKind.late, 7, at: 13, gap: 1.4),
  ],
  [
    Squad(FoeKind.duplicate, 7, gap: 2),
    Squad(FoeKind.late, 7, at: 6, gap: 1.8, trace: 1),
    Squad(FoeKind.overbook, 2, at: 13, gap: 6),
  ],
  [
    Squad(FoeKind.overbook, 3, gap: 6),
    Squad(FoeKind.duplicate, 8, at: 4, gap: 2, trace: 1),
    Squad(FoeKind.late, 8, at: 14, gap: 1.2),
    Squad(FoeKind.overbook, 1, at: 21, trace: 1),
  ],
  [
    Squad(FoeKind.duplicate, 6, gap: 1.8),
    Squad(FoeKind.late, 6, at: 6, gap: 1.4, trace: 1),
    Squad(FoeKind.boss, 1, at: 11),
    Squad(FoeKind.overbook, 2, at: 18, gap: 8, trace: 1),
    Squad(FoeKind.duplicate, 5, at: 26, gap: 2.2, trace: 1),
  ],
];

class Guide {
  Guide(this.kind, this.pad, this.spent);

  final GuideKind kind;
  final int pad;

  /// 0 to 2.
  int level = 0;

  /// Coins put into them, part of which comes back on a sale.
  int spent;

  double wait = 0;

  /// Seconds since they last threw or rang, for their pose.
  double since = 9;

  /// Seconds since they were posted or trained, for the flourish.
  double fresh = 0;

  /// Whether they last turned to the left.
  bool left = false;

  /// What the beams are on, for drawing.
  final List<({Foe foe, int half})> beams = [];

  GuideStats get stats => kGuides[kind]![level];
  GuideStats? get next => level < 2 ? kGuides[kind]![level + 1] : null;
  Offset get at => Board.pads[pad];
  int get refund => (spent * 0.75).round();
}

class Foe {
  Foe(this.id, this.kind, this.trace, this.along, this.hp) : maxHp = hp {
    place();
  }

  final int id;
  final FoeKind kind;
  final int trace;
  final double maxHp;
  double hp;

  /// How far down the trace.
  double along;

  /// Where it stands. The boss stands in two places while it is apart.
  final List<Offset> spots = [Offset.zero, Offset.zero];

  /// The boss's two halves: 0 together, 1 fully apart.
  double apart = 0;

  /// Seconds until the halves next part or meet.
  double turn = 0;
  bool parted = false;

  double slow = 1;
  double slowFor = 0;

  /// Seconds since it was last hit, and since it came through the gate.
  double sinceHit = 9;
  double age = 0;
  bool left = false;

  bool get dead => hp <= 0;
  FoeStats get stats => kFoes[kind]!;
  Trace get path => Board.traces[trace];
  double get remaining => path.length - along;

  /// How many places it can be hit in.
  int get halves => apart > 0.3 ? 2 : 1;

  static const double spread = 22;

  void place() {
    final was = spots[0];
    spots[0] = path.at(along + spread * apart);
    spots[1] = path.at(along - spread * apart);
    final dx = spots[0].dx - was.dx;
    if (was != Offset.zero && dx.abs() > 0.01) left = dx < 0;
  }
}

/// A ticket on its way.
class Ticket {
  Ticket(this.at, this.foe, this.half, this.damage);

  Offset at;
  final Foe foe;
  final int half;
  final double damage;
  double age = 0;
}

enum FxKind {
  /// A ticket or a beam landed; [Fx.value] is the damage.
  hit,
  ring,
  stopped,
  heart,
  posted,
  trained,
  sold,
  coins,
  split,
  joined,
  lost,
  waveStart,
  waveClear,
  won,
}

/// Something the view may want to show.
class Fx {
  const Fx(this.kind, this.at, {this.value = 0, this.foe});

  final FxKind kind;
  final Offset at;
  final double value;
  final FoeKind? foe;
}

class SynapseEngine {
  SynapseEngine({int seed = 7}) : _random = math.Random(seed);

  static const double _step = 1 / 60;

  /// Seconds the desk stays dark before the wave starts over, and seconds
  /// of celebration before the realm is done.
  static const double lostFor = 2.4;
  static const double wonFor = 1.5;

  /// An early call is worth the most right after a wave, and nothing once
  /// this many seconds have gone by.
  static const double earlyFor = 20;
  static const int earlyMost = 30;

  final math.Random _random;

  Phase phase = Phase.ready;

  /// The wave being played, or the next one to call.
  int wave = 0;
  int coins = kStartCoins;
  int hearts = kHearts;

  /// Foes stopped and hearts lost over the whole game.
  int stopped = 0;
  int heartsLost = 0;

  /// Times this wave has been lost.
  int tries = 0;

  /// 1 or 2 times.
  double speed = 1;

  /// Seconds played, by the clock on the wall.
  double elapsed = 0;

  /// Seconds in this phase. During a wave these run at [speed].
  double phaseTime = 0;

  final List<Guide?> guides = List.filled(Board.pads.length, null);
  final List<Foe> foes = [];
  final List<Ticket> tickets = [];

  /// What happened since the view last looked. It empties this.
  final List<Fx> fx = [];

  final List<({double at, FoeKind kind, int trace})> _due = [];
  double _spare = 0;
  int _ids = 0;

  bool get hasGuides => guides.any((g) => g != null);
  bool get canStart => phase == Phase.ready && hasGuides;

  /// True once the win has been celebrated.
  bool get done => phase == Phase.won && phaseTime >= wonFor;

  /// Whether the second gate is open, or opens with the wave to come.
  bool get secondGate => wave >= 2;

  int get left => _due.length + foes.length;

  /// The coins for calling the next wave right now.
  int get earlyBonus => phase != Phase.ready || wave == 0 || tries > 0
      ? 0
      : (earlyMost * (1 - phaseTime / earlyFor)).ceil().clamp(0, earlyMost);

  Foe? get boss {
    for (final f in foes) {
      if (f.kind == FoeKind.boss) return f;
    }
    return null;
  }

  // What the player does --------------------------------------------------------

  bool canPost(int pad, GuideKind kind) =>
      _open && guides[pad] == null && coins >= kGuides[kind]!.first.cost;

  bool post(int pad, GuideKind kind) {
    if (!canPost(pad, kind)) return false;
    final cost = kGuides[kind]!.first.cost;
    coins -= cost;
    guides[pad] = Guide(kind, pad, cost)..left = Board.pads[pad].dx > 200;
    fx.add(Fx(FxKind.posted, Board.pads[pad]));
    return true;
  }

  bool canUpgrade(int pad) {
    final next = guides[pad]?.next;
    return _open && next != null && coins >= next.cost;
  }

  bool upgrade(int pad) {
    if (!canUpgrade(pad)) return false;
    final g = guides[pad]!;
    final cost = g.next!.cost;
    coins -= cost;
    g
      ..spent += cost
      ..level += 1
      ..fresh = 0;
    fx.add(Fx(FxKind.trained, g.at, value: g.level.toDouble()));
    return true;
  }

  bool sell(int pad) {
    final g = guides[pad];
    if (!_open || g == null) return false;
    coins += g.refund;
    guides[pad] = null;
    // With nobody left there is always enough to post someone again.
    if (!hasGuides) coins = math.max(coins, kGuides[GuideKind.lea]!.first.cost);
    fx.add(Fx(FxKind.sold, g.at, value: g.refund.toDouble()));
    return true;
  }

  bool get _open => phase == Phase.ready || phase == Phase.wave;

  bool startWave() {
    if (!canStart) return false;
    final bonus = earlyBonus;
    if (bonus > 0) {
      coins += bonus;
      fx.add(Fx(FxKind.coins, Board.desk, value: bonus.toDouble()));
    }
    _due.clear();
    for (final s in kWaves[wave]) {
      for (var i = 0; i < s.count; i++) {
        // A little uneven, so they do not march like a parade.
        final late = i == 0 ? 0.0 : (_random.nextDouble() - 0.5) * 0.3;
        _due.add((at: s.at + i * s.gap + late, kind: s.kind, trace: s.trace));
      }
    }
    _due.sort((a, b) => a.at.compareTo(b.at));
    _enter(Phase.wave);
    fx.add(Fx(FxKind.waveStart, Board.desk, value: wave + 1));
    return true;
  }

  // Time ------------------------------------------------------------------------

  void tick(double dt) {
    final real = dt.clamp(0.0, 0.1);
    if (hasGuides && phase != Phase.won) elapsed += real;
    // Only the wave runs faster: the pauses around it are for reading.
    _spare += real * (phase == Phase.wave ? speed : 1);
    while (_spare >= _step) {
      _spare -= _step;
      _advance(_step);
    }
  }

  void _enter(Phase p) {
    phase = p;
    phaseTime = 0;
  }

  void _advance(double dt) {
    phaseTime += dt;
    for (final g in guides) {
      if (g == null) continue;
      g
        ..since += dt
        ..fresh += dt;
      if (phase != Phase.wave) g.beams.clear();
    }
    switch (phase) {
      case Phase.ready || Phase.won:
        break;
      case Phase.lost:
        if (phaseTime >= lostFor) _again();
      case Phase.wave:
        _arrive();
        for (var i = 0; i < foes.length; i++) {
          _walk(foes[i], dt);
          if (phase != Phase.wave) return;
        }
        for (final g in guides) {
          if (g != null) _work(g, dt);
        }
        _fly(dt);
        foes.removeWhere((f) => f.dead);
        if (foes.isEmpty && _due.isEmpty) _clear();
    }
  }

  /// Each lost try leaves the foes a little weaker, down to half.
  double get _mercy => math.max(0.5, 1 - tries * 0.2);

  void _arrive() {
    while (_due.isNotEmpty && _due.first.at <= phaseTime) {
      final d = _due.removeAt(0);
      foes.add(Foe(_ids++, d.kind, d.trace, 0, kFoes[d.kind]!.hp * _mercy));
    }
  }

  void _walk(Foe f, double dt) {
    if (f.dead) return;
    f
      ..age += dt
      ..sinceHit += dt;
    if (f.slowFor > 0) {
      f.slowFor -= dt;
      if (f.slowFor <= 0) f.slow = 1;
    }
    if (f.kind == FoeKind.boss) _bossTurn(f, dt);
    // The boss is too heavy to be held as firmly as the rest.
    final held = f.kind == FoeKind.boss ? (1 + f.slow) / 2 : f.slow;
    f
      ..along += f.stats.speed * held * dt
      ..place();
    if (f.along + Foe.spread * f.apart < f.path.length) return;

    // It got to the desk.
    f.hp = 0;
    final toll = math.min(f.stats.toll, hearts);
    hearts -= toll;
    heartsLost += toll;
    fx.add(Fx(FxKind.heart, Board.desk, value: toll.toDouble()));
    if (hearts <= 0) {
      tries++;
      foes.clear();
      tickets.clear();
      _due.clear();
      fx.add(const Fx(FxKind.lost, Board.desk));
      _enter(Phase.lost);
    }
  }

  /// Whole until half its health is gone, then parting and meeting by turns.
  void _bossTurn(Foe f, double dt) {
    if (f.hp > f.maxHp / 2) return;
    f.turn -= dt;
    if (f.turn <= 0) {
      f
        ..parted = !f.parted
        ..turn = f.parted ? 7 : 3.5;
      fx.add(Fx(f.parted ? FxKind.split : FxKind.joined, f.spots[0]));
    }
    final to = f.parted ? 1.0 : 0.0;
    f.apart += (to - f.apart).clamp(-dt * 1.4, dt * 1.4);
  }

  /// The foe within reach that is closest to the desk, skipping [but].
  ({Foe foe, int half})? _aim(Guide g, [Foe? but]) {
    ({Foe foe, int half})? best;
    for (final f in foes) {
      if (f.dead || f == but || f.age < 0.3) continue;
      if (best != null && f.remaining >= best.foe.remaining) continue;
      for (var i = 0; i < f.halves; i++) {
        if ((f.spots[i] - g.at).distance <= g.stats.range) {
          best = (foe: f, half: i);
          break;
        }
      }
    }
    return best;
  }

  void _work(Guide g, double dt) {
    final s = g.stats;
    g.wait = math.max(0, g.wait - dt);
    if (g.kind == GuideKind.amira) {
      g.beams.clear();
      for (var i = 0; i < s.beams; i++) {
        final t = _aim(g, g.beams.isEmpty ? null : g.beams.first.foe);
        if (t == null) break;
        g.beams.add(t);
        final f = t.foe;
        if (s.slow <= f.slow || f.slowFor <= 0) f.slow = s.slow;
        f.slowFor = math.max(f.slowFor, 0.4);
        g.left = f.spots[t.half].dx < g.at.dx;
        _hurt(f, s.damage * dt, t.half, light: true);
      }
      if (g.beams.isNotEmpty) g.since = 0;
      return;
    }
    if (g.wait > 0) return;
    final t = _aim(g);
    if (t == null) return;
    g
      ..wait = s.every
      ..since = 0
      ..left = t.foe.spots[t.half].dx < g.at.dx;
    if (g.kind == GuideKind.lea) {
      tickets.add(Ticket(g.at - const Offset(0, 14), t.foe, t.half, s.damage));
      return;
    }
    fx.add(Fx(FxKind.ring, g.at, value: s.range));
    // A copy made by this ring must not be caught by it too.
    final n = foes.length;
    for (var k = 0; k < n; k++) {
      final f = foes[k];
      for (var i = 0; i < f.halves; i++) {
        if (!f.dead && (f.spots[i] - g.at).distance <= s.range) {
          _hurt(f, s.damage, i);
        }
      }
    }
  }

  void _fly(double dt) {
    for (final t in tickets) {
      t.age += dt;
      final to =
          t.foe.spots[t.half < t.foe.halves ? t.half : 0] -
          const Offset(0, 8) -
          t.at;
      final reach = 190 * dt;
      if (to.distance <= reach + 2) {
        _hurt(t.foe, t.damage, t.half);
        t.age = 99;
      } else {
        t.at += to / to.distance * reach;
      }
    }
    // One whose mark is gone flutters off.
    tickets.removeWhere((t) => t.age > 3 || t.foe.dead);
  }

  void _hurt(Foe f, double damage, int half, {bool light = false}) {
    if (f.dead) return;
    final d = light ? damage : math.max(damage * 0.3, damage - f.stats.armour);
    f.hp -= d;
    if (!light) {
      f.sinceHit = 0;
      fx.add(Fx(FxKind.hit, f.spots[half], value: d, foe: f.kind));
    }
    if (f.hp > 0) return;
    stopped++;
    coins += f.stats.coins;
    fx.add(
      Fx(
        FxKind.stopped,
        f.spots[half],
        value: f.stats.coins.toDouble(),
        foe: f.kind,
      ),
    );
    if (f.kind == FoeKind.duplicate) {
      for (final back in const [0.0, 9.0]) {
        foes.add(
          Foe(
            _ids++,
            FoeKind.copy,
            f.trace,
            math.max(0, f.along - back),
            kFoes[FoeKind.copy]!.hp * _mercy,
          )..left = f.left,
        );
      }
    }
  }

  void _clear() {
    tickets.clear();
    tries = 0;
    if (wave == kWaves.length - 1) {
      _enter(Phase.won);
      fx.add(const Fx(FxKind.won, Board.desk));
      return;
    }
    final purse = 40 + wave * 10;
    coins += purse;
    wave++;
    hearts = math.min(kHearts, hearts + 2);
    _enter(Phase.ready);
    fx.add(Fx(FxKind.waveClear, Board.desk, value: purse.toDouble()));
  }

  /// The same wave again, with every guide kept and more to spend each time.
  void _again() {
    hearts = kHearts;
    coins += 50 + 30 * tries;
    _enter(Phase.ready);
  }
}
