// Amani in 3D: the model, how she acts each feeling, and her face.
//
// The model is a Rocketbox avatar (MIT licence) with a full hand skeleton and
// the 52 ARKit face shapes. Each frame turns her bones toward poses written in
// body terms (out from her side, up, forward), so the acting does not depend
// on how the model's bones happen to be oriented, and sets her face shapes.
import 'dart:math' as math;

import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

enum Feeling { hello, happy, calm, okay, tired, sad, anxious, angry, unwell }

extension FeelingLabel on Feeling {
  String get label => switch (this) {
    Feeling.hello => 'Hello',
    Feeling.happy => 'Happy',
    Feeling.calm => 'Calm',
    Feeling.okay => 'Okay',
    Feeling.tired => 'Tired',
    Feeling.sad => 'Sad',
    Feeling.anxious => 'Anxious',
    Feeling.angry => 'Angry',
    Feeling.unwell => 'Unwell',
  };
}

/// Arms at rest: down by her sides, elbows soft.
final Vector3 _restUpper = Vector3(0.1, -1, 0.02);
final Vector3 _restFore = Vector3(0.04, -1, 0.14);

/// A pose in body terms. Arm directions are (out from her side, up, forward);
/// an arm's weight blends from resting down to that direction.
class Pose {
  double bounce = 0, sway = 0, squat = 0;
  double bow = 0, lean = 0, twist = 0;
  double nod = 0, tilt = 0, turn = 0;
  double shrug = 0;
  final Vector3 upperL = _restUpper.clone(), foreL = _restFore.clone();
  final Vector3 upperR = _restUpper.clone(), foreR = _restFore.clone();
  double armL = 0, armR = 0;

  /// Finger curl: 0 straight, about 0.3 relaxed, 1 a fist.
  double curlL = 0.3, curlR = 0.3;

  /// Where her eyes look: + to her left / down.
  double gazeSide = 0, gazeDown = 0;

  /// Face shape weights by ARKit name (e.g. MouthSmileLeft).
  final Map<String, double> face = {};

  void arms(Vector3 upper, Vector3 fore, double w) {
    left(upper, fore, w);
    right(upper, fore, w);
  }

  void left(Vector3 upper, Vector3 fore, double w) {
    upperL.setFrom(upper);
    foreL.setFrom(fore);
    armL = w;
  }

  void right(Vector3 upper, Vector3 fore, double w) {
    upperR.setFrom(upper);
    foreR.setFrom(fore);
    armR = w;
  }

  void fists(double c) {
    curlL = c;
    curlR = c;
  }

  /// Sets both sides of a face shape (e.g. 'MouthSmile' sets Left and Right).
  void both(String name, double w) {
    face['${name}Left'] = w;
    face['${name}Right'] = w;
  }

  void one(String name, double w) => face[name] = w;

  /// Moves this pose a fraction [k] of the way to [o].
  void approach(Pose o, double k) {
    double m(double a, double b) => a + (b - a) * k;
    bounce = m(bounce, o.bounce);
    sway = m(sway, o.sway);
    squat = m(squat, o.squat);
    bow = m(bow, o.bow);
    lean = m(lean, o.lean);
    twist = m(twist, o.twist);
    nod = m(nod, o.nod);
    tilt = m(tilt, o.tilt);
    turn = m(turn, o.turn);
    shrug = m(shrug, o.shrug);
    curlL = m(curlL, o.curlL);
    curlR = m(curlR, o.curlR);
    gazeSide = m(gazeSide, o.gazeSide);
    gazeDown = m(gazeDown, o.gazeDown);
    _towards(upperL, o.upperL, armL, k);
    _towards(foreL, o.foreL, armL, k);
    _towards(upperR, o.upperR, armR, k);
    _towards(foreR, o.foreR, armR, k);
    armL = m(armL, o.armL);
    armR = m(armR, o.armR);
    for (final key in {...face.keys, ...o.face.keys}) {
      face[key] = m(face[key] ?? 0, o.face[key] ?? 0);
    }
  }

  // An arm coming in takes the new direction at once; its weight fades.
  static void _towards(Vector3 a, Vector3 b, double w, double k) {
    if (w < 0.02) {
      a.setFrom(b);
    } else {
      a.setValues(
        a.x + (b.x - a.x) * k,
        a.y + (b.y - a.y) * k,
        a.z + (b.z - a.z) * k,
      );
    }
  }
}

double _ss(double x) {
  final t = x.clamp(0.0, 1.0);
  return t * t * (3 - 2 * t);
}

/// 1 between [a] and [b], easing in and out over [ease] seconds.
double _window(double t, double a, double b, [double ease = 0.45]) =>
    _ss((t - a) / ease) * (1 - _ss((t - (b - ease)) / ease));

/// A quick rise and slower fall, peaking at [at].
double _pulse(double t, double at, [double up = 0.12, double down = 0.45]) {
  if (t < at - up || t > at + down) return 0;
  return t < at ? _ss((t - at + up) / up) : 1 - _ss((t - at) / down);
}

double _sin(double t, double period, [double phase = 0]) =>
    math.sin(2 * math.pi * (t / period + phase));

Vector3 _v(double out, double up, double fwd) => Vector3(out, up, fwd);

// Hand to the face: elbow down in front, forearm up.
final _faceUpper = _v(-0.04, -0.89, 0.47);

/// What she does at [t] seconds into [feeling]. Every feeling runs a 24-second
/// cycle of three 8-second turns: about 3 seconds of acting, then a hold.
/// Lengths (bounce, sway) are in fifths of her height.
Pose act(Feeling feeling, double t) {
  final p = Pose();
  final turn = (t % 24) ~/ 8;
  final s = t % 8;
  final acting = _window(s, 0.2, 3.6);
  // Everyone breathes.
  final breath = _sin(t, 4.2);
  p.shrug = 0.02 * breath;
  p.sway = 0.012 * _sin(t, 7.3);

  switch (feeling) {
    case Feeling.hello:
      final w = _window(s, 0.2, 3.8);
      final wave = 0.32 * _sin(s, 0.55);
      p.right(_v(0.8, 0.3, 0.15), _v(0.05 + wave, 1, 0.12), w);
      p.curlR = 0.3 - 0.25 * w;
      if (turn == 1) {
        p.left(_v(0.8, 0.3, 0.15), _v(0.05 - wave, 1, 0.12), w);
        p.curlL = 0.3 - 0.25 * w;
      }
      if (turn == 2) p.bounce = 0.05 * _sin(s, 0.55).abs() * w;
      p.tilt = 0.1 + 0.05 * _sin(t, 5);
      p.lean = -0.03 * w;
      p.nod = -0.05;
      p.both('MouthSmile', 0.75);
      p.both('CheekSquint', 0.35);
      p.both('BrowOuterUp', 0.3 * w);
      p.one('BrowInnerUp', 0.2 * w);
      p.one('JawOpen', 0.12 * w + 0.1 * _pulse(s, 0.9, 0.1, 0.3));

    case Feeling.happy:
      if (turn == 0) {
        // Three little hops, crouching before each.
        final hop = (s / 1.05).floor() < 3 ? (s % 1.05) / 1.05 : -1.0;
        if (hop >= 0) {
          p.squat = 0.35 * _pulse(hop, 0.2, 0.2, 0.15) + 0.25 * _pulse(hop, 0.85, 0.12, 0.2);
          p.bounce = 0.25 * math.sin(math.pi * ((hop - 0.33) / 0.5).clamp(0.0, 1.0));
          p.arms(_v(0.55, 0.6, 0.15), _v(0.4, 0.9, 0.05), _window(hop, 0.25, 0.85, 0.12));
        }
      } else if (turn == 1) {
        // Clapping in front of her chest.
        final clap = _window(s, 0.2, 3.4);
        final c = 0.5 + 0.5 * _sin(s, 0.42);
        p.arms(_v(0.2, -0.6, 0.75), _v(-0.75 + 0.55 * c, 0.3, 0.6), clap);
        p.fists(0.3 - 0.25 * clap);
        p.bounce = 0.02 * _sin(s, 0.42).abs() * clap;
      } else {
        p.arms(_v(0.6, 0.8, 0.1), _v(0.45, 0.9, 0), acting);
        p.fists(0.3 - 0.25 * acting);
        p.bounce = 0.12 * _sin(s, 0.8).abs() * acting;
        p.nod = -0.18 * acting;
      }
      final hold = 1 - acting;
      p.sway += 0.04 * _sin(t, 2.4) * hold;
      p.tilt += 0.1 * _sin(t, 2.4) * hold;
      p.nod += -0.06;
      p.both('MouthSmile', 1);
      p.both('CheekSquint', 0.6);
      p.both('EyeSquint', 0.3);
      p.one('JawOpen', 0.25 + 0.15 * acting);
      p.one('BrowInnerUp', 0.25);
      p.both('BrowOuterUp', 0.35);

    case Feeling.calm:
      final big = 0.5 + 0.5 * _sin(t, 5, -0.25);
      p.bow = -0.04 * big;
      p.nod = -0.08 * big;
      p.both('MouthSmile', 0.35);
      p.both('EyeBlink', 0.3);
      if (turn == 0) {
        // One big breath: arms rise out to the sides, then settle.
        final rise = _ss(s / 3) * (1 - _ss((s - 3.2) / 3));
        p.arms(
          _v(0.45 + 0.6 * rise, -0.85 + 0.95 * rise, 0.12),
          _v(0.55 + 0.4 * rise, -0.75 + 0.9 * rise, 0.2),
          _window(s, 0.1, 6.6, 0.8),
        );
        p.fists(0.3 - 0.2 * rise);
        p.nod -= 0.12 * rise;
        p.both('EyeBlink', 0.3 + 0.6 * rise);
        p.one('MouthFunnel', 0.25 * _pulse(s, 4.2, 0.6, 1.2));
      } else if (turn == 1) {
        p.arms(_v(0.17, -0.97, 0.11), _v(-0.6, -0.67, 0.45), _window(s, 0.2, 7.6, 0.8));
        p.fists(0.15);
        p.sway += 0.03 * _sin(t, 6);
        p.both('EyeBlink', 0.85);
      } else {
        p.lean = 0.06 * _sin(t, 6);
        p.tilt = 0.12 * _sin(t, 6, 0.1);
      }

    case Feeling.okay:
      p.both('MouthSmile', 0.25);
      if (turn == 0) {
        final sh = _pulse(s, 0.7, 0.2, 0.6) + _pulse(s, 2.1, 0.2, 0.6);
        p.shrug = 0.28 * sh;
        p.arms(_v(0.22, -0.95, 0.15), _v(0.55, -0.15, 0.8), _window(s, 0.3, 3.2));
        p.fists(0.1);
        p.tilt = 0.14 * sh;
        p.one('MouthShrugLower', 0.6 * sh);
        p.one('MouthShrugUpper', 0.3 * sh);
        p.both('BrowOuterUp', 0.5 * sh);
      } else if (turn == 1) {
        final look = 0.45 * math.sin(math.pi * _ss(s / 3.6)) * (s < 3.6 ? 1 : 0) -
            0.35 * math.sin(math.pi * _ss((s - 3.6) / 2.4)) * (s > 3.6 && s < 6 ? 1 : 0);
        p.turn = look;
        p.gazeSide = look * 1.4;
        p.sway += 0.05 * _sin(t, 4);
      } else {
        p.right(_v(0.15, -0.7, 0.65), _v(0.0, 0.6, 0.8), acting);
        p.curlR = 0.3 + 0.6 * acting;
        p.nod = 0.12 * (_pulse(s, 0.9, 0.15, 0.3) + _pulse(s, 1.6, 0.15, 0.3));
        p.both('MouthSmile', 0.25 + 0.35 * acting);
      }
      p.tilt += 0.05;

    case Feeling.tired:
      p.bow = 0.16;
      p.nod = 0.3;
      p.shrug = -0.12;
      p.sway += 0.03 * _sin(t, 5);
      p.arms(_v(0.05, -1, 0.25), _v(0.0, -1, 0.3), 0.5);
      p.both('EyeBlink', 0.5);
      p.one('BrowInnerUp', 0.35);
      p.one('JawOpen', 0.05);
      p.gazeDown = 0.3;
      if (turn == 0) {
        // A long stretch and yawn.
        final up = _window(s, 0.4, 4.2, 1.0);
        p.arms(_v(0.3, 1, -0.1), _v(-0.15, 1, 0), up);
        p.fists(0.3 + 0.4 * up);
        p.nod = 0.3 - 0.65 * up;
        p.bow = 0.16 - 0.26 * up;
        p.one('JawOpen', 0.05 + 0.8 * up);
        p.one('MouthFunnel', 0.3 * up);
        p.both('EyeBlink', 0.5 + 0.5 * up);
        p.both('BrowOuterUp', 0.4 * up);
      } else if (turn == 1) {
        // Dozing off, then a jolt awake.
        final drop = _ss((s - 0.4) / 2.4) * (s < 3 ? 1 : 0);
        final jolt = _pulse(s, 3.0, 0.08, 1.2);
        p.nod = 0.3 + 0.45 * drop - 0.25 * jolt;
        p.bow = 0.16 + 0.08 * drop;
        p.both('EyeBlink', 0.5 + 0.5 * drop - 0.5 * jolt);
        p.both('EyeWide', 0.6 * jolt);
        p.one('BrowInnerUp', 0.35 + 0.4 * jolt);
      } else {
        final rub = _window(s, 0.3, 3.4);
        final r = 0.12 * _sin(s, 0.4);
        p.left(_faceUpper, _v(-0.3 + r, 0.95, 0.2), rub);
        p.right(_faceUpper, _v(-0.3 - r, 0.95, 0.2), rub);
        p.fists(0.3 + 0.3 * rub);
        p.nod = 0.3 + 0.1 * rub;
        p.both('EyeBlink', 0.5 + 0.5 * rub);
      }

    case Feeling.sad:
      p.bow = 0.2;
      p.nod = 0.45;
      p.shrug = -0.16;
      p.lean = 0.05 * _sin(t, 4);
      p.tilt = 0.06 * _sin(t, 4);
      p.arms(_v(-0.05, -1, 0.1), _v(-0.1, -1, 0.15), 0.4);
      p.both('MouthFrown', 0.75);
      p.one('BrowInnerUp', 0.9);
      p.one('MouthShrugLower', 0.35);
      p.both('MouthPress', 0.2);
      p.both('EyeSquint', 0.2);
      p.gazeDown = 0.5;
      if (turn == 0) {
        final wipe = _window(s, 0.3, 3.6);
        p.right(_faceUpper, _v(-0.3 + 0.1 * _sin(s, 0.6), 0.95, 0.2), wipe);
        p.curlR = 0.3 + 0.3 * wipe;
        p.tilt += -0.15 * wipe;
        p.both('EyeBlink', 0.4 * wipe);
      } else if (turn == 1) {
        p.arms(_v(0.1, -0.75, 0.65), _v(-0.95, 0.1, 0.25), _window(s, 0.3, 7.6, 0.8));
        p.fists(0.5);
        p.lean = 0.08 * _sin(t, 3);
      } else {
        final sigh = _pulse(s, 0.9, 0.6, 1.6);
        p.shrug = -0.16 + 0.3 * sigh;
        p.bow = 0.2 - 0.12 * sigh + 0.1 * _ss((s - 1.6) / 1.5);
        p.nod = 0.45 - 0.25 * sigh;
        p.one('JawOpen', 0.15 * sigh);
        p.one('MouthFunnel', 0.3 * sigh);
      }

    case Feeling.anxious:
      p.sway = 0.01 * _sin(t, 0.07) + 0.005 * _sin(t, 0.11);
      p.shrug = 0.16;
      p.bow = 0.05;
      p.arms(_v(0.05, -0.85, 0.5), _v(-0.85, 0.15, 0.5), 0.8);
      p.fists(0.55);
      p.one('BrowInnerUp', 0.8);
      p.both('EyeWide', 0.45);
      p.both('MouthStretch', 0.3);
      p.both('MouthPress', 0.35);
      p.one('MouthRollLower', 0.2);
      if (turn == 0) {
        // Quick glances one way and the other.
        final g = s < 3.6 ? (((s / 0.6).floor()).isEven ? 1.0 : -1.0) : 0.0;
        p.turn = 0.3 * g;
        p.gazeSide = 0.9 * g;
      } else if (turn == 1) {
        final f = 0.14 * _sin(s, 0.35);
        p.left(_v(0.05, -0.85, 0.5), _v(-0.85 + f, 0.15, 0.5), 0.8);
        p.right(_v(0.05, -0.85, 0.5), _v(-0.85 - f, 0.15, 0.5), 0.8);
        p.sway += 0.05 * _sin(t, 1.6);
        p.gazeDown = 0.4;
      } else {
        final breathe = _window(s, 0.3, 5.5, 0.8);
        p.right(_v(0.15, -0.6, 0.75), _v(-0.85, 0.45, 0.3), breathe);
        p.curlR = 0.2;
        p.bow = 0.05 - 0.08 * (0.5 + 0.5 * _sin(s, 2.6, -0.25)) * breathe;
        p.nod = -0.08 * breathe;
        p.both('EyeBlink', 0.6 * breathe);
        p.one('MouthFunnel', 0.3 * breathe * (0.5 + 0.5 * _sin(s, 2.6, 0.25)));
      }

    case Feeling.angry:
      p.bow = 0.08;
      p.shrug = 0.12;
      p.nod = 0.1;
      p.fists(1);
      p.both('BrowDown', 1);
      p.both('NoseSneer', 0.45);
      p.both('MouthPress', 0.6);
      p.both('EyeSquint', 0.45);
      p.both('MouthFrown', 0.35);
      p.one('JawForward', 0.2);
      if (turn == 0) {
        // Fists up and shaking.
        final shake = 0.15 * _sin(s, 0.18);
        p.arms(_v(0.25, -0.85, 0.35), _v(0.1 + shake, 0.35, 0.95), acting);
        p.squat = 0.1 * acting;
        p.both('MouthUpperUp', 0.5 * acting);
        p.one('JawOpen', 0.2 * acting);
      } else if (turn == 1) {
        p.arms(_v(0.1, -0.65, 0.75), _v(-1, 0.2, 0.2), _window(s, 0.2, 7.6, 0.6));
        p.fists(0.6);
        p.turn = 0.25 * _sin(s, 0.5) * _window(s, 0.6, 2.4, 0.3);
      } else {
        p.arms(_v(0.75, -0.55, -0.25), _v(-0.75, -0.55, 0.15), _window(s, 0.2, 7.6, 0.6));
        p.turn = 0.35 * _window(s, 0.4, 4, 0.6);
        p.gazeSide = -0.6 * _window(s, 0.4, 4, 0.6);
        p.tilt = -0.08;
      }

    case Feeling.unwell:
      p.sway = 0.008 * _sin(t, 0.08);
      p.bow = 0.2;
      p.nod = 0.25;
      p.shrug = 0.15;
      p.arms(_v(0.15, -0.75, 0.6), _v(-0.95, 0.15, 0.2), 0.8);
      p.fists(0.5);
      p.one('BrowInnerUp', 0.6);
      p.both('EyeBlink', 0.35);
      p.both('MouthFrown', 0.35);
      if (turn == 0) {
        final c = _pulse(s, 0.5) + _pulse(s, 1.2) + _pulse(s, 1.9);
        p.bow += 0.22 * c;
        p.nod += 0.2 * c;
        p.right(_faceUpper, _v(-0.39, 0.88, 0.25), _window(s, 0.0, 3.0));
        p.curlR = 0.7;
        p.one('JawOpen', 0.45 * c);
        p.both('EyeBlink', 0.35 + 0.6 * c);
      } else if (turn == 1) {
        final inhale = _ss(s / 1.0) * (s < 1.25 ? 1 : 0);
        final choo = _pulse(s, 1.3, 0.06, 0.9);
        p.bow += -0.15 * inhale + 0.4 * choo;
        p.nod += -0.3 * inhale + 0.35 * choo;
        p.arms(_faceUpper, _v(-0.3, 0.9, 0.3), _window(s, 0.0, 2.4));
        p.fists(0.4);
        p.one('JawOpen', 0.35 * inhale + 0.4 * choo);
        p.both('EyeSquint', 0.6 * inhale);
        p.both('EyeBlink', 0.35 + 0.65 * choo);
        p.both('NoseSneer', 0.7 * inhale + 0.5 * choo);
      } else {
        p.sway = 0.018 * _sin(t, 0.07);
        p.arms(_v(0.1, -0.75, 0.6), _v(-1.0, 0.2, 0.15), 0.95);
        p.shrug = 0.25;
        p.both('MouthStretch', 0.35);
        p.one('JawOpen', 0.04 + 0.03 * _sin(t, 0.09));
      }
  }
  return p;
}

/// The model's bone names.
const _b = (
  pelvis: 'Bip01 Pelvis',
  spine: ['Bip01 Spine', 'Bip01 Spine1', 'Bip01 Spine2'],
  neck: 'Bip01 Neck',
  head: 'Bip01 Head',
);

/// Amani in a scene: her bones, face and the acting layer.
class AmaniRig {
  AmaniRig._(this.holder, this.model);

  final Node holder;
  final Node model;
  final Map<String, Node> _bones = {};
  final Map<Node, Matrix4> _rest = {};
  final Map<String, int> _shape = {};
  Node? _faceNode;
  final List<String> missing = [];

  /// Her body axes in the world: up, her left, and the way she faces.
  late final Vector3 up, left, forward;

  /// Her feet, her height, and the middle of her body (for the camera).
  late final Vector3 feet;
  late final double height;
  Vector3 get centre => feet + up * (height * 0.5);
  /// Where her face is now (it moves as she nods and bends).
  Vector3 get face {
    final h = bone(_b.head);
    if (h == null) return feet + up * (height * 0.9);
    return h.globalTransform.getTranslation() + up * (height * 0.045) + forward * (height * 0.03);
  }

  /// Whether she blinks on her own (off for still pictures).
  bool blinking = true;

  /// Face shapes in this model are gentle; this strengthens them.
  static const _strength = 1.45;

  late final double _thigh, _calf;
  final Pose _now = Pose();
  double _t = 0;

  static Future<AmaniRig> load(Scene scene) async {
    Node model;
    try {
      model = await loadScene('assets/amani.glb');
    } catch (_) {
      model = await Node.fromGlbAsset('assets/amani.glb');
    }
    final holder = Node(name: 'amani')..add(model);
    scene.add(holder);
    final rig = AmaniRig._(holder, model);
    rig._setUp();
    return rig;
  }

  static String _key(String name) =>
      name.toLowerCase().replaceAll(RegExp('[^a-z0-9]'), '');

  void _walk(Node n, void Function(Node) f) {
    f(n);
    for (final c in n.children) {
      _walk(c, f);
    }
  }

  Node? bone(String name) => _bones[_key(name)];

  String _side(String s, String part) => 'Bip01 $s $part';

  void _setUp() {
    Node? skinned;
    _walk(model, (n) {
      _bones.putIfAbsent(_key(n.name), () => n);
      if (skinned == null && n.skin != null) skinned = n;
      if (_faceNode == null && n.morphTargetCount > 0) _faceNode = n;
      for (final prim in n.mesh?.primitives ?? const <MeshPrimitive>[]) {
        final m = prim.material;
        if (m is PhysicallyBasedMaterial) {
          m.metallicFactor = 0;
          // Hair cards: matte, so they read as hair rather than plastic.
          if (m.name.contains('opacity')) m.roughnessFactor = 1;
        }
      }
    });
    final names = _faceNode?.morphTargetNames ?? const <String>[];
    for (var i = 0; i < names.length; i++) {
      _shape[names[i]] = i;
    }
    if (_shape.isEmpty) missing.add('face shapes');

    final moved = <String>[
      _b.pelvis, ..._b.spine, _b.neck, _b.head,
      for (final s in ['L', 'R']) ...[
        _side(s, 'Clavicle'), _side(s, 'UpperArm'), _side(s, 'Forearm'), _side(s, 'Hand'),
        _side(s, 'Thigh'), _side(s, 'Calf'), _side(s, 'Foot'),
        for (final f in _fingers) ...f.map((x) => _side(s, x)),
      ],
    ];
    for (final name in moved) {
      final b = bone(name);
      if (b == null) {
        missing.add(name);
      } else {
        _rest[b] = b.localTransform.clone();
      }
    }

    // The engine reads her skeleton for the skin while it updates the mesh
    // node. Acting there lands in the same frame.
    (skinned ?? model).addComponent(_Actor(this));

    Vector3 at(String name) =>
        bone(name)?.globalTransform.getTranslation() ?? Vector3.zero();
    final pelvis = at(_b.pelvis), head = at(_b.head);
    up = (head - pelvis)..normalize();
    final across = at(_side('L', 'UpperArm')) - at(_side('R', 'UpperArm'));
    left = (across - up * across.dot(up))..normalize();
    var toes = at(_side('L', 'Toe0')) - at(_side('L', 'Foot'));
    toes = toes - up * toes.dot(up) - left * toes.dot(left);
    forward = toes..normalize();
    final footL = at(_side('L', 'Foot')), footR = at(_side('R', 'Foot'));
    feet = (footL + footR) * 0.5;
    feet.sub(up * ((feet - (footL.dot(up) < footR.dot(up) ? footL : footR)).dot(up) + 0.075));
    height = (head - feet).dot(up) + 0.2;
    _thigh = (at(_side('L', 'Calf')) - at(_side('L', 'Thigh'))).length;
    _calf = (footL - at(_side('L', 'Calf'))).length;
  }

  /// Finger chains, base to tip: thumb, index, middle, ring, little.
  static const _fingers = [
    ['Finger0', 'Finger01', 'Finger02'],
    ['Finger1', 'Finger11', 'Finger12'],
    ['Finger2', 'Finger21', 'Finger22'],
    ['Finger3', 'Finger31', 'Finger32'],
    ['Finger4', 'Finger41', 'Finger42'],
  ];

  /// One frame: put the bones back, then act (in [_Actor], during the
  /// update, so the skin sees it).
  void tick(Scene scene, Feeling feeling, double t, double dt) {
    _t = t;
    for (final e in _rest.entries) {
      e.key.localTransform = e.value.clone();
    }
    _now.approach(act(feeling, t), 1 - math.exp(-dt * 7));
    scene.update(dt);
  }

  void _apply(Pose p) {
    final unit = height / 5;
    // Bending the knees lowers her by what the legs lose in height.
    final drop = (_thigh + _calf) * (1 - math.cos(p.squat));
    holder.position =
        up * (p.bounce * unit - drop) + left * (p.sway * unit);

    final bow = up.cross(forward), side = up.cross(left), spin = forward.cross(left);

    for (final s in ['L', 'R']) {
      final thigh = bone(_side(s, 'Thigh')), calf = bone(_side(s, 'Calf'));
      final foot = bone(_side(s, 'Foot'));
      if (p.squat.abs() > 1e-4 && thigh != null && calf != null && foot != null) {
        _rotate(thigh, bow, p.squat);
        _rotate(calf, bow, -2 * p.squat);
        _rotate(foot, bow, p.squat);
      }
    }

    for (final name in _b.spine) {
      final b = bone(name);
      if (b == null) continue;
      _rotate(b, bow, p.bow / 3);
      _rotate(b, side, p.lean / 3);
      _rotate(b, spin, p.twist / 3);
    }

    final cl = bone(_side('L', 'Clavicle')), cr = bone(_side('R', 'Clavicle'));
    if (cl != null) _rotate(cl, left.cross(up), p.shrug);
    if (cr != null) _rotate(cr, (-left).cross(up), p.shrug);

    _arm('L', left, p.upperL, p.foreL, p.armL, p.curlL);
    _arm('R', -left, p.upperR, p.foreR, p.armR, p.curlR);

    final neck = bone(_b.neck), head = bone(_b.head);
    for (final (b, share) in [(neck, 0.4), (head, 0.6)]) {
      if (b == null) continue;
      _rotate(b, bow, p.nod * share);
      _rotate(b, side, p.tilt * share);
      _rotate(b, spin, p.turn * share);
    }

    _face(p);
  }

  void _face(Pose p) {
    final node = _faceNode;
    if (node == null) return;
    final w = List<double>.filled(node.morphTargetCount, 0);
    void put(String name, double v) {
      final i = _shape[name];
      if (i != null) w[i] = (w[i] + v).clamp(0.0, 1.6);
    }

    p.face.forEach((k, v) => put(k, v * _strength));
    // A blink every few seconds, never quite regular.
    final cycle = 3.6 + 1.4 * math.sin(_t * 0.37);
    final phase = (_t % cycle) / 0.16;
    final blink = blinking && phase < 1 ? math.sin(math.pi * phase) : 0.0;
    put('EyeBlinkLeft', blink);
    put('EyeBlinkRight', blink);
    // Gaze: + to her left, + down.
    final g = p.gazeSide, d = p.gazeDown;
    if (g > 0) {
      put('EyeLookOutLeft', g);
      put('EyeLookInRight', g);
    } else {
      put('EyeLookInLeft', -g);
      put('EyeLookOutRight', -g);
    }
    if (d > 0) {
      put('EyeLookDownLeft', d);
      put('EyeLookDownRight', d);
    } else {
      put('EyeLookUpLeft', -d);
      put('EyeLookUpRight', -d);
    }
    node.setMorphWeights(w);
  }

  void _arm(String s, Vector3 out, Vector3 upper, Vector3 fore, double w, double curl) {
    final ua = bone(_side(s, 'UpperArm')), fa = bone(_side(s, 'Forearm'));
    final hand = bone(_side(s, 'Hand'));
    final middle = bone(_side(s, 'Finger2'));
    if (ua == null || fa == null || hand == null || middle == null) return;
    Vector3 world(Vector3 d) => out * d.x + up * d.y + forward * d.z;
    _aim(ua, fa, world(_restUpper), 1);
    _aim(fa, hand, world(_restFore), 1);
    if (w > 0.01) {
      _aim(ua, fa, world(upper), w);
      _aim(fa, hand, world(fore), w);
    }
    _curl(s, hand, curl);
  }

  /// Curls the fingers toward the palm by [c] (1 is a fist).
  void _curl(String s, Node hand, double c) {
    Vector3 at(String name) =>
        bone(_side(s, name))?.globalTransform.getTranslation() ?? Vector3.zero();
    final h = hand.globalTransform.getTranslation();
    final along = at('Finger2') - h;
    final across = at('Finger1') - at('Finger4');
    if (along.length2 < 1e-12 || across.length2 < 1e-12) return;
    var palm = along.cross(across)..normalize();
    // The thumb sits on the palm side.
    if ((at('Finger01') - h).dot(palm) < 0) palm = -palm;
    for (var f = 0; f < _fingers.length; f++) {
      final chain = _fingers[f];
      final amount = f == 0 ? c * 0.5 : c * 1.25;
      for (var k = 0; k < chain.length; k++) {
        final b = bone(_side(s, chain[k]));
        final next = k + 1 < chain.length ? bone(_side(s, chain[k + 1])) : null;
        if (b == null) continue;
        final p0 = b.globalTransform.getTranslation();
        final dir = next != null
            ? next.globalTransform.getTranslation() - p0
            : p0 - (bone(_side(s, chain[k - 1]))?.globalTransform.getTranslation() ?? h);
        final axis = dir.cross(palm);
        if (axis.length2 < 1e-12) continue;
        _turnAbout(b, p0, axis..normalize(), amount * (k == 0 ? 0.8 : 1.0));
      }
    }
  }

  /// Turns [b] so the line from it to [child] points along [dir], by [w].
  void _aim(Node b, Node child, Vector3 dir, double w) {
    final p = b.globalTransform.getTranslation();
    final d = child.globalTransform.getTranslation() - p;
    if (d.length2 < 1e-12 || dir.length2 < 1e-12) return;
    d.normalize();
    final t = dir.normalized();
    final axis = d.cross(t);
    final sin = axis.length;
    if (sin < 1e-6) return;
    axis.scale(1 / sin);
    final angle = math.atan2(sin, d.dot(t).clamp(-1.0, 1.0));
    _turnAbout(b, p, axis, angle * w);
  }

  void _rotate(Node b, Vector3 axis, double angle) {
    if (angle.abs() < 1e-5) return;
    _turnAbout(b, b.globalTransform.getTranslation(), axis.normalized(), angle);
  }

  void _turnAbout(Node b, Vector3 pivot, Vector3 axis, double angle) {
    final r = Matrix4.translation(pivot)
      ..multiply(
        Matrix4.compose(
          Vector3.zero(),
          Quaternion.axisAngle(axis, angle),
          Vector3.all(1),
        ),
      )
      ..multiply(Matrix4.translation(-pivot))
      ..multiply(b.globalTransform.clone());
    b.globalTransform = r;
  }
}

/// Puts Amani's acting on her bones from inside the engine's update.
class _Actor extends Component {
  _Actor(this.rig);

  final AmaniRig rig;

  @override
  void tick(double deltaSeconds) => rig._apply(rig._now);
}
