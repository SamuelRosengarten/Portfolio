/// The rules of the Shared Centuries platformer: plain Dart, no drawing.
/// Lengths are stage pixels, 16 to a tile, with y growing downward; a thing's
/// position is the middle of its feet.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import 'centuries_levels.dart';

const double kTile = 16;

/// How the archivist moves.
abstract final class Feel {
  static const double run = 118;
  static const double groundPush = 1000;
  static const double groundStop = 1300;
  static const double airPush = 760;
  static const double airStop = 420;
  static const double gravity = 950;

  /// A little heavier on the way down, so a jump lands when you expect it.
  static const double falling = 1120;
  static const double fastest = 330;
  static const double jump = 332;
  static const double airJump = 292;

  /// Letting go early leaves only this much of the rise.
  static const double cut = 110;
  static const double coyote = 0.1;
  static const double buffer = 0.12;
  static const double dash = 275;
  static const double dashTime = 0.16;
  static const double dashRest = 0.45;
  static const double spring = 430;
}

/// Something that happened this step, for the painter to make a show of.
enum FxKind {
  jump,
  airJump,
  land,
  dash,
  spring,
  page,
  stompMoth,
  stompInk,
  hurt,
  faint,
  fell,
  back,
  lantern,
  crumble,
  wrong,
  right,
  clockPop,
  reel,
  undone,
}

class Fx {
  const Fx(this.kind, this.x, this.y, [this.n = 0]);

  final FxKind kind;
  final double x;
  final double y;
  final int n;
}

/// The evidence labels, in the order their plinths stand.
enum Label { established, debated, tradition, notSupported }

/// The right label for the claim of each era.
const List<Label> kAnswers = [
  Label.established,
  Label.tradition,
  Label.established,
  Label.notSupported,
];

enum LedgeKind { crumble, awning, mover, plinth, tilt }

/// A surface you land on from above and pass through from below, other than
/// the ones that are part of the map.
class Ledge {
  Ledge(this.kind, this.x, this.y, this.w, {this.acrossX = 0, this.acrossY = 0})
    : homeX = x,
      homeY = y;

  final LedgeKind kind;
  final double homeX;
  final double homeY;
  final double w;

  /// How far a mover goes either side of home.
  final double acrossX;
  final double acrossY;

  double x;
  double y;

  /// How far it moved this step.
  double dx = 0;
  double dy = 0;

  /// A tilting platform's slope, in pixels down per pixel right.
  double slope = 0;

  /// Seconds since a crumbling stone was stepped on, or -1; and since an
  /// awning was bounced on.
  double worn = -1;
  double since = 9;

  static const double holds = 0.5;
  static const double gone = 2.6;

  bool get there => kind != LedgeKind.crumble || worn < holds;

  double topAt(double px) => y + slope * (px - x);
}

class Page {
  Page(this.x, this.y);

  final double x;
  final double y;
  bool taken = false;
}

enum FoeKind { moth, ink }

class Foe {
  Foe(this.kind, this.x, this.y) : homeX = x, homeY = y;

  final FoeKind kind;
  final double homeX;
  final double homeY;
  double x;
  double y;
  double way = -1;
  bool gone = false;

  double get halfW => kind == FoeKind.moth ? 6 : 7;
  double get h => kind == FoeKind.moth ? 10 : 9;
}

class Lantern {
  Lantern(this.x, this.y, {this.great = false, this.turn = -1});

  final double x;
  final double y;

  /// Lit by a claim rather than by a touch.
  final bool great;

  /// Its place in the finale's order, or -1.
  final int turn;
  bool lit = false;

  /// Seconds since it was lit.
  double since = 0;
}

/// A sealed claim: four plinths and the gate they hold shut.
class ClaimRoom {
  ClaimRoom(this.section, this.left);

  final int section;

  /// Its left edge, and what stands in it.
  final double left;
  double tabletX = 0;
  double gateX = 0;
  final List<Ledge> plinths = [];
  late Lantern great;
  bool solved = false;

  /// How far the gate is up, 0 to 1.
  double open = 0;

  /// The last wrong plinth, while its puff still hangs in the air.
  int wrong = -1;
  double wrongFor = 0;

  /// Where the camera rests while the claim is sealed.
  double get middle => left + 12.5 * kTile;

  Label get answer => kAnswers[section];
}

/// Scenery: a letter from the map and where it stands.
class Prop {
  const Prop(this.kind, this.x, this.y, this.section);

  final String kind;
  final double x;
  final double y;
  final int section;
}

/// A clock on its way to you.
class Clock {
  Clock(this.x, this.y, this.vx, this.vy);

  double x;
  double y;
  double vx;
  double vy;
  double age = 0;
  int bounces = 0;
}

/// The Paradox Wraith: time itself, in an hourglass. It is not fought. Four
/// lanterns, lit in turn, run its sand back.
class Wraith {
  Wraith(this.x);

  final double x;
  bool awake = false;
  int lit = 0;
  double throwIn = 2.4;

  /// Seconds it still reels from the last lantern.
  double reel = 0;

  /// Seconds since the last lantern was lit, once all four are.
  double undone = -1;
  final List<Clock> clocks = [];

  static const double windUp = 0.6;
  static const double undoing = 2.6;

  /// Where the clocks come from.
  static const double heart = 92;
}

class Archivist {
  double x = 0;
  double y = 0;
  double vx = 0;
  double vy = 0;
  double facing = 1;
  bool grounded = false;
  bool canAirJump = true;
  bool canDash = true;
  double coyote = 0;
  double buffer = 0;
  double dashing = 0;
  double dashRest = 0;

  /// Safe after a knock, and unable to steer for its first moment.
  double safe = 0;
  double dazed = 0;
  Ledge? on;

  /// Seconds since the last landing, and since the last step off the ground.
  double landed = 9;
  double aloft = 0;

  static const double halfW = 5;
  static const double h = 20;
}

class CenturiesEngine {
  CenturiesEngine() {
    _build();
    hero
      ..x = _start.$1
      ..y = _start.$2
      ..coyote = Feel.coyote;
    _back = _start;
  }

  static const double _step = 1 / 120;
  static const int hearts = 5;

  // The map -------------------------------------------------------------------

  static const int _solid = 1;
  static const int _ledge = 2;
  static const int _spike = 3;

  late final int cols;
  late final Uint8List _grid;

  /// The first column of each section, and one past the last.
  final List<int> starts = [];

  final List<Ledge> ledges = [];
  final List<Page> pages = [];
  final List<Foe> foes = [];
  final List<Lantern> lanterns = [];
  final List<ClaimRoom> rooms = [];
  final List<Prop> props = [];
  late final Wraith wraith;
  late (double, double) _start;

  double get width => cols * kTile;

  void _build() {
    cols = kSections
        .expand((s) => s)
        .fold(0, (sum, piece) => sum + piece.first.length);
    _grid = Uint8List(cols * kRows);
    var at = 0;
    for (var s = 0; s < kSections.length; s++) {
      starts.add(at);
      for (final piece in kSections[s]) {
        ClaimRoom? room;
        if (piece.any((row) => row.contains('T'))) {
          room = ClaimRoom(s, at * kTile);
          rooms.add(room);
        }
        for (var r = 0; r < kRows; r++) {
          for (var c = 0; c < piece[r].length; c++) {
            _place(piece[r][c], at + c, r, s, room);
          }
        }
        at += piece.first.length;
      }
    }
    starts.add(at);
    wraith = Wraith((starts[4] + 16) * kTile);
  }

  void _place(String ch, int c, int r, int section, ClaimRoom? room) {
    final x = (c + 0.5) * kTile;
    final top = r * kTile;
    final foot = top + kTile;
    switch (ch) {
      case '.':
        break;
      case '#':
        _grid[r * cols + c] = _solid;
      case '=':
        _grid[r * cols + c] = _ledge;
      case '^':
        _grid[r * cols + c] = _spike;
      case 'c':
        // In the finale it is a lantern's turn, not a stone.
        if (section == 4) {
          lanterns.add(Lantern(x, foot, turn: 2));
        } else {
          ledges.add(Ledge(LedgeKind.crumble, x, top, kTile));
        }
      case 'A':
        ledges.add(Ledge(LedgeKind.awning, x, top, 44));
      case '>':
        ledges.add(Ledge(LedgeKind.mover, x, top, 48, acrossX: 32));
      case 'v':
        ledges.add(Ledge(LedgeKind.mover, x, top, 48, acrossY: 32));
      case 'x':
        ledges.add(Ledge(LedgeKind.tilt, x + kTile / 2, top, 64));
      case 'p':
        pages.add(Page(x, foot - 2));
      case 'm':
        foes.add(Foe(FoeKind.moth, x, foot));
      case 'i':
        foes.add(Foe(FoeKind.ink, x, foot));
      case '@':
        _start = (x, foot);
      case 'L':
        lanterns.add(Lantern(x, foot));
      case 'a' || 'b' || 'd':
        lanterns.add(Lantern(x, foot, turn: 'abcd'.indexOf(ch)));
      case 'K':
        room!.great = Lantern(x, foot, great: true);
        lanterns.add(room.great);
      case 'G':
        room!.gateX = x;
      case 'T':
        room!.tabletX = x;
      case '1' || '2' || '3' || '4':
        // The plinth stands on this square, three tiles tall.
        final p = Ledge(LedgeKind.plinth, x, foot - 48, 46);
        ledges.add(p);
        room!.plinths.add(p);
      default:
        props.add(Prop(ch, x, foot, section));
    }
  }

  int _at(int c, int r) {
    if (c < 0 || c >= cols) return _solid;
    if (r >= kRows) return 0;
    // The sky over the map is as solid as its top row.
    return _grid[math.max(0, r) * cols + c];
  }

  /// Ground of the map itself; [solidAt] counts the shut gates too.
  bool groundAt(int c, int r) => _at(c, r) == _solid;
  bool solidAt(int c, int r) => groundAt(c, r) || _gated(c, r);
  bool ledgeAt(int c, int r) => _at(c, r) == _ledge;
  bool spikeAt(int c, int r) => _at(c, r) == _spike;

  bool _gated(int c, int r) {
    if (r < 8 || r > 11) return false;
    for (final room in rooms) {
      if (room.open < 0.6 && c == room.gateX ~/ kTile) return true;
    }
    return false;
  }

  int sectionAt(double x) {
    final c = x ~/ kTile;
    var s = 0;
    while (s < 4 && c >= starts[s + 1]) {
      s++;
    }
    return s;
  }

  /// Runs of columns with nothing under them, as (first, one past the last).
  late final List<(int, int)> gaps = () {
    final out = <(int, int)>[];
    int? from;
    for (var c = 0; c <= cols; c++) {
      final open = c < cols && !groundAt(c, kRows - 1);
      if (open) {
        from ??= c;
      } else if (from != null) {
        out.add((from, c));
        from = null;
      }
    }
    return out;
  }();

  /// The sealed room the archivist stands in, if any.
  ClaimRoom? get room {
    for (final r in rooms) {
      if (!r.solved && hero.x > r.left + 24 && hero.x < r.gateX) return r;
    }
    return null;
  }

  // The game ------------------------------------------------------------------

  final Archivist hero = Archivist();
  int health = hearts;
  int hits = 0;
  int found = 0;

  /// Seconds played, from the first key.
  double elapsed = 0;
  double time = 0;
  bool started = false;
  bool won = false;

  /// Above zero while the archivist is carried back to the last lantern.
  double away = 0;
  static const double carried = 0.7;
  late (double, double) _back;
  (double, double) get back => _back;

  /// What happened since the painter last emptied it.
  final List<Fx> fx = [];

  // What the player holds: -1 left to 1 right, and the jump key.
  double move = 0;
  bool _held = false;

  void pressJump() {
    started = true;
    _held = true;
    hero.buffer = Feel.buffer;
  }

  void releaseJump() => _held = false;

  void pressDash() {
    started = true;
    final h = hero;
    if (away > 0 || h.dazed > 0 || !h.canDash || h.dashRest > 0) return;
    if (move != 0) h.facing = move.sign;
    h
      ..dashing = Feel.dashTime
      ..dashRest = Feel.dashRest
      ..canDash = false
      ..on = null
      ..vy = 0;
    _tell(FxKind.dash, h.x, h.y - 10);
  }

  /// Lets go of everything, for when a menu opens.
  void release() {
    move = 0;
    _held = false;
    hero.buffer = 0;
  }

  void _tell(FxKind kind, double x, double y, [int n = 0]) =>
      fx.add(Fx(kind, x, y, n));

  double _left = 0;

  void tick(double dt) {
    _left += dt.clamp(0.0, 0.1);
    while (_left >= _step) {
      _left -= _step;
      _once(_step);
    }
  }

  void _once(double dt) {
    if (move != 0) started = true;
    time += dt;
    if (started && !won) elapsed += dt;
    _moveLedges(dt);
    if (away > 0) {
      away -= dt;
      if (away <= 0) _arrive();
    } else {
      _moveHero(dt);
      _touch();
    }
    _moveFoes(dt);
    _moveRooms(dt);
    _moveWraith(dt);
    for (final l in lanterns) {
      if (l.lit) l.since += dt;
    }
  }

  void _moveLedges(double dt) {
    for (final l in ledges) {
      final (ox, oy) = (l.x, l.y);
      l.since += dt;
      switch (l.kind) {
        case LedgeKind.mover:
          final k = math.sin(time * 1.25);
          l.x = l.homeX + l.acrossX * k;
          l.y = l.homeY + l.acrossY * k;
        case LedgeKind.crumble:
          if (l.worn >= 0) {
            final before = l.worn;
            l.worn += dt;
            if (before < Ledge.holds && l.worn >= Ledge.holds) {
              _tell(FxKind.crumble, l.x, l.y);
            }
            final clear =
                (hero.x - l.x).abs() > 14 ||
                hero.y < l.y - 1 ||
                hero.y - Archivist.h > l.y + 12;
            if (l.worn > Ledge.gone && clear) l.worn = -1;
          }
        case LedgeKind.tilt:
          // The Wraith rocks them, harder with every lantern lit.
          final w = wraith;
          final calm = !w.awake || w.undone >= 0;
          final far = calm ? 0.0 : 0.12 + 0.045 * w.lit;
          final aim = math.sin(time * 1.1 + l.homeX * 0.03) * far;
          l.slope += (aim - l.slope) * math.min(1, dt * 4);
        case LedgeKind.awning || LedgeKind.plinth:
          break;
      }
      l.dx = l.x - ox;
      l.dy = l.y - oy;
    }
  }

  void _moveHero(double dt) {
    final h = hero;
    h.safe = math.max(0, h.safe - dt);
    h.dazed = math.max(0, h.dazed - dt);
    h.dashRest = math.max(0, h.dashRest - dt);
    h.buffer = math.max(0, h.buffer - dt);
    h.landed += dt;

    // What is underfoot takes us along.
    final on = h.on;
    if (on != null) {
      _slide(on.dx + on.slope * 34 * dt);
      h.y = on.topAt(h.x);
    }

    if (h.dashing > 0) {
      h.dashing -= dt;
      h.vx = h.facing * Feel.dash;
      h.vy = 0;
      if (h.dashing <= 0) h.vx = h.facing * Feel.run;
    } else {
      final steer = h.dazed > 0 ? 0.0 : move.clamp(-1.0, 1.0);
      if (steer != 0) h.facing = steer.sign;
      final aim = steer * Feel.run;
      final double push;
      if (h.dazed > 0) {
        push = 0;
      } else if (steer == 0 || steer.sign != h.vx.sign && h.vx != 0) {
        push = h.grounded ? Feel.groundStop : Feel.airStop + Feel.airPush;
      } else {
        push = h.grounded ? Feel.groundPush : Feel.airPush;
      }
      final d = aim - h.vx;
      h.vx += d.clamp(-push * dt, push * dt);

      if (h.grounded) {
        h.coyote = Feel.coyote;
      } else {
        h.coyote = math.max(0, h.coyote - dt);
      }
      if (h.buffer > 0 && h.dazed <= 0) {
        if (h.coyote > 0) {
          _leap(Feel.jump);
          _tell(FxKind.jump, h.x, h.y);
        } else if (h.canAirJump) {
          h.canAirJump = false;
          _leap(Feel.airJump);
          _tell(FxKind.airJump, h.x, h.y);
        }
      }
      if (_rising && !_held && h.vy < -Feel.cut) h.vy = -Feel.cut;
      if (h.vy >= 0) _rising = false;
      h.vy += (h.vy < 0 ? Feel.gravity : Feel.falling) * dt;
      if (h.vy > Feel.fastest) h.vy = Feel.fastest;
    }

    _slide(h.vx * dt);
    _fall(h.vy * dt);
    h.aloft = h.grounded ? 0 : h.aloft + dt;
    if (h.y > kRows * kTile + 26) {
      _tell(FxKind.fell, h.x, kRows * kTile);
      _carryBack();
    }
  }

  /// Rising on a jump the player can still cut short.
  bool _rising = false;

  void _leap(double speed) {
    hero
      ..vy = -speed
      ..buffer = 0
      ..coyote = 0
      ..grounded = false
      ..on = null;
    _rising = true;
  }

  /// Thrown up by something other than the legs: always the whole way.
  void _bounce(double speed) {
    _leap(speed);
    _rising = false;
    hero
      ..canAirJump = true
      ..canDash = true;
  }

  void _slide(double dx) {
    if (dx == 0) return;
    final h = hero;
    h.x += dx;
    final edge = h.x + dx.sign * Archivist.halfW;
    final c = (edge / kTile).floor();
    final top = ((h.y - Archivist.h) / kTile).floor();
    final foot = ((h.y - 0.01) / kTile).floor();
    for (var r = top; r <= foot; r++) {
      if (!solidAt(c, r)) continue;
      h.x = dx > 0
          ? c * kTile - Archivist.halfW - 0.01
          : (c + 1) * kTile + Archivist.halfW + 0.01;
      h.vx = 0;
      h.dashing = 0;
      return;
    }
  }

  void _fall(double dy) {
    final h = hero;
    final was = h.y;
    final left = ((h.x - Archivist.halfW) / kTile).floor();
    final right = ((h.x + Archivist.halfW) / kTile).floor();
    if (dy < 0) {
      h.y += dy;
      h.grounded = false;
      h.on = null;
      final r = ((h.y - Archivist.h) / kTile).floor();
      for (var c = left; c <= right; c++) {
        if (solidAt(c, r)) {
          h.y = (r + 1) * kTile + Archivist.h;
          h.vy = 0;
          return;
        }
      }
      return;
    }
    // Something to stand on, the highest between here and there.
    var floor = double.infinity;
    Ledge? under;
    final r = ((h.y + dy) / kTile).floor();
    for (var c = left; c <= right; c++) {
      final top = r * kTile;
      if (solidAt(c, r) || ledgeAt(c, r) && was <= top + 0.5) {
        floor = top;
      }
    }
    for (final l in ledges) {
      if (!l.there || (l.x - h.x).abs() > l.w / 2 + 4) continue;
      final top = l.topAt(h.x);
      // Whoever rides it stays on it as it drops or tilts away.
      final reach = identical(l, h.on) ? 3.0 : 0.0;
      if (was <= top + 1 + math.max(0, l.dy) && h.y + dy >= top - reach) {
        if (top < floor) {
          floor = top;
          under = l;
        }
      }
    }
    if (floor == double.infinity || h.y + dy < floor && under == null) {
      h.y += dy;
      h.grounded = false;
      h.on = null;
      return;
    }
    final speed = h.vy;
    h
      ..y = floor
      ..vy = 0
      ..on = under;
    if (under != null && under.kind == LedgeKind.awning) {
      under.since = 0;
      _bounce(Feel.spring);
      _tell(FxKind.spring, h.x, h.y);
      return;
    }
    if (!h.grounded) {
      h
        ..grounded = true
        ..canAirJump = true
        ..landed = 0;
      if (speed > 90) _tell(FxKind.land, h.x, h.y, speed.round());
      if (under != null && under.kind == LedgeKind.plinth) _choose(under);
    }
    if (h.dashing <= 0) h.canDash = true;
    if (under != null && under.kind == LedgeKind.crumble && under.worn < 0) {
      under.worn = 0;
    }
  }

  // Meetings ------------------------------------------------------------------

  bool _meets(double x, double foot, double halfW, double tall) {
    final h = hero;
    return (h.x - x).abs() < halfW + Archivist.halfW - 1 &&
        h.y > foot - tall &&
        h.y - Archivist.h + 2 < foot;
  }

  void _touch() {
    final h = hero;
    for (final p in pages) {
      // Generous: a page wants to be found.
      if (!p.taken && _meets(p.x, p.y + 4, 10, 22)) {
        p.taken = true;
        found++;
        _tell(FxKind.page, p.x, p.y - 7, found);
      }
    }
    for (final l in lanterns) {
      if (l.lit || l.great || !_meets(l.x, l.y, 9, 30)) continue;
      if (l.turn < 0) {
        _light(l);
      } else if (wraith.awake && l.turn == wraith.lit) {
        _light(l);
        _reel();
      }
    }
    for (final f in foes) {
      if (f.gone || !_meets(f.x, f.y, f.halfW, f.h)) continue;
      // Coming down on it, or dashing through it.
      final above = h.vy > 20 && h.y < f.y - f.h * 0.3;
      if (above || h.dashing > 0) {
        f.gone = true;
        if (above) _bounce(_held ? 320 : 230);
        _tell(
          f.kind == FoeKind.moth ? FxKind.stompMoth : FxKind.stompInk,
          f.x,
          f.y - f.h / 2,
        );
      } else {
        _hurt(f.x);
      }
    }
    final left = ((h.x - 3) / kTile).floor();
    final right = ((h.x + 3) / kTile).floor();
    final r = ((h.y - 1) / kTile).floor();
    for (var c = left; c <= right; c++) {
      if (spikeAt(c, r) && h.y > r * kTile + 8) _hurt(h.x + h.facing * 4);
    }
  }

  void _light(Lantern l) {
    l
      ..lit = true
      ..since = 0;
    _back = (l.x, l.y);
    _tell(FxKind.lantern, l.x, l.y - 20, l.great ? 1 : 0);
  }

  void _hurt(double from) {
    final h = hero;
    if (h.safe > 0 || away > 0 || wraith.undone >= 0) return;
    hits++;
    health--;
    _tell(FxKind.hurt, h.x, h.y - 10);
    if (health <= 0) {
      _tell(FxKind.faint, h.x, h.y - 10);
      health = hearts;
      _carryBack();
      return;
    }
    h
      ..safe = 1.4
      ..dazed = 0.2
      ..dashing = 0
      ..vx = h.x < from ? -130 : 130
      ..vy = -190
      ..grounded = false
      ..on = null;
    _rising = false;
  }

  void _carryBack() {
    away = carried;
    wraith.clocks.clear();
    wraith.throwIn = math.max(wraith.throwIn, 2);
    hero
      ..on = null
      ..vx = 0
      ..vy = 0
      ..dashing = 0
      ..grounded = false;
  }

  void _arrive() {
    hero
      ..x = _back.$1
      ..y = _back.$2
      ..safe = 1.2
      ..dazed = 0
      ..canDash = true
      ..canAirJump = true
      ..coyote = Feel.coyote
      ..buffer = 0;
    _tell(FxKind.back, hero.x, hero.y);
  }

  void _moveFoes(double dt) {
    for (final f in foes) {
      if (f.gone) continue;
      if (f.kind == FoeKind.moth) {
        final t = time + f.homeX * 0.1;
        final x = f.homeX + math.sin(t * 1.05) * 24;
        f.way = x < f.x ? -1 : 1;
        f.x = x;
        f.y = f.homeY + math.sin(t * 2.6) * 7;
        continue;
      }
      f.x += f.way * 17 * dt;
      final c = ((f.x + f.way * 9) / kTile).floor();
      final r = (f.y / kTile).round();
      final stop = solidAt(c, r - 1) || spikeAt(c, r - 1) || !solidAt(c, r);
      if (stop || (f.x - f.homeX) * f.way > 40) f.way = -f.way;
    }
  }

  // The claims ----------------------------------------------------------------

  void _choose(Ledge plinth) {
    for (final r in rooms) {
      final k = r.plinths.indexOf(plinth);
      if (k < 0 || r.solved) continue;
      if (Label.values[k] == r.answer) {
        r
          ..solved = true
          ..wrong = -1;
        health = hearts;
        _light(r.great);
        _tell(FxKind.right, plinth.x, plinth.y, k);
      } else {
        r
          ..wrong = k
          ..wrongFor = 2.4;
        _tell(FxKind.wrong, plinth.x, plinth.y, k);
      }
    }
  }

  void _moveRooms(double dt) {
    for (final r in rooms) {
      if (r.solved) r.open = math.min(1, r.open + dt * 0.9);
      if (r.wrong >= 0 && (r.wrongFor -= dt) <= 0) r.wrong = -1;
    }
  }

  // The finale ----------------------------------------------------------------

  void _reel() {
    final w = wraith;
    w
      ..lit += 1
      ..reel = 1.6
      ..throwIn = 3
      ..clocks.clear();
    health = math.min(hearts, health + 1);
    _tell(FxKind.reel, w.x, Wraith.heart, w.lit);
    if (w.lit == 4) {
      w.undone = 0;
      _tell(FxKind.undone, w.x, Wraith.heart);
    }
  }

  void _moveWraith(double dt) {
    final w = wraith;
    if (w.undone >= 0) {
      w.undone += dt;
      if (w.undone >= Wraith.undoing) won = true;
      return;
    }
    if (!w.awake) {
      w.awake = hero.x > (starts[4] + 4) * kTile;
      return;
    }
    w.reel = math.max(0, w.reel - dt);
    // A copy: a knock that empties the last heart clears the clocks.
    for (final c in w.clocks.toList()) {
      c
        ..age += dt
        ..vy += 420 * dt
        ..x += c.vx * dt
        ..y += c.vy * dt;
      if (c.y > 12 * kTile - 7 && c.vy > 0) {
        c
          ..y = 12 * kTile - 7
          ..vy = -c.vy * 0.55
          ..bounces += 1;
      }
      if (away > 0 || !_meets(c.x, c.y + 7, 6, 14)) continue;
      final broken = hero.dashing > 0 || hero.vy > 60 && hero.y < c.y + 3;
      if (broken) {
        if (hero.dashing <= 0) _bounce(260);
      } else {
        _hurt(c.x);
      }
      c.bounces = 9;
    }
    w.clocks.removeWhere((c) {
      final spent = c.bounces > 1;
      if (spent) _tell(FxKind.clockPop, c.x, c.y);
      return spent;
    });
    if (away > 0) return;
    w.throwIn -= dt;
    if (w.throwIn > 0) return;
    w.throwIn = 2.9 - 0.25 * w.lit;
    // Lands about where the archivist stands now, so moving on is enough.
    const flight = 1.25;
    final dx = hero.x - w.x;
    final dy = hero.y - 10 - Wraith.heart;
    w.clocks.add(
      Clock(w.x, Wraith.heart, dx / flight, dy / flight - 0.5 * 420 * flight),
    );
  }
}
