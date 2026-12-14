// Amani in 3D: a toy-like character built from rounded parts in code, her
// face drawn live (amani_face.dart), and how she acts each feeling.
//
// Each frame puts her joints back to rest, then turns them toward poses
// written in body terms (out from her side, up, forward). She faces -Z with
// +Y up; her left is +X.
import 'dart:math' as math;

import 'package:flutter/painting.dart' show Color;
import 'package:flutter_scene/scene.dart';
import 'package:vector_math/vector_math.dart';

import 'amani_face.dart';
import 'amani_look.dart';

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
final Vector3 _restUpper = Vector3(0.12, -1, 0.02);
final Vector3 _restFore = Vector3(0.05, -1, 0.12);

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

  /// Her face settings (see [FaceState]).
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

  /// Sets a face setting.
  void f(String key, double v) => face[key] = v;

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
  p.shrug = 0.025 * _sin(t, 4.2);
  p.sway = 0.012 * _sin(t, 7.3);

  switch (feeling) {
    case Feeling.hello:
      final w = _window(s, 0.2, 3.8);
      final wave = 0.32 * _sin(s, 0.55);
      p.right(_v(0.8, 0.3, 0.15), _v(0.05 + wave, 1, 0.12), w);
      p.curlR = 0.3 - 0.27 * w;
      if (turn == 1) {
        p.left(_v(0.8, 0.3, 0.15), _v(0.05 - wave, 1, 0.12), w);
        p.curlL = 0.3 - 0.27 * w;
      }
      if (turn == 2) p.bounce = 0.05 * _sin(s, 0.55).abs() * w;
      p.tilt = 0.1 + 0.05 * _sin(t, 5);
      p.lean = -0.03 * w;
      p.nod = -0.05;
      p.f('smile', 0.8);
      p.f('open', 0.2 * w + 0.15 * _pulse(s, 0.9, 0.1, 0.3));
      p.f('browUp', 0.45 * w);
      p.f('blush', 0.2);

    case Feeling.happy:
      if (turn == 0) {
        // Three little hops, crouching before each.
        final hop = (s / 1.05).floor() < 3 ? (s % 1.05) / 1.05 : -1.0;
        if (hop >= 0) {
          p.squat = 0.4 * _pulse(hop, 0.2, 0.2, 0.15) + 0.3 * _pulse(hop, 0.85, 0.12, 0.2);
          p.bounce = 0.3 * math.sin(math.pi * ((hop - 0.33) / 0.5).clamp(0.0, 1.0));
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
      p.f('smile', 1);
      p.f('joy', acting);
      p.f('open', 0.35 + 0.35 * acting);
      p.f('browUp', 0.35);
      p.f('blush', 0.5);

    case Feeling.calm:
      final big = 0.5 + 0.5 * _sin(t, 5, -0.25);
      p.bow = -0.04 * big;
      p.nod = -0.08 * big;
      p.f('smile', 0.4);
      p.f('shut', 0.55);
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
        p.f('shut', 0.55 + 0.45 * rise);
        p.f('open', 0.12 * _pulse(s, 4.2, 0.6, 1.2));
      } else if (turn == 1) {
        p.arms(_v(0.17, -0.97, 0.11), _v(-0.6, -0.67, 0.45), _window(s, 0.2, 7.6, 0.8));
        p.fists(0.15);
        p.sway += 0.03 * _sin(t, 6);
        p.f('shut', 1);
      } else {
        p.lean = 0.06 * _sin(t, 6);
        p.tilt = 0.12 * _sin(t, 6, 0.1);
      }

    case Feeling.okay:
      p.f('smile', 0.3);
      if (turn == 0) {
        final sh = _pulse(s, 0.7, 0.2, 0.6) + _pulse(s, 2.1, 0.2, 0.6);
        p.shrug = 0.28 * sh;
        p.arms(_v(0.22, -0.95, 0.15), _v(0.55, -0.15, 0.8), _window(s, 0.3, 3.2));
        p.fists(0.1);
        p.tilt = 0.14 * sh;
        p.f('smile', 0.3 - 0.2 * sh);
        p.f('press', 0.4 * sh);
        p.f('browUp', 0.7 * sh);
      } else if (turn == 1) {
        final look = 0.45 * math.sin(math.pi * _ss(s / 3.6)) * (s < 3.6 ? 1 : 0) -
            0.35 * math.sin(math.pi * _ss((s - 3.6) / 2.4)) * (s > 3.6 && s < 6 ? 1 : 0);
        p.turn = look;
        p.f('gazeX', look * 1.6);
        p.sway += 0.05 * _sin(t, 4);
      } else {
        p.right(_v(0.15, -0.7, 0.65), _v(0.0, 0.6, 0.8), acting);
        p.curlR = 0.3 + 0.6 * acting;
        p.nod = 0.12 * (_pulse(s, 0.9, 0.15, 0.3) + _pulse(s, 1.6, 0.15, 0.3));
        p.f('smile', 0.3 + 0.4 * acting);
      }
      p.tilt += 0.05;

    case Feeling.tired:
      p.bow = 0.16;
      p.nod = 0.3;
      p.shrug = -0.12;
      p.sway += 0.03 * _sin(t, 5);
      p.arms(_v(0.05, -1, 0.25), _v(0.0, -1, 0.3), 0.5);
      p.f('shut', 0.5);
      p.f('bags', 0.9);
      p.f('smile', -0.2);
      p.f('worry', 0.2);
      p.f('gazeY', 0.4);
      if (turn == 0) {
        // A long stretch and yawn.
        final up = _window(s, 0.4, 4.2, 1.0);
        p.arms(_v(0.3, 1, -0.1), _v(-0.15, 1, 0), up);
        p.fists(0.3 + 0.4 * up);
        p.nod = 0.3 - 0.65 * up;
        p.bow = 0.16 - 0.26 * up;
        p.f('open', 0.95 * up);
        p.f('shut', 0.5 + 0.5 * up);
        p.f('smile', -0.2 + 0.1 * up);
      } else if (turn == 1) {
        // Dozing off, then a jolt awake.
        final drop = _ss((s - 0.4) / 2.4) * (s < 3 ? 1 : 0);
        final jolt = _pulse(s, 3.0, 0.08, 1.2);
        p.nod = 0.3 + 0.45 * drop - 0.25 * jolt;
        p.bow = 0.16 + 0.08 * drop;
        p.f('shut', (0.5 + 0.5 * drop - 0.6 * jolt).clamp(0.0, 1.0));
        p.f('wide', 0.8 * jolt);
        p.f('browUp', 0.8 * jolt);
      } else {
        final rub = _window(s, 0.3, 3.4);
        final r = 0.12 * _sin(s, 0.4);
        p.left(_faceUpper, _v(-0.3 + r, 0.95, 0.2), rub);
        p.right(_faceUpper, _v(-0.3 - r, 0.95, 0.2), rub);
        p.fists(0.3 + 0.3 * rub);
        p.nod = 0.3 + 0.1 * rub;
        p.f('shut', 0.5 + 0.5 * rub);
      }

    case Feeling.sad:
      p.bow = 0.2;
      p.nod = 0.4;
      p.shrug = -0.16;
      p.lean = 0.05 * _sin(t, 4);
      p.tilt = 0.06 * _sin(t, 4);
      p.arms(_v(-0.05, -1, 0.1), _v(-0.1, -1, 0.15), 0.4);
      p.f('smile', -0.85);
      p.f('worry', 0.95);
      p.f('gazeY', 0.6);
      p.f('shut', 0.2);
      if (turn == 0) {
        final wipe = _window(s, 0.3, 3.6);
        p.right(_faceUpper, _v(-0.3 + 0.1 * _sin(s, 0.6), 0.95, 0.2), wipe);
        p.curlR = 0.3 + 0.3 * wipe;
        p.tilt += -0.15 * wipe;
        p.f('shut', 0.2 + 0.6 * wipe);
        p.f('tear', 1 - wipe);
      } else if (turn == 1) {
        p.arms(_v(0.1, -0.75, 0.65), _v(-0.95, 0.1, 0.25), _window(s, 0.3, 7.6, 0.8));
        p.fists(0.5);
        p.lean = 0.08 * _sin(t, 3);
        p.f('tear', 0.8);
      } else {
        final sigh = _pulse(s, 0.9, 0.6, 1.6);
        p.shrug = -0.16 + 0.3 * sigh;
        p.bow = 0.2 - 0.12 * sigh + 0.1 * _ss((s - 1.6) / 1.5);
        p.nod = 0.4 - 0.25 * sigh;
        p.f('open', 0.3 * sigh);
        p.f('shut', 0.2 + 0.5 * sigh);
      }

    case Feeling.anxious:
      p.sway = 0.01 * _sin(t, 0.07) + 0.005 * _sin(t, 0.11);
      p.shrug = 0.16;
      p.bow = 0.05;
      p.arms(_v(0.05, -0.85, 0.5), _v(-0.85, 0.15, 0.5), 0.8);
      p.fists(0.55);
      p.f('worry', 0.9);
      p.f('wide', 0.55);
      p.f('press', 0.35);
      p.f('smile', -0.3);
      if (turn == 0) {
        // Quick glances one way and the other.
        final g = s < 3.6 ? (((s / 0.6).floor()).isEven ? 1.0 : -1.0) : 0.0;
        p.turn = 0.3 * g;
        p.f('gazeX', g);
      } else if (turn == 1) {
        final fid = 0.14 * _sin(s, 0.35);
        p.left(_v(0.05, -0.85, 0.5), _v(-0.85 + fid, 0.15, 0.5), 0.8);
        p.right(_v(0.05, -0.85, 0.5), _v(-0.85 - fid, 0.15, 0.5), 0.8);
        p.sway += 0.05 * _sin(t, 1.6);
        p.f('gazeY', 0.6);
      } else {
        final breathe = _window(s, 0.3, 5.5, 0.8);
        p.right(_v(0.15, -0.6, 0.75), _v(-0.85, 0.45, 0.3), breathe);
        p.curlR = 0.2;
        p.bow = 0.05 - 0.08 * (0.5 + 0.5 * _sin(s, 2.6, -0.25)) * breathe;
        p.nod = -0.08 * breathe;
        p.f('shut', 0.7 * breathe);
        p.f('open', 0.2 * breathe * (0.5 + 0.5 * _sin(s, 2.6, 0.25)));
      }

    case Feeling.angry:
      p.bow = 0.08;
      p.shrug = 0.12;
      p.nod = 0.1;
      p.fists(1);
      p.f('angry', 1);
      p.f('press', 0.7);
      p.f('smile', -0.45);
      if (turn == 0) {
        // Fists up and shaking.
        final shake = 0.15 * _sin(s, 0.18);
        p.arms(_v(0.25, -0.85, 0.35), _v(0.1 + shake, 0.35, 0.95), acting);
        p.squat = 0.1 * acting;
        p.f('open', 0.3 * acting);
        p.f('smile', -0.45 - 0.3 * acting);
      } else if (turn == 1) {
        p.arms(_v(0.1, -0.65, 0.75), _v(-1, 0.2, 0.2), _window(s, 0.2, 7.6, 0.6));
        p.fists(0.6);
        p.turn = 0.25 * _sin(s, 0.5) * _window(s, 0.6, 2.4, 0.3);
      } else {
        p.arms(_v(0.75, -0.55, -0.25), _v(-0.75, -0.55, 0.15), _window(s, 0.2, 7.6, 0.6));
        p.turn = 0.35 * _window(s, 0.4, 4, 0.6);
        p.f('gazeX', -0.8 * _window(s, 0.4, 4, 0.6));
        p.tilt = -0.08;
      }

    case Feeling.unwell:
      p.sway = 0.008 * _sin(t, 0.08);
      p.bow = 0.2;
      p.nod = 0.25;
      p.shrug = 0.15;
      p.arms(_v(0.15, -0.75, 0.6), _v(-0.95, 0.15, 0.2), 0.8);
      p.fists(0.5);
      p.f('worry', 0.5);
      p.f('shut', 0.35);
      p.f('smile', -0.35);
      p.f('blush', 0.45);
      p.f('bags', 0.5);
      if (turn == 0) {
        final c = _pulse(s, 0.5) + _pulse(s, 1.2) + _pulse(s, 1.9);
        p.bow += 0.22 * c;
        p.nod += 0.2 * c;
        p.right(_faceUpper, _v(-0.39, 0.88, 0.25), _window(s, 0.0, 3.0));
        p.curlR = 0.7;
        p.f('open', 0.5 * c);
        p.f('shut', (0.35 + 0.6 * c).clamp(0.0, 1.0));
      } else if (turn == 1) {
        final inhale = _ss(s / 1.0) * (s < 1.25 ? 1 : 0);
        final choo = _pulse(s, 1.3, 0.06, 0.9);
        p.bow += -0.15 * inhale + 0.4 * choo;
        p.nod += -0.3 * inhale + 0.35 * choo;
        p.arms(_faceUpper, _v(-0.3, 0.9, 0.3), _window(s, 0.0, 2.4));
        p.fists(0.4);
        p.f('open', 0.4 * inhale + 0.5 * choo);
        p.f('browUp', 0.7 * inhale);
        p.f('shut', (0.35 + 0.3 * inhale + 0.65 * choo).clamp(0.0, 1.0));
      } else {
        p.sway = 0.018 * _sin(t, 0.07);
        p.arms(_v(0.1, -0.75, 0.6), _v(-1.0, 0.2, 0.15), 0.95);
        p.shrug = 0.25;
        p.f('press', 0.4);
        p.f('smile', -0.5);
      }
  }
  return p;
}

/// The head's radius; the rest of her is sized around it.
const _r = 0.19;

/// Amani in a scene: her parts, look, face and the acting layer.
class AmaniRig {
  AmaniRig._(this.holder, this.look);

  final Node holder;
  Look look;
  final FaceState face = FaceState();
  final Map<String, PhysicallyBasedMaterial> _mat = {};
  late final PhysicallyBasedMaterial _faceMaterial;
  final Map<String, Node> _n = {};
  final Map<Node, Matrix4> _rest = {};
  final Map<Node, Quaternion> _thumbRest = {};

  /// Her body axes in the world: up, her left, and the way she faces.
  final Vector3 up = Vector3(0, 1, 0);
  final Vector3 left = Vector3(1, 0, 0);
  final Vector3 forward = Vector3(0, 0, -1);

  /// Her feet, her height, and the middle of her body (for the camera).
  final Vector3 feet = Vector3.zero();
  final double height = 1.68;
  Vector3 get centre => feet + up * (height * 0.5);

  /// Where her face is now (it moves as she nods and bends).
  Vector3 get faceCentre {
    final skull = _n['skull'];
    if (skull == null) return feet + up * (height * 0.88);
    return skull.globalTransform.getTranslation() + up * (-0.02);
  }

  /// The way her face points now (down when she bows her head).
  Vector3 get faceForward {
    final skull = _n['skull'];
    if (skull == null) return forward.clone();
    final m = skull.globalTransform;
    return (m.transform3(Vector3(0, 0, -1)) - m.getTranslation()).normalized();
  }

  /// Whether she blinks on her own (off for still pictures).
  bool blinking = true;

  final Pose _now = Pose();
  double _t = 0;

  /// Builds her in [scene]. Call after `Scene.initializeStaticResources()`.
  static AmaniRig create(Scene scene, Look look) {
    final holder = Node(name: 'amani');
    scene.add(holder);
    final rig = AmaniRig._(holder, look);
    PhysicallyBasedMaterial m(double rough) => PhysicallyBasedMaterial()
      ..metallicFactor = 0
      ..roughnessFactor = rough;
    rig._mat['skin'] = m(0.55);
    rig._mat['hair'] = m(0.9);
    rig._mat['top'] = m(0.8)..doubleSided = true;
    rig._mat['bottom'] = m(0.8)..doubleSided = true;
    rig._mat['shoes'] = m(0.45);
    rig._faceMaterial = PhysicallyBasedMaterial()
      ..metallicFactor = 0
      ..roughnessFactor = 0.5
      ..alphaMode = AlphaMode.blend
      ..doubleSided = true
      ..baseColorFactor = Vector4(1, 1, 1, 0);
    rig._build();
    rig._paint();
    return rig;
  }

  /// Gives her face the latest drawing of it.
  void setFaceTexture(TextureSource texture) {
    _faceMaterial.baseColorTexture = texture;
    _faceMaterial.baseColorFactor = Vector4(1, 1, 1, 1);
  }

  /// Changes her look; parts are rebuilt only when their shape changes.
  void setLook(Look next) {
    look = next;
    if (next.shape != _shape) _build();
    _paint();
  }

  /// The shape (hair and clothes) her parts were last built for.
  String _shape = '';

  static Vector4 _linear(Color c) {
    double l(double v) =>
        v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
    return Vector4(l(c.r), l(c.g), l(c.b), 1);
  }

  void _paint() {
    _mat['skin']!.baseColorFactor = _linear(skinTones[look.skin]);
    _mat['hair']!.baseColorFactor = _linear(hairColours[look.hairColour]);
    _mat['top']!.baseColorFactor = _linear(clothColours[look.topColour]);
    _mat['bottom']!.baseColorFactor = _linear(clothColours[look.bottomColour]);
    _mat['shoes']!.baseColorFactor = _linear(shoeColours[look.shoes]);
  }

  // ----- building her -----

  Node _joint(String name, Node parent, double x, double y, double z) {
    final n = Node(name: name)..position = Vector3(x, y, z);
    parent.add(n);
    _n[name] = n;
    return n;
  }

  void _part(
    Node parent,
    MeshGeometry g,
    String material, {
    double x = 0,
    double y = 0,
    double z = 0,
    Vector3? scale,
  }) {
    final n = Node(mesh: Mesh(g, _mat[material] ?? _faceMaterial))
      ..position = Vector3(x, y, z);
    if (scale != null) n.scale = scale;
    parent.add(n);
  }

  /// A rounded limb [length] long hanging down from its joint.
  MeshGeometry _limb(double length, double radius) => CapsuleGeometry(
    radius: radius,
    height: math.max(0.001, length - 2 * radius),
    radialSegments: 20,
    capRings: 6,
  );

  MeshGeometry _ball([int segments = 24]) =>
      SphereGeometry(radius: 0.5, segments: segments, rings: segments ~/ 2);

  void _build() {
    holder.removeAll();
    _shape = look.shape;
    _n.clear();
    _rest.clear();
    _thumbRest.clear();
    final top = look.top, bottom = look.bottom;
    final dress = top == TopStyle.dress;
    final legsCovered = !dress && bottom == BottomStyle.trousers;
    final hipsMaterial = dress ? 'top' : 'bottom';

    final hips = _joint('hips', holder, 0, 0.72, 0);
    _part(hips, _ball(), hipsMaterial, scale: Vector3(0.3, 0.2, 0.22));
    if (dress || bottom == BottomStyle.skirt) {
      _part(
        hips,
        CylinderGeometry(
          bottomRadius: 0.23,
          topRadius: 0.15,
          height: 0.36,
          radialSegments: 32,
          bottomCap: false,
        ),
        hipsMaterial,
        y: -0.15,
      );
    }
    final waist = _joint('waist', hips, 0, 0.02, 0);
    _part(waist, _limb(0.35, 0.135), 'top', y: 0.1, scale: Vector3(1.1, 1, 0.8));
    final chest = _joint('chest', waist, 0, 0.16, 0);
    _part(chest, _limb(0.39, 0.145), 'top', y: 0.1, scale: Vector3(1.15, 1, 0.8));
    final neck = _joint('neck', chest, 0, 0.25, 0);
    _part(
      neck,
      CylinderGeometry(bottomRadius: 0.052, topRadius: 0.046, height: 0.08),
      'skin',
      y: 0.02,
    );
    final head = _joint('head', neck, 0, 0.05, 0);
    final skull = _joint('skull', head, 0, _r * 0.95, 0)
      ..scale = Vector3(1, 1.04, 0.97);
    _part(skull, SphereGeometry(radius: _r, segments: 40, rings: 24), 'skin');
    final cap = Node(name: 'face', mesh: Mesh(_faceCap(_r * 1.01), _faceMaterial));
    skull.add(cap);
    _part(skull, _ball(), 'skin', y: -0.03, z: -_r * 0.99, scale: Vector3(0.04, 0.034, 0.032));
    for (final s in [-1.0, 1.0]) {
      _part(skull, _ball(), 'skin', x: s * _r * 0.97, y: -0.01, z: 0.01, scale: Vector3(0.035, 0.07, 0.055));
    }
    _hair(skull);

    for (final s in [1.0, -1.0]) {
      final side = s > 0 ? 'L' : 'R';
      final clav = _joint('clav$side', chest, s * 0.05, 0.22, 0);
      final upper = _joint('upper$side', clav, s * 0.12, 0, 0);
      _part(upper, _ball(), 'top', scale: Vector3(0.13, 0.13, 0.13));
      _part(upper, _limb(0.27, 0.05), 'skin', y: -0.135);
      if (top == TopStyle.longSleeves) {
        _part(upper, CylinderGeometry(bottomRadius: 0.058, topRadius: 0.064, height: 0.27), 'top', y: -0.125);
      } else {
        _part(upper, CylinderGeometry(bottomRadius: 0.062, topRadius: 0.066, height: 0.13), 'top', y: -0.055);
      }
      final fore = _joint('fore$side', upper, 0, -0.27, 0);
      final sleeve = top == TopStyle.longSleeves ? 'top' : 'skin';
      _part(fore, _ball(), sleeve, scale: Vector3.all(top == TopStyle.longSleeves ? 0.112 : 0.094));
      _part(fore, _limb(0.25, 0.043), 'skin', y: -0.12);
      if (top == TopStyle.longSleeves) {
        _part(fore, CylinderGeometry(bottomRadius: 0.05, topRadius: 0.057, height: 0.21), 'top', y: -0.095);
      }
      final hand = _joint('hand$side', fore, 0, -0.24, 0);
      _part(hand, _ball(), 'skin', y: -0.045, scale: Vector3(0.05, 0.1, 0.095));
      const zs = [-0.03, -0.01, 0.01, 0.03];
      const lengths = [0.042, 0.046, 0.043, 0.035];
      for (var k = 0; k < 4; k++) {
        final len = lengths[k];
        final f1 = _joint('f$side$k', hand, 0, -0.088, zs[k]);
        _part(f1, _limb(len * 0.55, 0.0135), 'skin', y: -len * 0.275);
        final f2 = _joint('f$side${k}b', f1, 0, -len * 0.55, 0);
        _part(f2, _limb(len * 0.5, 0.0125), 'skin', y: -len * 0.25);
      }
      final t1 = _joint('t$side', hand, 0, -0.03, -0.042)
        ..rotation = Quaternion.axisAngle(Vector3(1, 0, 0), 0.9);
      _thumbRest[t1] = t1.rotation;
      _part(t1, _limb(0.035, 0.015), 'skin', y: -0.0175);
      final t2 = _joint('t${side}b', t1, 0, -0.033, 0);
      _part(t2, _limb(0.03, 0.014), 'skin', y: -0.015);

      final thigh = _joint('thigh$side', hips, s * 0.085, -0.02, 0);
      _part(thigh, _limb(0.35, 0.068), legsCovered ? 'bottom' : 'skin', y: -0.16);
      if (!dress && bottom == BottomStyle.shorts) {
        _part(thigh, CylinderGeometry(bottomRadius: 0.078, topRadius: 0.085, height: 0.17), 'bottom', y: -0.07);
      }
      final shin = _joint('shin$side', thigh, 0, -0.32, 0);
      _part(shin, _ball(), legsCovered ? 'bottom' : 'skin', scale: Vector3.all(0.122));
      _part(shin, _limb(0.32, 0.056), legsCovered ? 'bottom' : 'skin', y: -0.15);
      final foot = _joint('foot$side', shin, 0, -0.3, 0);
      _part(foot, _ball(), 'shoes', y: -0.035, z: -0.045, scale: Vector3(0.1, 0.075, 0.2));
    }

    for (final n in _n.values) {
      _rest[n] = n.localTransform.clone();
    }
  }

  void _hair(Node skull) {
    const r = _r;
    void ball(double size, double x, double y, double z, [String m = 'hair']) =>
        _part(skull, _ball(20), m, x: x, y: y, z: z, scale: Vector3.all(size * 2));

    switch (look.hair) {
      case HairStyle.wrap:
        _part(skull, _ball(32), 'top', y: 0.55 * r, z: 0.3 * r, scale: Vector3.all(2.0 * r));
        ball(0.32 * r, 0.22 * r, 1.2 * r, -0.05 * r, 'top');
        ball(0.32 * r, -0.22 * r, 1.2 * r, -0.05 * r, 'top');
        ball(0.24 * r, 0, 1.12 * r, -0.3 * r, 'top');
        return;
      case HairStyle.short:
        _part(skull, _ball(32), 'hair', y: 0.18 * r, z: 0.2 * r, scale: Vector3.all(2.09 * r));
        return;
      case HairStyle.puff:
      case HairStyle.braids:
      case HairStyle.bun:
        _part(skull, _ball(32), 'hair', y: 0.2 * r, z: 0.22 * r, scale: Vector3.all(2.12 * r));
    }
    switch (look.hair) {
      case HairStyle.puff:
        ball(0.62 * r, 0, 0.95 * r, 0.45 * r);
      case HairStyle.bun:
        ball(0.42 * r, 0, 1.08 * r, 0.3 * r);
      case HairStyle.braids:
        for (final s in [-1.0, 1.0]) {
          for (var i = 0; i < 8; i++) {
            ball(0.15 * r, s * 0.62 * r, -0.05 * r - i * 0.17 * r, 0.62 * r + i * 0.02 * r);
          }
          ball(0.1 * r, s * 0.62 * r, -1.45 * r, 0.78 * r, 'top');
        }
      case HairStyle.short:
      case HairStyle.wrap:
        break;
    }
  }

  /// The curved cap over the front of her head that carries her face.
  static MeshGeometry _faceCap(double radius) {
    final g = GeometryBuilder(deduplicate: false);
    const cols = 28, rows = 24;
    const deg = math.pi / 180;
    final idx = List.generate(rows + 1, (_) => List.filled(cols + 1, 0));
    for (var j = 0; j <= rows; j++) {
      final phi = (faceTopDeg + (faceBottomDeg - faceTopDeg) * j / rows) * deg;
      for (var i = 0; i <= cols; i++) {
        final theta = (-faceHalfWidthDeg + 2 * faceHalfWidthDeg * i / cols) * deg;
        final n = Vector3(
          math.cos(phi) * math.sin(theta),
          math.sin(phi),
          -math.cos(phi) * math.cos(theta),
        );
        g.normal(n).texCoord(Vector2(i / cols, j / rows));
        idx[j][i] = g.addVertex(n * radius);
      }
    }
    for (var j = 0; j < rows; j++) {
      for (var i = 0; i < cols; i++) {
        final a = idx[j][i], b = idx[j][i + 1];
        final c = idx[j + 1][i], d = idx[j + 1][i + 1];
        g.addTriangle(a, b, c);
        g.addTriangle(b, d, c);
      }
    }
    return g.build();
  }

  // ----- acting -----

  Node? _get(String name) => _n[name];

  /// One frame: put her joints back to rest, then act.
  void tick(Feeling feeling, double t, double dt) {
    _t = t;
    for (final e in _rest.entries) {
      e.key.localTransform = e.value.clone();
    }
    _now.approach(act(feeling, t), 1 - math.exp(-dt * 7));
    _apply(_now);
  }

  void _apply(Pose p) {
    final unit = height / 5;
    const thighLen = 0.32, shinLen = 0.3;
    final drop = (thighLen + shinLen) * (1 - math.cos(p.squat));
    holder.position = up * (p.bounce * unit - drop) + left * (p.sway * unit);

    final bow = up.cross(forward), side = up.cross(left), spin = forward.cross(left);

    for (final s in ['L', 'R']) {
      final thigh = _get('thigh$s'), shin = _get('shin$s'), foot = _get('foot$s');
      if (p.squat.abs() > 1e-4 && thigh != null && shin != null && foot != null) {
        _rotate(thigh, bow, p.squat);
        _rotate(shin, bow, -2 * p.squat);
        _rotate(foot, bow, p.squat);
      }
    }

    for (final name in ['waist', 'chest']) {
      final b = _get(name);
      if (b == null) continue;
      _rotate(b, bow, p.bow / 2);
      _rotate(b, side, p.lean / 2);
      _rotate(b, spin, p.twist / 2);
    }

    final cl = _get('clavL'), cr = _get('clavR');
    if (cl != null) _rotate(cl, left.cross(up), p.shrug);
    if (cr != null) _rotate(cr, (-left).cross(up), p.shrug);

    _arm('L', left, p.upperL, p.foreL, p.armL, p.curlL);
    _arm('R', -left, p.upperR, p.foreR, p.armR, p.curlR);

    final neck = _get('neck'), head = _get('head');
    for (final (b, share) in [(neck, 0.4), (head, 0.6)]) {
      if (b == null) continue;
      _rotate(b, bow, p.nod * share);
      _rotate(b, side, p.tilt * share);
      _rotate(b, spin, p.turn * share);
    }

    // A blink every few seconds, never quite regular.
    final cycle = 3.6 + 1.4 * math.sin(_t * 0.37);
    final phase = (_t % cycle) / 0.16;
    final blink = blinking && phase < 1 ? math.sin(math.pi * phase) : 0.0;
    face.update({
      ...p.face,
      'shut': ((p.face['shut'] ?? 0) + blink).clamp(0.0, 1.0),
    });
  }

  void _arm(String s, Vector3 out, Vector3 upper, Vector3 fore, double w, double curl) {
    final ua = _get('upper$s'), fa = _get('fore$s'), hand = _get('hand$s');
    if (ua == null || fa == null || hand == null) return;
    Vector3 world(Vector3 d) => out * d.x + up * d.y + forward * d.z;
    _aim(ua, fa, world(_restUpper), 1);
    _aim(fa, hand, world(_restFore), 1);
    if (w > 0.01) {
      _aim(ua, fa, world(upper), w);
      _aim(fa, hand, world(fore), w);
    }
    // Fingers curl toward the palm, which faces her body.
    final axis = Vector3(0, 0, s == 'L' ? -1 : 1);
    for (var k = 0; k < 4; k++) {
      _get('f$s$k')?.rotation = Quaternion.axisAngle(axis, 0.05 + 1.25 * curl);
      _get('f$s${k}b')?.rotation = Quaternion.axisAngle(axis, 1.35 * curl);
    }
    final thumb = _get('t$s');
    final rest = thumb == null ? null : _thumbRest[thumb];
    if (thumb != null && rest != null) {
      thumb.rotation = rest * Quaternion.axisAngle(axis, 0.5 * curl);
      _get('t${s}b')?.rotation = Quaternion.axisAngle(axis, 0.6 * curl);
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
