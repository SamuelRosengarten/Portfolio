import 'dart:math' as math;

import 'package:flutter/material.dart' hide Hero;

import '../theme/palette.dart';
import 'dungeon_engine.dart';
import 'dungeon_map.dart';

/// Procedural, articulated 2D character models painted directly on [Canvas]
/// so every hero class, companion, NPC, enemy and realm boss animates smoothly
/// with limbs, arms, gradient shading, weapons and telegraphs at any scale.
class DungeonModels {
  DungeonModels._();

  static const double _modelScale = 1.16;

  static Color _mix(Color a, Color b, double t) =>
      Color.lerp(a, b, t.clamp(0.0, 1.0))!;

  static Shader _vGrad(Rect r, Color top, Color bottom) => LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [top, bottom],
  ).createShader(r);

  // Hero (3 playable classes) --------------------------------------------------

  /// Draws the active hero class model at [feet] in pixel coordinates (`T` = 1 tile).
  static void drawHero(
    Canvas canvas, {
    required Hero hero,
    required Offset feet,
    required double T,
    required double time,
    required bool motion,
    required bool dead,
    required double deadT,
    double opacity = 1.0,
    Color? tint,
    bool silhouette = false,
  }) {
    final moving = hero.speed > 0.6 && !hero.dashing;
    final cycle = math.sin(hero.walk * 5.4);
    final stride = moving ? cycle : 0.0;
    final bob = moving ? cycle.abs() * 0.08 : 0.0;
    var tilt = moving ? cycle * 0.04 + (hero.vx / 5) * 0.05 : 0.0;
    var sx = 1.0;
    var sy = 1.0;
    var shift = Offset.zero;

    final dirX = math.cos(hero.aim);
    final dirY = math.sin(hero.aim);
    final side = hero.facingLeft ? -1.0 : 1.0;

    if (!moving && motion && !dead && !silhouette) {
      sy += math.sin(time * 2.2) * 0.015;
    }

    var swingAngle = hero.aim;
    var weaponReach = 0.0;
    var secondaryPush = 0.0;
    var attackProgress = 0.0;

    if (hero.attacking) {
      final a = (hero.attackT / hero.attackDur).clamp(0.0, 1.0);
      attackProgress = a;
      final swing = math.sin(a * math.pi);
      final reach = hero.heroClass == HeroClass.arcanist
          ? 0.08
          : (hero.combo == 2 ? 0.34 : 0.2);
      shift = Offset(dirX, dirY * 0.6) * T * reach * swing;
      tilt += side * (hero.combo == 1 ? -1 : 1) * 0.15 * swing;
      sx += 0.07 * swing;
      sy -= 0.04 * swing;

      if (hero.heroClass == HeroClass.arcanist) {
        weaponReach = 0.16 * swing;
      } else if (hero.combo == 2) {
        weaponReach = a < 0.25
            ? -0.18 * (a / 0.25)
            : 0.66 * math.sin((a - 0.15) / 0.85 * math.pi);
      } else {
        final dir = hero.combo == 1 ? -1.0 : 1.0;
        final ease = 1 - math.pow(1 - a, 2.2).toDouble();
        swingAngle = hero.aim + dir * (-1.15 + ease * 2.3);
        weaponReach = 0.18 * swing;
      }
    }

    if (hero.bashing) {
      final a = (hero.bashT / DungeonEngine.bashDur).clamp(0.0, 1.0);
      final swing = math.sin(a * math.pi);
      final forward = hero.heroClass == HeroClass.vanguard ? 0.28 : 0.12;
      shift = Offset(dirX, dirY * 0.6) * T * forward * swing;
      sx += 0.09 * swing;
      sy -= 0.07 * swing;
      tilt += side * 0.1 * swing;
      secondaryPush = swing;
    }

    if (hero.dashing) {
      sx = 1.24;
      sy = 0.86;
      tilt = side * 0.14;
    }

    final fall = dead ? (deadT / 0.5).clamp(0.0, 1.0) : 0.0;
    if (dead) {
      tilt = side * (math.pi / 2) * fall;
      opacity *= (1 - (deadT - 0.6) / 0.8).clamp(0.0, 1.0);
      shift = Offset(0, T * 0.1 * fall);
    }

    if (opacity <= 0.01) return;

    // Class-tinted burst-ready aura around feet when Burst is charged.
    if (!silhouette && !dead && hero.charge >= 100) {
      final pulse = motion ? 0.65 + 0.35 * math.sin(time * 5) : 0.8;
      final aura = switch (hero.heroClass) {
        HeroClass.vanguard => const Color(0xFFFFD55A),
        HeroClass.arcanist => const Color(0xFF5CC8FF),
        HeroClass.shadow => const Color(0xFF4ADE9F),
      };
      canvas.drawOval(
        Rect.fromCenter(center: feet, width: T * 1.32, height: T * 0.58),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = T * 0.038
          ..blendMode = BlendMode.plus
          ..color = aura.withValues(alpha: 0.72 * pulse),
      );
    }

    final at = feet + shift - Offset(0, bob * T);
    final hurtTint = hero.hurt > 0
        ? (hero.hurt / 0.3).clamp(0.0, 1.0) * 0.65
        : 0.0;
    Color c(Color base) {
      var out = base;
      if (tint != null) out = _mix(out, tint, silhouette ? 1.0 : 0.6);
      if (hurtTint > 0 && !silhouette) {
        out = _mix(out, const Color(0xFFFF3B4D), hurtTint);
      }
      return out.withValues(alpha: out.a * opacity);
    }

    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(tilt);
    canvas.scale(sx * _modelScale, sy * _modelScale);

    switch (hero.heroClass) {
      case HeroClass.vanguard:
        _drawVanguardHero(
          canvas,
          hero: hero,
          T: T,
          time: time,
          motion: motion,
          moving: moving,
          stride: stride,
          side: side,
          dirY: dirY,
          swingAngle: swingAngle,
          weaponReach: weaponReach,
          shieldPush: secondaryPush,
          silhouette: silhouette,
          c: c,
        );
      case HeroClass.arcanist:
        _drawArcanistHero(
          canvas,
          hero: hero,
          T: T,
          time: time,
          motion: motion,
          moving: moving,
          stride: stride,
          side: side,
          dirY: dirY,
          swingAngle: swingAngle,
          weaponReach: weaponReach,
          orbPush: secondaryPush,
          attackProgress: attackProgress,
          silhouette: silhouette,
          c: c,
        );
      case HeroClass.shadow:
        _drawShadowHero(
          canvas,
          hero: hero,
          T: T,
          time: time,
          motion: motion,
          moving: moving,
          stride: stride,
          side: side,
          dirY: dirY,
          swingAngle: swingAngle,
          weaponReach: weaponReach,
          daggerPush: secondaryPush,
          silhouette: silhouette,
          c: c,
        );
    }

    canvas.restore();
  }

  static void _drawVanguardHero(
    Canvas canvas, {
    required Hero hero,
    required double T,
    required double time,
    required bool motion,
    required bool moving,
    required double stride,
    required double side,
    required double dirY,
    required double swingAngle,
    required double weaponReach,
    required double shieldPush,
    required bool silhouette,
    required Color Function(Color) c,
  }) {
    // 1. Crimson cloak trailing behind the knight.
    final capeSway =
        (motion ? math.sin(time * 4.5) * 0.05 : 0.0) -
        (hero.vx / 6).clamp(-0.35, 0.35);
    final capeStretch = hero.dashing ? 0.32 : (moving ? 0.16 : 0.06);
    final capePath = Path()
      ..moveTo(-side * T * 0.14, -T * 0.92)
      ..quadraticBezierTo(
        -side * T * (0.34 + capeStretch) + capeSway * T,
        -T * 0.52,
        -side * T * (0.4 + capeStretch * 1.3) + capeSway * T * 1.4,
        -T * 0.12,
      )
      ..lineTo(-side * T * 0.06, -T * 0.18)
      ..close();
    canvas.drawPath(
      capePath,
      Paint()
        ..color = c(
          silhouette ? const Color(0xFF9FD8FF) : const Color(0xFF641E38),
        ),
    );
    if (!silhouette) {
      canvas.drawPath(
        capePath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = T * 0.02
          ..color = c(const Color(0xFFC9A55C).withValues(alpha: 0.48)),
      );
    }

    final spearBehind = dirY < -0.25 && !silhouette;
    if (spearBehind) {
      _drawSpearAndArm(canvas, T, side, swingAngle, weaponReach, c);
    }

    // Articulated legs & armored boots.
    final leftFoot = Offset(-T * 0.12 + stride * T * 0.11, -T * 0.03);
    final rightFoot = Offset(T * 0.12 - stride * T * 0.11, -T * 0.03);
    _drawBoot(canvas, leftFoot, T, c, silhouette, const Color(0xFF4B556E));
    _drawBoot(canvas, rightFoot, T, c, silhouette, const Color(0xFF4B556E));

    // Layered tassets & shaded torso.
    if (!silhouette) {
      for (final s in [-1.0, 1.0]) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(s * T * 0.14, -T * 0.34),
              width: T * 0.18,
              height: T * 0.16,
            ),
            Radius.circular(T * 0.03),
          ),
          Paint()..color = c(const Color(0xFF394256)),
        );
      }
    }
    final torsoRect = Rect.fromCenter(
      center: Offset(0, -T * 0.58),
      width: T * 0.46,
      height: T * 0.5,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(torsoRect, Radius.circular(T * 0.12)),
      Paint()
        ..shader = silhouette
            ? null
            : _vGrad(
                torsoRect,
                c(const Color(0xFF4B556B)),
                c(const Color(0xFF232836)),
              )
        ..color = c(const Color(0xFF343C4E)),
    );
    if (!silhouette) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(side * T * 0.03, -T * 0.62),
            width: T * 0.3,
            height: T * 0.28,
          ),
          Radius.circular(T * 0.07),
        ),
        Paint()..color = c(const Color(0xFF56627C)),
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(0, -T * 0.41),
          width: T * 0.44,
          height: T * 0.07,
        ),
        Paint()..color = c(const Color(0xFF1A1412)),
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(side * T * 0.04, -T * 0.41),
          width: T * 0.1,
          height: T * 0.08,
        ),
        Paint()..color = c(const Color(0xFFE6BA58)),
      );
      for (final s in [-1.0, 1.0]) {
        final pRect = Rect.fromCenter(
          center: Offset(s * T * 0.24, -T * 0.76),
          width: T * 0.22,
          height: T * 0.17,
        );
        canvas.drawOval(
          pRect,
          Paint()
            ..shader = _vGrad(
              pRect,
              c(const Color(0xFF73809E)),
              c(const Color(0xFF3C4459)),
            ),
        );
        canvas.drawOval(
          pRect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = T * 0.02
            ..color = c(const Color(0xFFD6AC54)),
        );
      }
    }

    // Plumed Helmet & Visor.
    final headCenter = Offset(0, -T * 1.04);
    if (!silhouette) {
      final plumeWave = motion
          ? math.sin(time * 6 + hero.walk * 3) * 0.04
          : 0.0;
      final plume = Path()
        ..moveTo(-side * T * 0.02, -T * 1.24)
        ..quadraticBezierTo(
          -side * T * 0.28,
          -T * (1.36 + plumeWave),
          -side * T * 0.36,
          -T * (1.16 + plumeWave),
        )
        ..quadraticBezierTo(
          -side * T * 0.16,
          -T * 1.15,
          -side * T * 0.04,
          -T * 1.15,
        )
        ..close();
      canvas.drawPath(plume, Paint()..color = c(const Color(0xFFD94A5A)));
    }
    final headRect = Rect.fromCenter(
      center: headCenter,
      width: T * 0.4,
      height: T * 0.42,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(headRect, Radius.circular(T * 0.16)),
      Paint()
        ..shader = silhouette
            ? null
            : _vGrad(
                headRect,
                c(const Color(0xFF7582A1)),
                c(const Color(0xFF3D4559)),
              )
        ..color = c(const Color(0xFF59647D)),
    );
    if (!silhouette) {
      canvas.drawArc(
        Rect.fromCenter(center: headCenter, width: T * 0.36, height: T * 0.38),
        math.pi * 1.1,
        math.pi * 0.8,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = T * 0.025
          ..color = c(Colors.white.withValues(alpha: 0.38)),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(side * T * 0.02, -T * 1.19),
            width: T * 0.12,
            height: T * 0.12,
          ),
          Radius.circular(T * 0.04),
        ),
        Paint()..color = c(const Color(0xFFE6BA58)),
      );
      final visor = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(side * T * 0.07, -T * 1.03),
          width: T * 0.26,
          height: T * 0.1,
        ),
        Radius.circular(T * 0.04),
      );
      canvas.drawRRect(visor, Paint()..color = c(const Color(0xFF14111B)));
      final eyeColor = hero.dashing
          ? const Color(0xFF9FD8FF)
          : const Color(0xFFFFE9B0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(side * T * 0.09, -T * 1.03),
            width: T * 0.16,
            height: T * 0.042,
          ),
          Radius.circular(T * 0.02),
        ),
        Paint()..color = c(eyeColor),
      );
    }

    if (!silhouette) {
      if (!spearBehind) {
        _drawSpearAndArm(canvas, T, side, swingAngle, weaponReach, c);
      }
      _drawShieldAndArm(
        canvas,
        T: T,
        side: side,
        aim: hero.aim,
        push: shieldPush,
        bashing: hero.bashing,
        c: c,
      );
    }
  }

  static void _drawArcanistHero(
    Canvas canvas, {
    required Hero hero,
    required double T,
    required double time,
    required bool motion,
    required bool moving,
    required double stride,
    required double side,
    required double dirY,
    required double swingAngle,
    required double weaponReach,
    required double orbPush,
    required double attackProgress,
    required bool silhouette,
    required Color Function(Color) c,
  }) {
    // 1. Flowing astral mage coat tails.
    final sway =
        (motion ? math.sin(time * 4.0) * 0.05 : 0.0) -
        (hero.vx / 6).clamp(-0.35, 0.35);
    final flare = moving ? 0.12 : 0.04;
    final robe = Path()
      ..moveTo(-T * 0.2, -T * 0.88)
      ..lineTo(T * 0.2, -T * 0.88)
      ..quadraticBezierTo(
        T * (0.28 + flare) + sway * T,
        -T * 0.45,
        T * (0.32 + flare) + sway * T,
        -T * 0.06,
      )
      ..lineTo(-T * (0.32 + flare) + sway * T, -T * 0.06)
      ..quadraticBezierTo(
        -T * (0.28 + flare) + sway * T,
        -T * 0.45,
        -T * 0.2,
        -T * 0.88,
      )
      ..close();
    final robeRect = Rect.fromLTWH(-T * 0.35, -T * 0.9, T * 0.7, T * 0.86);
    canvas.drawPath(
      robe,
      Paint()
        ..shader = silhouette
            ? null
            : _vGrad(
                robeRect,
                c(const Color(0xFF28437A)),
                c(const Color(0xFF151E3C)),
              )
        ..color = c(const Color(0xFF243B6E)),
    );
    if (!silhouette) {
      canvas.drawPath(
        robe,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = T * 0.022
          ..color = c(const Color(0xFF5CC8FF).withValues(alpha: 0.55)),
      );
      // Gold rune sash down the front.
      canvas.drawLine(
        Offset(side * T * 0.04, -T * 0.85),
        Offset(side * T * 0.06, -T * 0.12),
        Paint()
          ..strokeWidth = T * 0.06
          ..color = c(const Color(0xFFE6BA58)),
      );
    }

    final staffBehind = dirY < -0.25 && !silhouette;
    if (staffBehind) {
      _drawStaffAndArm(
        canvas,
        T: T,
        side: side,
        angle: swingAngle,
        reach: weaponReach,
        time: time,
        motion: motion,
        attackProgress: attackProgress,
        c: c,
      );
    }

    // Boots peeking below coat
    final leftFoot = Offset(-T * 0.11 + stride * T * 0.09, -T * 0.03);
    final rightFoot = Offset(T * 0.11 - stride * T * 0.09, -T * 0.03);
    _drawBoot(canvas, leftFoot, T, c, silhouette, const Color(0xFF243252));
    _drawBoot(canvas, rightFoot, T, c, silhouette, const Color(0xFF243252));

    // High mantle shoulders
    if (!silhouette) {
      for (final s in [-1.0, 1.0]) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(s * T * 0.22, -T * 0.78),
            width: T * 0.22,
            height: T * 0.15,
          ),
          Paint()..color = c(const Color(0xFF335596)),
        );
      }
    }

    // Hooded cowl + glowing eyes + floating crystalline crown shards
    final headRect = Rect.fromCenter(
      center: Offset(0, -T * 1.04),
      width: T * 0.42,
      height: T * 0.44,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(headRect, Radius.circular(T * 0.19)),
      Paint()
        ..shader = silhouette
            ? null
            : _vGrad(
                headRect,
                c(const Color(0xFF395FA6)),
                c(const Color(0xFF1D2D56)),
              )
        ..color = c(const Color(0xFF2B4982)),
    );
    if (!silhouette) {
      canvas.drawCircle(
        Offset(side * T * 0.06, -T * 1.02),
        T * 0.14,
        Paint()..color = c(const Color(0xFF0A0D18)),
      );
      for (final ox in [-0.03, 0.06]) {
        canvas.drawCircle(
          Offset(side * T * 0.07 + ox * T, -T * 1.03),
          T * 0.026,
          Paint()..color = c(const Color(0xFF5CC8FF)),
        );
      }
      // 3 floating crown crystals above the hood
      for (var i = -1; i <= 1; i++) {
        final float = motion ? math.sin(time * 4 + i * 1.2) * T * 0.025 : 0.0;
        final shardCenter = Offset(i * T * 0.14, -T * 1.34 + float);
        final diamond = Path()
          ..moveTo(shardCenter.dx, shardCenter.dy - T * 0.07)
          ..lineTo(shardCenter.dx + T * 0.045, shardCenter.dy)
          ..lineTo(shardCenter.dx, shardCenter.dy + T * 0.07)
          ..lineTo(shardCenter.dx - T * 0.045, shardCenter.dy)
          ..close();
        canvas.drawPath(diamond, Paint()..color = c(const Color(0xFF5CC8FF)));
      }
    }

    if (!silhouette) {
      if (!staffBehind) {
        _drawStaffAndArm(
          canvas,
          T: T,
          side: side,
          angle: swingAngle,
          reach: weaponReach,
          time: time,
          motion: motion,
          attackProgress: attackProgress,
          c: c,
        );
      }
      // Off-hand hovering arcane orb (pulses big on Repulse Wave)
      final orbPos = Offset(
        -side * T * (0.3 + orbPush * 0.14),
        -T * 0.62 - orbPush * T * 0.08,
      );
      canvas.drawLine(
        Offset(-side * T * 0.18, -T * 0.74),
        Offset(-side * T * 0.25, -T * 0.64),
        Paint()
          ..strokeWidth = T * 0.075
          ..strokeCap = StrokeCap.round
          ..color = c(const Color(0xFF28437A)),
      );
      final orbR = T * (0.09 + orbPush * 0.1);
      canvas.drawCircle(
        orbPos,
        orbR * 1.5,
        Paint()..color = c(const Color(0x555CC8FF)),
      );
      canvas.drawCircle(
        orbPos,
        orbR,
        Paint()..color = c(const Color(0xFFBFE3FF)),
      );
    }
  }

  static void _drawShadowHero(
    Canvas canvas, {
    required Hero hero,
    required double T,
    required double time,
    required bool motion,
    required bool moving,
    required double stride,
    required double side,
    required double dirY,
    required double swingAngle,
    required double weaponReach,
    required double daggerPush,
    required bool silhouette,
    required Color Function(Color) c,
  }) {
    // 1. Twin split scarf tails trailing behind.
    final sway =
        (motion ? math.sin(time * 6.5) * 0.06 : 0.0) -
        (hero.vx / 5).clamp(-0.4, 0.4);
    final stretch = hero.dashing ? 0.38 : (moving ? 0.22 : 0.08);
    for (final i in [0, 1]) {
      final tail = Path()
        ..moveTo(-side * T * 0.08, -T * (0.86 - i * 0.06))
        ..quadraticBezierTo(
          -side * T * (0.32 + stretch) + sway * T,
          -T * (0.78 - i * 0.14),
          -side * T * (0.48 + stretch * 1.2) + sway * T * (1.3 + i * 0.3),
          -T * (0.58 - i * 0.22),
        )
        ..lineTo(-side * T * 0.12, -T * (0.72 - i * 0.06))
        ..close();
      canvas.drawPath(
        tail,
        Paint()
          ..color = c(
            silhouette
                ? const Color(0xFF4ADE9F)
                : (i == 0 ? const Color(0xFF1F4B43) : const Color(0xFF2D6D5E)),
          ),
      );
    }

    final bladeBehind = dirY < -0.25 && !silhouette;
    if (bladeBehind) {
      _drawTwinDaggers(
        canvas,
        T: T,
        side: side,
        angle: swingAngle,
        reach: weaponReach,
        fanPush: daggerPush,
        combo: hero.combo,
        c: c,
      );
    }

    // Agile boots
    final leftFoot = Offset(-T * 0.12 + stride * T * 0.13, -T * 0.03);
    final rightFoot = Offset(T * 0.12 - stride * T * 0.13, -T * 0.03);
    _drawBoot(canvas, leftFoot, T, c, silhouette, const Color(0xFF262A34));
    _drawBoot(canvas, rightFoot, T, c, silhouette, const Color(0xFF262A34));

    // Sleek stealth cuirass & crossed straps
    final torsoRect = Rect.fromCenter(
      center: Offset(0, -T * 0.56),
      width: T * 0.4,
      height: T * 0.48,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(torsoRect, Radius.circular(T * 0.11)),
      Paint()
        ..shader = silhouette
            ? null
            : _vGrad(
                torsoRect,
                c(const Color(0xFF2E3340)),
                c(const Color(0xFF181A22)),
              )
        ..color = c(const Color(0xFF232732)),
    );
    if (!silhouette) {
      final strap = Paint()
        ..strokeWidth = T * 0.04
        ..color = c(const Color(0xFF4ADE9F).withValues(alpha: 0.7));
      canvas.drawLine(
        Offset(-T * 0.16, -T * 0.76),
        Offset(T * 0.16, -T * 0.42),
        strap,
      );
      canvas.drawLine(
        Offset(T * 0.16, -T * 0.76),
        Offset(-T * 0.16, -T * 0.42),
        strap,
      );
    }

    // Assassin hood, face mask & glowing emerald eyes
    final headRect = Rect.fromCenter(
      center: Offset(0, -T * 1.0),
      width: T * 0.38,
      height: T * 0.4,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(headRect, Radius.circular(T * 0.16)),
      Paint()
        ..shader = silhouette
            ? null
            : _vGrad(
                headRect,
                c(const Color(0xFF343A4A)),
                c(const Color(0xFF1B1E28)),
              )
        ..color = c(const Color(0xFF282D3A)),
    );
    if (!silhouette) {
      // Mask wrap
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(side * T * 0.04, -T * 0.93),
            width: T * 0.3,
            height: T * 0.14,
          ),
          Radius.circular(T * 0.06),
        ),
        Paint()..color = c(const Color(0xFF1B453C)),
      );
      // Glowing emerald eyes
      for (final ox in [-0.03, 0.07]) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(side * T * 0.07 + ox * T, -T * 1.03),
            width: T * 0.075,
            height: T * 0.042,
          ),
          Paint()..color = c(const Color(0xFF4ADE9F)),
        );
      }
    }

    if (!silhouette && !bladeBehind) {
      _drawTwinDaggers(
        canvas,
        T: T,
        side: side,
        angle: swingAngle,
        reach: weaponReach,
        fanPush: daggerPush,
        combo: hero.combo,
        c: c,
      );
    }
  }

  static void _drawBoot(
    Canvas canvas,
    Offset foot,
    double T,
    Color Function(Color) c,
    bool silhouette,
    Color bootColor,
  ) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(foot.dx - T * 0.065, -T * 0.36, T * 0.13, T * 0.32),
        Radius.circular(T * 0.04),
      ),
      Paint()..color = c(const Color(0xFF232836)),
    );
    if (!silhouette) {
      canvas.drawCircle(
        Offset(foot.dx, -T * 0.2),
        T * 0.055,
        Paint()..color = c(const Color(0xFF5D6882)),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: foot - Offset(0, T * 0.05),
          width: T * 0.16,
          height: T * 0.12,
        ),
        Radius.circular(T * 0.04),
      ),
      Paint()..color = c(silhouette ? const Color(0xFF9FD8FF) : bootColor),
    );
  }

  static void _drawSpearAndArm(
    Canvas canvas,
    double T,
    double side,
    double angle,
    double reach,
    Color Function(Color) c,
  ) {
    final shoulder = Offset(side * T * 0.22, -T * 0.72);
    final dir = Offset(math.cos(angle), math.sin(angle) * 0.8);
    final norm = dir.distance > 0.001 ? dir / dir.distance : const Offset(1, 0);
    final hand = Offset(0, -T * 0.56) + norm * T * (0.14 + reach * 0.65);

    canvas.drawLine(
      shoulder,
      hand,
      Paint()
        ..strokeWidth = T * 0.09
        ..strokeCap = StrokeCap.round
        ..color = c(const Color(0xFF3A4358)),
    );

    final base = hand - norm * T * (0.48 - reach * 0.35);
    final tip = hand + norm * T * (0.88 + reach * 0.45);
    final collar = tip - norm * T * 0.24;

    canvas.drawLine(
      base,
      collar,
      Paint()
        ..strokeWidth = T * 0.055
        ..strokeCap = StrokeCap.round
        ..color = c(const Color(0xFF6B4326)),
    );
    canvas.drawCircle(
      hand,
      T * 0.07,
      Paint()..color = c(const Color(0xFF5D6882)),
    );
    canvas.drawCircle(
      collar,
      T * 0.058,
      Paint()..color = c(const Color(0xFFE6BA58)),
    );
    final perp = Offset(-norm.dy, norm.dx);
    final blade = Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(collar.dx + perp.dx * T * 0.088, collar.dy + perp.dy * T * 0.088)
      ..lineTo(collar.dx - norm.dx * T * 0.04, collar.dy - norm.dy * T * 0.04)
      ..lineTo(collar.dx - perp.dx * T * 0.088, collar.dy - perp.dy * T * 0.088)
      ..close();
    canvas.drawPath(blade, Paint()..color = c(const Color(0xFFFFE9B0)));
    canvas.drawPath(
      blade,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = T * 0.018
        ..color = c(Colors.white),
    );
  }

  static void _drawStaffAndArm(
    Canvas canvas, {
    required double T,
    required double side,
    required double angle,
    required double reach,
    required double time,
    required bool motion,
    required double attackProgress,
    required Color Function(Color) c,
  }) {
    final shoulder = Offset(side * T * 0.2, -T * 0.72);
    final dir = Offset(math.cos(angle), math.sin(angle) * 0.8);
    final norm = dir.distance > 0.001 ? dir / dir.distance : const Offset(1, 0);
    final hand = Offset(0, -T * 0.58) + norm * T * (0.2 + reach * 0.7);
    canvas.drawLine(
      shoulder,
      hand,
      Paint()
        ..strokeWidth = T * 0.08
        ..strokeCap = StrokeCap.round
        ..color = c(const Color(0xFF28437A)),
    );
    final base = hand - norm * T * 0.35;
    final head = hand + norm * T * (0.68 + reach * 0.4);
    canvas.drawLine(
      base,
      head,
      Paint()
        ..strokeWidth = T * 0.05
        ..strokeCap = StrokeCap.round
        ..color = c(const Color(0xFF6B4E35)),
    );
    // Gold crescent cradle + levitating diamond crystal
    canvas.drawCircle(
      head,
      T * 0.075,
      Paint()..color = c(const Color(0xFFE6BA58)),
    );
    final spin = motion ? math.sin(time * 4) * 0.03 : 0.0;
    final crystalCenter = head + norm * T * (0.14 + spin);
    final flare = attackProgress > 0 ? math.sin(attackProgress * math.pi) : 0.0;
    final cr = T * (0.09 + flare * 0.06);
    final crystal = Path()
      ..moveTo(crystalCenter.dx, crystalCenter.dy - cr)
      ..lineTo(crystalCenter.dx + cr * 0.65, crystalCenter.dy)
      ..lineTo(crystalCenter.dx, crystalCenter.dy + cr)
      ..lineTo(crystalCenter.dx - cr * 0.65, crystalCenter.dy)
      ..close();
    canvas.drawPath(
      crystal,
      Paint()
        ..color = c(_mix(const Color(0xFF5CC8FF), Colors.white, flare * 0.7)),
    );
  }

  static void _drawTwinDaggers(
    Canvas canvas, {
    required double T,
    required double side,
    required double angle,
    required double reach,
    required double fanPush,
    required int combo,
    required Color Function(Color) c,
  }) {
    final dir = Offset(math.cos(angle), math.sin(angle) * 0.8);
    final norm = dir.distance > 0.001 ? dir / dir.distance : const Offset(1, 0);
    final perp = Offset(-norm.dy, norm.dx);

    void drawOne(double handSign, double ext, double spreadAng) {
      final shoulder = Offset(handSign * T * 0.18, -T * 0.7);
      final hand =
          Offset(handSign * T * 0.16, -T * 0.52) +
          norm * T * (0.1 + ext * 0.5) +
          perp * handSign * T * 0.06;
      canvas.drawLine(
        shoulder,
        hand,
        Paint()
          ..strokeWidth = T * 0.08
          ..strokeCap = StrokeCap.round
          ..color = c(const Color(0xFF2E3340)),
      );
      final dAng = angle + handSign * spreadAng;
      final bDir = Offset(math.cos(dAng), math.sin(dAng) * 0.8);
      final bNorm = bDir.distance > 0.001
          ? bDir / bDir.distance
          : const Offset(1, 0);
      final bPerp = Offset(-bNorm.dy, bNorm.dx);
      final tip = hand + bNorm * T * (0.48 + ext * 0.35);
      final blade = Path()
        ..moveTo(tip.dx, tip.dy)
        ..quadraticBezierTo(
          hand.dx + bNorm.dx * T * 0.25 + bPerp.dx * T * 0.07,
          hand.dy + bNorm.dy * T * 0.25 + bPerp.dy * T * 0.07,
          hand.dx,
          hand.dy,
        )
        ..lineTo(hand.dx - bPerp.dx * T * 0.05, hand.dy - bPerp.dy * T * 0.05)
        ..close();
      canvas.drawPath(blade, Paint()..color = c(const Color(0xFF4ADE9F)));
      canvas.drawPath(
        blade,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = T * 0.016
          ..color = c(Colors.white),
      );
    }

    final leftExt = combo == 1 || combo == 2 ? reach : fanPush * 0.25;
    final rightExt = combo == 0 || combo == 2 ? reach : fanPush * 0.25;
    drawOne(-1.0, leftExt, 0.25);
    drawOne(1.0, rightExt, -0.25);
  }

  static void _drawShieldAndArm(
    Canvas canvas, {
    required double T,
    required double side,
    required double aim,
    required double push,
    required bool bashing,
    required Color Function(Color) c,
  }) {
    final shoulder = Offset(-side * T * 0.22, -T * 0.72);
    final pos = bashing
        ? Offset(
            math.cos(aim) * T * (0.28 + push * 0.26),
            -T * 0.54 + math.sin(aim) * T * 0.2,
          )
        : Offset(-side * T * 0.26, -T * 0.54);
    canvas.drawLine(
      shoulder,
      pos,
      Paint()
        ..strokeWidth = T * 0.085
        ..strokeCap = StrokeCap.round
        ..color = c(const Color(0xFF3A4358)),
    );

    final scale = bashing ? 1.28 : 1.0;
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.scale(scale, scale);

    final shield = Path()
      ..moveTo(-T * 0.14, -T * 0.18)
      ..lineTo(T * 0.14, -T * 0.18)
      ..lineTo(T * 0.14, T * 0.04)
      ..quadraticBezierTo(0, T * 0.22, 0, T * 0.22)
      ..quadraticBezierTo(0, T * 0.22, -T * 0.14, T * 0.04)
      ..close();
    final sRect = Rect.fromCenter(
      center: Offset.zero,
      width: T * 0.28,
      height: T * 0.4,
    );
    canvas.drawPath(
      shield,
      Paint()
        ..shader = _vGrad(
          sRect,
          c(bashing ? const Color(0xFF5CA0DB) : const Color(0xFF45597E)),
          c(bashing ? const Color(0xFF285582) : const Color(0xFF232E42)),
        ),
    );
    canvas.drawPath(
      shield,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = T * 0.035
        ..color = c(
          bashing ? const Color(0xFF9FD8FF) : const Color(0xFFD9B058),
        ),
    );
    canvas.drawCircle(
      Offset(0, -T * 0.02),
      T * 0.045,
      Paint()
        ..color = c(
          bashing ? const Color(0xFFFFFFFF) : const Color(0xFFE6BA58),
        ),
    );
    canvas.restore();
  }

  // Companion lamp-wisp --------------------------------------------------------

  static void drawLampWisp(
    Canvas canvas, {
    required Offset center,
    required double T,
    required double time,
    required bool motion,
  }) {
    final glow = Rect.fromCircle(center: center, radius: T * 0.65);
    canvas.drawCircle(
      center,
      T * 0.65,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFFFC46B).withValues(alpha: 0.48),
            const Color(0x00FFC46B),
          ],
        ).createShader(glow),
    );
    canvas.save();
    canvas.translate(center.dx, center.dy);
    if (motion) canvas.rotate(time * 1.4);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: T * 0.46, height: T * 0.24),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = T * 0.025
        ..color = const Color(0xFFE6BA58).withValues(alpha: 0.85),
    );
    canvas.restore();

    canvas.drawCircle(
      center,
      T * 0.15,
      Paint()..color = const Color(0xFFFFC966),
    );
    canvas.drawCircle(
      center,
      T * 0.085,
      Paint()..color = const Color(0xFFFFF6DC),
    );
    canvas.drawCircle(
      center,
      T * 0.17,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = T * 0.022
        ..color = const Color(0xFFD6AC54).withValues(alpha: 0.75),
    );
  }

  // NPC: The Archivist (Sage) --------------------------------------------------

  static void drawSage(
    Canvas canvas, {
    required Offset feet,
    required double T,
    required double time,
    required bool motion,
    required bool faceLeft,
  }) {
    final bob = motion ? math.sin(time * 1.6) * 0.03 : 0.0;
    final side = faceLeft ? -1.0 : 1.0;
    final at = feet - Offset(0, bob * T);

    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(_modelScale, _modelScale);

    final robe = Path()
      ..moveTo(-T * 0.36, 0)
      ..lineTo(-T * 0.24, -T * 0.96)
      ..lineTo(T * 0.24, -T * 0.96)
      ..lineTo(T * 0.36, 0)
      ..close();
    canvas.drawPath(
      robe,
      Paint()
        ..shader = _vGrad(
          Rect.fromLTWH(-T * 0.36, -T, T * 0.72, T),
          const Color(0xFF283A66),
          const Color(0xFF161D36),
        ),
    );
    canvas.drawLine(
      Offset(side * T * 0.05, -T * 0.94),
      Offset(side * T * 0.08, -T * 0.08),
      Paint()
        ..strokeWidth = T * 0.07
        ..color = const Color(0xFFD6AC54),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, -T * 1.15),
          width: T * 0.44,
          height: T * 0.46,
        ),
        Radius.circular(T * 0.2),
      ),
      Paint()..color = const Color(0xFF334980),
    );
    canvas.drawCircle(
      Offset(side * T * 0.06, -T * 1.13),
      T * 0.14,
      Paint()..color = const Color(0xFF0E101A),
    );
    for (final dx in [-0.04, 0.05]) {
      canvas.drawCircle(
        Offset(side * T * 0.08 + dx * T, -T * 1.14),
        T * 0.025,
        Paint()..color = const Color(0xFFBFE3FF),
      );
    }

    final staffX = side * T * 0.36;
    canvas.drawLine(
      Offset(side * T * 0.18, -T * 0.8),
      Offset(staffX, -T * 0.72),
      Paint()
        ..strokeWidth = T * 0.075
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF334980),
    );
    canvas.drawLine(
      Offset(staffX, 0),
      Offset(staffX, -T * 1.56),
      Paint()
        ..strokeWidth = T * 0.05
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF8B6239),
    );
    final tip = Offset(staffX, -T * 1.62);
    canvas.drawCircle(
      tip,
      T * 0.38,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            const Color(0xFFBFE3FF).withValues(alpha: 0.45),
            const Color(0x00BFE3FF),
          ],
        ).createShader(Rect.fromCircle(center: tip, radius: T * 0.38)),
    );
    canvas.drawCircle(tip, T * 0.08, Paint()..color = const Color(0xFFE5F4FF));

    final bookBob = motion ? math.sin(time * 2.5) * T * 0.05 : 0.0;
    final bookPos = Offset(-side * T * 0.42, -T * 0.85 + bookBob);
    canvas.save();
    canvas.translate(bookPos.dx, bookPos.dy);
    canvas.rotate(-side * 0.18);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: T * 0.28, height: T * 0.22),
        Radius.circular(T * 0.03),
      ),
      Paint()..color = const Color(0xFF6B3E26),
    );
    canvas.drawRect(
      Rect.fromCenter(center: Offset.zero, width: T * 0.22, height: T * 0.16),
      Paint()..color = const Color(0xFFF3E6C8),
    );
    canvas.drawLine(
      Offset(0, -T * 0.07),
      Offset(0, T * 0.07),
      Paint()
        ..strokeWidth = 1.2
        ..color = const Color(0xFFB88A3E),
    );
    canvas.restore();

    canvas.restore();
  }

  // Enemies, Sentinels, Training Dummy & Realm Bosses --------------------------

  static void drawEnemy(
    Canvas canvas, {
    required Enemy enemy,
    required Offset feet,
    required double T,
    required double time,
    required bool motion,
    required Color realmColor,
    required World? realm,
  }) {
    final dying = enemy.alive ? 0.0 : (enemy.dying / 0.5).clamp(0.0, 1.0);
    final appear = enemy.appear;
    final windup = enemy.state == EnemyState.windup
        ? (1 - enemy.timer / enemy.dur).clamp(0.0, 1.0)
        : 0.0;
    final charge = enemy.state == EnemyState.charge
        ? (1 - enemy.timer / enemy.dur).clamp(0.0, 1.0)
        : 0.0;

    final hover = enemy.kind == EnemyKind.wisp
        ? 0.42
        : (enemy.boss ? 0.18 : 0.0);
    final bobAmp = enemy.dummy
        ? 0.0
        : (enemy.kind == EnemyKind.wisp ? 0.08 : (enemy.boss ? 0.06 : 0.045));
    final bob = motion ? math.sin(enemy.age * 3.0 + enemy.phase) * bobAmp : 0.0;

    var sx = 1.0;
    var sy = 1.0;
    var tilt = enemy.dummy
        ? enemy.wobble
        : (motion ? math.sin(enemy.age * 3.2 + enemy.phase) * 0.05 : 0.0);
    var shift = Offset.zero;
    if (enemy.state == EnemyState.windup) {
      sx = 1 + 0.2 * windup;
      sy = 1 - 0.18 * windup;
      shift = Offset(-enemy.aimX, -enemy.aimY * 0.6) * T * 0.12 * windup;
    } else if (enemy.state == EnemyState.lunge) {
      sx = 1.24;
      sy = 0.85;
    } else if (enemy.stun > 0 && !enemy.dummy) {
      tilt = math.sin(enemy.age * 24) * 0.12;
    }

    final scale = (0.75 + 0.25 * appear) * (1 + dying * 0.65) * _modelScale;
    final opacity = (appear * (1 - dying)).clamp(0.0, 1.0);
    if (opacity <= 0.01) return;

    final at = feet - Offset(0, (hover + bob) * T) + shift;
    final flash = enemy.flash > 0
        ? (enemy.flash / 0.14).clamp(0.0, 1.0) * 0.85
        : 0.0;
    Color c(Color base) {
      final out = flash > 0 ? _mix(base, Colors.white, flash) : base;
      return out.withValues(alpha: out.a * opacity);
    }

    if (enemy.boss && enemy.alive) {
      final enraged = enemy.hp <= enemy.maxHp / 2;
      final auraCenter = at - Offset(0, T * 1.25);
      final auraR = T * 2.1;
      canvas.drawCircle(
        auraCenter,
        auraR,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(
            colors: [
              (enraged ? const Color(0xFFFF5A3C) : realmColor).withValues(
                alpha: 0.34,
              ),
              const Color(0x00000000),
            ],
          ).createShader(Rect.fromCircle(center: auraCenter, radius: auraR)),
      );
    }

    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(tilt);
    canvas.scale(
      (enemy.facingLeft && !enemy.dummy ? -1.0 : 1.0) * sx * scale,
      sy * scale,
    );

    if (enemy.dummy) {
      _drawDummy(canvas, T, c);
    } else {
      switch (enemy.kind) {
        case EnemyKind.inkblot:
          if (enemy.passive) {
            _drawBugCritter(canvas, T, enemy.age, motion, c);
          } else {
            _drawInkblotStalker(
              canvas,
              T,
              enemy.age,
              motion,
              realmColor,
              windup,
              c,
            );
          }
        case EnemyKind.wisp:
          _drawEnemyWisp(canvas, T, enemy.age, motion, realmColor, charge, c);
        case EnemyKind.sentinel:
          _drawSentinel(
            canvas,
            T: T,
            enemy: enemy,
            realmColor: realmColor,
            windup: windup,
            c: c,
          );
        case EnemyKind.boss:
          _drawBoss(
            canvas,
            T: T,
            enemy: enemy,
            realm: realm ?? World.synapse,
            realmColor: realmColor,
            motion: motion,
            windup: windup,
            charge: charge,
            c: c,
          );
      }
    }

    canvas.restore();

    if (enemy.alive && !enemy.dummy && enemy.stun > 0.05 && motion) {
      final headTop = switch (enemy.kind) {
        EnemyKind.inkblot => 1.05,
        EnemyKind.wisp => 1.45,
        EnemyKind.sentinel => 1.8,
        EnemyKind.boss => 2.75,
      };
      for (var i = 0; i < 3; i++) {
        final a = enemy.age * 6 + i * 2.09;
        final o =
            at +
            Offset(
              math.cos(a) * T * 0.3,
              -T * headTop + math.sin(a) * T * 0.08,
            );
        canvas.drawCircle(
          o,
          T * 0.038,
          Paint()
            ..blendMode = BlendMode.plus
            ..color = const Color(0xFFFFE08A),
        );
      }
    }
  }

  static void _drawDummy(Canvas canvas, double T, Color Function(Color) c) {
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(0, -T * 0.04),
        width: T * 0.44,
        height: T * 0.08,
      ),
      Paint()..color = c(const Color(0xFF4A2E1A)),
    );
    canvas.drawLine(
      Offset(0, -T * 0.04),
      Offset(0, -T * 1.1),
      Paint()
        ..strokeWidth = T * 0.09
        ..strokeCap = StrokeCap.round
        ..color = c(const Color(0xFF6B4326)),
    );
    canvas.drawLine(
      Offset(-T * 0.36, -T * 0.72),
      Offset(T * 0.36, -T * 0.72),
      Paint()
        ..strokeWidth = T * 0.075
        ..strokeCap = StrokeCap.round
        ..color = c(const Color(0xFF6B4326)),
    );
    final torsoR = Rect.fromCenter(
      center: Offset(0, -T * 0.58),
      width: T * 0.44,
      height: T * 0.5,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(torsoR, Radius.circular(T * 0.14)),
      Paint()
        ..shader = _vGrad(
          torsoR,
          c(const Color(0xFFC49E68)),
          c(const Color(0xFF936F40)),
        ),
    );
    canvas.drawCircle(
      Offset(0, -T * 0.58),
      T * 0.14,
      Paint()..color = c(const Color(0xFFCC3B48)),
    );
    canvas.drawCircle(
      Offset(0, -T * 0.58),
      T * 0.065,
      Paint()..color = c(const Color(0xFFF3E6C8)),
    );
    canvas.drawCircle(
      Offset(0, -T * 1.0),
      T * 0.19,
      Paint()..color = c(const Color(0xFFC8A169)),
    );
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(0, -T * 1.04),
        width: T * 0.4,
        height: T * 0.38,
      ),
      math.pi,
      math.pi,
      true,
      Paint()..color = c(const Color(0xFF566178)),
    );
  }

  static void _drawBugCritter(
    Canvas canvas,
    double T,
    double age,
    bool motion,
    Color Function(Color) c,
  ) {
    final scuttle = motion ? math.sin(age * 14) * T * 0.04 : 0.0;
    for (var i = 0; i < 3; i++) {
      final x = (-0.16 + i * 0.16) * T;
      final leg = (i.isEven ? 1 : -1) * scuttle;
      for (final s in [-1.0, 1.0]) {
        canvas.drawLine(
          Offset(x, -T * 0.2),
          Offset(x + s * T * 0.14, -T * 0.02 + leg),
          Paint()
            ..strokeWidth = T * 0.038
            ..strokeCap = StrokeCap.round
            ..color = c(const Color(0xFF1A2038)),
        );
      }
    }
    final shell = Rect.fromCenter(
      center: Offset(0, -T * 0.28),
      width: T * 0.58,
      height: T * 0.44,
    );
    canvas.drawOval(
      shell,
      Paint()
        ..shader = _vGrad(
          shell,
          c(const Color(0xFF3E56AA)),
          c(const Color(0xFF1F2B5E)),
        ),
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(T * 0.04, -T * 0.35),
        width: T * 0.32,
        height: T * 0.18,
      ),
      Paint()..color = c(const Color(0xFF6682DE)),
    );
    for (final y in [-0.31, -0.22]) {
      canvas.drawCircle(
        Offset(T * 0.21, T * y),
        T * 0.042,
        Paint()..color = c(const Color(0xFFFFD55A)),
      );
    }
  }

  static void _drawInkblotStalker(
    Canvas canvas,
    double T,
    double age,
    bool motion,
    Color realmColor,
    double windup,
    Color Function(Color) c,
  ) {
    final wave = motion ? math.sin(age * 9) * 0.065 : 0.0;
    final body = Path()
      ..moveTo(-T * 0.34, -T * 0.04)
      ..lineTo(-T * 0.42, -T * (0.38 + wave))
      ..lineTo(-T * 0.22, -T * 0.72)
      ..lineTo(-T * 0.04, -T * (0.58 - wave))
      ..lineTo(T * 0.14, -T * 0.76)
      ..lineTo(T * 0.38, -T * 0.44)
      ..lineTo(T * 0.3, -T * 0.05)
      ..close();
    final rect = Rect.fromLTWH(-T * 0.42, -T * 0.76, T * 0.8, T * 0.72);
    canvas.drawPath(
      body,
      Paint()
        ..shader = _vGrad(
          rect,
          c(_mix(const Color(0xFF28223D), realmColor, 0.2)),
          c(const Color(0xFF0E0C15)),
        ),
    );
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = T * 0.032
        ..color = c(_mix(realmColor, const Color(0xFFFF4A52), windup)),
    );
    final eye = _mix(realmColor, const Color(0xFFFF4A52), 0.35 + windup * 0.65);
    for (final ox in [0.02, 0.18]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(ox * T, -T * 0.36),
          width: T * 0.095,
          height: T * (0.065 + windup * 0.04),
        ),
        Paint()..color = c(eye),
      );
    }
  }

  static void _drawEnemyWisp(
    Canvas canvas,
    double T,
    double age,
    bool motion,
    Color realmColor,
    double charge,
    Color Function(Color) c,
  ) {
    final drift = motion ? math.sin(age * 5) * T * 0.04 : 0.0;
    final tail = Path()
      ..moveTo(-T * 0.28, -T * 0.55)
      ..quadraticBezierTo(0, -T * 1.18, T * 0.28, -T * 0.55)
      ..lineTo(T * 0.18, -T * (0.1 + drift / T))
      ..lineTo(0, -T * 0.25)
      ..lineTo(-T * 0.18, -T * (0.1 - drift / T))
      ..close();
    canvas.drawPath(
      tail,
      Paint()
        ..shader = _vGrad(
          Rect.fromLTWH(-T * 0.28, -T * 1.18, T * 0.56, T * 1.1),
          c(_mix(const Color(0xFF342B54), realmColor, 0.4)),
          c(const Color(0xFF141024)),
        ),
    );

    for (var i = 0; i < 4; i++) {
      final a = (motion ? age * 2.8 : 0.0) + i * math.pi / 2;
      final shard = Offset(
        math.cos(a) * T * 0.4,
        -T * 0.65 + math.sin(a) * T * 0.15,
      );
      canvas.drawCircle(
        shard,
        T * 0.052,
        Paint()..color = c(_mix(realmColor, Colors.white, 0.4 + charge * 0.5)),
      );
    }

    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0, -T * 0.72),
        width: T * 0.36,
        height: T * 0.42,
      ),
      Paint()..color = c(const Color(0xFFECE6F8)),
    );
    canvas.drawCircle(
      Offset(T * 0.04, -T * 0.72),
      T * (0.075 + charge * 0.05),
      Paint()..color = c(_mix(realmColor, Colors.white, charge)),
    );
  }

  static void _drawSentinel(
    Canvas canvas, {
    required double T,
    required Enemy enemy,
    required Color realmColor,
    required double windup,
    required Color Function(Color) c,
  }) {
    final guarding = enemy.stun <= 0 && enemy.state == EnemyState.chase;

    for (final x in [-0.15, 0.15]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(x * T, -T * 0.12),
            width: T * 0.19,
            height: T * 0.24,
          ),
          Radius.circular(T * 0.04),
        ),
        Paint()..color = c(const Color(0xFF252A36)),
      );
    }
    final tRect = Rect.fromCenter(
      center: Offset(0, -T * 0.62),
      width: T * 0.64,
      height: T * 0.7,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(tRect, Radius.circular(T * 0.14)),
      Paint()
        ..shader = _vGrad(
          tRect,
          c(const Color(0xFF475169)),
          c(const Color(0xFF242A38)),
        ),
    );
    // Glowing chest furnace slit
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(T * 0.05, -T * 0.64),
          width: T * 0.22,
          height: T * 0.07,
        ),
        Radius.circular(T * 0.03),
      ),
      Paint()..color = c(_mix(realmColor, const Color(0xFFFF6A4A), windup)),
    );
    for (final s in [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(s * T * 0.35, -T * 0.88),
          width: T * 0.26,
          height: T * 0.2,
        ),
        Paint()..color = c(const Color(0xFF56627E)),
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(0, -T * 1.15),
          width: T * 0.44,
          height: T * 0.44,
        ),
        Radius.circular(T * 0.12),
      ),
      Paint()..color = c(const Color(0xFF4B5670)),
    );
    for (final s in [-1.0, 1.0]) {
      final horn = Path()
        ..moveTo(s * T * 0.16, -T * 1.28)
        ..lineTo(s * T * 0.34, -T * 1.54)
        ..lineTo(s * T * 0.22, -T * 1.18)
        ..close();
      canvas.drawPath(horn, Paint()..color = c(const Color(0xFFD2CEE0)));
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(T * 0.08, -T * 1.14),
          width: T * 0.22,
          height: T * 0.06,
        ),
        Radius.circular(T * 0.02),
      ),
      Paint()..color = c(_mix(realmColor, const Color(0xFFFF4A52), windup)),
    );

    final halberdAng = -0.5 - windup * 1.1;
    canvas.save();
    canvas.translate(-T * 0.12, -T * 0.7);
    canvas.rotate(halberdAng);
    canvas.drawLine(
      Offset.zero,
      Offset(T * 0.88, -T * 0.25),
      Paint()
        ..strokeWidth = T * 0.062
        ..color = c(const Color(0xFF5E3A22)),
    );
    final axe = Path()
      ..moveTo(T * 0.68, -T * 0.22)
      ..lineTo(T * 0.98, -T * 0.44)
      ..lineTo(T * 0.94, -T * 0.02)
      ..close();
    canvas.drawPath(axe, Paint()..color = c(const Color(0xFFDDE3F0)));
    canvas.restore();

    final shieldOffset = guarding
        ? Offset(T * 0.27, -T * 0.56)
        : Offset(-T * 0.08, -T * 0.48);
    canvas.save();
    canvas.translate(shieldOffset.dx, shieldOffset.dy);
    if (!guarding) canvas.rotate(-0.4);
    final sRect = Rect.fromCenter(
      center: Offset.zero,
      width: T * 0.26,
      height: T * 0.68,
    );
    final tower = RRect.fromRectAndRadius(sRect, Radius.circular(T * 0.05));
    canvas.drawRRect(
      tower,
      Paint()
        ..shader = _vGrad(
          sRect,
          c(const Color(0xFF394664)),
          c(const Color(0xFF1D2434)),
        ),
    );
    canvas.drawRRect(
      tower,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = T * 0.042
        ..color = c(
          guarding ? const Color(0xFF9FD8FF) : const Color(0xFF6B748B),
        ),
    );
    canvas.drawCircle(
      Offset.zero,
      T * 0.05,
      Paint()
        ..color = c(
          guarding ? const Color(0xFFE6BA58) : const Color(0xFF6B748B),
        ),
    );
    canvas.restore();
  }

  static void _drawBoss(
    Canvas canvas, {
    required double T,
    required Enemy enemy,
    required World realm,
    required Color realmColor,
    required bool motion,
    required double windup,
    required double charge,
    required Color Function(Color) c,
  }) {
    final enraged = enemy.hp <= enemy.maxHp / 2;
    final accent = enraged ? const Color(0xFFFF5A3C) : realmColor;
    final age = enemy.age;
    final pulse = motion ? math.sin(age * (enraged ? 7 : 3.5)) * 0.04 : 0.0;

    final cloak = Path()
      ..moveTo(-T * 0.66, 0)
      ..lineTo(-T * 0.48, -T * 1.68)
      ..lineTo(T * 0.48, -T * 1.68)
      ..lineTo(T * 0.66, 0)
      ..close();
    canvas.drawPath(
      cloak,
      Paint()
        ..shader = _vGrad(
          Rect.fromLTWH(-T * 0.66, -T * 1.68, T * 1.32, T * 1.68),
          c(_mix(const Color(0xFF28203B), accent, 0.3)),
          c(const Color(0xFF0E0B16)),
        ),
    );
    canvas.drawPath(
      cloak,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = T * 0.045
        ..color = c(accent.withValues(alpha: 0.85)),
    );

    final handLift = (windup + charge) * T * 0.35;
    for (final s in [-1.0, 1.0]) {
      final sway = motion ? math.sin(age * 3 + s) * T * 0.06 : 0.0;
      final hand = Offset(s * T * 0.74, -T * 0.96 - handLift + sway);
      final hRect = Rect.fromCenter(
        center: hand,
        width: T * 0.26,
        height: T * 0.3,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(hRect, Radius.circular(T * 0.07)),
        Paint()
          ..shader = _vGrad(
            hRect,
            c(_mix(const Color(0xFF3E3556), accent, 0.5)),
            c(const Color(0xFF1A1526)),
          ),
      );
      canvas.drawCircle(
        hand,
        T * 0.075,
        Paint()
          ..color = c(_mix(accent, Colors.white, math.max(windup, charge))),
      );
    }

    switch (realm) {
      case World.synapse:
        final gearCenter = Offset(0, -T * 1.48);
        canvas.save();
        canvas.translate(gearCenter.dx, gearCenter.dy);
        if (motion) canvas.rotate(age * (enraged ? 1.8 : 0.8));
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          canvas.drawRect(
            Rect.fromCenter(
              center: Offset(math.cos(a) * T * 0.8, math.sin(a) * T * 0.8),
              width: T * 0.17,
              height: T * 0.17,
            ),
            Paint()..color = c(const Color(0xFFD6AC54)),
          );
        }
        canvas.drawCircle(
          Offset.zero,
          T * 0.74,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = T * 0.075
            ..color = c(accent),
        );
        canvas.restore();
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(0, -T * 1.65),
            width: T * 0.64,
            height: T * 0.72,
          ),
          math.pi / 2,
          math.pi,
          true,
          Paint()..color = c(const Color(0xFFD6AC54)),
        );
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(0, -T * 1.65),
            width: T * 0.64,
            height: T * 0.72,
          ),
          -math.pi / 2,
          math.pi,
          true,
          Paint()..color = c(const Color(0xFF282040)),
        );
      case World.centuries:
        for (var i = 0; i < 2; i++) {
          canvas.save();
          canvas.translate(0, -T * 1.38);
          canvas.rotate(
            (i == 0 ? 0.5 : -0.5) + (motion ? age * (i == 0 ? 1.1 : -0.9) : 0),
          );
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: T * 1.6,
              height: T * 0.46,
            ),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = T * 0.048
              ..color = c(accent),
          );
          canvas.restore();
        }
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(0, -T * 1.7),
            width: T * 0.54,
            height: T * 0.66,
          ),
          Paint()..color = c(const Color(0xFF15253A)),
        );
      case World.canada:
        for (final s in [-1.0, 1.0]) {
          final spike = Path()
            ..moveTo(s * T * 0.3, -T * 1.48)
            ..lineTo(s * T * 0.88, -T * (1.9 + pulse))
            ..lineTo(s * T * 0.6, -T * 1.16)
            ..close();
          canvas.drawPath(spike, Paint()..color = c(accent));
        }
        final crown = Path()
          ..moveTo(-T * 0.28, -T * 1.58)
          ..lineTo(-T * 0.42, -T * 2.22)
          ..lineTo(-T * 0.1, -T * 1.84)
          ..lineTo(0, -T * 2.16)
          ..lineTo(T * 0.1, -T * 1.84)
          ..lineTo(T * 0.42, -T * 2.22)
          ..lineTo(T * 0.28, -T * 1.58)
          ..close();
        canvas.drawPath(crown, Paint()..color = c(const Color(0xFF282B3A)));
      case World.alef:
        for (var i = 0; i < 6; i++) {
          final a = (motion ? age * 0.9 : 0.0) + i * math.pi / 3;
          final p = Offset(
            math.cos(a) * T * 0.82,
            -T * 1.52 + math.sin(a) * T * 0.26,
          );
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: p, width: T * 0.19, height: T * 0.25),
              Radius.circular(T * 0.03),
            ),
            Paint()..color = c(const Color(0xFFD6AC54)),
          );
        }
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(0, -T * 1.68),
              width: T * 0.56,
              height: T * 0.68,
            ),
            Radius.circular(T * 0.18),
          ),
          Paint()..color = c(const Color(0xFFE0B85E)),
        );
    }

    final eyeColor = _mix(accent, Colors.white, math.max(windup, charge));
    for (final s in [-1.0, 1.0]) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(s * T * 0.11 + T * 0.04, -T * 1.66),
          width: T * 0.125,
          height: T * (0.065 + windup * 0.05),
        ),
        Paint()..color = c(eyeColor),
      );
    }
    // Concentric chest core + rage rings
    canvas.drawCircle(
      Offset(0, -T * 1.06),
      T * (0.22 + charge * 0.1 + pulse),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = T * 0.03
        ..color = c(accent.withValues(alpha: 0.7)),
    );
    canvas.drawCircle(
      Offset(0, -T * 1.06),
      T * (0.15 + charge * 0.12 + pulse),
      Paint()..color = c(eyeColor),
    );
  }
}
