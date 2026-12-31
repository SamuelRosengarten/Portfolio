/// The race across Canada, without any widgets: the road, the player's car,
/// the rivals and the Black-Ice Warden.
library;

import 'dart:math' as math;

/// How hard the road bends at a distance: long, lazy curves.
double bendAt(double z) =>
    math.sin(z * 0.0061) * 0.9 + math.sin(z * 0.0143 + 1.3) * 0.75;

/// How high the road rises there.
double hillAt(double z) =>
    math.sin(z * 0.0083 + 0.7) * 0.5 + math.sin(z * 0.019) * 0.28;

enum RoadKind { photo, syrup, moose, cone, ice, sign }

/// Something lying on the road or standing beside it.
class RoadThing {
  RoadThing(this.kind, this.z, this.x, {this.province = 0});

  final RoadKind kind;

  /// Distance from the start, in road units.
  final double z;

  /// Across the road: -1 is the left edge, 1 the right.
  double x;
  final int province;
  bool gone = false;
}

/// Another car on the road.
class Rival {
  Rival(this.z, this.x, this.pace, this.paint, {this.warden = false})
    : goal = x;

  double z;
  double x;

  /// Its usual speed, as a share of the player's best.
  final double pace;
  final String paint;
  final bool warden;

  /// The lane it is heading for.
  double goal;
  double think = 0;
  double speed = 0;
  bool passed = false;
}

/// What just happened, for the screen to show.
enum RaceNews {
  go,
  photo,
  boost,
  crash,
  passed,
  province,
  wardenAhead,
  wardenBeaten,
  finish,
}

class CanadaRace {
  CanadaRace({int seed = 11}) : _rnd = math.Random(seed) {
    _layOut();
  }

  final math.Random _rnd;

  /// Road units to a province, and from coast to coast.
  static const double stretch = 2150;
  static const double length = stretch * 10;
  static const double top = 190;
  static const double boosted = 285;

  /// Victoria to St. John's on the Trans-Canada Highway, roughly.
  static const int totalKm = 7821;

  final List<RoadThing> things = [];
  final List<Rival> rivals = [];
  final List<RaceNews> news = [];

  double time = 0;

  /// Seconds to the start; the lights go out at zero.
  double countdown = 3.2;
  double elapsed = 0;

  double z = 0;
  double x = -0.4;
  double speed = 0;

  /// How far the wheel is turned, and which way the car is sliding.
  double lean = 0;
  double slide = 0;

  /// What the player is doing.
  int steer = 0;
  bool gas = false;
  bool brake = false;

  int tins = 1;
  double boost = 0;
  double spin = 0;
  double safe = 0;
  double bump = 0;
  double flash = 0;

  int photos = 0;
  int streak = 0;
  int hits = 0;
  int overtaken = 0;
  Rival? warden;
  bool _wardenDone = false;
  double _iceIn = 1.5;
  double coast = 0;

  bool get started => countdown <= 0;
  bool get done => z >= length;
  double get progress => (z / length).clamp(0.0, 1.0);
  int get province => (progress * 10).floor().clamp(0, 9);
  int get km => (progress * totalKm).round();
  int get kmh => (speed / top * 118).round();

  /// Snow on the road, 0 to 1, growing over the end of the ninth province.
  double get snow => ((progress - 0.86) / 0.05).clamp(0.0, 1.0);

  int get place => 1 + rivals.where((r) => r.z > z).length;
  int get field => rivals.length + 1;
  int get photosTotal => things.where((t) => t.kind == RoadKind.photo).length;

  static const _lanes = [-0.62, 0.0, 0.62];

  void _layOut() {
    for (var i = 1; i < 10; i++) {
      things.add(RoadThing(RoadKind.sign, i * stretch, 1.6, province: i));
    }
    const paints = ['blue', 'gold', 'teal', 'violet', 'green', 'blue', 'gold'];
    for (var i = 0; i < 7; i++) {
      rivals.add(
        Rival(70.0 + i * 95, _lanes[i % 3], 0.74 + i * 0.024, paints[i]),
      );
    }
    // Something every few seconds, never two hazards abreast: there is
    // always a clear lane.
    var at = 620.0;
    var n = 0;
    while (at < length - 500) {
      final lane = _lanes[_rnd.nextInt(3)];
      final kind = switch (n % 6) {
        0 || 3 => RoadKind.photo,
        1 => RoadKind.cone,
        2 => RoadKind.moose,
        4 => RoadKind.syrup,
        _ => RoadKind.cone,
      };
      things.add(RoadThing(kind, at, lane));
      if (kind == RoadKind.photo && n % 12 == 0) {
        things
          ..add(RoadThing(RoadKind.photo, at + 34, lane))
          ..add(RoadThing(RoadKind.photo, at + 68, lane));
      }
      at += 250 + _rnd.nextDouble() * 130;
      n++;
    }
    things.sort((a, b) => a.z.compareTo(b.z));
  }

  /// Opens a tin of maple syrup.
  void useBoost() {
    if (!started || done || tins == 0 || boost > 0.4) return;
    tins--;
    boost = 2.2;
    news.add(RaceNews.boost);
  }

  void tick(double dt) {
    var left = dt.clamp(0.0, 0.1);
    while (left > 0) {
      final h = math.min(left, 1 / 90);
      left -= h;
      _step(h);
    }
  }

  void _step(double dt) {
    time += dt;
    flash = math.max(0, flash - dt * 3);
    if (!started) {
      countdown -= dt;
      if (started) news.add(RaceNews.go);
      return;
    }
    if (!done) elapsed += dt;
    boost = math.max(0, boost - dt);
    spin = math.max(0, spin - dt * 1.4);
    safe = math.max(0, safe - dt);

    // The car rolls along by itself; the pedal finds the rest.
    final goal = done
        ? 0.0
        : boost > 0
        ? boosted
        : brake
        ? top * 0.35
        : gas
        ? top
        : top * 0.82;
    final pull = goal > speed ? (boost > 0 ? 2.4 : 0.9) : (done ? 0.9 : 1.6);
    speed += (goal - speed) * (1 - math.exp(-dt * pull));

    final hold = done || spin > 0.5 ? 0 : steer;
    lean += (hold - lean) * (1 - math.exp(-dt * 10));
    final pace = speed / top;
    // On snow the car answers late and keeps sliding.
    final grip = 7.5 - 4.6 * snow;
    slide += (lean * 1.7 - slide) * (1 - math.exp(-dt * grip));
    x += (slide - bendAt(z) * 0.30 * pace) * dt * math.min(1.25, pace);
    final off = x.abs() > 1.0;
    if (off && !done) speed *= 1 - 1.3 * dt;
    x = x.clamp(-1.45, 1.45);
    bump = off && pace > 0.2 ? math.sin(time * 55) : bump * (1 - 8 * dt);

    final before = province;
    final z0 = z;
    z = math.min(length + 60, z + speed * dt);
    if (province != before) news.add(RaceNews.province);
    _meet(z0);
    _drive(dt);
    if (z0 < length && done) news.add(RaceNews.finish);
    if (done) coast += dt;
  }

  /// Everything the car ran over in this step.
  void _meet(double z0) {
    if (done) return;
    for (final t in things) {
      if (t.z >= z + 3) break;
      if (t.gone || t.z < z0 + 3 || t.kind == RoadKind.sign) continue;
      final near = (t.x - x).abs();
      final wide = switch (t.kind) {
        RoadKind.photo || RoadKind.syrup => 0.42,
        RoadKind.moose => 0.36,
        RoadKind.ice => 0.40,
        _ => 0.26,
      };
      if (near > wide) {
        if (t.kind == RoadKind.photo) streak = 0;
        continue;
      }
      switch (t.kind) {
        case RoadKind.photo:
          t.gone = true;
          photos++;
          streak++;
          flash = 1;
          news.add(RaceNews.photo);
        case RoadKind.syrup:
          t.gone = true;
          tins = math.min(3, tins + 1);
          news.add(RaceNews.photo);
        case RoadKind.ice:
          // No harm, but the wheel does nothing for a moment.
          slide += (x >= t.x ? 1 : -1) * 1.1;
          spin = math.max(spin, 0.45);
        case RoadKind.moose || RoadKind.cone:
          t.gone = true;
          _crash(t.kind == RoadKind.moose ? 0.22 : 0.5);
        case RoadKind.sign:
          break;
      }
    }
  }

  void _crash(double keep) {
    if (safe > 0) return;
    if (boost > 0) {
      // Full of syrup: straight through.
      flash = 0.6;
      return;
    }
    speed *= keep;
    spin = 1;
    safe = 1.4;
    streak = 0;
    hits++;
    news.add(RaceNews.crash);
  }

  void _drive(double dt) {
    final meet = length * 0.74;
    if (warden == null && !_wardenDone && z > meet) {
      warden = Rival(z + 300, 0, 0.98, 'plow', warden: true);
      rivals.add(warden!);
      news.add(RaceNews.wardenAhead);
    }
    for (final r in rivals) {
      final gap = r.z - z;
      var want = top * r.pace;
      if (r.warden) {
        // She slows as the coast nears, so she can always be caught.
        final late = ((progress - 0.80) / 0.14).clamp(0.0, 1.0);
        want = top * (0.98 - 0.20 * late);
        if (gap > 330) want *= 0.86;
        if (gap < -40) want = top * 0.72;
      } else if (gap > 700) {
        want *= 0.88;
      }
      r.speed += (want - r.speed) * (1 - math.exp(-dt * 1.1));
      if (r.z < length + 200) r.z += r.speed * dt;
      r.think -= dt;
      if (r.think <= 0) {
        r.think = 1.1 + _rnd.nextDouble() * 1.8;
        r.goal = _lanes[_rnd.nextInt(3)];
        // The Warden likes to be in the way.
        if (r.warden && gap > 0 && gap < 150) {
          r.goal = (x * 0.75).clamp(-0.6, 0.6);
          r.think = 1.5;
        }
      }
      r.x += (r.goal - r.x) * (1 - math.exp(-dt * (r.warden ? 0.9 : 1.4)));

      if (!done && gap.abs() < 7 && (r.x - x).abs() < (r.warden ? 0.52 : 0.4)) {
        // Bumped: pushed apart, and a scrape if it was hard.
        final side = x >= r.x ? 1.0 : -1.0;
        slide += side * 2.2;
        if (gap > 0) {
          if (speed - r.speed > 25) _crash(0.62);
          speed = math.min(speed, r.speed * 0.94);
          z = math.min(z, r.z - 7);
        } else {
          r.speed *= 0.9;
        }
      }
      if (!r.passed && r.z < z - 4) {
        r.passed = true;
        overtaken++;
        news.add(r.warden ? RaceNews.wardenBeaten : RaceNews.passed);
        if (r.warden) _wardenDone = true;
      }
    }
    final w = warden;
    if (w != null && !w.passed && w.z - z < 260 && w.z < length - 80) {
      _iceIn -= dt;
      if (_iceIn <= 0) {
        _iceIn = 1.25;
        final t = RoadThing(RoadKind.ice, w.z - 6, w.x);
        final i = things.indexWhere((o) => o.z > t.z);
        i < 0 ? things.add(t) : things.insert(i, t);
      }
    }
  }
}
